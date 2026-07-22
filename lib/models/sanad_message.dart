/// صف في جدول `messages` على Supabase (يرتبط بـ [conversationId]).
///
/// أعمدة متوقعة: `id`, `conversation_id`, `user_id`, `role`, `content`, `created_at`.
class SanadMessage {
  const SanadMessage({
    required this.id,
    required this.conversationId,
    this.userId,
    required this.role,
    required this.content,
    this.createdAt,
  });

  final String id;
  final String conversationId;

  /// يطابق `auth.users.id` (ضيف أو مسجّل).
  final String? userId;

  /// دائماً `'user'` أو `'assistant'` (متوافق مع Groq وحقل `messages.role` في Postgres).
  final String role;
  final String content;
  final DateTime? createdAt;

  /// يضبط أي قيمة قادمة من الواجهة أو الصف لتصبح `user` أو `assistant` فقط.
  static String normalizeRole(String value) {
    final s = value.trim().toLowerCase();
    if (s == 'user') return 'user';
    if (s == 'assistant') return 'assistant';
    const assistantHints = {'assistant', 'model', 'bot', 'ai', 'sanad'};
    if (assistantHints.contains(s)) return 'assistant';
    const userHints = {'user', 'human', 'client'};
    if (userHints.contains(s)) return 'user';
    return 'assistant';
  }

  factory SanadMessage.fromJson(Map<String, dynamic> json) {
    final rawConversationId =
        json['conversation_id'] ?? json['conversationId'];
    final rawRole =
        json['role'] ?? json['sender_role'] ?? json['message_role'];
    return SanadMessage(
      id: (json['id'] ?? '').toString(),
      conversationId: rawConversationId.toString(),
      userId: (json['user_id'] ?? json['userId'])?.toString(),
      role: normalizeRole(
        rawRole?.toString() ?? '',
      ),
      content: (json['content'] ?? json['body'] ?? '').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  /// صف يُحمَّل أو يُصفَّ لمزامنته مع عمود `role` في الجدول.
  Map<String, dynamic> toJson() => {
        'id': id,
        'conversation_id': conversationId,
        if (userId != null) 'user_id': userId,
        'role': role,
        'content': content,
        if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      };
}
