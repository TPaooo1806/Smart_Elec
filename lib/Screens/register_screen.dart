import 'package:flutter/material.dart';
import '../services/api_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  _RegisterScreenState createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // GIỮ NGUYÊN LOGIC CỦA BẠN
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController();
  final _addressController = TextEditingController();
  final _avatarController = TextEditingController();

  String _selectedGender = "Nam";
  bool _isLoading = false;
  bool _isObscure = true;

  final _nameRegExp = RegExp(r"^[a-zA-ZÀ-ỹ\s]{1,30}$");
  final _phoneRegExp = RegExp(r"^0[0-9]{9}$");

  // Bảng màu High-Contrast
  final Color bgDark = const Color(0xFF0B0F1A); // Đen sâu tạo độ nổi
  final Color neonBlue = const Color(0xFF00F2FF); // Xanh Neon phát sáng
  final Color electricBlue = const Color(0xFF3B82F6);
  final Color accentAmber = const Color(0xFFF59E0B);

  void _handleRegister() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        final result = await ApiService.register({
          "fullName": _fullNameController.text.trim(),
          "email": _emailController.text.trim(),
          "phoneNumber": _phoneController.text.trim(),
          "password": _passController.text,
          "gender": _selectedGender == "Nam"
              ? "MALE"
              : (_selectedGender == "Nữ" ? "FEMALE" : "OTHER"),
          "address": _addressController.text.isEmpty
              ? null
              : _addressController.text,
          "avatarUrl": _avatarController.text.isEmpty
              ? null
              : _avatarController.text,
        });

        if (result['userId'] != null || result['id'] != null) {
          if (!mounted) return;
          _showSnackBar("Chào mừng bạn đến với SmartElec!", Colors.green);
          Navigator.pop(context);
        }
      } catch (e) {
        // Hứng lỗi (SĐT đã tồn tại, lỗi server...)
        if (!mounted) return;
        _showSnackBar(e.toString().replaceAll('Exception: ', ''), Colors.red);
      } finally {
        // Tắt vòng xoay
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.arrow_back_ios,
                    color: Colors.white70,
                    size: 20,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      "Tham gia\nSmartElec",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Icon(
                        Icons.bolt_rounded,
                        color: accentAmber,
                        size: 40,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  "Giải pháp AI tối ưu thiết bị điện",
                  style: TextStyle(color: Colors.white54, fontSize: 16),
                ),

                const SizedBox(height: 40),

                _buildSectionLabel("THÔNG TIN CƠ BẢN"),
                _buildField(
                  _fullNameController,
                  "Họ và tên",
                  Icons.person_rounded,
                  (v) => (v == null || !_nameRegExp.hasMatch(v))
                      ? "Tên không hợp lệ"
                      : null,
                ),

                _buildField(
                  _emailController,
                  "Email",
                  Icons.alternate_email_rounded,
                  (v) => (v == null || !v.contains("@"))
                      ? "Email không hợp lệ"
                      : null,
                ),

                _buildField(
                  _phoneController,
                  "Số điện thoại",
                  Icons.phone_iphone_rounded,
                  (v) => (v == null || !_phoneRegExp.hasMatch(v))
                      ? "SĐT phải 10 số, bắt đầu bằng 0"
                      : null,
                  keyboard: TextInputType.phone,
                ),

                const SizedBox(height: 20),
                _buildGenderSelector(),

                const SizedBox(height: 30),
                _buildSectionLabel("BẢO MẬT & KHÁC"),
                _buildField(
                  _passController,
                  "Mật khẩu",
                  Icons.lock_rounded,
                  (v) => v!.length < 6 ? "Tối thiểu 6 ký tự" : null,
                  isPass: true,
                ),
                _buildField(
                  _confirmPassController,
                  "Xác nhận mật khẩu",
                  Icons.shield_rounded,
                  (v) =>
                      v != _passController.text ? "Mật khẩu không khớp" : null,
                  isPass: true,
                ),

                _buildField(
                  _addressController,
                  "Địa chỉ",
                  Icons.location_on_rounded,
                  null,
                ),

                const SizedBox(height: 40),
                _buildMainButton("ĐĂNG KÝ TÀI KHOẢN"),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        text,
        style: TextStyle(
          color: neonBlue.withOpacity(0.8),
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildField(
    TextEditingController ctrl,
    String hint,
    IconData icon,
    String? Function(String?)? validator, {
    bool isPass = false,
    TextInputType keyboard = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: ctrl,
        obscureText: isPass ? _isObscure : false,
        keyboardType: keyboard,
        validator: validator,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white24),
          prefixIcon: Icon(icon, color: Colors.white38, size: 22),
          suffixIcon: isPass
              ? IconButton(
                  icon: Icon(
                    _isObscure ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white38,
                  ),
                  onPressed: () => setState(() => _isObscure = !_isObscure),
                )
              : null,
          filled: true,
          fillColor: Colors.white.withOpacity(0.05),
          contentPadding: const EdgeInsets.symmetric(vertical: 18),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.white10),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: electricBlue, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Colors.redAccent),
          ),
        ),
      ),
    );
  }

  Widget _buildGenderSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: ["Nam", "Nữ", "Khác"].map((g) {
          bool isSelected = _selectedGender == g;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedGender = g),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: isSelected
                      ? LinearGradient(
                          colors: [electricBlue, electricBlue.withOpacity(0.7)],
                        )
                      : null,
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: electricBlue.withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    g,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white38,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMainButton(String text) {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [electricBlue, const Color(0xFF0052D4)],
        ),
        boxShadow: [
          BoxShadow(
            color: electricBlue.withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _handleRegister,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : Text(
                text,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1,
                ),
              ),
      ),
    );
  }
}
