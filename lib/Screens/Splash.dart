import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jwt_decoder/jwt_decoder.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  double logoOpacity = 0;
  double logoScale = 0.8;
  bool glow = false;
  final _storage = const FlutterSecureStorage();

  @override
  void initState() {
    super.initState();

    // Hiệu ứng logo
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      setState(() {
        logoOpacity = 1;
        logoScale = 1;
      });
    });

    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      setState(() {
        glow = true;
      });
    });

    // Logic Tự động đăng nhập & Điều hướng
    _handleNavigation();
  }

  Future<void> _handleNavigation() async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;

    final token = await _storage.read(key: 'jwt_token');

    if (token != null && !JwtDecoder.isExpired(token)) {
      // Token hợp lệ -> Check role để vào đúng màn hình
      Map<String, dynamic> decodedToken = JwtDecoder.decode(token);
      String role = decodedToken['role'] ?? 'USER';

      if (role == 'TECHNICIAN') {
        Navigator.pushReplacementNamed(context, '/tech_main');
      } else {
        Navigator.pushReplacementNamed(context, '/main');
      }
    } else {
      // Không có token hoặc hết hạn -> Vào Login
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5), // Nền xám nhạt
      body: SafeArea(
        child: SizedBox(
          width: double.infinity, // Ép chiều ngang giãn toàn màn hình
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment:
                CrossAxisAlignment.center, // Căn giữa các thành phần con
            children: [
              const Spacer(), // Đẩy cụm logo ra giữa
              /// LOGO
              AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                decoration: BoxDecoration(
                  shape: BoxShape
                      .circle, // Giúp viền sáng toả tròn, không bị vuông góc
                  boxShadow: glow
                      ? [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.5),
                            blurRadius: 40, // Tăng blur để sáng mềm mại hơn
                            spreadRadius: 10,
                          ),
                        ]
                      : [],
                ),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 600),
                  opacity: logoOpacity,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 600),
                    scale: logoScale,
                    child: Image.asset('assets/logo.png', width: 200),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              /// TITLE
              const Text(
                "SmartElec",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(
                    0xFFFBC02D,
                  ), // Mã màu hex chuẩn thay vì Colors.yellow chói
                ),
              ),
              const SizedBox(height: 8),

              const Text(
                "AI Repair Assistant",
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.blueAccent,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const Spacer(), // Đẩy chữ "Đang khởi động..." xuống đáy
              /// LOADING
              const Padding(
                padding: EdgeInsets.only(bottom: 30),
                child: Text(
                  "Đang khởi động...",
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
