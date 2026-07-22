import 'package:supabase_flutter/supabase_flutter.dart';

/// حذف متسلسل: `messages` ← `conversations` ← `profiles` ثم خروج المحاولة عبر Edge ثم [signOut].
class AccountDeletionService {
  AccountDeletionService([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String _edgeFnName =
      String.fromEnvironment('DELETE_ACCOUNT_EDGE_FN', defaultValue: 'delete-account');

  Future<void> deleteAccountAndSignOut() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;

    await _deleteAllMessagesForUser(uid);
    await _client.from('conversations').delete().eq('user_id', uid);
    await _client.from('profiles').delete().eq('id', uid);

    try {
      await _client.functions.invoke(_edgeFnName);
    } catch (_) {}

    await _client.auth.signOut();
  }

  Future<void> _deleteAllMessagesForUser(String userId) async {
    final rows = await _client
        .from('conversations')
        .select('id')
        .eq('user_id', userId) as List<dynamic>;
    for (final row in rows) {
      final id = (row as Map<String, dynamic>)['id'] as String;
      try {
        await _client.from('messages').delete().eq('conversation_id', id);
      } catch (_) {}
    }
  }
}
