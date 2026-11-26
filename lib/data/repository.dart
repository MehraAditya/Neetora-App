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
  const ExamPaper({required this.attemptId, required this.test, required this.questions, required this.endsAt, this.answers = const {}});
  final String attemptId;
  final MockTest test;
  final List<Question> questions;
  final DateTime endsAt;
  final Map<String, Set<int>> answers;
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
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
  Future<AttemptResult> submitAttempt(String attemptId, {required Map<String, Set<int>> answers, required int timeTakenSeconds});
  Future<AttemptResult> result(String attemptId);

  // Quick tests and practice
  Future<List<Question>> quickTest(Subject subject);
  Future<List<CuratedQuiz>> curatedQuizzes();
  Future<List<Question>> curatedQuiz(String id);
  Future<void> recordQuiz({required String title, Subject? subject, required int correct, required int total});
  Future<List<QuickTestRecord>> quickTestHistory();
  Future<List<Chapter>> chapters(Subject subject);
  Future<Chapter> chapter(String id);
  Future<List<Question>> chapterQuestions(String chapterId);
  Future<void> recordPractice(String chapterId, {required bool correct});

  // Analytics
  Future<Analytics> analytics();

  // Community
  Future<void> reportQuestion(String questionId, String reason);
}
