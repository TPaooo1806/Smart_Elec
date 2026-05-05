import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../services/technician_service.dart';
import '../models/chat_message.dart';

class JobProvider extends ChangeNotifier {
  final TechnicianService _service = TechnicianService();
  final _storage = const FlutterSecureStorage();
  
  List<dynamic> broadcastJobs = [];
  bool isLoading = false;
  IO.Socket? _socket;

  // 1. Lấy danh sách đơn từ API
  Future<void> fetchJobs() async {
    isLoading = true;
    notifyListeners();
    try {
      broadcastJobs = await _service.getBroadcastJobs();
    } catch (e) {
      debugPrint('❌ Lỗi fetchJobs: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // 2. Kết nối Socket
  Future<void> initSocket() async {
    if (_socket != null && _socket!.connected) return;

    final token = await _storage.read(key: 'jwt_token');
    final baseUrl = dotenv.get('API_URL', fallback: 'http://localhost:3000');

    _socket = IO.io(baseUrl, IO.OptionBuilder()
      .setTransports(['websocket'])
      .setAuth({'token': token})
      .enableAutoConnect()
      .build());

    _socket!.onConnect((_) => debugPrint('📡 Socket connected (Job Board)'));

    _socket!.on('new_broadcast_job', (data) {
      debugPrint('🔔 Nhận được đơn mới: $data');
      broadcastJobs.insert(0, data);
      notifyListeners();
    });

    _socket!.onDisconnect((_) => debugPrint('🔌 Socket disconnected'));
  }

  // 3. Hàm Nhận đơn (Optimistic Locking) - BẢN CHUẨN 2 THAM SỐ
  Future<void> acceptJob(dynamic job, BuildContext context) async {
    final int sessionId = job['id'];
    final int version = job['version'];
    
    isLoading = true;
    notifyListeners();

    try {
      final success = await _service.acceptJob(sessionId, version);
      if (success) {
        broadcastJobs.removeWhere((j) => j['id'] == sessionId);
        notifyListeners();

        if (context.mounted) {
          final userData = job['user'];
          if (userData == null) throw Exception('Không tìm thấy thông tin khách hàng');

          final receiver = User(
            id: userData['id'],
            fullName: userData['fullName'] ?? 'Khách hàng',
            avatarUrl: userData['avatarUrl'],
            role: 'USER',
          );

          Navigator.pushNamed(
            context, 
            '/chat_detail', 
            arguments: {
              'sessionId': sessionId,
              'receiver': receiver,
            }
          );
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('🎉 Nhận đơn thành công!')),
          );
        }
      }
    } catch (e) {
      broadcastJobs.removeWhere((j) => j['id'] == sessionId);
      notifyListeners();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('⚠️ $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // 4. Ẩn đơn khỏi danh sách local khi thợ từ chối (không cần API)
  void hideJob(int? jobId) {
    if (jobId == null) return;
    broadcastJobs.removeWhere((j) => j['id'] == jobId);
    notifyListeners();
  }

  @override
  void dispose() {
    _socket?.disconnect();
    super.dispose();
  }
}
