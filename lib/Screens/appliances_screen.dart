import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import 'add_device_screen.dart';

// ─── Design Tokens ────────────────────────────────────────────────
const _kBg         = Color(0xFFF5F6FA);
const _kPrimary    = Color(0xFF1A237E);  // Indigo[900]
const _kSurface    = Colors.white;

class AppliancesScreen extends StatefulWidget {
  const AppliancesScreen({super.key});

  @override
  State<AppliancesScreen> createState() => _AppliancesScreenState();
}

class _AppliancesScreenState extends State<AppliancesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DeviceProvider>(context, listen: false).fetchDevices();
    });
  }

  // ─── Helpers ──────────────────────────────────────────────────────

  _DeviceStyle _getDeviceStyle(String category) {
    final c = category.toLowerCase();
    if (c.contains('lạnh') || c.contains('điều hòa')) {
      return _DeviceStyle(Icons.ac_unit_rounded, const Color(0xFF0288D1), const Color(0xFFE1F5FE));
    }
    if (c.contains('tủ lạnh')) {
      return _DeviceStyle(Icons.kitchen_rounded, const Color(0xFF00897B), const Color(0xFFE0F2F1));
    }
    if (c.contains('giặt')) {
      return _DeviceStyle(Icons.local_laundry_service_rounded, const Color(0xFF7B1FA2), const Color(0xFFF3E5F5));
    }
    if (c.contains('tivi') || c.contains('ti vi')) {
      return _DeviceStyle(Icons.tv_rounded, const Color(0xFFE53935), const Color(0xFFFFEBEE));
    }
    if (c.contains('quạt')) {
      return _DeviceStyle(Icons.wind_power_rounded, const Color(0xFF0097A7), const Color(0xFFE0F7FA));
    }
    if (c.contains('bếp') || c.contains('lò')) {
      return _DeviceStyle(Icons.microwave_rounded, const Color(0xFFE65100), const Color(0xFFFFF3E0));
    }
    if (c.contains('nước') || c.contains('bình')) {
      return _DeviceStyle(Icons.water_drop_rounded, const Color(0xFF1565C0), const Color(0xFFE3F2FD));
    }
    return _DeviceStyle(Icons.electrical_services_rounded, const Color(0xFF455A64), const Color(0xFFECEFF1));
  }

  _MaintenanceStatus _getMaintenance(DateTime? date) {
    if (date == null) return _MaintenanceStatus.unknown;
    final diff = date.difference(DateTime.now()).inDays;
    if (diff < 0)  return _MaintenanceStatus.overdue;
    if (diff <= 7) return _MaintenanceStatus.soon;
    return _MaintenanceStatus.good;
  }

  void _navigateToAdd() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddDeviceScreen()),
    );
  }

  // ─── Build ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: Consumer<DeviceProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: _kPrimary),
            );
          }
          if (provider.devices.isEmpty) return _buildEmptyState();
          return _buildList(provider);
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _kSurface,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
      title: const Text(
        'Kho thiết bị',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 20,
          color: Color(0xFF1A1A2E),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: TextButton.icon(
            onPressed: _navigateToAdd,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Thêm', style: TextStyle(fontWeight: FontWeight.w600)),
            style: TextButton.styleFrom(
              foregroundColor: _kPrimary,
              backgroundColor: const Color(0xFFE8EAF6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: Colors.grey[200]),
      ),
    );
  }

  Widget _buildList(DeviceProvider provider) {
    return RefreshIndicator(
      onRefresh: provider.fetchDevices,
      color: _kPrimary,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        itemCount: provider.devices.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          return _buildDeviceCard(provider.devices[index], provider);
        },
      ),
    );
  }

  Widget _buildDeviceCard(dynamic device, DeviceProvider provider) {
    final style   = _getDeviceStyle(device.category ?? '');
    final status  = _getMaintenance(device.nextMaintenanceDate);
    final isOverdue = status == _MaintenanceStatus.overdue;

    // Ẩn location nếu null / rỗng / "Không xác định"
    final loc = device.location?.toString().trim() ?? '';
    final showLoc = loc.isNotEmpty && loc.toLowerCase() != 'không xác định';

    // Tên hiển thị = brandName + category
    final displayName = '${device.brandName ?? ''} ${device.category ?? ''}'.trim();

    return Container(
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.055),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
        border: isOverdue
            ? Border.all(color: Colors.red.withOpacity(0.3))
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Device Icon ────────────────────────────────────
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: style.bgColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(style.icon, color: style.iconColor, size: 26),
                ),
                const SizedBox(width: 14),

                // ── Info ───────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Color(0xFF1A1A2E),
                          height: 1.2,
                        ),
                      ),
                      if (showLoc) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined, size: 13, color: Colors.grey[500]),
                            const SizedBox(width: 3),
                            Text(
                              loc,
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      _buildStatusBadge(status, device.nextMaintenanceDate),
                    ],
                  ),
                ),

                // ── Menu ───────────────────────────────────────────
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.more_vert, size: 20, color: Colors.grey[500]),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onSelected: (value) => _onMenuSelected(value, device, provider),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(children: [
                        Icon(Icons.edit_outlined, size: 18, color: Colors.blueGrey),
                        SizedBox(width: 10),
                        Text('Chỉnh sửa'),
                      ]),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(children: [
                        Icon(Icons.delete_outline_rounded, size: 18, color: Colors.red),
                        SizedBox(width: 10),
                        Text('Xóa', style: TextStyle(color: Colors.red)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),

            // ── CTA: Gọi thợ (chỉ hiện khi quá hạn hoặc sắp tới hạn) ─────────────
            if (isOverdue || status == _MaintenanceStatus.soon) ...[
              const SizedBox(height: 10),
              Divider(height: 1, color: isOverdue ? Colors.red.withOpacity(0.15) : Colors.orange.withOpacity(0.15)),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () => _markAsMaintained(device, provider),
                    icon: const Icon(Icons.check_circle_rounded, size: 16),
                    label: const Text('Đã bảo trì', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.green[700],
                      backgroundColor: Colors.green[50],
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () {
                      // TODO: navigate to booking
                      HapticFeedback.mediumImpact();
                    },
                    icon: const Icon(Icons.build_rounded, size: 14),
                    label: const Text('Gọi thợ', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isOverdue ? Colors.red[700] : Colors.orange[800],
                      side: BorderSide(color: isOverdue ? Colors.red[300]! : Colors.orange[300]!),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(_MaintenanceStatus status, DateTime? date) {
    switch (status) {
      case _MaintenanceStatus.overdue:
        return _badge(
          '🔴  Quá hạn bảo trì',
          Colors.red[700]!,
          Colors.red[50]!,
          Colors.red[200]!,
        );
      case _MaintenanceStatus.soon:
        return _badge(
          '🟡  Sắp đến hạn bảo trì',
          Colors.orange[800]!,
          Colors.orange[50]!,
          Colors.orange[200]!,
        );
      case _MaintenanceStatus.good:
        return _badge(
          '🟢  Đang hoạt động tốt',
          Colors.green[700]!,
          Colors.green[50]!,
          Colors.green[200]!,
        );
      case _MaintenanceStatus.unknown:
        return Text(
          'Chưa đặt lịch bảo trì',
          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
        );
    }
  }

  Widget _badge(String label, Color text, Color bg, Color border) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, color: text, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                color: const Color(0xFFE8EAF6),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.devices_other_rounded,
                size: 54,
                color: Color(0xFF9FA8DA),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Kho thiết bị trống',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A1A2E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Thêm thiết bị để theo dõi lịch bảo trì và nhận cảnh báo kịp thời.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: Colors.grey[600], height: 1.5),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _navigateToAdd,
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: const Text(
                  'Thêm thiết bị đầu tiên',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Handlers ────────────────────────────────────────────────────

  Future<void> _onMenuSelected(String value, dynamic device, DeviceProvider provider) async {
    if (value == 'edit') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AddDeviceScreen(device: device)),
      );
    } else if (value == 'delete') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Xóa thiết bị?', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Text(
            'Thiết bị và lịch sử liên quan sẽ bị xóa vĩnh viễn.',
            style: TextStyle(color: Colors.grey[700]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Xóa'),
            ),
          ],
        ),
      );
      if (confirm == true && mounted) {
        Provider.of<DeviceProvider>(context, listen: false).deleteDevice(device.id);
      }
    }
  }

  Future<void> _markAsMaintained(dynamic device, DeviceProvider provider) async {
    HapticFeedback.mediumImpact();
    final int cycle = device.maintenanceCycleMonths ?? 6; // Mặc định 6 tháng nếu chưa set
    final newDate = DateTime.now().add(Duration(days: 30 * cycle));
    
    try {
      await provider.updateDevice(device.id, {
        'nextMaintenanceDate': newDate.toIso8601String(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã reset! Lịch bảo trì tiếp theo vào ${newDate.day}/${newDate.month}/${newDate.year}'),
            backgroundColor: Colors.green[700],
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}

// ─── Private Models ───────────────────────────────────────────────

class _DeviceStyle {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  const _DeviceStyle(this.icon, this.iconColor, this.bgColor);
}

enum _MaintenanceStatus { overdue, soon, good, unknown }
