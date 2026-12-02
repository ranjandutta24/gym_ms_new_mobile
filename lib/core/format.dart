import 'package:intl/intl.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inr2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _dmy = DateFormat('d MMM yyyy');
final _dm = DateFormat('d MMM');
final _t = DateFormat('h:mm a');
final _my = DateFormat('MMMM yyyy');
final _wd = DateFormat('EEEE');

num toNum(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

/// Money: whole rupees without decimals, otherwise 2 decimals
String money(dynamic v) {
  if (v == null) return '—';
  final n = toNum(v);
  return n == n.roundToDouble() ? _inr.format(n) : _inr2.format(n);
}

/// 'YYYY-MM-DD' -> local date (no UTC shift); ISO timestamps -> local time
DateTime? toDate(dynamic v) {
  if (v == null || v == '') return null;
  if (v is DateTime) return v;
  final s = '$v';
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m != null) return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return DateTime.tryParse(s)?.toLocal();
}

String date(dynamic v) => toDate(v) == null ? '—' : _dmy.format(toDate(v)!);
String shortDate(dynamic v) => toDate(v) == null ? '—' : _dm.format(toDate(v)!);
String time(dynamic v) => toDate(v) == null ? '—' : _t.format(toDate(v)!).toLowerCase();
String dateTime(dynamic v) => toDate(v) == null ? '—' : '${shortDate(v)}, ${time(v)}';
String monthLabel(DateTime d) => _my.format(d);
String weekdayName(dynamic v) => toDate(v) == null ? '' : _wd.format(toDate(v)!);

String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String isoMonth(DateTime d) => DateFormat('yyyy-MM').format(d);

String duration(dynamic mins) {
  if (mins == null) return '—';
  final m = toNum(mins).round();
  final h = m ~/ 60;
  return h > 0 ? '${h}h ${(m % 60).toString().padLeft(2, '0')}m' : '${m}m';
}

String relDays(dynamic n) {
  if (n == null) return '';
  final d = toNum(n).round();
  if (d == 0) return 'today';
  if (d == 1) return 'tomorrow';
  if (d == -1) return 'yesterday';
  return d > 0 ? 'in $d days' : '${-d} days ago';
}

String initials(String? name) {
  final parts = (name ?? '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
  final s = parts.map((w) => w[0].toUpperCase()).join();
  return s.isEmpty ? '?' : s;
}

const _special = {'upi': 'UPI', 'bank_transfer': 'Bank transfer', 'mobile_app': 'Mobile app', 'qr': 'QR scan'};
String titleCase(String? s) {
  if (s == null || s.isEmpty) return '';
  return _special[s] ?? (s.replaceAll('_', ' ')[0].toUpperCase() + s.replaceAll('_', ' ').substring(1));
}

String invoiceTypeLabel(String? t) =>
    t == 'monthly' ? 'Membership fee' : t == 'registration' ? 'Registration fee' : 'Other charges';

/// Weekday numbers follow the API / JS: 0 = Sunday ... 6 = Saturday. Gym week starts Monday.
const week = [1, 2, 3, 4, 5, 6, 0];
const dayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const dayShort = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/// Dart DateTime.weekday is 1=Mon..7=Sun -> API weekday 0=Sun..6=Sat
int apiWeekday(DateTime d) => d.weekday % 7;
