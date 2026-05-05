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
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();
  final _secureStorage = const FlutterSecureStorage();
  
  bool _isLoading = false;
  // Biến theo dõi xem user đang chọn đăng nhập bằng luồng nào
  bool _isTechnicianLogin = false; 
  
  final _phoneRegExp = RegExp(r"^0[0-9]{9}$");

  void _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      final result = await ApiService.login(
        _phoneController.text.trim(),
        _passController.text,
      );

      debugPrint("🔍 DEBUG LOGIN RESULT: $result");

      if (result['access_token'] != null) {
        String role = (result['role'] ?? 'USER').toString();
        debugPrint("🔍 Role nhận được: $role | Đang chọn Thợ: $_isTechnicianLogin");

        // 🛑 BỨC TƯỜNG LỬA CHẶN ROLE SAI TRƯỚC KHI LƯU TOKEN
        if (_isTechnicianLogin && role == 'USER') {
          throw Exception("Tài khoản này không có quyền Kĩ thuật viên!");
        }
        if (!_isTechnicianLogin && role == 'TECHNICIAN') {
          throw Exception("Kĩ thuật viên vui lòng chọn đúng mục để đăng nhập!");
        }

        // Vượt qua kiểm tra -> Tiến hành lưu Token
        await _secureStorage.write(
          key: 'jwt_token', // Đổi tên key cho thống nhất với TechnicianService
          value: result['access_token'],
        );

        // Cập nhật FCM
        try {
          final fcmToken = await FirebaseMessaging.instance.getToken();
          if (fcmToken != null) {
            await ApiService.updateFcmToken(
              fcmToken,
              jwtToken: result['access_token'], // Truyền trực tiếp Token vào đây
            );
          }
        } catch (e) {
          debugPrint("Lỗi cập nhật FCM sau login: $e");
        }

        if (!mounted) return;
        _showSnackBar("⚡ Đăng nhập thành công!", Colors.green);

        // Điều hướng dựa trên Role
        if (role == 'ADMIN') {
          Navigator.pushReplacementNamed(context, '/admin_dashboard');
        } else if (role == 'TECHNICIAN') {
          Navigator.pushReplacementNamed(context, '/tech_main'); 
        } else {
          Navigator.pushReplacementNamed(context, '/main');
        }
      }
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        e.toString().replaceAll('Exception: ', ''),
        Colors.redAccent,
      );
    } finally {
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
            ),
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
                        const SizedBox(height: 50),

                        // 🎯 KHUNG ĐỔI ROLE (TOGGLE BUTTON)
                        Container(
                          height: 50,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _isTechnicianLogin = false),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: !_isTechnicianLogin 
                                          ? const Color(0xFF3B82F6) 
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      "Khách hàng",
                                      style: TextStyle(
                                        color: !_isTechnicianLogin ? Colors.white : Colors.white54,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _isTechnicianLogin = true),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: _isTechnicianLogin 
                                          ? const Color(0xFF00F2FF) 
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      "Kĩ thuật viên",
                                      style: TextStyle(
                                        color: _isTechnicianLogin ? Colors.black87 : Colors.white54,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // 📞 INPUT SĐT
                        _buildLoginInput(
                          _phoneController,
                          "Số điện thoại",
                          Icons.phone_iphone_rounded,
                          (v) => (v == null || !_phoneRegExp.hasMatch(v))
                              ? "SĐT không hợp lệ"
                              : null,
                        ),
                        const SizedBox(height: 16),

                        // 🔑 INPUT PASSWORD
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

                        // 🚀 BUTTON ĐĂNG NHẬP
                        _buildMainButton("ĐĂNG NHẬP HỆ THỐNG"),

                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.pushNamed(context, '/register'),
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
