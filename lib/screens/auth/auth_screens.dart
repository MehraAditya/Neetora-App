import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/logo.dart';

/// Cream page with the logo on top, used by every signed-out screen.
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.title, required this.subtitle, required this.children, this.showBack = false});
  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: BrandColors.cream200,
        appBar: showBack ? AppBar(backgroundColor: BrandColors.cream200) : null,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!showBack) ...[const SizedBox(height: 12), const Center(child: Logo(size: 40)), const SizedBox(height: 28)],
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
                          const SizedBox(height: 6),
                          Text(subtitle, style: const TextStyle(color: BrandColors.muted, fontSize: 14.5)),
                          const SizedBox(height: 22),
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

const _googleG = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
<path fill="#FFC107" d="M43.6 20.1H42V20H24v8h11.3C33.7 32.7 29.2 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.6-.4-3.9z"/>
<path fill="#FF3D00" d="m6.3 14.7 6.6 4.8C14.7 15.1 19 12 24 12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 16.3 4 9.7 8.3 6.3 14.7z"/>
<path fill="#4CAF50" d="M24 44c5.2 0 9.9-2 13.4-5.2l-6.2-5.2C29.2 35.1 26.7 36 24 36c-5.2 0-9.6-3.3-11.3-7.9l-6.5 5C9.5 39.6 16.2 44 24 44z"/>
<path fill="#1976D2" d="M43.6 20.1H42V20H24v8h11.3c-.8 2.2-2.2 4.2-4.1 5.6l6.2 5.2C37 39.2 44 34 44 24c0-1.3-.1-2.6-.4-3.9z"/>
</svg>''';

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onPressed, required this.busy});
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: busy ? null : onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.string(_googleG, width: 20, height: 20),
            const SizedBox(width: 10),
            const Text('Continue with Google', style: TextStyle(color: BrandColors.ink)),
          ],
        ),
      );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Row(
          children: [
            Expanded(child: Divider()),
            Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(color: BrandColors.muted, fontSize: 13))),
            Expanded(child: Divider()),
          ],
        ),
      );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
            ?trailing,
          ],
        ),
      );
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({required this.controller, this.hint, this.validator, this.onSubmitted});
  final TextEditingController controller;
  final String? hint;
  final String? Function(String?)? validator;
  final VoidCallback? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _show = false;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: !_show,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.password],
        validator: widget.validator,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          hintText: widget.hint,
          suffixIcon: IconButton(
            tooltip: _show ? 'Hide password' : 'Show password',
            icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: BrandColors.muted),
            onPressed: () => setState(() => _show = !_show),
          ),
        ),
      );
}

String? _emailError(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Enter your email';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Enter a valid email';
  return null;
}

String? _mobileError(String? v) {
  final s = (v ?? '').replaceAll(RegExp(r'\D'), '');
  if (s.isEmpty) return 'Enter your mobile number';
  if (!RegExp(r'^[6-9]\d{9}$').hasMatch(s)) return 'Enter a valid 10-digit Indian mobile number';
  return null;
}

class _MobileField extends StatelessWidget {
  const _MobileField({required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
        validator: _mobileError,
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

class _YearField extends StatelessWidget {
  const _YearField({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
        initialValue: value,
        borderRadius: BorderRadius.circular(12),
        dropdownColor: Colors.white,
        items: [for (final y in targetYears) DropdownMenuItem(value: y, child: Text('NEET UG $y'))],
        onChanged: (v) => onChanged(v ?? value),
      );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);
  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: BrandColors.wrongBg, borderRadius: BorderRadius.circular(10)),
          child: Text(message!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w600, fontSize: 13.5)),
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

// ---- Log in -----------------------------------------------------------------------

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<UserProfile> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await action();
      if (mounted) context.read<AppState>().setUser(user);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final repo = context.read<AppState>().repo;
    _run(() => repo.signIn(email: _email.text.trim(), password: _password.text));
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppState>().repo;
    return _AuthScaffold(
      title: 'Welcome back',
      subtitle: 'Log in to continue your NEET preparation.',
      children: [
        _GoogleButton(busy: _busy, onPressed: () => _run(repo.signInWithGoogle)),
        const _OrDivider(),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _FieldLabel('Email'),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: _emailError,
                ),
                const SizedBox(height: 16),
                _FieldLabel(
                  'Password',
                  trailing: GestureDetector(
                    onTap: () => context.push('/forgot-password'),
                    child: const Text('Forgot password?', style: TextStyle(color: BrandColors.brand700, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ),
                _PasswordField(
                  controller: _password,
                  validator: (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 22),
                _ErrorText(_error),
                FilledButton(onPressed: _busy ? null : _submit, child: _BusyLabel(_busy, 'Log In')),
              ],
            ),
          ),
        ),
        _SwitchLink(prompt: 'New to BYD Prep?', action: 'Create a free account', onTap: () => context.go('/signup')),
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
  final _email = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  int _year = targetYears.first;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _mobile, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<UserProfile> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await action();
      if (mounted) context.read<AppState>().setUser(user);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final repo = context.read<AppState>().repo;
    _run(() => repo.signUp(
          name: _name.text.trim(),
          email: _email.text.trim(),
          mobile: _mobile.text,
          password: _password.text,
          targetYear: _year,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppState>().repo;
    return _AuthScaffold(
      title: 'Create your free account',
      subtitle: 'Start practising for NEET UG in under a minute.',
      children: [
        _GoogleButton(busy: _busy, onPressed: () => _run(repo.signInWithGoogle)),
        const _OrDivider(),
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
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null,
                ),
                const SizedBox(height: 16),
                const _FieldLabel('Email'),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: _emailError,
                ),
                const SizedBox(height: 16),
                const _FieldLabel('Mobile number'),
                _MobileField(controller: _mobile),
                const SizedBox(height: 16),
                const _FieldLabel('Preparing for'),
                _YearField(value: _year, onChanged: (y) => setState(() => _year = y)),
                const SizedBox(height: 16),
                const _FieldLabel('Password'),
                _PasswordField(
                  controller: _password,
                  hint: 'At least 8 characters',
                  validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 22),
                _ErrorText(_error),
                FilledButton(onPressed: _busy ? null : _submit, child: _BusyLabel(_busy, 'Create Free Account')),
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

// ---- Forgot password -------------------------------------------------------------------

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await context.read<AppState>().repo.sendPasswordReset(_email.text.trim());
    if (mounted) {
      setState(() {
        _busy = false;
        _sentTo = _email.text.trim();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sentTo != null) {
      return _AuthScaffold(
        showBack: true,
        title: 'Check your inbox',
        subtitle: 'If an account exists for $_sentTo, we’ve sent a link to reset your password. It expires in 1 hour.',
        children: [
          FilledButton(onPressed: () => context.go('/login'), child: const Text('Back to log in')),
          const SizedBox(height: 8),
          TextButton(onPressed: () => setState(() => _sentTo = null), child: const Text('Use a different email')),
        ],
      );
    }
    return _AuthScaffold(
      showBack: true,
      title: 'Forgot your password?',
      subtitle: 'Enter the email you signed up with and we’ll send you a reset link.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FieldLabel('Email'),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: _emailError,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 22),
              FilledButton(onPressed: _busy ? null : _submit, child: _BusyLabel(_busy, 'Send reset link')),
            ],
          ),
        ),
      ],
    );
  }
}

// ---- Complete profile (after Google sign-in) ----------------------------------------------

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  int _year = targetYears.first;
  bool _busy = false;

  @override
  void dispose() {
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final app = context.read<AppState>();
    final user = await app.repo.completeProfile(mobile: _mobile.text, targetYear: _year);
    app.setUser(user);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return _AuthScaffold(
      title: 'One more step',
      subtitle: 'Hi ${app.user?.firstName ?? ''}, add your mobile number to finish setting up your account.',
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _FieldLabel('Mobile number'),
              _MobileField(controller: _mobile),
              const SizedBox(height: 16),
              const _FieldLabel('Preparing for'),
              _YearField(value: _year, onChanged: (y) => setState(() => _year = y)),
              const SizedBox(height: 22),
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

/// Placeholder until the site has its domain: the app will open the live
/// /terms and /privacy pages from the website.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final String doc;

  @override
  Widget build(BuildContext context) {
    final title = doc == 'privacy' ? 'Privacy Policy' : 'Terms of Use';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const Padding(
        padding: EdgeInsets.all(20),
        child: EmptyState(
          icon: Icons.description_outlined,
          title: 'Opens from the website',
          body: 'This page will show the same policy as the BYD Prep website once the domain is live.',
        ),
      ),
    );
  }
}
