import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/sanad_destination.dart';
import '../models/sanad_profile.dart';
import 'profile_service.dart';

/// نتيجة التوجيه بعد الشاشة الافتتاحية.
class ResolvedStartupRoute {
  const ResolvedStartupRoute({
    required this.destination,
    this.preloadedProfile,
  });

  final SanadDestination destination;
  final SanadProfile? preloadedProfile;
}

/// قرار التوجيه بعد الشاشة الافتتاحية وفق جلسة Supabase النشطة.
///
/// يعتمد على [Supabase.instance.client.auth.currentSession]؛ إن كانت منتهية ويوجد
/// [Session.refreshToken] يُحاول [refreshSession] قبل التوجيه.
/// أي مستخدم لديه جلسة صالحة (مسجّل أو ضيف) يُوجَّه إلى الدردشة بعد [fetchProfile].
///
/// إن فشل تحديث جلسة قديمة (مثل استبدال مشروع Supabase) يُستدعى [GoTrueClient.signOut]
/// لتفريغ الرموز ويتيح الدخول كضيف في المشروع الجديد.
Future<ResolvedStartupRoute> resolveInitialDestination({
  required ProfileService profileService,
}) async {
  final auth = Supabase.instance.client.auth;
  Session? session = auth.currentSession;

  if (session != null && session.isExpired) {
    final refreshToken = session.refreshToken;
    if (refreshToken != null) {
      try {
        await auth.refreshSession();
      } catch (_) {
        await auth.signOut();
        session = null;
      }
      session = auth.currentSession;
    } else {
      await auth.signOut();
      session = null;
    }
  }

  if (session == null || session.isExpired) {
    return const ResolvedStartupRoute(destination: SanadDestination.auth);
  }

  final userId = session.user.id;
  if (userId.isEmpty) {
    await auth.signOut();
    return const ResolvedStartupRoute(destination: SanadDestination.auth);
  }

  SanadProfile? profile;
  try {
    profile = await profileService.fetchProfile(userId);
  } catch (e) {
    final msg = e.toString();
    final looksLikeInvalidSession = msg.contains('JWT') ||
        msg.contains('jwt') ||
        msg.contains('401') ||
        msg.contains('AuthRetryableFetchException') ||
        msg.contains('Invalid Refresh Token') ||
        msg.contains('refresh_token') ||
        msg.contains('GoTrueException');
    if (looksLikeInvalidSession) {
      await auth.signOut();
      return const ResolvedStartupRoute(destination: SanadDestination.auth);
    }
    // فشل شبكة مؤقت: نُبقي الجلسة وندخل الدردشة، يُعاد جلب الملف من هناك.
    return const ResolvedStartupRoute(
      destination: SanadDestination.chat,
      preloadedProfile: null,
    );
  }

  return ResolvedStartupRoute(
    destination: SanadDestination.chat,
    preloadedProfile: profile,
  );
}
