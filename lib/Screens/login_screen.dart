import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../services/api_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // GIỮ NGUYÊN LOGIC
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();
  final _secureStorage = const FlutterSecureStorage();
  bool _isLoading = false;
  final _phoneRegExp = RegExp(r"^0[0-9]{9}$");

  void _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    // 1. Bật vòng xoay
    setState(() => _isLoading = true);

    // 2. Bắt đầu gọi API trong khối try-catch
    try {
      final result = await ApiService.login(
        _phoneController.text.trim(),
        _passController.text,
      );

      // Nếu không có lỗi, code sẽ chạy xuống đây
      if (result['access_token'] != null) {
        await _secureStorage.write(
          key: 'access_token',
          value: result['access_token'],
        );

        // CẬP NHẬT FCM TOKEN NGAY SAU KHI ĐĂNG NHẬP THÀNH CÔNG
        try {
          final fcmToken = await FirebaseMessaging.instance.getToken();
          if (fcmToken != null) {
            await ApiService.updateFcmToken(fcmToken);
          }
        } catch (e) {
          debugPrint("Lỗi cập nhật FCM sau login: $e");
        }

        String role = result['role'] ?? 'USER';
        if (!mounted) return;
        _showSnackBar("⚡ Hệ thống đã sẵn sàng!", Colors.green);
        if (role == 'ADMIN') {
          Navigator.pushReplacementNamed(context, '/admin_dashboard');
        } else {
          Navigator.pushReplacementNamed(context, '/main');
        }
      }
    } catch (e) {
      // 3. NẾU CÓ LỖI (SĐT sai, chưa đăng ký...): Nhảy vào đây hứng lỗi và báo đỏ
      if (!mounted) return;
      _showSnackBar(
        e.toString().replaceAll('Exception: ', ''),
        Colors.redAccent,
      );
    } finally {
      // 4. BẮT BUỘC CHẠY: Dù thành công hay thất bại cũng phải tắt vòng xoay
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F1A),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: NetworkImage(
              "https://www.transparenttextures.com/patterns/dark-matter.png",
            ), // Hiệu ứng texture ẩn
            opacity: 0.1,
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        const Spacer(),
                        // Logo Container với hiệu ứng phát sáng nhẹ
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6).withOpacity(0.1),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF3B82F6).withOpacity(0.2),
                            ),
                          ),
                          child: Image.asset(
                            'assets/logo.png',
                            width: 120,
                            height: 120,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          "SmartElec AI",
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 2,
                          ),
                        ),
                        Text(
                          "Hệ Thống Chẩn Đoán",
                          style: TextStyle(
                            color: const Color(0xFF00F2FF).withOpacity(0.7),
                            letterSpacing: 4,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 60),

                        _buildLoginInput(
                          _phoneController,
                          "Số điện thoại",
                          Icons.phone_iphone_rounded,
                          (v) => (v == null || !_phoneRegExp.hasMatch(v))
                              ? "SĐT không hợp lệ"
                              : null,
                        ),

                        const SizedBox(height: 16),

                        _buildLoginInput(
                          _passController,
                          "Mật khẩu",
                          Icons.lock_open_rounded,
                          (v) => (v == null || v.isEmpty)
                              ? "Vui lòng nhập mật khẩu"
                              : null,
                          isPass: true,
                        ),

                        const SizedBox(height: 40),

                        _buildMainButton("ĐĂNG NHẬP HỆ THỐNG"),

                        const Spacer(),
                        TextButton(
                          onPressed: () =>
                              Navigator.pushNamed(context, '/register'),
                          child: RichText(
                            text: const TextSpan(
                              text: "Người dùng mới? ",
                              style: TextStyle(color: Colors.white38),
                              children: [
                                TextSpan(
                                  text: "Đăng ký ngay",
                                  style: TextStyle(
                                    color: Color(0xFF00F2FF),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoginInput(
    TextEditingController ctrl,
    String label,
    IconData icon,
    String? Function(String?)? validator, {
    bool isPass = false,
  }) {
    return TextFormField(
      controller: ctrl,
      obscureText: isPass,
      validator: validator,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white38),
        prefixIcon: Icon(icon, color: const Color(0xFF3B82F6), size: 22),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.white10),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
        ),
      ),
    );
  }

  Widget _buildMainButton(String text) {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFF3B82F6), Color(0xFF00F2FF)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3B82F6).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : Text(
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
      ),
    );
  }
}
