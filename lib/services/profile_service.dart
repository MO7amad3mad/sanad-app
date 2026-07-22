import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/gender.dart';
import '../models/sanad_profile.dart';

/// قراءة وتحديث جدول `profiles` على Supabase.
class ProfileService {
  ProfileService([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// اسم مستخدم فريد لكل جلسة ضيف (يتجنّب انتهاك قيد البيانات `username` UNIQUE).
  static String uniqueGuestUsername(String userId) {
    final compact = userId.replaceAll('-', '');
    final suffix = compact.length >= 8 ? compact.substring(0, 8) : compact;
    return 'ضيف_$suffix';
  }

  Future<SanadProfile?> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;
    return SanadProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> upsertProfile(SanadProfile profile) async {
    await _client.from('profiles').upsert(profile.toJson(), onConflict: 'id');
  }

  Future<void> ensureRegisteredProfile({
    required String userId,
    required String username,
    bool guestStatus = false,
  }) async {
    final existing = await fetchProfile(userId);
    if (existing != null) return;
    await upsertProfile(
      SanadProfile(id: userId, username: username, guestStatus: guestStatus),
    );
  }

  Future<void> ensureGuestProfile(String userId) async {
    final existing = await fetchProfile(userId);
    final guestUser = uniqueGuestUsername(userId);
    if (existing != null) {
      final u = existing.username?.trim() ?? '';
      final resolvedUsername = u.isEmpty || u == 'ضيف'
          ? guestUser
          : existing.username;
      await upsertProfile(
        existing.copyWith(guestStatus: true, username: resolvedUsername),
      );
      return;
    }
    await upsertProfile(
      SanadProfile(id: userId, guestStatus: true, username: guestUser),
    );
  }

  Future<void> saveDemographics({
    required String userId,
    required String nickname,
    required int age,
    required Gender gender,
  }) async {
    final base =
        await fetchProfile(userId) ??
        SanadProfile(id: userId, guestStatus: false);
    final updated = base.copyWith(
      nickname: nickname.trim(),
      age: age,
      gender: gender,
    );
    await upsertProfile(updated);
  }

  /// بعد ربط الضيف بحساب دائم في [AuthService].
  Future<void> markGuestUpgraded({
    required String userId,
    required String username,
  }) async {
    final base =
        await fetchProfile(userId) ??
        SanadProfile(id: userId, guestStatus: false);
    await upsertProfile(
      base.copyWith(guestStatus: false, username: username.trim()),
    );
  }
}
