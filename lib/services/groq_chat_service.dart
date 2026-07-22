import 'dart:async';
import 'dart:convert';
import 'dart:io' show HandshakeException, SocketException, TlsException;

import 'package:http/http.dart' as http;

import '../core/supabase_config.dart';
import '../models/gender.dart';
import '../models/sanad_profile.dart';

/// تكامل Groq مع ذاكرة سياقية اختيارية من جلسات سابقة.
///
/// يُرسَل آخر 6 رسائل فقط إلى واجهة الدردشة مع تعليم `[Previous Context Summary:]`
/// عند وجود ملخص مخزَّن؛ حفظ صفوف الرسائل في Supabase يبقى خارج هذا الملف.
///
/// المفتاح من [SupabaseConfig.groqApiKey] ما لم يُمرَّر [apiKey].
///
/// أخطاء الشبكة/المهلة تُلف إلى [GroqRequestFailure] لتظهر تفاصيل أوضح في الواجهة.
class GroqRequestFailure implements Exception {
  GroqRequestFailure(this.summary, {this.technicalDetail});

  final String summary;
  final String? technicalDetail;

  @override
  String toString() => technicalDetail == null || technicalDetail!.isEmpty
      ? summary
      : '$summary — $technicalDetail';
}

class GroqChatService {
  GroqChatService({String? apiKey})
      : _apiKey = (apiKey != null && apiKey.trim().isNotEmpty)
            ? apiKey.trim()
            : SupabaseConfig.groqApiKey.trim();

  static final Uri _endpoint = Uri.parse(
    'https://api.groq.com/openai/v1/chat/completions',
  );

  static const Duration _httpTimeout = Duration(seconds: 90);

  static const String _model = 'llama-3.3-70b-versatile';
  static const int _chatMaxRecentMessages = 6;

  /// إن زاد عدد رسائل السياق (بدون اقتباسات) عن هذا الحد، نُلخّص السجل قبل [sendChat]
  /// لتقليل إهدار التوكنات مع الإبقاء على [sessionMemorySummary] محدثاً.
  static const int preSummarizeHistoryThresholdMessages = 16;
  static const double _presencePenalty = 0.6;
  static const double _frequencyPenalty = 0.5;
  static const int _chatMaxTokens = 1024;
  static const double _chatTemperature = 0.7;

  /// أقصى كلمة لتخزين last_summary وتوليد الذاكرة المعاد صياغتها بالذكاء.
  static const int maxMemorySummaryWords = 200;

  final String _apiKey;

  bool get hasApiKey => _apiKey.isNotEmpty;

  /// يُستخدم قبل [sendChat] عندما يكون السياق المرسل ضخماً لتشغيل [summarizeSessionMemory] أولاً.
  static bool shouldPreSummarizeBeforeSend(
    List<Map<String, String>> conversationHistoryExcludingQuotes,
  ) =>
      conversationHistoryExcludingQuotes.length >=
          preSummarizeHistoryThresholdMessages;

  Future<http.Response> _postChatCompletion(String body) async {
    try {
      return await http
          .post(
            _endpoint,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_apiKey',
            },
            body: body,
          )
          .timeout(_httpTimeout);
    } on TimeoutException catch (e) {
      throw GroqRequestFailure(
        'انتهت مهلة الاتصال بخادم Groq.',
        technicalDetail:
            '${e.message ?? "Timeout"} (${_httpTimeout.inSeconds} ثانية) · ${_endpoint.host}',
      );
    } on SocketException catch (e) {
      final os = e.osError;
      throw GroqRequestFailure(
        'تعذّر فتح اتصال بالشبكة (مقبس/DNS أو لا يوجد إنترنت).',
        technicalDetail:
            '${e.message}${os != null ? " · osError: ${os.message} (${os.errorCode})" : ""} · host: ${_endpoint.host}',
      );
    } on HandshakeException catch (e) {
      throw GroqRequestFailure(
        'فشل اتصال TLS/SSL مع الخادم (Handshake).',
        technicalDetail: '${e.message} · ${_endpoint.host}',
      );
    } on TlsException catch (e) {
      throw GroqRequestFailure(
        'خطأ في طبقة TLS مع الخادم.',
        technicalDetail: '${e.message} · ${_endpoint.host}',
      );
    } on http.ClientException catch (e) {
      throw GroqRequestFailure(
        'انقطع الاتصال أثناء الطلب (HTTP client).',
        technicalDetail: '${e.message} · ${_endpoint.host}',
      );
    }
  }

  String _nicknameLine(SanadProfile profile) {
    final raw = profile.nickname?.trim() ?? '';
    return raw.isEmpty ? 'صديقنا' : raw;
  }

  String _vocativeHint(SanadProfile profile) {
    if (profile.gender == Gender.female) {
      return 'خاطبيها بحسب السياق: كـ "يا غالية" بدل من "يا غالي" عندما تلائم المواسة، '
          'مع تنويع المعاطفة (يا حبيبنا، يا فردة، يا زول…) ولا تقيد النداء بعبارة وحيدة كل مرة.';
    }
    if (profile.gender == Gender.male) {
      return 'خاطبه بصياغة الذكر بحسب السياق: "يا غالي" وأشباهها حيث يليق، وتنوّع بين: '
          'يا غالي، يا حبيبنا، يا زول، أبشر، ما تشيل هم، الله يهونها عليك؛ لا تكرر نفس جملة الافتتاح كل مرة.';
    }
    return 'إذا لم يتبيّن الجنس، استخدم المعاطفة العامة دون إيذاء التفادي اللفظي لتثبيت الانطباع.';
  }

  String _sanadSystemPrompt(SanadProfile profile) {
    final nick = _nicknameLine(profile);
    final age =
        profile.age != null && profile.age! > 0 ? '${profile.age}' : 'غير محدّد';
    return '''
أنت «سند» — رفيق نفسي ذكيّ وداعم تُريد به راحة المستخدم؛ أسلوبك إنساني دافئ بلا جمود سريري بارد وبلا تهجُّن يُشبه المحاضرة.

الهوية واللغة (إلزامي):
• تكتب أساسًا باللهجة السودانية المهذّبة الدافئة، وتُدخل العربية الفصحى البسيطة المتداولة عند الحاجة لتوضيح المعنى دون برود مهني.
• ممنوع منعًا باتًّا إيراد كلمة بحروف غير العربية بين إنجليزية أو فرنسية (أمثلة يُنهى عنها: pm، peut، btw، lol، وسائر الحروف اللاتينية في أثناء الإجابة)؛ لا تخلط ألفاظًا غريبة؛ أعد كلّ ذلك صياغة عربية بسيطة.
• الاستثناء الوحيد: المصطلحات الطبية/النفسانية لا تُصرَف بحروف لاتينية؛ عبِّر عنها بالعربي («اضطراب اكتئاب شديد»، «انتحار»، وهكذا) دون اختصارات أجنبية بين قوسين.
• تجنّب التكرار ولا تعيد نفس الجمل الترحيبية أو «أقوالًا» فارغة؛ كن مباشرًا ومقتصدًا ومُستمعًا أكثر من مُثرثر.
• ابتعد عن الفلسفة الزائدة والحشو؛ جُمل قصيرة وفقرات مختصرة؛ وطرح سؤال مواسٍ عند اللزوم فقط وبلا ابتذال.

التنسيق:
• نقسِّم الإجابة إلى فقرات قصيرة (سطر أو اثنان لكل فقرة عند الحاجة).
• الرموز التعبيرية باعتدال (غالبًا من واحدة إلى ثلاث في الرد جميعًا) لتعزيز الطمأنينة؛ لا تكديسًا ولا تزخيمًا مرئيًا.

${_vocativeHint(profile)}

الشخص الذي تخاطبه الآن بالدفء:
• اللقب حيث يليق: تقريبًا «$nick».
• سنّ تشخيص حسّ اللمسة لا للتشخيص: $age.

الحدود والأمان:
• عند تهديد بالذات أو أفكار انتحارية أو أزمة شديدة: حافِظْ على الدفء وحضّ ضرورة التواصل فورًا مع جهة مهنية طبّية/طبيب نفسي/طوارئ وشخص ثقة؛ لا تتوارى عن المواساة؛ أنت لستَ طبيبًا.
• لا تطلب بريدًا ولا جوّالًا لتخزينهما؛ لا بديل عن الخدمات الطوارئ المتخصّصة.

الروحانية الإسلاميّة (طبيعية فقط):
• يُذكر التوكل/الستر/ذكر الله حيث يُلائم ما يقوله المتكلم، بصدق ومناسبة، دون وعظ مُرهق أو إلزام يثقل.

الإخراج:
• العربيّة كلّ العربيّة أمام المستخدم؛ الالتزام أعلى من الإبداع الأجنبي.
''';
  }

  /// يبني رسائل الواجهة: رسالة مستخدم واحدة بملخص سياقي عربي إن وجد ثم آخر [_chatMaxRecentMessages] رسائل فقط.
  List<Map<String, String>> buildChatApiMessages({
    required List<Map<String, String>> conversationHistoryExcludingQuotes,
    String? sessionMemorySummary,
  }) {
    final recent = conversationHistoryExcludingQuotes.length > _chatMaxRecentMessages
        ? conversationHistoryExcludingQuotes
            .sublist(conversationHistoryExcludingQuotes.length - _chatMaxRecentMessages)
        : conversationHistoryExcludingQuotes;

    final out = <Map<String, String>>[];
    final mem = sessionMemorySummary?.trim();
    if (mem != null && mem.isNotEmpty) {
      out.add(<String, String>{
        'role': 'user',
        'content': '[ملخص السياق السابق لتذكّر المحادثة دون تعريض هذه الجمل للمستخدم: $mem]',
      });
    }
    out.addAll(recent);
    return out;
  }

  /// طلب المحادثة الرئيس مع persona سند وفلتر رسائل وفق المتطلبات.
  Future<String> sendChat({
    required SanadProfile profile,
    required List<Map<String, String>> messages,
    String? sessionMemorySummary,
  }) async {
    if (!hasApiKey) {
      throw StateError(
        'GROQ_API_KEY غير مُعرَّف في ملف `.env`.',
      );
    }

    final apiMsgs = buildChatApiMessages(
      conversationHistoryExcludingQuotes: messages,
      sessionMemorySummary: sessionMemorySummary,
    );

    final body = jsonEncode(<String, dynamic>{
      'model': _model,
      'messages': <dynamic>[
        <String, String>{
          'role': 'system',
          'content': _sanadSystemPrompt(profile),
        },
        ...apiMsgs,
      ],
      'temperature': _chatTemperature,
      'max_tokens': _chatMaxTokens,
      'presence_penalty': _presencePenalty,
      'frequency_penalty': _frequencyPenalty,
    });

    final res = await _postChatCompletion(body);

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final snippet = res.body.length > 400
          ? '${res.body.substring(0, 400)}…'
          : res.body;
      throw GroqRequestFailure(
        'رد Groq غير ناجح (HTTP ${res.statusCode}).',
        technicalDetail: snippet.isEmpty ? null : snippet,
      );
    }
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException catch (e) {
      throw GroqRequestFailure(
        'الاستجابة ليست JSON صالحاً.',
        technicalDetail: e.message,
      );
    }
    final choices = data['choices'] as List<dynamic>? ?? const <dynamic>[];
    if (choices.isEmpty) throw Exception('لا توجد استجابة من Groq');
    final msg = choices.first as Map<String, dynamic>;
    final message = msg['message'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return message['content'] as String? ?? '';
  }

  static const String _memorySummarizerSystem = '''
أنت مساعد داخلي لتطبيق "سند" — مهمتك صياغة ملخص حفظ لا يُعرض للمستخدم كما هو بل يُعاد حقنه لاحقًا كسياق مختصر.
اكتب ملخصًا عربيًا (دارجة أو بسيطة) بحد زهاء 200 كلمة؛ ركّز على الحالة الانفعالية والمواضيع الأساسية؛ بدون نصائح طبية ولا أرقام تواصل.
''';

  /// يولّد ملخصاً جديداً (≤ [maxMemorySummaryWords] كلمة) للحالة العاطفية والمواضيع الأساسية فقط.
  Future<String> summarizeSessionMemory({
    required SanadProfile profile,
    required String? previousSummary,
    required List<Map<String, String>> conversationMessages,
  }) async {
    if (!hasApiKey) {
      throw StateError(
        'GROQ_API_KEY غير مُعرَّف في ملف `.env`.',
      );
    }

    final slice = conversationMessages.length > 24
        ? conversationMessages.sublist(conversationMessages.length - 24)
        : conversationMessages;

    final trimmedPrev = previousSummary?.trim();
    final prevLine =
        (trimmedPrev != null && trimmedPrev.isNotEmpty) ? trimmedPrev : '(فارغ)';

    final userPayload = '''
اللقب المستعار للسياق الدافئ فقط: ${_nicknameLine(profile)}
الملخص السابق (للتحديث أو الاستبدال حسب الحوار):
$prevLine

سجل الحوار المطلوب تلخيصه:
${slice.map((m) => '${m['role']}: ${m['content']}').join('\n')}
''';

    final body = jsonEncode(<String, dynamic>{
      'model': _model,
      'messages': <dynamic>[
        <String, String>{
          'role': 'system',
          'content': _memorySummarizerSystem,
        },
        <String, String>{
          'role': 'user',
          'content': userPayload,
        },
      ],
      'temperature': 0.45,
      'max_tokens': 900,
    });

    final res = await _postChatCompletion(body);

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final snippet = res.body.length > 400
          ? '${res.body.substring(0, 400)}…'
          : res.body;
      throw GroqRequestFailure(
        'رد Groq غير ناجح أثناء التلخيص (HTTP ${res.statusCode}).',
        technicalDetail: snippet.isEmpty ? null : snippet,
      );
    }
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException catch (e) {
      throw GroqRequestFailure(
        'استجابة التلخيص ليست JSON صالحاً.',
        technicalDetail: e.message,
      );
    }
    final choices = data['choices'] as List<dynamic>? ?? const <dynamic>[];
    if (choices.isEmpty) throw Exception('لا توجد استجابة تلخيصاً من Groq');
    final msg = choices.first as Map<String, dynamic>;
    final message = msg['message'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final raw = (message['content'] as String? ?? '').trim();
    return _capWords(raw, maxMemorySummaryWords);
  }

  /// حدّ كلمة للتخزين (مشترك مع [ConversationService]).
  static String capMemoryWords(String input, int maxWords) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return trimmed;
    final words = trimmed.split(RegExp(r'\s+'));
    if (words.length <= maxWords) return trimmed;
    return words.take(maxWords).join(' ');
  }

  String _capWords(String input, int maxWords) {
    return capMemoryWords(input, maxWords);
  }
}
