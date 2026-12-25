import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/marking.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/discussion.dart';
import '../../widgets/flip_card.dart';
import '../../widgets/qtext.dart';
import '../../widgets/question_widgets.dart';
import '../results/solutions_screen.dart' show QuestionActions;

/// Question of the Day as a flash card. The front has the question and its options. Checking
/// an answer turns the card over to the answer and its explanation, and from then on the
/// student can turn it back and forth. A card answered earlier in the day opens on the
/// question, with the answer marked.
class QotdCard extends StatefulWidget {
  const QotdCard({super.key, required this.question, this.initial});
  final Question question;

  /// Today's answer, when the student has already given one.
  final QotdAnswer? initial;

  @override
  State<QotdCard> createState() => _QotdCardState();
}

class _QotdCardState extends State<QotdCard> {
  late Set<int> _picked = {...?widget.initial?.selected};
  late QotdAnswer? _answer = widget.initial;
  bool _busy = false;
  bool _solutionUp = false;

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
        _solutionUp = true;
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
    return FlipCard(
      showBack: _solutionUp && a != null,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      front: _questionSide(a),
      back: a == null ? const SizedBox.shrink() : _solutionSide(a),
      footer: QuestionActions(questionId: q.id),
    );
  }

  Widget _title(String title) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: BrandColors.brand900),
        ),
      ),
      Pill(q.subject.label),
    ],
  );

  Widget _turnButton({required String label, required IconData icon, required bool toSolution}) => SizedBox(
    width: double.infinity,
    child: OutlinedButton.icon(
      onPressed: () => setState(() => _solutionUp = toSolution),
      icon: Icon(icon, size: 19),
      label: Text(label),
    ),
  );

  Widget _questionSide(QotdAnswer? a) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _title('Question of the Day'),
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
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 12),
          child: Text(
            a.isCorrect ? 'Correct!' : 'Not quite. The answer is ${describeKey(q.correct)}.',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: a.isCorrect ? BrandColors.correct : BrandColors.wrong),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: _turnButton(label: 'See the solution', icon: Icons.refresh_rounded, toSolution: true),
        ),
      ],
    ],
  );

  Widget _solutionSide(QotdAnswer a) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _title('Solution'),
      const SizedBox(height: 12),
      // A live region, so a screen reader says the verdict when the card turns over.
      Semantics(
        liveRegion: true,
        child: Text(
          a.isCorrect ? 'Correct!' : 'Not quite.',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, height: 1.2, color: a.isCorrect ? BrandColors.correct : BrandColors.wrong),
        ),
      ),
      const SizedBox(height: 12),
      for (final i in q.correct.toList()..sort()) OptionTile(index: i, text: q.options[i], multi: q.multi, look: OptionLook.correct),
      if (q.explanation != null) ExplanationBox(text: q.explanation),
      Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 14),
        child: Text(
          '${a.percentCorrect}% of ${fmtInt(a.answeredBy)} student${a.answeredBy == 1 ? '' : 's'} got this right.',
          style: const TextStyle(fontSize: 12.5, color: BrandColors.muted),
        ),
      ),
      _turnButton(label: 'Back to the question', icon: Icons.replay_rounded, toSolution: false),
      DiscussionButton(questionId: q.id),
    ],
  );
}
