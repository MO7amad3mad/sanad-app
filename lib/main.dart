import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_theme.dart';
import 'core/supabase_config.dart';
import 'providers/auth_provider.dart';
import 'services/account_deletion_service.dart';
import 'services/conversation_service.dart';
import 'services/profile_service.dart';
import 'views/splash/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");

  if (!SupabaseConfig.isConfigured) {
    runApp(const _SanadConfigMissingApp());
    return;
  }

  await Supabase.initialize(
    url: SupabaseConfig.supabaseUrl,
    anonKey: SupabaseConfig.supabaseAnonKey,
    debug: false,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        Provider<ProfileService>(create: (_) => ProfileService()),
        Provider<ConversationService>(create: (_) => ConversationService()),
        Provider<AccountDeletionService>(
          create: (_) => AccountDeletionService(),
        ),
      ],
      child: const SanadApp(),
    ),
  );
}

class _SanadConfigMissingApp extends StatelessWidget {
  const _SanadConfigMissingApp();

  static final ColorScheme _palette = ColorScheme.fromSeed(
    seedColor: const Color(0xFF800000),
    secondary: const Color(0xFFFFD700),
    surface: const Color(0xFFFDF5E6),
    brightness: Brightness.light,
  );

  @override
  Widget build(BuildContext context) {
    final textTheme = GoogleFonts.tajawalTextTheme(ThemeData.light().textTheme);
    return MaterialApp(
      title: 'سند',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: _palette,
        textTheme: textTheme,
        scaffoldBackgroundColor: const Color(0xFFFDF5E6),
      ),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'سند — إعداد قاعدة البيانات',
                  style: textTheme.headlineSmall?.copyWith(
                    color: _palette.primary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  'أنشئ أو حدِّث ملف `.env` في جذر المشروع (نفس مستوى pubspec.yaml) بالمفاتيح:\n'
                  '• SUPABASE_URL\n'
                  '• SUPABASE_ANON_KEY\n'
                  '• GROQ_API_KEY\n'
                  'ثم أعد تشغيل التطبيق. إذا ظهرت هذه الشاشة، إحدى القيم فارغة أو ما زالت نائبة YOUR_.',
                  style: textTheme.bodyMedium,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SanadApp extends StatelessWidget {
  const SanadApp({super.key, this.home = const SplashScreen()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'سند',
      debugShowCheckedModeBanner: false,
      theme: sanadTheme(),
      home: home,
    );
  }
}
