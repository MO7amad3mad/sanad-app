/// صف جدول `conversations` في Supabase (جلسة دردشة مرتبطة بالمستخدم).
class SanadConversation {
  const SanadConversation({
    required this.id,
    required this.userId,
    this.lastSummary,
  });

  final String id;
  final String userId;
  final String? lastSummary;

  factory SanadConversation.fromJson(Map<String, dynamic> json) {
    return SanadConversation(
      id: json['id'] as String,
      userId: (json['user_id'] ?? json['userId']) as String,
      lastSummary: json['last_summary'] as String?,
    );
  }
}
