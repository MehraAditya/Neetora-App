import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/repository.dart';

/// Session and refresh signal shared by every screen.
class AppState extends ChangeNotifier {
  AppState(this.repo);

  final Repository repo;
  UserProfile? user;
  bool ready = false;

  /// Bumped after anything that changes server data (an answer, a submitted
  /// test), so screens that are already built reload what they show.
  int revision = 0;

  /// Fires only on sign-in, sign-out and profile completion. The router
  /// listens to this, not to the whole state: rebuilding routes on every data
  /// change would reset open pages such as a quiz in progress.
  final authChanges = ValueNotifier<int>(0);

  void _authChanged() {
    authChanges.value++;
    notifyListeners();
  }

  Future<void> init() async {
    // Show the splash for a moment even when the session restores instantly.
    final results = await Future.wait([repo.restoreSession(), Future<void>.delayed(const Duration(milliseconds: 900))]);
    user = results.first as UserProfile?;
    ready = true;
    _authChanged();
  }

  void setUser(UserProfile? u) {
    user = u;
    _authChanged();
  }

  void dataChanged() {
    revision++;
    notifyListeners();
  }

  Future<void> signOut() async {
    await repo.signOut();
    user = null;
    _authChanged();
  }
}
