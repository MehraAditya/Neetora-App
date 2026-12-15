import 'dart:async';

import 'package:flutter/material.dart';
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
import '../../widgets/common.dart';

/// "Start mock" lands here. For a mock that can be taken, the paper is fetched first (a plain
/// loading ring with a percentage), then the instructions, then a checklist the student must
/// complete in order: Do Not Disturb, airplane mode with Wi-Fi and internet off, "I am ready".
class TestInstructionsScreen extends StatefulWidget {
  const TestInstructionsScreen({super.key, required this.testId});
  final String testId;

  @override
  State<TestInstructionsScreen> createState() => _TestInstructionsScreenState();
}

class _TestInstructionsScreenState extends State<TestInstructionsScreen> {
  MockTest? test;
  OfflineSession? session;
  double progress = 0;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      error = null;
      progress = 0;
    });
    final app = context.read<AppState>();
    try {
      final t = await app.repo.mockTest(widget.testId);
      var s = await app.exams.openFor(widget.testId);
      if (s == null && const [MockState.open, MockState.results].contains(t.state)) {
        if (mounted) setState(() => test = t);
        s = await app.exams.download(widget.testId, onProgress: (p) {
          if (mounted) setState(() => progress = p);
        });
      }
      if (mounted) {
        setState(() {
          test = t;
          session = s;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Couldn’t load the test. Check your connection and try again.');
    }
  }

  bool get _loading => test == null || (session == null && const [MockState.open, MockState.results].contains(test!.state));

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(error!, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              OutlinedButton(onPressed: _load, child: const Text('Try again')),
            ]),
          ),
        ),
      );
    }
    if (_loading) return _LoadingScreen(progress: progress);
    final t = test!;
    final s = session;
    final practice = s?.practice ?? t.state == MockState.results;
    return Scaffold(
      appBar: AppBar(title: const Text('Exam instructions')),
      body: Column(
        children: [
          Expanded(child: _InstructionsBody(test: t, practice: practice, questionCount: s?.questions.length)),
          _Footer(test: t, session: s, practice: practice),
        ],
      ),
    );
  }
}

/// Just a ring and a number: nothing says what is being loaded.
class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SizedBox(
            width: 120,
            height: 120,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(
                value: progress <= 0 ? null : progress,
                strokeWidth: 7,
                strokeCap: StrokeCap.round,
                backgroundColor: BrandColors.brand50,
                color: BrandColors.brand700,
              ),
              Center(
                child: Text('${(progress * 100).round()}%',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: BrandColors.brand900, fontFeatures: [FontFeature.tabularFigures()])),
              ),
            ]),
          ),
        ),
      );
}

class _InstructionsBody extends StatelessWidget {
  const _InstructionsBody({required this.test, required this.practice, this.questionCount});
  final MockTest test;
  final bool practice;
  final int? questionCount;

  @override
  Widget build(BuildContext context) {
    final t = test;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      children: [
        Text(t.title, style: serif(size: 28, height: 1.15)),
        const SizedBox(height: 4),
        Text(practice ? 'Practice attempt (not ranked)' : 'Full-Length Mock Test · ranked attempt', style: const TextStyle(color: BrandColors.muted)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _Info(label: 'Questions', value: '${questionCount ?? t.questionCount}')),
            const SizedBox(width: 8),
            Expanded(child: _Info(label: 'Duration', value: '${t.durationMinutes} min')),
            const SizedBox(width: 8),
            Expanded(child: _Info(label: 'Max marks', value: fmtMarks((questionCount ?? t.questionCount) * t.marksCorrect))),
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
                if (ExamFocus.required)
                  'Do Not Disturb is required. Neetora switches it on for the whole exam and puts your usual setting back when you finish. Alarms still ring.',
                if (DeviceGuard.instance.supported && !DeviceGuard.ios)
                  'Keep airplane mode on, with Wi-Fi and all internet off, until you submit. If your phone goes online, the test pauses '
                      'with a warning and the timer keeps running. After $maxConnectionWarnings warnings, the next time submits your test automatically.',
                if (DeviceGuard.ios)
                  'Stay offline (airplane mode, or Wi-Fi and mobile data off) and keep Guided Access on until you submit. If you go online, '
                      'end Guided Access, or record or mirror the screen, the test pauses with a warning and the timer keeps running. '
                      'After $maxConnectionWarnings warnings, the next time submits your test automatically.',
                if (t.proctored && !DeviceGuard.ios)
                  'This mock is proctored: screenshots and screen recording are blocked, and leaving the app, turning airplane mode off, '
                      'turning on Wi-Fi or restarting the phone are recorded.',
                if (t.proctored && DeviceGuard.ios)
                  'This mock is proctored: going online, ending Guided Access, recording or mirroring the screen, leaving the app and '
                      'restarting are recorded.',
                'The timer keeps running if you close the app. The test submits automatically when time is up.',
                'Answers save as soon as you choose them. Use the question palette to move between questions.',
                'Mark for review flags a question. Questions that are answered and marked are evaluated.',
                'Your score, rank, percentile and solutions appear in Mock Tests after you submit, or when results are released.',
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
    );
  }
}

class _Footer extends StatefulWidget {
  const _Footer({required this.test, required this.session, required this.practice});
  final MockTest test;
  final OfflineSession? session;
  final bool practice;

  @override
  State<_Footer> createState() => _FooterState();
}

/// The checklist, in order: Do Not Disturb, then airplane mode with Wi-Fi and internet off,
/// then "I am ready to start". The start button stays locked until all three are done, and the
/// connection is re-checked every second (turning Wi-Fi back on unticks "I am ready").
/// On iPhone and iPad: no internet, then Guided Access, then "I am ready to start".
class _FooterState extends State<_Footer> with WidgetsBindingObserver {
  bool? focusAllowed;
  OfflineStatus? status;
  bool ready = false;
  Timer? _poll;

  final device = DeviceGuard.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
    _poll = Timer.periodic(const Duration(seconds: 1), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check(); // back from settings
  }

  Future<void> _check() async {
    final allowed = await ExamFocus.hasAccess();
    final st = await device.offlineStatus();
    if (!mounted) return;
    setState(() {
      focusAllowed = allowed;
      status = st;
      if (!allowed || !st.ok) ready = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.test;
    final s = widget.session;
    Widget notice(String text) => _Notice(text);

    final Widget? blocked = switch (s) {
      final s? when s.submitted => notice('You’ve submitted this mock. Your result will appear in Mock Tests.'),
      null => switch (t.state) {
          MockState.upcoming => notice('This mock opens ${fmtDateTime(t.opensAt!)}. Come back then.'),
          MockState.pendingResults => notice(
              'You’ve submitted this mock. Results ${t.releaseAt != null ? 'will be released ${fmtDateTime(t.releaseAt!)}' : 'are coming soon'}.'),
          MockState.closed => notice('Entry for this mock has closed. You can take it for practice once results are released.'),
          _ => null,
        },
      _ => null,
    };
    if (blocked != null) return _shell(context, [blocked]);
    if (focusAllowed == null || status == null) return _shell(context, [const SizedBox(height: 50, child: Center(child: CircularProgressIndicator()))]);

    final focusOk = focusAllowed!;
    final offlineOk = !device.supported || status!.ok;
    final label = s != null && s.started ? 'Resume mock' : (widget.practice ? 'Start practice attempt' : 'Start the exam');

    return _shell(context, [
      if (ExamFocus.required)
        _CheckRow(
          n: 1,
          done: focusOk,
          title: 'Do Not Disturb',
          detail: focusOk ? 'Allowed. It switches on when the exam starts.' : 'Allow Neetora to turn it on during the exam.',
          action: focusOk ? null : ('Allow', ExamFocus.openAccessSettings),
        ),
      if (device.supported && !status!.ios)
        _CheckRow(
          n: 2,
          done: focusOk && offlineOk,
          locked: !focusOk,
          title: 'Airplane mode on, Wi-Fi and internet off',
          detail: offlineOk ? 'Your phone is offline.' : status!.problem!,
          action: focusOk && !offlineOk
              ? (status!.airplane && status!.wifi ? ('Wi-Fi', device.openWifiSettings) : ('Settings', device.openAirplaneSettings))
              : null,
        ),
      // iPhone and iPad: go offline first (Control Center and Settings are out of reach once
      // Guided Access is on), then Guided Access. Screen capture only shows up while it's running.
      if (device.supported && status!.ios) ...[
        _CheckRow(
          n: 1,
          done: status!.offline,
          title: 'No internet',
          detail: status!.offline ? 'You are offline.' : 'Turn on airplane mode, or turn off Wi-Fi and mobile data for the whole device.',
        ),
        _CheckRow(
          n: 2,
          done: status!.offline && status!.guidedAccess,
          locked: !status!.offline,
          title: 'Guided Access on',
          detail: status!.guidedAccess
              ? 'Guided Access is on.'
              : 'Settings → Accessibility → Guided Access, then come back here and triple-click the side or Home button.',
        ),
        if (status!.captured)
          const _CheckRow(n: 3, done: false, title: 'Screen recording', detail: 'Stop screen recording, AirPlay or mirroring to start.'),
      ],
      CheckboxListTile(
        value: ready,
        enabled: focusOk && offlineOk,
        onChanged: (v) => setState(() => ready = v ?? false),
        contentPadding: EdgeInsets.zero,
        dense: true,
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: BrandColors.brand700,
        title: const Text('I am ready to start', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
      ),
      const SizedBox(height: 4),
      FilledButton(
        onPressed: focusOk && offlineOk && ready ? () => context.pushReplacement('/exam/${t.id}') : null,
        child: Text(label),
      ),
    ]);
  }

  Widget _shell(BuildContext context, List<Widget> children) => Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: BrandColors.line))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.n, required this.done, required this.title, required this.detail, this.locked = false, this.action});
  final int n;
  final bool done;
  final bool locked;
  final String title;
  final String detail;
  final (String, Future<void> Function())? action;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: locked ? 0.45 : 1,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: done ? BrandColors.correct : BrandColors.brand100, shape: BoxShape.circle),
              child: done
                  ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                  : Text('$n', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: BrandColors.brand800)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text(locked ? 'Finish step 1 first.' : detail, style: TextStyle(fontSize: 12.5, color: done ? BrandColors.correct : BrandColors.muted)),
              ]),
            ),
            if (action != null && !locked)
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 14)),
                onPressed: action!.$2,
                child: Text(action!.$1),
              ),
          ]),
        ),
      );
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
