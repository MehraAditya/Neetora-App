import 'dart:async';

import '../data/repository.dart';
import '../platform/device.dart';
import 'exam_store.dart';
import 'figures.dart';
import 'offline_session.dart';

/// Offline Full-Length Mocks: download the paper while online, sit the exam in airplane mode
/// with everything kept on the phone (encrypted), and send the answers when the phone is next
/// online. Nothing tells the student about the upload: it just happens.
class OfflineExams {
  OfflineExams({required this.repo, ExamStore? store, DeviceGuard? device})
      : store = store ?? ExamStore(),
        device = device ?? DeviceGuard.instance;

  final Repository repo;
  final ExamStore store;
  final DeviceGuard device;

  /// Called after answers reach the server, so screens can show the result.
  void Function()? onUploaded;

  bool _syncing = false;

  /// The attempt this phone holds for [testId] (not yet sent), if any.
  Future<OfflineSession?> openFor(String testId) async => _withFigures(await store.openFor(testId));

  Future<OfflineSession?> load(String attemptId) async => _withFigures(await store.load(attemptId));

  final _figuresLoaded = <String>{};

  /// Makes the paper's figures available to the exam screen without internet.
  Future<OfflineSession?> _withFigures(OfflineSession? s) async {
    if (s == null || s.submitted || !_figuresLoaded.add(s.attemptId)) return s;
    try {
      Figures.addAll(await store.loadFigures(s.attemptId));
    } catch (_) {
      _figuresLoaded.remove(s.attemptId);
    }
    return s;
  }

  /// Gets the paper (needs internet) and keeps it on the phone, recording the server's time
  /// together with the phone's time-since-boot as the exam clock's anchor.
  Future<OfflineSession> download(String testId, {void Function(double)? onProgress}) async {
    final existing = await store.openFor(testId);
    if (existing != null) {
      onProgress?.call(1);
      return existing;
    }
    final p = await repo.downloadPaper(testId, onProgress: (v) => onProgress?.call(v * 0.95));
    final s = OfflineSession(
      attemptId: p.attemptId,
      testId: p.test.id,
      title: p.test.title,
      durationSec: p.test.durationMinutes * 60,
      questions: p.questions,
      marksCorrect: p.test.marksCorrect,
      marksWrong: p.test.marksWrong,
      partialMarking: p.test.partialMarking,
      proctored: p.test.proctored,
      practice: p.practice,
      liveEndsAtServerMs: p.liveEndsAt?.millisecondsSinceEpoch,
      serverTimeAtDownloadMs: p.serverTime.millisecondsSinceEpoch,
      monoAtDownloadMs: await device.elapsedRealtimeMs(),
      bootAtDownload: await device.bootCount(),
    );
    if (p.images.isNotEmpty) {
      await store.saveFigures(s.attemptId, p.images);
      Figures.addAll(p.images);
      _figuresLoaded.add(s.attemptId);
    }
    await store.save(s);
    onProgress?.call(1);
    return s;
  }

  Future<void> save(OfflineSession s) => store.save(s);

  /// Locks the attempt: no more changes once this has run.
  Future<void> submit(OfflineSession s, SubmitReason reason, {required int monoNowMs, required int bootNow}) async {
    if (s.submitted) return;
    s.elapsedMsSaved = s.elapsedMs(monoNowMs, bootNow).clamp(0, s.durationSec * 1000);
    s.submittedServerMs = s.serverNowMs(monoNowMs, bootNow);
    s.submitReason = reason;
    await store.save(s);
    unawaited(syncPending());
  }

  static ExamSubmission submissionFor(OfflineSession s) => ExamSubmission(
        attemptId: s.attemptId,
        testId: s.testId,
        answers: s.answers,
        marked: s.marked,
        startedAt: DateTime.fromMillisecondsSinceEpoch(s.startedServerMs ?? s.serverTimeAtDownloadMs),
        submittedAt: DateTime.fromMillisecondsSinceEpoch(s.submittedServerMs!),
        elapsedSeconds: s.elapsedMsSaved ~/ 1000,
        reason: s.submitReason!.name,
        warnings: s.warnings,
        violations: [for (final v in s.violations) (type: v.type, at: DateTime.fromMillisecondsSinceEpoch(v.atServerMs))],
        rebooted: s.rebooted,
      );

  /// Sends every submitted attempt that hasn't reached the server, if the phone is online.
  /// Quiet by design: failures are retried on the next call.
  Future<int> syncPending() async {
    if (_syncing) return 0;
    _syncing = true;
    var sent = 0;
    try {
      final pending = await store.pendingUploads();
      if (pending.isEmpty) return 0;
      if (device.supported && !(await device.offlineStatus()).online) return 0;
      for (final s in pending) {
        try {
          s.resultId = await repo.uploadSubmission(submissionFor(s));
          s.uploaded = true;
          await store.save(s);
          sent++;
        } catch (_) {
          // Try again next time.
        }
      }
    } finally {
      _syncing = false;
    }
    if (sent > 0) onUploaded?.call();
    return sent;
  }
}
