import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/marking.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/discussion.dart';
import '../../widgets/mock_row.dart';
import '../../widgets/qtext.dart';
import '../../widgets/question_widgets.dart';
import '../results/solutions_screen.dart' show QuestionActions;

/// Untimed chapter practice, as on the website: one question at a time, check
/// it, read the explanation and the discussion, move on. Every answer feeds
/// the student's analytics as soon as it's checked.
class PracticeSessionScreen extends StatefulWidget {
  const PracticeSessionScreen({super.key, required this.chapterId});
  final String chapterId;

  @override
  State<PracticeSessionScreen> createState() => _PracticeSessionScreenState();
}

class _PracticeSessionScreenState extends State<PracticeSessionScreen> {
  late Future<(String, List<Question>)> _load = _fetch();

  Future<(String, List<Question>)> _fetch() async {
    final repo = context.read<AppState>().repo;
    return ((await repo.chapter(widget.chapterId)).name, await repo.chapterQuestions(widget.chapterId));
  }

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
          return PracticeRun(
            key: ObjectKey(questions),
            title: title,
            questions: questions,
            onAgain: () => setState(() => _load = _fetch()),
          );
        },
      );
}

/// One practice run over [questions]: chapter practice, or revision of saved questions and mistakes.
class PracticeRun extends StatefulWidget {
  const PracticeRun({super.key, required this.title, required this.questions, required this.onAgain, this.againLabel = 'Practise again', this.metaFor});
  final String title;
  final List<Question> questions;
  final VoidCallback onAgain;
  final String againLabel;

  /// Text after "Question n of N ·" (the subject by default).
  final String Function(Question q)? metaFor;

  @override
  State<PracticeRun> createState() => _PracticeRunState();
}

class _PracticeRunState extends State<PracticeRun> {
  int index = 0;
  Set<int> picked = {};
  Verdict? result;
  final Map<String, Verdict> verdicts = {};
  bool finished = false;
  bool checking = false;

  /// Questions as the server revealed them after checking: with the key and explanation.
  final Map<String, Question> _revealed = {};

  List<Question> get qs => widget.questions;
  Question get q => _revealed[qs[index].id] ?? qs[index];

  void _tap(int i) {
    if (result != null || checking) return;
    setState(() {
      if (q.multi) {
        picked.contains(i) ? picked.remove(i) : picked.add(i);
      } else {
        picked = {i};
      }
    });
  }

  Future<void> _check() async {
    final asked = q;
    final app = context.read<AppState>();
    setState(() => checking = true);
    try {
      final v = await app.repo.answerPractice(asked.id, {...picked});
      if (!mounted) return;
      setState(() {
        _revealed[asked.id] = asked.withKey(v.correct, v.explanation);
        result = v.verdict;
        verdicts[asked.id] = v.verdict;
      });
      app.dataChanged();
    } catch (e) {
      if (mounted) showToast(context, e is RepoException ? e.message : 'Couldn’t check your answer. Please try again.');
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  void _next() {
    if (index < qs.length - 1) {
      setState(() {
        index++;
        picked = {};
        result = null;
      });
    } else {
      setState(() => finished = true);
    }
  }

  String get _verdictText => switch (result!) {
        Verdict.correct => 'Correct!',
        Verdict.partial => 'Partly correct. The correct answers are ${describeKey(q.correct)}.',
        _ => 'Not quite. The answer is ${describeKey(q.correct)}.',
      };

  @override
  Widget build(BuildContext context) {
    if (qs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Padding(padding: EdgeInsets.all(16), child: EmptyState(title: 'No questions yet', body: 'No questions in this chapter yet.')),
      );
    }
    if (finished) return _summary();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (verdicts.isNotEmpty) TextButton(onPressed: () => setState(() => finished = true), child: const Text('Finish')),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: (index + (result != null ? 1 : 0)) / qs.length, minHeight: 4, backgroundColor: BrandColors.brand50, color: BrandColors.brand700),
        ),
      ),
      body: ListView(
        key: ValueKey(index),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          QuestionMeta(label: 'Question ${index + 1} of ${qs.length} · ${widget.metaFor?.call(q) ?? q.subject.label}'),
          QText(q.text, imageUrl: q.imageUrl, style: const TextStyle(fontSize: 16.5, height: 1.55, fontWeight: FontWeight.w500, color: BrandColors.ink)),
          const SizedBox(height: 18),
          if (q.multi && result == null) const MultiHint(),
          for (var i = 0; i < 4; i++)
            OptionTile(
              index: i,
              text: q.options[i],
              multi: q.multi,
              look: result != null ? reviewLook(q, picked, i) : (picked.contains(i) ? OptionLook.selected : OptionLook.idle),
              onTap: result != null ? null : () => _tap(i),
            ),
          if (result != null) ...[
            ExplanationBox(text: q.explanation, correct: result == Verdict.correct, verdict: _verdictText),
            DiscussionButton(questionId: q.id),
          ],
          QuestionActions(questionId: q.id),
        ],
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: BrandColors.line))),
        child: FilledButton(
          onPressed: result != null ? _next : (picked.isEmpty || checking ? null : _check),
          child: Text(result == null ? (checking ? 'Checking…' : 'Check answer') : (index == qs.length - 1 ? 'Finish' : 'Next question')),
        ),
      ),
    );
  }

  Widget _summary() {
    final correct = verdicts.values.where((v) => v == Verdict.correct).length;
    final total = verdicts.length;
    final pct = total == 0 ? 0 : (correct * 100 / total).round();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + navBarInset(context)),
        children: [
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              const Text('SESSION COMPLETE', style: TextStyle(fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: BrandColors.accent)),
              const SizedBox(height: 14),
              SizedBox(
                width: 116,
                height: 116,
                child: Stack(fit: StackFit.expand, children: [
                  CircularProgressIndicator(
                    value: total == 0 ? 0 : correct / total,
                    strokeWidth: 10,
                    backgroundColor: BrandColors.brand50,
                    color: BrandColors.brand700,
                    strokeCap: StrokeCap.round,
                  ),
                  Center(child: Text('$correct/$total', style: serif(size: 30, weight: FontWeight.w600))),
                ]),
              ),
              const SizedBox(height: 12),
              Text('$pct% correct', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 4),
              const Text('Every answer has been added to your analytics.', textAlign: TextAlign.center, style: TextStyle(color: BrandColors.muted)),
            ]),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Your answers'),
          DividedCard(children: [
            for (final (i, q) in qs.indexed)
              if (verdicts.containsKey(q.id))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(
                      switch (verdicts[q.id]!) { Verdict.correct => Icons.check_circle_rounded, Verdict.partial => Icons.remove_circle_rounded, _ => Icons.cancel_rounded },
                      size: 19,
                      color: switch (verdicts[q.id]!) { Verdict.correct => BrandColors.correct, Verdict.partial => BrandColors.gold, _ => BrandColors.wrong },
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text('${i + 1}. ${plainText(q.text)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.4))),
                  ]),
                ),
          ]),
          const SizedBox(height: 20),
          FilledButton(onPressed: widget.onAgain, child: Text(widget.againLabel)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => context.pop(), child: const Text('Done')),
        ],
      ),
    );
  }
}
