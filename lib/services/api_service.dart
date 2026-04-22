import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:smart_elec/models/device.dart';
import '../models/repair_case.dart';

class ApiService {
  // Đọc baseUrl từ file .env, fallback về http://127.0.0.1:3000
  static String get baseUrl => dotenv.env['API_URL'] ?? 'http://127.0.0.1:3000';

  // Instance dùng chung trong class, không cần khởi tạo lại mỗi lần gọi
  static const _secureStorage = FlutterSecureStorage();

  // ─────────────────────────────────────────────────────────────────
  // PRIVATE HELPER: Lấy access_token từ Secure Storage và trả về
  // Map headers chuẩn cho mọi request cần xác thực (Authorization).
  // ─────────────────────────────────────────────────────────────────
  static Future<Map<String, String>> _getHeaders() async {
    final token = await _secureStorage.read(key: 'access_token');
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // ─────────────────────────────────────────────────────────────────
  // AUTH APIs (không cần token)
  // ─────────────────────────────────────────────────────────────────

 static Future<Map<String, dynamic>> register(Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode(data),
      );

      // Chuyển đổi body từ chuỗi JSON sang Map để Flutter dùng được
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint("Lỗi ApiService Register: $e");
      return {"message": "Không thể kết nối đến máy chủ"};
    }
  }

  static Future<Map<String, dynamic>> login(
    String phone,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'phoneNumber': phone, 'password': password}),
    );
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  // ─────────────────────────────────────────────────────────────────
  // CHAT HISTORY APIs (cần JWT token)
  // ─────────────────────────────────────────────────────────────────

  /// Lưu một phiên chẩn đoán lên server.
  /// Gọi API: POST /chats/save
  /// Ném [Exception] nếu server trả về lỗi (status code != 2xx).
  static Future<void> saveHistory(RepairCase repairCase) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/chats/save'),
      headers: headers,
      body: jsonEncode({
        'title': repairCase.title, // Flutter title → Prisma deviceType
        'summary': repairCase.summary, // Flutter summary → Prisma aiSummary
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      // Cố gắng đọc message lỗi từ server để log/debug
      String serverMessage = 'Không thể lưu lịch sử chẩn đoán.';
      try {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        serverMessage = body['message'] as String? ?? serverMessage;
      } catch (_) {}

      debugPrint('❌ API LỖI (${response.statusCode}): $serverMessage');
      debugPrint('👉 TOÀN BỘ PHẢN HỒI: ${response.body}');

      throw Exception('Lỗi ${response.statusCode}: $serverMessage');
    }

    debugPrint('✅ API LƯU LỊCH SỬ THÀNH CÔNG: HTTP 201');
  }

  /// Lấy toàn bộ lịch sử chẩn đoán của user đang đăng nhập.
  /// Gọi API: GET /chats/history
  /// Tự động map JSON từ chuẩn Prisma (deviceType, aiSummary, id: int)
  /// sang model [RepairCase] của Flutter (title, summary, id: String).
  static Future<List<RepairCase>> getHistory() async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/chats/history'),
      headers: headers,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String serverMessage = 'Không thể tải lịch sử chẩn đoán.';
      try {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        serverMessage = body['message'] as String? ?? serverMessage;
      } catch (_) {}
      throw Exception('Lỗi ${response.statusCode}: $serverMessage');
    }

    final List<dynamic> jsonList = jsonDecode(response.body) as List<dynamic>;

    return jsonList.map((item) {
      final map = item as Map<String, dynamic>;
      return RepairCase(
        // Ép kiểu id từ int (Prisma/PostgreSQL) sang String (Flutter model)
        id: map['id'].toString(),
        // Mapping: Prisma `deviceType` → Flutter `title`
        title: map['deviceType'] as String? ?? 'Chưa rõ thiết bị',
        // Mapping: Prisma `createdAt` ISO string → Flutter DateTime
        date: DateTime.parse(map['createdAt'] as String),
        // Mapping: Prisma `aiSummary` → Flutter `summary`
        summary: map['aiSummary'] as String? ?? '',
      );
    }).toList();
  }

  // ─────────────────────────────────────────────────────────────────
  // DEVICES APIs
  // ─────────────────────────────────────────────────────────────────

  static Future<List<Device>> getDevices() async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/devices'),
      headers: headers,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Không thể tải danh sách thiết bị');
    }

    final List<dynamic> jsonList = jsonDecode(response.body);
    return jsonList.map((item) => Device.fromJson(item)).toList();
  }

  static Future<void> addDevice(Map<String, dynamic> data) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/devices'),
      headers: headers,
      body: jsonEncode(data),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Không thể thêm thiết bị mới');
    }
  }

  static Future<void> updateDevice(String id, Map<String, dynamic> data) async {
    final headers = await _getHeaders();
    final response = await http.patch(
      Uri.parse('$baseUrl/devices/$id'),
      headers: headers,
      body: jsonEncode(data),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Không thể cập nhật thiết bị');
    }
  }

  static Future<void> deleteDevice(String id) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$baseUrl/devices/$id'),
      headers: headers,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Không thể xóa thiết bị');
    }
  }
}
