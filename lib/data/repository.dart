import 'dart:typed_data';

import 'marking.dart';
import 'models.dart';

const quickTestSize = 15;

/// Answers uploaded later than this after a mock closes are kept but not ranked.
const lateUploadLimit = Duration(hours: 24);
const targetYears = [2027, 2028, 2029, 2030];

class DashboardData {
  const DashboardData({
    required this.user,
    required this.streak,
    required this.qotd,
    required this.qotdAnswer,
    required this.note,
    required this.analytics,
    required this.inProgress,
    required this.mocks,
    required this.recent,
  });
  final UserProfile user;
  final Streak streak;
  final Question? qotd;
  final QotdAnswer? qotdAnswer;
  final DailyNote? note;
  final Analytics analytics;
  final MockTest? inProgress;
  final List<MockTest> mocks;
  final List<AttemptResult> recent;
}

/// A Full-Length Mock paper for offline use. Questions carry no answer key or explanations.
class PaperDownload {
  const PaperDownload({
    required this.attemptId,
    required this.test,
    required this.questions,
    required this.serverTime,
    this.liveEndsAt,
    this.practice = false,
    this.images = const {},
  });
  final String attemptId;
  final MockTest test;
  final List<Question> questions;
  /// The server's clock when the paper was issued: the anchor for the exam's own clock.
  final DateTime serverTime;
  final DateTime? liveEndsAt;
  final bool practice;

  /// Every figure in the paper ([image:id] and question images) by id, so the exam needs no internet.
  final Map<String, Uint8List> images;
}

/// The server's verdict on a practice answer, with the key and explanation it reveals.
class PracticeVerdict {
  const PracticeVerdict({required this.verdict, required this.correct, this.explanation});
  final Verdict verdict;
  final Set<int> correct;
  final String? explanation;
}

/// A finished offline attempt, sent once the phone is back online. Times are server time,
/// worked out on the phone from the download anchor plus time-since-boot.
class ExamSubmission {
  const ExamSubmission({
    required this.attemptId,
    required this.testId,
    required this.answers,
    required this.marked,
    required this.startedAt,
    required this.submittedAt,
    required this.elapsedSeconds,
    required this.reason,
    this.warnings = 0,
    this.violations = const [],
    this.rebooted = false,
  });
  final String attemptId;
  final String testId;
  final Map<String, Set<int>> answers;
  final Set<String> marked;
  final DateTime startedAt;
  final DateTime submittedAt;
  final int elapsedSeconds;
  final String reason; // student, timeUp, connection
  final int warnings;
  final List<({String type, DateTime at})> violations;
  final bool rebooted;
}

class AuthException implements Exception {
  const AuthException(this.message, [this.code]);
  final String message;

  /// The server's own code, when it gave one: NO_ACCOUNT, ACCOUNT_EXISTS, OTP_INVALID…
  final String? code;

  /// Log-in with a number that has no account yet: offer sign-up.
  bool get noAccount => code == 'NO_ACCOUNT';

  /// Sign-up with a number that already has an account: offer log-in.
  bool get accountExists => code == 'ACCOUNT_EXISTS';
  @override
  String toString() => message;
}

/// Seconds a student waits before asking for another code, when the server doesn't say.
/// The wait before the first resend. The server sends the real wait with every code: it grows to
/// 1 minute, 2 minutes and 30 minutes, and after the fourth resend nothing is sent for 24 hours.
const otpResendSeconds = 30;

/// A failed request with a message that can be shown to the student as is.
class RepoException implements Exception {
  const RepoException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Shown while a Full-Length Mock the student still has to sit (open or upcoming, not yet
/// submitted) contains the question. Same wording as the website; doesn't name the mock.
const mockLockedMessage = 'This discussion opens after you submit the mock test that includes this question.';

/// Same wording as the website (src/lib/reserved.ts).
const reservedMessage = "This question is part of a mock test that's still open. It will be back in practice after the mock closes.";

const resultPendingMessage = 'Your result isn’t out yet. It will appear in Mock Tests when results are released.';

/// Same wording as the website (src/lib/revision.ts).
const revisionLockedMessage = 'You can save this question once the mock test result is declared.';

/// The discussion is closed to this student for now (see [mockLockedMessage]).
class DiscussionLocked extends RepoException {
  const DiscussionLocked([super.message = mockLockedMessage]);
}

/// Everything the app needs from the server. The UI only talks to this interface.
/// ApiRepository (api_repository.dart) is the real one: HTTP against neetora.com with a Better
/// Auth session token. [MockRepository] holds sample data for tests.
abstract class Repository {
  // Auth
  Future<UserProfile?> restoreSession();
  // Students have no password: a mobile number and a 6-digit code by SMS. [mobile] is the ten
  // digits. Both "request" calls send the code and answer with the seconds to wait before
  // another may be asked for; calling the same one again resends.
  Future<int> requestLoginOtp(String mobile);
  Future<int> requestSignUpOtp({required String name, required String mobile, required String state, required String city, int? targetYear});
  /// Signs in. After [requestSignUpOtp] it creates the account first.
  Future<UserProfile> verifyOtp({required String mobile, required String code});
  /// For accounts made before state and city were asked at sign-up.
  Future<UserProfile> completeProfile({required String state, required String city});
  Future<UserProfile> updateProfile({required String name, required String state, required String city, int? targetYear});
  Future<UserProfile> setEmailAlerts(bool on);
  /// Sends a 6-digit code to [email]; answers with the seconds to wait before asking again.
  Future<int> requestEmailCode(String email);
  /// Saves the email the code was sent to.
  Future<UserProfile> confirmEmailCode(String code);
  /// Permanent. The server needs a log-in from the last 24 hours.
  Future<void> deleteAccount();
  Future<void> signOut();

  // Home
  Future<DashboardData> dashboard();
  Future<Streak> streak();
  Future<AlertsData> alerts();
  Future<void> markAlertsSeen();
  Future<QotdAnswer> answerQotd(Set<int> selected);

  // Mock tests
  Future<List<MockTest>> mockTests();
  Future<MockTest> mockTest(String id);
  /// Issues the paper for an offline attempt (needs internet). [onProgress] runs from 0 to 1.
  Future<PaperDownload> downloadPaper(String testId, {void Function(double progress)? onProgress});
  /// Sends a finished attempt. Same attemptId twice returns the same result (safe to retry).
  /// More than 24 hours after the mock closed, it's accepted but marked late and not ranked.
  /// Returns the id the result opens under. Safe to repeat: the first upload stands.
  Future<String> uploadSubmission(ExamSubmission submission);

  /// Throws [RepoException] with [resultPendingMessage] while the mock's results are held back.
  Future<AttemptResult> result(String attemptId);

  // Quick tests
  Future<List<CuratedQuiz>> curatedQuizzes();
  Future<List<QuickTestRecord>> quickTestHistory();
  /// Starts a random subject test, or a Neetora curated quiz when [quizId] is given.
  Future<QuickSession> startQuickTest({Subject? subject, String? quizId});
  Future<QuickSession> quickSession(String id);
  Future<QuickVerdict> answerQuick(String sessionId, String questionId, Set<int> picked, int timeSpentSec);
  Future<void> finishQuick(String sessionId);

  // Chapter practice
  Future<List<Chapter>> chapters(Subject subject);
  Future<Chapter> chapter(String id);
  Future<List<Question>> chapterQuestions(String chapterId);
  /// Checks and records a practice answer (chapter practice or revision). The server grades it
  /// and reveals the key. A correct answer takes the question off "My mistakes"; a wrong one adds it.
  /// Throws [RepoException] with [reservedMessage] while an open mock holds the question.
  Future<PracticeVerdict> answerPractice(String questionId, Set<int> picked);

  // Revision
  /// Ids of every question the student has saved. Loaded once after sign-in and kept in [AppState].
  Future<Set<String>> savedQuestionIds();
  /// Throws [RepoException] with [revisionLockedMessage] for a Full-Length Mock's question while
  /// the mock can still be sat or its result isn't declared.
  Future<void> setSaved(String questionId, {required bool saved});
  /// Saved questions, or every question whose latest answer (mock, practice, Quick Test,
  /// Question of the Day) was wrong or partly right. Mock answers count once results are out.
  /// Questions of a Full-Length Mock that's still open, upcoming or awaiting its result are left
  /// out and counted in [RevisionList.hidden].
  Future<RevisionList> revision(RevisionTab tab);

  // Analytics
  Future<Analytics> analytics();

  // Reports and discussion
  Future<void> reportQuestion(String questionId, {required String reason, String message = ''});
  /// Throws [DiscussionLocked] while a mock containing the question is running, open or
  /// upcoming and the student hasn't submitted it, so answers can't leak to anyone still to sit it.
  Future<CommentsPage> comments(String questionId, {String? cursor});
  /// Posts a comment, or a reply when [replyToId] is set. Returns the comment and the thread it joined (null for a new thread).
  Future<(CommentView, String?)> postComment(String questionId, {required String body, List<Uint8List> images = const [], String? replyToId});
  Future<void> deleteComment(String commentId);
  Future<void> reportComment(String commentId, String reason);
}
