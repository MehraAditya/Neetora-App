import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models.dart';
import '../../state/app_state.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../util/format.dart';
import '../../widgets/common.dart';
import '../../widgets/logo.dart';

/// Shows the scorecard image and shares it as Neetora-scorecard.png, like the
/// website's /results/[id]/scorecard.
Future<void> shareScorecard(BuildContext context, AttemptResult r) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _ScorecardSheet(result: r),
    );

class _ScorecardSheet extends StatefulWidget {
  const _ScorecardSheet({required this.result});
  final AttemptResult result;

  @override
  State<_ScorecardSheet> createState() => _ScorecardSheetState();
}

class _ScorecardSheetState extends State<_ScorecardSheet> {
  final _key = GlobalKey();
  bool busy = false;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final title = widget.result.title;
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png!.buffer.asUint8List(), name: 'Neetora-scorecard.png', mimeType: 'image/png')],
        fileNameOverrides: const ['Neetora-scorecard.png'],
        text: 'My result in $title on Neetora',
        subject: 'My result: $title',
      ));
    } catch (_) {
      if (mounted) showToast(context, 'Couldn’t share. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = context.read<AppState>().user?.name ?? '';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share scorecard', style: serif(size: 22)),
            const SizedBox(height: 12),
            RepaintBoundary(key: _key, child: _Scorecard(r: widget.result, name: name)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : _share,
              icon: const Icon(Icons.ios_share_rounded, size: 19),
              label: Text(busy ? 'Preparing…' : 'Share'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Scorecard extends StatelessWidget {
  const _Scorecard({required this.r, required this.name});
  final AttemptResult r;
  final String name;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(color: BrandColors.brand200, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8);
    const big = TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800);
    Widget stat(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: small),
            const SizedBox(height: 2),
            Text(value, style: big),
          ]),
        );
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(colors: [BrandColors.brand800, BrandColors.wine], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Logo(size: 30, inverse: true),
            const Spacer(),
            Text(name, style: const TextStyle(color: BrandColors.brand200, fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: serif(size: 22, color: Colors.white, height: 1.15)),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(fmtMarks(r.score), style: serif(size: 60, color: Colors.white, weight: FontWeight.w600, height: 1)),
              Text(' / ${fmtMarks(r.maxScore)}', style: const TextStyle(color: BrandColors.brand200, fontSize: 20, fontWeight: FontWeight.w700)),
            ]),
            const Spacer(),
            Row(children: [
              stat(r.ranked ? 'RANK' : 'WOULD RANK', r.rank == null ? '—' : '#${fmtInt(r.rank!)}'),
              stat('PERCENTILE', r.percentile == null ? '—' : r.percentile!.toStringAsFixed(2)),
              stat('ACCURACY', '${r.accuracy}%'),
            ]),
            const SizedBox(height: 14),
            Text('NEET UG mock test · ${fmtDate(r.date)}', style: const TextStyle(color: BrandColors.brand300, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}
