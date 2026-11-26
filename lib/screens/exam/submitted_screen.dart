import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../exam/offline_session.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';

/// Shown after a mock is submitted. Full screen and Do Not Disturb have already ended. It says
/// nothing about sending answers: that happens on its own whenever the phone is online.
class SubmittedScreen extends StatelessWidget {
  const SubmittedScreen({super.key, required this.reason});
  final SubmitReason reason;

  @override
  Widget build(BuildContext context) {
    final line = switch (reason) {
      SubmitReason.student => 'Your answers are locked and can’t be changed.',
      SubmitReason.timeUp => 'Time was up, so your test was submitted automatically.',
      SubmitReason.connection => 'Your phone went online again after the last warning, so your test was submitted automatically.',
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/mocks');
      },
      child: Scaffold(
        backgroundColor: BrandColors.cream200,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(color: BrandColors.correctBg, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 42, color: BrandColors.correct),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Test submitted', textAlign: TextAlign.center, style: serif(size: 30)),
                const SizedBox(height: 10),
                Text(line, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.5, color: BrandColors.ink)),
                const SizedBox(height: 6),
                const Text('Your result will appear in Mock Tests.', textAlign: TextAlign.center, style: TextStyle(color: BrandColors.muted, fontSize: 14.5)),
                const Spacer(),
                FilledButton(onPressed: () => context.go('/mocks'), child: const Text('Go to Mock Tests')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
