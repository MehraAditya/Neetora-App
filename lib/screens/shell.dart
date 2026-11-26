import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../state/app_state.dart';
import '../theme/colors.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.bolt_outlined, Icons.bolt_rounded, 'Quick Test'),
    (Icons.assignment_outlined, Icons.assignment_rounded, 'Mock Tests'),
    (Icons.menu_book_outlined, Icons.menu_book_rounded, 'Practice'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Analytics'),
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().user;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: GestureDetector(onTap: () => shell.goBranch(0), child: const Logo(size: 30)),
        actions: [
          const _StreakChip(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Profile',
            onPressed: () => context.push('/profile'),
            icon: InitialAvatar(user?.initial ?? '?', size: 34),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: BrandColors.line))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            for (final (icon, selected, label) in _tabs) NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label),
          ],
        ),
      ),
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip();

  @override
  Widget build(BuildContext context) => Loader<Streak>(
        load: (app) => app.repo.streak(),
        skeleton: const SizedBox(width: 48),
        builder: (context, s, _) => Tooltip(
          message: s.activeToday ? 'Streak kept today' : 'Answer a question today to keep your streak',
          child: StreakFlame(count: s.current, dim: !s.activeToday),
        ),
      );
}

class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key, required this.count, this.dim = false, this.size = 15});
  final int count;
  final bool dim;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department_rounded, size: size + 5, color: dim ? BrandColors.brand200 : const Color(0xFFE8590C)),
            const SizedBox(width: 2),
            Text('$count', style: TextStyle(fontWeight: FontWeight.w800, fontSize: size, color: dim ? BrandColors.muted : BrandColors.ink)),
          ],
        ),
      );
}
