import 'package:flutter/material.dart';

import '../data/models.dart';
import '../theme/colors.dart';
import 'qtext.dart';

enum OptionLook { idle, selected, correct, wrong, missed }

/// One answer option. In review modes it shows correct / wrong / missed.
class OptionTile extends StatelessWidget {
  const OptionTile({super.key, required this.index, required this.text, required this.look, this.multi = false, this.onTap});
  final int index;
  final String text;
  final OptionLook look;
  final bool multi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border, badgeBg, badgeFg) = switch (look) {
      OptionLook.idle => (Colors.white, BrandColors.line, BrandColors.cream200, BrandColors.brand800),
      OptionLook.selected => (BrandColors.brand50, BrandColors.brand700, BrandColors.brand700, Colors.white),
      OptionLook.correct => (BrandColors.correctBg, BrandColors.correct, BrandColors.correct, Colors.white),
      OptionLook.wrong => (BrandColors.wrongBg, BrandColors.wrong, BrandColors.wrong, Colors.white),
      OptionLook.missed => (Colors.white, BrandColors.correct, BrandColors.correctBg, BrandColors.correct),
    };
    final trailing = switch (look) {
      OptionLook.correct => const Icon(Icons.check_circle_rounded, color: BrandColors.correct, size: 20),
      OptionLook.wrong => const Icon(Icons.cancel_rounded, color: BrandColors.wrong, size: 20),
      OptionLook.missed => const Text('Correct', style: TextStyle(color: BrandColors.correct, fontWeight: FontWeight.w700, fontSize: 12)),
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: look == OptionLook.idle ? 1 : 1.6),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(multi ? 7 : 15),
                  ),
                  child: Text(optionLetters[index], style: TextStyle(fontWeight: FontWeight.w800, color: badgeFg, fontSize: 13.5)),
                ),
                const SizedBox(width: 12),
                Expanded(child: QText(text, style: const TextStyle(fontSize: 15, height: 1.4, color: BrandColors.ink))),
                if (trailing != null) ...[const SizedBox(width: 8), trailing],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

OptionLook reviewLook(Question q, Set<int> picked, int i) {
  final isKey = q.correct.contains(i);
  if (picked.contains(i)) return isKey ? OptionLook.correct : OptionLook.wrong;
  return isKey ? OptionLook.missed : OptionLook.idle;
}

class MultiHint extends StatelessWidget {
  const MultiHint({super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: BrandColors.warnBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: BrandColors.warnLine)),
        child: const Text('One or more options are correct. Tick all that apply.', style: TextStyle(fontSize: 12.5, color: BrandColors.warnText, fontWeight: FontWeight.w600)),
      );
}

class ExplanationBox extends StatelessWidget {
  const ExplanationBox({super.key, required this.text, this.correct, this.verdict, this.heading = 'Explanation'});
  final String? text;
  final bool? correct;
  /// Line above the explanation, e.g. "Correct! +4" or "Not quite. The answer is B."
  final String? verdict;
  final String heading;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: correct == null ? BrandColors.cream50 : (correct! ? BrandColors.correctBg : BrandColors.wrongBg),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: correct == null ? BrandColors.line : (correct! ? const Color(0xFFBFE3CB) : const Color(0xFFF5C6C6))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (correct != null)
              Padding(
                padding: EdgeInsets.only(bottom: text == null ? 0 : 8),
                child: Text(
                  verdict ?? (correct! ? 'Correct!' : 'Not quite.'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: correct! ? BrandColors.correct : BrandColors.wrong, fontSize: 14.5),
                ),
              ),
            if (text != null) ...[
              Text(heading, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: BrandColors.brand800)),
              const SizedBox(height: 4),
              QText(text!, style: const TextStyle(height: 1.5, fontSize: 14.5, color: BrandColors.ink)),
            ],
          ],
        ),
      );
}

/// Subject · chapter line above a question.
class QuestionMeta extends StatelessWidget {
  const QuestionMeta({super.key, required this.label, this.trailing});
  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, color: BrandColors.muted, fontWeight: FontWeight.w600))),
            ?trailing,
          ],
        ),
      );
}
