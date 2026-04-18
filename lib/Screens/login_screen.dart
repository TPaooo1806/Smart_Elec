import 'package:flutter/material.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();

  void _handleLogin() async {
    final result = await ApiService.login(
      _phoneController.text,
      _passController.text,
    );

    if (result['access_token'] != null) {
      // Đăng nhập thành công, hiện thông báo ngắn
      if (!mounted) return; // Tránh lỗi khi Widget đã bị hủy
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Đăng nhập thành công!")));

      // ĐIỀU HƯỚNG SANG TRANG HOME
      // Dùng pushReplacementNamed để xóa trang Login khỏi lịch sử,
      // tránh việc người dùng bấm nút Back bị văng lại ra màn hình đăng nhập.
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      // Hiện lỗi từ NestJS (ví dụ: "Số điện thoại hoặc mật khẩu không đúng")
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? "Lỗi đăng nhập")),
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
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _handleLogin,
              child: const Text("Đăng nhập"),
            ),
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
