import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bloompath/features/auth/auth_screen.dart';
import 'package:bloompath/features/dashboard/dashboard_screen.dart';
import 'package:bloompath/features/explore/explore_screen.dart';
import 'package:bloompath/features/onboarding/onboarding_screen.dart';
import 'package:bloompath/features/profile/profile_screen.dart';
import 'package:bloompath/features/progress/progress_screen.dart';
import 'package:bloompath/features/roadmap/roadmap_detail_screen.dart';
import 'package:bloompath/features/roadmap/roadmap_screen.dart';
import 'package:bloompath/features/splash/splash_screen.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/onboarding_provider.dart';
import 'package:bloompath/services/auth_service.dart';
import 'package:bloompath/widgets/app_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

String? authRedirect(
  String location,
  AsyncValue<AuthUser?> authState,
  bool onboardingComplete,
) {
  if (authState.isLoading) {
    return location == '/splash' ? null : '/splash';
  }

  final isAuthenticated = authState.valueOrNull != null;

  if (!isAuthenticated) {
    return location == '/auth' ? null : '/auth';
  }

  if (!onboardingComplete) {
    return location == '/onboarding' ? null : '/onboarding';
  }

  if (location == '/splash' ||
      location == '/auth' ||
      location == '/onboarding') {
    return '/dashboard';
  }

  return null;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);

  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.listen(onboardingCompleteProvider, (_, _) => refresh.value++);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final onboardingComplete = ref.read(onboardingCompleteProvider);
      return authRedirect(state.matchedLocation, authState, onboardingComplete);
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/auth', builder: (context, state) => const AuthScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dashboard',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/pathways',
                builder: (context, state) => const RoadmapScreen(),
                routes: [
                  GoRoute(
                    path: 'detail/:pathwayId',
                    builder: (context, state) => RoadmapDetailScreen(
                      pathwayId: state.pathParameters['pathwayId'] ?? '',
                      highlightTaskId:
                          state.uri.queryParameters['highlightTaskId'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/progress',
                builder: (context, state) => const ProgressScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
