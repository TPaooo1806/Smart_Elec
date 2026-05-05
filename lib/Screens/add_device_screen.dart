import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/device_provider.dart';
import '../models/device.dart';

// ─── Design Tokens ────────────────────────────────────────────────
const _kBg = Color(0xFFF5F6FA);
const _kPrimary = Color(0xFF1A237E); // Indigo[900]
const _kSurface = Colors.white;
const _kInputFill = Color(0xFFF5F7FA);

class AddDeviceScreen extends StatefulWidget {
  final Device? device;
  const AddDeviceScreen({super.key, this.device});

  @override
  State<AddDeviceScreen> createState() => _AddDeviceScreenState();
}

class _AddDeviceScreenState extends State<AddDeviceScreen> {
  final _formKey = GlobalKey<FormState>();

  String _category = 'Tủ lạnh';
  final _brandNameController = TextEditingController();
  final _modelCodeController = TextEditingController();
  final _locationController = TextEditingController();
  final _warrantyController = TextEditingController();
  final _maintenanceController = TextEditingController();

  bool _isSaving = false;

  final List<String> _categories = ['Tủ lạnh', 'Máy lạnh', 'Máy giặt', 'Tivi', 'Khác'];

  @override
  void initState() {
    super.initState();
    if (widget.device != null) {
      final d = widget.device!;
      if (_categories.contains(d.category)) {
        _category = d.category;
      } else {
        _category = 'Khác';
      }
      _brandNameController.text = d.brandName;
      _modelCodeController.text = d.modelCode ?? '';
      _locationController.text = d.location ?? '';
      // TODO: Nếu backend/model Device có lưu warrantyMonths và maintenanceCycleMonths thì điền vào đây
      if (d.maintenanceCycleMonths != null) {
        _maintenanceController.text = d.maintenanceCycleMonths.toString();
      }
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final data = <String, dynamic>{
        'category': _category,
        'brandName': _brandNameController.text.trim(),
        'modelCode': _modelCodeController.text.trim(),
        'location': _locationController.text.trim(),
      };
      
      if (_warrantyController.text.trim().isNotEmpty) {
        data['warrantyMonths'] = int.parse(_warrantyController.text.trim());
      }
      if (_maintenanceController.text.trim().isNotEmpty) {
        data['maintenanceCycleMonths'] = int.parse(_maintenanceController.text.trim());
      }

      final provider = Provider.of<DeviceProvider>(context, listen: false);
      if (widget.device == null) {
        await provider.addNewDevice(data);
      } else {
        await provider.updateDevice(widget.device!.id, data);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.device == null ? 'Đã thêm thiết bị mới!' : 'Đã cập nhật thiết bị!',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          backgroundColor: Colors.green[700],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi: $e', style: const TextStyle(color: Colors.white)),
            backgroundColor: Colors.red[600],
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _brandNameController.dispose();
    _modelCodeController.dispose();
    _locationController.dispose();
    _warrantyController.dispose();
    _maintenanceController.dispose();
    super.dispose();
  }

  // ─── Builder Helpers ──────────────────────────────────────────────

  InputDecoration _inputDeco(String hint, IconData icon, {String? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey[400], fontSize: 15),
      prefixIcon: Icon(icon, color: Colors.grey[500], size: 22),
      suffixText: suffix,
      suffixStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
      filled: true,
      fillColor: _kInputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.blue[300]!, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.red[300]!, width: 1.5),
      ),
    );
  }

  Widget _buildLabel(String text, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: RichText(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
            color: Color(0xFF263238),
          ),
          children: [
            if (required)
              const TextSpan(text: ' *', style: TextStyle(color: Colors.red)),
          ],
        ),
      ),
    );
  }

  // ─── Main Build ───────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kSurface,
      appBar: AppBar(
        backgroundColor: _kSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Text(
          widget.device == null ? 'Thêm thiết bị mới' : 'Cập nhật thiết bị',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.black87,
            fontSize: 18,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: Colors.grey[200]),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLabel('Loại thiết bị', required: true),
              DropdownButtonFormField<String>(
                value: _category,
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                items: _categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) => setState(() => _category = val!),
                decoration: _inputDeco('Chọn loại thiết bị', Icons.devices_rounded),
              ),
              const SizedBox(height: 20),

              _buildLabel('Tên hãng / Thương hiệu', required: true),
              TextFormField(
                controller: _brandNameController,
                validator: (val) =>
                    val == null || val.trim().isEmpty ? 'Vui lòng nhập tên hãng' : null,
                decoration: _inputDeco('VD: Panasonic Inverter', Icons.business_rounded),
              ),
              const SizedBox(height: 20),

              _buildLabel('Mã máy (Model Code)'),
              TextFormField(
                controller: _modelCodeController,
                decoration: _inputDeco('VD: CU/CS-PU9XKH-8M', Icons.qr_code_rounded),
              ),
              const SizedBox(height: 20),

              _buildLabel('Vị trí lắp đặt'),
              TextFormField(
                controller: _locationController,
                decoration: _inputDeco('VD: Phòng khách, Phòng ngủ 1', Icons.location_on_outlined),
              ),
              const SizedBox(height: 24),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Bảo hành'),
                        TextFormField(
                          controller: _warrantyController,
                          keyboardType: TextInputType.number,
                          decoration: _inputDeco('VD: 24', Icons.security_rounded, suffix: 'tháng'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('Chu kỳ bảo trì'),
                        TextFormField(
                          controller: _maintenanceController,
                          keyboardType: TextInputType.number,
                          decoration: _inputDeco('VD: 6', Icons.build_circle_outlined, suffix: 'tháng'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _submitForm,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kPrimary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey[300],
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : const Text(
                      'LƯU THIẾT BỊ',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
