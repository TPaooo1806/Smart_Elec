import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_elec/services/secure_storage_service.dart';
import 'package:smart_elec/services/storage_service.dart';
import 'package:smart_elec/providers/user_provider.dart';
import 'package:smart_elec/services/chat_socket_service.dart';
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
  final _secureStorage = SecureStorageService();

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
    // 1. Dọn dẹp token cũ nếu có (Migration)
    await StorageService.migrateOldToken();

    // 2. Lấy token mới từ Secure Storage
    final token = await _secureStorage.getAccessToken();

    if (token != null && !JwtDecoder.isExpired(token)) {
      // 3. Token hợp lệ -> Nạp Profile SONG SONG với thời gian hiệu ứng Splash tối thiểu
      // Kỹ thuật: Chạy đồng thời fetchProfile() và delay 800ms.
      // Ai xong sau thì mới chuyển trang → UX mượt mà, không bao giờ chờ thừa.
      await Future.wait([
        Future.delayed(const Duration(milliseconds: 800)),
        Provider.of<UserProvider>(context, listen: false).fetchProfile(),
      ]);

      if (!mounted) return;

      final user = Provider.of<UserProvider>(context, listen: false).user;
      if (user == null) {
        // Lỗi mạng hoặc Token hết hạn đột xuất -> Về Login
        if (mounted) Navigator.pushReplacementNamed(context, '/login');
        return;
      }
      // 🟢 Kết nối Socket ngay sau khi nạp profile auto-login thành công
      ChatSocketService().connect(null);

      // 4. Check role để điều hướng
      Map<String, dynamic> decodedToken = JwtDecoder.decode(token);
      String role = decodedToken['role'] ?? 'USER';

      if (role == 'TECHNICIAN') {
        Navigator.pushReplacementNamed(context, '/tech_main');
      } else {
        Navigator.pushReplacementNamed(context, '/main');
      }
    } else {
      // Không có token → Chờ hiệu ứng logo hiện xong rồi mới chuyển trang
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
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
