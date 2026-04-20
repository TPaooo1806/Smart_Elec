import 'package:flutter/material.dart';
import '../services/api_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  _RegisterScreenState createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController();

  void _handleRegister() async {
    // 1. Kiểm tra logic cơ bản trước khi gọi API
    if (_passController.text != _confirmPassController.text) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Mật khẩu nhập lại không khớp!")));
      return;
    }

    // 2. Gọi API đến NestJS
    final result = await ApiService.register(
      _phoneController.text,
      _passController.text,
    );

    // 3. Xử lý kết quả trả về từ Backend
    if (result['userId'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Đăng ký thành công! Hãy đăng nhập.")),
      );
      // Đăng ký xong thì quay lại trang Login
      Navigator.pop(context);
    } else {
      // Hiện lỗi từ NestJS (Ví dụ: "Số điện thoại này đã được đăng ký!")
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result['message'] ?? "Lỗi đăng ký")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("SmartElec - Đăng ký")),
      body: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: _phoneController,
              decoration: InputDecoration(labelText: "Số điện thoại"),
              keyboardType: TextInputType.phone,
            ),
            TextField(
              controller: _passController,
              decoration: InputDecoration(labelText: "Mật khẩu"),
              obscureText: true,
            ),
            TextField(
              controller: _confirmPassController,
              decoration: InputDecoration(labelText: "Nhập lại mật khẩu"),
              obscureText: true,
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _handleRegister,
              child: Text("Đăng ký ngay"),
            ),
          ],
        ),
      ),
    );
  }
}
