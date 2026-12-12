import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/india.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/logo.dart';
import '../../widgets/otp_entry.dart';

/// Cream page with the logo on top, used by every signed-out screen.
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.title, required this.subtitle, required this.children});
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: BrandColors.cream200,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    const Center(child: Logo(size: 40)),
                    const SizedBox(height: 28),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: BrandColors.line),
                        boxShadow: const [BoxShadow(color: Color(0x0F47091A), blurRadius: 24, offset: Offset(0, 8))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(title, style: serif(size: 26, height: 1.15)),
                          if (subtitle != null) ...[
                            const SizedBox(height: 6),
                            Text(subtitle!, style: const TextStyle(color: BrandColors.muted, fontSize: 14.5)),
                            const SizedBox(height: 22),
                          ] else
                            const SizedBox(height: 10),
                          ...children,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      );
}

String? _mobileError(String? v) {
  final s = (v ?? '').replaceAll(RegExp(r'\D'), '');
  if (s.isEmpty) return 'Enter your mobile number';
  if (!RegExp(r'^[6-9]\d{9}$').hasMatch(s)) return 'Enter a valid 10-digit mobile number';
  return null;
}

class _MobileField extends StatelessWidget {
  const _MobileField({required this.controller, this.onSubmitted});
  final TextEditingController controller;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        // Ten digits, the first 6 to 9; a pasted "+91 98765 43210" keeps its last ten.
        inputFormatters: [MobileDigitsFormatter()],
        maxLength: 10,
        maxLengthEnforcement: MaxLengthEnforcement.none,
        buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
        validator: _mobileError,
        onFieldSubmitted: (_) => onSubmitted?.call(),
        decoration: const InputDecoration(
          hintText: '98765 43210',
          prefixIcon: Padding(
            padding: EdgeInsets.only(left: 14, right: 8),
            child: Text('+91', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 0),
        ),
      );
}

class _StateField extends StatelessWidget {
  const _StateField({required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        menuMaxHeight: 420,
        borderRadius: BorderRadius.circular(12),
        dropdownColor: Colors.white,
        hint: const Text('Select state'),
        validator: (v) => v == null ? 'Choose your state' : null,
        items: [for (final s in indianStates) DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))],
        onChanged: onChanged,
      );
}

class _CityField extends StatelessWidget {
  const _CityField({required this.controller, this.action = TextInputAction.next});
  final TextEditingController controller;
  final TextInputAction action;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        textCapitalization: TextCapitalization.words,
        textInputAction: action,
        autofillHints: const [AutofillHints.addressCity],
        inputFormatters: [LengthLimitingTextInputFormatter(60)],
        validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your city' : null,
      );
}

/// Optional: "Not decided yet" is a real answer.
class _YearField extends StatelessWidget {
  const _YearField({required this.value, required this.onChanged});
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int?>(
        initialValue: value,
        borderRadius: BorderRadius.circular(12),
        dropdownColor: Colors.white,
        items: [
          const DropdownMenuItem(value: null, child: Text('Not decided yet')),
          for (final y in targetYears) DropdownMenuItem(value: y, child: Text('NEET UG $y')),
        ],
        onChanged: onChanged,
      );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message, {this.action, this.onAction});
  final String? message;

  /// A way out offered with the error ("Log in", "Create a free account").
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: BrandColors.wrongBg, borderRadius: BorderRadius.circular(10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w600, fontSize: 13.5)),
              if (action != null)
                GestureDetector(
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(action!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w800, fontSize: 13.5, decoration: TextDecoration.underline, decorationColor: BrandColors.wrong)),
                  ),
                ),
            ],
          ),
        );
}

class _BusyLabel extends StatelessWidget {
  const _BusyLabel(this.busy, this.label);
  final bool busy;
  final String label;

  @override
  Widget build(BuildContext context) => busy
      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
      : Text(label);
}

class _SwitchLink extends StatelessWidget {
  const _SwitchLink({required this.prompt, required this.action, required this.onTap});
  final String prompt;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(prompt, style: const TextStyle(color: BrandColors.muted, fontSize: 14)),
            TextButton(onPressed: onTap, style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)), child: Text(action)),
          ],
        ),
      );
}

/// A code has gone out to this number.
typedef _Sent = ({String mobile, int resendIn});

/// The code step of log-in and sign-up: the right code signs the student in.
class _OtpScreen extends StatelessWidget {
  const _OtpScreen({required this.title, required this.sent, required this.submitLabel, required this.onResend, required this.onBack});
  final String title;
  final _Sent sent;
  final String submitLabel;
  final Future<int> Function() onResend;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => _AuthScaffold(
        title: title,
        subtitle: null,
        children: [
          OtpEntry(
            sentTo: fmtPhone('+91${sent.mobile}'),
            resendIn: sent.resendIn,
            submitLabel: submitLabel,
            backLabel: 'Change number',
            onBack: onBack,
            onResend: onResend,
            onVerify: (code) async {
              final app = context.read<AppState>();
              app.setUser(await app.repo.verifyOtp(mobile: sent.mobile, code: code));
            },
          ),
        ],
      );
}

// ---- Log in -----------------------------------------------------------------------

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  bool _busy = false;
  AuthException? _error;
  _Sent? _sent;

  @override
  void dispose() {
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final repo = context.read<AppState>().repo;
    final mobile = _mobile.text;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final wait = await repo.requestLoginOtp(mobile);
      if (mounted) setState(() => _sent = (mobile: mobile, resendIn: wait));
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e);
    } catch (_) {
      if (mounted) setState(() => _error = const AuthException('Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sent;
    if (sent != null) {
      return _OtpScreen(
        title: 'Enter your code',
        sent: sent,
        submitLabel: 'Log In',
        onBack: () => setState(() => _sent = null),
        onResend: () => context.read<AppState>().repo.requestLoginOtp(sent.mobile),
      );
    }
    return _AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Log in with your mobile number to continue.',
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _FieldLabel('Mobile number'),
                _MobileField(controller: _mobile, onSubmitted: _submit),
                const SizedBox(height: 22),
                _ErrorText(
                  _error?.message,
                  action: _error?.noAccount == true ? 'Create a free account' : null,
                  onAction: () => context.go('/signup'),
                ),
                FilledButton(onPressed: _busy ? null : _submit, child: _BusyLabel(_busy, 'Send OTP')),
              ],
            ),
          ),
        ),
        _SwitchLink(prompt: 'New to Neetora?', action: 'Create a free account', onTap: () => context.go('/signup')),
      ],
    );
  }
}

// ---- Sign up ----------------------------------------------------------------------

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _city = TextEditingController();
  String? _state;
  int? _year;
  bool _busy = false;
  AuthException? _error;
  _Sent? _sent;

  @override
  void dispose() {
    for (final c in [_name, _mobile, _city]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Asks for a code with the details as they were typed; "Resend" repeats it.
  Future<int> _request(String mobile) => context.read<AppState>().repo.requestSignUpOtp(
        name: _name.text.trim(),
        mobile: mobile,
        state: _state!,
        city: _city.text.trim(),
        targetYear: _year,
      );

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final mobile = _mobile.text;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final wait = await _request(mobile);
      if (mounted) setState(() => _sent = (mobile: mobile, resendIn: wait));
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e);
    } catch (_) {
      if (mounted) setState(() => _error = const AuthException('Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sent;
    if (sent != null) {
      return _OtpScreen(
        title: 'Confirm your mobile number',
        sent: sent,
        submitLabel: 'Create Free Account',
        onBack: () => setState(() => _sent = null),
        onResend: () => _request(sent.mobile),
      );
    }
    return _AuthScaffold(
      title: 'Create your free account',
      subtitle: 'Start practising for NEET UG in under a minute.',
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _FieldLabel('Full name'),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  inputFormatters: [LengthLimitingTextInputFormatter(80)],
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your full name' : null,
                ),
                const SizedBox(height: 16),
                const _FieldLabel('Mobile number'),
                _MobileField(controller: _mobile),
                const SizedBox(height: 16),
                const _FieldLabel('State'),
                _StateField(value: _state, onChanged: (s) => setState(() => _state = s)),
                const SizedBox(height: 16),
                const _FieldLabel('City'),
                _CityField(controller: _city, action: TextInputAction.done),
                const SizedBox(height: 16),
                const _FieldLabel('Target NEET year (optional)'),
                _YearField(value: _year, onChanged: (y) => setState(() => _year = y)),
                const SizedBox(height: 22),
                _ErrorText(
                  _error?.message,
                  action: _error?.accountExists == true ? 'Log in' : null,
                  onAction: () => context.go('/login'),
                ),
                FilledButton(onPressed: _busy ? null : _submit, child: _BusyLabel(_busy, 'Send OTP')),
                const SizedBox(height: 14),
                const _TermsLine(),
              ],
            ),
          ),
        ),
        _SwitchLink(prompt: 'Already have an account?', action: 'Log in', onTap: () => context.go('/login')),
      ],
    );
  }
}

class _TermsLine extends StatelessWidget {
  const _TermsLine();

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(color: BrandColors.brand700, fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: BrandColors.brand300);
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        const Text('By creating an account you agree to our ', style: TextStyle(fontSize: 12.5, color: BrandColors.muted)),
        GestureDetector(onTap: () => context.push('/legal/terms'), child: Text('Terms', style: const TextStyle(fontSize: 12.5).merge(link))),
        const Text(' and ', style: TextStyle(fontSize: 12.5, color: BrandColors.muted)),
        GestureDetector(onTap: () => context.push('/legal/privacy'), child: Text('Privacy Policy', style: const TextStyle(fontSize: 12.5).merge(link))),
        const Text('.', style: TextStyle(fontSize: 12.5, color: BrandColors.muted)),
      ],
    );
  }
}

// ---- Complete profile (accounts made before state and city were asked) -------------------------------

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final _city = TextEditingController(text: context.read<AppState>().user?.city ?? '');
  late String? _state = indianStates.contains(context.read<AppState>().user?.state) ? context.read<AppState>().user!.state : null;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final app = context.read<AppState>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      app.setUser(await app.repo.completeProfile(state: _state!, city: _city.text.trim()));
    } catch (e) {
      if (mounted) setState(() => _error = e is AuthException ? e.message : 'Couldn’t save. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return _AuthScaffold(
      title: 'One more step',
      subtitle: 'Hi ${app.user?.firstName ?? ''}, tell us where you study to finish setting up your account.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FieldLabel('State'),
              _StateField(value: _state, onChanged: (s) => setState(() => _state = s)),
              const SizedBox(height: 16),
              const _FieldLabel('City'),
              _CityField(controller: _city, action: TextInputAction.done),
              const SizedBox(height: 22),
              _ErrorText(_error),
              FilledButton(onPressed: _busy ? null : _submit, child: _BusyLabel(_busy, 'Continue')),
              const SizedBox(height: 8),
              TextButton(onPressed: _busy ? null : app.signOut, child: const Text('Use a different account')),
            ],
          ),
        ),
      ],
    );
  }
}

// ---- Legal ----------------------------------------------------------------------------
