// Offline Full-Length Mocks: paper without answer key, own clock, airplane-mode warnings,
// silent upload when online, and the 24-hour late rule.
import 'package:neetora/data/mock_repository.dart';
import 'package:neetora/data/models.dart';
import 'package:neetora/data/repository.dart';
import 'package:neetora/data/sample_questions.dart';
import 'package:neetora/exam/exam_store.dart';
import 'package:neetora/exam/offline_exams.dart';
import 'package:neetora/exam/offline_session.dart';
import 'package:neetora/platform/device.dart';
import 'package:flutter_test/flutter_test.dart';

/// A phone we control: time-since-boot, boot count and connection.
class FakeDevice implements DeviceGuard {
  int mono = 1000000;
  int boot = 7;
  OfflineStatus status = const OfflineStatus(airplane: true, wifi: false, online: false);

  void online() => status = const OfflineStatus(airplane: false, wifi: true, online: true);
  void offline() => status = const OfflineStatus(airplane: true, wifi: false, online: false);

  @override
  bool get supported => true;
  @override
  Future<OfflineStatus> offlineStatus() async => status;
  @override
  Future<void> openAirplaneSettings() async {}
  @override
  Future<void> openWifiSettings() async {}
  @override
  Future<int> elapsedRealtimeMs() async => mono;
  @override
  Future<int> bootCount() async => boot;
  @override
  Future<void> setSecure(bool on) async {}
}

Future<(MockRepository, OfflineExams, FakeDevice)> setup() async {
  final repo = MockRepository(latency: Duration.zero);
  await repo.verifyOtp(mobile: '9876543210', code: MockRepository.sampleOtp);
  final device = FakeDevice()..online(); // the paper is fetched while online
  final exams = OfflineExams(repo: repo, store: ExamStore(MemoryBackend()), device: device);
  return (repo, exams, device);
}

void main() {
  test('the paper on the phone has no answer key and no explanations', () async {
    final (_, exams, _) = await setup();
    final s = await exams.download('m-demo');
    expect(s.questions, hasLength(8));
    for (final q in s.questions) {
      expect(q.correct, isEmpty, reason: q.id);
      expect(q.explanation, isNull, reason: q.id);
    }
    // "One or more correct" is still shown where it applies.
    final multi = s.questions.where((q) => sampleQuestions.firstWhere((x) => x.id == q.id).multi);
    expect(multi.every((q) => q.multi), isTrue);
    // Stored encrypted-at-rest in production; here the memory store round-trips it.
    final again = await exams.load(s.attemptId);
    expect(again!.questions.first.text, s.questions.first.text);
  });

  test('the exam clock runs on time-since-boot, not the phone date', () async {
    final (_, exams, device) = await setup();
    final s = await exams.download('m-demo'); // 40 minutes
    s.start(device.mono, device.boot);
    device.mono += 10 * 60 * 1000; // 10 minutes later
    expect(s.remainingMs(device.mono, device.boot), 30 * 60 * 1000);
    // Server time is the download anchor plus elapsed time-since-boot.
    expect(s.serverNowMs(device.mono, device.boot) - s.serverTimeAtDownloadMs, device.mono - s.monoAtDownloadMs);
  });

  test('a phone restart is detected and the exam carries on from saved progress', () async {
    final (_, exams, device) = await setup();
    final s = await exams.download('m-demo');
    s.start(device.mono, device.boot);
    device.mono += 5 * 60 * 1000;
    s.elapsedMsSaved = s.elapsedMs(device.mono, device.boot); // 5 minutes saved
    device
      ..boot = 8
      ..mono = 20000; // restarted: time-since-boot starts again
    expect(s.elapsedMs(device.mono, device.boot), 5 * 60 * 1000);
    expect(s.rebooted, isTrue);
    expect(s.violations.map((v) => v.type), contains('restart')); // m-demo is proctored
  });

  test('three warnings for going online, then the next time submits', () async {
    final (_, exams, device) = await setup();
    final s = await exams.download('m-demo');
    device.offline();
    s.start(device.mono, device.boot);
    final online = const OfflineStatus(airplane: false, wifi: false, online: true);
    const ok = OfflineStatus(airplane: true, wifi: false, online: false);
    expect(s.checkConnection(online, 0), ConnectionEvent.warning); // 1
    expect(s.checkConnection(online, 0), ConnectionEvent.stillBroken); // staying online isn't a new warning
    expect(s.checkConnection(ok, 0), ConnectionEvent.fine);
    expect(s.checkConnection(online, 0), ConnectionEvent.warning); // 2
    s.checkConnection(ok, 0);
    expect(s.checkConnection(online, 0), ConnectionEvent.warning); // 3
    s.checkConnection(ok, 0);
    expect(s.checkConnection(online, 0), ConnectionEvent.autoSubmit); // 4th time: submit
    expect(s.warnings, 4);
    expect(s.violations.map((v) => v.type).toSet(), {'airplane_off'});
  });

  test('iPhone: offline, Guided Access and no screen capture are all needed', () async {
    final (_, exams, device) = await setup();
    final s = await exams.download('m-demo');
    s.start(device.mono, device.boot);
    const ok = OfflineStatus(airplane: true, wifi: false, online: false, ios: true, guidedAccess: true);
    const online = OfflineStatus(airplane: false, wifi: true, online: true, ios: true, guidedAccess: true);
    const noGuidedAccess = OfflineStatus(airplane: true, wifi: false, online: false, ios: true);
    const captured = OfflineStatus(airplane: true, wifi: false, online: false, ios: true, guidedAccess: true, captured: true);
    expect(ok.ok, isTrue);
    expect(ok.problem, isNull);
    for (final bad in [online, noGuidedAccess, captured]) {
      expect(bad.ok, isFalse);
      expect(bad.problem, isNotNull);
    }
    // Android statuses never ask for Guided Access.
    expect(const OfflineStatus(airplane: true, wifi: false, online: false).ok, isTrue);

    expect(s.checkConnection(online, 0), ConnectionEvent.warning);
    s.checkConnection(ok, 0);
    expect(s.checkConnection(noGuidedAccess, 0), ConnectionEvent.warning);
    s.checkConnection(ok, 0);
    expect(s.checkConnection(captured, 0), ConnectionEvent.warning);
    expect(s.warnings, 3);
    expect(s.violations.map((v) => v.type), ['online', 'guided_access_off', 'screen_captured']);
  });

  test('violations are only recorded when the admin made the mock proctored', () async {
    final s = OfflineSession(
      attemptId: 'a',
      testId: 't',
      title: 'T',
      durationSec: 60,
      questions: const [],
      serverTimeAtDownloadMs: 0,
      monoAtDownloadMs: 0,
      bootAtDownload: 1,
    );
    s.checkConnection(const OfflineStatus(airplane: false, wifi: true, online: true), 0);
    s.record('left_app', 0);
    expect(s.warnings, 1); // the airplane rule applies to every mock
    expect(s.violations, isEmpty);
  });

  test('answers are sent only when the phone is online, once, and the result comes back', () async {
    final (repo, exams, device) = await setup();
    final s = await exams.download('m-demo');
    device.offline();
    s.start(device.mono, device.boot);
    final q = sampleQuestions.firstWhere((x) => x.id == s.questions.first.id);
    s.answers[q.id] = {...q.correct};
    device.mono += 60000;
    await exams.submit(s, SubmitReason.student, monoNowMs: device.mono, bootNow: device.boot);
    expect(await exams.syncPending(), 0); // still in airplane mode: nothing sent
    expect((await exams.store.pendingUploads()).single.attemptId, s.attemptId);

    device.online();
    expect(await exams.syncPending(), 1);
    expect(await exams.syncPending(), 0); // not sent twice
    final saved = await exams.load(s.attemptId);
    expect(saved!.uploaded, isTrue);
    final r = await repo.result(saved.resultId!);
    expect(r.score, 4);
    expect(r.ranked, isTrue);
    expect(r.lateUpload, isFalse);
  });

  test('submitted answers are locked', () async {
    final (_, exams, device) = await setup();
    final s = await exams.download('m-demo');
    s.start(device.mono, device.boot);
    await exams.submit(s, SubmitReason.timeUp, monoNowMs: device.mono + 1000, bootNow: device.boot);
    final at = s.submittedServerMs;
    await exams.submit(s, SubmitReason.student, monoNowMs: device.mono + 99999, bootNow: device.boot);
    expect(s.submitReason, SubmitReason.timeUp);
    expect(s.submittedServerMs, at);
  });

  test('uploads more than 24 hours after the mock closed are kept but not ranked', () async {
    final (repo, _, _) = await setup();
    final paper = await repo.downloadPaper('m-demo');
    final r = await repo.result(await repo.uploadSubmission(ExamSubmission(
      attemptId: paper.attemptId,
      testId: 'm-demo',
      answers: const {},
      marked: const {},
      startedAt: DateTime.now().subtract(const Duration(hours: 26)),
      submittedAt: DateTime.now().subtract(lateUploadLimit + const Duration(hours: 1)),
      elapsedSeconds: 2400,
      reason: 'timeUp',
    )));
    expect(r.lateUpload, isTrue);
    expect(r.ranked, isFalse);
  });

  test('the mock list sees an attempt that is on the phone but not uploaded', () async {
    final (_, exams, device) = await setup();
    final s = await exams.download('m-demo');
    expect((await exams.openFor('m-demo'))!.attemptId, s.attemptId);
    s.start(device.mono, device.boot);
    await exams.save(s);
    expect((await exams.openFor('m-demo'))!.started, isTrue);
    // Downloading again returns the same attempt, not a second paper.
    expect((await exams.download('m-demo')).attemptId, s.attemptId);
  });

  test('a mock that is not open cannot be downloaded', () async {
    final (repo, _, _) = await setup();
    expect(repo.downloadPaper('m-03'), throwsA(isA<RepoException>()));
    expect(MockState.upcoming, (await repo.mockTest('m-03')).state);
  });
}
