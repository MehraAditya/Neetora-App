import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../exam/offline_session.dart';
import '../../theme/colors.dart';
import '../../widgets/common.dart';
import '../../widgets/mock_row.dart';

class TestsScreen extends StatelessWidget {
  const TestsScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<(List<MockTest>, Map<String, OfflineSession>)>(
        load: (app) async => (await app.repo.mockTests(), await app.localExams()),
        builder: (context, data, reload) {
          final (tests, local) = data;
          final active = tests.where((t) => const [MockState.open, MockState.inProgress, MockState.upcoming].contains(t.state) && !(local[t.id]?.submitted ?? false)).toList();
          final past = tests.where((t) => !active.contains(t)).toList();
          return RefreshIndicator(
            color: BrandColors.brand700,
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                const PageHeading(
                  'Full-Length Mock Tests',
                  subtitle: 'Full-length tests based on the latest NEET (UG) pattern. Only your first attempt at each test is ranked.',
                ),
                if (tests.isEmpty)
                  const EmptyState(title: 'No mock tests yet', body: 'New mock tests will be listed here.')
                else ...[
                  if (active.isNotEmpty) ...[
                    const _Group('Open and upcoming'),
                    DividedCard(children: [for (final t in active) MockRow(test: t, local: local[t.id])]),
                    const SizedBox(height: 22),
                  ],
                  if (past.isNotEmpty) ...[
                    const _Group('Submitted and past'),
                    DividedCard(children: [for (final t in past) MockRow(test: t, local: local[t.id])]),
                  ],
                ],
              ],
            ),
          );
        },
      );
}

class _Group extends StatelessWidget {
  const _Group(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 2),
        child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 11.5, letterSpacing: 1.1, fontWeight: FontWeight.w700, color: BrandColors.muted)),
      );
}
