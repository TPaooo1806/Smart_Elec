import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();
  // Instance dùng chung để đọc/ghi token an toàn
  final _secureStorage = const FlutterSecureStorage();

  void _handleLogin() async {
    // Tạm thời tắt bàn phím khi bấm nút để UI đỡ bị giật
    FocusScope.of(context).unfocus();

    final result = await ApiService.login(
      _phoneController.text,
      _passController.text,
    );

    if (result['access_token'] != null) {
      // ✅ LƯU TOKEN VÀO SECURE STORAGE TRƯỚC KHI ĐIỀU HƯỚNG
      // Đây là bước bắt buộc để các API sau (getHistory, saveHistory)
      // có thể đọc token và gửi lên server trong header Authorization.
      await _secureStorage.write(
        key: 'access_token',
        value: result['access_token'] as String,
      );

      // Đăng nhập thành công, hiện thông báo ngắn
      if (!mounted) return; // Tránh lỗi khi Widget đã bị hủy

      // 🔥 SNACKBAR ĐÃ ĐƯỢC NÂNG CẤP THÀNH DẠNG NỔI (FLOATING)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            "Đăng nhập thành công!",
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          behavior: SnackBarBehavior.floating, // Ép SnackBar nổi lên
          backgroundColor: Colors.green.shade600, // Màu xanh lá báo thành công
          duration: const Duration(seconds: 2), // Hiện 2 giây rồi tắt
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24), // Bo góc tròn
          ),
          margin: const EdgeInsets.only(
            bottom: 30, // Cấp khoảng cách đáy để bay qua đầu nút AI
            left: 40,
            right: 40,
          ),
        ),
      );

      // ĐIỀU HƯỚNG SANG TRANG HOME
      // Dùng pushReplacementNamed để xóa trang Login khỏi lịch sử,
      // tránh việc người dùng bấm nút Back bị văng lại ra màn hình đăng nhập.
      Navigator.pushReplacementNamed(context, '/main');
    } else {
      // Hiện lỗi từ NestJS (ví dụ: "Số điện thoại hoặc mật khẩu không đúng")
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] ?? "Lỗi đăng nhập",
            textAlign: TextAlign.center,
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade600, // Đỏ báo lỗi
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          margin: const EdgeInsets.only(bottom: 30, left: 40, right: 40),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("SmartElec - Login Test")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: "Số điện thoại"),
              keyboardType: TextInputType.phone, // Tối ưu bàn phím số
            ),
            TextField(
              controller: _passController,
              decoration: const InputDecoration(labelText: "Mật khẩu"),
              obscureText: true,
            ),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 45), // Nút to dễ bấm
              ),
              onPressed: _handleLogin,
              child: const Text("Đăng nhập", style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                // Tối ưu chuyển trang Đăng ký bằng Named Route
                Navigator.pushNamed(context, '/register');
              },
              child: const Text("Chưa có tài khoản? Đăng ký ngay"),
            ),
          ],
        ),
      ),
    );
  }
}
