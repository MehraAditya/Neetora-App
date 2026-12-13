import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/repository.dart';
import '../theme/colors.dart';

const _codeLength = 6;

/// A wait this long means the day's codes are used up: no countdown is shown.
const _limitSeconds = 60 * 60;

/// What the resend line says while waiting: "45s" under a minute, then "1:30"; past an hour
/// the day's codes are used up.
String resendWaitText(int seconds) {
  if (seconds > _limitSeconds) return 'No more codes today. Try again after 24 hours.';
  if (seconds < 60) return 'Resend code in ${seconds}s';
  return 'Resend code in ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// What the mobile-number box keeps as the student types or pastes (same rules as the website):
/// digits only, never more than ten; the first digit must be 6, 7, 8 or 9; once ten digits are
/// in, further typing changes nothing; a pasted longer number (+91 98765 43210, 09876543210)
/// keeps its last ten digits.
String mobileDigits(String typed, [String previous = '']) {
  var d = typed.replaceAll(RegExp(r'\D'), '');
  if (d.length > 10) {
    // One more key on a full box is ignored; anything longer is a paste with a prefix.
    if (previous.length == 10 && d.length == 11) return previous;
    d = d.substring(d.length - 10);
  }
  return d.replaceFirst(RegExp(r'^[0-5]+'), '');
}

class MobileDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final d = mobileDigits(newValue.text, oldValue.text);
    if (d == oldValue.text) return oldValue;
    if (d == newValue.text) return newValue;
    return TextEditingValue(text: d, selection: TextSelection.collapsed(offset: d.length));
  }
}

/// The "enter the 6-digit code" step, shared by log-in, sign-up and the email change.
/// [onVerify] and [onResend] throw an [AuthException] when the server refuses.
class OtpEntry extends StatefulWidget {
  const OtpEntry({
    super.key,
    required this.sentTo,
    required this.resendIn,
    required this.submitLabel,
    required this.backLabel,
    required this.onVerify,
    required this.onResend,
    required this.onBack,
  });

  /// Where the code went, e.g. "+91 98765 43210".
  final String sentTo;

  /// Seconds before another code may be asked for.
  final int resendIn;
  final String submitLabel;
  final String backLabel;
  final Future<void> Function(String code) onVerify;

  /// Sends a new code; answers with the seconds to wait before the next one.
  final Future<int> Function() onResend;
  final VoidCallback onBack;

  @override
  State<OtpEntry> createState() => _OtpEntryState();
}

class _OtpEntryState extends State<OtpEntry> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  late int _wait = widget.resendIn;
  bool _busy = false;
  String? _error;
  String? _note;

  @override
  void initState() {
    super.initState();
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _startTimer() {
    _timer?.cancel();
    if (_wait <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_busy || _code.text.length != _codeLength) return;
    setState(() {
      _busy = true;
      _error = null;
      _note = null;
    });
    try {
      await widget.onVerify(_code.text);
    } catch (e) {
      if (!mounted) return;
      _code.clear();
      setState(() => _error = e is AuthException ? e.message : 'Something went wrong. Please try again.');
      _focus.requestFocus();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _error = null;
      _note = null;
    });
    try {
      final wait = await widget.onResend();
      if (!mounted) return;
      _code.clear();
      setState(() {
        _wait = wait;
        _note = 'We’ve sent a new code.';
      });
      _startTimer();
    } catch (e) {
      if (mounted) setState(() => _error = e is AuthException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              style: const TextStyle(color: BrandColors.muted, fontSize: 14.5, height: 1.4),
              children: [
                const TextSpan(text: 'Enter the 6-digit code sent to '),
                TextSpan(text: widget.sentTo, style: const TextStyle(color: BrandColors.ink, fontWeight: FontWeight.w700)),
                const TextSpan(text: '.'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            focusNode: _focus,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(_codeLength)],
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 10),
            decoration: const InputDecoration(hintText: '••••••', hintStyle: TextStyle(fontSize: 26, letterSpacing: 10, color: BrandColors.brand300)),
            onChanged: (v) {
              if (v.length == _codeLength) _verify();
            },
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 14),
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: BrandColors.wrongBg, borderRadius: BorderRadius.circular(10)),
              child: Text(_error!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w600, fontSize: 13.5)),
            )
          else if (_note != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(_note!, style: const TextStyle(color: BrandColors.muted, fontWeight: FontWeight.w600, fontSize: 13.5)),
            ),
          FilledButton(
            onPressed: _busy || _code.text.length != _codeLength ? null : _verify,
            child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(widget.submitLabel),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_wait > 0)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(resendWaitText(_wait), style: const TextStyle(color: BrandColors.muted, fontSize: 13.5)),
                  ),
                )
              else
                TextButton(onPressed: _busy ? null : _resend, child: const Text('Resend code')),
              TextButton(onPressed: _busy ? null : widget.onBack, child: Text(widget.backLabel)),
            ],
          ),
        ],
      );
}
