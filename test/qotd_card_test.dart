// Question of the Day flash card: checking an answer turns the card over to the solution, the
// student can turn it back and forth, and the top of the card stays on screen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neetora/data/marking.dart';
import 'package:neetora/data/mock_repository.dart';
import 'package:neetora/data/repository.dart';
import 'package:neetora/screens/home/qotd_card.dart';
import 'package:neetora/state/app_state.dart';
import 'package:neetora/widgets/flip_card.dart';
import 'package:neetora/widgets/question_widgets.dart';
import 'package:provider/provider.dart';

/// A signed-in sample student. [answer] gives today's answer before the screen opens.
Future<(MockRepository, DashboardData)> signedIn(WidgetTester tester, {Set<int> Function(DashboardData home)? answer}) async {
  final repo = MockRepository(latency: Duration.zero);
  late DashboardData home;
  await tester.runAsync(() async {
    await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
    home = await repo.dashboard();
    if (answer != null) {
      await repo.answerQotd(answer(home));
      home = await repo.dashboard();
    }
  });
  return (repo, home);
}

/// The card as it sits on the Home tab: in a list, with more of the page below it.
Widget home(MockRepository repo, DashboardData data) => ChangeNotifierProvider(
  create: (_) => AppState(repo),
  child: MaterialApp(
    home: Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          QotdCard(question: data.qotd!, initial: data.qotdAnswer),
          const SizedBox(height: 1200),
        ],
      ),
    ),
  ),
);

/// A tall front and a short back, some way down a long page.
Widget tallCard(ValueNotifier<bool> showBack, ScrollController scroll, {bool removeAnimations = false}) => MaterialApp(
  builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: removeAnimations), child: child!),
  home: Scaffold(
    body: ListView(
      controller: scroll,
      children: [
        const SizedBox(height: 100),
        ValueListenableBuilder<bool>(
          valueListenable: showBack,
          builder: (context, back, _) => FlipCard(
            showBack: back,
            front: const SizedBox(height: 900, child: Text('front')),
            back: const SizedBox(height: 200, child: Text('back')),
          ),
        ),
        const SizedBox(height: 2000),
      ],
    ),
  ),
);

void main() {
  testWidgets('checking an answer turns the card over to the solution, and it turns back', (tester) async {
    final (repo, data) = await signedIn(tester);
    final q = data.qotd!;
    final wrong = [0, 1, 2, 3].firstWhere((i) => !q.correct.contains(i));
    await tester.pumpWidget(home(repo, data));

    expect(find.text('Question of the Day'), findsOneWidget);
    expect(find.byType(OptionTile), findsNWidgets(4));

    await tester.tap(find.byType(OptionTile).at(wrong));
    await tester.pump();
    await tester.ensureVisible(find.text('Check answer'));
    await tester.tap(find.text('Check answer'));
    await tester.pump();
    expect(find.text('Checking…'), findsOneWidget);
    await tester.pump(Duration.zero); // the answer comes back and the card starts to turn
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Not edge-on yet: the question side is still as it was when the student answered.
    expect(find.text('Question of the Day'), findsOneWidget);
    expect(find.text('Checking…'), findsOneWidget);
    expect(find.text('See the solution'), findsNothing);
    expect(tester.widgetList<OptionTile>(find.byType(OptionTile)).map((o) => o.look).toSet(), {OptionLook.idle, OptionLook.selected});

    await tester.pumpAndSettle();
    expect(find.text('Solution'), findsOneWidget);
    expect(find.text('Question of the Day'), findsNothing);
    expect(find.text('Not quite.'), findsOneWidget);
    expect(find.text('64% of 1,283 students got this right.'), findsOneWidget);
    // Only the answer is listed on this side.
    final answers = tester.widgetList<OptionTile>(find.byType(OptionTile)).toList();
    expect(answers.map((o) => o.index).toSet(), q.correct);
    expect(answers.every((o) => o.look == OptionLook.correct), isTrue);

    await tester.ensureVisible(find.text('Back to the question'));
    await tester.tap(find.text('Back to the question'));
    await tester.pumpAndSettle();
    expect(find.text('Question of the Day'), findsOneWidget);
    expect(find.text('Solution'), findsNothing);
    expect(find.text('Check answer'), findsNothing);
    expect(find.text('Not quite. The answer is ${describeKey(q.correct)}.'), findsOneWidget);
    expect(tester.widget<OptionTile>(find.byType(OptionTile).at(wrong)).look, OptionLook.wrong);

    await tester.ensureVisible(find.text('See the solution'));
    await tester.tap(find.text('See the solution'));
    await tester.pumpAndSettle();
    expect(find.text('Solution'), findsOneWidget);
  });

  testWidgets('a card answered earlier in the day opens on the question, with the answer marked', (tester) async {
    final (repo, data) = await signedIn(tester, answer: (home) => {...home.qotd!.correct});
    final q = data.qotd!;
    await tester.pumpWidget(home(repo, data));

    expect(find.text('Question of the Day'), findsOneWidget);
    expect(find.text('Solution'), findsNothing);
    expect(find.text('Correct!'), findsOneWidget);
    expect(find.text('Check answer'), findsNothing);
    for (final i in q.correct) {
      expect(tester.widget<OptionTile>(find.byType(OptionTile).at(i)).look, OptionLook.correct);
    }

    await tester.ensureVisible(find.text('See the solution'));
    await tester.tap(find.text('See the solution'));
    await tester.pumpAndSettle();
    expect(find.text('Solution'), findsOneWidget);
    expect(find.text('Correct!'), findsOneWidget);
  });

  testWidgets('the top of a long card comes back on screen when it turns', (tester) async {
    final showBack = ValueNotifier(false);
    final scroll = ScrollController();
    addTearDown(showBack.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(tallCard(showBack, scroll));

    scroll.jumpTo(600); // reading the bottom of the front: its top is far above the screen
    await tester.pump();
    expect(tester.getTopLeft(find.byType(FlipCard)).dy, lessThan(0));

    showBack.value = true;
    await tester.pumpAndSettle();
    expect(find.text('back'), findsOneWidget);
    expect(find.text('front'), findsNothing);
    expect(tester.getTopLeft(find.byType(FlipCard)).dy, moreOrLessEquals(12));

    // With the top already on screen, turning the card leaves the page where it is.
    scroll.jumpTo(40);
    await tester.pump();
    showBack.value = false;
    await tester.pumpAndSettle();
    expect(find.text('front'), findsOneWidget);
    expect(scroll.offset, 40);
  });

  testWidgets('with animations removed on the phone, the card changes sides at once', (tester) async {
    final showBack = ValueNotifier(false);
    final scroll = ScrollController();
    addTearDown(showBack.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(tallCard(showBack, scroll, removeAnimations: true));
    scroll.jumpTo(600);
    await tester.pump();

    showBack.value = true;
    await tester.pump();
    expect(find.text('back'), findsOneWidget);
    expect(find.text('front'), findsNothing);
    expect(scroll.offset, 88); // 100 above the card, less the gap kept over it

    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(FlipCard)).dy, moreOrLessEquals(12));
  });
}
