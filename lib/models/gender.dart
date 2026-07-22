/// الجنس مخزَّن في قاعدة البيانات كسلسلتين ثابتتين لضبط صياغة الخطاب.
enum Gender {
  male,
  female,
}

Gender? genderFromDb(String? value) {
  if (value == null) return null;
  switch (value) {
    case 'male':
      return Gender.male;
    case 'female':
      return Gender.female;
    default:
      return null;
  }
}

String genderToDb(Gender g) => g.name;
