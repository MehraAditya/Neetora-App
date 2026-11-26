import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/mock_row.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  Subject subject = Subject.physics;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const PageHeading('Chapter-wise practice', subtitle: 'Untimed practice with instant answers and explanations. Every answer feeds your analytics.'),
          AppCard(
            onTap: () => context.push('/revision'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: const Row(children: [
              Icon(Icons.bookmark_border_rounded, size: 20, color: BrandColors.brand700),
              SizedBox(width: 10),
              Expanded(child: Text('Revision: my mistakes and saved questions', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5))),
              Icon(Icons.chevron_right_rounded, size: 20, color: BrandColors.muted),
            ]),
          ),
          const SizedBox(height: 14),
          SegmentedButton<Subject>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              backgroundColor: Colors.white,
              selectedBackgroundColor: BrandColors.brand700,
              selectedForegroundColor: Colors.white,
              foregroundColor: BrandColors.brand800,
              side: const BorderSide(color: BrandColors.line),
              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            segments: [for (final s in Subject.values) ButtonSegment(value: s, label: Text(s.label, maxLines: 1))],
            selected: {subject},
            onSelectionChanged: (v) => setState(() => subject = v.first),
          ),
          const SizedBox(height: 14),
          Loader<List<Chapter>>(
            key: ValueKey(subject),
            load: (app) => app.repo.chapters(subject),
            skeleton: const SizedBox(height: 400, child: SkeletonList(blocks: [70, 70, 70, 70, 70])),
            builder: (context, chapters, _) => chapters.isEmpty
                ? const EmptyState(title: 'No chapters yet', body: 'Chapters for this subject will appear here.')
                : DividedCard(children: [for (final c in chapters) _ChapterRow(chapter: c)]),
          ),
        ],
      );
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({required this.chapter});
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    final c = chapter;
    final progress = c.questionCount == 0 ? 0.0 : (c.attempted / c.questionCount).clamp(0.0, 1.0);
    return InkWell(
      onTap: () => context.push('/chapter/${c.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(value: progress, minHeight: 4, backgroundColor: BrandColors.brand50, color: BrandColors.brand500),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        c.attempted == 0 ? '${c.questionCount} questions' : '${c.attempted}/${c.questionCount} · ${c.accuracy}%',
                        style: const TextStyle(fontSize: 12, color: BrandColors.muted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: BrandColors.brand400),
          ],
        ),
      ),
    );
  }
}

class ChapterScreen extends StatelessWidget {
  const ChapterScreen({super.key, required this.chapterId});
  final String chapterId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Practice')),
        body: Loader<Chapter>(
          load: (app) => app.repo.chapter(chapterId),
          builder: (context, c, _) => ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + navBarInset(context)),
            children: [
              Pill(c.subject.label),
              const SizedBox(height: 10),
              Text(c.name, style: serif(size: 28, height: 1.15)),
              const SizedBox(height: 18),
              TileGrid(columns: 3, gap: 8, children: [
                StatTile(label: 'In the bank', value: '${c.questionCount}'),
                StatTile(label: 'Attempted', value: '${c.attempted}'),
                StatTile(label: 'Accuracy', value: c.attempted == 0 ? '—' : '${c.accuracy}%'),
              ]),
              const SizedBox(height: 18),
              AppCard(
                color: BrandColors.cream50,
                child: const Text(
                  'Questions come one at a time. Check each answer to see the correct option and the explanation straight away. '
                  'There is no timer and no negative marking here.',
                  style: TextStyle(height: 1.5, fontSize: 14),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => context.push('/chapter/${c.id}/practice'),
                child: Text(c.attempted == 0 ? 'Start practice' : 'Continue practice'),
              ),
            ],
          ),
        ),
      );
}
