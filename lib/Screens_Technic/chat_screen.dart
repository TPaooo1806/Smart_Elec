import 'package:flutter/material.dart';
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
import '../Widgets/quote_bottom_sheet.dart';

class TechChatScreen extends StatefulWidget {
  final int sessionId;
  final User receiver; // Khách hàng

  const TechChatScreen({
    Key? key,
    required this.sessionId,
    required this.receiver,
  }) : super(key: key);

  @override
  _TechChatScreenState createState() => _TechChatScreenState();
}

class _TechChatScreenState extends State<TechChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Color primaryBlue = Colors.blueAccent;
  final _secureStorage = const FlutterSecureStorage();
  final ImagePicker _picker = ImagePicker();

  late ChatSocketService _socketService;
  StreamSubscription? _messageSubscription;
  StreamSubscription? _connectionSubscription;
  StreamSubscription? _quoteSubscription;

  int? currentUserId;
  bool _isLoadingHistory = true;
  bool _isUploadingMedia = false;
  String _connectionStatus = 'Đang kết nối...';

  final List<ChatMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  Future<void> _initChat() async {
    try {
      final token = await _secureStorage.read(key: 'jwt_token');
      if (token != null) {
        final decodedToken = JwtDecoder.decode(token);
        setState(() {
          currentUserId = int.tryParse(decodedToken['sub'].toString());
        });
      }
    } catch (e) {
      debugPrint("Lỗi giải mã token: $e");
    }

    await _loadChatHistory();
    // Đánh dấu đã xem toàn bộ khi vừa vào phòng
    ApiService().markAllAsRead(widget.sessionId);

    _socketService = ChatSocketService();

    _connectionSubscription = _socketService.connectionStatus.listen((status) {
      if (mounted) setState(() => _connectionStatus = status);
    });

    _messageSubscription = _socketService.onNewMessage.listen((data) {
      if (mounted) {
        final newMessage = ChatMessage.fromJson(data);
        final isFromMe = newMessage.senderId == currentUserId;

        setState(() {
          // Xóa tin tạm nếu có
          if (isFromMe) {
            final tempIndex = _messages.indexWhere(
              (m) => m.senderId == currentUserId && m.content == newMessage.content && m.id > 1000000,
            );
            if (tempIndex != -1) _messages.removeAt(tempIndex);
          }

          // Thêm tin thật nếu chưa có
          if (!_messages.any((m) => m.id == newMessage.id)) {
            _messages.insert(0, newMessage);
            
            // TỰ ĐỘNG ĐÁNH DẤU ĐÃ ĐỌC KHI ĐANG TRONG TRANG CHAT
            if (!isFromMe) {
              ApiService().markAsRead(newMessage.id);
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
            if (_messages[index].metadata != null) {
              _messages[index].metadata!['quoteStatus'] = status;
            } else {
              _messages[index].metadata = {'quoteStatus': status};
            }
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
          final parsed = rawData.map((e) => ChatMessage.fromJson(e)).toList();
          _messages.addAll(parsed.reversed);
          _isLoadingHistory = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _connectionSubscription?.cancel();
    _quoteSubscription?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0.0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  void _handleSendText() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();

    final tempMsg = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch,
      sessionId: widget.sessionId,
      senderId: currentUserId ?? 0,
      type: MessageType.TEXT,
      content: text,
      createdAt: DateTime.now(),
      sender: null,
      isRead: false,
    );

    setState(() => _messages.insert(0, tempMsg));
    _scrollToBottom();
    _socketService.sendMessage(widget.sessionId, text, 'TEXT');
  }

  void _showQuoteForm() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => QuoteBottomSheet(sessionId: widget.sessionId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isLoadingHistory
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) => _buildMessageBubble(_messages[index]),
                    ),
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
      title: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundImage: widget.receiver.avatarUrl != null ? NetworkImage(widget.receiver.avatarUrl!) : null,
            child: widget.receiver.avatarUrl == null ? const Icon(Icons.person) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.receiver.fullName, style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold)),
                Text(_connectionStatus, style: TextStyle(color: _connectionStatus == 'Đã kết nối' ? Colors.green : Colors.grey, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message) {
    final isMe = message.senderId == currentUserId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe) const SizedBox(width: 36), // Giữ chỗ cho avatar khách nếu cần
              Flexible(
                child: Container(
                  padding: message.type == MessageType.TEXT ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10) : EdgeInsets.zero,
                  decoration: BoxDecoration(
                    color: message.type == MessageType.TEXT ? (isMe ? primaryBlue : Colors.grey[100]) : Colors.transparent,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: _buildMessageContent(message, isMe),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
            child: Text(DateFormat('HH:mm').format(message.createdAt.toLocal()), style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageContent(ChatMessage message, bool isMe) {
    switch (message.type) {
      case MessageType.TEXT:
        return Text(message.content, style: TextStyle(color: isMe ? Colors.white : Colors.black87, fontSize: 15));
      case MessageType.IMAGE:
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: CachedNetworkImage(imageUrl: message.content, width: 220, placeholder: (context, url) => const CircularProgressIndicator()),
        );
      case MessageType.QUOTE_CARD:
        return _buildQuoteCard(message.metadata ?? {}, isMe);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildQuoteCard(Map<String, dynamic> metadata, bool isMe) {
    final currencyFormat = NumberFormat.currency(locale: 'vi_VN', symbol: '₫');
    final status = metadata['quoteStatus'];
    return Container(
      width: 250,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.blueAccent.withOpacity(0.5))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: const [Icon(Icons.receipt_long, color: Colors.blueAccent), SizedBox(width: 8), Text('BÁO GIÁ', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueAccent))]),
          const Divider(),
          Text(metadata['title'] ?? 'Dịch vụ', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(currencyFormat.format(metadata['amount'] ?? 0), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red)),
          const SizedBox(height: 8),
          if (status == 'ACCEPTED') 
            const Center(child: Text("✅ Đã chấp nhận", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)))
          else if (status == 'REJECTED')
            const Center(child: Text("❌ Bị từ chối", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)))
          else
            const Center(child: Text("⏳ Đang chờ duyệt...", style: TextStyle(color: Colors.orange, fontSize: 12))),
        ],
      ),
    );
  }

  Widget _buildBottomInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, -2))]),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.add_circle, color: primaryBlue, size: 28),
            onPressed: _showAttachmentMenu,
          ),
          Expanded(
            child: TextField(
              controller: _textController,
              decoration: InputDecoration(
                hintText: "Nhập tin nhắn...",
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide.none),
              ),
              onSubmitted: (_) => _handleSendText(),
            ),
          ),
          IconButton(icon: Icon(Icons.send, color: primaryBlue), onPressed: _handleSendText),
        ],
      ),
    );
  }

  void _showAttachmentMenu() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(leading: const Icon(Icons.camera_alt, color: Colors.blue), title: const Text("Chụp ảnh"), onTap: () => _handlePickImage(ImageSource.camera)),
            ListTile(leading: const Icon(Icons.photo, color: Colors.green), title: const Text("Thư viện ảnh"), onTap: () => _handlePickImage(ImageSource.gallery)),
            ListTile(leading: const Icon(Icons.description, color: Colors.orange), title: const Text("Gửi Báo Giá"), onTap: () { Navigator.pop(context); _showQuoteForm(); }),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _handlePickImage(ImageSource source) async {
    Navigator.pop(context);
    final XFile? file = await _picker.pickImage(source: source, imageQuality: 70);
    if (file != null) {
      final bytes = await file.readAsBytes();
      await ApiService.uploadChatImage(widget.sessionId, bytes, file.name);
    }
  }
}
