import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'providers/device_provider.dart';
import 'Screens/splash.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/main_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  // 1. Khởi tạo Flutter Engine trước khi chạy các lệnh async
  WidgetsFlutterBinding.ensureInitialized();

  // Khởi tạo Firebase cho Push Notification
  try {
    await Firebase.initializeApp();
    print("✅ Firebase initialized thành công");
  } catch (e) {
    print("❌ Lỗi khởi tạo Firebase: $e");
  }

  // 2. Load file .env một cách an toàn
  try {
    await dotenv.load(fileName: ".env");
    print("✅ Load .env thành công");
  } catch (e) {
    print("❌ Lỗi load .env (App vẫn sẽ chạy tiếp): $e");
  }

  // Khởi tạo Local Notification Service
  try {
    await NotificationService.initialize();
  } catch (e) {
    print("Lỗi khởi tạo NotificationService: $e");
  }

  // 3. Chạy App
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DeviceProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartElec',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue),
      // ĐẶT LẠI TRANG GỐC LÀ SPLASH SCREEN
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => LoginScreen(),
        '/register': (context) => RegisterScreen(),
        '/main': (context) => const MainScreen(),
      },
    );
  }
}
