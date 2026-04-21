import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import 'add_device_screen.dart';
import 'package:intl/intl.dart';

class AppliancesScreen extends StatefulWidget {
  const AppliancesScreen({super.key});

  @override
  State<AppliancesScreen> createState() => _AppliancesScreenState();
}

class _AppliancesScreenState extends State<AppliancesScreen> {
  @override
  void initState() {
    super.initState();
    // Chờ build xong mới gọi fetch data
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DeviceProvider>(context, listen: false).fetchDevices();
    });
  }

  IconData _getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'máy lạnh':
        return Icons.ac_unit;
      case 'tủ lạnh':
        return Icons.kitchen;
      case 'máy giặt':
        return Icons.local_laundry_service;
      case 'tivi':
        return Icons.tv;
      default:
        return Icons.devices_other;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF0F2F5),
      appBar: AppBar(
        title: const Text('Kho thiết bị', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xff0B1B4D),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Thêm thiết bị mới',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddDeviceScreen()),
              );
            },
          )
        ],
      ),
      body: Consumer<DeviceProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.devices.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.kitchen, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(
                    "Chưa có thiết bị nào",
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const AddDeviceScreen()),
                      );
                    },
                    icon: const Icon(Icons.add, color: Colors.white),
                    label: const Text('Thêm thiết bị đầu tiên', style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff0B1B4D),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  )
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: provider.devices.length,
            itemBuilder: (context, index) {
              final device = provider.devices[index];
              bool isMaintenanceWarning = false;
              String maintenanceText = 'Chưa thiết lập';

              if (device.nextMaintenanceDate != null) {
                final daysUntil = device.nextMaintenanceDate!.difference(DateTime.now()).inDays;
                if (daysUntil <= 15) {
                  isMaintenanceWarning = true;
                }
                maintenanceText = DateFormat('dd/MM/yyyy').format(device.nextMaintenanceDate!);
              }

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xff0B1B4D).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _getCategoryIcon(device.category),
                          color: const Color(0xff0B1B4D),
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    device.brandName,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                SizedBox(
                                  width: 32,
                                  height: 32,
                                  child: PopupMenuButton<String>(
                                    padding: EdgeInsets.zero,
                                    icon: const Icon(Icons.more_vert, size: 20, color: Colors.grey),
                                    onSelected: (value) async {
                                      if (value == 'edit') {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (context) => AddDeviceScreen(device: device)),
                                        );
                                      } else if (value == 'delete') {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Xóa thiết bị', style: TextStyle(fontWeight: FontWeight.bold)),
                                            content: const Text('Bạn có chắc chắn muốn xóa thiết bị này không? Lịch sử sửa chữa liên quan cũng sẽ bị xóa.'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(ctx, false), 
                                                child: const Text('Hủy', style: TextStyle(color: Colors.grey))
                                              ),
                                              TextButton(
                                                onPressed: () => Navigator.pop(ctx, true), 
                                                child: const Text('Xóa', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))
                                              ),
                                            ],
                                          )
                                        );
                                        if (confirm == true) {
                                          Provider.of<DeviceProvider>(context, listen: false).deleteDevice(device.id);
                                        }
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(value: 'edit', child: Text('Sửa thiết bị')),
                                      const PopupMenuItem(value: 'delete', child: Text('Xóa', style: TextStyle(color: Colors.red))),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              device.location ?? 'Không xác định',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Icon(
                                  Icons.build_circle_outlined,
                                  size: 14,
                                  color: isMaintenanceWarning ? Colors.red : Colors.grey.shade600,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Bảo trì: $maintenanceText',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isMaintenanceWarning ? Colors.red : Colors.grey.shade700,
                                    fontWeight: isMaintenanceWarning ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
