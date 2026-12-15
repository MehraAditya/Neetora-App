import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neetora/data/mock_repository.dart';
import 'package:neetora/data/sample_questions.dart';
import 'package:neetora/exam/exam_store.dart';
import 'package:neetora/exam/offline_exams.dart';
import 'package:neetora/screens/analytics/analytics_screen.dart';
import 'package:neetora/screens/home/dashboard_screen.dart';
import 'package:neetora/state/app_state.dart';
import 'package:neetora/theme/theme.dart';
import 'package:neetora/widgets/adaptive.dart';
import 'package:provider/provider.dart';

const iPhone = Size(393, 852);
const iPadLandscape = Size(1366, 1024);
const iPadPortrait = Size(1024, 1366);

Future<void> pumpScreen(WidgetTester tester, Widget screen, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = MockRepository(latency: Duration.zero);
  // Outside the test's fake clock: the mock repository waits on real timers.
  await tester.runAsync(() async {
    await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
    // A few practice answers, so analytics has something to show.
    for (final q in sampleQuestions.take(12)) {
      try {
        await repo.answerPractice(q.id, {...q.correct});
      } catch (_) {
        // Questions in an open mock can't be practised.
      }
    }
  });
  final app = AppState(repo, exams: OfflineExams(repo: repo, store: ExamStore(MemoryBackend())));
  await tester.pumpWidget(ChangeNotifierProvider.value(
    value: app,
    child: MaterialApp(theme: buildTheme(), home: Scaffold(body: screen)),
  ));
  // Let the screen's data load (some of it is real async work), then draw it.
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Tests have no network, so Google Fonts can't download the app's fonts. Every font it asks
/// for is served from the test assets instead, as Roboto from the Flutter SDK.
void stubGoogleFonts() {
  final assets = Platform.environment['UNIT_TEST_ASSETS']!;
  final roboto = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf').readAsBytesSync();
  const codec = StandardMessageCodec();
  const weights = ['Thin', 'ExtraLight', 'Light', 'Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black'];
  final fonts = [
    for (final family in ['Figtree', 'Newsreader'])
      for (final w in weights) ...['fonts/$family-$w.ttf', 'fonts/$family-${w == 'Regular' ? '' : w}Italic.ttf'],
  ];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (message) async {
    final key = Uri.decodeFull(utf8.decode(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes)));
    if (fonts.contains(key)) return ByteData.sublistView(roboto);
    final bytes = File('$assets/$key').readAsBytesSync();
    if (key != 'AssetManifest.bin') return ByteData.sublistView(bytes);
    final manifest = Map<Object?, Object?>.of(codec.decodeMessage(ByteData.sublistView(bytes)) as Map<Object?, Object?>);
    for (final f in fonts) {
      manifest[f] = [
        {'asset': f},
      ];
    }
    return codec.encodeMessage(manifest);
  });
}

void main() {
  setUpAll(stubGoogleFonts);

  test('phones stay upright, tablets turn freely', () {
    expect(allowedOrientations(iPhone), [DeviceOrientation.portraitUp]);
    expect(allowedOrientations(const Size(852, 393)), [DeviceOrientation.portraitUp]); // a phone held sideways
    expect(allowedOrientations(const Size(744, 1133)), DeviceOrientation.values); // iPad mini
    expect(allowedOrientations(iPadLandscape), DeviceOrientation.values);
  });

  for (final (name, size, wide) in [('iPhone', iPhone, false), ('iPad portrait', iPadPortrait, true), ('iPad landscape', iPadLandscape, true)]) {
    testWidgets('dashboard lays out on $name', (tester) async {
      await pumpScreen(tester, const DashboardScreen(), size);
      expect(tester.takeException(), isNull);
      expect(find.byType(TwoColumns), wide ? findsOneWidget : findsNothing);
    });

    testWidgets('analytics lays out on $name', (tester) async {
      await pumpScreen(tester, const AnalyticsScreen(), size);
      expect(tester.takeException(), isNull);
      expect(find.text('Score trend'), findsOneWidget);
      expect(find.byType(TwoColumns), wide ? findsNWidgets(2) : findsNothing);
    });
  }
}
