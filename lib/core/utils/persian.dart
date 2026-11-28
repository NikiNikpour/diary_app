import 'package:shamsi_date/shamsi_date.dart';

String normalize(String value) => value
    .toLowerCase()
    .replaceAll('ي', 'ی')
    .replaceAll('ى', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll(RegExp(r'[\u0640\u064b-\u065f\u0670]'), '')
    .replaceAll(RegExp(r'[\s\u200c]+'), ' ')
    .trim();

String dateOnly(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

bool validDate(String value) {
  final date = DateTime.tryParse('${value}T00:00:00Z');
  return date != null && dateOnly(date) == value &&
      date.year >= 1800 && date.year <= 2200;
}

String digits(Object value) => value.toString().replaceAllMapped(
  RegExp('[0-9]'),
  (match) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(match[0]!)],
);

String jalaliDate(String value) {
  final date = Jalali.fromDateTime(DateTime.parse('${value}T00:00:00Z'));
  return digits('${date.day} ${date.formatter.mN} ${date.year}');
}
