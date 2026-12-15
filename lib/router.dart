import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'data/models.dart';
import 'screens/alerts/alerts_screen.dart';
import 'screens/analytics/analytics_screen.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/auth/splash_screen.dart';
import 'exam/offline_session.dart';
import 'screens/exam/exam_screen.dart';
import 'screens/exam/submitted_screen.dart';
import 'screens/home/dashboard_screen.dart';
import 'screens/profile/legal_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/practice/practice_screens.dart';
import 'screens/quick/quick_session_screen.dart';
import 'screens/quick/quick_test_screen.dart';
import 'screens/quick/quiz_screen.dart';
import 'screens/results/result_screen.dart';
import 'screens/results/solutions_screen.dart';
import 'screens/revision/revision_screen.dart';
import 'screens/shell.dart';
import 'screens/tests/test_instructions_screen.dart';
import 'screens/tests/tests_screen.dart';
import 'state/app_state.dart';

const _authPaths = {'/login', '/signup'};

GoRouter buildRouter(AppState app) => GoRouter(
      initialLocation: '/splash',
      refreshListenable: app.authChanges,
      redirect: (context, state) {
        final path = state.matchedLocation;
        if (!app.ready) return path == '/splash' ? null : '/splash';
        final user = app.user;
        if (user == null) return _authPaths.contains(path) || path.startsWith('/legal') ? null : '/login';
        if (!user.profileComplete) return path == '/complete-profile' || path.startsWith('/legal') ? null : '/complete-profile';
        if (path == '/splash' || _authPaths.contains(path) || path == '/complete-profile') return '/home';
        return null;
      },
      routes: [
        // The website's addresses, for links to neetora.com that open the app (the list of
        // addresses is in AndroidManifest.xml and, for iOS, in
        // docs/well-known/apple-app-site-association). Each one goes to the screen that matches it.
        GoRoute(path: '/', redirect: (_, _) => '/home'),
        GoRoute(path: '/dashboard', redirect: (_, _) => '/home'),
        GoRoute(path: '/quick-test', redirect: (_, _) => '/quick'),
        GoRoute(path: '/tests', redirect: (_, _) => '/mocks'),
        GoRoute(path: '/tests/:id', redirect: (_, s) => '/test/${s.pathParameters['id']}'),
        GoRoute(path: '/results/:id', redirect: (_, s) => '/result/${s.pathParameters['id']}'),
        GoRoute(path: '/privacy', redirect: (_, _) => '/legal/privacy'),
        GoRoute(path: '/terms', redirect: (_, _) => '/legal/terms'),
        GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(path: '/signup', builder: (_, _) => const SignUpScreen()),
        GoRoute(path: '/complete-profile', builder: (_, _) => const CompleteProfileScreen()),
        GoRoute(path: '/legal/:doc', builder: (_, s) => LegalScreen(doc: s.pathParameters['doc']!)),
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const DashboardScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/quick', builder: (_, _) => const QuickTestScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/mocks', builder: (_, _) => const TestsScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/practice', builder: (_, _) => const PracticeScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/analytics', builder: (_, _) => const AnalyticsScreen())]),
          ],
        ),
        GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
        GoRoute(path: '/alerts', builder: (_, _) => const AlertsScreen()),
        GoRoute(path: '/test/:id', builder: (_, s) => TestInstructionsScreen(testId: s.pathParameters['id']!)),
        GoRoute(
          path: '/exam/:testId',
          pageBuilder: (_, s) => MaterialPage(fullscreenDialog: true, child: ExamScreen(testId: s.pathParameters['testId']!)),
        ),
        GoRoute(
          path: '/submitted/:testId',
          builder: (_, s) => SubmittedScreen(reason: SubmitReason.values.asNameMap()[s.uri.queryParameters['reason']] ?? SubmitReason.student),
        ),
        GoRoute(path: '/result/:id', builder: (_, s) => ResultScreen(attemptId: s.pathParameters['id']!)),
        GoRoute(path: '/result/:id/solutions', builder: (_, s) => SolutionsScreen(attemptId: s.pathParameters['id']!)),
        // New Quick Test: ?subject=<slug> for a random one, ?quiz=<id> for a Neetora curated quiz.
        GoRoute(
          path: '/quick/new',
          builder: (_, s) {
            final subject = s.uri.queryParameters['subject'];
            return QuickSessionScreen(subject: subject == null ? null : Subject.values.byName(subject), quizId: s.uri.queryParameters['quiz']);
          },
        ),
        GoRoute(path: '/quick/:id', builder: (_, s) => QuickSessionScreen(sessionId: s.pathParameters['id'])),
        GoRoute(path: '/chapter/:id', builder: (_, s) => ChapterScreen(chapterId: s.pathParameters['id']!)),
        GoRoute(path: '/chapter/:id/practice', builder: (_, s) => PracticeSessionScreen(chapterId: s.pathParameters['id']!)),
        // Revision: ?tab=saved for saved questions (My mistakes otherwise); practice also takes ?subject=<slug>.
        GoRoute(path: '/revision', builder: (_, s) => RevisionScreen(tab: s.uri.queryParameters['tab'] == 'saved' ? RevisionTab.saved : RevisionTab.mistakes)),
        GoRoute(
          path: '/revision/practice',
          builder: (_, s) {
            final subject = Subject.values.asNameMap()[s.uri.queryParameters['subject']];
            return RevisionPracticeScreen(tab: s.uri.queryParameters['tab'] == 'saved' ? RevisionTab.saved : RevisionTab.mistakes, subject: subject);
          },
        ),
      ],
    );
