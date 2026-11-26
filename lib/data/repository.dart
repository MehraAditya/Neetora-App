import 'dart:typed_data';

import 'models.dart';

const quickTestSize = 15;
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

class ExamPaper {
  const ExamPaper({required this.attemptId, required this.test, required this.questions, required this.endsAt, this.answers = const {}, this.marked = const {}});
  final String attemptId;
  final MockTest test;
  final List<Question> questions;
  final DateTime endsAt;
  final Map<String, Set<int>> answers;
  final Set<String> marked;
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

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

/// The discussion is closed to this student for now (see [mockLockedMessage]).
class DiscussionLocked extends RepoException {
  const DiscussionLocked() : super(mockLockedMessage);
}

/// Everything the app needs from the server. The UI only talks to this
/// interface; [MockRepository] backs it until the BYD Prep API is published,
/// then an ApiRepository (HTTP + Better Auth session token) replaces it.
abstract class Repository {
  // Auth
  Future<UserProfile?> restoreSession();
  Future<UserProfile> signIn({required String email, required String password});
  Future<UserProfile> signInWithGoogle();
  Future<UserProfile> signUp({required String name, required String email, required String mobile, required String password, int? targetYear});
  Future<void> sendPasswordReset(String email);
  Future<UserProfile> completeProfile({required String mobile, int? targetYear});
  Future<UserProfile> updateProfile({required String name, int? targetYear});
  Future<void> changePassword({required String current, required String next});
  Future<void> deleteAccount();
  Future<void> signOut();

  // Home
  Future<DashboardData> dashboard();
  Future<Streak> streak();
  Future<QotdAnswer> answerQotd(Set<int> selected);

  // Mock tests
  Future<List<MockTest>> mockTests();
  Future<MockTest> mockTest(String id);
  Future<ExamPaper> startAttempt(String testId);
  Future<void> saveAnswer(String attemptId, String questionId, Set<int> selected);
  Future<void> saveMarked(String attemptId, Set<String> marked);
  Future<AttemptResult> submitAttempt(String attemptId, {required Map<String, Set<int>> answers, required Set<String> marked, required int timeTakenSeconds});
  Future<AttemptResult> result(String attemptId);

  // Quick tests
  Future<List<CuratedQuiz>> curatedQuizzes();
  Future<List<QuickTestRecord>> quickTestHistory();
  /// Starts a random subject test, or a BYD curated quiz when [quizId] is given.
  Future<QuickSession> startQuickTest({Subject? subject, String? quizId});
  Future<QuickSession> quickSession(String id);
  Future<QuickVerdict> answerQuick(String sessionId, String questionId, Set<int> picked, int timeSpentSec);
  Future<void> finishQuick(String sessionId);

  // Chapter practice
  Future<List<Chapter>> chapters(Subject subject);
  Future<Chapter> chapter(String id);
  Future<List<Question>> chapterQuestions(String chapterId);
  Future<void> recordPractice(String chapterId, {required bool correct});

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
