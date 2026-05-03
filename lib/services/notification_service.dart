import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter/foundation.dart';
import 'api_service.dart';

// Hàm xử lý thông báo khi app ở Background hoặc bị Terminated (Phải để top-level)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print("📩 Nhận thông báo Background: ${message.messageId}");
  // Lưu ý: Không nên dùng _notificationsPlugin ở đây trừ khi bạn khởi tạo lại nó bên trong hàm này
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    tz.initializeTimeZones();
    // Đặt múi giờ mặc định để tz.local không bị lỗi
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await _notificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Handle notification tap here if needed
      },
    );

    // Yêu cầu quyền gửi thông báo trên Android 13+
    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    // Khởi tạo Firebase Messaging
    await _initFCM();
  }

  static Future<void> _initFCM() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    // 1. Xin quyền (Chủ yếu cho iOS, Android 13 đã xin ở trên nhưng gọi thêm cho chắc)
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    print('🔔 User granted permission: ${settings.authorizationStatus}');

    // 2. Lấy FCM Token để gửi từ Backend
    String? token = await messaging.getToken();
    print('🔑 FCM Token: $token');

    if (token != null) {
      // Gửi token lên server nếu user đã đăng nhập
      ApiService.updateFcmToken(token);
    }

    // 3. Xử lý khi App đang mở (Foreground)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('📩 Nhận thông báo Foreground: ${message.notification?.title}');
      
      if (message.notification != null) {
        // Dùng chính Local Notifications để hiện popup khi đang mở app
        showNewMessageNotification(
          message.notification!.title ?? "Thông báo mới",
          message.notification!.body ?? "",
        );
      }
    });

    // 4. Đăng ký background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }

  // Hiển thị thông báo khi có tin nhắn mới
  static Future<void> showNewMessageNotification(String title, String body) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'chat_messages_v2', // id mới để reset cài đặt channel của Android
          'Tin nhắn mới', // name
          channelDescription: 'Thông báo khi có tin nhắn mới',
          importance: Importance.max,
          priority: Priority.high,
          showWhen: true,
          ticker: 'Bạn có tin nhắn mới',
        );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await _notificationsPlugin.show(
      id: DateTime.now().millisecond, // ID ngẫu nhiên để không ghi đè
      title: title,
      body: body,
      notificationDetails: platformChannelSpecifics,
    );
  }

  // Tự động lên lịch nhắc nhở bảo trì cho một thiết bị
  static Future<void> scheduleDeviceMaintenance(dynamic device) async {
    if (device.nextMaintenanceDate == null) return;
    
    DateTime maintenanceDay = device.nextMaintenanceDate!;
    // Mặc định nhắc vào lúc 8h sáng ngày bảo trì
    DateTime scheduleTime = DateTime(maintenanceDay.year, maintenanceDay.month, maintenanceDay.day, 8, 0, 0);

    // Nếu ngày hẹn đã qua (hoặc là hôm nay nhưng đã qua 8h sáng)
    if (scheduleTime.isBefore(DateTime.now())) {
      // Đang trong hạn 15 ngày cận kề -> Báo ngay sau 5 giây để test thực tế!
      if (maintenanceDay.difference(DateTime.now()).inDays.abs() <= 15) {
        scheduleTime = DateTime.now().add(const Duration(seconds: 5));
      } else {
        return; // Đã quá hạn lâu rồi thì thôi không báo nữa
      }
    }

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'maintenance_alerts', 
      'Nhắc nhở bảo trì', 
      channelDescription: 'Kênh thông báo nhắc nhở bảo trì thiết bị',
      importance: Importance.max,
      priority: Priority.high,
    );

    int notifId = device.id.hashCode;

    await _notificationsPlugin.zonedSchedule(
      id: notifId,
      title: 'SmartElec - Cảnh báo bảo trì 🛠️',
      body: 'Thiết bị ${device.brandName ?? "của bạn"} đã đến hạn kiểm tra định kỳ. Hãy xem chi tiết trong Kho Thiết Bị nhé!',
      scheduledDate: tz.TZDateTime.from(scheduleTime, tz.local),
      notificationDetails: const NotificationDetails(android: androidDetails),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
