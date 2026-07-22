import 'package:supabase_flutter/supabase_flutter.dart';

import 'groq_chat_service.dart';
import '../models/sanad_conversation.dart';
import '../models/sanad_message.dart';

/// إدارة المحادثات، الرسائل، والملخص في Supabase.
///
/// **سياسات RLS:** يُفترض أن الجداول `conversations`, `messages`, `profiles`
/// تسمح للمستخدم المصادَق بعملياته على صفوفه فقط (مطابقة `auth.uid()` مع
/// `profiles.id` و`messages.user_id` و`conversations.user_id`).
class ConversationService {
  ConversationService([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// آخر جلسة للمستخدم (الأحدث تحديثاً) لاستخراج [last_summary].
  Future<SanadConversation?> fetchActiveConversation(String userId) async {
    try {
      final row = await _client
          .from('conversations')
          .select('id,user_id,last_summary')
          .eq('user_id', userId)
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (row == null) return null;
      return SanadConversation.fromJson(Map<String, dynamic>.from(row));
    } catch (_) {
      return null;
    }
  }

  /// يضمن وجود صف محادثة واحد نشط ليُربَط به الرسائل قبل أول إرسال.
  Future<String> getOrCreateActiveConversationId(String userId) async {
    final existing = await fetchActiveConversation(userId);
    if (existing != null) return existing.id;

    final inserted = await _client.from('conversations').insert({
      'user_id': userId,
      'last_summary': '',
    }).select('id').single();
    return inserted['id'] as String;
  }

  /// جلب تاريخ الرسائل لهذه المحادثة (من الأقدم للأحدث).
  Future<List<SanadMessage>> fetchMessages(String conversationId) async {
    try {
      final rows = await _client
          .from('messages')
          .select('id,conversation_id,role,content,created_at,user_id')
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);
      final list = rows as List<dynamic>;
      return list
          .map((e) => SanadMessage.fromJson(
                Map<String, dynamic>.from(e as Map<dynamic, dynamic>),
              ))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// يُعيد مُعرّف الصف لتسهيل التراجع الإن لزم.
  ///
  /// يُرسل إلى `messages` **فقط**: `conversation_id`, `role`, `content`, `user_id`.
  /// [role] يُطبَّع دائماً إلى `user` أو `assistant` قبل الإرسال إلى Supabase.
  Future<String> insertMessage({
    required String conversationId,
    required String userId,
    required String role,
    required String content,
  }) async {
    final roleValue = SanadMessage.normalizeRole(role);
    final res = await _client.from('messages').insert(<String, dynamic>{
      'conversation_id': conversationId,
      'user_id': userId,
      'role': roleValue,
      'content': content,
    }).select('id').single();
    return res['id'] as String;
  }

  Future<void> deleteMessageById(String messageId) async {
    await _client.from('messages').delete().eq('id', messageId);
  }

  /// تحديث [last_summary] من الملخص الناتج عن الذكاء (بحد كلمة وفق المتطلبات).
  Future<void> updateLastSummaryForUser({
    required String userId,
    required String summary,
  }) async {
    final existing = await fetchActiveConversation(userId);
    final capped =
        GroqChatService.capMemoryWords(summary, GroqChatService.maxMemorySummaryWords);
    if (existing == null) {
      await _client.from('conversations').insert({
        'user_id': userId,
        'last_summary': capped,
      });
    } else {
      await _client.from('conversations').update({
        'last_summary': capped,
      }).eq('id', existing.id);
    }
  }

  /// مسح كل الرسائل لمُعرّف المحادثة (يُستدعى من حذف الحساب أولاً).
  Future<void> deleteMessagesForConversation(String conversationId) async {
    await _client.from('messages').delete().eq('conversation_id', conversationId);
  }

  /// يستبدل كل صفوف `messages` لهذه المحادثة (مزامنة مع حالة الشاشة عند الخروج).
  ///
  /// [rows] مرتبة من الأقدم للأحدث؛ دور [user] و [assistant] فقط.
  Future<void> replaceConversationMessages({
    required String conversationId,
    required String userId,
    required List<({String role, String content})> rows,
  }) async {
    await deleteMessagesForConversation(conversationId);
    if (rows.isEmpty) return;
    final batch = rows
        .map(
          (r) => <String, dynamic>{
            'conversation_id': conversationId,
            'user_id': userId,
            'role': SanadMessage.normalizeRole(r.role),
            'content': r.content,
          },
        )
        .toList();
    await _client.from('messages').insert(batch);
  }
}
