import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_colors.dart';
import '../../core/sanad_feedback.dart';
import '../../models/sanad_conversation.dart';
import '../../models/sanad_message.dart';
import '../../models/sanad_profile.dart';
import '../../services/conversation_service.dart';
import '../../services/groq_chat_service.dart';
import '../../services/profile_service.dart';
import '../settings/settings_screen.dart';

enum _MsgKind { user, assistant, quote }

class _Bubble {
  const _Bubble({required this.kind, required this.text});

  final _MsgKind kind;
  final String text;
}

/// غرفة الدردشة بين المستخدم وسند، مع ذاكرة وتلميح وتمرير.
///
/// [initialProfile] اختياري: بروفايل مُحمَّل مسبقاً لتقليل وميض التحميل.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.initialProfile});

  final SanadProfile? initialProfile;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with SingleTickerProviderStateMixin {
  SanadProfile? _profile;
  String? _sessionMemorySummary;
  String? _conversationId;
  bool _loadingProfile = true;
  final _composer = TextEditingController();
  final List<_Bubble> _messages = [];
  final _scrollController = ScrollController();

  late final AnimationController _typingDotsController;

  bool _sending = false;
  late final GroqChatService _groq;
  ConversationService? _conversationSvc;

  @override
  void initState() {
    super.initState();
    _groq = GroqChatService();
    _typingDotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _bootstrap();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _conversationSvc ??= context.read<ConversationService>();
  }

  @override
  void dispose() {
    final messagesSnapshot = List<_Bubble>.from(_messages);
    final rowsPairs = _dbRowsFromBubbles(messagesSnapshot);
    final histForSummary = _historyForGroqFromBubbles(messagesSnapshot);
    final uid = Supabase.instance.client.auth.currentUser?.id;
    final profile = _profile;
    final mem = _sessionMemorySummary;
    final convId = _conversationId;
    final cs = _conversationSvc;
    final groq = _groq;

    _typingDotsController.dispose();
    _composer.dispose();
    _scrollController.dispose();
    super.dispose();

    if (uid == null || cs == null) return;

    unawaited(
      Future<void>(() async {
        if (convId != null && rowsPairs.isNotEmpty) {
          try {
            await cs.replaceConversationMessages(
              conversationId: convId,
              userId: uid,
              rows: rowsPairs,
            );
          } catch (_) {}
        }
        if (profile != null && groq.hasApiKey && histForSummary.isNotEmpty) {
          try {
            final s = await groq.summarizeSessionMemory(
              profile: profile,
              previousSummary: mem,
              conversationMessages: histForSummary,
            );
            await cs.updateLastSummaryForUser(userId: uid, summary: s);
          } catch (_) {}
        }
      }),
    );
  }

  Future<void> _bootstrap() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    final ps = context.read<ProfileService>();
    final cs = context.read<ConversationService>();

    SanadProfile? fetched;
    SanadConversation? conv;
    var persisted = <SanadMessage>[];
    String? convIdLocal;

    if (uid != null) {
      final pre = widget.initialProfile;
      if (pre != null && pre.id == uid) {
        fetched = pre;
      } else {
        fetched = await ps.fetchProfile(uid);
      }
      if (fetched != null) {
        conv = await cs.fetchActiveConversation(uid);
        convIdLocal =
            conv?.id ?? await cs.getOrCreateActiveConversationId(uid);
        persisted = await cs.fetchMessages(convIdLocal);
      }
    }

    if (!mounted) return;
    setState(() {
      _profile = fetched;
      _sessionMemorySummary = conv?.lastSummary;
      _conversationId = convIdLocal;
      _messages.clear();

      if (persisted.isNotEmpty) {
        for (final m in persisted) {
          final kind =
              m.role == 'user' ? _MsgKind.user : _MsgKind.assistant;
          _messages.add(_Bubble(kind: kind, text: m.content));
        }
      } else if (fetched != null) {
        final nick = (fetched.nickname ?? '').trim().isEmpty
            ? 'صديقي'
            : fetched.nickname!.trim();
        final greeting =
            'أهلاً بك يا $nick.. أنا سند، رفيقك النفسي. أنا هنا لأسمعك، تفضل بالفضفضة بكل أريحية.';
        _messages.add(_Bubble(kind: _MsgKind.assistant, text: greeting));
        _messages.add(
          const _Bubble(
            kind: _MsgKind.quote,
            text:
                'أنا هنا لأسمعك. تذكر دائماً: ﴿ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾',
          ),
        );
      }

      _loadingProfile = false;
    });
    _scheduleScrollBottom();
  }

  void _scheduleScrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  /// يميّز في الشريط السفلي بين فشل Groq وفشل حفظ Supabase.
  String _describeSendFailure(Object e) {
    final msg = e.toString();
    if (e is GroqRequestFailure) return msg;
    if (msg.contains('PostgrestException') ||
        msg.contains('RealtimeSubscribeException')) {
      return 'خطأ Supabase (حفظ المحادثة أو الجلسة): $msg';
    }
    if (msg.contains('AuthRetryableFetchException') ||
        msg.contains('JWT')) {
      return 'انتهت أو باطلة جلسة الدخول مع Supabase — جرّب إعادة تسجيل الدخول.\n$msg';
    }
    return msg;
  }

  Future<bool> _hasNetwork() async {
    final list = await Connectivity().checkConnectivity();
    if (list.isEmpty) return false;
    return list.any((e) => e != ConnectivityResult.none);
  }

  // TODO(voice-v2): ربط `speech_to_text` هنا لفتح/listen ولتعبئة [_composer] — يتطلب أذونات ماكروفون وdispose يستدعي stop().
  // TODO(voice-v2): إضافة `flutter_tts` لقراءة رد المساعد بصوت (إعداد + أذونات حيث يلزم).
  /// يعرض رسالة تأجيل؛ لا تهيئة native ولا انتظَ async ثقيلة (لا تجمد ولا خطأ غير مقبض).
  void _onMicChipPressed() {
    if (_sending) return;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: const Color(0xFFFFF8E7),
        elevation: 8,
        content: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.graphic_eq_rounded,
                color: SanadColors.maroon.withValues(alpha: 0.9),
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'ميزة الرسائل الصوتية قادمة قريباً في التحديث القادم.. خليك قريب! ✨',
                  textAlign: TextAlign.right,
                  style: GoogleFonts.tajawal(
                    color: SanadColors.deepGray,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, String>> _historyForGroq() =>
      _historyForGroqFromBubbles(_messages);

  static List<Map<String, String>> _historyForGroqFromBubbles(
    List<_Bubble> bubbles,
  ) {
    final list = <Map<String, String>>[];
    for (final b in bubbles) {
      if (b.kind == _MsgKind.quote) continue;
      list.add({
        'role': b.kind == _MsgKind.user ? 'user' : 'assistant',
        'content': b.text,
      });
    }
    return list;
  }

  /// صفوف تُحمَّى لجدول [messages] (بدون اقتباسات الترحيب).
  static List<({String role, String content})> _dbRowsFromBubbles(
    List<_Bubble> bubbles,
  ) {
    final out = <({String role, String content})>[];
    for (final b in bubbles) {
      if (b.kind == _MsgKind.quote) continue;
      out.add(
        (
          role: b.kind == _MsgKind.user ? 'user' : 'assistant',
          content: b.text,
        ),
      );
    }
    return out;
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _profile == null || _sending) return;
    if (!_groq.hasApiKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'أضِف GROQ_API_KEY في ملف `.env` ليتكلم سند معك عبر Groq.',
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
          ),
        ),
      );
      return;
    }
    if (!(await _hasNetwork()) && mounted) {
      showSanadNetworkSnackBar(context);
      return;
    }

    setState(() {
      _messages.add(_Bubble(kind: _MsgKind.user, text: text));
      _composer.clear();
      _sending = true;
    });
    _scheduleScrollBottom();

    final uid = Supabase.instance.client.auth.currentUser?.id;
    final cs = context.read<ConversationService>();

    String? convId = _conversationId;

    try {
      if (uid != null) {
        final cid = convId ?? await cs.getOrCreateActiveConversationId(uid);
        convId = cid;
        if (!mounted) return;
        setState(() => _conversationId = cid);
      }

      var memForSend = _sessionMemorySummary;
      final hist = _historyForGroq();

      if (GroqChatService.shouldPreSummarizeBeforeSend(hist) && _groq.hasApiKey) {
        try {
          memForSend = await _groq.summarizeSessionMemory(
            profile: _profile!,
            previousSummary: memForSend,
            conversationMessages: hist,
          );
          if (!mounted) return;
          setState(() => _sessionMemorySummary = memForSend);
          if (uid != null && convId != null) {
            await cs.updateLastSummaryForUser(
              userId: uid,
              summary: memForSend,
            );
          }
        } catch (_) {}
      }

      final reply = await _groq.sendChat(
        profile: _profile!,
        messages: hist,
        sessionMemorySummary: memForSend,
      );
      final trimmed = reply.trim();
      if (!mounted) return;

      setState(() {
        _messages.add(_Bubble(kind: _MsgKind.assistant, text: trimmed));
        _sending = false;
      });
      _scheduleScrollBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_messages.isNotEmpty &&
            _messages.last.kind == _MsgKind.user) {
          _messages.removeLast();
        }
        _sending = false;
      });
      _composer.text = text;
      showSanadNetworkSnackBar(context, detail: _describeSendFailure(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: SanadColors.patternWarm,
        body: Column(
          children: [
            _ChatHeader(
              height: math.max(180, MediaQuery.of(context).size.height * 0.24),
              onOpenSettings: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                );
              },
            ),
            Expanded(
              child: _loadingProfile
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: SanadColors.maroon),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding:
                          const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      itemCount: _messages.length + (_sending ? 1 : 0),
                      itemBuilder: (context, i) {
                        if (i == _messages.length && _sending) {
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: _TypingRibbon(
                              dots: RotateDotsAnimation(
                                  controller: _typingDotsController),
                            ),
                          );
                        }
                        final m = _messages[i];
                        if (m.kind == _MsgKind.quote) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: _QuoteBox(text: m.text),
                          );
                        }
                        final isUser = m.kind == _MsgKind.user;
                        return Align(
                          alignment: isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child:
                              _ChatBubble(user: isUser, text: m.text),
                        );
                      },
                    ),
            ),
            _ComposerBar(
              controller: _composer,
              sending: _sending,
              onSend: _send,
              onMic: _onMicChipPressed,
            ),
          ],
        ),
      ),
    );
  }
}

class RotateDotsAnimation extends StatelessWidget {
  const RotateDotsAnimation({super.key, required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final phase = (controller.value * 3).floor() % 3;
        const base = 'سند يكتب الآن';
        final dots = ['.', '..', '...'][phase];
        return Text(
          '$base$dots',
          style: GoogleFonts.tajawal(
            color: SanadColors.maroon,
            fontWeight: FontWeight.w600,
          ),
        );
      },
    );
  }
}

class _TypingRibbon extends StatelessWidget {
  const _TypingRibbon({required this.dots});

  final Widget dots;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E7).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SanadColors.gold.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.edit, color: SanadColors.gold, size: 18),
          const SizedBox(width: 8),
          Flexible(child: dots),
        ],
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.height,
    required this.onOpenSettings,
  });

  final double height;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: const BoxDecoration(
        color: SanadColors.maroon,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            PositionedDirectional(
              top: 0,
              start: 8,
              child: IconButton(
                tooltip: 'الإعدادات',
                icon: const Icon(Icons.settings_rounded,
                    color: SanadColors.gold),
                onPressed: onOpenSettings,
              ),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: SanadColors.gold, width: 2),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/sanad_core_symbol.png',
                        height: 56,
                        width: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'سَنَد - رفيقك النفسي',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.tajawal(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: SanadColors.gold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.user, required this.text});

  final bool user;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.78,
      ),
      decoration: BoxDecoration(
        color: user
            ? SanadColors.maroon
            : const Color(0xFFFFF8E7).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color:
              user ? SanadColors.gold : SanadColors.gold.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!user) ...[
            const Icon(Icons.auto_awesome, color: SanadColors.gold, size: 18),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.tajawal(
                color: user ? SanadColors.gold : SanadColors.deepGray,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuoteBox extends StatelessWidget {
  const _QuoteBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SanadColors.gold, width: 1.6),
        boxShadow: [
          BoxShadow(
            color: SanadColors.gold.withValues(alpha: 0.25),
            blurRadius: 18,
          ),
        ],
        color: Colors.white.withValues(alpha: 0.65),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: GoogleFonts.tajawal(
          fontSize: 15,
          height: 1.5,
          color: SanadColors.maroon,
        ),
      ),
    );
  }
}

class _ComposerBar extends StatelessWidget {
  const _ComposerBar({
    required this.controller,
    required this.sending,
    required this.onSend,
    required this.onMic,
  });

  final TextEditingController controller;
  final bool sending;
  final Future<void> Function() onSend;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.88),
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          child: Row(
            children: [
              Tooltip(
                message: 'الصوت (قريباً)',
                child: IconButton(
                  onPressed: sending ? null : onMic,
                  icon: const Icon(Icons.mic_none_rounded),
                  color: SanadColors.maroon,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  enabled: !sending,
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(
                    hintText: 'اكتب لسند...',
                    hintStyle: GoogleFonts.tajawal(),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: SanadColors.gold),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: SanadColors.maroon,
                  foregroundColor: SanadColors.gold,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed:
                    sending ? null : () async => await onSend(),
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: SanadColors.gold,
                        ),
                      )
                    : const Icon(Icons.send_rounded, color: SanadColors.gold),
                label: Text(
                  'إرسال',
                  style: GoogleFonts.tajawal(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
