import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';

/// Height of the phone's navigation bar (gesture pill or 3 buttons). The app draws edge to
/// edge, so anything at the very bottom of a page or sheet adds this to stay clear of it.
double navBarInset(BuildContext context) => MediaQuery.paddingOf(context).bottom;

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.borderColor = BrandColors.line, this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: borderColor));
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Bold section heading with an optional trailing link.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing, this.onTrailing});
  final String title;
  final String? trailing;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
            if (trailing != null)
              GestureDetector(
                onTap: onTrailing,
                child: Text('$trailing →', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: BrandColors.brand700)),
              ),
          ],
        ),
      );
}

/// Serif page heading used at the top of each tab.
class PageHeading extends StatelessWidget {
  const PageHeading(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: serif(size: 28)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: const TextStyle(color: BrandColors.muted, fontSize: 14, height: 1.4)),
            ],
          ],
        ),
      );
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.hint});
  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: BrandColors.muted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: BrandColors.brand900, height: 1.15)),
            if (hint != null) ...[
              const SizedBox(height: 3),
              Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: BrandColors.muted)),
            ],
          ],
        ),
      );
}

/// Two-column grid of equal-height tiles.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children, this.columns = 2, this.gap = 10});
  final List<Widget> children;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = <Widget>[];
      for (var j = 0; j < columns; j++) {
        if (j > 0) cells.add(SizedBox(width: gap));
        cells.add(Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()));
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells)));
    }
    return Column(children: rows);
  }
}

enum Tone { brand, red, green, amber, grey }

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.tone = Tone.brand, this.icon});
  final String text;
  final Tone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.brand => (BrandColors.brand100, BrandColors.brand800),
      Tone.red => (const Color(0xFFFDE8E8), const Color(0xFFB42318)),
      Tone.green => (const Color(0xFFE3F4E8), const Color(0xFF166534)),
      Tone.amber => (const Color(0xFFFFF1D6), const Color(0xFF8A5300)),
      Tone.grey => (const Color(0xFFEFEDEA), BrandColors.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.body, this.icon = Icons.inbox_outlined});
  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        decoration: BoxDecoration(
          color: BrandColors.cream50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: BrandColors.line),
        ),
        child: Column(
          children: [
            Icon(icon, color: BrandColors.brand300, size: 28),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 4),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(color: BrandColors.muted, fontSize: 13.5, height: 1.4)),
          ],
        ),
      );
}

/// Loads data from the repository and reloads whenever [AppState.dataChanged]
/// fires. Shows a skeleton while loading and a retry on failure.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, this.skeleton});
  final Future<T> Function(AppState app) load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final Widget? skeleton;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  Future<T>? _future;
  T? _last;
  int _revision = -1;

  void _start(AppState app) {
    _revision = app.revision;
    _future = widget.load(app).then((v) => _last = v);
  }

  Future<void> _reload() async {
    final app = context.read<AppState>();
    setState(() => _start(app));
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (_future == null || app.revision != _revision) _start(app);
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return _ErrorView(onRetry: _reload);
        final data = snap.data ?? _last; // keep old content on screen while refreshing
        if (data == null) return widget.skeleton ?? const SkeletonList();
        return widget.builder(context, data, _reload);
      },
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 36, color: BrandColors.brand300),
              const SizedBox(height: 12),
              const Text('Couldn’t load this page', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 4),
              const Text('Check your connection and try again.', style: TextStyle(color: BrandColors.muted)),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      );
}

/// Pulsing placeholder blocks shown while a page loads.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.blocks = const [64, 140, 90, 90, 160]});
  final List<double> blocks;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            for (final h in widget.blocks)
              Container(
                height: h,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: BrandColors.brand50, borderRadius: BorderRadius.circular(16)),
              ),
          ],
        ),
      );
}

/// "Opens in 2d 4h" style countdown that ticks every second.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.target, this.prefix = '', this.style, this.onDone});
  final DateTime target;
  final String prefix;
  final TextStyle? style;
  final VoidCallback? onDone;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!widget.target.isAfter(DateTime.now())) {
        _t?.cancel();
        widget.onDone?.call();
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.target.difference(DateTime.now());
    final text = d.isNegative ? 'now' : formatCountdown(d);
    return Text(widget.prefix.isEmpty ? text : '${widget.prefix} $text', style: widget.style);
  }
}

String formatCountdown(Duration d) {
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m ${(d.inSeconds % 60).toString().padLeft(2, '0')}s';
}

/// Rounded avatar with the user's initial.
class InitialAvatar extends StatelessWidget {
  const InitialAvatar(this.initial, {super.key, this.size = 34});
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: BrandColors.brand100, shape: BoxShape.circle),
        child: Text(initial, style: TextStyle(fontWeight: FontWeight.w800, color: BrandColors.brand800, fontSize: size * 0.42)),
      );
}

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Branded confirm dialog. Returns true when the user confirms.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  String cancel = 'Cancel',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: serif(size: 22)),
      content: Text(body, style: const TextStyle(height: 1.45, color: BrandColors.ink)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: BrandColors.wrong) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}
