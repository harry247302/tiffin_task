import 'package:intl/intl.dart';

final _dateFmt = DateFormat('d MMM y');
final _dateTimeFmt = DateFormat('d MMM y, h:mm a');
final _apiFmt = DateFormat('yyyy-MM-dd');
final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

String fmtDate(DateTime d) => _dateFmt.format(d);
String fmtDateTime(DateTime d) => _dateTimeFmt.format(d);
String apiDate(DateTime d) => _apiFmt.format(d);
String fmtMoney(double v) => _money.format(v);

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}
