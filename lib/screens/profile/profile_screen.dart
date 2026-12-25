import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../config.dart';
import '../../data/india.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/otp_entry.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final u = app.user;
    if (u == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + navBarInset(context)),
        children: [
          AppCard(
            child: Row(
              children: [
                InitialAvatar(u.initial, size: 56),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u.name, style: serif(size: 22)),
                      const SizedBox(height: 2),
                      if (u.mobile != null) Text(fmtPhone(u.mobile), style: const TextStyle(color: BrandColors.muted, fontSize: 13.5)),
                      if (u.hasEmail) Text(u.email, style: const TextStyle(color: BrandColors.muted, fontSize: 13.5)),
                      if (u.memberSince != null) Text('Member since ${fmtDate(u.memberSince!)}', style: const TextStyle(color: BrandColors.muted, fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const _Group('Account'),
          _Menu(children: [
            _Item(icon: Icons.person_outline_rounded, label: 'Edit profile', onTap: () => _editProfile(context)),
            _Item(icon: Icons.flag_outlined, label: 'Target NEET year', value: u.targetYear != null ? 'NEET UG ${u.targetYear}' : 'Not decided', onTap: () => _editProfile(context)),
            _Item(icon: Icons.alternate_email_rounded, label: 'Email', value: u.hasEmail ? u.email : 'Add', onTap: () => _editEmail(context)),
          ]),
          const SizedBox(height: 18),
          const _Group('Alerts'),
          _Menu(children: [
            SwitchListTile(
              value: u.emailAlerts,
              activeThumbColor: BrandColors.brand700,
              secondary: const Icon(Icons.mail_outline_rounded, color: BrandColors.brand700, size: 22),
              title: const Text('Email me alerts', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              subtitle: Text(
                u.hasEmail ? 'New mock tests, your results and news. They always show under the bell too.' : 'New mock tests, your results and news. Add your email above to get them.',
                style: const TextStyle(fontSize: 12.5, color: BrandColors.muted),
              ),
              onChanged: (on) async {
                try {
                  app.setUser(await app.repo.setEmailAlerts(on));
                } catch (_) {
                  if (context.mounted) showToast(context, 'Couldn’t save. Check your connection and try again.');
                }
              },
            ),
          ]),
          const SizedBox(height: 18),
          const _Group('About'),
          _Menu(children: [
            _Item(icon: Icons.description_outlined, label: 'Terms of Use', onTap: () => context.push('/legal/terms')),
            _Item(icon: Icons.privacy_tip_outlined, label: 'Privacy Policy', onTap: () => context.push('/legal/privacy')),
            const _Item(icon: Icons.info_outline_rounded, label: 'App version', value: appVersion),
          ]),
          const SizedBox(height: 18),
          _Menu(children: [
            _Item(
              icon: Icons.logout_rounded,
              label: 'Log out',
              onTap: () async {
                final ok = await confirmDialog(context, title: 'Log out?', body: 'You can log back in any time with the same account.', confirm: 'Log out');
                if (ok) await app.signOut();
              },
            ),
          ]),
          const SizedBox(height: 26),
          Center(
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: BrandColors.wrong),
              onPressed: () => _deleteAccount(context),
              child: const Text('Delete account'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editProfile(BuildContext context) => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _EditProfileSheet());

  Future<void> _editEmail(BuildContext context) => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _EmailSheet());

  Future<void> _deleteAccount(BuildContext context) =>
      showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _DeleteAccountSheet());
}

class _Group extends StatelessWidget {
  const _Group(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4),
        child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 11.5, letterSpacing: 1.1, fontWeight: FontWeight.w700, color: BrandColors.muted)),
      );
}

class _Menu extends StatelessWidget {
  const _Menu({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(children: [for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(indent: 52), children[i]]]),
      );
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.label, this.value, this.onTap});
  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        leading: Icon(icon, color: BrandColors.brand700, size: 22),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Text(value!, overflow: TextOverflow.ellipsis, style: const TextStyle(color: BrandColors.muted, fontSize: 13.5)),
              ),
            if (onTap != null) const Icon(Icons.chevron_right_rounded, color: BrandColors.brand300),
          ],
        ),
      );
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet();

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final app = context.read<AppState>();
  late final name = TextEditingController(text: app.user!.name);
  late final city = TextEditingController(text: app.user!.city ?? '');
  late String? state = indianStates.contains(app.user!.state) ? app.user!.state : null;
  late int? year = app.user!.targetYear;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    city.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (name.text.trim().length < 2) return setState(() => error = 'Enter your full name.');
    if (state == null) return setState(() => error = 'Choose your state.');
    if (city.text.trim().length < 2) return setState(() => error = 'Enter your city.');
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final u = await app.repo.updateProfile(name: name.text.trim(), state: state!, city: city.text.trim(), targetYear: year);
      app.setUser(u);
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'Saved.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = e is AuthException ? e.message : 'Couldn’t save. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // A year chosen earlier that is no longer offered stays selectable.
    final years = [if (year != null && !targetYears.contains(year)) year!, ...targetYears];
    return _SheetBody(
      title: 'Edit profile',
      children: [
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(80)],
          decoration: const InputDecoration(labelText: 'Full name'),
        ),
        const SizedBox(height: 14),
        // The mobile number is the log-in, so it isn't edited here.
        TextField(controller: TextEditingController(text: fmtPhone(app.user!.mobile)), enabled: false, decoration: const InputDecoration(labelText: 'Mobile number')),
        const SizedBox(height: 14),
        DropdownButtonFormField<String>(
          initialValue: state,
          isExpanded: true,
          menuMaxHeight: 420,
          decoration: const InputDecoration(labelText: 'State'),
          items: [for (final s in indianStates) DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => state = v),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: city,
          textCapitalization: TextCapitalization.words,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: const InputDecoration(labelText: 'City'),
        ),
        const SizedBox(height: 14),
        DropdownButtonFormField<int?>(
          initialValue: year,
          decoration: const InputDecoration(labelText: 'Target NEET year'),
          items: [
            // Once a year is chosen it can be changed, not cleared.
            if (year == null) const DropdownMenuItem(value: null, child: Text('Not decided yet')),
            for (final y in years) DropdownMenuItem(value: y, child: Text('NEET UG $y')),
          ],
          onChanged: (v) => setState(() => year = v),
        ),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w600))),
        const SizedBox(height: 18),
        FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : 'Save changes')),
      ],
    );
  }
}

/// Add or change the email. The new address is confirmed with a 6-digit code sent to it.
class _EmailSheet extends StatefulWidget {
  const _EmailSheet();

  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends State<_EmailSheet> {
  late final app = context.read<AppState>();
  final email = TextEditingController();
  bool busy = false;
  String? error;
  ({String email, int resendIn})? sent;

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final address = email.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) return setState(() => error = 'Enter a valid email address.');
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final wait = await app.repo.requestEmailCode(address);
      if (mounted) setState(() => sent = (email: address, resendIn: wait));
    } catch (e) {
      if (mounted) setState(() => error = e is AuthException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final has = app.user!.hasEmail;
    final s = sent;
    if (s != null) {
      return _SheetBody(
        title: 'Confirm your email',
        children: [
          OtpEntry(
            sentTo: s.email,
            resendIn: s.resendIn,
            submitLabel: 'Confirm email',
            backLabel: 'Change email',
            onBack: () => setState(() => sent = null),
            onResend: () => app.repo.requestEmailCode(s.email),
            onVerify: (code) async {
              app.setUser(await app.repo.confirmEmailCode(code));
              if (!context.mounted) return;
              Navigator.pop(context);
              showToast(context, 'Email saved.');
            },
          ),
        ],
      );
    }
    return _SheetBody(
      title: has ? 'Change email' : 'Add your email',
      children: [
        Text(
          has ? 'Now: ${app.user!.email}' : 'Results, scorecards and news from Neetora can be sent here.',
          style: const TextStyle(color: BrandColors.muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: InputDecoration(labelText: has ? 'New email' : 'Email'),
          onSubmitted: (_) => _send(),
        ),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w600))),
        const SizedBox(height: 18),
        FilledButton(onPressed: busy ? null : _send, child: Text(busy ? 'Sending code…' : 'Send code')),
      ],
    );
  }
}

/// Deleting the account is permanent. The server needs a log-in from the last 24 hours.
class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  bool busy = false;
  String? error;

  Future<void> _delete() async {
    final app = context.read<AppState>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await app.repo.deleteAccount();
      if (mounted) Navigator.pop(context);
      app.setUser(null);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = e is AuthException ? e.message : 'Couldn’t delete your account. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => _SheetBody(
        title: 'Delete your account?',
        children: [
          const Text(
            'This permanently deletes your profile, test attempts, results and analytics. It can’t be undone.',
            style: TextStyle(height: 1.45, color: BrandColors.ink),
          ),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w600))),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BrandColors.wrong),
            onPressed: busy ? null : _delete,
            child: Text(busy ? 'Deleting…' : 'Delete account'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ],
      );
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 20 + _bottom(context)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Text(title, style: serif(size: 22)), const SizedBox(height: 16), ...children],
        ),
      );
}

/// Keyboard height when it's open, otherwise the navigation bar's.
double _bottom(BuildContext context) {
  final keyboard = MediaQuery.viewInsetsOf(context).bottom;
  return keyboard > 0 ? keyboard : navBarInset(context);
}
