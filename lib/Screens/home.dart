import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'chat_screen.dart';
import '../services/api_service.dart'; // Đã thay storage_service → api_service
import '../models/repair_case.dart';
import 'repair_detail_screen.dart';
import 'repair_history_screen.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../providers/user_provider.dart';
import '../Widgets/quick_booking_dialog.dart';
import '../Widgets/booking_bottom_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<RepairCase> _recentRepairs = [];
  bool _isCreatingEmergencySession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadHistory();
    
    // Tải danh sách thiết bị để kiểm tra bảo trì
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DeviceProvider>(context, listen: false).fetchDevices();
    });
  }


  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      loadHistory();
    }
  }

  Future<void> loadHistory() async {
    try {
      final history = await ApiService.getHistory();
      if (mounted) {
        setState(() => _recentRepairs = history);
      }
    } catch (_) {
      if (mounted) setState(() => _recentRepairs = []);
    }
  }

  Future<void> _handleEmergencyBooking() async {
    // 1. Mở form điền nhanh
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const QuickBookingDialog(),
    );

    if (result != null && mounted) {
      setState(() => _isCreatingEmergencySession = true);
      try {
        // 2. Tạo phiên chẩn đoán "ảo" trên server để lấy sessionId
        final sessionId = await ApiService.createQuickSession(
          result['device'], 
          result['symptom']
        );
        
        if (mounted) {
          // 3. Mở thẳng BookingBottomSheet
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (context) => BookingBottomSheet(
              sessionId: sessionId,
              deviceType: result['device'],
              symptom: result['symptom'],
              onConfirm: (data) => ApiService.bookTechnician(sessionId, data),
            ),
          ).then((_) => loadHistory()); // Cập nhật lại lịch sử khi đóng
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Lỗi tạo đơn: $e"), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isCreatingEmergencySession = false);
      }
    }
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
              const HeaderSection(),
              const SizedBox(height: 20),
              const MaintenanceAlertCard(),
              const SizedBox(height: 24),
              CategoryHorizontal(
                onCategoryTap: (deviceName) {
                  if (deviceName == "Thêm") {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RepairHistoryScreen(),
                      ),
                    ).then((_) => loadHistory());
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(initialDevice: deviceName),
                      ),
                    ).then((_) => loadHistory());
                  }
                },
              ),
              const SizedBox(height: 24),
              QuickBookingCard(
                isLoading: _isCreatingEmergencySession,
                onTap: _handleEmergencyBooking,
              ),
              const SizedBox(height: 24),
              RecentRepairSection(
                repairs: _recentRepairs,
                onRefresh: loadHistory,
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
    final user = context.watch<UserProvider>().user;
    final fullName = user?.fullName ?? "Bạn";
    final avatarUrl = user?.avatarUrl;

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
            child: avatarUrl != null && avatarUrl.isNotEmpty
                ? ClipOval(
                    child: CachedNetworkImage(
                      imageUrl: avatarUrl,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      errorWidget: (context, url, error) =>
                          const Icon(Icons.person, color: Colors.grey),
                    ),
                  )
                : const Center(child: Icon(Icons.person, color: Colors.grey)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Chào $fullName 👋",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff0B1B4D),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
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
                  color: Colors.black.withValues(alpha: 0.05),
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

class MaintenanceAlertCard extends StatelessWidget {
  const MaintenanceAlertCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<DeviceProvider>(
      builder: (context, provider, child) {
        int warningCount = 0;
        final now = DateTime.now();
        
        for (var device in provider.devices) {
          if (device.nextMaintenanceDate != null) {
            final daysUntil = device.nextMaintenanceDate!.difference(now).inDays;
            if (daysUntil <= 15) {
              warningCount++;
            }
          }
        }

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
                  color: const Color(0xff0B1B4D).withValues(alpha: 0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Circuit Pattern mờ (Dùng các Icon điện tử xếp chồng)
                Positioned(
                  right: -20,
                  top: -20,
                  child: Icon(Icons.memory, size: 120, color: Colors.white.withValues(alpha: 0.05)),
                ),
                Positioned(
                  left: 60,
                  bottom: -15,
                  child: Icon(Icons.router, size: 80, color: Colors.white.withValues(alpha: 0.04)),
                ),
                Positioned(
                  right: 40,
                  bottom: -10,
                  child: Icon(Icons.settings_input_component, size: 100, color: Colors.white.withValues(alpha: 0.03)),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            warningCount > 0 ? Icons.warning_amber_rounded : Icons.check_circle_outline, 
                            color: warningCount > 0 ? Colors.orangeAccent : Colors.greenAccent,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            warningCount > 0 ? "Cảnh báo bảo trì" : "Tất cả đều ổn!",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        warningCount > 0 
                            ? "Bạn có $warningCount thiết bị sắp đến hạn bảo trì. Vui lòng kiểm tra ở Kho thiết bị."
                            : "Các thiết bị trong nhà vẫn đang hoạt động ổn định. SmartElec luôn đồng hành cùng bạn.",
                        style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
                      ),
                      const SizedBox(height: 20),
                      
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
                        color: Colors.black.withValues(alpha: 0.04),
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
            BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 5),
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

class QuickBookingCard extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onTap;

  const QuickBookingCard({
    super.key, 
    required this.isLoading, 
    required this.onTap
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [Colors.orange.shade700, Colors.orange.shade500],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.orange.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Bạn cần thợ gấp?",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Hãy đặt thợ ngay để được hỗ trợ trong 30p",
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed: isLoading ? null : onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.orange.shade700,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: isLoading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text("ĐẶT NGAY", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

