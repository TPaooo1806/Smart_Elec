import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'messenger_chat_screen.dart';
import '../models/chat_message.dart' as model;
import '../models/chat_session.dart';
import '../services/api_service.dart';
import '../services/chat_socket_service.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final Color _primaryOrange = const Color(0xFFFF9800);
  
  List<ChatSession> _sessions = [];
  int? _myId;
  bool _isLoading = true;
  String? _error;
  
  late ChatSocketService _socketService;
  StreamSubscription? _inboxSubscription;

  @override
  void initState() {
    super.initState();
    _socketService = ChatSocketService();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      final results = await Future.wait([
        ApiService.getProfile(),
        ApiService.getChatSessions(),
      ]);

      final profile = results[0] as Map<String, dynamic>;
      final sessions = results[1] as List<ChatSession>;

      if (mounted) {
        setState(() {
          _myId = profile['id'] as int;
          _sessions = sessions;
          _isLoading = false;
        });

        // Kết nối Socket sau khi đã có dữ liệu ban đầu
        _initSocket();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _initSocket() async {
    await _socketService.connect(null); // Kết nối global (không vào room nào cụ thể)
    
    _inboxSubscription = _socketService.onInboxUpdate.listen((data) {
      if (mounted) {
        _handleInboxUpdate(data);
      }
    });
  }

  void _handleInboxUpdate(Map<String, dynamic> data) {
    final int sessionId = data['sessionId'];
    final lastMessageData = data['lastMessage'];
    final lastMsg = SessionMessage.fromJson(lastMessageData);

    setState(() {
      // 1. Tìm xem session này có trong danh sách chưa
      int index = _sessions.indexWhere((s) => s.id == sessionId);
      
      if (index != -1) {
        // Cập nhật session cũ
        final session = _sessions[index];
        
        // Tạo bản sao mới với tin nhắn mới nhất
        final updatedSession = ChatSession(
          id: session.id,
          deviceType: session.deviceType,
          symptom: session.symptom,
          status: session.status,
          createdAt: session.createdAt,
          updatedAt: lastMsg.createdAt, // Cập nhật thời gian mới nhất
          customer: session.customer,
          technician: session.technician,
          messages: [lastMsg], // Đưa tin nhắn mới vào làm last message
        );

        // Xóa cũ, đưa mới lên đầu
        _sessions.removeAt(index);
        _sessions.insert(0, updatedSession);
      } else {
        // Nếu là session mới hoàn toàn (chưa có trong list hiện tại)
        // Ta có thể gọi lại API để lấy đầy đủ thông tin session hoặc bỏ qua nếu đơn giản
        // Ở đây để chắc chắn, ta gọi lại loadData nhẹ
        _loadInitialData();
      }
    });
  }

  @override
  void dispose() {
    _inboxSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        title: const Text(
          "Tin nhắn",
          style: TextStyle(
            color: Colors.black,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: _primaryOrange, size: 28),
            onPressed: () => _loadInitialData(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: _primaryOrange));
    }

    if (_error != null) {
      return _buildErrorState(_error!);
    }

    if (_sessions.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 8, bottom: 20),
      itemCount: _sessions.length,
      separatorBuilder: (context, index) => Divider(
        height: 1,
        thickness: 0.5,
        color: Colors.grey[300],
        indent: 85,
      ),
      itemBuilder: (context, index) {
        final session = _sessions[index];
        final otherUser = (session.customer?.id.toString() == _myId.toString())
            ? session.technician
            : session.customer;

        if (otherUser == null) return const SizedBox.shrink();

        final lastMsg =
            session.messages.isNotEmpty ? session.messages.first : null;

        // Logic tin nhắn chưa đọc: Mình là người nhận và tin nhắn chưa được đánh dấu là đã đọc
        // Ở đây giả định isRead được check từ Backend. 
        // Trong real-time, ta kiểm tra senderName để biết ai gửi.
        final bool isUnread = lastMsg != null && lastMsg.senderName == otherUser.fullName;

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            vertical: 12,
            horizontal: 16,
          ),
          leading: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _primaryOrange.withOpacity(0.3), width: 2),
            ),
            child: CircleAvatar(
              radius: 30,
              backgroundColor: _primaryOrange.withOpacity(0.1),
              backgroundImage: otherUser.avatarUrl != null
                  ? NetworkImage(otherUser.avatarUrl!)
                  : null,
              child: otherUser.avatarUrl == null
                  ? Icon(Icons.person, color: _primaryOrange, size: 35)
                  : null,
            ),
          ),
          title: Text(
            otherUser.fullName ?? "Người dùng SmartElec",
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 18,
              color: Colors.black,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _formatLastMessage(lastMsg),
              style: TextStyle(
                color: isUnread ? Colors.black : Colors.grey[800],
                fontSize: 15,
                fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatDateTime(lastMsg?.createdAt ?? session.updatedAt),
                style: TextStyle(
                  color: isUnread ? _primaryOrange : Colors.grey[600],
                  fontSize: 13,
                  fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              const SizedBox(height: 8),
              if (isUnread)
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _primaryOrange,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _primaryOrange.withOpacity(0.4),
                        blurRadius: 4,
                        spreadRadius: 1,
                      )
                    ],
                  ),
                ),
            ],
          ),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => MessengerChatScreen(
                  sessionId: session.id,
                  receiver: model.User(
                    id: otherUser.id,
                    fullName: otherUser.fullName ?? "Người dùng",
                    role: otherUser.role,
                    avatarUrl: otherUser.avatarUrl,
                  ),
                ),
              ),
            ).then((_) => _loadInitialData());
          },
        );
      },
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays == 0 && now.day == dateTime.day) {
      return DateFormat('HH:mm').format(dateTime);
    } else if (difference.inDays == 1 || (difference.inDays == 0 && now.day != dateTime.day)) {
      return "Hôm qua";
    } else if (difference.inDays < 7) {
      // Thứ trong tuần
      final weekday = DateFormat('EEEE').format(dateTime);
      return _translateWeekday(weekday);
    } else {
      return DateFormat('dd/MM').format(dateTime);
    }
  }

  String _translateWeekday(String englishWeekday) {
    switch (englishWeekday) {
      case 'Monday': return 'Thứ 2';
      case 'Tuesday': return 'Thứ 3';
      case 'Wednesday': return 'Thứ 4';
      case 'Thursday': return 'Thứ 5';
      case 'Friday': return 'Thứ 6';
      case 'Saturday': return 'Thứ 7';
      case 'Sunday': return 'Chủ Nhật';
      default: return englishWeekday;
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.mail_outline_rounded, size: 100, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            "Chưa có cuộc trò chuyện nào",
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => _loadInitialData(),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text("Tải lại danh sách", style: TextStyle(fontSize: 16)),
            style: OutlinedButton.styleFrom(
              foregroundColor: _primaryOrange,
              side: BorderSide(color: _primaryOrange),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded, size: 60, color: Colors.redAccent),
            const SizedBox(height: 16),
            Text(
              "Đã xảy ra lỗi khi tải tin nhắn",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey[800]),
            ),
            const SizedBox(height: 8),
            Text(error, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => _loadInitialData(),
              style: ElevatedButton.styleFrom(backgroundColor: _primaryOrange),
              child: const Text("Thử lại", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  String _formatLastMessage(SessionMessage? msg) {
    if (msg == null) return "Chưa có tin nhắn";
    String prefix = msg.senderName != null ? "${msg.senderName}: " : "";
    
    if (msg.type == "IMAGE") return "$prefix[Hình ảnh]";
    if (msg.type == "VIDEO") return "$prefix[Video]";
    if (msg.type == "QUOTE_CARD") return "$prefix[Báo giá]";
    
    return "$prefix${msg.content}";
  }
}


