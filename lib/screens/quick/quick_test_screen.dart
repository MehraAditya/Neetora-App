import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../theme/colors.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/mock_row.dart';

class QuickTestScreen extends StatelessWidget {
  const QuickTestScreen({super.key});

  static const _blurbs = {
    Subject.physics: 'Mechanics, electricity, optics and modern physics',
    Subject.chemistry: 'Physical, organic and inorganic',
    Subject.botany: 'Plant physiology, genetics and ecology',
    Subject.zoology: 'Human physiology, reproduction and health',
  };

  @override
  Widget build(BuildContext context) => Loader<(List<CuratedQuiz>, List<QuickTestRecord>)>(
        load: (app) async => (await app.repo.curatedQuizzes(), await app.repo.quickTestHistory()),
        builder: (context, d, reload) {
          final (curated, history) = d;
          return RefreshIndicator(
            color: BrandColors.brand700,
            onRefresh: reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                const PageHeading('Quick Test', subtitle: 'Short quizzes where every answer is checked instantly, with the solution right below.'),
                for (final s in Subject.values) ...[
                  AppCard(
                    onTap: () => context.push('/quick/new?subject=${s.slug}'),
                    child: Row(
                      children: [
                        _SubjectBadge(subject: s),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                              const SizedBox(height: 2),
                              Text(_blurbs[s]!, style: const TextStyle(fontSize: 12.5, color: BrandColors.muted)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('$quickTestSize Q', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BrandColors.muted)),
                        const Icon(Icons.chevron_right_rounded, color: BrandColors.brand700),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (curated.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const SectionTitle('From BYD Education'),
                  DividedCard(children: [
                    for (final c in curated)
                      _CuratedRow(quiz: c, taken: history.any((h) => h.quizId == c.id && !h.inProgress), inProgress: history.where((h) => h.quizId == c.id && h.inProgress).firstOrNull),
                  ]),
                ],
                const SizedBox(height: 22),
                const SectionTitle('Your recent Quick Tests'),
                if (history.isEmpty)
                  const EmptyState(title: 'No Quick Tests yet.', body: 'Pick a subject above to take your first one.')
                else
                  DividedCard(children: [for (final h in history) _HistoryRow(record: h)]),
              ],
            ),
          );
        },
      );
}

class _CuratedRow extends StatelessWidget {
  const _CuratedRow({required this.quiz, required this.taken, this.inProgress});
  final CuratedQuiz quiz;
  final bool taken;
  final QuickTestRecord? inProgress;

  @override
  Widget build(BuildContext context) {
    final label = inProgress != null ? 'Continue' : (taken ? 'Take again' : 'Start quiz');
    void open() => inProgress != null ? context.push('/quick/${inProgress!.id}') : context.push('/quick/new?quiz=${quiz.id}');
    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(quiz.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text('Quick quiz · ${quiz.questionCount} questions${quiz.subject != null ? ' · ${quiz.subject!.label}' : ''}',
                  style: const TextStyle(fontSize: 12.5, color: BrandColors.muted)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: BrandColors.brand700, fontSize: 13.5)),
          const Icon(Icons.chevron_right_rounded, color: BrandColors.brand700),
        ]),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.record});
  final QuickTestRecord record;

  @override
  Widget build(BuildContext context) {
    final h = record;
    // Past seeded records have no session to open; sessions from this run do.
    final canOpen = !h.id.startsWith('qt-');
    return InkWell(
      onTap: canOpen ? () => context.push('/quick/${h.id}') : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(child: Text(h.title, style: const TextStyle(fontWeight: FontWeight.w600))),
                    if (h.inProgress) ...[const SizedBox(width: 8), const Pill('In progress', tone: Tone.amber)],
                  ]),
                  Text(fmtDate(h.date), style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
                ],
              ),
            ),
            if (h.inProgress)
              const Text('Continue', style: TextStyle(fontWeight: FontWeight.w700, color: BrandColors.brand700))
            else
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${h.score}/${h.total * 4}', style: const TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900)),
                Text('${h.correct}/${h.total} correct', style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
              ]),
          ],
        ),
      ),
    );
  }
}

class _SubjectBadge extends StatelessWidget {
  const _SubjectBadge({required this.subject});
  final Subject subject;

  @override
  Widget build(BuildContext context) {
    final icon = switch (subject) {
      Subject.physics => Icons.speed_rounded,
      Subject.chemistry => Icons.science_outlined,
      Subject.botany => Icons.eco_outlined,
      Subject.zoology => Icons.favorite_border_rounded,
    };
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(color: BrandColors.brand50, borderRadius: BorderRadius.circular(13), border: Border.all(color: BrandColors.brand100)),
      child: Icon(icon, color: BrandColors.brand700, size: 23),
    );
  }
}
