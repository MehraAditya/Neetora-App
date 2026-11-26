import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/marking.dart';
import '../../data/models.dart';
import '../../data/sample_questions.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/discussion.dart';
import '../../widgets/qtext.dart';
import '../../widgets/question_widgets.dart';
import '../results/solutions_screen.dart' show ReportQuestionButton;

/// A Quick Test, as on the website: move freely between questions, skip any,
/// each answer is checked instantly (+4 / −1) with the solution and the
/// discussion right below. Opens an existing session ([sessionId]) or starts
/// a new one for a subject or a BYD curated quiz.
class QuickSessionScreen extends StatefulWidget {
  const QuickSessionScreen({super.key, this.sessionId, this.subject, this.quizId});
  final String? sessionId;
  final Subject? subject;
  final String? quizId;

  @override
  State<QuickSessionScreen> createState() => _QuickSessionScreenState();
}

class _QuickSessionScreenState extends State<QuickSessionScreen> {
  late Future<QuickSession> _session = _load();

  Future<QuickSession> _load() {
    final repo = context.read<AppState>().repo;
    return widget.sessionId != null ? repo.quickSession(widget.sessionId!) : repo.startQuickTest(subject: widget.subject, quizId: widget.quizId);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<QuickSession>(
        future: _session,
        builder: (context, snap) {
          if (snap.hasData) return _Session(key: ObjectKey(snap.data), session: snap.data!);
          return Scaffold(
            appBar: AppBar(title: const Text('Quick Test')),
            body: Center(
              child: snap.hasError
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Couldn’t open this Quick Test.', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: () => setState(() => _session = _load()), child: const Text('Try again')),
                    ])
                  : const CircularProgressIndicator(color: BrandColors.brand700),
            ),
          );
        },
      );
}

class _Session extends StatefulWidget {
  const _Session({super.key, required this.session});
  final QuickSession session;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  QuickSession get s => widget.session;
  late int index = _firstOpen();
  late bool showSummary = s.finished;
  Set<int> picked = {};
  bool pending = false;
  String? error;
  Timer? _tick;
  // Time on a question left unanswered is banked and added to when the student comes back.
  final Map<String, int> _spentMs = {};
  DateTime _shownAt = DateTime.now();

  int _firstOpen() {
    final i = s.questions.indexWhere((q) => !s.verdicts.containsKey(q.id));
    return i < 0 ? 0 : i;
  }

  Question get q => s.questions[index];
  QuickVerdict? get verdict => s.verdicts[q.id];

  int get elapsed => (s.finishedAt ?? DateTime.now()).difference(s.startedAt).inSeconds;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !s.finished) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _go(int i) {
    if (i < 0 || i >= s.questions.length || i == index) return;
    _bank();
    setState(() {
      index = i;
      picked = {};
      error = null;
    });
  }

  void _bank() {
    final now = DateTime.now();
    _spentMs[q.id] = (_spentMs[q.id] ?? 0) + now.difference(_shownAt).inMilliseconds;
    _shownAt = now;
  }

  void _tap(int i) {
    if (verdict != null || pending || s.finished) return;
    setState(() {
      if (q.multi) {
        picked.contains(i) ? picked.remove(i) : picked.add(i);
      } else {
        picked = {i};
      }
    });
  }

  Future<void> _check() async {
    _bank();
    setState(() {
      pending = true;
      error = null;
    });
    final app = context.read<AppState>();
    try {
      await app.repo.answerQuick(s.id, q.id, picked, ((_spentMs[q.id] ?? 0) / 1000).round());
      app.dataChanged();
    } catch (_) {
      error = 'Couldn’t check your answer. Please try again.';
    } finally {
      if (mounted) setState(() => pending = false);
    }
  }

  Future<void> _finish() async {
    setState(() => pending = true);
    final app = context.read<AppState>();
    await app.repo.finishQuick(s.id);
    app.dataChanged();
    if (mounted) {
      setState(() {
        pending = false;
        showSummary = true;
      });
    }
  }

  void _startAnother() {
    final path = s.quizId != null ? '/quick/new?quiz=${s.quizId}' : '/quick/new?subject=${s.subject!.slug}';
    context.pushReplacement(path);
  }

  @override
  Widget build(BuildContext context) {
    if (showSummary) return _summary();
    final answered = s.verdicts.length;
    return Scaffold(
      appBar: AppBar(
        title: Text('${s.title} Quick Test', maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(color: BrandColors.brand50, borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              const Icon(Icons.timer_outlined, size: 15, color: BrandColors.brand900),
              const SizedBox(width: 4),
              Text(clock(Duration(seconds: elapsed)),
                  semanticsLabel: 'Time elapsed',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900, fontFeatures: [FontFeature.tabularFigures()])),
            ]),
          ),
        ],
      ),
      body: Column(
        children: [
          // Progress strip: tap a number to jump; green correct, red wrong.
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: s.questions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final v = s.verdicts[s.questions[i].id];
                final bg = v == null ? Colors.white : (v.isCorrect ? BrandColors.qAnswered : BrandColors.qNotAnswered);
                return GestureDetector(
                  onTap: () => _go(i),
                  child: Container(
                    width: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg,
                      shape: BoxShape.circle,
                      border: Border.all(color: i == index ? BrandColors.brand900 : (v == null ? BrandColors.line : bg), width: i == index ? 2 : 1),
                    ),
                    child: Text('${i + 1}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: v == null ? BrandColors.muted : Colors.white)),
                  ),
                );
              },
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView(
              key: ValueKey(index),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              children: [
                Row(children: [
                  Text('Question ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(' of ${s.questions.length}', style: const TextStyle(color: BrandColors.muted)),
                  const Spacer(),
                  Flexible(
                    child: Text(chapterName(q.chapterId), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
                  ),
                ]),
                const SizedBox(height: 12),
                QText(q.text, imageUrl: q.imageUrl, style: const TextStyle(fontSize: 16.5, height: 1.55, fontWeight: FontWeight.w500, color: BrandColors.ink)),
                const SizedBox(height: 16),
                if (q.multi && verdict == null) const MultiHint(),
                for (var i = 0; i < 4; i++)
                  OptionTile(
                    index: i,
                    text: q.options[i],
                    multi: q.multi,
                    look: verdict != null ? reviewLook(q, verdict!.selected, i) : (picked.contains(i) ? OptionLook.selected : OptionLook.idle),
                    onTap: verdict != null || s.finished ? null : () => _tap(i),
                  ),
                if (error != null) Text(error!, style: const TextStyle(color: BrandColors.wrong)),
                if (verdict != null) ...[
                  ExplanationBox(
                    text: q.explanation,
                    heading: 'Solution',
                    correct: verdict!.isCorrect,
                    verdict: verdict!.isCorrect ? 'Correct! +4' : 'Wrong (−1). Correct answer: ${describeKey(verdict!.correctOption)}',
                  ),
                  DiscussionButton(questionId: q.id),
                ],
                Align(alignment: Alignment.centerRight, child: ReportQuestionButton(questionId: q.id)),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.paddingOf(context).bottom),
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: BrandColors.line))),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Text('$answered/${s.questions.length} answered · score ${fmtMarks(s.score)}', style: const TextStyle(fontSize: 13, color: BrandColors.muted)),
                  const Spacer(),
                  if (s.finished)
                    TextButton(onPressed: () => setState(() => showSummary = true), child: const Text('See summary'))
                  else
                    TextButton(onPressed: pending ? null : _confirmFinish, child: const Text('Finish test')),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  SizedBox(
                    width: 50,
                    height: 50,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 50)),
                      onPressed: index == 0 ? null : () => _go(index - 1),
                      child: const Icon(Icons.chevron_left_rounded, size: 26, semanticLabel: 'Previous'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: verdict == null && !s.finished
                        ? FilledButton(
                            onPressed: picked.isEmpty || pending ? null : _check,
                            child: Text(pending ? 'Checking…' : 'Check answer'),
                          )
                        : FilledButton(
                            onPressed: index == s.questions.length - 1 ? (s.finished ? () => setState(() => showSummary = true) : _confirmFinish) : () => _go(index + 1),
                            child: Text(index == s.questions.length - 1 ? (s.finished ? 'See summary' : 'Finish test') : 'Next →'),
                          ),
                  ),
                  if (verdict == null && !s.finished && index < s.questions.length - 1) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
                      onPressed: () => _go(index + 1),
                      child: const Text('Skip'),
                    ),
                  ],
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmFinish() async {
    final skipped = s.skipped;
    if (skipped > 0) {
      final ok = await confirmDialog(
        context,
        title: 'Finish this Quick Test?',
        body: '$skipped question${skipped == 1 ? ' is' : 's are'} not answered yet. They will count as skipped.',
        confirm: 'Finish',
        cancel: 'Keep going',
      );
      if (!ok) return;
    }
    await _finish();
  }

  Widget _summary() {
    final answered = s.verdicts.values.toList();
    final solving = answered.fold<int>(0, (n, v) => n + v.timeSpentSec);
    final acc = answered.isEmpty ? 0 : (s.correct * 100 / answered.length).round();
    return Scaffold(
      appBar: AppBar(title: Text('${s.title} Quick Test', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + navBarInset(context)),
        children: [
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
            child: Column(children: [
              const Text('QUICK TEST COMPLETE', style: TextStyle(fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: BrandColors.accent)),
              const SizedBox(height: 6),
              Text.rich(TextSpan(children: [
                TextSpan(text: fmtMarks(s.score), style: serif(size: 52, weight: FontWeight.w600, color: BrandColors.brand900, height: 1)),
                TextSpan(text: '/${s.questions.length * 4}', style: const TextStyle(fontSize: 22, color: BrandColors.muted, fontWeight: FontWeight.w700)),
              ])),
              const SizedBox(height: 4),
              const Text('Marking: +4 correct, −1 wrong', style: TextStyle(fontSize: 13, color: BrandColors.muted)),
            ]),
          ),
          const SizedBox(height: 12),
          TileGrid(columns: 3, gap: 8, children: [
            StatTile(label: 'Correct', value: '${s.correct}'),
            StatTile(label: 'Wrong', value: '${s.wrong}'),
            StatTile(label: 'Skipped', value: '${s.skipped}'),
            StatTile(label: 'Accuracy', value: '$acc%'),
            StatTile(label: 'Time taken', value: fmtDuration(elapsed)),
            StatTile(label: 'Avg. per question', value: answered.isEmpty ? '—' : fmtDuration((solving / answered.length).round())),
          ]),
          const SizedBox(height: 20),
          OutlinedButton(
            // Review from the start, not from wherever the test ended.
            onPressed: () => setState(() {
              showSummary = false;
              index = 0;
              picked = {};
              _shownAt = DateTime.now();
            }),
            child: const Text('Review answers'),
          ),
          const SizedBox(height: 10),
          FilledButton(onPressed: _startAnother, child: Text(s.quizId != null ? 'Take again' : 'New Quick Test')),
          const SizedBox(height: 6),
          TextButton(onPressed: () => context.pop(), child: const Text('All Quick Tests')),
        ],
      ),
    );
  }
}

String chapterName(String id) => sampleChapters.where((c) => c.id == id).firstOrNull?.name ?? '';
