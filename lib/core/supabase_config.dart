import 'package:flutter_dotenv/flutter_dotenv.dart';

/// إعدادات اتصال مشروع سند.
///
/// **المصدر الوحيد للمفاتيح:** ملف [`.env`] في جذر المشروع (مُدرَج في `pubspec.yaml` كـ asset).
/// لا يوجد ملف `constants` منفصل في المشروع لعنوان أو مفتاح Supabase — راجع `.env` وراجع
/// القيم في لوحة Supabase: الإعدادات ← API (Project URL وـ anon public).
abstract final class SupabaseConfig {
  SupabaseConfig._();

  /// رابط مشروع Supabase (لوحة التحكم → الإعدادات → API → Project URL).
  static String get supabaseUrl {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_URL'] ?? '').trim();
  }

  /// المفتاح العام anon (نفس الصفحة → Project API keys → anon public).
  static String get supabaseAnonKey {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
  }

  /// مفتاح Groq API (من console.groq.com).
  static String get groqApiKey {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['GROQ_API_KEY'] ?? '').trim();
  }

  /// يُعد الإعداد مكتملاً فقط إذا كانت القيم الثلاث موجودة وليست عناصر نائبة.
  static bool get isConfigured {
    final u = supabaseUrl;
    final a = supabaseAnonKey;
    final g = groqApiKey;
    if (u.isEmpty || a.isEmpty || g.isEmpty) return false;
    if (u.contains('YOUR_') || a.contains('YOUR_') || g.contains('YOUR_')) {
      return false;
    }
    return true;
  }
}
