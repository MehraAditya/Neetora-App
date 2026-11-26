// Plain data classes. They mirror the web app's Prisma models closely enough
// that the future REST API can map onto them with simple fromJson factories.

enum Subject {
  physics('physics', 'Physics'),
  chemistry('chemistry', 'Chemistry'),
  botany('botany', 'Botany'),
  zoology('zoology', 'Zoology');

  const Subject(this.slug, this.label);
  final String slug;
  final String label;
}

class UserProfile {
  const UserProfile({required this.name, required this.email, this.mobile, this.targetYear});
  final String name;
  final String email;
  final String? mobile;
  final int? targetYear;

  String get firstName => name.trim().split(' ').first;
  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
  bool get profileComplete => mobile != null && mobile!.isNotEmpty;

  UserProfile copyWith({String? name, String? mobile, int? targetYear}) =>
      UserProfile(name: name ?? this.name, email: email, mobile: mobile ?? this.mobile, targetYear: targetYear ?? this.targetYear);
}

class Chapter {
  const Chapter({required this.id, required this.subject, required this.name, required this.questionCount, this.attempted = 0, this.correct = 0});
  final String id;
  final Subject subject;
  final String name;
  final int questionCount;
  final int attempted;
  final int correct;

  int get accuracy => attempted == 0 ? 0 : (correct * 100 / attempted).round();
}

class Question {
  const Question({
    required this.id,
    required this.subject,
    required this.chapterId,
    required this.text,
    required this.options,
    required this.correct,
    this.explanation,
  });
  final String id;
  final Subject subject;
  final String chapterId;
  final String text;
  final List<String> options; // always 4: A–D
  final Set<int> correct; // option indexes; more than one for "multiple" questions
  final String? explanation;

  bool get multi => correct.length > 1;

  bool isCorrect(Set<int> picked) => picked.length == correct.length && picked.containsAll(correct);
}

const optionLetters = ['A', 'B', 'C', 'D'];

enum MockState { open, upcoming, inProgress, pendingResults, results, closed }

class MockTest {
  const MockTest({
    required this.id,
    required this.title,
    required this.durationMinutes,
    required this.questionCount,
    required this.state,
    this.marksCorrect = 4,
    this.marksWrong = -1,
    this.opensAt,
    this.releaseAt,
    this.live = false,
    this.lateEntryMinutes = 30,
    this.attemptId,
    this.resultId,
    this.sections = const {},
  });
  final String id;
  final String title;
  final int durationMinutes;
  final int questionCount;
  final MockState state;
  final double marksCorrect;
  final double marksWrong;
  final DateTime? opensAt;
  final DateTime? releaseAt;
  final bool live;
  final int lateEntryMinutes;
  final String? attemptId;
  final String? resultId;
  final Map<Subject, int> sections;

  double get maxMarks => questionCount * marksCorrect;
}

class SectionScore {
  const SectionScore({required this.subject, required this.score, required this.maxScore, required this.correct, required this.incorrect, required this.total});
  final Subject subject;
  final double score;
  final double maxScore;
  final int correct;
  final int incorrect;
  final int total;
  int get attempted => correct + incorrect;
  int get accuracy => attempted == 0 ? 0 : (correct * 100 / attempted).round();
}

class AttemptResult {
  const AttemptResult({
    required this.id,
    required this.testId,
    required this.title,
    required this.date,
    required this.score,
    required this.maxScore,
    required this.correct,
    required this.incorrect,
    required this.unattempted,
    required this.timeTakenSeconds,
    required this.sections,
    required this.questions,
    required this.answers,
    this.rank,
    this.candidates,
    this.percentile,
    this.ranked = true,
  });
  final String id;
  final String testId;
  final String title;
  final DateTime date;
  final double score;
  final double maxScore;
  final int correct;
  final int incorrect;
  final int unattempted;
  final int timeTakenSeconds;
  final List<SectionScore> sections;
  final List<Question> questions;
  final Map<String, Set<int>> answers;
  final int? rank;
  final int? candidates;
  final double? percentile;
  final bool ranked;

  int get pct => maxScore == 0 ? 0 : (score * 100 / maxScore).round().clamp(0, 100);
  int get accuracy => (correct + incorrect) == 0 ? 0 : (correct * 100 / (correct + incorrect)).round();
  double get negativeMarks => incorrect * 1.0;
}

class Streak {
  const Streak({required this.current, required this.longest, required this.activeToday, required this.lastSevenDays});
  final int current;
  final int longest;
  final bool activeToday;
  final List<bool> lastSevenDays; // oldest first, today last
}

class DailyNote {
  const DailyNote({required this.title, required this.body, this.subject});
  final String title;
  final String body;
  final Subject? subject;
}

class QotdAnswer {
  const QotdAnswer({required this.selected, required this.isCorrect, required this.percentCorrect, required this.answeredBy});
  final Set<int> selected;
  final bool isCorrect;
  final int percentCorrect;
  final int answeredBy;
}

class TrendPoint {
  const TrendPoint({required this.title, required this.pct, required this.date});
  final String title;
  final int pct;
  final DateTime date;
}

class Analytics {
  const Analytics({
    required this.testsTaken,
    required this.avgScorePct,
    required this.accuracy,
    required this.questionsSolved,
    required this.quickSolved,
    required this.bestScore,
    required this.bestScoreMax,
    required this.avgSecondsPerQuestion,
    required this.trend,
    required this.subjectAccuracy,
    required this.chapters,
  });
  final int testsTaken;
  final int avgScorePct;
  final int accuracy;
  final int questionsSolved;
  final int quickSolved;
  final double bestScore;
  final double bestScoreMax;
  final int avgSecondsPerQuestion;
  final List<TrendPoint> trend;
  final Map<Subject, int> subjectAccuracy;
  final List<Chapter> chapters; // attempted chapters

  List<Chapter> get _eligible => chapters.where((c) => c.attempted >= 2).toList();
  List<Chapter> get weakest => _eligible..sort((a, b) => a.accuracy.compareTo(b.accuracy));
  List<Chapter> get strongest => _eligible..sort((a, b) => b.accuracy.compareTo(a.accuracy));
}

class QuickTestRecord {
  const QuickTestRecord({required this.id, required this.title, required this.date, required this.correct, required this.total, this.subject});
  final String id;
  final String title;
  final Subject? subject;
  final DateTime date;
  final int correct;
  final int total;
}

/// A curated quiz published by BYD Education (Admin → Quick Quizzes on the web).
class CuratedQuiz {
  const CuratedQuiz({required this.id, required this.title, required this.questionCount, this.subject});
  final String id;
  final String title;
  final int questionCount;
  final Subject? subject;
}
