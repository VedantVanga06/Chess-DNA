import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../features/analyze/presentation/analyze_screen.dart';
import '../../features/analyze/presentation/import_screen.dart';
import '../../features/coach/presentation/coach_screen.dart';
import '../../features/learn/presentation/learn_screen.dart';
import '../../features/learn/presentation/lesson_player_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/practice/presentation/practice_screen.dart';
import '../../features/practice/presentation/puzzle_solver_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/review/presentation/game_review_screen.dart';
import '../../features/settings/presentation/legal_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/today/today_screen.dart';
import '../widgets/main_scaffold.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

GoRouter createAppRouter({required bool onboardingCompleted}) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: onboardingCompleted ? '/today' : '/onboarding',
    routes: [
      GoRoute(
        path: '/onboarding',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/analyze',
                builder: (context, state) =>
                    AnalyzeScreen(initialTab: state.uri.queryParameters['tab']),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/practice',
                builder: (context, state) => const PracticeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/learn',
                builder: (context, state) => const LearnScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/coach',
                builder: (context, state) => const CoachScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/analyze/import',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ImportScreen(),
      ),
      GoRoute(
        path: '/review/:gameId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => GameReviewScreen(
          gameId: state.pathParameters['gameId']!,
          autoStartAnalysis: state.uri.queryParameters['run'] == '1',
        ),
      ),
      GoRoute(
        path: '/practice/solve',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => PuzzleSolverScreen(
          mode: state.uri.queryParameters['mode'] ?? 'adaptive',
          theme: state.uri.queryParameters['theme'],
          difficulty: state.uri.queryParameters['difficulty'],
        ),
      ),
      GoRoute(
        path: '/learn/lesson/:lessonId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            LessonPlayerScreen(lessonId: state.pathParameters['lessonId']!),
      ),
      GoRoute(
        path: '/progress',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ProgressScreen(),
      ),
      GoRoute(
        path: '/profile',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/legal/:doc',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            LegalScreen(docType: state.pathParameters['doc'] ?? 'privacy'),
      ),
    ],
  );
}
