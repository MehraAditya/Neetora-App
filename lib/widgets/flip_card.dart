import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'common.dart';

/// A card with a front and a back. When [showBack] changes, the card turns over: it rotates
/// until it is edge-on, the other side takes its place, and it finishes the turn. Going back to
/// the front it turns the other way. [footer] stays at the bottom of the card on both sides.
///
/// The side being turned away from stays exactly as it was when the turn began, so nothing on
/// it moves or changes colour while it leaves.
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.showBack,
    required this.front,
    required this.back,
    this.footer,
    this.padding = const EdgeInsets.all(16),
  });

  final bool showBack;
  final Widget front;
  final Widget back;
  final Widget? footer;
  final EdgeInsetsGeometry padding;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard> with SingleTickerProviderStateMixin {
  static const _turnTime = Duration(milliseconds: 460);
  static const _settleTime = Duration(milliseconds: 240);

  /// How strongly the near edge of the card grows as it turns.
  static const _perspective = 0.0006;

  /// Space left above the card when it is brought back on screen.
  static const _gapAbove = 12.0;

  /// 0 with the front up, 1 with the back up.
  late final AnimationController _turn;
  late bool _backUp = widget.showBack;

  /// The side being turned away from, as it looked when the turn began.
  Widget? _leaving;

  @override
  void initState() {
    super.initState();
    _turn = AnimationController(vsync: this, duration: _turnTime, value: widget.showBack ? 1 : 0)
      ..addListener(_onTick)
      ..addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(FlipCard old) {
    super.didUpdateWidget(old);
    if (widget.showBack == old.showBack) return;
    final end = widget.showBack ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      // The phone is set to remove animations: change sides at once.
      _leaving = null;
      _backUp = widget.showBack;
      _turn.value = end;
      _keepTopOnScreenAfterThisFrame();
    } else {
      _leaving = _backUp ? old.back : old.front;
      _turn.animateTo(end);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _onTick() {
    final backUp = _turn.value >= 0.5;
    if (backUp == _backUp) return;
    // Edge-on: the other side takes over.
    setState(() {
      _backUp = backUp;
      _leaving = null;
    });
    _keepTopOnScreenAfterThisFrame();
  }

  void _onStatus(AnimationStatus status) {
    // A turn that was called back before the card was edge-on never changes sides.
    if (!status.isAnimating && _leaving != null) setState(() => _leaving = null);
  }

  void _keepTopOnScreenAfterThisFrame() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _keepTopOnScreen();
  });

  /// A long side is often scrolled part of the way off the top of the screen when the card is
  /// turned. This brings the top of the card back, so the other side is read from its start.
  void _keepTopOnScreen() {
    final box = context.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(box);
    final position = Scrollable.maybeOf(context)?.position;
    if (box == null || viewport == null || position == null) return;
    final top = viewport.getOffsetToReveal(box, 0).offset - _gapAbove;
    final target = top.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (position.pixels <= target) return; // the top is already on screen
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(target);
    } else {
      position.animateTo(target, duration: _settleTime, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = RepaintBoundary(
      child: AppCard(
        padding: widget.padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The two sides are rarely the same height: the card eases to the new one.
            AnimatedSize(
              duration: _settleTime,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: KeyedSubtree(key: ValueKey(_backUp), child: _leaving ?? (_backUp ? widget.back : widget.front)),
            ),
            ?widget.footer,
          ],
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _turn,
      child: card,
      builder: (context, child) {
        final turned = Curves.easeInOut.transform(_turn.value);
        // The front turns from 0° to 90°; the back arrives from -90° to 0°, so it is never mirrored.
        final angle = (_turn.value < 0.5 ? turned : turned - 1) * math.pi;
        final matrix = Matrix4.identity();
        // At rest the card is drawn flat, with no transform at all, so its text stays as sharp
        // as the rest of the page.
        if (angle != 0) {
          matrix
            ..setEntry(3, 2, _perspective)
            ..rotateY(angle);
        }
        return IgnorePointer(
          ignoring: _turn.isAnimating,
          child: Transform(alignment: Alignment.center, transform: matrix, child: child),
        );
      },
    );
  }
}
