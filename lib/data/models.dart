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
  const UserProfile({required this.name, this.email = '', this.mobile, this.state, this.city, this.targetYear, this.memberSince, this.emailAlerts = true});
  final String name;

  /// Empty until the student adds one on their profile.
  final String email;

  /// The log-in: +91XXXXXXXXXX.
  final String? mobile;
  final String? state;
  final String? city;
  final int? targetYear;
  final DateTime? memberSince;

  /// Alert emails (new mocks, results, news) are on until the student switches them off.
  final bool emailAlerts;

  String get firstName => name.trim().split(' ').first;
  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
  bool get hasEmail => email.isNotEmpty;

  /// Accounts made before state and city were asked at sign-up give them on their next visit.
  bool get profileComplete => (state ?? '').isNotEmpty && (city ?? '').isNotEmpty;

  UserProfile copyWith({String? name, String? email, String? mobile, String? state, String? city, int? targetYear, bool? emailAlerts}) => UserProfile(
        name: name ?? this.name,
        email: email ?? this.email,
        mobile: mobile ?? this.mobile,
        state: state ?? this.state,
        city: city ?? this.city,
        targetYear: targetYear ?? this.targetYear,
        memberSince: memberSince,
        emailAlerts: emailAlerts ?? this.emailAlerts,
      );
}

/// One alert: news from Neetora, a new mock test, or a declared result.
class AppAlert {
  const AppAlert({required this.id, required this.kind, required this.title, required this.body, this.link, required this.createdAt, required this.unread});
  final String id;

  /// "news", "mock" or "result".
  final String kind;
  final String title;
  final String body;

  /// A page of the website, e.g. "/tests".
  final String? link;
  final DateTime createdAt;
  final bool unread;
}

class AlertsData {
  const AlertsData({required this.unread, required this.alerts});
  final int unread;
  final List<AppAlert> alerts;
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
    this.imageUrl,
    this.multiCorrect,
  });
  final String id;
  final Subject subject;
  final String chapterId;
  /// Rich text: <sub>, <sup>, <b>, <i>, <u>, <br>, Match List <table>s and [image:id] figures.
  final String text;
  /// Optional figure shown under the question text.
  final String? imageUrl;
  final List<String> options; // always 4: A–D
  final Set<int> correct; // option indexes; more than one for "multiple" questions
  final String? explanation;

  /// Set on offline mock papers, which carry no answer key; otherwise worked out from [correct].
  final bool? multiCorrect;

  bool get multi => multiCorrect ?? correct.length > 1;

  bool isCorrect(Set<int> picked) => picked.length == correct.length && picked.containsAll(correct);

  /// The same question with its answer key. The server sends questions without the key and
  /// reveals it only once the student has answered.
  Question withKey(Set<int> key, [String? explanation]) => Question(
        id: id,
        subject: subject,
        chapterId: chapterId,
        text: text,
        options: options,
        correct: key,
        explanation: explanation ?? this.explanation,
        imageUrl: imageUrl,
        multiCorrect: multiCorrect,
      );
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
    this.partialMarking = false,
    this.opensAt,
    this.releaseAt,
    this.closesAt,
    this.proctored = false,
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
  final bool partialMarking;
  final DateTime? opensAt;
  final DateTime? releaseAt;
  /// When entry closes for everyone (anytime mocks may have none).
  final DateTime? closesAt;
  /// Admin's choice per mock: block screenshots and screen recording, and record violations
  /// (airplane mode off, Wi-Fi on, leaving the app, phone restart) with the result.
  final bool proctored;
  final bool live;
  final int lateEntryMinutes;
  final String? attemptId;
  final String? resultId;
  final Map<Subject, int> sections;

  double get maxMarks => questionCount * marksCorrect;
}

class SectionScore {
  const SectionScore({required this.subject, required this.score, required this.maxScore, required this.correct, required this.incorrect, required this.total, this.partial = 0});
  final Subject subject;
  final double score;
  final double maxScore;
  final int correct;
  final int incorrect;
  final int partial;
  final int total;
  int get attempted => correct + incorrect + partial;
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
    this.marked = const {},
    this.partial = 0,
    this.lateUpload = false,
    this.violations = const [],
    this.rank,
    this.candidates,
    this.percentile,
    this.ranked = true,
    this.revisionLocked = false,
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
  /// Questions the student marked for review.
  final Set<String> marked;
  final int partial;
  /// Answers reached the server more than 24 hours after the mock closed: kept, but not ranked.
  final bool lateUpload;
  /// What was recorded during a proctored mock (for admins), e.g. "airplane_off".
  final List<String> violations;
  final int? rank;
  final int? candidates;
  final double? percentile;
  final bool ranked;

  /// The mock still keeps its questions out of Revision (others can still sit it, or the result
  /// isn't declared): the solutions show no Save button. Same rule as the website.
  final bool revisionLocked;

  int get pct => maxScore == 0 ? 0 : (score * 100 / maxScore).round().clamp(0, 100);
  int get attempted => correct + incorrect + partial;
  int get accuracy => attempted == 0 ? 0 : (correct * 100 / attempted).round();
  double get negativeMarks => incorrect * 1.0;
}

class Streak {
  const Streak({required this.current, required this.longest, required this.activeToday, required this.lastSevenDays, this.answersToday = 0});
  final int current;
  final int longest;
  final bool activeToday;
  final int answersToday;
  final List<bool> lastSevenDays; // oldest first, today last
}

class DailyNote {
  const DailyNote({required this.title, required this.body, this.subject});
  final String title;
  final String body;
  final Subject? subject;
}

class QotdAnswer {
  const QotdAnswer({required this.selected, required this.isCorrect, required this.percentCorrect, required this.answeredBy, this.correct, this.explanation});
  final Set<int> selected;
  final bool isCorrect;
  final int percentCorrect;
  final int answeredBy;

  /// The answer key and explanation, revealed by the server together with the verdict.
  final Set<int>? correct;
  final String? explanation;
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
  const QuickTestRecord({required this.id, required this.title, required this.date, required this.correct, required this.total, this.subject, this.quizId, this.answered = 0, this.inProgress = false});
  final String id;
  final String title;
  final Subject? subject;
  final String? quizId;
  final DateTime date;
  final int correct;
  final int answered;
  final int total;
  final bool inProgress;

  int get score => correct * 4 - (answered - correct);
}

/// A Quick Test being taken or already finished. Questions can be answered in any
/// order or skipped; each answer is checked straight away.
class QuickSession {
  QuickSession({required this.id, required this.title, required this.questions, required this.startedAt, this.subject, this.quizId, Map<String, QuickVerdict>? verdicts, this.finishedAt})
      : verdicts = verdicts ?? {};
  final String id;
  final String title;
  final Subject? subject;
  final String? quizId; // set for Neetora curated quizzes
  final List<Question> questions;
  final DateTime startedAt;
  final Map<String, QuickVerdict> verdicts;
  DateTime? finishedAt;

  int get correct => verdicts.values.where((v) => v.isCorrect).length;
  int get wrong => verdicts.length - correct;
  int get skipped => questions.length - verdicts.length;
  double get score => correct * 4.0 - wrong;
  bool get finished => finishedAt != null;
  bool get allAnswered => verdicts.length == questions.length;
}

class QuickVerdict {
  const QuickVerdict({required this.selected, required this.isCorrect, required this.correctOption, required this.timeSpentSec});
  final Set<int> selected;
  final bool isCorrect;
  final Set<int> correctOption;
  final int timeSpentSec;
}

// ---- Discussion ------------------------------------------------------------------

const commentMaxChars = 300;
const commentMaxImages = 2;
const deletedCommentText = 'This comment was deleted.';

const commentReportReasons = [
  ('spam', 'Spam or ads'),
  ('abusive', 'Abusive or rude'),
  ('misleading', 'Wrong or misleading'),
  ('photo', 'Inappropriate photo'),
  ('other', 'Something else'),
];

const questionReportReasons = [
  ('wrong_answer', 'The answer key is wrong'),
  ('typo', 'Typo or formatting problem'),
  ('unclear', 'The question is unclear or incomplete'),
  ('figure', 'Figure or image is missing or wrong'),
  ('other', 'Something else'),
];

/// A photo on a comment: a URL from the server, or bytes for one just posted.
class CommentImage {
  const CommentImage({this.url, this.bytes});
  final String? url;
  final List<int>? bytes;
}

class CommentView {
  const CommentView({
    required this.id,
    required this.author,
    required this.body,
    required this.createdAt,
    this.images = const [],
    this.isTeam = false,
    this.mine = false,
    this.deleted = false,
    this.hidden = false,
    this.reportedByMe = false,
    this.replyToName,
  });
  final String id;
  final String author; // name only, as on the website
  final String body;
  final DateTime createdAt;
  final List<CommentImage> images;
  final bool isTeam;
  final bool mine;
  final bool deleted;
  final bool hidden; // auto-hidden after 3 reports; only moderators see it
  final bool reportedByMe;
  final String? replyToName;

  CommentView erased() => CommentView(id: id, author: '', body: '', createdAt: createdAt, deleted: true);

  CommentView withReported() => CommentView(
        id: id,
        author: author,
        body: body,
        createdAt: createdAt,
        images: images,
        isTeam: isTeam,
        mine: mine,
        deleted: deleted,
        hidden: hidden,
        reportedByMe: true,
        replyToName: replyToName,
      );
}

class CommentThread {
  CommentThread({required this.comment, List<CommentView>? replies}) : replies = replies ?? [];
  CommentView comment;
  final List<CommentView> replies;
}

class CommentsPage {
  const CommentsPage({required this.threads, required this.total, this.nextCursor, this.canModerate = false});
  final List<CommentThread> threads;
  final int total;
  final String? nextCursor;
  final bool canModerate;
}


/// A curated quiz published by Neetora (Admin → Quick Quizzes on the web).
class CuratedQuiz {
  const CuratedQuiz({required this.id, required this.title, required this.questionCount, this.subject});
  final String id;
  final String title;
  final int questionCount;
  final Subject? subject;
}

// ---- Revision ------------------------------------------------------------------

/// "My mistakes": questions whose latest answer was wrong or partly right. "Saved": bookmarked.
enum RevisionTab { mistakes, saved }

/// Where a wrong answer was given. Same labels as the website.
enum AnswerSource {
  mock('Mock test'),
  practice('Practice'),
  quickTest('Quick Test'),
  qotd('Question of the Day');

  const AnswerSource(this.label);
  final String label;
}

class RevisionEntry {
  const RevisionEntry({required this.question, required this.chapter, required this.at, this.source});
  final Question question;
  final String chapter;

  /// When it was saved, or when the wrong answer was given.
  final DateTime at;

  /// Where the wrong answer was given (mistakes only).
  final AnswerSource? source;
}

class RevisionList {
  const RevisionList({required this.entries, this.hidden = 0});

  /// Newest first.
  final List<RevisionEntry> entries;

  /// Questions left out while a mock that includes them is still open (see [reservedMessage]).
  final int hidden;
}
