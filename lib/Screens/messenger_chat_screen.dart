import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import '../models/chat_message.dart';
import '../services/chat_socket_service.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../Widgets/review_bottom_sheet.dart';

class MessengerChatScreen extends StatefulWidget {
  final int sessionId;
  final User receiver; // Người đang chat cùng (VD: Thợ Lao)

  const MessengerChatScreen({
    Key? key,
    required this.sessionId,
    required this.receiver,
  }) : super(key: key);

  @override
  _MessengerChatScreenState createState() => _MessengerChatScreenState();
}

class _MessengerChatScreenState extends State<MessengerChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Color primaryOrange = Colors.orange[800]!;
  final _secureStorage = const FlutterSecureStorage();
  final ImagePicker _picker = ImagePicker();

  late ChatSocketService _socketService;
  StreamSubscription? _messageSubscription;
  StreamSubscription? _connectionSubscription;
  StreamSubscription? _quoteSubscription;
  StreamSubscription? _jobStatusSubscription;

  int? currentUserId;
  bool _isTyping = false;
  bool _isLoadingHistory = true;
  bool _isUploadingMedia = false;
  bool _isJobCompleted = false;  // Đơn đã hoàn thành
  bool _hasReviewed = false;     // Đã review chưa
  String _connectionStatus = 'Đang kết nối...';

  // Danh sách tin nhắn thật
  final List<ChatMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  Future<void> _initChat() async {
    // 1. Lấy userId từ JWT token
    try {
      final token = await _secureStorage.read(key: 'jwt_token');
      if (token != null && !JwtDecoder.isExpired(token)) {
        final decodedToken = JwtDecoder.decode(token);
        setState(() {
          // Ép kiểu sang int an toàn từ sub (có thể là String hoặc int)
          currentUserId = int.tryParse(decodedToken['sub'].toString());
        });
      } else {
        debugPrint("Token hết hạn hoặc không tồn tại.");
      }
    } catch (e) {
      debugPrint("Lỗi giải mã token: $e");
    }

    // Nếu không parse được, gán default = 3 để test
    currentUserId ??= 3;

    // 2. Tải lịch sử tin nhắn
    await _loadChatHistory();
    // Đánh dấu đã đọc tất cả
    ApiService().markAllAsRead(widget.sessionId);

    // 3. Khởi tạo và kết nối Socket
    _socketService = ChatSocketService();

    _connectionSubscription = _socketService.connectionStatus.listen((status) {
      if (mounted) {
        setState(() => _connectionStatus = status);
      }
    });

    _messageSubscription = _socketService.onNewMessage.listen((data) {
      if (mounted) {
        final newMessage = ChatMessage.fromJson(data);
        final isFromMe = newMessage.senderId.toString() == currentUserId.toString();

        setState(() {
          if (isFromMe) {
            final tempIndex = _messages.indexWhere(
              (m) => m.senderId == currentUserId && m.content == newMessage.content && m.id > 1000000,
            );
            if (tempIndex != -1) _messages.removeAt(tempIndex);
          }

          if (!_messages.any((m) => m.id == newMessage.id)) {
            _messages.insert(0, newMessage);
            
            // TỰ ĐỘNG ĐÁNH DẤU ĐÃ ĐỌC
            if (!isFromMe) {
              ApiService().markAsRead(newMessage.id);
            }

            // Bắn thông báo nếu tin nhắn là của đối phương
            if (!isFromMe) {
              String body = newMessage.content;
              if (newMessage.type.toString().contains('IMAGE') ||
                  data['type'] == 'IMAGE') {
                body = '[Hình ảnh]';
              } else if (newMessage.type.toString().contains('VIDEO') ||
                  data['type'] == 'VIDEO') {
                body = '[Video]';
              } else if (newMessage.type.toString().contains('QUOTE_CARD') ||
                  data['type'] == 'QUOTE_CARD') {
                body = '[Yêu cầu báo giá]';
              }
              NotificationService.showNewMessageNotification(
                newMessage.sender?.fullName ?? widget.receiver.fullName,
                body,
              );
            }
          }
        });
        _scrollToBottom();
      }
    });

    _quoteSubscription = _socketService.onQuoteUpdated.listen((data) {
      if (mounted) {
        setState(() {
          final messageId = data['messageId'];
          final status = data['status'];
          final index = _messages.indexWhere((m) => m.id == messageId);
          if (index != -1) {
            final msg = _messages[index];
            if (msg.metadata != null) {
              msg.metadata!['quoteStatus'] = status;
            } else {
              msg.metadata = {'quoteStatus': status};
            }
          }
        });
      }
    });

    // Lắng nghe sự kiện JOB_COMPLETED từ thợ
    _jobStatusSubscription = _socketService.onJobCompleted.listen((data) {
      if (mounted) {
        setState(() => _isJobCompleted = true);
        // Tự động mở BottomSheet đánh giá
        Future.delayed(const Duration(milliseconds: 800), () {
          if (mounted && !_hasReviewed) {
            _showReviewSheet();
          }
        });
      }
    });

    await _socketService.connect(widget.sessionId);
  }

  Future<void> _loadChatHistory() async {
    try {
      final rawData = await ApiService.getChatMessages(widget.sessionId);
      if (mounted) {
        setState(() {
          // Parse array JSON sang danh sách ChatMessage
          final parsed = rawData.map((e) => ChatMessage.fromJson(e)).toList();
          // API thường trả về tin cũ nhất ở đầu.
          // Vì ListView reverse: true nên ta phải đảo ngược mảng để tin mới nhất nằm ở index 0
          _messages.addAll(parsed.reversed);
          _isLoadingHistory = false;
        });
      }
    } catch (e) {
      debugPrint("Lỗi tải lịch sử chat: $e");
      if (mounted) {
        setState(() => _isLoadingHistory = false);
        _showSnackBar("Không thể tải lịch sử tin nhắn: $e", Colors.redAccent);
      }
    }
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _connectionSubscription?.cancel();
    _quoteSubscription?.cancel();
    _jobStatusSubscription?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _showReviewSheet() async {
    final result = await ReviewBottomSheet.show(
      context,
      sessionId: widget.sessionId,
      technicianName: widget.receiver.fullName,
      technicianAvatarUrl: widget.receiver.avatarUrl,
    );
    if (result == true && mounted) {
      setState(() => _hasReviewed = true);
    }
  }

  Widget _buildCompletedBanner() {
    if (!_isJobCompleted) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green[600]!, Colors.green[400]!],
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Đơn hàng đã hoàn thành! 🎉',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
          if (!_hasReviewed)
            GestureDetector(
              onTap: _showReviewSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Đánh giá',
                  style: TextStyle(
                    color: Colors.green[700],
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            const Row(
              children: [
                Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                SizedBox(width: 4),
                Text('Đã đánh giá', style: TextStyle(color: Colors.white, fontSize: 12)),
              ],
            ),
        ],
      ),
    );
  }

  void _showSnackBar(String msg, [Color color = Colors.green]) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleSendText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    _textController.clear();
    setState(() => _isTyping = false);

    // 1. Cập nhật UI ngay lập tức (Optimistic Update)
    // Tạo một tin nhắn tạm thời để hiển thị ngay
    final temporaryMessage = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch, // ID tạm
      sessionId: widget.sessionId,
      senderId: currentUserId ?? 0,
      type: MessageType.TEXT,
      content: text,
      createdAt: DateTime.now(),
      sender: null,
      isRead: false, // Sẽ được cập nhật khi socket phản hồi
    );

    setState(() {
      _messages.insert(0, temporaryMessage);
    });
    _scrollToBottom();

    // 2. Gửi qua Socket
    _socketService.sendMessage(widget.sessionId, text, 'TEXT');
  }

  Future<void> _handlePickMedia({
    required ImageSource source,
    required bool isVideo,
  }) async {
    try {
      XFile? file;
      if (isVideo) {
        // Chỉ chọn video
        file = await _picker.pickVideo(source: source);
      } else {
        // Chỉ chọn ảnh
        file = await _picker.pickImage(source: source, imageQuality: 70);
      }

      if (file == null) return;

      setState(() => _isUploadingMedia = true);

      final bytes = await file.readAsBytes();
      final fileName = file.name;

      // Gọi API Upload qua REST (Multipart)
      await ApiService.uploadChatImage(widget.sessionId, bytes, fileName);

      // Upload thành công, Backend sẽ tự phát sự kiện 'new_message' qua Socket

      setState(() => _isUploadingMedia = false);
    } catch (e) {
      setState(() => _isUploadingMedia = false);
      _showSnackBar(e.toString().replaceAll('Exception: ', ''), Colors.red);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Column(
          children: [
            _buildConnectionBanner(),
            _buildCompletedBanner(), // ← Banner hoàn thành + nút đánh giá
            Expanded(
              child: _isLoadingHistory
                  ? Center(
                      child: CircularProgressIndicator(color: primaryOrange),
                    )
                  : _messages.isEmpty
                  ? Center(
                      child: Text(
                        "Bắt đầu cuộc trò chuyện với ${widget.receiver.fullName}",
                        style: const TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        final isMe = message.senderId == currentUserId;
                        return _buildMessageBubble(message, isMe);
                      },
                    ),
            ),
            if (_isUploadingMedia)
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: primaryOrange,
                        strokeWidth: 2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      "Đang tải tệp lên...",
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            // Nếu đơn hoàn thành → ẩn input, hiện nút đánh giá lớn
            if (_isJobCompleted && !_hasReviewed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _showReviewSheet,
                    icon: const Icon(Icons.star_rounded, color: Colors.white),
                    label: const Text(
                      'ĐÁNH GIÁ CHẤT LƯỢNG THỢ',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange[700],
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              )
            else if (!_isJobCompleted)
              _buildBottomInput(),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0.5,
      iconTheme: const IconThemeData(color: Colors.black87),
      titleSpacing: 0,
      title: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.grey[300],
            backgroundImage: widget.receiver.avatarUrl != null
                ? NetworkImage(widget.receiver.avatarUrl!)
                : null,
            child: widget.receiver.avatarUrl == null
                ? const Icon(Icons.person, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.receiver.fullName,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _connectionStatus,
                  style: TextStyle(
                    color: _connectionStatus == 'Đã kết nối' ? Colors.green : Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Icon(Icons.call, color: primaryOrange),
          onPressed: () {},
        ),
        IconButton(
          icon: Icon(Icons.videocam, color: primaryOrange),
          onPressed: () {},
        ),
        const SizedBox(width: 5),
      ],
    );
  }

  Widget _buildConnectionBanner() {
    if (_connectionStatus == 'Đã kết nối' ||
        _connectionStatus == 'Đang kết nối...')
      return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Colors.red.shade100,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Center(
        child: Text(
          _connectionStatus,
          style: TextStyle(color: Colors.red.shade800, fontSize: 12),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message, bool isMe) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: isMe
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: Colors.grey[300],
                    backgroundImage: message.sender?.avatarUrl != null
                        ? NetworkImage(message.sender!.avatarUrl!)
                        : null,
                    child: message.sender?.avatarUrl == null
                        ? const Icon(
                            Icons.person,
                            color: Colors.white,
                            size: 16,
                          )
                        : null,
                  ),
                ),
              Flexible(
                child: Container(
                  padding: message.type == MessageType.TEXT
                      ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10)
                      : const EdgeInsets.all(0),
                  decoration: BoxDecoration(
                    color:
                        message.type == MessageType.IMAGE ||
                            message.type == MessageType.QUOTE_CARD
                        ? Colors.transparent
                        : isMe
                        ? primaryOrange
                        : Colors.grey[100],
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(isMe ? 20 : 5),
                      bottomRight: Radius.circular(isMe ? 5 : 20),
                    ),
                  ),
                  child: _buildMessageContent(message, isMe),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          // Hiển thị giờ (vd: 14:35)
          Text(
            DateFormat('HH:mm').format(message.createdAt.toLocal()),
            style: const TextStyle(color: Colors.grey, fontSize: 10),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildMessageContent(ChatMessage message, bool isMe) {
    switch (message.type) {
      case MessageType.TEXT:
        return Text(
          message.content,
          style: TextStyle(
            color: isMe ? Colors.white : Colors.black87,
            fontSize: 15,
            height: 1.3,
          ),
        );
      case MessageType.IMAGE:
        return ClipRRect(
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(15),
            topRight: const Radius.circular(15),
            bottomLeft: Radius.circular(isMe ? 15 : 5),
            bottomRight: Radius.circular(isMe ? 5 : 15),
          ),
          child: CachedNetworkImage(
            imageUrl: message.content,
            width: 200,
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(
              width: 200,
              height: 150,
              color: Colors.grey[300],
              child: const Center(child: CircularProgressIndicator()),
            ),
            errorWidget: (context, url, error) => Container(
              width: 200,
              height: 150,
              color: Colors.grey[300],
              child: const Icon(Icons.broken_image, color: Colors.grey),
            ),
          ),
        );
      case MessageType.VIDEO:
        return GestureDetector(
          onTap: () async {
            final url = Uri.parse(message.content);
            if (await canLaunchUrl(url)) {
              await launchUrl(url, mode: LaunchMode.externalApplication);
            } else {
              if (context.mounted)
                _showSnackBar("Không thể mở video", Colors.red);
            }
          },
          child: Container(
            width: 200,
            height: 150,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(15),
                topRight: const Radius.circular(15),
                bottomLeft: Radius.circular(isMe ? 15 : 5),
                bottomRight: Radius.circular(isMe ? 5 : 15),
              ),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.play_circle_fill, color: Colors.white, size: 50),
                SizedBox(height: 8),
                Text(
                  "Video - Nhấn để xem",
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      case MessageType.QUOTE_CARD:
        final title = message.metadata?['title'] ?? 'Yêu cầu báo giá';
        final amount = message.metadata?['amount'] ?? 0;
        final quoteStatus = message.metadata?['quoteStatus'];

        return Container(
          width: 260,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: primaryOrange.withOpacity(0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.receipt_long, color: primaryOrange),
                  const SizedBox(width: 8),
                  Text(
                    'YÊU CẦU BÁO GIÁ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: primaryOrange,
                    ),
                  ),
                ],
              ),
              const Divider(),
              Text(title, style: const TextStyle(fontSize: 15, height: 1.3)),
              const SizedBox(height: 8),
              Text(
                _formatCurrency(amount),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryOrange,
                ),
              ),
              const SizedBox(height: 12),
              if (quoteStatus == 'ACCEPTED')
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '✅ Đã chấp nhận báo giá',
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                )
              else if (quoteStatus == 'REJECTED')
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '❌ Đã từ chối',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                )
              else if (!isMe)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _showRejectQuoteDialog(
                          context,
                          message.id,
                          title,
                          amount,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey[300],
                          foregroundColor: Colors.black87,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('Từ chối'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _showAcceptQuoteDialog(
                          context,
                          message.id,
                          title,
                          amount,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryOrange,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('Đồng ý'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
    }
  }

  void _showAcceptQuoteDialog(
    BuildContext context,
    int messageId,
    String title,
    int amount,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: const Text('Xác nhận báo giá'),
          content: Text(
            'Bạn có chắc chắn muốn chấp nhận báo giá này không?\n\n$title\n${_formatCurrency(amount)}',
          ),
          actions: [
            TextButton(
              child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryOrange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Chấp nhận'),
              onPressed: () async {
                Navigator.of(context).pop(); // Đóng dialog

                try {
                  await ApiService.updateQuoteStatus(messageId, 'ACCEPTED');
                  if (mounted) {
                    _showSnackBar('Đã chấp nhận báo giá thành công!');
                  }
                } catch (e) {
                  if (mounted) {
                    _showSnackBar(
                      e.toString().replaceAll('Exception: ', ''),
                      Colors.red,
                    );
                  }
                }
              },
            ),
          ],
        );
      },
    );
  }

  void _showRejectQuoteDialog(
    BuildContext context,
    int messageId,
    String title,
    int amount,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: const Text('Từ chối báo giá'),
          content: Text(
            'Bạn có chắc chắn muốn từ chối báo giá này không?\n\n$title\n${_formatCurrency(amount)}',
          ),
          actions: [
            TextButton(
              child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Từ chối'),
              onPressed: () async {
                Navigator.of(context).pop(); // Đóng dialog

                try {
                  await ApiService.updateQuoteStatus(messageId, 'REJECTED');
                  if (mounted) {
                    _showSnackBar('Đã từ chối báo giá!');
                  }
                } catch (e) {
                  if (mounted) {
                    _showSnackBar(
                      e.toString().replaceAll('Exception: ', ''),
                      Colors.red,
                    );
                  }
                }
              },
            ),
          ],
        );
      },
    );
  }

  void _showAttachmentBottomSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Tùy chọn đính kèm',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: primaryOrange,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Colors.blue),
                title: const Text('Chụp ảnh'),
                onTap: () {
                  Navigator.pop(context);
                  _handlePickMedia(source: ImageSource.camera, isVideo: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.image, color: Colors.green),
                title: const Text('Chọn ảnh từ thư viện'),
                onTap: () {
                  Navigator.pop(context);
                  _handlePickMedia(source: ImageSource.gallery, isVideo: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.videocam, color: Colors.red),
                title: const Text('Chọn video từ thư viện'),
                onTap: () {
                  Navigator.pop(context);
                  _handlePickMedia(source: ImageSource.gallery, isVideo: true);
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: const BoxDecoration(color: Colors.white),
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              icon: Icon(Icons.add_circle, color: primaryOrange, size: 28),
              onPressed: _isLoadingHistory ? null : _showAttachmentBottomSheet,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: _textController,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _handleSendText(),
                onChanged: (val) {
                  setState(() {
                    _isTyping = val.trim().isNotEmpty;
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Nhắn tin...',
                  filled: true,
                  fillColor: Colors.grey[100],
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                _isTyping ? Icons.send : Icons.thumb_up,
                color: primaryOrange,
              ),
              onPressed: () {
                if (_isTyping) {
                  _handleSendText();
                } else {
                  // Gửi nút Like qua socket
                  _socketService.sendMessage(widget.sessionId, '👍', 'TEXT');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatCurrency(int amount) {
    return amount.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        ) +
        ' đ';
  }
}
