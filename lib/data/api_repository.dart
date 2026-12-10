import 'dart:convert';
import 'dart:typed_data';

import '../config.dart';
import 'api_client.dart';
import 'marking.dart';
import 'models.dart';
import 'repository.dart';

/// The Neetora server (neetora-web/docs/app-api.md). The server grades everything: answer keys
/// arrive only after the student has answered, in released results, and in Revision.
class ApiRepository implements Repository {
  ApiRepository({required SessionStore store, String baseUrl = apiBaseUrl, ApiClient? client})
      : _api = client ?? ApiClient(baseUrl: baseUrl, store: store),
        _store = store;

  final ApiClient _api;
  final SessionStore _store;

  static const _v1 = '/api/app/v1';
  static const _auth = '/api/auth';
  static const _profileKey = 'neetora_profile';

  /// Quick Tests opened in this session. Answers update the same object the screen holds.
  final Map<String, QuickSession> _sessions = {};

  // ---- Requests ----------------------------------------------------------------------

  /// A call to the app API. Errors become [RepoException] with the server's own wording.
  Future<dynamic> _call(String method, String path, {Object? body, Map<String, String?>? query, void Function(double)? onProgress, Duration? timeout}) async {
    try {
      return await _api.send(method, '$_v1/$path', body: body, query: query, onProgress: onProgress, timeout: timeout ?? const Duration(seconds: 30));
    } on NetworkException {
      throw const RepoException(NetworkException.text);
    } on ApiException catch (e) {
      throw RepoException(e.status == 401 ? 'Please log in again.' : e.message);
    }
  }

  Future<dynamic> _get(String path, {Map<String, String?>? query}) => _call('GET', path, query: query);
  Future<dynamic> _post(String path, [Object? body]) => _call('POST', path, body: body ?? const <String, Object?>{});

  /// A call to Better Auth. Errors become [AuthException].
  Future<dynamic> _authCall(String path, [Map<String, Object?> body = const {}]) async {
    try {
      return await _api.send('POST', '$_auth/$path', body: body);
    } on NetworkException {
      throw const AuthException(NetworkException.text);
    } on ApiException catch (e) {
      throw AuthException(_authMessage(e));
    }
  }

  static String _authMessage(ApiException e) => switch (e.code) {
        'INVALID_EMAIL_OR_PASSWORD' => 'Wrong email or password.',
        'EMAIL_NOT_VERIFIED' => 'Please confirm your email first. We’ve sent you a link; open it, then log in.',
        'USER_ALREADY_EXISTS' || 'USER_ALREADY_EXISTS_USE_ANOTHER_EMAIL' => 'An account with this email already exists. Log in instead.',
        'INVALID_PASSWORD' => 'That password is wrong.',
        'PASSWORD_TOO_SHORT' => 'Use at least 8 characters for the password.',
        'PASSWORD_TOO_LONG' => 'That password is too long.',
        'INVALID_EMAIL' => 'Enter a valid email address.',
        _ => e.status == 429 ? 'Too many attempts. Please wait a minute and try again.' : e.message,
      };

  // ---- Auth -----------------------------------------------------------------------------

  Future<UserProfile> _fetchProfile() async {
    final dynamic j;
    try {
      j = await _api.send('GET', '$_v1/me');
    } on NetworkException {
      throw const AuthException(NetworkException.text);
    } on ApiException catch (e) {
      throw AuthException(e.status == 401 ? 'Please log in again.' : e.message);
    }
    await _store.write(_profileKey, jsonEncode(j));
    return _profile(j as Map<String, dynamic>);
  }

  @override
  Future<UserProfile?> restoreSession() async {
    if (await _api.token() == null) return null;
    try {
      final j = await _api.send('GET', '$_v1/me') as Map<String, dynamic>;
      await _store.write(_profileKey, jsonEncode(j));
      return _profile(j);
    } on ApiException catch (e) {
      if (e.status == 401) {
        await _clearSession();
        return null;
      }
    } on NetworkException {
      // Offline (a mock is sat in airplane mode): carry on as the student last seen.
    }
    final cached = await _store.read(_profileKey);
    if (cached == null) return null;
    try {
      return _profile(jsonDecode(cached) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearSession() async {
    await _api.setToken(null);
    await _store.delete(_profileKey);
    _sessions.clear();
  }

  @override
  Future<UserProfile> signIn({required String email, required String password}) async {
    await _api.setToken(null);
    await _authCall('sign-in/email', {'email': email, 'password': password});
    if (await _api.token() == null) throw const AuthException('Couldn’t log you in. Please try again.');
    return _fetchProfile();
  }

  @override
  Future<UserProfile> signUp({required String name, required String email, required String mobile, required String password, int? targetYear}) async {
    await _api.setToken(null);
    await _authCall('sign-up/email', {
      'name': name,
      'email': email,
      'password': password,
      'phone': mobile,
      'targetYear': ?targetYear,
      'callbackURL': '/email-verified',
    });
    // The server sends a confirmation link first; the token comes with the first log-in after that.
    if (await _api.token() == null) throw EmailConfirmationSent(email);
    return _fetchProfile();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _api.send('POST', '$_auth/request-password-reset', body: {'email': email, 'redirectTo': '/reset-password'});
    } on NetworkException {
      throw const AuthException(NetworkException.text);
    } on ApiException catch (e) {
      // Never says whether an email is registered; only a rate limit is worth showing.
      if (e.status == 429) throw const AuthException('Too many attempts. Please wait a minute and try again.');
    }
  }

  @override
  Future<UserProfile> completeProfile({required String mobile, int? targetYear}) async {
    await _authCall('update-user', {'phone': mobile, 'targetYear': ?targetYear});
    return _fetchProfile();
  }

  @override
  Future<UserProfile> updateProfile({required String name, int? targetYear}) async {
    await _authCall('update-user', {'name': name, 'targetYear': ?targetYear});
    return _fetchProfile();
  }

  @override
  Future<void> changePassword({required String current, required String next}) async {
    try {
      await _api.send('POST', '$_auth/change-password', body: {'currentPassword': current, 'newPassword': next, 'revokeOtherSessions': true});
    } on NetworkException {
      throw const AuthException(NetworkException.text);
    } on ApiException catch (e) {
      throw AuthException(e.code == 'INVALID_PASSWORD' ? 'Your current password is wrong.' : _authMessage(e));
    }
  }

  @override
  Future<void> deleteAccount({required String password}) async {
    await _authCall('delete-user', {'password': password});
    await _clearSession();
  }

  @override
  Future<void> signOut() async {
    try {
      await _api.send('POST', '$_auth/sign-out', body: const <String, Object?>{});
    } catch (_) {
      // Signing out works offline too: the token is forgotten on this phone either way.
    }
    await _clearSession();
  }

  // ---- Home -------------------------------------------------------------------------------

  @override
  Future<DashboardData> dashboard() async {
    final j = await _get('dashboard') as Map<String, dynamic>;
    await _store.write(_profileKey, jsonEncode(j['user']));
    final note = j['note'] as Map<String, dynamic>?;
    return DashboardData(
      user: _profile(j['user'] as Map<String, dynamic>),
      streak: _streak(j['streak'] as Map<String, dynamic>),
      qotd: j['qotd'] == null ? null : _question(j['qotd'] as Map<String, dynamic>),
      qotdAnswer: j['qotdAnswer'] == null ? null : _qotdAnswer(j['qotdAnswer'] as Map<String, dynamic>),
      note: note == null ? null : DailyNote(title: note['title'] as String, body: note['body'] as String, subject: _subject(note['subject'])),
      analytics: _analytics(j['analytics'] as Map<String, dynamic>),
      inProgress: j['inProgress'] == null ? null : _mock(j['inProgress'] as Map<String, dynamic>),
      mocks: [for (final m in j['mocks'] as List) _mock(m as Map<String, dynamic>)],
      recent: [for (final r in j['recent'] as List) _result(r as Map<String, dynamic>)],
    );
  }

  @override
  Future<Streak> streak() async => _streak(await _get('streak') as Map<String, dynamic>);

  @override
  Future<QotdAnswer> answerQotd(Set<int> selected) async => _qotdAnswer(await _post('qotd/answer', {'selected': _letters(selected)}) as Map<String, dynamic>);

  // ---- Mock tests -------------------------------------------------------------------------

  @override
  Future<List<MockTest>> mockTests() async => [for (final m in await _get('mocks') as List) _mock(m as Map<String, dynamic>)];

  @override
  Future<MockTest> mockTest(String id) async => _mock(await _get('mocks/$id') as Map<String, dynamic>);

  @override
  Future<PaperDownload> downloadPaper(String testId, {void Function(double progress)? onProgress}) async {
    final j = await _call('POST', 'mocks/$testId/paper', body: const <String, Object?>{}, onProgress: onProgress, timeout: const Duration(minutes: 3)) as Map<String, dynamic>;
    final t = j['test'] as Map<String, dynamic>;
    final questions = [for (final q in j['questions'] as List) _question(q as Map<String, dynamic>)];
    return PaperDownload(
      attemptId: j['attemptId'] as String,
      test: MockTest(
        id: t['id'] as String,
        title: t['title'] as String,
        durationMinutes: (t['durationMinutes'] as num).toInt(),
        questionCount: questions.length,
        state: MockState.inProgress,
        marksCorrect: (t['marksCorrect'] as num).toDouble(),
        marksWrong: (t['marksWrong'] as num).toDouble(),
        partialMarking: t['partialMarking'] as bool? ?? false,
        proctored: t['proctored'] as bool? ?? false,
        live: t['live'] as bool? ?? false,
        closesAt: _date(t['closesAt']),
        attemptId: j['attemptId'] as String,
      ),
      questions: questions,
      serverTime: _date(j['serverTime'])!,
      liveEndsAt: _date(j['liveEndsAt']),
      practice: j['practice'] as bool? ?? false,
      images: {
        for (final e in ((j['images'] as Map?) ?? const {}).entries) e.key as String: base64Decode((e.value as Map)['base64'] as String),
      },
    );
  }

  @override
  Future<String> uploadSubmission(ExamSubmission sub) async {
    final j = await _call(
      'POST',
      'attempts/${sub.attemptId}/submission',
      timeout: const Duration(seconds: 90),
      body: {
        'answers': {
          for (final e in sub.answers.entries)
            if (e.value.isNotEmpty) e.key: _letters(e.value),
        },
        'marked': sub.marked.toList(),
        'startedAt': sub.startedAt.toUtc().toIso8601String(),
        'submittedAt': sub.submittedAt.toUtc().toIso8601String(),
        'elapsedSeconds': sub.elapsedSeconds,
        'reason': sub.reason,
        'warnings': sub.warnings,
        'rebooted': sub.rebooted,
        'violations': [
          for (final v in sub.violations) {'type': v.type, 'at': v.at.toUtc().toIso8601String()},
        ],
      },
    ) as Map<String, dynamic>;
    return (j['attemptId'] ?? j['id'] ?? sub.attemptId) as String;
  }

  @override
  Future<AttemptResult> result(String attemptId) async {
    final j = await _get('attempts/$attemptId/result') as Map<String, dynamic>;
    if (j['status'] == 'pending_results') throw const RepoException(resultPendingMessage);
    return _result(j);
  }

  // ---- Quick Tests --------------------------------------------------------------------------

  @override
  Future<List<CuratedQuiz>> curatedQuizzes() async => [
        for (final q in await _get('quizzes') as List)
          CuratedQuiz(id: q['id'] as String, title: q['title'] as String, questionCount: (q['questionCount'] as num).toInt(), subject: _subject(q['subject'])),
      ];

  @override
  Future<List<QuickTestRecord>> quickTestHistory() async => [
        for (final q in await _get('quick-tests') as List)
          QuickTestRecord(
            id: q['id'] as String,
            title: q['title'] as String,
            subject: _subject(q['subject']),
            quizId: q['quizId'] as String?,
            date: _date(q['date'])!,
            correct: (q['correct'] as num).toInt(),
            answered: (q['answered'] as num).toInt(),
            total: (q['total'] as num).toInt(),
            inProgress: q['inProgress'] as bool? ?? false,
          ),
      ];

  @override
  Future<QuickSession> startQuickTest({Subject? subject, String? quizId}) async =>
      _session(await _post('quick-tests', quizId != null ? {'quizId': quizId} : {'subject': subject?.slug}) as Map<String, dynamic>);

  @override
  Future<QuickSession> quickSession(String id) async => _session(await _get('quick-tests/$id') as Map<String, dynamic>);

  QuickSession _session(Map<String, dynamic> j) {
    final verdicts = <String, QuickVerdict>{};
    final keys = <String, (Set<int>, String?)>{};
    for (final e in (j['verdicts'] as Map<String, dynamic>).entries) {
      final v = e.value as Map<String, dynamic>;
      verdicts[e.key] = _verdict(v);
      keys[e.key] = (_indexes(v['correct']), v['explanation'] as String?);
    }
    final s = QuickSession(
      id: j['id'] as String,
      title: j['title'] as String,
      subject: _subject(j['subject']),
      quizId: j['quizId'] as String?,
      startedAt: _date(j['startedAt'])!,
      finishedAt: _date(j['finishedAt']),
      verdicts: verdicts,
      // Answered questions carry their key and explanation; the rest get theirs when answered.
      questions: [
        for (final raw in j['questions'] as List)
          switch (_question(raw as Map<String, dynamic>)) {
            final q when keys.containsKey(q.id) => q.withKey(keys[q.id]!.$1, keys[q.id]!.$2),
            final q => q,
          },
      ],
    );
    return _sessions[s.id] = s;
  }

  static QuickVerdict _verdict(Map<String, dynamic> v) => QuickVerdict(
        selected: _indexes(v['selected']),
        isCorrect: v['isCorrect'] as bool? ?? false,
        correctOption: _indexes(v['correct']),
        timeSpentSec: (v['timeSpentSec'] as num?)?.toInt() ?? 0,
      );

  @override
  Future<QuickVerdict> answerQuick(String sessionId, String questionId, Set<int> picked, int timeSpentSec) async {
    final v = await _post('quick-tests/$sessionId/answers', {'questionId': questionId, 'selected': _letters(picked), 'timeSpentSec': timeSpentSec}) as Map<String, dynamic>;
    final verdict = _verdict(v);
    final s = _sessions[sessionId];
    if (s != null) {
      s.verdicts[questionId] = verdict;
      final i = s.questions.indexWhere((q) => q.id == questionId);
      if (i >= 0) s.questions[i] = s.questions[i].withKey(_indexes(v['correct']), v['explanation'] as String?);
    }
    return verdict;
  }

  @override
  Future<void> finishQuick(String sessionId) async {
    await _post('quick-tests/$sessionId/finish');
    _sessions[sessionId]?.finishedAt ??= DateTime.now();
  }

  // ---- Practice -------------------------------------------------------------------------------

  @override
  Future<List<Chapter>> chapters(Subject subject) async =>
      [for (final c in await _get('chapters', query: {'subject': subject.slug}) as List) _chapter(c as Map<String, dynamic>)];

  @override
  Future<Chapter> chapter(String id) async => _chapter(await _get('chapters/$id') as Map<String, dynamic>);

  @override
  Future<List<Question>> chapterQuestions(String chapterId) async =>
      [for (final q in await _get('chapters/$chapterId/questions') as List) _question(q as Map<String, dynamic>)];

  @override
  Future<PracticeVerdict> answerPractice(String questionId, Set<int> picked) async {
    final j = await _post('practice/answers', {'questionId': questionId, 'selected': _letters(picked)}) as Map<String, dynamic>;
    return PracticeVerdict(
      verdict: switch (j['verdict']) { 'correct' => Verdict.correct, 'partial' => Verdict.partial, _ => Verdict.wrong },
      correct: _indexes(j['correct']),
      explanation: j['explanation'] as String?,
    );
  }

  // ---- Revision -------------------------------------------------------------------------------

  @override
  Future<Set<String>> savedQuestionIds() async => {for (final id in await _get('saved') as List) id as String};

  @override
  Future<void> setSaved(String questionId, {required bool saved}) => _call('PUT', 'questions/$questionId/saved', body: {'saved': saved});

  @override
  Future<RevisionList> revision(RevisionTab tab) async {
    final entries = <RevisionEntry>[];
    var hidden = 0;
    int? offset = 0;
    // The server sends 50 at a time; the screen shows the whole list.
    for (var page = 0; offset != null && page < 40; page++) {
      final j = await _get('revision', query: {'tab': tab.name, 'offset': '$offset'}) as Map<String, dynamic>;
      hidden = (j['hidden'] as num?)?.toInt() ?? 0;
      for (final e in j['entries'] as List) {
        entries.add(RevisionEntry(
          question: _question(e['question'] as Map<String, dynamic>),
          chapter: e['chapter'] as String? ?? '',
          at: _date(e['at']) ?? DateTime.now(),
          source: switch (e['source']) {
            'mock' => AnswerSource.mock,
            'practice' => AnswerSource.practice,
            'quickTest' => AnswerSource.quickTest,
            'qotd' => AnswerSource.qotd,
            _ => null,
          },
        ));
      }
      offset = (j['nextOffset'] as num?)?.toInt();
    }
    return RevisionList(entries: entries, hidden: hidden);
  }

  // ---- Analytics ------------------------------------------------------------------------------

  @override
  Future<Analytics> analytics() async => _analytics(await _get('analytics') as Map<String, dynamic>);

  // ---- Reports and discussion -------------------------------------------------------------------

  @override
  Future<void> reportQuestion(String questionId, {required String reason, String message = ''}) =>
      _post('questions/$questionId/report', {'reason': reason, if (message.isNotEmpty) 'message': message, 'source': 'practice'});

  /// The discussion uses the website's own routes (outside /api/app/v1).
  Future<dynamic> _site(Future<dynamic> Function() request) async {
    try {
      return await request();
    } on NetworkException {
      throw const RepoException(NetworkException.text);
    } on ApiException catch (e) {
      if (e.status == 403) throw DiscussionLocked(e.message);
      throw RepoException(e.status == 401 ? 'Please log in again.' : e.message);
    }
  }

  @override
  Future<CommentsPage> comments(String questionId, {String? cursor}) async {
    final j = await _site(() => _api.send('GET', '/api/questions/$questionId/comments', query: {'cursor': cursor})) as Map<String, dynamic>;
    return CommentsPage(
      threads: [
        for (final t in j['threads'] as List)
          CommentThread(comment: _comment(t as Map<String, dynamic>), replies: [for (final r in t['replies'] as List? ?? const []) _comment(r as Map<String, dynamic>)]),
      ],
      total: (j['total'] as num).toInt(),
      nextCursor: j['nextCursor'] as String?,
      canModerate: j['canModerate'] as bool? ?? false,
    );
  }

  @override
  Future<(CommentView, String?)> postComment(String questionId, {required String body, List<Uint8List> images = const [], String? replyToId}) async {
    final j = await _site(() => _api.sendForm(
          '/api/questions/$questionId/comments',
          fields: {'body': body, 'replyTo': ?replyToId},
          files: images,
        )) as Map<String, dynamic>;
    return (_comment(j['comment'] as Map<String, dynamic>), j['parentId'] as String?);
  }

  @override
  Future<void> deleteComment(String commentId) => _site(() => _api.send('DELETE', '/api/comments/$commentId'));

  @override
  Future<void> reportComment(String commentId, String reason) => _post('comments/$commentId/report', {'reason': reason});

  // ---- JSON → models ------------------------------------------------------------------------------

  static DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

  static Subject? _subject(Object? slug) {
    for (final s in Subject.values) {
      if (s.slug == slug) return s;
    }
    return null;
  }

  /// "A,C" → {0, 2}
  static Set<int> _indexes(Object? letters) => letters is String
      ? {
          for (final l in letters.split(','))
            if (optionLetters.contains(l.trim().toUpperCase())) optionLetters.indexOf(l.trim().toUpperCase()),
        }
      : <int>{};

  /// {0, 2} → "A,C"
  static String _letters(Set<int> picked) => ((picked.toList()..sort()).map((i) => optionLetters[i])).join(',');

  static UserProfile _profile(Map<String, dynamic> j) => UserProfile(
        name: j['name'] as String? ?? '',
        email: j['email'] as String? ?? '',
        mobile: j['mobile'] as String?,
        targetYear: (j['targetYear'] as num?)?.toInt(),
        memberSince: _date(j['memberSince']),
      );

  static Question _question(Map<String, dynamic> j) => Question(
        id: j['id'] as String,
        subject: _subject(j['subject']) ?? Subject.physics,
        chapterId: j['chapterId'] as String? ?? '',
        text: j['text'] as String? ?? '',
        options: [for (final o in j['options'] as List) o as String],
        correct: _indexes(j['correct']),
        explanation: j['explanation'] as String?,
        imageUrl: absoluteUrl(j['imageUrl'] as String?),
        multiCorrect: j['multi'] as bool? ?? false,
      );

  static Chapter _chapter(Map<String, dynamic> j) => Chapter(
        id: j['id'] as String,
        subject: _subject(j['subject']) ?? Subject.physics,
        name: j['name'] as String? ?? '',
        questionCount: (j['questionCount'] as num?)?.toInt() ?? 0,
        attempted: (j['attempted'] as num?)?.toInt() ?? 0,
        correct: (j['correct'] as num?)?.toInt() ?? 0,
      );

  static Streak _streak(Map<String, dynamic> j) => Streak(
        current: (j['current'] as num).toInt(),
        longest: (j['longest'] as num).toInt(),
        activeToday: j['activeToday'] as bool? ?? false,
        answersToday: (j['answersToday'] as num?)?.toInt() ?? 0,
        lastSevenDays: [for (final d in j['lastSevenDays'] as List) d == true],
      );

  static QotdAnswer _qotdAnswer(Map<String, dynamic> j) => QotdAnswer(
        selected: _indexes(j['selected']),
        isCorrect: j['isCorrect'] as bool? ?? false,
        percentCorrect: (j['percentCorrect'] as num?)?.toInt() ?? 0,
        answeredBy: (j['answeredBy'] as num?)?.toInt() ?? 0,
        correct: j['correct'] == null ? null : _indexes(j['correct']),
        explanation: j['explanation'] as String?,
      );

  static MockTest _mock(Map<String, dynamic> j) => MockTest(
        id: j['id'] as String,
        title: j['title'] as String,
        durationMinutes: (j['durationMinutes'] as num).toInt(),
        questionCount: (j['questionCount'] as num).toInt(),
        state: MockState.values.firstWhere((s) => s.name == j['state'], orElse: () => MockState.closed),
        marksCorrect: (j['marksCorrect'] as num?)?.toDouble() ?? 4,
        marksWrong: (j['marksWrong'] as num?)?.toDouble() ?? -1,
        partialMarking: j['partialMarking'] as bool? ?? false,
        opensAt: _date(j['opensAt']),
        releaseAt: _date(j['releaseAt']),
        closesAt: _date(j['closesAt']),
        proctored: j['proctored'] as bool? ?? false,
        live: j['live'] as bool? ?? false,
        lateEntryMinutes: (j['lateEntryMinutes'] as num?)?.toInt() ?? 30,
        attemptId: j['attemptId'] as String?,
        resultId: j['resultId'] as String?,
        sections: {
          for (final e in ((j['sections'] as Map?) ?? const {}).entries)
            if (_subject(e.key) != null) _subject(e.key)!: (e.value as num).toInt(),
        },
      );

  /// A full result, or one row of the dashboard's recent list (no sections, questions or answers).
  static AttemptResult _result(Map<String, dynamic> j) {
    final answers = (j['answers'] as Map<String, dynamic>?) ?? const {};
    return AttemptResult(
      id: j['id'] as String,
      testId: j['testId'] as String,
      title: j['title'] as String,
      date: _date(j['date']) ?? DateTime.now(),
      score: (j['score'] as num).toDouble(),
      maxScore: (j['maxScore'] as num).toDouble(),
      correct: (j['correct'] as num).toInt(),
      incorrect: (j['incorrect'] as num).toInt(),
      partial: (j['partial'] as num?)?.toInt() ?? 0,
      unattempted: (j['unattempted'] as num).toInt(),
      timeTakenSeconds: (j['timeTakenSeconds'] as num?)?.toInt() ?? 0,
      ranked: j['ranked'] as bool? ?? true,
      rank: (j['rank'] as num?)?.toInt(),
      candidates: (j['candidates'] as num?)?.toInt(),
      percentile: (j['percentile'] as num?)?.toDouble(),
      lateUpload: j['lateUpload'] as bool? ?? false,
      revisionLocked: j['revisionLocked'] as bool? ?? false,
      violations: [for (final v in j['violations'] as List? ?? const []) v is Map ? v['type'] as String : v as String],
      sections: [
        for (final s in j['sections'] as List? ?? const [])
          SectionScore(
            subject: _subject(s['subject']) ?? Subject.physics,
            score: (s['score'] as num).toDouble(),
            maxScore: (s['maxScore'] as num).toDouble(),
            correct: (s['correct'] as num).toInt(),
            incorrect: (s['incorrect'] as num).toInt(),
            partial: (s['partial'] as num?)?.toInt() ?? 0,
            total: (s['total'] as num).toInt(),
          ),
      ],
      questions: [for (final q in j['questions'] as List? ?? const []) _question(q as Map<String, dynamic>)],
      answers: {
        for (final e in answers.entries)
          if (_indexes(e.value['selected']).isNotEmpty) e.key: _indexes(e.value['selected']),
      },
      marked: {
        for (final e in answers.entries)
          if (e.value['marked'] == true) e.key,
      },
    );
  }

  static Analytics _analytics(Map<String, dynamic> j) => Analytics(
        testsTaken: (j['testsTaken'] as num).toInt(),
        avgScorePct: (j['avgScorePct'] as num).toInt(),
        accuracy: (j['accuracy'] as num).toInt(),
        questionsSolved: (j['questionsSolved'] as num).toInt(),
        quickSolved: (j['quickSolved'] as num?)?.toInt() ?? 0,
        bestScore: (j['bestScore'] as num?)?.toDouble() ?? 0,
        bestScoreMax: (j['bestScoreMax'] as num?)?.toDouble() ?? 0,
        avgSecondsPerQuestion: (j['avgSecondsPerQuestion'] as num?)?.round() ?? 0,
        trend: [
          for (final t in j['trend'] as List? ?? const []) TrendPoint(title: t['title'] as String, pct: (t['pct'] as num).toInt(), date: _date(t['date']) ?? DateTime.now()),
        ],
        subjectAccuracy: {
          for (final e in ((j['subjectAccuracy'] as Map?) ?? const {}).entries)
            if (_subject(e.key) != null) _subject(e.key)!: (e.value as num).toInt(),
        },
        chapters: [for (final c in j['chapters'] as List? ?? const []) _chapter(c as Map<String, dynamic>)],
      );

  static CommentView _comment(Map<String, dynamic> j) => CommentView(
        id: j['id'] as String,
        author: j['author'] as String? ?? '',
        body: j['body'] as String? ?? '',
        createdAt: _date(j['createdAt']) ?? DateTime.now(),
        images: [for (final u in j['images'] as List? ?? const []) CommentImage(url: absoluteUrl(u as String))],
        isTeam: j['isTeam'] as bool? ?? false,
        mine: j['mine'] as bool? ?? false,
        deleted: j['deleted'] as bool? ?? false,
        hidden: j['hidden'] as bool? ?? false,
        reportedByMe: j['reportedByMe'] as bool? ?? false,
        replyToName: j['replyToName'] as String?,
      );
}
