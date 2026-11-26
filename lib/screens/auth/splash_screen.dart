import 'package:flutter/material.dart';

import '../../theme/colors.dart';
import '../../widgets/logo.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: BrandColors.cream200,
        body: Center(child: Logo(size: 56)),
      );
}
