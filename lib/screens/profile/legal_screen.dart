import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../config.dart';
import '../../theme/colors.dart';
import '../../theme/theme.dart';
import '../../widgets/common.dart';

// Terms of Use and Privacy Policy, shown inside the app.
// The wording is read from the website's own page each time, so the app and the website can
// never disagree. Only the document itself (headings, paragraphs, lists) is shown.

class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key, required this.doc});
  final String doc;

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  late Future<List<_Block>> _blocks = _load();

  bool get _privacy => widget.doc == 'privacy';
  String get _title => _privacy ? 'Privacy Policy' : 'Terms of Use';

  Future<List<_Block>> _load() async {
    final res = await http.get(Uri.parse('$apiBaseUrl/${_privacy ? 'privacy' : 'terms'}')).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw Exception('status ${res.statusCode}');
    final blocks = _parse(res.body);
    if (blocks.isEmpty) throw Exception('empty');
    return blocks;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_title)),
        body: FutureBuilder<List<_Block>>(
          future: _blocks,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const EmptyState(icon: Icons.wifi_off_rounded, title: 'Couldn’t load this page', body: 'Check your internet connection and try again.'),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: () => setState(() => _blocks = _load()), child: const Text('Try again')),
                  ],
                ),
              );
            }
            final blocks = snap.data!;
            return SelectionArea(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 28 + navBarInset(context)),
                itemCount: blocks.length,
                itemBuilder: (context, i) => _BlockView(blocks[i]),
              ),
            );
          },
        ),
      );
}

// ---- Parsing ---------------------------------------------------------------------------------

enum _Kind { h1, h2, h3, p, li }

class _Block {
  _Block(this.kind, this.spans);
  final _Kind kind;
  final List<_Span> spans;
}

class _Span {
  _Span(this.text, {this.bold = false, this.href});
  final String text;
  final bool bold;
  final String? href;
}

final _articleRe = RegExp(r'<article[^>]*>(.*?)</article>', dotAll: true);
final _blockRe = RegExp(r'<(h1|h2|h3|p|li)(?:\s[^>]*)?>(.*?)</\1>', dotAll: true);
final _inlineRe = RegExp(r'<(/?)(strong|b|a)((?:\s[^>]*)?)>|<[^>]+>');
final _hrefRe = RegExp(r'href="([^"]*)"');

String _decode(String s) => s
    .replaceAll('&#x27;', '’')
    .replaceAll('&#39;', '’')
    .replaceAll('&quot;', '"')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&');

List<_Block> _parse(String html) {
  final article = _articleRe.firstMatch(html)?.group(1);
  if (article == null) return [];
  final clean = article.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  final out = <_Block>[];
  for (final m in _blockRe.allMatches(clean)) {
    final kind = _Kind.values.byName(m.group(1)!);
    final spans = <_Span>[];
    var bold = false;
    String? href;
    var last = 0;
    final inner = m.group(2)!;
    void add(String raw) {
      final text = _decode(raw).replaceAll(RegExp(r'\s+'), ' ');
      if (text.isNotEmpty) spans.add(_Span(text, bold: bold, href: href));
    }

    for (final t in _inlineRe.allMatches(inner)) {
      add(inner.substring(last, t.start));
      last = t.end;
      final tag = t.group(2);
      final closing = t.group(1) == '/';
      if (tag == 'strong' || tag == 'b') bold = !closing;
      if (tag == 'a') href = closing ? null : _hrefRe.firstMatch(t.group(3) ?? '')?.group(1);
    }
    add(inner.substring(last));
    if (spans.isNotEmpty) out.add(_Block(kind, spans));
  }
  return out;
}

// ---- Drawing ---------------------------------------------------------------------------------

class _BlockView extends StatelessWidget {
  const _BlockView(this.block);
  final _Block block;

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(fontSize: 14.5, height: 1.6, color: BrandColors.ink);
    final (style, top) = switch (block.kind) {
      _Kind.h1 => (serif(size: 28, height: 1.2), 8.0),
      _Kind.h2 => (serif(size: 20, height: 1.25), 24.0),
      _Kind.h3 => (body.copyWith(fontWeight: FontWeight.w700, fontSize: 15), 16.0),
      _Kind.p => (body, 10.0),
      _Kind.li => (body, 6.0),
    };
    final text = Text.rich(
      TextSpan(
        style: style,
        children: [
          for (final s in block.spans)
            TextSpan(
              text: s.text,
              style: TextStyle(
                fontWeight: s.bold ? FontWeight.w700 : null,
                color: _inApp(s.href) != null ? BrandColors.brand700 : null,
                decoration: _inApp(s.href) != null ? TextDecoration.underline : null,
              ),
              // The other policy opens inside the app; email and other links stay as plain text.
              recognizer: _inApp(s.href) != null ? (TapGestureRecognizer()..onTap = () => context.push(_inApp(s.href)!)) : null,
            ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: block.kind == _Kind.li
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(padding: EdgeInsets.only(left: 4, right: 10), child: Text('•', style: body)),
                Expanded(child: text),
              ],
            )
          : text,
    );
  }
}

String? _inApp(String? href) => switch (href) {
      '/terms' => '/legal/terms',
      '/privacy' => '/legal/privacy',
      _ => null,
    };
