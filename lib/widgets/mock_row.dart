import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models.dart';
import '../exam/offline_session.dart';
import '../theme/colors.dart';
import '../util/format.dart';
import 'common.dart';

/// One mock test in a list, with the action that fits its state.
class MockRow extends StatelessWidget {
  const MockRow({super.key, required this.test, this.local});
  final MockTest test;

  /// This phone's attempt at the mock, if it hasn't reached the server yet.
  final OfflineSession? local;

  @override
  Widget build(BuildContext context) {
    final t = test;
    final meta = '${t.questionCount} questions · ${t.durationMinutes} min';

    Widget? badge;
    Widget? action;
    String? note;
    final l = local;
    if (l != null && l.submitted) {
      badge = const Pill('Submitted', tone: Tone.green);
      note = 'Result awaited';
    } else if (l != null && l.started) {
      badge = const Pill('In progress', tone: Tone.amber);
      action = FilledButton(style: _small, onPressed: () => context.push('/test/${t.id}'), child: const Text('Resume'));
    } else {
    switch (t.state) {
      case MockState.upcoming:
        badge = _CountdownPill(target: t.opensAt!, live: t.live);
        note = 'Opens ${fmtDateTime(t.opensAt!)}';
      case MockState.open:
        action = FilledButton(style: _small, onPressed: () => context.push('/test/${t.id}'), child: const Text('Start mock'));
      case MockState.inProgress:
        badge = const Pill('In progress', tone: Tone.amber);
        action = FilledButton(style: _small, onPressed: () => context.push('/test/${t.id}'), child: const Text('Resume'));
      case MockState.pendingResults:
        note = t.releaseAt != null ? 'Result on ${fmtDateTime(t.releaseAt!)}' : 'Result awaited';
      case MockState.results:
        badge = const Pill('Result declared', tone: Tone.green);
        action = OutlinedButton(style: _smallOutlined, onPressed: () => context.push('/result/${t.resultId}'), child: const Text('View result'));
      case MockState.closed:
        badge = const Pill('Entry closed', tone: Tone.grey);
    }
    }

    return InkWell(
      onTap: () => context.push('/test/${t.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 3),
                  Text(meta, style: const TextStyle(fontSize: 12.5, color: BrandColors.muted)),
                  if (badge != null || note != null) const SizedBox(height: 7),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ?badge,
                      if (note != null) Text(note, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BrandColors.muted)),
                    ],
                  ),
                ],
              ),
            ),
            if (action != null) ...[const SizedBox(width: 12), action],
          ],
        ),
      ),
    );
  }

  static final _small = FilledButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14), textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700));
  static final _smallOutlined = OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14), textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700));
}

class _CountdownPill extends StatelessWidget {
  const _CountdownPill({required this.target, required this.live});
  final DateTime target;
  final bool live;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
        decoration: BoxDecoration(color: const Color(0xFFFDE8E8), borderRadius: BorderRadius.circular(999)),
        child: Countdown(
          target: target,
          prefix: live ? 'Live in' : 'Opens in',
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFB42318)),
        ),
      );
}

/// Card that stacks rows with dividers between them.
class DividedCard extends StatelessWidget {
  const DividedCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(), children[i]],
          ],
        ),
      );
}
