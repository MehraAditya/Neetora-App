import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'data/api_repository.dart';
import 'data/secure_session_store.dart';
import 'platform/exam_focus.dart';
import 'router.dart';
import 'state/app_state.dart';
import 'theme/colors.dart';
import 'theme/theme.dart';
import 'widgets/adaptive.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Phones stay upright even with auto-rotate on; iPads (and other tablets) turn freely and the
  // key screens switch to a wide layout in landscape.
  SystemChrome.setPreferredOrientations(allowedOrientations(screenSize(WidgetsBinding.instance.platformDispatcher)));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  // If the app was closed during a mock, put the phone's own Do Not Disturb setting back.
  ExamFocus.stop();

  final app = AppState(ApiRepository(store: const SecureSessionStore()))..init();
  runApp(NeetoraApp(state: app));
}

class NeetoraApp extends StatefulWidget {
  const NeetoraApp({super.key, required this.state});
  final AppState state;

  @override
  State<NeetoraApp> createState() => _NeetoraAppState();
}

class _NeetoraAppState extends State<NeetoraApp> with WidgetsBindingObserver {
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
          title: 'Neetora',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          color: BrandColors.brand700,
          routerConfig: _router,
          scrollBehavior: const _SmoothScroll(),
        ),
      );
}

/// Every list glides and settles softly (with a small bounce at the ends) instead of
/// stopping dead, on all screens.
class _SmoothScroll extends MaterialScrollBehavior {
  const _SmoothScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}
