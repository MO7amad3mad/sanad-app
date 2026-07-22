import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final _supabase = Supabase.instance.client;

  // تحويل اليوزر نيم لإيميل وهمي داخلي
  String _toEmail(String username) =>
      '${username.trim().toLowerCase()}@sanad.app';

  // تسجيل حساب جديد
  Future<AuthResponse> signUp(String username, String password) async {
    return _supabase.auth.signUp(
      email: _toEmail(username),
      password: password,
      data: {'username': username},
    );
  }

  // تسجيل دخول
  Future<AuthResponse> signIn(String username, String password) async {
    return _supabase.auth.signInWithPassword(
      email: _toEmail(username),
      password: password,
    );
  }

  // دخول كضيف (Anonymous)
  Future<AuthResponse> signInGuest() async {
    return _supabase.auth.signInAnonymously();
  }

  /// ربط حساب ضيف بحساب دائم بنفس [User] (بريد وهمي + كلمة مرور).
  /// انظر: Supabase «Convert anonymous user» عبر [UserAttributes].
  Future<UserResponse> linkGuestToPasswordAccount({
    required String username,
    required String password,
  }) async {
    return _supabase.auth.updateUser(
      UserAttributes(
        email: _toEmail(username),
        password: password,
        data: {'username': username},
      ),
    );
  }

  Future<void> signOut() async => _supabase.auth.signOut();

  User? get currentUser => _supabase.auth.currentUser;
}
