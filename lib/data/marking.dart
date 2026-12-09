import 'models.dart';

/// Same rules as the website (neetora-web/src/lib/marking.ts):
///   - nothing ticked                                  → unattempted, 0
///   - exactly the correct set                         → full marks
///   - some correct options ticked and no wrong one    → partial marking on: +1 per option ticked
///                                                        partial marking off: negative marks
///   - any wrong option ticked                         → negative marks
enum Verdict { correct, partial, wrong, unattempted }

class MarkingScheme {
  const MarkingScheme({this.marksCorrect = 4, this.marksWrong = -1, this.partialMarking = false});
  final double marksCorrect;
  final double marksWrong;
  final bool partialMarking;
}

const neetScheme = MarkingScheme();

({Verdict verdict, double marks}) gradeResponse(Question q, Set<int> picked, [MarkingScheme s = neetScheme]) {
  if (picked.isEmpty) return (verdict: Verdict.unattempted, marks: 0);
  if (q.isCorrect(picked)) return (verdict: Verdict.correct, marks: s.marksCorrect);
  final anyWrong = picked.any((i) => !q.correct.contains(i));
  if (!anyWrong && s.partialMarking) {
    return (verdict: Verdict.partial, marks: picked.length.toDouble().clamp(0, s.marksCorrect));
  }
  return (verdict: Verdict.wrong, marks: s.marksWrong);
}

/// "B" or "A and C", as the website words the answer key.
String describeKey(Set<int> key) {
  final letters = (key.toList()..sort()).map((i) => optionLetters[i]).toList();
  if (letters.length <= 1) return letters.join();
  return '${letters.sublist(0, letters.length - 1).join(', ')} and ${letters.last}';
}
