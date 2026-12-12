// Revision: saved questions, and "My mistakes" (latest answer wrong), with the same rules as the website.
import 'package:neetora/data/mock_repository.dart';
import 'package:neetora/data/marking.dart';
import 'package:neetora/data/models.dart';
import 'package:neetora/data/repository.dart';
import 'package:neetora/data/sample_questions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MockRepository repo;

  setUp(() async {
    repo = MockRepository(latency: Duration.zero);
    await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
  });

  test('saving and removing a question', () async {
    final q = sampleQuestions.last;
    expect(await repo.savedQuestionIds(), isEmpty);
    await repo.setSaved(q.id, saved: true);
    await repo.setSaved(q.id, saved: true); // saving twice keeps one entry
    expect(await repo.savedQuestionIds(), {q.id});
    final saved = await repo.revision(RevisionTab.saved);
    expect(saved.entries.map((e) => e.question.id), [q.id]);
    expect(saved.entries.single.source, isNull);
    await repo.setSaved(q.id, saved: false);
    expect((await repo.revision(RevisionTab.saved)).entries, isEmpty);
  });

  test('a wrong practice answer adds a mistake and a correct one clears it', () async {
    final before = await repo.revision(RevisionTab.mistakes);
    // Questions in the open demo mock are reserved: not in practice, so pick another one.
    final reserved = (await repo.downloadPaper('m-demo')).questions.map((q) => q.id).toSet();
    final q = sampleQuestions.firstWhere((q) => !reserved.contains(q.id) && !before.entries.any((e) => e.question.id == q.id));

    await repo.answerPractice(q.id, {(q.correct.first + 1) % 4});
    final wrong = await repo.revision(RevisionTab.mistakes);
    final entry = wrong.entries.firstWhere((e) => e.question.id == q.id);
    expect(entry.source, AnswerSource.practice);
    expect(wrong.entries.first.question.id, q.id, reason: 'newest first');

    expect((await repo.answerPractice(q.id, {...q.correct})).verdict, Verdict.correct);
    expect((await repo.revision(RevisionTab.mistakes)).entries.any((e) => e.question.id == q.id), isFalse);
  });

  test('mistakes from past mocks are listed, and open-mock questions are hidden, not shown', () async {
    final mistakes = await repo.revision(RevisionTab.mistakes);
    expect(mistakes.entries, isNotEmpty);
    expect(mistakes.entries.every((e) => e.source == AnswerSource.mock), isTrue);
    expect(mistakes.hidden, greaterThan(0));
    // The open demo mock's questions stay out of revision until it closes.
    final open = (await repo.downloadPaper('m-demo')).questions.map((q) => q.id).toSet();
    expect(mistakes.entries.any((e) => open.contains(e.question.id)), isFalse);
  });

  test("a Full-Length Mock question can't be saved while the mock is open or its result isn't declared", () async {
    final paper = await repo.downloadPaper('m-demo'); // open mock
    final q = paper.questions.first;
    await expectLater(
      repo.setSaved(q.id, saved: true),
      throwsA(isA<RepoException>().having((e) => e.message, 'message', revisionLockedMessage)),
    );
    expect(await repo.savedQuestionIds(), isEmpty);
  });

  test("solutions of a mock others can still sit show no Save button; a closed mock's do", () async {
    final paper = await repo.downloadPaper('m-demo');
    final now = DateTime.now();
    final result = await repo.result(await repo.uploadSubmission(ExamSubmission(
      attemptId: paper.attemptId,
      testId: 'm-demo',
      answers: {for (final q in paper.questions) q.id: {0}},
      marked: const {},
      startedAt: now.subtract(const Duration(minutes: 30)),
      submittedAt: now,
      elapsedSeconds: 1800,
      reason: 'student',
    )));
    expect(result.revisionLocked, isTrue);
    // Its wrong answers stay out of My mistakes too.
    final mistakes = await repo.revision(RevisionTab.mistakes);
    expect(mistakes.entries.any((e) => paper.questions.any((q) => q.id == e.question.id)), isFalse);

    expect((await repo.result('r-1')).revisionLocked, isFalse); // past mock, result declared
  });
}
