import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'chat_screen.dart';
import '../services/api_service.dart'; // Đã thay storage_service → api_service
import '../models/repair_case.dart';
import 'repair_detail_screen.dart';
import 'repair_history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    try {
      final history = await ApiService.getHistory();
      if (mounted) {
        setState(() => _recentRepairs = history);
      }
    } catch (_) {
      // Gọi API thất bại (chưa login, mất kết nối...)
      // Giữ danh sách rỗng, không crash UI
      if (mounted) setState(() => _recentRepairs = []);
    }
  }

  Future<void> _openChat() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChatScreen()),
    );
    _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF5F5F5),
      // Bỏ hết FloatingActionButton và BottomNavigationBar ở đây đi
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              const SizedBox(height: 10),
              const HeaderSection(),
              const SizedBox(height: 20),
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
              const SizedBox(height: 100), // Khoảng trống cho dễ cuộn
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Gắn lại các Class Component phụ trợ (Header, AiBanner, Category, RecentRepair) ───
// BẠN DÁN CÁC WIDGET: HeaderSection, AiBanner, CategoryHorizontal, RecentRepairSection Ở ĐÂY NHƯ CŨ (Mình lược bớt để code không bị quá dài)

class HeaderSection extends StatelessWidget {
  const HeaderSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.grey.shade300,
              border: Border.all(color: const Color(0xff0B1B4D), width: 2),
            ),
            child: const Center(child: Icon(Icons.person, color: Colors.grey)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Chào Thái Bảo 👋",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff0B1B4D),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  "Hôm nay thiết bị nhà bạn thế nào?",
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              Icons.notifications_none,
              size: 26,
              color: Color(0xff0B1B4D),
            ),
          ),
        ],
      ),
    );
  }
}

class AiBanner extends StatelessWidget {
  final VoidCallback onTap;
  const AiBanner({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xff0B1B4D), Color(0xff1A3673)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff0B1B4D).withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -20,
              top: -20,
              child: Icon(
                Icons.memory,
                size: 120,
                color: Colors.white.withOpacity(0.05),
              ),
            ),
            Positioned(
              left: 60,
              bottom: -15,
              child: Icon(
                Icons.electrical_services,
                size: 80,
                color: Colors.white.withOpacity(0.04),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Cần sửa thiết bị?",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Chẩn đoán nhanh bằng AI siêu tốc",
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  GestureDetector(
                    onTap: onTap,
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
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
          ],
        ),
      ),
    );
  }
}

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
      height: 220,
      child: GridView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 20,
          crossAxisSpacing: 12,
          childAspectRatio: 1.1,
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
