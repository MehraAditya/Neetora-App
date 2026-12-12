import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../exam/offline_exams.dart';
import '../exam/offline_session.dart';

/// Session and refresh signal shared by every screen.
class AppState extends ChangeNotifier {
  AppState(this.repo, {OfflineExams? exams}) : exams = exams ?? OfflineExams(repo: repo) {
    this.exams.onUploaded = dataChanged;
  }

  final Repository repo;

  /// Offline Full-Length Mocks kept on this phone (paper, answers, uploads).
  final OfflineExams exams;

  /// This phone's attempts that haven't reached the server yet, by mock id.
  Future<Map<String, OfflineSession>> localExams() async => {for (final s in await exams.store.all()) if (!s.uploaded) s.testId: s};
  UserProfile? user;
  bool ready = false;

  /// Bumped after anything that changes server data (an answer, a submitted
  /// test), so screens that are already built reload what they show.
  int revision = 0;

  /// Fires only on sign-in, sign-out and profile completion. The router
  /// listens to this, not to the whole state: rebuilding routes on every data
  /// change would reset open pages such as a quiz in progress.
  final authChanges = ValueNotifier<int>(0);

  /// Questions the student has saved for revision. Save buttons listen to this alone, so
  /// saving a question doesn't reload the screen it's on.
  final saved = ValueNotifier<Set<String>>(const {});

  Future<void> _loadSaved() async {
    if (user == null) {
      saved.value = const {};
      return;
    }
    try {
      saved.value = await repo.savedQuestionIds();
    } catch (_) {
      // Buttons show "Save" until the next sign-in; saving still works.
    }
  }

  /// Saves or removes a question. Updates at once and undoes the change if the request fails.
  Future<void> setSaved(String questionId, bool value) async {
    final before = saved.value;
    saved.value = value ? {...before, questionId} : ({...before}..remove(questionId));
    try {
      await repo.setSaved(questionId, saved: value);
    } catch (_) {
      saved.value = before;
      rethrow;
    }
  }

  void _authChanged() {
    authChanges.value++;
    notifyListeners();
  }

  Future<void> init() async {
    // Show the splash for a moment even when the session restores instantly.
    final results = await Future.wait([repo.restoreSession(), Future<void>.delayed(const Duration(milliseconds: 900))]);
    user = results.first as UserProfile?;
    await _loadSaved();
    ready = true;
    _authChanged();
  }

  void setUser(UserProfile? u) {
    final changed = u?.mobile != user?.mobile;
    user = u;
    if (changed) _loadSaved();
    _authChanged();
  }

  void dataChanged() {
    revision++;
    notifyListeners();
  }

  Future<void> signOut() async {
    await repo.signOut();
    user = null;
    saved.value = const {};
    _authChanged();
  }
}
