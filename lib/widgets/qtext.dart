import 'package:flutter/material.dart';

import '../config.dart';
import '../exam/figures.dart';
import '../theme/colors.dart';
import 'photo_viewer.dart';

// Renders question, option and explanation text with the same small set of
// formatting the website allows (neetora-web/src/lib/rich-text.tsx):
//   H<sub>2</sub>O, x<sup>2</sup>, <b>/<strong>, <i>/<em>, <u>, <br>,
//   Match List <table>s, and [image:<id>] figures.
// Anything else shows as plain text, as on the website.

final _tableRe = RegExp(r'<table>(.*?)</table>', caseSensitive: false, dotAll: true);
final _imageRe = RegExp(r'\[image:([a-z0-9]{10,40})\]');
final _tokenRe = RegExp(r'(</?(?:sub|sup|b|i|u|strong|em)>|<br\s*/?>|\n)', caseSensitive: false);
final _rowRe = RegExp(r'<tr>(.*?)</tr>', caseSensitive: false, dotAll: true);
final _cellRe = RegExp(r'<(th|td)>(.*?)</(?:th|td)>', caseSensitive: false, dotAll: true);

/// Text with the formatting tags removed, for one-line previews.
String plainText(String s) => s
    .replaceAll(_tableRe, ' [table] ')
    .replaceAll(_imageRe, ' [figure] ')
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'</?(?:sub|sup|b|i|u|strong|em|thead|tbody)>', caseSensitive: false), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class QText extends StatelessWidget {
  const QText(this.text, {super.key, this.style, this.imageUrl});
  final String text;
  final TextStyle? style;

  /// A separate figure for the question (Question.imageUrl), shown below the text.
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final blocks = <Widget>[];

    void addInline(String chunk) {
      // Figures split the inline text into blocks.
      var last = 0;
      for (final m in _imageRe.allMatches(chunk)) {
        _addText(blocks, chunk.substring(last, m.start), base);
        blocks.add(_Figure(url: imageUrlFor(m.group(1)!)));
        last = m.end;
      }
      _addText(blocks, chunk.substring(last), base);
    }

    var last = 0;
    for (final m in _tableRe.allMatches(text)) {
      addInline(text.substring(last, m.start));
      blocks.add(_MatchTable(html: m.group(1)!, style: base));
      last = m.end;
    }
    addInline(text.substring(last));
    if (imageUrl != null) blocks.add(_Figure(url: imageUrl));

    if (blocks.length == 1) return blocks.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (var i = 0; i < blocks.length; i++) ...[if (i > 0) const SizedBox(height: 10), blocks[i]]],
    );
  }

  static void _addText(List<Widget> out, String chunk, TextStyle base) {
    final trimmed = chunk.replaceAll(RegExp(r'^(\s|<br\s*/?>)+|(\s|<br\s*/?>)+$', caseSensitive: false), '');
    if (trimmed.isEmpty) return;
    out.add(Text.rich(TextSpan(children: inlineSpans(trimmed, base)), style: base));
  }
}

/// Inline formatting → spans. Sub/superscripts are drawn smaller and shifted,
/// because the app fonts have no true sub/superscript glyphs.
List<InlineSpan> inlineSpans(String s, TextStyle base) {
  final spans = <InlineSpan>[];
  var bold = 0, italic = 0, underline = 0, sub = 0, sup = 0;

  TextStyle current() => base.copyWith(
        fontWeight: bold > 0 ? FontWeight.w700 : null,
        fontStyle: italic > 0 ? FontStyle.italic : null,
        decoration: underline > 0 ? TextDecoration.underline : null,
      );

  void emit(String t) {
    if (t.isEmpty) return;
    t = t.replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&amp;', '&');
    if (sub > 0 || sup > 0) {
      final size = (base.fontSize ?? 15) * 0.72;
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform.translate(
          offset: Offset(0, sup > 0 ? -size * 0.55 : size * 0.3),
          child: Text(t, style: current().copyWith(fontSize: size, height: 1)),
        ),
      ));
    } else {
      spans.add(TextSpan(text: t, style: current()));
    }
  }

  var last = 0;
  for (final m in _tokenRe.allMatches(s)) {
    emit(s.substring(last, m.start));
    last = m.end;
    final tag = m.group(0)!.toLowerCase();
    if (tag == '\n' || tag.startsWith('<br')) {
      spans.add(const TextSpan(text: '\n'));
      continue;
    }
    final closing = tag.startsWith('</');
    final name = tag.replaceAll(RegExp(r'[</>]'), '');
    final d = closing ? -1 : 1;
    switch (name) {
      case 'b' || 'strong':
        bold = (bold + d).clamp(0, 9);
      case 'i' || 'em':
        italic = (italic + d).clamp(0, 9);
      case 'u':
        underline = (underline + d).clamp(0, 9);
      case 'sub':
        sub = (sub + d).clamp(0, 9);
      case 'sup':
        sup = (sup + d).clamp(0, 9);
    }
  }
  emit(s.substring(last));
  return spans;
}

class _MatchTable extends StatelessWidget {
  const _MatchTable({required this.html, required this.style});
  final String html;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final r in _rowRe.allMatches(html))
        [for (final c in _cellRe.allMatches(r.group(1)!)) (header: c.group(1)!.toLowerCase() == 'th', text: c.group(2)!.trim())],
    ].where((r) => r.isNotEmpty).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    final cols = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    final cellStyle = style.copyWith(fontSize: (style.fontSize ?? 15) - 0.5, height: 1.4);

    Widget cell(({bool header, String text}) c) => Text.rich(
          TextSpan(children: inlineSpans(c.text, c.header ? cellStyle.copyWith(fontWeight: FontWeight.w700) : cellStyle)),
        );

    Table table({required bool fit}) => Table(
          defaultColumnWidth: fit ? const FlexColumnWidth() : const IntrinsicColumnWidth(),
          border: TableBorder.all(color: BrandColors.line, borderRadius: BorderRadius.circular(8)),
          children: [
            for (final r in rows)
              TableRow(
                decoration: BoxDecoration(color: r.any((c) => c.header) ? BrandColors.brand50 : Colors.white),
                children: [
                  for (var i = 0; i < cols; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: i < r.length
                          ? (fit ? cell(r[i]) : ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: cell(r[i])))
                          : const SizedBox(),
                    ),
                ],
              ),
          ],
        );

    // Up to three columns (List I / List II) wrap to the screen width; wider
    // tables scroll sideways, as on the website.
    if (cols <= 3) return table(fit: true);
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: table(fit: false));
  }
}

/// A question figure. Tap to open full screen with pinch-to-zoom.
class _Figure extends StatelessWidget {
  const _Figure({required this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url == null) {
      // No server address yet: keep the space so layouts look right.
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: BrandColors.cream50, borderRadius: BorderRadius.circular(10), border: Border.all(color: BrandColors.line)),
        child: const Text('Figure', style: TextStyle(color: BrandColors.muted)),
      );
    }
    final local = Figures.forUrl(url);
    const failed = SizedBox(height: 60, child: Center(child: Text('Couldn’t load the figure.', style: TextStyle(color: BrandColors.muted))));
    return GestureDetector(
      onTap: () => openPhotoViewer(context, [PhotoSource(url: url, bytes: local)], label: 'Question figure'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 260),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: local != null
              ? Image.memory(local, fit: BoxFit.contain, semanticLabel: 'Question figure', errorBuilder: (_, _, _) => failed)
              : Image.network(url!, fit: BoxFit.contain, semanticLabel: 'Question figure', errorBuilder: (_, _, _) => failed),
        ),
      ),
    );
  }
}
