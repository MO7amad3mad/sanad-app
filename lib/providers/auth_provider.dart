import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  bool get isLoading => _isLoading;
  bool get isAuthenticated => _authService.currentUser != null;

  Future<String?> handleAuth({
    required String username,
    required String password,
    required bool isSignUp,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      if (isSignUp) {
        await _authService.signUp(username, password);
      } else {
        await _authService.signIn(username, password);
      }
      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return e.toString();
    }
  }

  Future<String?> signInGuest() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _authService.signInGuest();
      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return e.toString();
    }
  }

  /// ربط جلسة الضيف باسم مستخدم وكلمة مرور لحفظ الدخول مستقبلًا.
  Future<String?> linkGuestAccount({
    required String username,
    required String password,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      await _authService.linkGuestToPasswordAccount(
        username: username,
        password: password,
      );
      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return e.toString();
    }
  }
}
