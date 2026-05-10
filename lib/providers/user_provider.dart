import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/secure_storage_service.dart';
import '../services/chat_socket_service.dart';

class UserProvider extends ChangeNotifier {
  UserModel? _user;
  bool _isLoading = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;

  void setUser(UserModel user) {
    _user = user;
    notifyListeners();
  }

  Future<void> fetchProfile() async {
    _isLoading = true;
    notifyListeners();

    try {
      final profileData = await ApiService.getProfile();
      _user = UserModel.fromJson(profileData);
    } catch (e) {
      debugPrint('❌ Error fetching profile: $e');
      _user = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _user = null;
    await SecureStorageService().clearAll();
    ChatSocketService().disconnect(); // Ngắt kết nối socket khi đăng xuất
    notifyListeners();
  }
}
