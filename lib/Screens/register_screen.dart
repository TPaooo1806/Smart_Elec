// Thêm thư viện để dùng Regex dễ hơn
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  _RegisterScreenState createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController();
  final _addressController = TextEditingController();
  final _avatarController = TextEditingController(); // Mới thêm

  String _selectedGender = "Nam"; // Mặc định để tránh null
  bool _isLoading = false;
  bool _isObscure = true;

  // Regex kiểm tra tên: Không số, không ký tự đặc biệt, tối đa 30 ký tự
  final _nameRegExp = RegExp(r"^[a-zA-ZÀ-ỹ\s]{1,30}$");
  // Regex số điện thoại: 10 số, bắt đầu bằng 0
  final _phoneRegExp = RegExp(r"^0[0-9]{9}$");

  void _handleRegister() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      final result = await ApiService.register({
        "fullName": _fullNameController.text.trim(),
        "email": _emailController.text.trim(),
        "phoneNumber": _phoneController.text.trim(),
        "password": _passController.text,
        "gender": _selectedGender == "Nam" ? "MALE" : (_selectedGender == "Nữ" ? "FEMALE" : "OTHER"),
        "address": _addressController.text.isEmpty ? null : _addressController.text,
        "avatarUrl": _avatarController.text.isEmpty ? null : _avatarController.text,
      });

      setState(() => _isLoading = false);

      if (result['userId'] != null || result['id'] != null) {
        _showSnackBar("Chào mừng bạn đến với SmartElec!", Colors.green);
        Navigator.pop(context);
      } else {
        // Backend nên trả về thông báo cụ thể như "Email đã tồn tại"
        _showSnackBar(result['message'] ?? "Lỗi đăng ký", Colors.red);
      }
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color, behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0D47A1), Color(0xFF42A5F5)],
          ),
        ),
        child: Column(
          children: [
            const SizedBox(height: 50),
            const Icon(Icons.bolt_rounded, size: 70, color: Colors.white), // Đổi icon cho "điện" hơn
            const Text(
              "SmartElec",
              style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 30),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(topLeft: Radius.circular(50)),
                ),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Center(
                          child: Text("Tạo tài khoản mới", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.black54)),
                        ),
                        const SizedBox(height: 25),
                        
                        _buildField(
                          _fullNameController, "Họ và tên", Icons.person_outline, 
                          (v) => (v == null || !_nameRegExp.hasMatch(v)) ? "Tên không hợp lệ (tối đa 30 chữ, không ký tự đặc biệt)" : null
                        ),
                        
                        _buildField(
                          _emailController, "Email", Icons.email_outlined, 
                          (v) => (v == null || !v.contains("@")) ? "Email không hợp lệ" : null
                        ),
                        
                        _buildField(
                          _phoneController, "Số điện thoại", Icons.phone_android_outlined, 
                          (v) => (v == null || !_phoneRegExp.hasMatch(v)) ? "SĐT phải có 10 số và bắt đầu bằng 0" : null,
                          keyboard: TextInputType.phone
                        ),

                        // Phần chọn Giới tính kiểu Nút (Segmented)
                        const Padding(
                          padding: EdgeInsets.only(left: 8, bottom: 8),
                          child: Text("Giới tính", style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                        ),
                        Center(
                          child: SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'Nam', label: Text('Nam'), icon: Icon(Icons.male)),
                              ButtonSegment(value: 'Nữ', label: Text('Nữ'), icon: Icon(Icons.female)),
                              ButtonSegment(value: 'Khác', label: Text('Khác'), icon: Icon(Icons.transgender)),
                            ],
                            selected: {_selectedGender},
                            onSelectionChanged: (Set<String> newSelection) {
                              setState(() => _selectedGender = newSelection.first);
                            },
                            style: SegmentedButton.styleFrom(
                              selectedBackgroundColor: const Color(0xFF0D47A1),
                              selectedForegroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        _buildField(_passController, "Mật khẩu", Icons.lock_outline, (v) => v!.length < 6 ? "Mật khẩu quá ngắn" : null, isPass: true),
                        _buildField(_confirmPassController, "Xác nhận mật khẩu", Icons.lock_reset, (v) => v != _passController.text ? "Mật khẩu không khớp" : null, isPass: true),
                        
                        _buildField(_avatarController, "Link ảnh đại diện", Icons.image_outlined, null),
                        _buildField(_addressController, "Địa chỉ", Icons.map_outlined, null),
                        
                        const SizedBox(height: 20),
                        
                        // Nút Đăng ký nổi bật hơn
                        Container(
                          width: double.infinity,
                          height: 55,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: [
                              BoxShadow(color: Colors.blue.withOpacity(0.3), spreadRadius: 1, blurRadius: 8, offset: const Offset(0, 4))
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _handleRegister,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D47A1),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                              elevation: 0,
                            ),
                            child: _isLoading 
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Text("ĐĂNG KÝ NGAY", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 30),
                      ],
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

  Widget _buildField(TextEditingController ctrl, String label, IconData icon, String? Function(String?)? validator, {bool isPass = false, TextInputType keyboard = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: ctrl,
        obscureText: isPass ? _isObscure : false,
        keyboardType: keyboard,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF0D47A1)),
          suffixIcon: isPass ? IconButton(
            icon: Icon(_isObscure ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _isObscure = !_isObscure),
          ) : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Colors.blueGrey)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF0D47A1), width: 2)),
          contentPadding: const EdgeInsets.symmetric(vertical: 18),
        ),
      ),
    );
  }
}