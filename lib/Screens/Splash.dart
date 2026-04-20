import 'dart:async';
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  double logoOpacity = 0;
  double logoScale = 0.8;
  bool glow = false;

  @override
  void initState() {
    super.initState();

    // Phase 1 -> 2 (hiện logo)
    Future.delayed(const Duration(milliseconds: 800), () {
      if (!mounted) return;
      setState(() {
        logoOpacity = 1;
        logoScale = 1;
      });
    });

    // Phase 2 -> 3 (glow)
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      setState(() {
        glow = true;
      });
    });

    // Chuyển màn hình
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return; // Rất quan trọng để tránh crash app
      Navigator.pushReplacementNamed(context, '/login');
    });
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
                    child: Image.asset('assets/logo.png', width: 120),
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
