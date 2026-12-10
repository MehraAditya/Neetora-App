import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/marking.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../exam/offline_session.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/discussion.dart';
import '../../widgets/mock_row.dart';
import '../../widgets/qtext.dart';
import '../../widgets/question_widgets.dart';
import '../results/solutions_screen.dart' show QuestionActions;
import '../revision/revision_screen.dart' show RevisionCard;

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<(DashboardData, Map<String, OfflineSession>)>(
    load: (app) async => (await app.repo.dashboard(), await app.localExams()),
    builder: (context, data, reload) {
      final (d, local) = data;
      // A mock started on this phone and not submitted yet.
      final running = local.values.where((s) => s.started && !s.submitted).firstOrNull;
      return RefreshIndicator(
        color: BrandColors.brand700,
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Text('Hi ${d.user.firstName} 👋', style: serif(size: 30)),
            const SizedBox(height: 2),
            Text(
              '${d.user.targetYear != null ? 'NEET UG ${d.user.targetYear} · ' : ''}${fmtDayLong(DateTime.now())}',
              style: const TextStyle(color: BrandColors.muted, fontSize: 13.5),
            ),
            const SizedBox(height: 18),
            if (running != null) ...[_ResumeBanner(testId: running.testId, title: running.title), const SizedBox(height: 14)],
            _StreakCard(streak: d.streak),
            const SizedBox(height: 14),
            if (d.qotd != null)
              _QotdCard(question: d.qotd!, initial: d.qotdAnswer)
            else
              const EmptyState(title: 'Question of the Day', body: 'No questions in the bank yet.'),
            const SizedBox(height: 14),
            _NoteCard(note: d.note),
            const SizedBox(height: 14),
            const _QuickTestCard(),
            const SizedBox(height: 14),
            TileGrid(
              children: [
                StatTile(
                  label: 'Mock tests taken',
                  value: '${d.analytics.testsTaken}',
                  hint: d.analytics.testsTaken > 0 ? 'Average ${d.analytics.avgScorePct}%' : 'Results count once released',
                ),
                StatTile(label: 'Accuracy', value: '${d.analytics.accuracy}%', hint: 'All modes'),
                StatTile(label: 'Questions solved', value: fmtInt(d.analytics.questionsSolved), hint: '${d.analytics.quickSolved} in Quick Tests'),
                StatTile(label: 'Longest streak', value: '${d.streak.longest} 🔥'),
              ],
            ),
            const SizedBox(height: 26),
            SectionTitle('Full-Length Mock Tests', trailing: 'All mocks', onTrailing: () => context.go('/mocks')),
            if (d.mocks.isEmpty)
              const EmptyState(title: 'No mocks open right now', body: 'You’re all caught up. New mocks will appear here.')
            else
              DividedCard(
                children: [for (final m in d.mocks) MockRow(test: m, local: local[m.id])],
              ),
            const SizedBox(height: 26),
            const SectionTitle('Recent mock results'),
            if (d.recent.isEmpty)
              const EmptyState(title: 'No released results yet', body: 'Your scores, ranks and solutions appear here once results are out.')
            else
              DividedCard(children: [for (final r in d.recent) _ResultRow(result: r)]),
            const SizedBox(height: 26),
            const SectionTitle('Focus areas'),
            if (d.analytics.weakest.isEmpty)
              const EmptyState(title: 'Not enough data yet', body: 'Answer a few more questions and we’ll point out the chapters that need attention.')
            else
              DividedCard(children: [for (final c in d.analytics.weakest.take(4)) _FocusRow(chapter: c)]),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: () => context.go('/practice'), child: const Text('Chapter-wise Practice')),
            const SizedBox(height: 26),
            const SectionTitle('Revision'),
            const RevisionCard(),
          ],
        ),
      );
    },
  );
}

class _ResumeBanner extends StatelessWidget {
  const _ResumeBanner({required this.testId, required this.title});
  final String testId;
  final String title;

  @override
  Widget build(BuildContext context) => AppCard(
    color: BrandColors.warnBg,
    borderColor: BrandColors.warnLine,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'You have a mock test in progress',
                style: TextStyle(fontWeight: FontWeight.w700, color: BrandColors.warnText),
              ),
              const SizedBox(height: 2),
              Text('$title. The timer is still running.', style: const TextStyle(fontSize: 13, color: BrandColors.warnText)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          onPressed: () => context.push('/test/$testId'),
          child: const Text('Resume'),
        ),
      ],
    ),
  );
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak});
  final Streak streak;

  // Same wording as the website's streak card.
  String get _title => streak.activeToday
      ? '${streak.current}-day streak!'
      : streak.current > 0
      ? 'Keep your streak alive'
      : streak.longest > 0
      ? 'Start a new streak today'
      : 'Start your streak';

  String get _subtitle => streak.activeToday
      ? '${streak.answersToday} question${streak.answersToday == 1 ? '' : 's'} answered today. Come back tomorrow to make it ${streak.current + 1}.'
      : streak.current > 0
      ? '⌛ Answer one question before midnight to keep your ${streak.current}-day streak.'
      : 'Answer any question — Question of the Day, a Quick Test or practice — to light the flame.';

  @override
  Widget build(BuildContext context) {
    final today = istNow(); // streak days follow India time, like the website
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: streak.activeToday ? const Color(0xFFFFEEDD) : BrandColors.cream200, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.local_fire_department_rounded, size: 28, color: streak.activeToday ? const Color(0xFFE8590C) : BrandColors.brand300),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                const SizedBox(height: 2),
                Text(_subtitle, style: const TextStyle(fontSize: 12.5, color: BrandColors.muted, height: 1.35)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var i = 0; i < 7; i++) ...[
                      _DayDot(
                        letter: letters[today.subtract(Duration(days: 6 - i)).weekday - 1],
                        on: streak.lastSevenDays[i],
                        today: i == 6,
                      ),
                      if (i < 6) const SizedBox(width: 6),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.letter, required this.on, required this.today});
  final String letter;
  final bool on;
  final bool today;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: on ? BrandColors.brand700 : Colors.white,
      shape: BoxShape.circle,
      border: Border.all(color: on ? BrandColors.brand700 : (today ? BrandColors.brand400 : BrandColors.line), width: today && !on ? 1.6 : 1),
    ),
    child: Text(
      letter,
      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: on ? Colors.white : BrandColors.muted),
    ),
  );
}

class _QotdCard extends StatefulWidget {
  const _QotdCard({required this.question, this.initial});
  final Question question;
  final QotdAnswer? initial;

  @override
  State<_QotdCard> createState() => _QotdCardState();
}

class _QotdCardState extends State<_QotdCard> {
  late Set<int> _picked = {...?widget.initial?.selected};
  late QotdAnswer? _answer = widget.initial;
  bool _busy = false;

  /// Today's question; once answered, with the key and explanation the server revealed.
  Question get q {
    final key = _answer?.correct;
    return key == null ? widget.question : widget.question.withKey(key, _answer?.explanation);
  }

  void _tap(int i) {
    if (_answer != null) return;
    setState(() {
      if (q.multi) {
        _picked.contains(i) ? _picked.remove(i) : _picked.add(i);
      } else {
        _picked = {i};
      }
    });
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    final app = context.read<AppState>();
    try {
      final a = await app.repo.answerQotd(_picked);
      if (!mounted) return;
      setState(() {
        _answer = a;
        _busy = false;
      });
      app.dataChanged();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context, e is RepoException ? e.message : 'Couldn’t check your answer. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _answer;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Question of the Day',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: BrandColors.brand900),
                ),
              ),
              Pill(q.subject.label),
            ],
          ),
          const SizedBox(height: 12),
          QText(
            q.text,
            imageUrl: q.imageUrl,
            style: const TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w500, color: BrandColors.ink),
          ),
          const SizedBox(height: 14),
          if (q.multi && a == null) const MultiHint(),
          for (var i = 0; i < 4; i++)
            OptionTile(
              index: i,
              text: q.options[i],
              multi: q.multi,
              look: a == null ? (_picked.contains(i) ? OptionLook.selected : OptionLook.idle) : reviewLook(q, a.selected, i),
              onTap: a == null ? () => _tap(i) : null,
            ),
          if (a == null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _picked.isEmpty || _busy ? null : _check, child: Text(_busy ? 'Checking…' : 'Check answer')),
              ),
            )
          else ...[
            ExplanationBox(
              text: q.explanation,
              correct: a.isCorrect,
              verdict: a.isCorrect ? 'Correct!' : 'Not quite. The answer is ${describeKey(q.correct)}.',
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Text(
                '${a.percentCorrect}% of ${fmtInt(a.answeredBy)} students got this right.',
                style: const TextStyle(fontSize: 12.5, color: BrandColors.muted),
              ),
            ),
            DiscussionButton(questionId: q.id),
          ],
          QuestionActions(questionId: q.id),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note});
  final DailyNote? note;

  @override
  Widget build(BuildContext context) => AppCard(
    color: BrandColors.cream50,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.sticky_note_2_outlined, size: 18, color: BrandColors.brand700),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Note of the Day',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: BrandColors.brand900),
              ),
            ),
            if (note?.subject != null) Pill(note!.subject!.label, tone: Tone.grey),
          ],
        ),
        const SizedBox(height: 10),
        if (note == null)
          const Text('No note today. Check back tomorrow.', style: TextStyle(color: BrandColors.muted))
        else ...[
          Text(note!.title, style: serif(size: 20, height: 1.2)),
          const SizedBox(height: 6),
          Text(note!.body, style: const TextStyle(height: 1.55, fontSize: 14.5)),
        ],
      ],
    ),
  );
}

class _QuickTestCard extends StatelessWidget {
  const _QuickTestCard();

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Expanded(
              child: Text(
                'Quick Test',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: BrandColors.brand900),
              ),
            ),
            Text('$quickTestSize questions', style: TextStyle(fontSize: 12, color: BrandColors.muted)),
          ],
        ),
        const SizedBox(height: 12),
        TileGrid(gap: 8, children: [for (final s in Subject.values) SubjectStartTile(subject: s)]),
      ],
    ),
  );
}

class SubjectStartTile extends StatelessWidget {
  const SubjectStartTile({super.key, required this.subject});
  final Subject subject;

  @override
  Widget build(BuildContext context) => Material(
    color: BrandColors.cream50,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: BrandColors.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.push('/quick/new?subject=${subject.slug}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(subject.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            ),
            const Text(
              'Start',
              style: TextStyle(fontWeight: FontWeight.w700, color: BrandColors.brand700, fontSize: 13),
            ),
            const Icon(Icons.chevron_right_rounded, color: BrandColors.brand700, size: 20),
          ],
        ),
      ),
    ),
  );
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.result});
  final AttemptResult result;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => context.push('/result/${result.id}'),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(result.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                Text(fmtDate(result.date), style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${fmtMarks(result.score)}/${fmtMarks(result.maxScore)}',
                style: const TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900),
              ),
              Text('${result.pct}%', style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
            ],
          ),
        ],
      ),
    ),
  );
}

class _FocusRow extends StatelessWidget {
  const _FocusRow({required this.chapter});
  final Chapter chapter;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => context.push('/chapter/${chapter.id}'),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(chapter.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
              ),
              Text(
                '${chapter.accuracy}%',
                style: const TextStyle(fontWeight: FontWeight.w800, color: BrandColors.wrong),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${chapter.subject.label} · ${chapter.correct}/${chapter.attempted} correct · practise now →',
            style: const TextStyle(fontSize: 12, color: BrandColors.muted),
          ),
        ],
      ),
    ),
  );
}
