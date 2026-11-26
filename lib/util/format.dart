import 'package:intl/intl.dart';

String fmtDate(DateTime d) => DateFormat('d MMM yyyy').format(d);
String fmtDateTime(DateTime d) => DateFormat('d MMM, h:mm a').format(d);
String fmtDayLong(DateTime d) => DateFormat('EEEE, d MMMM').format(d);

/// 4 → "4", 3.5 → "3.5", −1 → "−1"
String fmtMarks(double v) {
  final s = v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  return s.startsWith('-') ? '−${s.substring(1)}' : s;
}

String fmtDuration(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${s.toString().padLeft(2, '0')}s';
  return '${s}s';
}

String clock(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

final _num = NumberFormat.decimalPattern('en_IN');
String fmtInt(int n) => _num.format(n);
