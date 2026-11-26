import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/question_widgets.dart';

enum _Filter { all, correct, incorrect, unattempted }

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
            _Filter kind(Question q) {
              final p = r.answers[q.id] ?? const {};
              if (p.isEmpty) return _Filter.unattempted;
              return q.isCorrect(p) ? _Filter.correct : _Filter.incorrect;
            }

            final numbered = [for (var i = 0; i < r.questions.length; i++) (i + 1, r.questions[i])];
            final shown = numbered.where((e) => (filter == _Filter.all || kind(e.$2) == filter) && (subject == null || e.$2.subject == subject)).toList();
            int count(_Filter f) => f == _Filter.all ? r.questions.length : r.questions.where((q) => kind(q) == f).length;
            final subjects = Subject.values.where((s) => r.questions.any((q) => q.subject == s)).toList();

            return Column(
              children: [
                Container(
                  color: BrandColors.canvas,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          children: [
                            for (final f in _Filter.values)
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
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: shown.isEmpty
                      ? const Padding(padding: EdgeInsets.all(16), child: EmptyState(title: 'Nothing here', body: 'No questions match this filter.'))
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                          itemCount: shown.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final (n, q) = shown[i];
                            return _SolutionCard(number: n, q: q, picked: r.answers[q.id] ?? const {}, kind: kind(q));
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
        _Filter.incorrect => 'Incorrect',
        _Filter.unattempted => 'Unattempted',
      };
}

class _SolutionCard extends StatelessWidget {
  const _SolutionCard({required this.number, required this.q, required this.picked, required this.kind});
  final int number;
  final Question q;
  final Set<int> picked;
  final _Filter kind;

  @override
  Widget build(BuildContext context) {
    final (pillText, tone) = switch (kind) {
      _Filter.correct => ('+4', Tone.green),
      _Filter.incorrect => ('−1', Tone.red),
      _ => ('Not attempted', Tone.grey),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuestionMeta(label: 'Q$number · ${q.subject.label}', trailing: Pill(pillText, tone: tone)),
          Text(q.text, style: const TextStyle(fontSize: 15.5, height: 1.5, fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),
          for (var i = 0; i < 4; i++) OptionTile(index: i, text: q.options[i], multi: q.multi, look: reviewLook(q, picked, i)),
          if (q.explanation != null) ExplanationBox(text: q.explanation!),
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
    );
  }
}

Future<void> showReportSheet(BuildContext context, String questionId) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ReportSheet(questionId: questionId),
    );

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.questionId});
  final String questionId;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  static const reasons = ['Wrong answer key', 'Mistake in the question or options', 'Explanation is wrong or unclear', 'Something else'];
  String? reason;
  final details = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => busy = true);
    await context.read<AppState>().repo.reportQuestion(widget.questionId, '$reason: ${details.text.trim()}');
    if (!mounted) return;
    Navigator.pop(context);
    showToast(context, 'Thanks. Our faculty will review this question.');
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Report an error', style: serif(size: 22)),
            const SizedBox(height: 10),
            RadioGroup<String>(
              groupValue: reason,
              onChanged: (v) => setState(() => reason = v),
              child: Column(
                children: [
                  for (final r in reasons)
                    RadioListTile<String>(value: r, title: Text(r, style: const TextStyle(fontSize: 14.5)), contentPadding: EdgeInsets.zero, dense: true, activeColor: BrandColors.brand700),
                ],
              ),
            ),
            const SizedBox(height: 6),
            TextField(controller: details, maxLines: 3, maxLength: 500, decoration: const InputDecoration(hintText: 'Tell us what’s wrong (optional)')),
            const SizedBox(height: 8),
            FilledButton(onPressed: reason == null || busy ? null : _send, child: Text(busy ? 'Sending…' : 'Send report')),
          ],
        ),
      );
}
