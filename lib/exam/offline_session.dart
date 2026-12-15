import '../data/models.dart';
import '../platform/device.dart';

/// Warnings a student gets for coming back online during a mock. The next time after the last
/// warning, the test submits itself.
const maxConnectionWarnings = 3;

/// Why a test was submitted.
enum SubmitReason { student, timeUp, connection }

/// Result of checking the connection during the exam.
enum ConnectionEvent { fine, warning, stillBroken, autoSubmit }

/// Something recorded during a proctored mock, with the (server-anchored) time it happened.
class Violation {
  const Violation(this.type, this.atServerMs);
  final String type; // airplane_off, wifi_on, online, guided_access_off, screen_captured, left_app, restart
  final int atServerMs;

  Map<String, Object> toJson() => {'type': type, 'at': atServerMs};
  factory Violation.fromJson(Map<String, dynamic> j) => Violation(j['type'] as String, j['at'] as int);
}

/// One offline attempt at a Full-Length Mock, kept on the phone (encrypted) from download
/// until the server has the answers. The paper has no answer key or explanations: marking
/// happens on the server after upload.
///
/// Time never comes from the phone's date and time. At download the server's time is recorded
/// together with the phone's time-since-boot; everything after is measured on time-since-boot,
/// which can't be changed in settings, and converted back to server time when needed.
class OfflineSession {
  OfflineSession({
    required this.attemptId,
    required this.testId,
    required this.title,
    required this.durationSec,
    required this.questions,
    required this.serverTimeAtDownloadMs,
    required this.monoAtDownloadMs,
    required this.bootAtDownload,
    this.marksCorrect = 4,
    this.marksWrong = -1,
    this.partialMarking = false,
    this.proctored = false,
    this.practice = false,
    this.liveEndsAtServerMs,
    this.startedMonoMs,
    this.startedServerMs,
    this.bootAtStart,
    this.elapsedMsSaved = 0,
    Map<String, Set<int>>? answers,
    Set<String>? marked,
    Set<String>? visited,
    this.warnings = 0,
    List<Violation>? violations,
    this.rebooted = false,
    this.connectionOk = true,
    this.submitReason,
    this.submittedServerMs,
    this.uploaded = false,
    this.resultId,
  })  : answers = answers ?? {},
        marked = marked ?? {},
        visited = visited ?? {},
        violations = violations ?? [];

  final String attemptId;
  final String testId;
  final String title;
  final int durationSec;
  final List<Question> questions;
  final double marksCorrect;
  final double marksWrong;
  final bool partialMarking;
  final bool proctored; // admin's choice: block screenshots and record violations
  final bool practice; // re-attempt of a mock whose results are out: not ranked
  final int? liveEndsAtServerMs; // fixed end for live slots

  // Clock anchors.
  final int serverTimeAtDownloadMs;
  final int monoAtDownloadMs;
  final int bootAtDownload;

  int? startedMonoMs;
  int? startedServerMs;
  int? bootAtStart;
  int elapsedMsSaved;

  final Map<String, Set<int>> answers;
  final Set<String> marked;
  final Set<String> visited;
  int warnings;
  final List<Violation> violations;
  bool rebooted;
  /// False while the phone is online during the exam (one warning per time it goes online).
  bool connectionOk;

  SubmitReason? submitReason;
  int? submittedServerMs;
  bool uploaded;
  String? resultId;

  bool get started => startedMonoMs != null;
  bool get submitted => submitReason != null;

  /// Server time now, estimated from time-since-boot. Only valid if the phone hasn't restarted
  /// since download; after a restart the last saved progress is used instead.
  int serverNowMs(int monoNowMs, int bootNow) {
    if (!rebooted && (bootNow == bootAtDownload || bootNow == -1) && monoNowMs >= monoAtDownloadMs) {
      return serverTimeAtDownloadMs + (monoNowMs - monoAtDownloadMs);
    }
    return (startedServerMs ?? serverTimeAtDownloadMs) + elapsedMsSaved;
  }

  /// Exam time used so far. Detects a restart (time-since-boot went back, or the boot count
  /// changed) and carries on from the last saved progress, recording it.
  int elapsedMs(int monoNowMs, int bootNow) {
    if (!started) return 0;
    final restarted = (bootAtStart != null && bootNow != -1 && bootNow != bootAtStart) || monoNowMs < startedMonoMs!;
    if (restarted) {
      rebooted = true;
      startedMonoMs = monoNowMs - elapsedMsSaved;
      bootAtStart = bootNow;
      record('restart', serverNowMs(monoNowMs, bootNow));
    }
    return monoNowMs - startedMonoMs!;
  }

  /// Milliseconds left: the test's own duration, capped by a live slot's fixed end.
  int remainingMs(int monoNowMs, int bootNow) {
    var left = durationSec * 1000 - elapsedMs(monoNowMs, bootNow);
    if (liveEndsAtServerMs != null) {
      final slotLeft = liveEndsAtServerMs! - serverNowMs(monoNowMs, bootNow);
      if (slotLeft < left) left = slotLeft;
    }
    return left < 0 ? 0 : left;
  }

  /// Violations are only recorded on proctored mocks (the admin's choice).
  void record(String type, int atServerMs) {
    if (proctored) violations.add(Violation(type, atServerMs));
  }

  /// Airplane mode must stay on with Wi-Fi and internet off. Each time the phone goes online
  /// counts one warning; after [maxConnectionWarnings] warnings, the next time submits the test.
  ConnectionEvent checkConnection(OfflineStatus status, int serverNow) {
    if (status.ok) {
      connectionOk = true;
      return ConnectionEvent.fine;
    }
    if (!connectionOk) return ConnectionEvent.stillBroken;
    connectionOk = false;
    warnings++;
    record(status.violation, serverNow);
    return warnings > maxConnectionWarnings ? ConnectionEvent.autoSubmit : ConnectionEvent.warning;
  }

  void start(int monoNowMs, int bootNow) {
    if (started) return;
    startedMonoMs = monoNowMs;
    bootAtStart = bootNow;
    startedServerMs = serverNowMs(monoNowMs, bootNow);
  }

  // ---- Storage -------------------------------------------------------------------------

  Map<String, Object?> toJson() => {
        'v': 1,
        'attemptId': attemptId,
        'testId': testId,
        'title': title,
        'durationSec': durationSec,
        'marksCorrect': marksCorrect,
        'marksWrong': marksWrong,
        'partialMarking': partialMarking,
        'proctored': proctored,
        'practice': practice,
        'liveEndsAtServerMs': liveEndsAtServerMs,
        'questions': [for (final q in questions) _questionToJson(q)],
        'serverTimeAtDownloadMs': serverTimeAtDownloadMs,
        'monoAtDownloadMs': monoAtDownloadMs,
        'bootAtDownload': bootAtDownload,
        'startedMonoMs': startedMonoMs,
        'startedServerMs': startedServerMs,
        'bootAtStart': bootAtStart,
        'elapsedMsSaved': elapsedMsSaved,
        'answers': {for (final e in answers.entries) e.key: e.value.toList()},
        'marked': marked.toList(),
        'visited': visited.toList(),
        'warnings': warnings,
        'violations': [for (final v in violations) v.toJson()],
        'rebooted': rebooted,
        'connectionOk': connectionOk,
        'submitReason': submitReason?.name,
        'submittedServerMs': submittedServerMs,
        'uploaded': uploaded,
        'resultId': resultId,
      };

  factory OfflineSession.fromJson(Map<String, dynamic> j) => OfflineSession(
        attemptId: j['attemptId'] as String,
        testId: j['testId'] as String,
        title: j['title'] as String,
        durationSec: j['durationSec'] as int,
        marksCorrect: (j['marksCorrect'] as num).toDouble(),
        marksWrong: (j['marksWrong'] as num).toDouble(),
        partialMarking: j['partialMarking'] as bool,
        proctored: j['proctored'] as bool,
        practice: j['practice'] as bool,
        liveEndsAtServerMs: j['liveEndsAtServerMs'] as int?,
        questions: [for (final q in j['questions'] as List) _questionFromJson(q as Map<String, dynamic>)],
        serverTimeAtDownloadMs: j['serverTimeAtDownloadMs'] as int,
        monoAtDownloadMs: j['monoAtDownloadMs'] as int,
        bootAtDownload: j['bootAtDownload'] as int,
        startedMonoMs: j['startedMonoMs'] as int?,
        startedServerMs: j['startedServerMs'] as int?,
        bootAtStart: j['bootAtStart'] as int?,
        elapsedMsSaved: j['elapsedMsSaved'] as int,
        answers: {for (final e in (j['answers'] as Map<String, dynamic>).entries) e.key: {...(e.value as List).cast<int>()}},
        marked: {...(j['marked'] as List).cast<String>()},
        visited: {...(j['visited'] as List).cast<String>()},
        warnings: j['warnings'] as int,
        violations: [for (final v in j['violations'] as List) Violation.fromJson(v as Map<String, dynamic>)],
        rebooted: j['rebooted'] as bool,
        connectionOk: j['connectionOk'] as bool? ?? true,
        submitReason: j['submitReason'] == null ? null : SubmitReason.values.byName(j['submitReason'] as String),
        submittedServerMs: j['submittedServerMs'] as int?,
        uploaded: j['uploaded'] as bool,
        resultId: j['resultId'] as String?,
      );
}

// The paper never carries the answer key: correct options and explanations stay on the server.
Map<String, Object?> _questionToJson(Question q) => {
      'id': q.id,
      'subject': q.subject.slug,
      'chapterId': q.chapterId,
      'text': q.text,
      'options': q.options,
      'multi': q.multi,
      'imageUrl': q.imageUrl,
    };

Question _questionFromJson(Map<String, dynamic> j) => paperQuestion(
      id: j['id'] as String,
      subject: Subject.values.byName(j['subject'] as String),
      chapterId: j['chapterId'] as String,
      text: j['text'] as String,
      options: (j['options'] as List).cast<String>(),
      multi: j['multi'] as bool,
      imageUrl: j['imageUrl'] as String?,
    );

/// A question as it travels in the offline paper: no correct options, no explanation.
/// [multi] is kept so the exam can say "one or more options are correct".
Question paperQuestion({
  required String id,
  required Subject subject,
  required String chapterId,
  required String text,
  required List<String> options,
  required bool multi,
  String? imageUrl,
}) =>
    Question(
      id: id,
      subject: subject,
      chapterId: chapterId,
      text: text,
      options: options,
      correct: const {},
      multiCorrect: multi,
      imageUrl: imageUrl,
    );
