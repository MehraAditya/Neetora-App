import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'data/mock_repository.dart';
import 'platform/exam_focus.dart';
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

  // If the app was closed during a mock, put the phone's own Do Not Disturb setting back.
  ExamFocus.stop();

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

class _BydPrepAppState extends State<BydPrepApp> with WidgetsBindingObserver {
  late final _router = buildRouter(widget.state);
  Timer? _sync;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Finished mocks are sent whenever the phone is online; nothing is shown about it.
    widget.state.exams.syncPending();
    _sync = Timer.periodic(const Duration(seconds: 15), (_) => widget.state.exams.syncPending());
  }

  @override
  void dispose() {
    _sync?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.state.exams.syncPending();
  }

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
