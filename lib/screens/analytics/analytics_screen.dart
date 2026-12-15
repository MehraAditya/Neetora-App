import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../theme/colors.dart';
import '../../util/format.dart';
import '../../widgets/adaptive.dart';
import '../../widgets/common.dart';
import '../../widgets/mock_row.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<Analytics>(
        load: (app) => app.repo.analytics(),
        builder: (context, a, reload) {
          final wide = context.isWide;
          final tiles = TileGrid(columns: wide ? 4 : 2, children: [
            StatTile(label: 'Tests taken', value: '${a.testsTaken}'),
            StatTile(label: 'Best score', value: a.testsTaken == 0 ? '—' : '${fmtMarks(a.bestScore)}/${fmtMarks(a.bestScoreMax)}'),
            StatTile(label: 'Overall accuracy', value: '${a.accuracy}%'),
            StatTile(label: 'Avg. time / question', value: '${a.avgSecondsPerQuestion}s'),
          ]);
          final trend = [
            const SectionTitle('Score trend'),
            AppCard(
              padding: const EdgeInsets.fromLTRB(8, 18, 18, 10),
              child: a.trend.length < 2
                  ? const Padding(padding: EdgeInsets.all(16), child: Text('Take a mock test to see your score trend.', style: TextStyle(color: BrandColors.muted)))
                  : SizedBox(height: wide ? 240 : 190, child: _TrendChart(points: a.trend)),
            ),
          ];
          final subjects = [
            const SectionTitle('Accuracy by subject'),
            AppCard(
              child: Column(children: [for (final s in Subject.values) _SubjectBar(subject: s, pct: a.subjectAccuracy[s] ?? 0)]),
            ),
          ];
          final weak = [
            const SectionTitle('Needs attention'),
            _ChapterList(chapters: a.weakest.take(5).toList(), caption: 'Lowest accuracy (at least 2 answers)', weak: true),
          ];
          final strong = [
            const SectionTitle('Strongest chapters'),
            _ChapterList(chapters: a.strongest.take(5).toList(), caption: 'Highest accuracy (at least 2 answers)', weak: false),
          ];
          const gap = SizedBox(height: 22);
          final body = [
            const PageHeading('Your analytics', subtitle: 'Built from every submitted test and practice answer.'),
            if (a.questionsSolved == 0)
              const EmptyState(title: 'Nothing to analyse yet', body: 'Take a mock test or practise a chapter and your progress will show up here.', icon: Icons.insights_outlined)
            else if (wide) ...[
              // iPad in landscape: the four tiles in one row, then pairs of sections side by side.
              tiles,
              gap,
              TwoColumns(leftFlex: 3, rightFlex: 2, left: trend, right: subjects),
              gap,
              TwoColumns(left: weak, right: strong),
            ] else ...[
              tiles,
              gap,
              ...trend,
              gap,
              ...subjects,
              gap,
              ...weak,
              gap,
              ...strong,
            ],
          ];
          return RefreshIndicator(
            color: BrandColors.brand700,
            onRefresh: reload,
            child: ListView(
              padding: wide ? const EdgeInsets.fromLTRB(24, 12, 24, 32) : const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: wide
                  ? [ReadableWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body))]
                  : body,
            ),
          );
        },
      );
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.points});
  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final spots = [for (final (i, p) in points.indexed) FlSpot(i.toDouble(), p.pct.toDouble())];
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 100,
        minX: -0.2,
        maxX: points.length - 0.8,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (_) => const FlLine(color: BrandColors.line, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              interval: 25,
              getTitlesWidget: (v, _) => Text('${v.toInt()}%', style: const TextStyle(fontSize: 10.5, color: BrandColors.muted)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 24,
              getTitlesWidget: (v, _) {
                final i = v.round();
                if (i < 0 || i >= points.length || (v - i).abs() > 0.01) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(fmtDate(points[i].date).replaceAll(RegExp(r' \d{4}$'), ''), style: const TextStyle(fontSize: 10.5, color: BrandColors.muted)),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => BrandColors.ink,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem('${points[s.x.toInt()].title}\n${s.y.toInt()}%', const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
            color: BrandColors.brand700,
            barWidth: 3,
            dotData: FlDotData(
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 4, color: Colors.white, strokeWidth: 2.5, strokeColor: BrandColors.brand700),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [BrandColors.brand700.withValues(alpha: 0.18), BrandColors.brand700.withValues(alpha: 0)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectBar extends StatelessWidget {
  const _SubjectBar({required this.subject, required this.pct});
  final Subject subject;
  final int pct;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            SizedBox(width: 82, child: Text(subject.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: pct / 100, minHeight: 10, backgroundColor: BrandColors.brand50, color: BrandColors.brand600),
              ),
            ),
            SizedBox(width: 46, child: Text('$pct%', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5))),
          ],
        ),
      );
}

class _ChapterList extends StatelessWidget {
  const _ChapterList({required this.chapters, required this.caption, required this.weak});
  final List<Chapter> chapters;
  final String caption;
  final bool weak;

  @override
  Widget build(BuildContext context) {
    if (chapters.isEmpty) return const EmptyState(title: 'Not enough data yet', body: 'Answer at least two questions in a chapter to see it here.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(bottom: 8, left: 2), child: Text(caption, style: const TextStyle(fontSize: 12.5, color: BrandColors.muted))),
        DividedCard(children: [
          for (final c in chapters)
            InkWell(
              onTap: () => context.push('/chapter/${c.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          Text('${c.subject.label} · ${c.correct}/${c.attempted} correct', style: const TextStyle(fontSize: 12, color: BrandColors.muted)),
                        ],
                      ),
                    ),
                    Text('${c.accuracy}%', style: TextStyle(fontWeight: FontWeight.w800, color: weak ? BrandColors.wrong : BrandColors.correct)),
                  ],
                ),
              ),
            ),
        ]),
      ],
    );
  }
}
