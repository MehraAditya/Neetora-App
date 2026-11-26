import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/marking.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/discussion.dart';
import '../../widgets/qtext.dart';
import '../../widgets/question_widgets.dart';

enum _Filter { all, correct, partial, incorrect, unattempted, marked }

class SolutionsScreen extends StatefulWidget {
  const SolutionsScreen({super.key, required this.attemptId});
  final String attemptId;

  @override
  State<SolutionsScreen> createState() => _SolutionsScreenState();
}

class _SolutionsScreenState extends State<SolutionsScreen> {
  _Filter filter = _Filter.all;
  Subject? subject;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Solutions')),
        body: Loader<AttemptResult>(
          load: (app) => app.repo.result(widget.attemptId),
          builder: (context, r, _) {
            final scheme = MarkingScheme(partialMarking: r.partial > 0);
            Verdict verdictOf(Question q) => gradeResponse(q, r.answers[q.id] ?? const {}, scheme).verdict;
            bool matches(Question q, _Filter f) => switch (f) {
                  _Filter.all => true,
                  _Filter.correct => verdictOf(q) == Verdict.correct,
                  _Filter.partial => verdictOf(q) == Verdict.partial,
                  _Filter.incorrect => verdictOf(q) == Verdict.wrong,
                  _Filter.unattempted => verdictOf(q) == Verdict.unattempted,
                  _Filter.marked => r.marked.contains(q.id),
                };

            final numbered = [for (var i = 0; i < r.questions.length; i++) (i + 1, r.questions[i])];
            final shown = numbered.where((e) => matches(e.$2, filter) && (subject == null || e.$2.subject == subject)).toList();
            int count(_Filter f) => r.questions.where((q) => matches(q, f)).length;
            final filters = _Filter.values.where((f) => f != _Filter.partial || count(f) > 0).toList();
            final subjects = Subject.values.where((s) => r.questions.any((q) => q.subject == s)).toList();

            return Column(
              children: [
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    children: [
                      for (final f in filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('${_label(f)} ${count(f)}'),
                            selected: filter == f,
                            showCheckmark: false,
                            labelStyle: TextStyle(color: filter == f ? Colors.white : BrandColors.ink, fontWeight: FontWeight.w600),
                            onSelected: (_) => setState(() => filter = f),
                          ),
                        ),
                    ],
                  ),
                ),
                if (subjects.length > 1)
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
                              label: Text(s?.label ?? 'All subjects'),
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
                  child: shown.isEmpty
                      ? const Padding(padding: EdgeInsets.all(16), child: EmptyState(title: 'Nothing here', body: 'No questions in this filter.'))
                      : ListView.separated(
                          padding: EdgeInsets.fromLTRB(16, 14, 16, 28 + navBarInset(context)),
                          itemCount: shown.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final (n, q) = shown[i];
                            final g = gradeResponse(q, r.answers[q.id] ?? const {}, scheme);
                            return _SolutionCard(number: n, q: q, picked: r.answers[q.id] ?? const {}, verdict: g.verdict, marks: g.marks, marked: r.marked.contains(q.id), canSave: !r.revisionLocked);
                          },
                        ),
                ),
              ],
            );
          },
        ),
      );

  static String _label(_Filter f) => switch (f) {
        _Filter.all => 'All',
        _Filter.correct => 'Correct',
        _Filter.partial => 'Partly correct',
        _Filter.incorrect => 'Incorrect',
        _Filter.unattempted => 'Unattempted',
        _Filter.marked => 'Marked',
      };
}

class _SolutionCard extends StatelessWidget {
  const _SolutionCard({required this.number, required this.q, required this.picked, required this.verdict, required this.marks, required this.marked, required this.canSave});
  final int number;
  final Question q;
  final Set<int> picked;
  final Verdict verdict;
  final double marks;
  final bool marked;
  final bool canSave;

  @override
  Widget build(BuildContext context) {
    final (pillText, tone) = switch (verdict) {
      Verdict.correct => ('+${_m(marks)}', Tone.green),
      Verdict.partial => ('Partly correct +${_m(marks)}', Tone.amber),
      Verdict.wrong => (_m(marks), Tone.red),
      Verdict.unattempted => ('Not attempted', Tone.grey),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuestionMeta(
            label: 'Q$number · ${q.subject.label}',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (marked) ...[const Pill('Marked', tone: Tone.brand, icon: Icons.bookmark_rounded), const SizedBox(width: 6)],
              Pill(pillText, tone: tone),
            ]),
          ),
          QText(q.text, imageUrl: q.imageUrl, style: const TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w500, color: BrandColors.ink)),
          const SizedBox(height: 12),
          if (q.multi) const MultiHint(),
          for (var i = 0; i < 4; i++) OptionTile(index: i, text: q.options[i], multi: q.multi, look: reviewLook(q, picked, i)),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Your answer: ', style: TextStyle(color: BrandColors.muted)),
                TextSpan(text: picked.isEmpty ? '—' : describeKey(picked), style: const TextStyle(fontWeight: FontWeight.w700)),
                const TextSpan(text: '   ·   Correct answer: ', style: TextStyle(color: BrandColors.muted)),
                TextSpan(text: describeKey(q.correct), style: const TextStyle(fontWeight: FontWeight.w700, color: BrandColors.correct)),
              ]),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          if (q.explanation != null) ExplanationBox(text: q.explanation!),
          DiscussionButton(questionId: q.id),
          QuestionActions(questionId: q.id, canSave: canSave),
        ],
      ),
    );
  }

  static String _m(double v) => v == v.roundToDouble() ? v.toInt().toString().replaceFirst('-', '−') : v.toString();
}

/// Save and "Report an error", right-aligned under a question.
class QuestionActions extends StatelessWidget {
  const QuestionActions({super.key, required this.questionId, this.canSave = true});
  final String questionId;

  /// False while a Full-Length Mock still keeps the question out of Revision.
  final bool canSave;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [if (canSave) SaveQuestionButton(questionId: questionId), ReportQuestionButton(questionId: questionId)],
      );
}

/// "Save" toggle that adds a question to Revision, as on the website.
class SaveQuestionButton extends StatelessWidget {
  const SaveQuestionButton({super.key, required this.questionId});
  final String questionId;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return ValueListenableBuilder<Set<String>>(
      valueListenable: app.saved,
      builder: (context, ids, _) {
        final saved = ids.contains(questionId);
        return TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: saved ? BrandColors.brand700 : BrandColors.muted),
          onPressed: () async {
            try {
              await app.setSaved(questionId, !saved);
            } catch (e) {
              if (context.mounted) {
                final message = e is RepoException ? e.message : (saved ? 'Couldn’t remove it. Please try again.' : 'Couldn’t save this question. Please try again.');
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
              }
            }
          },
          icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 18),
          label: Text(saved ? 'Saved' : 'Save'),
        );
      },
    );
  }
}

/// "Report an error" link. Turns into "Reported" once sent, as on the website.
class ReportQuestionButton extends StatefulWidget {
  const ReportQuestionButton({super.key, required this.questionId});
  final String questionId;

  @override
  State<ReportQuestionButton> createState() => _ReportQuestionButtonState();
}

class _ReportQuestionButtonState extends State<ReportQuestionButton> {
  bool reported = false;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: BrandColors.muted),
        onPressed: reported
            ? null
            : () async {
                final sent = await showModalBottomSheet<bool>(context: context, useRootNavigator: true, isScrollControlled: true, builder: (_) => _ReportSheet(questionId: widget.questionId));
                if (sent == true && mounted) setState(() => reported = true);
              },
        icon: Icon(reported ? Icons.check_rounded : Icons.flag_outlined, size: 17),
        label: Text(reported ? 'Reported' : 'Report an error'),
      );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.questionId});
  final String questionId;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String? reason;
  final details = TextEditingController();
  bool busy = false;
  bool done = false;
  String? error;

  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (reason == null) {
      setState(() => error = 'Please choose what’s wrong.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await context.read<AppState>().repo.reportQuestion(widget.questionId, reason: reason!, message: details.text.trim());
      if (mounted) setState(() => done = true);
    } catch (_) {
      if (mounted) setState(() => error = 'Couldn’t send your report. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + (MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : navBarInset(context))),
        child: done
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Thank you', style: serif(size: 22)),
                  const SizedBox(height: 6),
                  const Text('Our team will check this question and correct it if needed.', style: TextStyle(color: BrandColors.muted)),
                  const SizedBox(height: 18),
                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Close')),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Report an error', style: serif(size: 22)),
                  const SizedBox(height: 4),
                  const Text('What’s wrong?', style: TextStyle(fontWeight: FontWeight.w600)),
                  RadioGroup<String>(
                    groupValue: reason,
                    onChanged: (v) => setState(() => (reason = v)),
                    child: Column(children: [
                      for (final (key, label) in questionReportReasons)
                        RadioListTile<String>(
                          value: key,
                          title: Text(label, style: const TextStyle(fontSize: 14.5)),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeColor: BrandColors.brand700,
                        ),
                    ]),
                  ),
                  TextField(
                    controller: details,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(hintText: reason == 'wrong_answer' ? 'Which answer do you think is correct, and why?' : 'What should be corrected?'),
                  ),
                  if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(error!, style: const TextStyle(color: BrandColors.wrong))),
                  FilledButton(onPressed: busy ? null : _send, child: Text(busy ? 'Sending…' : 'Send report')),
                ],
              ),
      );
}
