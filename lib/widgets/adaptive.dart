import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Window width from which screens switch to their wide (side-by-side) layout. An iPad in
/// landscape is wider than this; a phone, or an iPad in portrait or Split View, is not.
const double kWideLayoutWidth = 840;

/// A screen whose shorter side is at least this (in logical pixels) is a tablet.
const double kTabletShortestSide = 600;

extension AdaptiveLayout on BuildContext {
  /// True when there is room for two columns.
  bool get isWide => MediaQuery.sizeOf(this).width >= kWideLayoutWidth;
}

/// Phones stay upright; tablets (iPad) may turn to any side.
List<DeviceOrientation> allowedOrientations(Size screen) =>
    screen.shortestSide >= kTabletShortestSide ? DeviceOrientation.values : const [DeviceOrientation.portraitUp];

/// The size of the whole screen in logical pixels, before the first frame. Empty if the
/// platform hasn't reported it.
Size screenSize(PlatformDispatcher dispatcher) {
  final display = dispatcher.displays.firstOrNull;
  if (display != null && !display.size.isEmpty) return display.size / display.devicePixelRatio;
  final view = dispatcher.implicitView;
  if (view != null && !view.physicalSize.isEmpty) return view.physicalSize / view.devicePixelRatio;
  return Size.zero;
}

/// Keeps content to a readable width and centres it on wide screens.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child, this.maxWidth = 1100});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// Two columns side by side, each sized to its content, aligned at the top.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.left, required this.right, this.gap = 24, this.leftFlex = 1, this.rightFlex = 1});
  final List<Widget> left;
  final List<Widget> right;
  final double gap;
  final int leftFlex;
  final int rightFlex;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: leftFlex, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
          SizedBox(width: gap),
          Expanded(flex: rightFlex, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
        ],
      );
}
