import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/qtext.dart';
import '../../widgets/question_widgets.dart';
import '../quick/quiz_screen.dart' show PracticeRun;
import '../results/solutions_screen.dart' show SaveQuestionButton;

/// Questions in one revision practice run, as on the website.
const revisionSessionSize = 20;

/// Revision, as on the website: "My mistakes" (latest answer wrong or partly right) and saved
/// questions, filtered by subject, each with its answer one tap away, and a practice run over them.
class RevisionScreen extends StatefulWidget {
  const RevisionScreen({super.key, this.tab = RevisionTab.mistakes});
  final RevisionTab tab;

  @override
  State<RevisionScreen> createState() => _RevisionScreenState();
}

class _RevisionScreenState extends State<RevisionScreen> {
  late RevisionTab tab = widget.tab;
  Subject? subject;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Revision')),
        body: Loader<(RevisionList, RevisionList)>(
          // Reload on every tab switch, so questions saved (or unsaved) on the other tab show up.
          key: ValueKey(tab),
          load: (app) async {
            final lists = await Future.wait([app.repo.revision(RevisionTab.mistakes), app.repo.revision(RevisionTab.saved)]);
            return (lists[0], lists[1]);
          },
          builder: (context, data, reload) {
            final (mistakes, saved) = data;
            final current = tab == RevisionTab.saved ? saved : mistakes;
            int inSubject(Subject s) => current.entries.where((e) => e.question.subject == s).length;
            final subjects = Subject.values.where((s) => inSubject(s) > 0 || s == subject).toList();
            final shown = current.entries.where((e) => subject == null || e.question.subject == subject).toList();

            return Column(
              children: [
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    children: [
                      for (final (t, label, n) in [
                        (RevisionTab.mistakes, 'My mistakes', mistakes.entries.length),
                        (RevisionTab.saved, 'Saved', saved.entries.length),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('$label $n'),
                            selected: tab == t,
                            showCheckmark: false,
                            labelStyle: TextStyle(color: tab == t ? Colors.white : BrandColors.ink, fontWeight: FontWeight.w600),
                            onSelected: (_) => setState(() {
                              tab = t;
                              subject = null;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
                if (current.entries.isNotEmpty)
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      children: [
                        for (final s in [null, ...subjects])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(s == null ? 'All ${current.entries.length}' : '${s.label} ${inSubject(s)}'),
                              selected: subject == s,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              selectedColor: BrandColors.brand100,
                              labelStyle: TextStyle(color: subject == s ? BrandColors.brand800 : BrandColors.muted, fontWeight: FontWeight.w600, fontSize: 12.5),
                              onSelected: (_) => setState(() => subject = s),
                            ),
                          ),
                      ],
                    ),
                  ),
                const Divider(),
                Expanded(
                  child: RefreshIndicator(
                    color: BrandColors.brand700,
                    onRefresh: reload,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      children: [
                        if (shown.isEmpty)
                          tab == RevisionTab.mistakes
                              ? const EmptyState(
                                  icon: Icons.task_alt_rounded,
                                  title: 'No mistakes to revise',
                                  body: 'Questions you get wrong in mock tests, practice and Quick Tests collect here until you answer them correctly.',
                                )
                              : const EmptyState(icon: Icons.bookmark_border_rounded, title: 'No saved questions', body: 'Use Save on any question to keep it here.'),
                        for (final e in shown) ...[_RevisionCard(key: ValueKey(e.question.id), entry: e), const SizedBox(height: 12)],
                        if (current.hidden > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${current.hidden} ${current.hidden == 1 ? 'question is' : 'questions are'} hidden until the mock test that includes ${current.hidden == 1 ? 'it' : 'them'} closes and its result is declared.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12, color: BrandColors.muted),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (shown.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
                    decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: BrandColors.line))),
                    child: FilledButton(
                      onPressed: () => context.push('/revision/practice?tab=${tab.name}${subject == null ? '' : '&subject=${subject!.name}'}'),
                      child: Text(_practiseLabel(shown.length)),
                    ),
                  ),
              ],
            );
          },
        ),
      );

  static String _practiseLabel(int n) {
    final count = n < revisionSessionSize ? n : revisionSessionSize;
    return 'Practise $count ${count == 1 ? 'question' : 'questions'}';
  }
}

class _RevisionCard extends StatefulWidget {
  const _RevisionCard({super.key, required this.entry});
  final RevisionEntry entry;

  @override
  State<_RevisionCard> createState() => _RevisionCardState();
}

class _RevisionCardState extends State<_RevisionCard> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final q = e.question;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pill(q.subject.label, tone: Tone.grey),
              const SizedBox(width: 8),
              Expanded(
                child: Text(e.chapter, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
              ),
              SaveQuestionButton(questionId: q.id),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              e.source != null ? '${e.source!.label} · ${fmtDate(e.at)}' : 'Saved ${fmtDate(e.at)}',
              style: const TextStyle(fontSize: 12, color: BrandColors.muted),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: QText(q.text, imageUrl: q.imageUrl, style: const TextStyle(fontSize: 15, height: 1.5, fontWeight: FontWeight.w500, color: BrandColors.ink)),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(top: 12, right: 8),
              child: Column(children: [
                for (var i = 0; i < 4; i++)
                  OptionTile(index: i, text: q.options[i], multi: q.multi, look: q.correct.contains(i) ? OptionLook.correct : OptionLook.idle),
                if (q.explanation != null) ExplanationBox(text: q.explanation),
              ]),
            ),
          TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 0), foregroundColor: BrandColors.brand700),
            onPressed: () => setState(() => open = !open),
            child: Text(open ? 'Hide answer' : 'Show answer'),
          ),
        ],
      ),
    );
  }
}

/// Re-attempt saved questions or mistakes with instant answers. A correct answer clears a mistake.
class RevisionPracticeScreen extends StatefulWidget {
  const RevisionPracticeScreen({super.key, required this.tab, this.subject});
  final RevisionTab tab;
  final Subject? subject;

  @override
  State<RevisionPracticeScreen> createState() => _RevisionPracticeScreenState();
}

class _RevisionPracticeScreenState extends State<RevisionPracticeScreen> {
  late Future<List<RevisionEntry>> _load = _fetch();

  /// A random set each time, so a long list gets covered over several runs.
  Future<List<RevisionEntry>> _fetch() async {
    final list = await context.read<AppState>().repo.revision(widget.tab);
    final pool = list.entries.where((e) => widget.subject == null || e.question.subject == widget.subject).toList()..shuffle();
    return pool.take(revisionSessionSize).toList();
  }

  String get _title => widget.tab == RevisionTab.saved ? 'Saved questions' : 'My mistakes';

  @override
  Widget build(BuildContext context) => FutureBuilder<List<RevisionEntry>>(
        future: _load,
        builder: (context, snap) {
          if (snap.hasError) {
            return Scaffold(
              appBar: AppBar(title: Text(_title)),
              body: Center(child: OutlinedButton(onPressed: () => setState(() => _load = _fetch()), child: const Text('Try again'))),
            );
          }
          if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator(color: BrandColors.brand700)));
          final run = snap.data!;
          final chapters = {for (final e in run) e.question.id: e.chapter};
          if (run.isEmpty) {
            return Scaffold(
              appBar: AppBar(title: Text(_title)),
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: EmptyState(
                  icon: Icons.task_alt_rounded,
                  title: widget.tab == RevisionTab.saved ? 'No saved questions' : 'No mistakes to revise',
                  body: widget.tab == RevisionTab.saved ? 'Use Save on any question to keep it here.' : 'You’ve cleared every mistake in this list.',
                ),
              ),
            );
          }
          return PracticeRun(
            key: ObjectKey(run),
            title: _title,
            questions: [for (final e in run) e.question],
            againLabel: widget.tab == RevisionTab.mistakes ? 'Next set' : 'Practise again',
            metaFor: (q) => '${q.subject.label} · ${chapters[q.id]}',
            onAgain: () => setState(() => _load = _fetch()),
          );
        },
      );
}

/// Revision entry on the dashboard: mistakes and saved counts, each opening its tab.
class RevisionCard extends StatelessWidget {
  const RevisionCard({super.key});

  @override
  Widget build(BuildContext context) => Loader<(int, int)>(
        load: (app) async {
          final lists = await Future.wait([app.repo.revision(RevisionTab.mistakes), app.repo.revision(RevisionTab.saved)]);
          return (lists[0].entries.length, lists[1].entries.length);
        },
        skeleton: const SizedBox(height: 110),
        builder: (context, counts, _) {
          final (mistakes, saved) = counts;
          Widget row(String label, int n, String path) => InkWell(
                onTap: () => context.push(path),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(children: [
                    Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5))),
                    Text('$n', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: BrandColors.brand900)),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded, size: 20, color: BrandColors.muted),
                  ]),
                ),
              );
          return AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              row('My mistakes', mistakes, '/revision'),
              const Divider(),
              row('Saved questions', saved, '/revision?tab=saved'),
            ]),
          );
        },
      );
}
