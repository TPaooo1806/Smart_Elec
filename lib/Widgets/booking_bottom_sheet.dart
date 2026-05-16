import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import 'custom_loading_button.dart';

import '../Screens/location_picker_screen.dart';

class BookingBottomSheet extends StatefulWidget {
  final int sessionId;
  final String? deviceType;
  final String? symptom;
  final Future<void> Function(Map<String, dynamic> bookingData) onConfirm;

  const BookingBottomSheet({
    super.key,
    required this.sessionId,
    this.deviceType,
    this.symptom,
    required this.onConfirm,
  });

  @override
  State<BookingBottomSheet> createState() => _BookingBottomSheetState();
}

class _BookingBottomSheetState extends State<BookingBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _cityController;
  late TextEditingController _districtController;
  late TextEditingController _detailAddressController;
  bool _isLoading = false;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    final user = Provider.of<UserProvider>(context, listen: false).user;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _phoneController = TextEditingController(text: user?.phoneNumber ?? '');
    _cityController = TextEditingController();
    _districtController = TextEditingController();
    _detailAddressController = TextEditingController(text: user?.address ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _detailAddressController.dispose();
    super.dispose();
  }

  Future<void> _fetchLocation() async {
    // Mở màn hình chọn vị trí trên bản đồ
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const LocationPickerScreen()),
    );

    // Nếu người dùng xác nhận vị trí
    if (result != null && result is Map<String, dynamic>) {
      setState(() {
        _latitude = result['lat'];
        _longitude = result['lng'];
        _cityController.text = result['city'] ?? '';
        _districtController.text = result['district'] ?? '';
        _detailAddressController.text = result['street'] ?? '';
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("✅ Đã lấy địa chỉ từ bản đồ!"),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleConfirm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Nối địa chỉ
    final fullAddress = "${_detailAddressController.text.trim()}, ${_districtController.text.trim()}, ${_cityController.text.trim()}";

    setState(() => _isLoading = true);
    try {
      await widget.onConfirm({
        'contactName': _nameController.text.trim(),
        'contactPhone': _phoneController.text.trim(),
        'address': fullAddress,
        'latitude': _latitude,
        'longitude': _longitude,
      });
      if (mounted) Navigator.pop(context); // Đóng Sheet nếu thành công
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Đảm bảo an toàn vùng notch/keyboard của màn hình
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Thanh Handle trên cùng
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "Chi tiết yêu cầu thợ",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xff0B1B4D),
                ),
              ),
              const SizedBox(height: 16),

              // Tóm tắt sự cố (Read-only)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade100),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.build_circle,
                      color: Colors.blueAccent,
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.deviceType ?? "Thiết bị không xác định",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            widget.symptom ?? "Đã được chẩn đoán bởi AI",
                            style: TextStyle(
                              color: Colors.grey[700],
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text(
                "Thông tin liên hệ",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                validator: (v) => (v == null || v.trim().isEmpty) ? "Vui lòng nhập tên" : null,
                decoration: InputDecoration(
                  labelText: "Tên người nhận",
                  prefixIcon: const Icon(Icons.person_outline),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                validator: (v) => (v == null || v.trim().isEmpty) ? "Vui lòng nhập SĐT" : null,
                decoration: InputDecoration(
                  labelText: "Số điện thoại",
                  prefixIcon: const Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Vị trí sửa chữa",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  TextButton.icon(
                    onPressed: _fetchLocation,
                    icon: const Icon(Icons.my_location, size: 16),
                    label: const Text(
                      "Lấy vị trí từ bản đồ",
                      style: TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      validator: (v) => (v == null || v.trim().isEmpty) ? "Thiếu Tỉnh" : null,
                      decoration: InputDecoration(
                        labelText: "Tỉnh/Thành phố",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        labelStyle: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _districtController,
                      validator: (v) => (v == null || v.trim().isEmpty) ? "Thiếu Quận" : null,
                      decoration: InputDecoration(
                        labelText: "Quận/Huyện",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        labelStyle: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _detailAddressController,
                maxLines: 2,
                validator: (v) => (v == null || v.trim().isEmpty) ? "Vui lòng nhập số nhà/đường" : null,
                decoration: InputDecoration(
                  labelText: "Số nhà, tên đường, phường/xã...",
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(bottom: 20),
                    child: Icon(Icons.location_on_outlined),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: SizedBox(
                  width: double.infinity,
                  child: CustomLoadingButton(
                    text: "XÁC NHẬN & TÌM THỢ",
                    isLoading: _isLoading,
                    onPressed: _handleConfirm,
                    gradientColors: [Colors.green.shade600, Colors.green.shade400],
                  ),
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }
}
