import 'dart:math';

import 'models.dart';
import 'repository.dart';
import 'sample_questions.dart';

/// In-memory stand-in for the BYD Prep API. Holds sample data so every screen
/// can be built and tested before the backend exists. State lives only for
/// the app session.
class MockRepository implements Repository {
  MockRepository({this.latency = const Duration(milliseconds: 350)}) {
    _seed();
  }

  final Duration latency;
  final _rand = Random(7);

  UserProfile? _user;
  QotdAnswer? _qotdAnswer;
  late List<Chapter> _chapters;
  late List<MockTest> _mocks;
  final Map<String, AttemptResult> _results = {};
  final Map<String, ExamPaper> _attempts = {};
  final List<QuickTestRecord> _quick = [];
  int _streakCurrent = 6;
  bool _activeToday = false;

  Future<T> _delay<T>(T Function() fn) async {
    await Future<void>.delayed(latency);
    return fn();
  }

  void _seed() {
    _chapters = [...sampleChapters];
    final now = DateTime.now();
    const fullSections = {Subject.physics: 45, Subject.chemistry: 45, Subject.botany: 45, Subject.zoology: 45};

    // Three past results so the trend, recent list and solutions have content.
    final history = [
      ('r-1', 'BYD Mock Test 00 (Diagnostic)', 34, 0.55),
      ('r-2', 'Physics + Chemistry Sectional 01', 20, 0.62),
      ('r-3', 'Biology Sectional 01', 12, 0.71),
    ];
    for (final (id, title, daysAgo, skill) in history) {
      final answers = <String, Set<int>>{};
      for (final q in sampleQuestions) {
        final r = _rand.nextDouble();
        if (r < 0.12) continue; // left unanswered
        if (r < 0.12 + skill) {
          answers[q.id] = {...q.correct};
        } else {
          answers[q.id] = {(q.correct.first + 1) % 4};
        }
      }
      _results[id] = _grade(
        id: id,
        testId: 'm-$id',
        title: title,
        date: now.subtract(Duration(days: daysAgo)),
        questions: sampleQuestions,
        answers: answers,
        seconds: 1500 + _rand.nextInt(600),
        rank: 2400 - (skill * 2000).round(),
        candidates: 8412,
      );
    }

    _mocks = [
      MockTest(
        id: 'm-demo',
        title: 'BYD Mock Test 01',
        durationMinutes: 40,
        questionCount: sampleQuestions.length,
        state: MockState.open,
        sections: {for (final s in Subject.values) s: sampleQuestions.where((q) => q.subject == s).length},
      ),
      MockTest(
        id: 'm-live-02',
        title: 'All-India Live Mock 02',
        durationMinutes: 180,
        questionCount: 180,
        state: MockState.upcoming,
        live: true,
        opensAt: DateTime(now.year, now.month, now.day, 14).add(const Duration(days: 2)),
        sections: fullSections,
      ),
      MockTest(
        id: 'm-03',
        title: 'BYD Mock Test 03',
        durationMinutes: 180,
        questionCount: 180,
        state: MockState.upcoming,
        opensAt: DateTime(now.year, now.month, now.day, 9).add(const Duration(days: 6)),
        sections: fullSections,
      ),
      MockTest(
        id: 'm-bio-02',
        title: 'Biology Sectional 02',
        durationMinutes: 90,
        questionCount: 90,
        state: MockState.pendingResults,
        releaseAt: DateTime(now.year, now.month, now.day, 18).add(const Duration(days: 1)),
        sections: const {Subject.botany: 45, Subject.zoology: 45},
      ),
      MockTest(
        id: 'm-r-1',
        title: 'BYD Mock Test 00 (Diagnostic)',
        durationMinutes: 40,
        questionCount: sampleQuestions.length,
        state: MockState.results,
        resultId: 'r-1',
        sections: {for (final s in Subject.values) s: 8},
      ),
      const MockTest(
        id: 'm-phy-01',
        title: 'Physics Sectional 01',
        durationMinutes: 45,
        questionCount: 45,
        state: MockState.closed,
        sections: {Subject.physics: 45},
      ),
    ];

    _quick.addAll([
      QuickTestRecord(id: 'qt-1', title: 'Botany', subject: Subject.botany, date: now.subtract(const Duration(days: 1)), correct: 11, total: 15),
      QuickTestRecord(id: 'qt-2', title: 'Chemistry', subject: Subject.chemistry, date: now.subtract(const Duration(days: 3)), correct: 8, total: 15),
    ]);
  }

  AttemptResult _grade({
    required String id,
    required String testId,
    required String title,
    required DateTime date,
    required List<Question> questions,
    required Map<String, Set<int>> answers,
    required int seconds,
    int? rank,
    int? candidates,
    bool ranked = true,
  }) {
    var score = 0.0, correct = 0, incorrect = 0, unattempted = 0;
    final sections = <SectionScore>[];
    for (final s in Subject.values) {
      final qs = questions.where((q) => q.subject == s).toList();
      if (qs.isEmpty) continue;
      var sScore = 0.0, sCorrect = 0, sWrong = 0;
      for (final q in qs) {
        final picked = answers[q.id] ?? const <int>{};
        if (picked.isEmpty) {
          unattempted++;
        } else if (q.isCorrect(picked)) {
          sScore += 4;
          sCorrect++;
        } else {
          sScore -= 1;
          sWrong++;
        }
      }
      score += sScore;
      correct += sCorrect;
      incorrect += sWrong;
      sections.add(SectionScore(subject: s, score: sScore, maxScore: qs.length * 4.0, correct: sCorrect, incorrect: sWrong, total: qs.length));
    }
    return AttemptResult(
      id: id,
      testId: testId,
      title: title,
      date: date,
      score: score,
      maxScore: questions.length * 4.0,
      correct: correct,
      incorrect: incorrect,
      unattempted: unattempted,
      timeTakenSeconds: seconds,
      sections: sections,
      questions: questions,
      answers: answers,
      rank: rank,
      candidates: candidates,
      percentile: (rank != null && candidates != null) ? ((candidates - rank) * 100 / candidates) : null,
      ranked: ranked,
    );
  }

  // ---- Auth ------------------------------------------------------------------

  @override
  Future<UserProfile?> restoreSession() => _delay(() => _user);

  @override
  Future<UserProfile> signIn({required String email, required String password}) => _delay(() {
        if (password.length < 8) throw const AuthException('Incorrect email or password.');
        final name = email.split('@').first.replaceAll(RegExp(r'[._\d]+'), ' ').trim();
        return _user = UserProfile(
          name: name.isEmpty ? 'Student' : name[0].toUpperCase() + name.substring(1),
          email: email,
          mobile: '9876543210',
          targetYear: 2027,
        );
      });

  @override
  Future<UserProfile> signInWithGoogle() => _delay(() => _user = const UserProfile(name: 'Ananya Sharma', email: 'ananya@example.com'));

  @override
  Future<UserProfile> signUp({required String name, required String email, required String mobile, required String password, int? targetYear}) =>
      _delay(() => _user = UserProfile(name: name, email: email, mobile: mobile, targetYear: targetYear));

  @override
  Future<void> sendPasswordReset(String email) => _delay(() {});

  @override
  Future<UserProfile> completeProfile({required String mobile, int? targetYear}) =>
      _delay(() => _user = _user!.copyWith(mobile: mobile, targetYear: targetYear));

  @override
  Future<UserProfile> updateProfile({required String name, int? targetYear}) =>
      _delay(() => _user = _user!.copyWith(name: name, targetYear: targetYear));

  @override
  Future<void> changePassword({required String current, required String next}) => _delay(() {
        if (current.length < 8) throw const AuthException('Your current password is incorrect.');
      });

  @override
  Future<void> deleteAccount() => _delay(() => _user = null);

  @override
  Future<void> signOut() => _delay(() => _user = null);

  // ---- Home ------------------------------------------------------------------

  Question get _qotd => sampleQuestions[DateTime.now().difference(DateTime(2026)).inDays % sampleQuestions.length];

  Streak get _streak {
    final days = List<bool>.generate(7, (i) => i < 6 ? i != 0 : _activeToday);
    return Streak(current: _streakCurrent, longest: max(_streakCurrent, 12), activeToday: _activeToday, lastSevenDays: days);
  }

  @override
  Future<DashboardData> dashboard() async {
    final a = await analytics();
    return _delay(() {
      final running = _mocks.where((m) => m.state == MockState.inProgress).firstOrNull;
      final recent = _results.values.toList()..sort((a, b) => b.date.compareTo(a.date));
      return DashboardData(
        user: _user!,
        streak: _streak,
        qotd: _qotd,
        qotdAnswer: _qotdAnswer,
        note: const DailyNote(
          title: 'Kidney’s countercurrent mechanism',
          body:
              'The loop of Henle and vasa recta run in opposite directions. This keeps the medullary interstitium '
              'concentrated (up to about 1200 mOsm L⁻¹), which lets the collecting duct draw water out and make '
              'concentrated urine. NaCl and urea are the two solutes that build this gradient.',
          subject: Subject.zoology,
        ),
        analytics: a,
        inProgress: running,
        mocks: _mocks.where((m) => const [MockState.open, MockState.upcoming, MockState.inProgress, MockState.pendingResults].contains(m.state)).take(4).toList(),
        recent: recent.take(5).toList(),
      );
    });
  }

  @override
  Future<Streak> streak() => _delay(() => _streak);

  void _touchStreak() {
    if (!_activeToday) {
      _activeToday = true;
      _streakCurrent++;
    }
  }

  @override
  Future<QotdAnswer> answerQotd(Set<int> selected) => _delay(() {
        _touchStreak();
        return _qotdAnswer = QotdAnswer(selected: selected, isCorrect: _qotd.isCorrect(selected), percentCorrect: 64, answeredBy: 1283);
      });

  // ---- Mock tests --------------------------------------------------------------

  @override
  Future<List<MockTest>> mockTests() => _delay(() => [..._mocks]);

  @override
  Future<MockTest> mockTest(String id) => _delay(() => _mocks.firstWhere((m) => m.id == id));

  void _replaceMock(MockTest m) => _mocks[_mocks.indexWhere((x) => x.id == m.id)] = m;

  @override
  Future<ExamPaper> startAttempt(String testId) => _delay(() {
        final test = _mocks.firstWhere((m) => m.id == testId);
        final existing = test.attemptId == null ? null : _attempts[test.attemptId];
        if (existing != null) return existing;
        final attemptId = 'a-${DateTime.now().millisecondsSinceEpoch}';
        // Sample papers are built from the sample bank, ordered by section as in NEET.
        final questions = [for (final s in Subject.values) ...sampleQuestions.where((q) => q.subject == s)];
        final paper = ExamPaper(
          attemptId: attemptId,
          test: test,
          questions: questions,
          endsAt: DateTime.now().add(Duration(minutes: test.durationMinutes)),
          answers: {},
        );
        _attempts[attemptId] = paper;
        if (test.state != MockState.results) {
          _replaceMock(MockTest(
            id: test.id, title: test.title, durationMinutes: test.durationMinutes, questionCount: test.questionCount,
            state: MockState.inProgress, attemptId: attemptId, sections: test.sections,
          ));
        }
        return paper;
      });

  @override
  Future<void> saveAnswer(String attemptId, String questionId, Set<int> selected) => _delay(() {
        final p = _attempts[attemptId];
        if (p == null) return;
        if (selected.isEmpty) {
          p.answers.remove(questionId);
        } else {
          p.answers[questionId] = {...selected};
        }
      });

  @override
  Future<AttemptResult> submitAttempt(String attemptId, {required Map<String, Set<int>> answers, required int timeTakenSeconds}) => _delay(() {
        final paper = _attempts.remove(attemptId)!;
        final practice = paper.test.state == MockState.results;
        final res = _grade(
          id: attemptId,
          testId: paper.test.id,
          title: paper.test.title,
          date: DateTime.now(),
          questions: paper.questions,
          answers: answers,
          seconds: timeTakenSeconds,
          rank: practice ? null : 1873,
          candidates: practice ? null : 8412,
          ranked: !practice,
        );
        _results[attemptId] = res;
        _touchStreak();
        if (!practice) {
          final t = paper.test;
          _replaceMock(MockTest(
            id: t.id, title: t.title, durationMinutes: t.durationMinutes, questionCount: t.questionCount,
            state: MockState.results, resultId: attemptId, sections: t.sections,
          ));
        }
        return res;
      });

  @override
  Future<AttemptResult> result(String attemptId) => _delay(() => _results[attemptId]!);

  // ---- Quick tests and practice ----------------------------------------------------

  List<Question> _pick(Iterable<Question> from, int n) {
    final list = from.toList()..shuffle(_rand);
    return list.take(n).toList();
  }

  @override
  Future<List<Question>> quickTest(Subject subject) => _delay(() => _pick(sampleQuestions.where((q) => q.subject == subject), quickTestSize));

  @override
  Future<List<CuratedQuiz>> curatedQuizzes() => _delay(() => const [
        CuratedQuiz(id: 'cq-1', title: 'Plant Physiology Revision', questionCount: 7, subject: Subject.botany),
        CuratedQuiz(id: 'cq-2', title: 'Mixed Bag: One from Each', questionCount: 8),
      ]);

  @override
  Future<List<Question>> curatedQuiz(String id) => _delay(() => id == 'cq-1'
      ? sampleQuestions.where((q) => const ['b-photo', 'b-growth', 'b-repro', 'b-cell'].contains(q.chapterId)).toList()
      : [for (final s in Subject.values) ...sampleQuestions.where((q) => q.subject == s).take(2)]);

  @override
  Future<void> recordQuiz({required String title, Subject? subject, required int correct, required int total}) => _delay(() {
        _touchStreak();
        _quick.insert(0, QuickTestRecord(id: 'qt-${_quick.length + 1}', title: title, subject: subject, date: DateTime.now(), correct: correct, total: total));
      });

  @override
  Future<List<QuickTestRecord>> quickTestHistory() => _delay(() => [..._quick]);

  @override
  Future<List<Chapter>> chapters(Subject subject) => _delay(() => _chapters.where((c) => c.subject == subject).toList());

  @override
  Future<Chapter> chapter(String id) => _delay(() => _chapters.firstWhere((c) => c.id == id));

  @override
  Future<List<Question>> chapterQuestions(String chapterId) => _delay(() {
        final ch = _chapters.firstWhere((c) => c.id == chapterId);
        final own = sampleQuestions.where((q) => q.chapterId == chapterId);
        final rest = sampleQuestions.where((q) => q.subject == ch.subject && q.chapterId != chapterId);
        return [...own, ...rest];
      });

  @override
  Future<void> recordPractice(String chapterId, {required bool correct}) => _delay(() {
        _touchStreak();
        final i = _chapters.indexWhere((c) => c.id == chapterId);
        final c = _chapters[i];
        _chapters[i] = Chapter(
          id: c.id, subject: c.subject, name: c.name, questionCount: c.questionCount,
          attempted: c.attempted + 1, correct: c.correct + (correct ? 1 : 0),
        );
      });

  // ---- Analytics -----------------------------------------------------------------

  @override
  Future<Analytics> analytics() => _delay(() {
        final ranked = _results.values.where((r) => r.ranked).toList()..sort((a, b) => a.date.compareTo(b.date));
        final attempted = _chapters.where((c) => c.attempted > 0).toList();
        final totalAttempted = attempted.fold<int>(0, (s, c) => s + c.attempted);
        final totalCorrect = attempted.fold<int>(0, (s, c) => s + c.correct);
        final subjectAcc = <Subject, int>{};
        for (final s in Subject.values) {
          final cs = attempted.where((c) => c.subject == s);
          final att = cs.fold<int>(0, (a, c) => a + c.attempted);
          final cor = cs.fold<int>(0, (a, c) => a + c.correct);
          subjectAcc[s] = att == 0 ? 0 : (cor * 100 / att).round();
        }
        final best = ranked.isEmpty ? null : ranked.reduce((a, b) => a.pct >= b.pct ? a : b);
        return Analytics(
          testsTaken: ranked.length,
          avgScorePct: ranked.isEmpty ? 0 : (ranked.fold<int>(0, (s, r) => s + r.pct) / ranked.length).round(),
          accuracy: totalAttempted == 0 ? 0 : (totalCorrect * 100 / totalAttempted).round(),
          questionsSolved: totalAttempted + ranked.fold<int>(0, (s, r) => s + r.correct + r.incorrect),
          quickSolved: _quick.fold<int>(0, (s, q) => s + q.total),
          bestScore: best?.score ?? 0,
          bestScoreMax: best?.maxScore ?? 0,
          avgSecondsPerQuestion: 54,
          trend: [for (final r in ranked) TrendPoint(title: r.title, pct: r.pct, date: r.date)],
          subjectAccuracy: subjectAcc,
          chapters: attempted,
        );
      });

  @override
  Future<void> reportQuestion(String questionId, String reason) => _delay(() {});
}
