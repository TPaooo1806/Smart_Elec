import 'package:flutter/material.dart';
import 'home.dart';
import 'messages_screen.dart';
import 'appliances_screen.dart';
import 'profile_screen.dart';
import 'chat_screen.dart';
import '../services/notification_service.dart';
import '../services/location_service.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  final GlobalKey<HomeScreenState> _homeKey = GlobalKey<HomeScreenState>();

  // Dùng IndexedStack để giữ nguyên trạng thái của các tab khi chuyển qua lại
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    // Tự động cập nhật tọa độ cho khách hàng khi vào app
    LocationService.updateStatus();
    // Kiểm tra thông báo chờ (Deep Link Grab style)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.checkPendingNotification();
    });
    _screens = [
      HomeScreen(key: _homeKey),
      const MessagesScreen(),
      const SizedBox(), // Chỗ trống cho Nút nổi AI
      const AppliancesScreen(),
      const ProfileScreen(),
    ];
  }

  Future<void> _openAIChat() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChatScreen()),
    );
    // Khi người dùng bấm nút back (trở về) từ ChatScreen, code sẽ tiếp tục ở đây.
    // Gọi hàm loadHistory() của HomeScreen để tải lại danh sách
    _homeKey.currentState?.loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // extendBody giúp Body tràn xuống dưới Navbar, giữ FAB cố định không bị SnackBar đẩy lên
      extendBody: true, 
      // IndexedStack giúp chuyển tab không bị load lại trang từ đầu
      body: IndexedStack(index: _currentIndex, children: _screens),

      // Nút Nổi AI (Luôn hiện trên mọi Tab)
      floatingActionButton: FloatingActionButton(
        onPressed: _openAIChat,
        backgroundColor: const Color(0xffFF9800),
        elevation: 6,
        shape: const CircleBorder(), // Dùng CircleBorder cho đẹp và đồng bộ
        child: const Icon(Icons.auto_awesome, color: Colors.white, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      // Thanh Navbar
      bottomNavigationBar: CustomBottomNav(
        currentIndex: _currentIndex,
        onTap: (index) {
          if (index != 2) {
            // Bỏ qua index 2 vì nó là nút AI
            setState(() {
              _currentIndex = index;
            });
          }
        },
      ),
    );
  }
}

// ─── Component Navbar ──────────────────────────────────────────────
class CustomBottomNav extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

 @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: Colors.white,
      height: 80, // Tăng nhẹ lên 80 để Icon 28px của bạn có chỗ "thở"
      padding: EdgeInsets.zero, // Quan trọng: Triệt tiêu padding mặc định
      shape: const CircularNotchedRectangle(),
      notchMargin: 8.0,
      elevation: 15,
      child: SafeArea( // Bọc SafeArea bên trong child của BottomAppBar
        top: false, 
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(icon: Icons.home_filled, label: "Trang chủ", index: 0),
            _buildNavItem(icon: Icons.chat_bubble_outline, label: "Tin nhắn", index: 1),
            const SizedBox(width: 48), // Chừa chỗ cho nút nổi
            _buildNavItem(icon: Icons.menu_book, label: "Kho thiết bị", index: 3),
            _buildNavItem(icon: Icons.person, label: "Cá nhân", index: 4),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
  required IconData icon,
  required String label,
  required int index,
}) {
  final isSelected = currentIndex == index;
  const activeColor = Color(0xff0B1B4D);
  final inactiveColor = Color(0xffBDBDBD); // Dùng màu xám cụ thể thay vì shade400

  return Expanded( // Dùng Expanded thay cho SizedBox(width: 65) để chia đều theo màn hình
    child: GestureDetector(
      onTap: () => onTap(index),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min, // Cực kỳ quan trọng để không chiếm hết chiều cao
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer( // Thêm hiệu ứng mượt mà khi đổi size icon
            duration: const Duration(milliseconds: 200),
            child: Icon(
              icon,
              color: isSelected ? activeColor : inactiveColor,
              size: isSelected ? 28 : 24,
            ),
          ),
          const SizedBox(height: 2), // Giảm nhẹ khoảng cách để an toàn hơn
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : inactiveColor,
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    ),
  );
}
}
