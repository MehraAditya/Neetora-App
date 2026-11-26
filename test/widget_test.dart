import 'package:byd_prep/data/mock_repository.dart';
import 'package:byd_prep/data/models.dart';
import 'package:byd_prep/data/sample_questions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sample questions are well formed', () {
    for (final q in sampleQuestions) {
      expect(q.options.length, 4, reason: q.id);
      expect(q.correct.every((i) => i >= 0 && i < 4), isTrue, reason: q.id);
      expect(sampleChapters.any((c) => c.id == q.chapterId), isTrue, reason: '${q.id} chapter ${q.chapterId}');
    }
  });

  test('submitting a mock grades +4 / -1 and moves it to results', () async {
    final repo = MockRepository(latency: Duration.zero);
    await repo.signIn(email: 'test@example.com', password: 'password123');
    final paper = await repo.startAttempt('m-demo');
    final q1 = paper.questions[0], q2 = paper.questions[1];
    final answers = {
      q1.id: {...q1.correct},
      q2.id: {(q2.correct.first + 1) % 4},
    };
    final r = await repo.submitAttempt(paper.attemptId, answers: answers, timeTakenSeconds: 120);
    expect(r.score, 3);
    expect(r.correct, 1);
    expect(r.incorrect, 1);
    expect(r.unattempted, paper.questions.length - 2);
    final m = await repo.mockTest('m-demo');
    expect(m.state, MockState.results);
  });
}
