import 'package:neetora/data/marking.dart';
import 'package:neetora/data/mock_repository.dart';
import 'package:neetora/data/models.dart';
import 'package:neetora/data/repository.dart';
import 'package:neetora/data/sample_questions.dart';
import 'package:flutter_test/flutter_test.dart';

ExamSubmission submission(String attemptId, Map<String, Set<int>> answers, {DateTime? submittedAt}) {
  final at = submittedAt ?? DateTime.now();
  return ExamSubmission(
    attemptId: attemptId,
    testId: 'm-demo',
    answers: answers,
    marked: {},
    startedAt: at.subtract(const Duration(minutes: 30)),
    submittedAt: at,
    elapsedSeconds: 1800,
    reason: 'student',
  );
}

void main() {
  test('sample questions are well formed', () {
    for (final q in sampleQuestions) {
      expect(q.options.length, 4, reason: q.id);
      expect(q.correct.every((i) => i >= 0 && i < 4), isTrue, reason: q.id);
      expect(sampleChapters.any((c) => c.id == q.chapterId), isTrue, reason: '${q.id} chapter ${q.chapterId}');
    }
  });

  test('an uploaded mock is graded +4 / -1 on the server and moves to results', () async {
    final repo = MockRepository(latency: Duration.zero);
    await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
    final paper = await repo.downloadPaper('m-demo');
    Question key(String id) => sampleQuestions.firstWhere((q) => q.id == id);
    final q1 = key(paper.questions[0].id), q2 = key(paper.questions[1].id);
    final r = await repo.result(await repo.uploadSubmission(submission(paper.attemptId, {
      q1.id: {...q1.correct},
      q2.id: {(q2.correct.first + 1) % 4},
    })));
    expect(r.score, 3);
    expect(r.correct, 1);
    expect(r.incorrect, 1);
    expect(r.unattempted, paper.questions.length - 2);
    expect((await repo.mockTest('m-demo')).state, MockState.results);
  });

  test('partial marking follows the website rules', () {
    final q = sampleQuestions.firstWhere((q) => q.multi); // two correct options
    final one = {q.correct.first};
    expect(gradeResponse(q, one).verdict, Verdict.wrong);
    expect(gradeResponse(q, one, const MarkingScheme(partialMarking: true)).marks, 1);
    expect(gradeResponse(q, {...q.correct}).marks, 4);
    expect(gradeResponse(q, {}).verdict, Verdict.unattempted);
    expect(describeKey({2, 0}), 'A and C');
  });

  test('comments: post, reply to someone, reply to yourself, delete', () async {
    final repo = MockRepository(latency: Duration.zero);
    await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
    const qid = 'q1';
    // Locked while "Neetora Mock Test 01" (which contains q1) is open and not submitted.
    await expectLater(repo.comments(qid), throwsA(isA<DiscussionLocked>()));
    await expectLater(repo.postComment(qid, body: 'x'), throwsA(isA<DiscussionLocked>()));
    final paper = await repo.downloadPaper('m-demo');
    await expectLater(repo.comments(qid), throwsA(isA<DiscussionLocked>())); // still locked mid-exam
    await repo.uploadSubmission(submission(paper.attemptId, {}));
    final before = (await repo.comments(qid)).total; // open after final submission
    final (c, parent) = await repo.postComment(qid, body: 'My approach');
    expect(parent, isNull);
    expect((await repo.comments(qid)).total, before + 1);
    final (self, p2) = await repo.postComment(qid, body: 'One more thing', replyToId: c.id);
    expect(p2, c.id);
    expect(self.replyToName, isNull); // adding to your own comment
    await repo.deleteComment(c.id);
    final page = await repo.comments(qid);
    expect(page.threads.first.comment.deleted, isTrue);
    expect(page.threads.first.replies.single.body, 'One more thing');
  });

  test('quick test: answer, skip, finish', () async {
    final repo = MockRepository(latency: Duration.zero);
    await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
    final s = await repo.startQuickTest(subject: Subject.physics);
    final q = s.questions.first;
    await repo.answerQuick(s.id, q.id, {...q.correct}, 30);
    await repo.finishQuick(s.id);
    final again = await repo.quickSession(s.id);
    expect(again.finished, isTrue);
    expect(again.score, 4);
    expect(again.skipped, again.questions.length - 1);
    final history = await repo.quickTestHistory();
    expect(history.first.id, s.id);
    expect(history.first.inProgress, isFalse);
  });

  test('questions in an open mock stay out of practice, quick tests and QOTD', () async {
    final repo = MockRepository(latency: Duration.zero);
    await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
    final paper = await repo.downloadPaper('m-demo');
    final mockIds = {for (final q in paper.questions) q.id};
    expect(mockIds.length, 8);
    for (final s in Subject.values) {
      final quick = await repo.startQuickTest(subject: s);
      expect(quick.questions.where((q) => mockIds.contains(q.id)), isEmpty);
    }
    for (final c in sampleChapters) {
      expect((await repo.chapterQuestions(c.id)).where((q) => mockIds.contains(q.id)), isEmpty);
    }
    final home = await repo.dashboard();
    expect(mockIds.contains(home.qotd!.id), isFalse);
  });
}
