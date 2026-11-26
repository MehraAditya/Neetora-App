import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/mock_row.dart';
import '../../widgets/question_widgets.dart';
import '../results/solutions_screen.dart' show showReportSheet;

/// Where a quiz's questions come from. Every kind uses the same
/// instant-feedback flow: answer, check, read the explanation, move on.
sealed class QuizSource {
  const QuizSource();
  const factory QuizSource.quick(Subject subject) = QuickSource;
  const factory QuizSource.curated(String id, String title) = CuratedSource;
  const factory QuizSource.chapter(String id) = ChapterSource;
}

class QuickSource extends QuizSource {
  const QuickSource(this.subject);
  final Subject subject;
}

class CuratedSource extends QuizSource {
  const CuratedSource(this.id, this.title);
  final String id;
  final String title;
}

class ChapterSource extends QuizSource {
  const ChapterSource(this.id);
  final String id;
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.source});
  final QuizSource source;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late final Repository repo = context.read<AppState>().repo;
  late Future<(String, List<Question>)> _load = _fetch();

  Future<(String, List<Question>)> _fetch() async => switch (widget.source) {
        QuickSource(:final subject) => ('${subject.label} Quick Test', await repo.quickTest(subject)),
        CuratedSource(:final id, :final title) => (title, await repo.curatedQuiz(id)),
        ChapterSource(:final id) => ((await repo.chapter(id)).name, await repo.chapterQuestions(id)),
      };

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _load,
        builder: (context, snap) {
          if (snap.hasError) {
            return Scaffold(
              appBar: AppBar(),
              body: Center(child: OutlinedButton(onPressed: () => setState(() => _load = _fetch()), child: const Text('Try again'))),
            );
          }
          if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator(color: BrandColors.brand700)));
          final (title, questions) = snap.data!;
          return _Quiz(key: ObjectKey(questions), title: title, questions: questions, source: widget.source, onRestart: () => setState(() => _load = _fetch()));
        },
      );
}

class _Quiz extends StatefulWidget {
  const _Quiz({super.key, required this.title, required this.questions, required this.source, required this.onRestart});
  final String title;
  final List<Question> questions;
  final QuizSource source;
  final VoidCallback onRestart;

  @override
  State<_Quiz> createState() => _QuizState();
}

class _QuizState extends State<_Quiz> {
  int index = 0;
  Set<int> picked = {};
  bool checked = false;
  final Map<String, bool> results = {};
  bool finished = false;

  List<Question> get qs => widget.questions;
  Question get q => qs[index];
  bool get isPractice => widget.source is ChapterSource;

  void _tap(int i) {
    if (checked) return;
    setState(() {
      if (q.multi) {
        picked.contains(i) ? picked.remove(i) : picked.add(i);
      } else {
        picked = {i};
      }
    });
  }

  void _check() {
    final ok = q.isCorrect(picked);
    setState(() {
      checked = true;
      results[q.id] = ok;
    });
    if (widget.source case ChapterSource(:final id)) {
      context.read<AppState>().repo.recordPractice(id, correct: ok);
    }
  }

  Future<void> _next() async {
    if (index < qs.length - 1) {
      setState(() {
        index++;
        picked = {};
        checked = false;
      });
      return;
    }
    await _finish();
  }

  Future<void> _finish() async {
    final app = context.read<AppState>();
    final correct = results.values.where((v) => v).length;
    switch (widget.source) {
      case QuickSource(:final subject):
        await app.repo.recordQuiz(title: subject.label, subject: subject, correct: correct, total: results.length);
      case CuratedSource(:final title):
        await app.repo.recordQuiz(title: title, correct: correct, total: results.length);
      case ChapterSource():
        break; // each answer was recorded as it was checked
    }
    app.dataChanged();
    if (mounted) setState(() => finished = true);
  }

  Future<void> _close() async {
    if (results.isEmpty || finished) {
      context.pop();
      return;
    }
    final end = await confirmDialog(
      context,
      title: isPractice ? 'Stop practising?' : 'Leave this Quick Test?',
      body: isPractice ? 'Answers you’ve checked are already saved to your analytics.' : 'Your score so far will be saved.',
      confirm: isPractice ? 'Stop' : 'Leave',
      cancel: 'Keep going',
    );
    if (!end || !mounted) return;
    if (!isPractice) await _finish();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (qs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Padding(padding: EdgeInsets.all(16), child: EmptyState(title: 'No questions yet', body: 'Questions for this will appear here soon.')),
      );
    }
    if (finished) return _Summary(title: widget.title, questions: qs, results: results, onAgain: widget.source is ChapterSource ? null : widget.onRestart);

    return PopScope(
      canPop: results.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: _close),
          title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text('${index + 1} / ${qs.length}', style: const TextStyle(fontWeight: FontWeight.w700, color: BrandColors.muted)),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(
              value: (index + (checked ? 1 : 0)) / qs.length,
              minHeight: 4,
              backgroundColor: BrandColors.brand50,
              color: BrandColors.brand700,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            QuestionMeta(
              label: q.subject.label,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final r in results.values.toList().reversed.take(5).toList().reversed)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(r ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 15, color: r ? BrandColors.correct : BrandColors.wrong),
                  ),
              ]),
            ),
            Text(q.text, style: const TextStyle(fontSize: 16.5, height: 1.55, fontWeight: FontWeight.w500)),
            const SizedBox(height: 18),
            if (q.multi && !checked) const MultiHint(),
            for (var i = 0; i < 4; i++)
              OptionTile(
                index: i,
                text: q.options[i],
                multi: q.multi,
                look: checked ? reviewLook(q, picked, i) : (picked.contains(i) ? OptionLook.selected : OptionLook.idle),
                onTap: checked ? null : () => _tap(i),
              ),
            if (checked && q.explanation != null) ExplanationBox(text: q.explanation!, correct: results[q.id]),
            if (checked)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: BrandColors.muted),
                  onPressed: () => showReportSheet(context, q.id),
                  icon: const Icon(Icons.flag_outlined, size: 17),
                  label: const Text('Report an error'),
                ),
              ),
          ],
        ),
        bottomNavigationBar: Container(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: BrandColors.line))),
          child: FilledButton(
            onPressed: checked ? _next : (picked.isEmpty ? null : _check),
            child: Text(!checked ? 'Check answer' : (index == qs.length - 1 ? 'See summary' : 'Next question')),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.title, required this.questions, required this.results, this.onAgain});
  final String title;
  final List<Question> questions;
  final Map<String, bool> results;
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    final correct = results.values.where((v) => v).length;
    final total = results.length;
    final pct = total == 0 ? 0 : (correct * 100 / total).round();
    final line = pct >= 80 ? 'Excellent work.' : pct >= 60 ? 'Good going. A little more revision and you’re there.' : 'Keep practising. Read the explanations for the ones you missed.';
    return Scaffold(
      appBar: AppBar(title: Text(title), leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => context.pop())),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                SizedBox(
                  width: 120,
                  height: 120,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(value: total == 0 ? 0 : correct / total, strokeWidth: 10, backgroundColor: BrandColors.brand50, color: BrandColors.brand700, strokeCap: StrokeCap.round),
                      Center(child: Text('$correct/$total', style: serif(size: 32, weight: FontWeight.w600))),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text('$pct% correct', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                const SizedBox(height: 4),
                Text(line, textAlign: TextAlign.center, style: const TextStyle(color: BrandColors.muted)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Your answers'),
          DividedCard(children: [
            for (final (i, q) in questions.indexed)
              if (results.containsKey(q.id))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(results[q.id]! ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 19, color: results[q.id]! ? BrandColors.correct : BrandColors.wrong),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${i + 1}. ${q.text}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.4))),
                    ],
                  ),
                ),
          ]),
          const SizedBox(height: 20),
          if (onAgain != null) ...[FilledButton(onPressed: onAgain, child: const Text('Take another')), const SizedBox(height: 10)],
          OutlinedButton(onPressed: () => context.pop(), child: const Text('Done')),
        ],
      ),
    );
  }
}
