import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:async';

import '../models/chat_message.dart';
import '../services/chat_socket_service.dart';
import '../services/api_service.dart';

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

  int? currentUserId;
  bool _isTyping = false;
  bool _isLoadingHistory = true;
  bool _isUploadingImage = false;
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
      final token = await _secureStorage.read(key: 'access_token');
      if (token != null && !JwtDecoder.isExpired(token)) {
        final decodedToken = JwtDecoder.decode(token);
        setState(() {
          currentUserId = decodedToken['sub']; // sub thường chứa userId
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

    // 3. Khởi tạo và kết nối Socket
    _socketService = ChatSocketService();
    
    _connectionSubscription = _socketService.connectionStatus.listen((status) {
      if (mounted) {
        setState(() => _connectionStatus = status);
      }
    });

    _messageSubscription = _socketService.onNewMessage.listen((data) {
      if (mounted) {
        setState(() {
          // Parse data sang ChatMessage
          final newMessage = ChatMessage.fromJson(data);
          // Đẩy vào đầu danh sách (do reverse = true)
          _messages.insert(0, newMessage);
        });
        _scrollToBottom();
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
    _socketService.disconnect();
    _socketService.dispose();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0, // Vì reverse: true, 0.0 là vị trí cuối cùng dưới đáy
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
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

    // Gửi qua Socket
    _socketService.sendMessage(widget.sessionId, text, 'TEXT');
  }

  Future<void> _handlePickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70, // Nén bớt ảnh
      );

      if (image == null) return;

      setState(() => _isUploadingImage = true);

      final bytes = await image.readAsBytes();
      final fileName = image.name;

      // Gọi API Upload qua REST (Multipart)
      await ApiService.uploadChatImage(widget.sessionId, bytes, fileName);
      
      // Upload thành công, Backend sẽ tự phát sự kiện 'new_message' qua Socket
      // nên ta không cần _messages.insert ở đây
      
      setState(() => _isUploadingImage = false);

    } catch (e) {
      setState(() => _isUploadingImage = false);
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
            Expanded(
              child: _isLoadingHistory
                  ? Center(child: CircularProgressIndicator(color: primaryOrange))
                  : _messages.isEmpty
                      ? Center(child: Text("Bắt đầu cuộc trò chuyện với ${widget.receiver.fullName}", style: const TextStyle(color: Colors.grey)))
                      : ListView.builder(
                          controller: _scrollController,
                          reverse: true, // Tin nhắn mới ở dưới cùng
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final message = _messages[index];
                            final isMe = message.senderId == currentUserId;
                            return _buildMessageBubble(message, isMe);
                          },
                        ),
            ),
            if (_isUploadingImage)
               const Padding(
                 padding: EdgeInsets.all(8.0),
                 child: Text("Đang tải ảnh lên...", style: TextStyle(color: Colors.grey, fontSize: 12)),
               ),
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
                  _connectionStatus == 'Đã kết nối' ? 'Đang hoạt động' : _connectionStatus,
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
    if (_connectionStatus == 'Đã kết nối' || _connectionStatus == 'Đang kết nối...') return const SizedBox.shrink();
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
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
                isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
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
                        ? const Icon(Icons.person, color: Colors.white, size: 16)
                        : null,
                  ),
                ),
              Flexible(
                child: Container(
                  padding: message.type == MessageType.TEXT
                      ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10)
                      : const EdgeInsets.all(0),
                  decoration: BoxDecoration(
                    color: message.type == MessageType.IMAGE || message.type == MessageType.QUOTE_CARD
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
      case MessageType.QUOTE_CARD:
        final title = message.metadata?['title'] ?? 'Yêu cầu báo giá';
        final amount = message.metadata?['amount'] ?? 0;
        final quoteId = message.metadata?['quoteId'];
        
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
              Text(
                title,
                style: const TextStyle(fontSize: 15, height: 1.3),
              ),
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
              if (!isMe)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {},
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
                        onPressed: () => _showAcceptQuoteDialog(context, quoteId ?? 0, title, amount),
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

  void _showAcceptQuoteDialog(BuildContext context, int quoteId, String title, int amount) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: const Text('Xác nhận báo giá'),
          content: Text('Bạn có chắc chắn muốn chấp nhận báo giá này không?\n\n$title\n${_formatCurrency(amount)}'),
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
                  await ApiService.acceptQuote(quoteId);
                  if (mounted) {
                    _showSnackBar('Đã chấp nhận báo giá thành công!');
                  }
                } catch (e) {
                  if (mounted) {
                    _showSnackBar(e.toString().replaceAll('Exception: ', ''), Colors.red);
                  }
                }
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildBottomInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
      ),
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              icon: Icon(Icons.camera_alt, color: primaryOrange),
              onPressed: () {},
            ),
            IconButton(
              icon: Icon(Icons.image, color: primaryOrange),
              onPressed: _isLoadingHistory ? null : _handlePickImage,
            ),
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
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
        ) + ' đ';
  }
}
