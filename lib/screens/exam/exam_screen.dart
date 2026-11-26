import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/qtext.dart';
import '../../widgets/question_widgets.dart';
import '../tests/test_instructions_screen.dart' show PaletteCell, QStatus, LegendItem;

class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key, required this.testId});
  final String testId;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

/// Room left under the exam controls for the navigation bar, which can appear over the
/// bottom of the screen in full-screen mode (48dp is Android's 3-button bar).
const _hiddenNavBarGap = 48.0;

/// Full-length tests run in full screen (status and navigation bars hidden)
/// and locked to portrait. Both are restored when the exam closes.
void _enterExamMode() {
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
}

void _exitExamMode() {
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations(const []); // back to the device's setting
}

class _ExamScreenState extends State<ExamScreen> {
  @override
  void initState() {
    super.initState();
    _enterExamMode();
  }

  @override
  void dispose() {
    _exitExamMode();
    super.dispose();
  }

  // Loaded once: unlike other pages, the exam must not reload when data
  // changes elsewhere, or a submitted attempt would start a new one.
  late Future<ExamPaper> _paper = context.read<AppState>().repo.startAttempt(widget.testId);

  @override
  Widget build(BuildContext context) => FutureBuilder<ExamPaper>(
    future: _paper,
    builder: (context, snap) {
      if (snap.hasData) return _Exam(paper: snap.data!);
      return Scaffold(
        body: Center(
          child: snap.hasError
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Couldn’t open the test.', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(() => _paper = context.read<AppState>().repo.startAttempt(widget.testId)),
                      child: const Text('Try again'),
                    ),
                  ],
                )
              : const CircularProgressIndicator(color: BrandColors.brand700),
        ),
      );
    },
  );
}

enum _Save { idle, saving, saved, error }

class _Exam extends StatefulWidget {
  const _Exam({required this.paper});
  final ExamPaper paper;

  @override
  State<_Exam> createState() => _ExamState();
}

class _ExamState extends State<_Exam> with WidgetsBindingObserver {
  late final List<Question> qs = widget.paper.questions;
  late final Map<String, Set<int>> answers = {
    for (final e in widget.paper.answers.entries) e.key: {...e.value},
  };
  late final Set<String> marked = {...widget.paper.marked};
  final Set<String> visited = {};
  int index = 0;
  _Save save = _Save.idle;
  int appSwitches = 0;
  bool submitting = false;
  Timer? _tick;
  final DateTime startedAt = DateTime.now();

  Duration get remaining => widget.paper.endsAt.difference(DateTime.now());
  Question get q => qs[index];
  Set<int> get picked => answers[q.id] ?? const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    visited.add(q.id);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (remaining <= Duration.zero && !submitting) {
        _submit(auto: true);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) appSwitches++;
    // Some phones bring the system bars back after switching apps.
    if (state == AppLifecycleState.resumed) _enterExamMode();
    if (state == AppLifecycleState.resumed && appSwitches > 0 && mounted) {
      showToast(context, appSwitches == 1 ? 'You left the test app. This is recorded.' : 'You have left the test app $appSwitches times. This is recorded.');
    }
  }

  QStatus statusOf(Question x) {
    final a = (answers[x.id] ?? const {}).isNotEmpty;
    final m = marked.contains(x.id);
    if (a && m) return QStatus.answeredMarked;
    if (m) return QStatus.marked;
    if (a) return QStatus.answered;
    if (visited.contains(x.id)) return QStatus.notAnswered;
    return QStatus.notVisited;
  }

  Future<void> _persist(String qid) async {
    setState(() => save = _Save.saving);
    try {
      await context.read<AppState>().repo.saveAnswer(widget.paper.attemptId, qid, answers[qid] ?? const {});
      if (mounted) setState(() => save = _Save.saved);
    } catch (_) {
      if (mounted) setState(() => save = _Save.error);
    }
  }

  void _choose(int i) {
    final cur = {...picked};
    if (q.multi) {
      cur.contains(i) ? cur.remove(i) : cur.add(i);
    } else {
      cur
        ..clear()
        ..add(i);
    }
    setState(() => cur.isEmpty ? answers.remove(q.id) : answers[q.id] = cur);
    _persist(q.id);
  }

  void _clear() {
    if (picked.isEmpty) return;
    setState(() => answers.remove(q.id));
    _persist(q.id);
  }

  void _go(int i) {
    if (i < 0 || i >= qs.length) return;
    setState(() {
      index = i;
      visited.add(q.id);
    });
  }

  void _next() {
    if (index == qs.length - 1) {
      _confirmSubmit();
    } else {
      _go(index + 1);
    }
  }

  void _markAndNext() {
    setState(() => marked.contains(q.id) ? marked.remove(q.id) : marked.add(q.id));
    context.read<AppState>().repo.saveMarked(widget.paper.attemptId, {...marked});
    if (marked.contains(q.id) && index < qs.length - 1) _go(index + 1);
  }

  Map<QStatus, int> get _counts {
    final m = {for (final s in QStatus.values) s: 0};
    for (final x in qs) {
      m[statusOf(x)] = m[statusOf(x)]! + 1;
    }
    return m;
  }

  Future<void> _confirmSubmit() async {
    final c = _counts;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Submit test?', style: serif(size: 22)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Time remaining: ${clock(remaining)}', style: const TextStyle(color: BrandColors.muted)),
            const SizedBox(height: 14),
            for (final (s, label) in const [
              (QStatus.answered, 'Answered'),
              (QStatus.answeredMarked, 'Answered & marked'),
              (QStatus.marked, 'Marked for review'),
              (QStatus.notAnswered, 'Not answered'),
              (QStatus.notVisited, 'Not visited'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    PaletteCell(number: c[s]!, status: s, size: 28),
                    const SizedBox(width: 10),
                    Text(label),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            const Text('You can’t change your answers after submitting.', style: TextStyle(fontSize: 13, color: BrandColors.muted)),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep going')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );
    if (ok == true) _submit();
  }

  Future<void> _submit({bool auto = false}) async {
    if (submitting) return;
    setState(() => submitting = true);
    if (auto) showToast(context, 'Time is up. Submitting your test…');
    final app = context.read<AppState>();
    try {
      final total = widget.paper.test.durationMinutes * 60;
      final used = DateTime.now().difference(startedAt).inSeconds.clamp(0, total);
      final res = await app.repo.submitAttempt(widget.paper.attemptId, answers: answers, marked: marked, timeTakenSeconds: used);
      app.dataChanged();
      if (mounted) context.pushReplacement('/result/${res.id}');
    } catch (_) {
      if (!mounted) return;
      setState(() => submitting = false);
      showToast(context, 'Couldn’t submit. Check your connection and try again. Your answers are saved.');
    }
  }

  Future<void> _leave() async {
    final ok = await confirmDialog(
      context,
      title: 'Leave the test?',
      body: 'The timer keeps running while you are away. You can resume from Home or Mock Tests.',
      confirm: 'Leave',
      cancel: 'Stay',
    );
    if (ok && mounted) {
      context.read<AppState>().dataChanged();
      context.pop();
    }
  }

  void _openPalette() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => _PaletteSheet(
        questions: qs,
        statusOf: statusOf,
        current: index,
        counts: _counts,
        onPick: (i) {
          Navigator.pop(ctx);
          _go(i);
        },
        onSubmit: () {
          Navigator.pop(ctx);
          _confirmSubmit();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = Subject.values.where((s) => qs.any((x) => x.subject == s)).toList();
    final low = remaining < const Duration(minutes: 5);
    final last = index == qs.length - 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status-bar icons on the maroon exam header.
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Column(
            children: [
              // Header
              Container(
                color: BrandColors.brand900,
                padding: EdgeInsets.fromLTRB(4, MediaQuery.paddingOf(context).top + 4, 12, 10),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _leave,
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      tooltip: 'Leave',
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.paper.test.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          Text(_saveLabel, style: TextStyle(color: save == _Save.error ? const Color(0xFFFCA5A5) : BrandColors.brand200, fontSize: 11.5)),
                        ],
                      ),
                    ),
                    Semantics(
                      label: 'Time remaining',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: low ? BrandColors.qNotAnswered : Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.timer_outlined, color: Colors.white, size: 16),
                            const SizedBox(width: 5),
                            Text(
                              clock(remaining),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: BrandColors.brand800,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: submitting ? null : _confirmSubmit,
                      child: const Text('Submit'),
                    ),
                  ],
                ),
              ),
              // Sections
              if (sections.length > 1)
                Container(
                  height: 50,
                  decoration: const BoxDecoration(
                    color: BrandColors.cream50,
                    border: Border(bottom: BorderSide(color: BrandColors.line)),
                  ),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    children: [
                      for (final s in sections)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _SectionTab(
                            label: s.label,
                            done: qs.where((x) => x.subject == s && (answers[x.id] ?? const {}).isNotEmpty).length,
                            total: qs.where((x) => x.subject == s).length,
                            active: q.subject == s,
                            onTap: () => _go(qs.indexWhere((x) => x.subject == s)),
                          ),
                        ),
                    ],
                  ),
                ),
              // Question
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: ListView(
                    key: ValueKey(index),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    children: [
                      Row(
                        children: [
                          Text('Question ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(' of ${qs.length}', style: const TextStyle(color: BrandColors.muted, fontSize: 14)),
                          const Spacer(),
                          if (q.multi) const Pill('Multiple correct', tone: Tone.amber) else const Pill('Single correct', tone: Tone.grey),
                          const SizedBox(width: 6),
                          Pill('+${fmtMarks(widget.paper.test.marksCorrect)} / ${fmtMarks(widget.paper.test.marksWrong)}', tone: Tone.grey),
                        ],
                      ),
                      if (marked.contains(q.id))
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              Icon(Icons.bookmark_rounded, size: 16, color: BrandColors.qMarked),
                              SizedBox(width: 4),
                              Text(
                                'Marked for review',
                                style: TextStyle(color: BrandColors.qMarked, fontWeight: FontWeight.w700, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),
                      QText(q.text, imageUrl: q.imageUrl, style: const TextStyle(fontSize: 16.5, height: 1.55, fontWeight: FontWeight.w500, color: BrandColors.ink)),
                      const SizedBox(height: 18),
                      if (q.multi) const MultiHint(),
                      for (var i = 0; i < 4; i++)
                        OptionTile(
                          index: i,
                          text: q.options[i],
                          multi: q.multi,
                          look: picked.contains(i) ? OptionLook.selected : OptionLook.idle,
                          onTap: submitting ? null : () => _choose(i),
                        ),
                    ],
                  ),
                ),
              ),
              // Controls
              Container(
                // Full screen hides the navigation bar, but it slides back over the bottom edge when
              // the student swipes up. Keep its height free so it never covers these buttons.
              padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + math.max(MediaQuery.paddingOf(context).bottom, _hiddenNavBarGap)),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: BrandColors.line)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), foregroundColor: BrandColors.qMarked),
                            onPressed: _markAndNext,
                            icon: Icon(marked.contains(q.id) ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined, size: 19),
                            label: Text(marked.contains(q.id) ? 'Unmark review' : 'Mark for review & next'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                          onPressed: picked.isEmpty ? null : _clear,
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _SquareButton(icon: Icons.chevron_left_rounded, tooltip: 'Previous', onTap: index == 0 ? null : () => _go(index - 1)),
                        const SizedBox(width: 8),
                        _SquareButton(icon: Icons.grid_view_rounded, tooltip: 'Question palette', onTap: _openPalette),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: submitting ? null : _next,
                            child: Text(submitting ? 'Submitting…' : (last ? 'Save & finish' : 'Save & next')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _saveLabel => switch (save) {
    _Save.idle => 'Answers save as you choose them',
    _Save.saving => 'Saving…',
    _Save.saved => 'All answers saved',
    _Save.error => 'Not saved. Check your connection',
  };
}

class _SectionTab extends StatelessWidget {
  const _SectionTab({required this.label, required this.done, required this.total, required this.active, required this.onTap});
  final String label;
  final int done;
  final int total;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: active ? BrandColors.brand700 : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
      side: BorderSide(color: active ? BrandColors.brand700 : BrandColors.line),
    ),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Center(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: label,
                  style: TextStyle(fontWeight: FontWeight.w700, color: active ? Colors.white : BrandColors.brand800),
                ),
                TextSpan(
                  text: '  $done/$total',
                  style: TextStyle(fontSize: 12, color: active ? BrandColors.brand200 : BrandColors.muted),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 13.5),
          ),
        ),
      ),
    ),
  );
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.tooltip, this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 50,
    height: 50,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(50, 50)),
      onPressed: onTap,
      child: Tooltip(message: tooltip, child: Icon(icon, size: 24)),
    ),
  );
}

class _PaletteSheet extends StatelessWidget {
  const _PaletteSheet({
    required this.questions,
    required this.statusOf,
    required this.current,
    required this.counts,
    required this.onPick,
    required this.onSubmit,
  });
  final List<Question> questions;
  final QStatus Function(Question) statusOf;
  final int current;
  final Map<QStatus, int> counts;
  final ValueChanged<int> onPick;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final sections = Subject.values.where((s) => questions.any((q) => q.subject == s));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + navBarInset(context)),
        children: [
          Text('Question palette', style: serif(size: 22)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 10,
            children: [
              LegendItem(status: QStatus.answered, label: 'Answered', count: counts[QStatus.answered]),
              LegendItem(status: QStatus.notAnswered, label: 'Not answered', count: counts[QStatus.notAnswered]),
              LegendItem(status: QStatus.notVisited, label: 'Not visited', count: counts[QStatus.notVisited]),
              LegendItem(status: QStatus.marked, label: 'Marked', count: counts[QStatus.marked]),
              LegendItem(status: QStatus.answeredMarked, label: 'Answered & marked', count: counts[QStatus.answeredMarked]),
            ],
          ),
          for (final s in sections) ...[
            const SizedBox(height: 20),
            Text(
              s.label,
              style: const TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, c) {
                const gap = 10.0;
                final perRow = (c.maxWidth / 54).floor().clamp(5, 10);
                final size = (c.maxWidth - gap * (perRow - 1)) / perRow;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var i = 0; i < questions.length; i++)
                      if (questions[i].subject == s)
                        PaletteCell(number: i + 1, status: statusOf(questions[i]), size: size, current: i == current, onTap: () => onPick(i)),
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(onPressed: onSubmit, child: const Text('Submit test')),
        ],
      ),
    );
  }
}
