import 'dart:math';
import 'dart:typed_data';

import 'marking.dart';
import 'models.dart';
import 'repository.dart';
import 'sample_comments.dart';
import 'sample_questions.dart';

/// In-memory stand-in for the Neetora API. Holds sample data so every screen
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
  final Map<String, QuickSession> _sessions = {};
  final List<QuickTestRecord> _pastQuick = [];
  final Map<String, List<CommentThread>> _comments = {};
  /// Saved questions: id → when saved.
  final Map<String, DateTime> _saved = {};
  /// The student's latest answer to each question, for "My mistakes".
  final Map<String, ({DateTime at, bool correct, AnswerSource source})> _latest = {};
  int _streakCurrent = 6;
  bool _activeToday = false;
  int _answersToday = 0;
  int _ids = 0;

  // "Neetora Mock Test 01" has its own 8 questions (2 per subject). While a mock can still be sat
  // (open or upcoming) its questions are "reserved": kept out of Practice, Quick Tests and the
  // Question of the Day, and not checkable outside the exam, as on the website.
  static final List<Question> _demoPaper = [for (final s in Subject.values) ...sampleQuestions.where((q) => q.subject == s).take(2)];
  static const _mocksStillOpen = {'m-demo', 'm-live-02', 'm-03'};

  bool _reserved(String questionId) => _mocksStillOpen.any((id) => _mockQuestions[id]?.contains(questionId) ?? false);
  /// Same rule as the website (mockLocksRevision): a mock keeps its questions out of Revision while
  /// it can still be sat and until its result is declared.
  bool _revisionLocked(String questionId) =>
      _reserved(questionId) ||
      _mocks.any((m) => const [MockState.pendingResults, MockState.inProgress].contains(m.state) && (_mockQuestions[m.id]?.contains(questionId) ?? false));
  List<Question> get _practicePool => sampleQuestions.where((q) => !_reserved(q.id)).toList();

  String _id(String prefix) => '$prefix-${DateTime.now().millisecondsSinceEpoch}-${_ids++}';

  Future<T> _delay<T>(T Function() fn) async {
    await Future<void>.delayed(latency);
    return fn();
  }

  Map<Subject, int> _sectionsOf(List<Question> qs) => {
        for (final s in Subject.values)
          if (qs.any((q) => q.subject == s)) s: qs.where((q) => q.subject == s).length,
      };

  void _seed() {
    _chapters = [...sampleChapters];
    final now = DateTime.now();
    const fullSections = {Subject.physics: 45, Subject.chemistry: 45, Subject.botany: 45, Subject.zoology: 45};

    // Three past results so the trend, recent list and solutions have content.
    final history = [
      ('r-1', 'Neetora Mock Test 00 (Diagnostic)', 34, 0.55),
      ('r-2', 'Physics + Chemistry Sectional 01', 20, 0.62),
      ('r-3', 'Biology Sectional 01', 12, 0.71),
    ];
    for (final (id, title, daysAgo, skill) in history) {
      final answers = <String, Set<int>>{};
      final marked = <String>{};
      for (final q in sampleQuestions) {
        final r = _rand.nextDouble();
        if (_rand.nextDouble() < 0.12) marked.add(q.id);
        if (r < 0.12) continue; // left unanswered
        if (r < 0.12 + skill) {
          answers[q.id] = {...q.correct};
        } else if (q.multi && r < 0.12 + skill + 0.1) {
          answers[q.id] = {q.correct.first}; // one of two correct options: partly correct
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
        marked: marked,
        scheme: const MarkingScheme(partialMarking: true),
        seconds: 1500 + _rand.nextInt(600),
        rank: 2400 - (skill * 2000).round(),
        candidates: 8412,
      );
      _noteMockAnswers(_results[id]!);
    }

    _mocks = [
      MockTest(
        id: 'm-demo',
        title: 'Neetora Mock Test 01',
        durationMinutes: 40,
        questionCount: _demoPaper.length,
        state: MockState.open,
        partialMarking: true,
        proctored: true,
        sections: _sectionsOf(_demoPaper),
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
        title: 'Neetora Mock Test 03',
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
        title: 'Neetora Mock Test 00 (Diagnostic)',
        durationMinutes: 40,
        questionCount: sampleQuestions.length,
        state: MockState.results,
        partialMarking: true,
        resultId: 'r-1',
        sections: _sectionsOf(sampleQuestions),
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

    _pastQuick.addAll([
      QuickTestRecord(id: 'qt-1', title: 'Botany', subject: Subject.botany, date: now.subtract(const Duration(days: 1)), correct: 11, answered: 14, total: 15),
      QuickTestRecord(id: 'qt-2', title: 'Chemistry', subject: Subject.chemistry, date: now.subtract(const Duration(days: 3)), correct: 8, answered: 15, total: 15),
    ]);

    for (final q in sampleQuestions) {
      _comments[q.id] = seedComments(q.id, now);
    }
  }

  AttemptResult _grade({
    required String id,
    required String testId,
    required String title,
    required DateTime date,
    required List<Question> questions,
    required Map<String, Set<int>> answers,
    required int seconds,
    Set<String> marked = const {},
    MarkingScheme scheme = neetScheme,
    int? rank,
    int? candidates,
    bool ranked = true,
    bool lateUpload = false,
    List<String> violations = const [],
    bool revisionLocked = false,
  }) {
    var score = 0.0, correct = 0, incorrect = 0, partial = 0, unattempted = 0;
    final sections = <SectionScore>[];
    for (final s in Subject.values) {
      final qs = questions.where((q) => q.subject == s).toList();
      if (qs.isEmpty) continue;
      var sScore = 0.0, sCorrect = 0, sWrong = 0, sPartial = 0;
      for (final q in qs) {
        final g = gradeResponse(q, answers[q.id] ?? const <int>{}, scheme);
        sScore += g.marks;
        switch (g.verdict) {
          case Verdict.correct:
            sCorrect++;
          case Verdict.partial:
            sPartial++;
          case Verdict.wrong:
            sWrong++;
          case Verdict.unattempted:
            unattempted++;
        }
      }
      score += sScore;
      correct += sCorrect;
      incorrect += sWrong;
      partial += sPartial;
      sections.add(SectionScore(
        subject: s,
        score: sScore,
        maxScore: qs.length * scheme.marksCorrect,
        correct: sCorrect,
        incorrect: sWrong,
        partial: sPartial,
        total: qs.length,
      ));
    }
    return AttemptResult(
      id: id,
      testId: testId,
      title: title,
      date: date,
      score: score,
      maxScore: questions.length * scheme.marksCorrect,
      correct: correct,
      incorrect: incorrect,
      partial: partial,
      unattempted: unattempted,
      timeTakenSeconds: seconds,
      sections: sections,
      questions: questions,
      answers: answers,
      marked: marked,
      rank: rank,
      candidates: candidates,
      percentile: (rank != null && candidates != null) ? ((candidates - rank) * 100 / candidates) : null,
      ranked: ranked,
      lateUpload: lateUpload,
      violations: violations,
      revisionLocked: revisionLocked,
    );
  }

  void _note(String questionId, {required bool correct, required AnswerSource source, DateTime? at}) {
    final when = at ?? DateTime.now();
    final prev = _latest[questionId];
    if (prev == null || !when.isBefore(prev.at)) _latest[questionId] = (at: when, correct: correct, source: source);
  }

  void _noteMockAnswers(AttemptResult r) {
    for (final q in r.questions) {
      final picked = r.answers[q.id];
      if (picked == null || picked.isEmpty) continue;
      _note(q.id, correct: q.isCorrect(picked), source: AnswerSource.mock, at: r.date);
    }
  }

  // ---- Auth ------------------------------------------------------------------

  @override
  Future<UserProfile?> restoreSession() => _delay(() => _user);

  DateTime get _joined => DateTime.now().subtract(const Duration(days: 41));

  /// Sign-up details waiting for the code, by mobile number.
  final Map<String, UserProfile> _pendingSignUps = {};
  String? _pendingEmail;

  /// The code every sample log-in accepts.
  static const sampleOtp = '123456';

  @override
  Future<int> requestLoginOtp(String mobile) => _delay(() => otpResendSeconds);

  @override
  Future<int> requestSignUpOtp({required String name, required String mobile, required String state, required String city, int? targetYear}) => _delay(() {
        _pendingSignUps[mobile] = UserProfile(name: name, mobile: '+91$mobile', state: state, city: city, targetYear: targetYear, memberSince: DateTime.now());
        return otpResendSeconds;
      });

  @override
  Future<UserProfile> verifyOtp({required String mobile, required String code}) => _delay(() {
        if (code != sampleOtp) throw const AuthException('That code is wrong or has expired. Check it, or ask for a new one.', 'OTP_INVALID');
        return _user = _pendingSignUps.remove(mobile) ??
            UserProfile(name: 'Asha Verma', mobile: '+91$mobile', state: 'Rajasthan', city: 'Jaipur', targetYear: 2027, memberSince: _joined);
      });

  @override
  Future<UserProfile> completeProfile({required String state, required String city}) => _delay(() => _user = _user!.copyWith(state: state, city: city));

  @override
  Future<UserProfile> updateProfile({required String name, required String state, required String city, int? targetYear}) =>
      _delay(() => _user = _user!.copyWith(name: name, state: state, city: city, targetYear: targetYear));

  @override
  Future<int> requestEmailCode(String email) => _delay(() {
        _pendingEmail = email;
        return otpResendSeconds;
      });

  @override
  Future<UserProfile> confirmEmailCode(String code) => _delay(() {
        if (code != sampleOtp || _pendingEmail == null) throw const AuthException('That code is wrong or has expired. Check it, or ask for a new one.', 'OTP_INVALID');
        final email = _pendingEmail!;
        _pendingEmail = null;
        return _user = _user!.copyWith(email: email);
      });

  @override
  Future<UserProfile> setEmailAlerts(bool on) => _delay(() => _user = _user!.copyWith(emailAlerts: on));

  @override
  Future<AlertsData> alerts() => _delay(() => const AlertsData(unread: 0, alerts: []));

  @override
  Future<void> markAlertsSeen() => _delay(() {});

  @override
  Future<void> deleteAccount() => _delay(() => _user = null);

  @override
  Future<void> signOut() => _delay(() => _user = null);

  // ---- Home ------------------------------------------------------------------

  Question get _qotd {
    final pool = _practicePool;
    return pool[DateTime.now().difference(DateTime(2026)).inDays % pool.length];
  }

  Streak get _streak {
    final days = List<bool>.generate(7, (i) => i < 6 ? i != 0 : _activeToday);
    return Streak(current: _streakCurrent, longest: max(_streakCurrent, 12), activeToday: _activeToday, lastSevenDays: days, answersToday: _answersToday);
  }

  @override
  Future<DashboardData> dashboard() async {
    final a = await analytics();
    return _delay(() {
      final running = _mocks.where((m) => m.state == MockState.inProgress).firstOrNull;
      final recent = _results.values.where((r) => r.ranked).toList()..sort((a, b) => b.date.compareTo(a.date));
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
    _answersToday++;
    if (!_activeToday) {
      _activeToday = true;
      _streakCurrent++;
    }
  }

  @override
  Future<QotdAnswer> answerQotd(Set<int> selected) => _delay(() {
        _touchStreak();
        _note(_qotd.id, correct: _qotd.isCorrect(selected), source: AnswerSource.qotd);
        return _qotdAnswer = QotdAnswer(selected: selected, isCorrect: _qotd.isCorrect(selected), percentCorrect: 64, answeredBy: 1283);
      });

  // ---- Mock tests --------------------------------------------------------------

  @override
  Future<List<MockTest>> mockTests() => _delay(() => [..._mocks]);

  @override
  Future<MockTest> mockTest(String id) => _delay(() => _mocks.firstWhere((m) => m.id == id));

  void _replaceMock(MockTest m) => _mocks[_mocks.indexWhere((x) => x.id == m.id)] = m;

  MockTest _withState(MockTest t, MockState state, {String? attemptId, String? resultId}) => MockTest(
        id: t.id,
        title: t.title,
        durationMinutes: t.durationMinutes,
        questionCount: t.questionCount,
        state: state,
        marksCorrect: t.marksCorrect,
        marksWrong: t.marksWrong,
        partialMarking: t.partialMarking,
        closesAt: t.closesAt,
        proctored: t.proctored,
        attemptId: attemptId,
        resultId: resultId,
        sections: t.sections,
      );

  /// Papers issued for offline attempts, by attempt id. The answer key stays here.
  final Map<String, ({MockTest test, List<Question> questions, DateTime issuedAt, bool practice})> _issued = {};

  @override
  Future<PaperDownload> downloadPaper(String testId, {void Function(double progress)? onProgress}) async {
    final test = _mocks.firstWhere((m) => m.id == testId);
    if (!const [MockState.open, MockState.results].contains(test.state)) throw const RepoException('This mock can’t be taken right now.');
    // The paper arrives in parts (questions, then figures); report progress as it does.
    for (var i = 1; i <= 10; i++) {
      await Future<void>.delayed(latency ~/ 3);
      onProgress?.call(i / 10);
    }
    final attemptId = _id('a');
    final questions = test.id == 'm-demo' ? _demoPaper : [for (final s in Subject.values) ...sampleQuestions.where((q) => q.subject == s)];
    final practice = test.state == MockState.results;
    final now = DateTime.now();
    _issued[attemptId] = (test: test, questions: questions, issuedAt: now, practice: practice);
    return PaperDownload(
      attemptId: attemptId,
      test: test,
      // Only what the student sees: no correct options, no explanations.
      questions: [
        for (final q in questions)
          Question(id: q.id, subject: q.subject, chapterId: q.chapterId, text: q.text, options: q.options, correct: const {}, multiCorrect: q.multi, imageUrl: q.imageUrl),
      ],
      serverTime: now,
      practice: practice,
    );
  }

  @override
  Future<String> uploadSubmission(ExamSubmission sub) => _delay(() {
        final done = _results[sub.attemptId];
        if (done != null) return done.id; // already received: safe to retry
        final issued = _issued[sub.attemptId];
        if (issued == null) throw const RepoException('This attempt isn’t known.');
        final t = issued.test;
        final closed = t.closesAt ?? sub.submittedAt;
        final late = DateTime.now().difference(closed) > lateUploadLimit;
        final ranked = !issued.practice && !late;
        final res = _grade(
          id: sub.attemptId,
          testId: t.id,
          title: t.title,
          date: sub.submittedAt,
          questions: issued.questions,
          answers: sub.answers,
          marked: sub.marked,
          scheme: MarkingScheme(marksCorrect: t.marksCorrect, marksWrong: t.marksWrong, partialMarking: t.partialMarking),
          seconds: sub.elapsedSeconds,
          rank: ranked ? 1873 : 2104,
          candidates: 8412,
          ranked: ranked,
          lateUpload: late,
          violations: [for (final v in sub.violations) v.type],
          revisionLocked: _mocksStillOpen.contains(t.id),
        );
        _results[sub.attemptId] = res;
        _noteMockAnswers(res);
        _touchStreak();
        if (!issued.practice) _replaceMock(_withState(t, MockState.results, resultId: sub.attemptId));
        return res.id;
      });

  @override
  Future<AttemptResult> result(String attemptId) => _delay(() => _results[attemptId]!);

  // ---- Quick tests -------------------------------------------------------------------

  static const _curated = [
    CuratedQuiz(id: 'cq-1', title: 'Plant Physiology Revision', questionCount: 7, subject: Subject.botany),
    CuratedQuiz(id: 'cq-2', title: 'Mixed Bag: One from Each', questionCount: 8),
  ];

  @override
  Future<List<CuratedQuiz>> curatedQuizzes() => _delay(() => _curated);

  @override
  Future<List<QuickTestRecord>> quickTestHistory() => _delay(() {
        final live = [
          for (final s in _sessions.values)
            QuickTestRecord(
              id: s.id,
              title: s.title,
              subject: s.subject,
              quizId: s.quizId,
              date: s.startedAt,
              correct: s.correct,
              answered: s.verdicts.length,
              total: s.questions.length,
              inProgress: !s.finished,
            ),
        ]..sort((a, b) => b.date.compareTo(a.date));
        return [...live, ..._pastQuick];
      });

  @override
  Future<QuickSession> startQuickTest({Subject? subject, String? quizId}) => _delay(() {
        final List<Question> questions;
        final String title;
        if (quizId != null) {
          final quiz = _curated.firstWhere((c) => c.id == quizId);
          title = quiz.title;
          questions = quizId == 'cq-1'
              ? _practicePool.where((q) => const ['b-photo', 'b-growth', 'b-repro', 'b-cell'].contains(q.chapterId)).toList()
              : [for (final s in Subject.values) ..._practicePool.where((q) => q.subject == s).take(2)];
        } else {
          title = subject!.label;
          questions = (_practicePool.where((q) => q.subject == subject).toList()..shuffle(_rand)).take(quickTestSize).toList();
        }
        final s = QuickSession(id: _id('qs'), title: title, subject: subject, quizId: quizId, questions: questions, startedAt: DateTime.now());
        return _sessions[s.id] = s;
      });

  @override
  Future<QuickSession> quickSession(String id) => _delay(() {
        final s = _sessions[id];
        if (s == null) throw const RepoException('This Quick Test could not be found.');
        return s;
      });

  @override
  Future<QuickVerdict> answerQuick(String sessionId, String questionId, Set<int> picked, int timeSpentSec) => _delay(() {
        if (_reserved(questionId)) throw const RepoException(reservedMessage);
        final s = _sessions[sessionId]!;
        final q = s.questions.firstWhere((x) => x.id == questionId);
        final v = QuickVerdict(selected: {...picked}, isCorrect: q.isCorrect(picked), correctOption: q.correct, timeSpentSec: timeSpentSec);
        s.verdicts[questionId] = v;
        if (s.allAnswered) s.finishedAt ??= DateTime.now();
        _note(questionId, correct: v.isCorrect, source: AnswerSource.quickTest);
        _touchStreak();
        return v;
      });

  @override
  Future<void> finishQuick(String sessionId) => _delay(() {
        _sessions[sessionId]!.finishedAt ??= DateTime.now();
      });

  // ---- Chapter practice ------------------------------------------------------------

  @override
  Future<List<Chapter>> chapters(Subject subject) => _delay(() => _chapters.where((c) => c.subject == subject).toList());

  @override
  Future<Chapter> chapter(String id) => _delay(() => _chapters.firstWhere((c) => c.id == id));

  @override
  Future<List<Question>> chapterQuestions(String chapterId) => _delay(() {
        final ch = _chapters.firstWhere((c) => c.id == chapterId);
        final pool = _practicePool;
        final own = pool.where((q) => q.chapterId == chapterId);
        final rest = pool.where((q) => q.subject == ch.subject && q.chapterId != chapterId);
        return [...own, ...rest];
      });

  @override
  Future<PracticeVerdict> answerPractice(String questionId, Set<int> picked) => _delay(() {
        if (_reserved(questionId)) throw const RepoException(reservedMessage);
        final asked = sampleQuestions.firstWhere((q) => q.id == questionId);
        final verdict = gradeResponse(asked, picked, const MarkingScheme(partialMarking: true)).verdict;
        final correct = verdict == Verdict.correct;
        _touchStreak();
        _note(questionId, correct: correct, source: AnswerSource.practice);
        final chapterId = sampleQuestions.firstWhere((q) => q.id == questionId).chapterId;
        final i = _chapters.indexWhere((c) => c.id == chapterId);
        final c = _chapters[i];
        _chapters[i] = Chapter(
          id: c.id,
          subject: c.subject,
          name: c.name,
          questionCount: c.questionCount,
          attempted: c.attempted + 1,
          correct: c.correct + (correct ? 1 : 0),
        );
        return PracticeVerdict(verdict: verdict, correct: asked.correct, explanation: asked.explanation);
      });

  // ---- Revision --------------------------------------------------------------------

  @override
  Future<Set<String>> savedQuestionIds() => _delay(() => {..._saved.keys});

  @override
  Future<void> setSaved(String questionId, {required bool saved}) => _delay(() {
        if (saved) {
          if (_revisionLocked(questionId)) throw const RepoException(revisionLockedMessage);
          _saved.putIfAbsent(questionId, DateTime.now);
        } else {
          _saved.remove(questionId);
        }
      });

  @override
  Future<RevisionList> revision(RevisionTab tab) => _delay(() {
        final List<({String id, DateTime at, AnswerSource? source})> raw = switch (tab) {
          RevisionTab.saved => [for (final e in _saved.entries) (id: e.key, at: e.value, source: null)],
          RevisionTab.mistakes => [
              for (final e in _latest.entries)
                if (!e.value.correct) (id: e.key, at: e.value.at, source: e.value.source),
            ],
        }
          ..sort((a, b) => b.at.compareTo(a.at));
        var hidden = 0;
        final entries = <RevisionEntry>[];
        for (final r in raw) {
          final q = sampleQuestions.where((q) => q.id == r.id).firstOrNull;
          if (q == null) continue;
          if (_revisionLocked(q.id)) {
            hidden++;
            continue;
          }
          final chapter = _chapters.where((c) => c.id == q.chapterId).firstOrNull?.name ?? '';
          entries.add(RevisionEntry(question: q, chapter: chapter, at: r.at, source: r.source));
        }
        return RevisionList(entries: entries, hidden: hidden);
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
        final quickSolved = _pastQuick.fold<int>(0, (s, q) => s + q.answered) + _sessions.values.fold<int>(0, (s, q) => s + q.verdicts.length);
        return Analytics(
          testsTaken: ranked.length,
          avgScorePct: ranked.isEmpty ? 0 : (ranked.fold<int>(0, (s, r) => s + r.pct) / ranked.length).round(),
          accuracy: totalAttempted == 0 ? 0 : (totalCorrect * 100 / totalAttempted).round(),
          questionsSolved: totalAttempted + ranked.fold<int>(0, (s, r) => s + r.attempted) + quickSolved,
          quickSolved: quickSolved,
          bestScore: best?.score ?? 0,
          bestScoreMax: best?.maxScore ?? 0,
          avgSecondsPerQuestion: 54,
          trend: [for (final r in ranked) TrendPoint(title: r.title, pct: r.pct, date: r.date)],
          subjectAccuracy: subjectAcc,
          chapters: attempted,
        );
      });

  // ---- Reports and discussion -------------------------------------------------------

  @override
  Future<void> reportQuestion(String questionId, {required String reason, String message = ''}) => _delay(() {});

  static const _pageSize = 20;

  // Which sample questions each mock contains. The demo papers use the whole sample bank;
  // the 180-question placeholders have no sample questions behind them.
  late final Map<String, Set<String>> _mockQuestions = {
    'm-demo': {for (final q in _demoPaper) q.id},
    'm-r-1': {for (final q in sampleQuestions) q.id},
  };

  /// Same rule as the website: closed while any mock containing the question is running,
  /// open or upcoming and this student hasn't submitted it.
  bool _discussionLocked(String questionId) => _mocks.any((m) =>
      const [MockState.open, MockState.upcoming, MockState.inProgress].contains(m.state) && (_mockQuestions[m.id]?.contains(questionId) ?? false));

  @override
  Future<CommentsPage> comments(String questionId, {String? cursor}) => _delay(() {
        if (_discussionLocked(questionId)) throw const DiscussionLocked();
        final all = _comments[questionId] ?? [];
        final start = cursor == null ? 0 : int.parse(cursor);
        final page = all.skip(start).take(_pageSize).toList();
        final next = start + _pageSize < all.length ? '${start + _pageSize}' : null;
        final total = all.fold<int>(0, (n, t) => n + (t.comment.deleted ? 0 : 1) + t.replies.where((r) => !r.deleted).length);
        return CommentsPage(threads: page, total: total, nextCursor: next);
      });

  @override
  Future<(CommentView, String?)> postComment(String questionId, {required String body, List<Uint8List> images = const [], String? replyToId}) =>
      _delay(() {
        if (_discussionLocked(questionId)) throw const DiscussionLocked();
        final text = body.trim();
        if (text.isEmpty && images.isEmpty) throw const RepoException('Write something or add a photo.');
        if (text.length > commentMaxChars) throw const RepoException('Comments can be up to $commentMaxChars characters.');
        if (images.length > commentMaxImages) throw const RepoException('Up to $commentMaxImages photos per comment.');
        final threads = _comments.putIfAbsent(questionId, () => []);
        CommentThread? thread;
        CommentView? target;
        if (replyToId != null) {
          for (final t in threads) {
            if (t.comment.id == replyToId) {
              (thread, target) = (t, t.comment);
            } else {
              final r = t.replies.where((r) => r.id == replyToId).firstOrNull;
              if (r != null) (thread, target) = (t, r);
            }
          }
          if (thread == null) throw const RepoException('That comment is no longer available.');
        }
        final c = CommentView(
          id: _id('c'),
          author: _user?.name ?? 'Student',
          body: text,
          createdAt: DateTime.now(),
          images: [for (final b in images) CommentImage(bytes: b)],
          mine: true,
          // Replying to yourself adds to your comment; no "@you" prefix.
          replyToName: target == null || target.mine ? null : target.author,
        );
        if (thread == null) {
          threads.insert(0, CommentThread(comment: c));
        } else {
          thread.replies.add(c);
        }
        return (c, thread?.comment.id);
      });

  @override
  Future<void> deleteComment(String commentId) => _delay(() {
        for (final threads in _comments.values) {
          for (final t in threads) {
            if (t.comment.id == commentId) {
              t.comment = t.comment.erased();
              return;
            }
            final i = t.replies.indexWhere((r) => r.id == commentId);
            if (i >= 0) {
              t.replies[i] = t.replies[i].erased();
              return;
            }
          }
        }
      });

  @override
  Future<void> reportComment(String commentId, String reason) => _delay(() {
        for (final threads in _comments.values) {
          for (final t in threads) {
            if (t.comment.id == commentId) t.comment = t.comment.withReported();
            final i = t.replies.indexWhere((r) => r.id == commentId);
            if (i >= 0) t.replies[i] = t.replies[i].withReported();
          }
        }
      });
}
