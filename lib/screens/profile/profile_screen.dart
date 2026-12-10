import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';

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
                      Text(u.email, style: const TextStyle(color: BrandColors.muted, fontSize: 13.5)),
                      if (u.mobile != null) Text('+91 ${u.mobile}', style: const TextStyle(color: BrandColors.muted, fontSize: 13.5)),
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
            _Item(icon: Icons.flag_outlined, label: 'Preparing for', value: u.targetYear != null ? 'NEET UG ${u.targetYear}' : 'Not set', onTap: () => _editProfile(context)),
            _Item(icon: Icons.lock_outline_rounded, label: 'Change password', onTap: () => _changePassword(context)),
          ]),
          const SizedBox(height: 18),
          const _Group('About'),
          _Menu(children: [
            _Item(icon: Icons.description_outlined, label: 'Terms of Use', onTap: () => context.push('/legal/terms')),
            _Item(icon: Icons.privacy_tip_outlined, label: 'Privacy Policy', onTap: () => context.push('/legal/privacy')),
            const _Item(icon: Icons.info_outline_rounded, label: 'App version', value: '1.0.0 (preview)'),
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

  Future<void> _changePassword(BuildContext context) => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _ChangePasswordSheet());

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
            if (value != null) Text(value!, style: const TextStyle(color: BrandColors.muted, fontSize: 13.5)),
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
  late int year = app.user!.targetYear ?? targetYears.first;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (name.text.trim().length < 2) return;
    setState(() => busy = true);
    final u = await app.repo.updateProfile(name: name.text.trim(), targetYear: year);
    app.setUser(u);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => _SheetBody(
        title: 'Edit profile',
        children: [
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name')),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: year,
            decoration: const InputDecoration(labelText: 'Preparing for'),
            items: [for (final y in targetYears) DropdownMenuItem(value: y, child: Text('NEET UG $y'))],
            onChanged: (v) => setState(() => year = v ?? year),
          ),
          const SizedBox(height: 10),
          const Text('To change your mobile number or email, contact Neetora support.', style: TextStyle(fontSize: 12.5, color: BrandColors.muted)),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : 'Save changes')),
        ],
      );
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final current = TextEditingController();
  final next = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (next.text.length < 8) {
      setState(() => error = 'Use at least 8 characters for the new password.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await context.read<AppState>().repo.changePassword(current: current.text, next: next.text);
      if (!mounted) return;
      Navigator.pop(context);
      showToast(context, 'Password changed.');
    } on AuthException catch (e) {
      setState(() {
        busy = false;
        error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _SheetBody(
        title: 'Change password',
        children: [
          TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
          const SizedBox(height: 14),
          TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: 'New password', hintText: 'At least 8 characters')),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error!, style: const TextStyle(color: BrandColors.wrong, fontWeight: FontWeight.w600))),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : 'Change password')),
        ],
      );
}

/// Deleting the account is permanent, so the server asks for the password again.
class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (password.text.isEmpty) {
      setState(() => error = 'Enter your password to confirm.');
      return;
    }
    final app = context.read<AppState>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await app.repo.deleteAccount(password: password.text);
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
          const SizedBox(height: 14),
          TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Your password')),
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
