import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'chat_screen.dart';
import '../services/storage_service.dart';
import '../models/repair_case.dart';
import 'repair_detail_screen.dart';
import 'repair_history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  List<RepairCase> _recentRepairs = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadHistory();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Tự reload khi quay lại từ ChatScreen
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    final history = await StorageService().getRecentRepairs();
    if (mounted) {
      setState(() => _recentRepairs = history);
    }
  }

  // Mở ChatScreen và reload lịch sử khi quay về
  Future<void> _openChat() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChatScreen()),
    );
    _loadHistory(); // Reload sau khi user quay lại từ chat
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF5F5F5),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              const SizedBox(height: 10),
              HeaderSection(onSearchTap: _openChat),
              const SizedBox(height: 16),
              AiBanner(onTap: _openChat),
              const SizedBox(height: 24),
              CategoryHorizontal(
                onCategoryTap: (deviceName) {
                  if (deviceName == "Thêm") {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RepairHistoryScreen(),
                      ),
                    ).then((_) => _loadHistory());
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(initialDevice: deviceName),
                      ),
                    ).then((_) => _loadHistory());
                  }
                },
              ),
              const SizedBox(height: 24),
              RecentRepairSection(
                repairs: _recentRepairs,
                onRefresh: _loadHistory,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      bottomNavigationBar: CustomBottomNav(
        currentIndex: _currentIndex,
        onTap: (index) {
          if (index == 2) {
            _openChat();
          } else if (index == 1) {
            // Thêm logic cho Tab Lịch sử
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const RepairHistoryScreen(),
              ),
            ).then((_) => _loadHistory()); // Reload lại Home khi quay về
          } else {
            setState(() => _currentIndex = index);
          }
        },
      ),
    );
  }
}

// ─── Header ───────────────────────────────────────────────────
class HeaderSection extends StatelessWidget {
  final VoidCallback onSearchTap;
  const HeaderSection({super.key, required this.onSearchTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Image.asset(
            'assets/logo.png',
            width: 40,
            height: 40,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.electrical_services, size: 40),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: onSearchTap,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Nhập để SmartElec tư vấn...",
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Icon(
            Icons.notifications_none,
            size: 28,
            color: Color(0xff0B1B4D),
          ),
        ],
      ),
    );
  }
}

// ─── AI Banner ────────────────────────────────────────────────
class AiBanner extends StatelessWidget {
  final VoidCallback onTap;
  const AiBanner({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xff0B1B4D),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Cần sửa thiết bị?",
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Chẩn đoán nhanh bằng AI",
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: onTap,
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Text(
                    "⚡ Hỏi AI ngay ⚡",
                    style: TextStyle(
                      color: Color(0xff0B1B4D),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Category Horizontal Scroll ────────────────────────────────────────────
class CategoryHorizontal extends StatelessWidget {
  final Function(String) onCategoryTap;
  const CategoryHorizontal({super.key, required this.onCategoryTap});

  static const List<Map<String, dynamic>> items = [
    {"icon": Icons.microwave, "name": "Lò vi sóng"},
    {"icon": Icons.rice_bowl, "name": "Nồi cơm"},
    {"icon": Icons.local_drink, "name": "Ấm đun"},
    {"icon": Icons.kitchen, "name": "Máy xay"},
    {"icon": Icons.kitchen_outlined, "name": "Tủ lạnh"},
    {"icon": Icons.lightbulb_outline, "name": "Đèn"},
    {"icon": Icons.ac_unit, "name": "Máy lạnh"},
    {"icon": Icons.local_laundry_service, "name": "Máy giặt"},
    {"icon": Icons.tv, "name": "Tivi"},
    {"icon": Icons.iron, "name": "Bàn ủi"},
    {"icon": Icons.cleaning_services, "name": "Máy hút bụi"},
    {"icon": Icons.more_horiz, "name": "Thêm"},
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220, // Tăng chiều cao lên gấp đôi (khoảng 220-230) để chứa 2 hàng
      child: GridView.builder(
        scrollDirection: Axis.horizontal, // CHÍNH LÀ ĐÂY: Trượt ngang
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, // ÉP CHIA THÀNH 2 HÀNG
          mainAxisSpacing: 20, // Khoảng cách ngang giữa các cột
          crossAxisSpacing: 12, // Khoảng cách dọc giữa 2 hàng
          childAspectRatio: 1.1, // Tỉ lệ ô (tùy chỉnh để icon và chữ cân đối)
        ),
        itemBuilder: (context, index) {
          final item = items[index];
          return GestureDetector(
            onTap: () => onCategoryTap(item["name"]),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    item["icon"],
                    color: const Color(0xff0B1B4D),
                    size: 26,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item["name"],
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── Recent Repair Section ────────────────────────────────────
class RecentRepairSection extends StatelessWidget {
  final List<RepairCase> repairs;
  final VoidCallback onRefresh;

  const RecentRepairSection({
    super.key,
    required this.repairs,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Ca sửa chữa gần đây",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                GestureDetector(
                  // Thêm GestureDetector ở đây
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const RepairHistoryScreen(),
                      ),
                    );
                  },
                  child: const Text(
                    "Xem tất cả →",
                    style: TextStyle(
                      color: Colors.blue,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Empty state
            if (repairs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Icon(Icons.history, size: 40, color: Colors.grey.shade400),
                    const SizedBox(height: 8),
                    Text(
                      "Chưa có lịch sử chẩn đoán",
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

            // Hiển thị tối đa 3 ca gần nhất
            ...repairs.take(3).map((item) => _buildRepairItem(item, context)),
          ],
        ),
      ),
    );
  }

  Widget _buildRepairItem(RepairCase item, BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RepairDetailScreen(repairCase: item),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 5),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                item.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Row(
              children: [
                Text(
                  DateFormat('dd/MM HH:mm').format(item.date),
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right,
                  color: Colors.grey.shade400,
                  size: 18,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Bottom Nav ───────────────────────────────────────────────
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
    return Container(
      padding: const EdgeInsets.only(bottom: 24, top: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, -5),
          ),
        ],
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildNavItem(icon: Icons.home_filled, label: "Trang chủ", index: 0),
          _buildNavItem(icon: Icons.history, label: "Lịch sử", index: 1),
          _buildNavItem(icon: Icons.auto_awesome, label: "SmartElec", index: 2),
          _buildNavItem(icon: Icons.menu_book, label: "Cẩm nang", index: 3),
          _buildNavItem(icon: Icons.person, label: "Cá nhân", index: 4),
        ],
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
    final inactiveColor = Colors.grey.shade400;

    return GestureDetector(
      onTap: () => onTap(index),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 65,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? activeColor : inactiveColor,
              size: isSelected ? 28 : 26,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : inactiveColor,
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
