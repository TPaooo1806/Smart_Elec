import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ChatSocketService {
  IO.Socket? _socket;
  final _secureStorage = const FlutterSecureStorage();

  // Streams để UI có thể lắng nghe
  final StreamController<Map<String, dynamic>> _messageController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<String> _connectionStatusController =
      StreamController<String>.broadcast();
  final StreamController<Map<String, dynamic>> _quoteUpdatedController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onNewMessage => _messageController.stream;
  Stream<String> get connectionStatus => _connectionStatusController.stream;
  Stream<Map<String, dynamic>> get onQuoteUpdated => _quoteUpdatedController.stream;

  /// Kết nối tới Server Socket
  Future<void> connect(int sessionId) async {
    final token = await _secureStorage.read(key: 'access_token');
    if (token == null) {
      debugPrint("❌ ChatSocketService: Không có token để kết nối Socket");
      _connectionStatusController.add('Lỗi xác thực');
      return;
    }

    final baseUrl = dotenv.env['API_URL'] ?? 'http://127.0.0.1:3000';
    _connectionStatusController.add('Đang kết nối...');

    _socket = IO.io(
      baseUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setAuth({'token': token})
          .build(),
    );

    _socket?.connect();

    _socket?.onConnect((_) {
      debugPrint('✅ ChatSocketService: Đã kết nối Socket ID: ${_socket?.id}');
      _connectionStatusController.add('Đã kết nối');
      
      // Vừa kết nối xong thì tự động join room luôn
      joinRoom(sessionId);
    });

    _socket?.onDisconnect((_) {
      debugPrint('⚠️ ChatSocketService: Mất kết nối Socket');
      _connectionStatusController.add('Mất kết nối');
    });

    _socket?.onConnectError((err) {
      debugPrint('❌ ChatSocketService: Lỗi kết nối Socket - $err');
      _connectionStatusController.add('Lỗi kết nối');
    });

    // Lắng nghe sự kiện có tin nhắn mới từ Server
    _socket?.on('new_message', (data) {
      debugPrint('📩 ChatSocketService: Nhận tin nhắn mới: $data');
      _messageController.add(data); // Đẩy vào stream cho UI nhận
    });

    // Lắng nghe sự kiện báo giá được cập nhật
    _socket?.on('quote_updated', (data) {
      debugPrint('💰 ChatSocketService: Báo giá được cập nhật: $data');
      _quoteUpdatedController.add(data);
    });
  }

  /// Tham gia phòng chat
  void joinRoom(int sessionId) {
    if (_socket != null && _socket!.connected) {
      // SỬA: Phải bọc trong object { 'sessionId': ... } để khớp với NestJS Backend
      _socket!.emit('join_room', {'sessionId': sessionId});
      debugPrint('➡️ ChatSocketService: Đã gửi yêu cầu join_room: $sessionId');
    }
  }

  /// Gửi tin nhắn Text qua Socket
  void sendMessage(int sessionId, String content, String type, {Map<String, dynamic>? metadata}) {
    if (_socket != null && _socket!.connected) {
      final payload = {
        'sessionId': sessionId,
        'type': type,
        'content': content,
        if (metadata != null) 'metadata': metadata,
      };
      _socket!.emit('send_message', payload);
      debugPrint('⬆️ ChatSocketService: Đã gửi send_message: $payload');
    } else {
      debugPrint('❌ ChatSocketService: Chưa kết nối, không thể gửi tin nhắn.');
    }
  }

  /// Đánh dấu tin nhắn đã đọc
  void markAsRead(int messageId) {
    if (_socket != null && _socket!.connected) {
      _socket!.emit('mark_as_read', messageId);
    }
  }

  /// Ngắt kết nối và dọn dẹp
  void disconnect() {
    if (_socket != null) {
      _socket!.disconnect();
      _socket!.dispose();
      _socket = null;
      debugPrint('🛑 ChatSocketService: Đã ngắt kết nối Socket');
    }
  }

  void dispose() {
    _messageController.close();
    _connectionStatusController.close();
    _quoteUpdatedController.close();
  }
}
