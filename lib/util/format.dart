import 'package:intl/intl.dart';

// Every date and time the app shows is India time (IST, UTC+5:30), whatever timezone the phone
// or the server is set to, as on the website (Asia/Kolkata). Times are stored and sent as
// absolute instants; only display converts. India has no daylight saving, so the offset is fixed.
const istOffset = Duration(hours: 5, minutes: 30);

/// [d] as India wall-clock time (a UTC DateTime whose fields read as IST).
DateTime ist(DateTime d) => d.toUtc().add(istOffset);

/// Now, in India.
DateTime istNow() => ist(DateTime.now());

String fmtDate(DateTime d) => DateFormat('d MMM yyyy').format(ist(d));
String fmtDateTime(DateTime d) => '${DateFormat('d MMM, h:mm a').format(ist(d))} IST';
String fmtDayLong(DateTime d) => DateFormat('EEEE, d MMMM').format(ist(d));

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

/// "+919876543210" → "+91 98765 43210"; other numbers are shown as stored (same as the website).
String fmtPhone(String? e164) {
  if (e164 == null) return '';
  final m = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(e164);
  return m == null ? e164 : '+91 ${m[1]} ${m[2]}';
}

/// The ten digits a student types after "+91". Empty for numbers from other countries.
String phoneDigits(String? e164) => RegExp(r'^\+91(\d{10})$').firstMatch(e164 ?? '')?.group(1) ?? '';
