import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../exam/offline_session.dart';
import '../../platform/device.dart';
import '../../platform/exam_focus.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/adaptive.dart';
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

/// Full-length tests run in full screen (status and navigation bars hidden); the bars come
/// back when the exam closes. Phones stay in portrait (main.dart); on an iPad in landscape the
/// question palette stays open beside the question.
void _enterExamMode() {
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
}

void _exitExamMode() {
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}

class _ExamScreenState extends State<ExamScreen> with WidgetsBindingObserver {
  /// Null while checking; false until the student allows Neetora to turn on Do Not Disturb.
  bool? _focusReady;
  bool _checking = false;
  OfflineSession? _session;
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enterExamMode();
    _prepare();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _exitExamMode();
    ExamFocus.stop(); // put the phone's own Do Not Disturb setting back
    DeviceGuard.instance.setSecure(false);
    super.dispose();
  }

  // Back from the settings page: check again and start if it's now allowed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _focusReady == false) _prepare();
  }

  /// Do Not Disturb is mandatory: the exam (and its timer) only starts once it's on. The paper
  /// comes from the phone: it was fetched before the student went offline.
  Future<void> _prepare() async {
    if (_checking) return;
    _checking = true;
    final exams = context.read<AppState>().exams;
    final ok = await ExamFocus.hasAccess() && await ExamFocus.start();
    final s = ok ? await exams.openFor(widget.testId) : null;
    if (s != null && s.proctored) await DeviceGuard.instance.setSecure(true); // no screenshots or recording
    _checking = false;
    if (!mounted) return;
    setState(() {
      _focusReady = ok;
      _session = s;
      _missing = ok && (s == null || s.submitted);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_focusReady == false) return _FocusGate(onAllow: ExamFocus.openAccessSettings);
    if (_missing) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('This test isn’t open on this phone.', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => context.pop(), child: const Text('Back')),
            ]),
          ),
        ),
      );
    }
    if (_session == null) return const Scaffold(body: Center(child: CircularProgressIndicator(color: BrandColors.brand700)));
    return _Exam(session: _session!);
  }
}

/// Shown instead of the exam until the student allows Do Not Disturb. The timer hasn't started.
class _FocusGate extends StatelessWidget {
  const _FocusGate({required this.onAllow});
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: BrandColors.cream200,
        body: ReadableWidth(
          maxWidth: 560,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                  ),
                  const Spacer(),
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(color: BrandColors.brand100, shape: BoxShape.circle),
                      child: const Icon(Icons.do_not_disturb_on_outlined, size: 36, color: BrandColors.brand800),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('Turn on Do Not Disturb to start', textAlign: TextAlign.center, style: serif(size: 26, height: 1.15)),
                  const SizedBox(height: 10),
                  const Text(
                    'Mock tests run with Do Not Disturb on, so notifications and calls can’t interrupt you. '
                    'Neetora switches it on when the exam starts and back to your usual setting when you finish. Alarms still ring.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: BrandColors.muted, height: 1.5, fontSize: 14.5),
                  ),
                  const SizedBox(height: 18),
                  const _Step(n: 1, text: 'Tap the button below.'),
                  const _Step(n: 2, text: 'Find Neetora in the list and switch it on.'),
                  const _Step(n: 3, text: 'Come back. The exam starts on its own; the timer hasn’t started yet.'),
                  const Spacer(),
                  FilledButton(onPressed: onAllow, child: const Text('Allow Do Not Disturb')),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});
  final int n;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: BrandColors.brand700, shape: BoxShape.circle),
            child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.4))),
        ]),
      );
}

enum _Save { idle, saving, saved, error }

class _Exam extends StatefulWidget {
  const _Exam({required this.session});
  final OfflineSession session;

  @override
  State<_Exam> createState() => _ExamState();
}

class _ExamState extends State<_Exam> with WidgetsBindingObserver {
  // Everything lives in the offline session, which is saved (encrypted) on every change.
  OfflineSession get session => widget.session;
  late final List<Question> qs = session.questions;
  Map<String, Set<int>> get answers => session.answers;
  Set<String> get marked => session.marked;
  Set<String> get visited => session.visited;
  int index = 0;
  _Save save = _Save.idle;
  int appSwitches = 0;
  bool submitting = false;
  Timer? _tick;
  int _ticks = 0;
  late int _remainingMs = session.durationSec * 1000;
  /// Set while the phone is online: the exam is covered until airplane mode is back on.
  OfflineStatus? _offline;

  final device = DeviceGuard.instance;

  Duration get remaining => Duration(milliseconds: _remainingMs);
  Question get q => qs[index];
  Set<int> get picked => answers[q.id] ?? const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    visited.add(q.id);
    _begin();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  /// Starts the exam clock (only the first time) from the phone's time-since-boot.
  Future<void> _begin() async {
    final exams = context.read<AppState>().exams;
    final mono = await device.elapsedRealtimeMs();
    final boot = await device.bootCount();
    session.start(mono, boot);
    await exams.save(session);
    _onTick();
  }

  /// Every second: time left, and whether the phone is still offline.
  Future<void> _onTick() async {
    if (!mounted || submitting || !session.started) return;
    final exams = context.read<AppState>().exams;
    final mono = await device.elapsedRealtimeMs();
    final boot = await device.bootCount();
    _remainingMs = session.remainingMs(mono, boot);
    if (_remainingMs <= 0) return _submit(SubmitReason.timeUp);

    if (device.supported) {
      final st = await device.offlineStatus();
      final event = session.checkConnection(st, session.serverNowMs(mono, boot));
      if (event == ConnectionEvent.autoSubmit) return _submit(SubmitReason.connection);
      if (event == ConnectionEvent.warning) await exams.save(session);
      _offline = st.ok ? null : st;
    }
    // Keep progress on disk so a crash or restart loses at most a few seconds.
    if (++_ticks % 5 == 0) {
      session.elapsedMsSaved = session.elapsedMs(mono, boot);
      await exams.save(session);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      appSwitches++;
      _recordLeft();
    }
    // Some phones bring the system bars back after switching apps.
    if (state == AppLifecycleState.resumed) {
      _enterExamMode();
      ExamFocus.start(); // switch Do Not Disturb back on if it was turned off while away
    }
    if (state == AppLifecycleState.resumed && appSwitches > 0 && mounted) {
      showToast(context, appSwitches == 1 ? 'You left the test app. This is recorded.' : 'You have left the test app $appSwitches times. This is recorded.');
    }
  }

  Future<void> _recordLeft() async {
    if (!session.proctored || submitting) return;
    final exams = context.read<AppState>().exams;
    final mono = await device.elapsedRealtimeMs();
    session.record('left_app', session.serverNowMs(mono, await device.bootCount()));
    await exams.save(session);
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

  /// Answers are saved on the phone straight away (encrypted).
  Future<void> _persist([String? _]) async {
    setState(() => save = _Save.saving);
    try {
      await context.read<AppState>().exams.save(session);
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
    _persist();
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
    _persist();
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
    if (ok == true) _submit(SubmitReason.student);
  }

  /// Locks the answers on the phone and leaves the exam (full screen and Do Not Disturb end).
  /// Sending them to the server happens on its own later, whenever the phone is online.
  Future<void> _submit(SubmitReason reason) async {
    if (submitting) return;
    final app = context.read<AppState>();
    setState(() => submitting = true);
    final mono = await device.elapsedRealtimeMs();
    final boot = await device.bootCount();
    await app.exams.submit(session, reason, monoNowMs: mono, bootNow: boot);
    app.dataChanged();
    if (mounted) context.pushReplacement('/submitted/${session.testId}?reason=${reason.name}');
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
      final app = context.read<AppState>();
      final mono = await device.elapsedRealtimeMs();
      session.elapsedMsSaved = session.elapsedMs(mono, await device.bootCount());
      await app.exams.save(session);
      app.dataChanged();
      if (mounted) context.pop();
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
    if (_offline != null) {
      return PopScope(
        canPop: false,
        child: _OfflineCover(status: _offline!, warnings: session.warnings, remaining: remaining, device: device),
      );
    }
    final sections = Subject.values.where((s) => qs.any((x) => x.subject == s)).toList();
    final low = remaining < const Duration(minutes: 5);
    final last = index == qs.length - 1;
    final wide = context.isWide;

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
                            session.title,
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
              if (wide)
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: Column(children: [Expanded(child: _question(wide: true)), _controls(wide: true, last: last)])),
                      const VerticalDivider(width: 1, thickness: 1, color: BrandColors.line),
                      SizedBox(
                        width: 340,
                        child: ColoredBox(
                          color: BrandColors.cream50,
                          child: _PaletteBody(
                            padding: EdgeInsets.fromLTRB(16, 16, 16 + MediaQuery.paddingOf(context).right, 16 + MediaQuery.paddingOf(context).bottom),
                            questions: qs,
                            statusOf: statusOf,
                            current: index,
                            counts: _counts,
                            onPick: _go,
                            onSubmit: _confirmSubmit,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Expanded(child: _question(wide: false)),
                _controls(wide: false, last: last),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The question and its options. On wide screens the text keeps a readable line length.
  Widget _question({required bool wide}) => LayoutBuilder(
        builder: (context, c) {
          final side = wide ? ((c.maxWidth - 820) / 2).clamp(24.0, double.infinity) : 16.0;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: ListView(
              key: ValueKey(index),
              padding: EdgeInsets.fromLTRB(side, 16, side, 20),
              children: [
                Row(
                  children: [
                    Text('Question ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    Text(' of ${qs.length}', style: const TextStyle(color: BrandColors.muted, fontSize: 14)),
                    const Spacer(),
                    if (q.multi) const Pill('Multiple correct', tone: Tone.amber) else const Pill('Single correct', tone: Tone.grey),
                    const SizedBox(width: 6),
                    Pill('+${fmtMarks(session.marksCorrect)} / ${fmtMarks(session.marksWrong)}', tone: Tone.grey),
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
          );
        },
      );

  Widget _controls({required bool wide, required bool last}) {
    final mark = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), foregroundColor: BrandColors.qMarked),
      onPressed: _markAndNext,
      icon: Icon(marked.contains(q.id) ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined, size: 19),
      label: Text(marked.contains(q.id) ? 'Unmark review' : 'Mark for review & next'),
    );
    final clear = OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
      onPressed: picked.isEmpty ? null : _clear,
      child: const Text('Clear'),
    );
    final prev = _SquareButton(icon: Icons.chevron_left_rounded, tooltip: 'Previous', onTap: index == 0 ? null : () => _go(index - 1));
    final next = FilledButton(
      onPressed: submitting ? null : _next,
      child: Text(submitting ? 'Submitting…' : (last ? 'Save & finish' : 'Save & next')),
    );
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: BrandColors.line)),
      ),
      child: wide
          // One row; the palette is already open beside the question.
          ? Row(
              children: [
                prev,
                const SizedBox(width: 8),
                Expanded(child: mark),
                const SizedBox(width: 8),
                clear,
                const SizedBox(width: 8),
                Expanded(child: next),
              ],
            )
          : Column(
              children: [
                Row(children: [Expanded(child: mark), const SizedBox(width: 8), clear]),
                const SizedBox(height: 8),
                Row(
                  children: [
                    prev,
                    const SizedBox(width: 8),
                    _SquareButton(icon: Icons.grid_view_rounded, tooltip: 'Question palette', onTap: _openPalette),
                    const SizedBox(width: 8),
                    Expanded(child: next),
                  ],
                ),
              ],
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
  Widget build(BuildContext context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        builder: (context, scroll) => _PaletteBody(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + navBarInset(context)),
          questions: questions,
          statusOf: statusOf,
          current: current,
          counts: counts,
          onPick: onPick,
          onSubmit: onSubmit,
        ),
      );
}

/// The palette itself: in a sheet on phones, always open beside the question on wide screens.
class _PaletteBody extends StatelessWidget {
  const _PaletteBody({
    required this.questions,
    required this.statusOf,
    required this.current,
    required this.counts,
    required this.onPick,
    required this.onSubmit,
    required this.padding,
    this.controller,
  });
  final List<Question> questions;
  final QStatus Function(Question) statusOf;
  final int current;
  final Map<QStatus, int> counts;
  final ValueChanged<int> onPick;
  final VoidCallback onSubmit;
  final EdgeInsets padding;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final sections = Subject.values.where((s) => questions.any((q) => q.subject == s));
    return ListView(
      controller: controller,
      padding: padding,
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
    );
  }
}

/// Covers the exam while the phone is online. The timer keeps running underneath. Each time
/// counts as a warning; after the last one, going online again submits the test.
class _OfflineCover extends StatelessWidget {
  const _OfflineCover({required this.status, required this.warnings, required this.remaining, required this.device});
  final OfflineStatus status;
  final int warnings;
  final Duration remaining;
  final DeviceGuard device;

  @override
  Widget build(BuildContext context) {
    final last = warnings >= maxConnectionWarnings;
    return Scaffold(
      backgroundColor: BrandColors.brand900,
      body: ReadableWidth(
        maxWidth: 560,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const Icon(Icons.timer_outlined, color: BrandColors.brand200, size: 18),
                  const SizedBox(width: 6),
                  Text(clock(remaining), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16, fontFeatures: [FontFeature.tabularFigures()])),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: last ? BrandColors.qNotAnswered : Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                    child: Text('Warning $warnings of $maxConnectionWarnings', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
                ]),
                const Spacer(),
                const Icon(Icons.airplanemode_active_rounded, color: Colors.white, size: 56),
                const SizedBox(height: 18),
                Text('Turn airplane mode back on to continue', textAlign: TextAlign.center, style: serif(size: 28, color: Colors.white, height: 1.15)),
                const SizedBox(height: 10),
                Text(
                  status.problem ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: BrandColors.brand200, fontSize: 15, height: 1.45),
                ),
                const SizedBox(height: 14),
                Text(
                  last
                      ? 'This is your last warning. If your phone goes online again, your test is submitted automatically.'
                      : 'Your timer is still running. The test continues as soon as your phone is offline again.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.45, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: BrandColors.brand900),
                  onPressed: status.airplane && status.wifi ? device.openWifiSettings : device.openAirplaneSettings,
                  child: Text(status.airplane && status.wifi ? 'Open Wi-Fi settings' : 'Open airplane mode settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
