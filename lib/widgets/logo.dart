import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/colors.dart';

// Current BYD Education shield (same artwork as the website). Swap this
// string, the launcher icons and the splash when the official logo arrives.
String _shieldSvg(String shield, String mark) => '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 52">
  <path d="M24 1.5 45 7.6v17.9c0 12.2-8.6 20.6-21 25-12.4-4.4-21-12.8-21-25V7.6L24 1.5Z" fill="$shield"/>
  <path d="M24 5.2 41.6 10.3v15.2c0 10-6.9 17.1-17.6 21.1C13.3 42.6 6.4 35.5 6.4 25.5V10.3L24 5.2Z" fill="none" stroke="$mark" stroke-opacity="0.35" stroke-width="0.9"/>
  <g fill="none" stroke="$mark" stroke-linecap="round" stroke-linejoin="round">
    <path d="M24 13.5v27" stroke-width="1.9"/>
    <path d="M24 21.5c6.5 1.3 6.5 6.2 0 7.5s-6.5 6.2 0 7.5" stroke-width="1.7"/>
    <path d="M24 21.5c-6.5 1.3-6.5 6.2 0 7.5s6.5 6.2 0 7.5" stroke-width="1.7"/>
  </g>
  <g fill="$mark">
    <circle cx="24" cy="12" r="2.3"/>
    <path d="M22.6 16.6c-3.4-3.2-8.2-4.3-12.8-3.3 1.3 1.5 2.8 2.7 4.6 3.5-1.2.1-2.3.5-3.2 1.2 3.7 1.7 7.9 1.7 11.4.3Z"/>
    <path d="M25.4 16.6c3.4-3.2 8.2-4.3 12.8-3.3-1.3 1.5-2.8 2.7-4.6 3.5 1.2.1 2.3.5 3.2 1.2-3.7 1.7-7.9 1.7-11.4.3Z"/>
  </g>
</svg>''';

class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 40, this.inverse = false});
  final double size;
  final bool inverse;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        inverse ? _shieldSvg('#ffffff', '#47091a') : _shieldSvg('#47091a', '#ffffff'),
        height: size,
        width: size * 48 / 52,
      );
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 34, this.inverse = false});
  final double size;
  final bool inverse;

  @override
  Widget build(BuildContext context) {
    final color = inverse ? Colors.white : BrandColors.brand800;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LogoMark(size: size, inverse: inverse),
        SizedBox(width: size * 0.26),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('BYD', style: GoogleFonts.figtree(fontSize: size * 0.56, fontWeight: FontWeight.w800, color: color, height: 1, letterSpacing: -0.5)),
            SizedBox(height: size * 0.06),
            Text('EDUCATION', style: GoogleFonts.figtree(fontSize: size * 0.24, fontWeight: FontWeight.w600, color: color, height: 1, letterSpacing: 2.2)),
          ],
        ),
      ],
    );
  }
}
