import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'data/mock_repository.dart';
import 'router.dart';
import 'state/app_state.dart';
import 'theme/colors.dart';
import 'theme/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  // Swap MockRepository for the HTTP implementation once the API is live.
  final app = AppState(MockRepository())..init();
  runApp(BydPrepApp(state: app));
}

class BydPrepApp extends StatefulWidget {
  const BydPrepApp({super.key, required this.state});
  final AppState state;

  @override
  State<BydPrepApp> createState() => _BydPrepAppState();
}

class _BydPrepAppState extends State<BydPrepApp> {
  late final _router = buildRouter(widget.state);

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: widget.state,
        child: MaterialApp.router(
          title: 'BYD Prep',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          color: BrandColors.brand700,
          routerConfig: _router,
        ),
      );
}
