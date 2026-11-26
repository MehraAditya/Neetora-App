import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';

class TestInstructionsScreen extends StatelessWidget {
  const TestInstructionsScreen({super.key, required this.testId});
  final String testId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Exam instructions')),
        body: Loader<MockTest>(
          load: (app) => app.repo.mockTest(testId),
          builder: (context, t, _) {
            final practice = t.state == MockState.results;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    children: [
                      Text(t.title, style: serif(size: 28, height: 1.15)),
                      const SizedBox(height: 4),
                      Text(practice ? 'Practice attempt (not ranked)' : 'Full-Length Mock Test · ranked attempt', style: const TextStyle(color: BrandColors.muted)),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: _Info(label: 'Questions', value: '${t.questionCount}')),
                          const SizedBox(width: 8),
                          Expanded(child: _Info(label: 'Duration', value: '${t.durationMinutes} min')),
                          const SizedBox(width: 8),
                          Expanded(child: _Info(label: 'Max marks', value: fmtMarks(t.maxMarks))),
                        ],
                      ),
                      if (!practice && t.live && t.opensAt != null) ...[
                        const SizedBox(height: 12),
                        AppCard(
                          color: const Color(0xFFFFF5F5),
                          borderColor: const Color(0xFFF5C6C6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Live exam slot', style: TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900)),
                              const SizedBox(height: 4),
                              Text(
                                'Starts ${fmtDateTime(t.opensAt!)} and ends for everyone at '
                                '${fmtDateTime(t.opensAt!.add(Duration(minutes: t.durationMinutes)))}. Entry closes '
                                '${t.lateEntryMinutes} minutes after the start. If you join late, you get less time.',
                                style: const TextStyle(fontSize: 13.5, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (t.sections.length > 1) ...[
                        const SizedBox(height: 12),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Sections', style: TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900)),
                              const SizedBox(height: 10),
                              for (final e in t.sections.entries)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                  decoration: BoxDecoration(color: BrandColors.brand50, borderRadius: BorderRadius.circular(10)),
                                  child: Row(
                                    children: [
                                      Expanded(child: Text(e.key.label, style: const TextStyle(fontWeight: FontWeight.w600))),
                                      Text('${e.value} questions', style: const TextStyle(color: BrandColors.muted, fontSize: 13)),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('General instructions', style: TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900)),
                            const SizedBox(height: 10),
                            for (final (i, line) in [
                              'Each correct answer earns +${fmtMarks(t.marksCorrect)}. '
                                  '${t.marksWrong == 0 ? 'There is no negative marking.' : 'Each wrong answer carries ${fmtMarks(t.marksWrong)}.'} '
                                  'An unanswered question scores 0.',
                              'Some questions have one or more correct options, marked on screen. Tick every option you believe is correct. '
                                  '${t.partialMarking ? 'If you tick only some of the correct options and no wrong one, you earn +1 for each correct option ticked; ticking all of them earns full marks. Ticking any wrong option carries the negative marks.' : 'Only the complete set of correct options earns marks; any other answer carries the negative marks.'}',
                              'Stay in the app during the test. Switching to another app is recorded and reported.',
                              'The timer keeps running if you close the app. The test submits automatically when time is up.',
                              'Answers save as soon as you choose them. Use the question palette to move between questions.',
                              'Mark for review flags a question. Questions that are answered and marked are evaluated.',
                              'Your score, rank, percentile and solutions are shown after you submit, or when results are released.',
                            ].indexed)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(width: 22, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w700, color: BrandColors.muted))),
                                    Expanded(child: Text(line, style: const TextStyle(fontSize: 13.5, height: 1.5))),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 8),
                            const PaletteLegend(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _Footer(test: t, practice: practice),
              ],
            );
          },
        ),
      );
}

class _Footer extends StatelessWidget {
  const _Footer({required this.test, required this.practice});
  final MockTest test;
  final bool practice;

  @override
  Widget build(BuildContext context) {
    final t = test;
    final Widget child = switch (t.state) {
      MockState.inProgress => FilledButton(onPressed: () => context.pushReplacement('/exam/${t.id}'), child: const Text('Resume mock')),
      MockState.open || MockState.results => FilledButton(
          onPressed: () => context.pushReplacement('/exam/${t.id}'),
          child: Text(practice ? 'Start practice attempt' : 'Start the exam'),
        ),
      MockState.upcoming => _Notice('This mock opens ${fmtDateTime(t.opensAt!)}. Come back then.'),
      MockState.pendingResults => _Notice(
          'You’ve submitted this mock. Results ${t.releaseAt != null ? 'will be released ${fmtDateTime(t.releaseAt!)}' : 'are coming soon'}.'),
      MockState.closed => const _Notice('Entry for this mock has closed. You can take it for practice once results are released.'),
    };
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: BrandColors.line))),
      child: SizedBox(width: double.infinity, child: child),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: BrandColors.brand50, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, color: BrandColors.brand800, fontSize: 13.5)),
      );
}

class _Info extends StatelessWidget {
  const _Info({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          children: [
            Text(label.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 0.8, color: BrandColors.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: BrandColors.brand900)),
          ],
        ),
      );
}

/// NTA question-status legend (shared with the exam palette).
class PaletteLegend extends StatelessWidget {
  const PaletteLegend({super.key});

  @override
  Widget build(BuildContext context) => const Wrap(
        spacing: 14,
        runSpacing: 10,
        children: [
          LegendItem(status: QStatus.notVisited, label: 'Not visited'),
          LegendItem(status: QStatus.notAnswered, label: 'Not answered'),
          LegendItem(status: QStatus.answered, label: 'Answered'),
          LegendItem(status: QStatus.marked, label: 'Marked'),
          LegendItem(status: QStatus.answeredMarked, label: 'Answered & marked'),
        ],
      );
}

enum QStatus { notVisited, notAnswered, answered, marked, answeredMarked }

class LegendItem extends StatelessWidget {
  const LegendItem({super.key, required this.status, required this.label, this.count});
  final QStatus status;
  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PaletteCell(number: count ?? 1, status: status, size: 24),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12.5)),
        ],
      );
}

/// A numbered square in the question palette, coloured by status.
class PaletteCell extends StatelessWidget {
  const PaletteCell({super.key, required this.number, required this.status, this.size = 44, this.current = false, this.onTap});
  final int number;
  final QStatus status;
  final double size;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      QStatus.notVisited => (BrandColors.qNotVisited, const Color(0xFF374151)),
      QStatus.notAnswered => (BrandColors.qNotAnswered, Colors.white),
      QStatus.answered => (BrandColors.qAnswered, Colors.white),
      QStatus.marked || QStatus.answeredMarked => (BrandColors.qMarked, Colors.white),
    };
    final round = status == QStatus.marked || status == QStatus.answeredMarked;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(round ? size / 2 : size * 0.22),
          border: current ? Border.all(color: BrandColors.ink, width: 2) : null,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            Center(child: Text('$number', style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: size * 0.34))),
            if (status == QStatus.answeredMarked)
              Positioned(
                right: -size * 0.12,
                bottom: -size * 0.12,
                child: Container(
                  width: size * 0.4,
                  height: size * 0.4,
                  decoration: BoxDecoration(color: BrandColors.qAnswered, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                  child: Icon(Icons.check, size: size * 0.26, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
