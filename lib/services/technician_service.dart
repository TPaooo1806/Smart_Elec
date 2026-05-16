import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class TechnicianService {
  final String _baseUrl = dotenv.get('API_URL', fallback: 'http://localhost:3000');
  final _storage = const FlutterSecureStorage();

  // Helper lấy headers kèm JWT Token
  Future<Map<String, String>> _getHeaders() async {
    final token = await _storage.read(key: 'access_token');
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // API 1: Lấy danh sách đơn đang phát sóng
  Future<List<dynamic>> getBroadcastJobs() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/chats/technician/jobs/broadcast'),
        headers: await _getHeaders(),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        try {
          final errorData = json.decode(response.body);
          throw Exception(errorData['message'] ?? 'Lỗi khi tải danh sách đơn hàng');
        } catch (_) {
          throw Exception('Lỗi khi tải danh sách đơn hàng (${response.statusCode})');
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  // API 2: Nhận đơn (Optimistic Locking)
  Future<bool> acceptJob(int sessionId, int currentVersion) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/chats/technician/jobs/$sessionId/accept'),
        headers: await _getHeaders(),
        body: json.encode({'currentVersion': currentVersion}),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        return true;
      } else if (response.statusCode == 409) {
        throw Exception('Đơn đã bị thợ khác nhận mất rồi!');
      } else {
        final error = json.decode(response.body);
        throw Exception(error['message'] ?? 'Không thể nhận đơn này');
      }
    } catch (e) {
      rethrow;
    }
  }
}
