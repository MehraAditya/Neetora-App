// Runs ApiRepository against a real Neetora server. Skipped unless a server is named:
//
//   flutter test test/api_live_test.dart --dart-define=API_TEST_URL=http://localhost:3000
//
// Use a development server only: it signs up a throwaway student, answers questions as that
// student and deletes the account at the end. Where the server asks new students to confirm
// their email, the first run stops after sign-up: open the link the server printed, then run
// again with the same --dart-define=API_TEST_EMAIL=… and --dart-define=API_TEST_PASSWORD=….
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:neetora/data/api_client.dart';
import 'package:neetora/data/api_repository.dart';
import 'package:neetora/data/marking.dart';
import 'package:neetora/data/models.dart';
import 'package:neetora/data/repository.dart';

const _url = String.fromEnvironment('API_TEST_URL');
const _email = String.fromEnvironment('API_TEST_EMAIL');
const _password = String.fromEnvironment('API_TEST_PASSWORD');

void main() {
  test('every feature works against the server', skip: _url.isEmpty ? 'no API_TEST_URL' : false, timeout: const Timeout(Duration(minutes: 5)), () async {
    final store = MemorySessionStore();
    final repo = ApiRepository(store: store, baseUrl: _url);
    final r = Random();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final email = _email.isEmpty ? 'app-test-$stamp@example.com' : _email;
    final mobile = '98${List.generate(8, (_) => r.nextInt(10)).join()}';
    final password = _password.isEmpty ? 'Tmp-${r.nextInt(1 << 32)}-${r.nextInt(1 << 32)}' : _password;
    final password2 = '$password-2';
    var deleted = false;

    try {
      // ---- Account
      expect(await repo.restoreSession(), isNull);
      UserProfile me;
      try {
        me = await repo.signIn(email: email, password: password); // second run: email confirmed
      } on AuthException {
        try {
          me = await repo.signUp(name: 'App Test', email: email, mobile: mobile, password: password, targetYear: 2027);
        } on EmailConfirmationSent {
          await expectLater(repo.signIn(email: email, password: password), throwsA(isA<AuthException>()));
          expect(await repo.restoreSession(), isNull);
          deleted = true; // nothing to clean up from here: the account can't be opened yet
          markTestSkipped('Signed up $email. Confirm the email, then run again with the same email and password.');
          return;
        }
      }
      expect(me.email, email);
      expect(me.profileComplete, isTrue);
      expect(me.targetYear, 2027);

      // A new launch finds the same student from the stored token.
      final again = await ApiRepository(store: store, baseUrl: _url).restoreSession();
      expect(again?.email, email);

      final renamed = await repo.updateProfile(name: 'App Tester', targetYear: 2028);
      expect(renamed.name, 'App Tester');
      expect(renamed.targetYear, 2028);

      // ---- Home
      final d = await repo.dashboard();
      expect(d.user.email, email);
      expect(d.streak.lastSevenDays.length, 7);
      expect((await repo.streak()).current, d.streak.current);
      if (d.qotd != null && d.qotdAnswer == null) {
        expect(d.qotd!.correct, isEmpty, reason: 'no key before answering');
        final a = await repo.answerQotd({0});
        expect(a.correct, isNotEmpty);
        expect(a.isCorrect, a.correct!.length == 1 && a.correct!.contains(0));
        final after = await repo.dashboard();
        expect(after.qotdAnswer?.selected, {0});
        expect(after.qotd!.correct, a.correct, reason: 'key comes with the question once answered');
      }

      // ---- Practice
      Chapter? chapter;
      for (final s in Subject.values) {
        final list = await repo.chapters(s);
        expect(list.every((c) => c.subject == s), isTrue);
        chapter ??= list.where((c) => c.questionCount > 0).firstOrNull;
      }
      expect(chapter, isNotNull, reason: 'the server has no questions');
      expect((await repo.chapter(chapter!.id)).name, chapter.name);
      final questions = await repo.chapterQuestions(chapter.id);
      expect(questions, isNotEmpty);
      final q = questions.first;
      expect(q.correct, isEmpty, reason: 'practice questions arrive without the key');
      expect(q.options.length, 4);

      final first = await repo.answerPractice(q.id, {0});
      expect(first.correct, isNotEmpty);
      final wrongPick = {for (var i = 0; i < 4; i++) if (!first.correct.contains(i)) i}.first;
      expect((await repo.answerPractice(q.id, {wrongPick})).verdict, Verdict.wrong);
      final mistakes = await repo.revision(RevisionTab.mistakes);
      final mine = mistakes.entries.firstWhere((e) => e.question.id == q.id);
      expect(mine.source, AnswerSource.practice);
      expect(mine.question.correct, first.correct, reason: 'revision carries the key');
      expect((await repo.answerPractice(q.id, first.correct)).verdict, Verdict.correct);
      expect((await repo.revision(RevisionTab.mistakes)).entries.any((e) => e.question.id == q.id), isFalse);
      expect((await repo.chapter(chapter.id)).attempted, greaterThan(0));

      // ---- Saved
      await repo.setSaved(q.id, saved: true);
      expect(await repo.savedQuestionIds(), contains(q.id));
      expect((await repo.revision(RevisionTab.saved)).entries.map((e) => e.question.id), contains(q.id));
      await repo.setSaved(q.id, saved: false);
      expect(await repo.savedQuestionIds(), isNot(contains(q.id)));

      // ---- Discussion (open because the question has been answered)
      final before = await repo.comments(q.id);
      final (posted, parent) = await repo.postComment(q.id, body: 'App test comment $stamp');
      expect(posted.mine, isTrue);
      expect(parent, isNull);
      final (reply, replyParent) = await repo.postComment(q.id, body: 'A reply', replyToId: posted.id);
      expect(replyParent, posted.id);
      final listed = await repo.comments(q.id);
      expect(listed.total, before.total + 2);
      expect(listed.threads.firstWhere((t) => t.comment.id == posted.id).replies.single.id, reply.id);
      await repo.deleteComment(reply.id);
      await repo.deleteComment(posted.id);
      await repo.reportQuestion(q.id, reason: 'typo', message: 'App test report $stamp');

      // A question never answered keeps its discussion closed.
      if (questions.length > 1) {
        await expectLater(repo.comments(questions[1].id), throwsA(isA<DiscussionLocked>()));
      }

      // ---- Quick Test
      await repo.curatedQuizzes();
      final qt = await repo.startQuickTest(subject: chapter.subject);
      expect(qt.questions, isNotEmpty);
      expect(qt.questions.every((x) => x.correct.isEmpty), isTrue);
      final v = await repo.answerQuick(qt.id, qt.questions.first.id, {1}, 12);
      expect(v.correctOption, isNotEmpty);
      expect(qt.verdicts[qt.questions.first.id]?.selected, {1}, reason: 'the open session is updated in place');
      expect(qt.questions.first.correct, v.correctOption);
      await repo.finishQuick(qt.id);
      final reopened = await repo.quickSession(qt.id);
      expect(reopened.finished, isTrue);
      expect(reopened.verdicts.length, 1);
      expect(reopened.questions.first.correct, v.correctOption);
      final history = await repo.quickTestHistory();
      expect(history.first.id, qt.id);
      expect(history.first.answered, 1);

      // ---- Analytics
      final a = await repo.analytics();
      expect(a.questionsSolved, greaterThan(0));

      // ---- Full-Length Mocks: download a paper, upload answers, read the result
      final mocks = await repo.mockTests();
      final open = mocks.where((m) => m.state == MockState.open).firstOrNull;
      if (open != null) {
        expect((await repo.mockTest(open.id)).title, open.title);
        var progress = 0.0;
        final paper = await repo.downloadPaper(open.id, onProgress: (p) => progress = p);
        expect(paper.questions.length, open.questionCount);
        expect(paper.questions.every((x) => x.correct.isEmpty && x.explanation == null), isTrue, reason: 'a paper never carries the key');
        expect(progress, greaterThan(0));
        expect((await repo.mockTest(open.id)).state, MockState.inProgress);

        final now = paper.serverTime;
        final sub = ExamSubmission(
          attemptId: paper.attemptId,
          testId: open.id,
          answers: {paper.questions.first.id: {0}},
          marked: {paper.questions.last.id},
          startedAt: now,
          submittedAt: now.add(const Duration(minutes: 5)),
          elapsedSeconds: 300,
          reason: 'student',
        );
        final resultId = await repo.uploadSubmission(sub);
        expect(await repo.uploadSubmission(sub), resultId, reason: 'uploading twice is safe');
        try {
          final res = await repo.result(resultId);
          expect(res.correct + res.incorrect + res.partial, 1);
          expect(res.unattempted, paper.questions.length - 1);
          expect(res.questions.every((x) => x.correct.isNotEmpty), isTrue, reason: 'a released result carries the key');
          expect(res.marked, {paper.questions.last.id});
          expect(res.sections, isNotEmpty);
        } on RepoException catch (e) {
          expect(e.message, resultPendingMessage);
        }
      }

      // ---- Password, sign-out, sign-in
      await expectLater(repo.changePassword(current: 'not-my-password', next: password2), throwsA(isA<AuthException>()));
      await repo.changePassword(current: password, next: password2);
      expect((await repo.dashboard()).user.email, email, reason: 'still signed in after changing the password');
      await repo.signOut();
      expect(await repo.restoreSession(), isNull);
      await expectLater(repo.dashboard(), throwsA(isA<RepoException>()));
      await expectLater(repo.signIn(email: email, password: password), throwsA(isA<AuthException>()));
      expect((await repo.signIn(email: email, password: password2)).email, email);

      // ---- Delete
      await expectLater(repo.deleteAccount(password: 'not-my-password'), throwsA(isA<AuthException>()));
      await repo.deleteAccount(password: password2);
      deleted = true;
      expect(await repo.restoreSession(), isNull);
      await expectLater(repo.signIn(email: email, password: password2), throwsA(isA<AuthException>()));
    } finally {
      // Never leave the throwaway student behind.
      if (!deleted) {
        for (final p in [password2, password]) {
          try {
            await repo.signIn(email: email, password: p);
            await repo.deleteAccount(password: p);
            break;
          } catch (_) {}
        }
      }
    }
  });
}
