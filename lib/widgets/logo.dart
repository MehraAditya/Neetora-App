import 'package:flutter/material.dart';

/// The Neetora mark (graduation cap over the N), without the wordmark.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset('assets/brand/mark.png', height: size, filterQuality: FilterQuality.medium);
}

/// The Neetora lockup (mark + wordmark). [size] is its height; [inverse] is the
/// white version for dark backgrounds.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 34, this.inverse = false});
  final double size;
  final bool inverse;

  @override
  Widget build(BuildContext context) => Image.asset(
        inverse ? 'assets/brand/logo_white.png' : 'assets/brand/logo.png',
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Neetora',
      );
}
