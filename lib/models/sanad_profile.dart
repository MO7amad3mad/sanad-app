import 'gender.dart';

/// صف `profiles` في Supabase (يُفضّل ربط `id` بـ `auth.users.id`).
class SanadProfile {
  const SanadProfile({
    required this.id,
    this.username,
    this.nickname,
    this.age,
    this.gender,
    this.guestStatus = false,
  });

  final String id;
  final String? username;
  final String? nickname;
  final int? age;
  final Gender? gender;
  final bool guestStatus;

  bool get isComplete =>
      nickname != null &&
      nickname!.trim().isNotEmpty &&
      age != null &&
      age! > 0 &&
      gender != null;

  SanadProfile copyWith({
    String? username,
    String? nickname,
    int? age,
    Gender? gender,
    bool? guestStatus,
  }) {
    return SanadProfile(
      id: id,
      username: username ?? this.username,
      nickname: nickname ?? this.nickname,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      guestStatus: guestStatus ?? this.guestStatus,
    );
  }

  factory SanadProfile.fromJson(Map<String, dynamic> json) {
    return SanadProfile(
      id: json['id'] as String,
      username: json['username'] as String?,
      nickname: json['nickname'] as String?,
      age: json.containsKey('age') ? (json['age'] as num?)?.toInt() : null,
      gender: json.containsKey('gender') && json['gender'] != null
          ? genderFromDb(json['gender'] as String?)
          : null,
      guestStatus: json['guest_status'] as bool? ?? false,
    );
  }

  /// لـ Upsert إلى Supabase: لا يُرسَل مفتاح عمود فارغ لتجنّب أخطاء مخطّط لا يوفِّر هذا العمود (مثل [age]).
  Map<String, dynamic> toJson() {
    final m = <String, dynamic>{
      'id': id,
      'guest_status': guestStatus,
    };
    if (username != null) m['username'] = username;
    if (nickname != null && nickname!.trim().isNotEmpty) {
      m['nickname'] = nickname;
    }
    if (age != null && age! > 0) m['age'] = age;
    if (gender != null) m['gender'] = genderToDb(gender!);
    return m;
  }
}
