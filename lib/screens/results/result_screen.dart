import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import 'scorecard.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.attemptId});
  final String attemptId;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Result'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: Loader<AttemptResult>(
          load: (app) => app.repo.result(attemptId),
          builder: (context, r, _) => ListView(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + navBarInset(context)),
            children: [
              Text(r.title, style: serif(size: 26, height: 1.15)),
              const SizedBox(height: 4),
              Text(
                '${fmtDate(r.date)} · ${r.ranked ? 'Ranked attempt' : 'Practice attempt (not ranked)'}',
                style: const TextStyle(color: BrandColors.muted, fontSize: 13.5),
              ),
              const SizedBox(height: 16),
              _ScoreHero(r: r),
              const SizedBox(height: 14),
              TileGrid(children: [
                StatTile(label: 'Correct', value: '${r.correct}', hint: '+${fmtMarks(r.correct * 4.0)} marks'),
                StatTile(label: 'Incorrect', value: '${r.incorrect}', hint: r.incorrect == 0 ? 'No negative marks' : 'Negative marks −${fmtMarks(r.negativeMarks)}'),
                if (r.partial > 0) StatTile(label: 'Partly correct', value: '${r.partial}'),
                StatTile(label: 'Unattempted', value: '${r.unattempted}'),
                StatTile(label: 'Accuracy', value: '${r.accuracy}%'),
                StatTile(label: 'Time taken', value: fmtDuration(r.timeTakenSeconds)),
                StatTile(
                  label: 'Avg. time / question',
                  value: r.attempted == 0 ? '—' : fmtDuration(r.timeTakenSeconds ~/ r.attempted),
                ),
              ]),
              const SizedBox(height: 24),
              const SectionTitle('Section-wise score'),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < r.sections.length; i++) ...[
                      if (i > 0) const Divider(),
                      _SectionRow(s: r.sections[i]),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: () => context.push('/result/${r.id}/solutions'),
                icon: const Icon(Icons.menu_book_outlined, size: 20),
                label: const Text('View solutions'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => shareScorecard(context, r),
                icon: const Icon(Icons.ios_share_rounded, size: 19),
                label: const Text('Share scorecard'),
              ),
            ],
          ),
        ),
      );
}

class _ScoreHero extends StatelessWidget {
  const _ScoreHero({required this.r});
  final AttemptResult r;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(color: BrandColors.brand200, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.4);
    const value = TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [BrandColors.brand800, BrandColors.wine], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('SCORE', style: label),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(fmtMarks(r.score), style: serif(size: 52, color: Colors.white, weight: FontWeight.w600, height: 1)),
              Text(' / ${fmtMarks(r.maxScore)}', style: const TextStyle(color: BrandColors.brand200, fontSize: 18, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${r.pct}%', style: value),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: r.pct / 100, minHeight: 6, backgroundColor: Colors.white.withValues(alpha: 0.15), color: Colors.white),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.ranked ? 'RANK' : 'WOULD RANK', style: label),
                  const SizedBox(height: 2),
                  Text(r.rank == null ? '—' : '#${fmtInt(r.rank!)}', style: value),
                  if (r.candidates != null) Text('of ${fmtInt(r.candidates!)}', style: const TextStyle(color: BrandColors.brand200, fontSize: 12)),
                ]),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('PERCENTILE', style: label),
                  const SizedBox(height: 2),
                  Text(r.percentile == null ? '—' : r.percentile!.toStringAsFixed(2), style: value),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.s});
  final SectionScore s;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(s.subject.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                Text(fmtMarks(s.score), style: const TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand900, fontSize: 15)),
                Text(' / ${fmtMarks(s.maxScore)}', style: const TextStyle(color: BrandColors.muted, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: s.accuracy / 100,
                minHeight: 6,
                backgroundColor: BrandColors.brand50,
                color: s.accuracy >= 70 ? BrandColors.correct : (s.accuracy >= 40 ? BrandColors.gold : BrandColors.wrong),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${s.correct} correct${s.partial > 0 ? ' · ${s.partial} partly' : ''} · ${s.incorrect} incorrect · ${s.total - s.attempted} unattempted · ${s.accuracy}% accuracy',
              style: const TextStyle(fontSize: 12, color: BrandColors.muted),
            ),
          ],
        ),
      );
}
