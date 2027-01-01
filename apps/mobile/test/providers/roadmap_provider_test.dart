import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/auth_service.dart';
import 'package:bloompath/services/firestore_service.dart';

Roadmap _fixtureRoadmap(String id, String title) {
  return Roadmap(
    id: id,
    title: title,
    category: 'hydration',
    description: 'Drink steadily throughout the day.',
    estimatedDurationWeeks: 2,
    phases: <Phase>[
      Phase(
        phaseNumber: 1,
        title: 'Phase 1',
        tasks: <Task>[
          Task(
            taskId: '$id-t1',
            title: 'Morning Glass of Water',
            durationMinutes: 2,
          ),
          Task(
            taskId: '$id-t2',
            title: 'Afternoon Bottle Refill',
            durationMinutes: 2,
          ),
        ],
      ),
    ],
  );
}

Future<RoadmapState> _waitUntilLoaded(ProviderContainer container) async {
  for (var i = 0; i < 20; i++) {
    final current = container.read(roadmapProvider);
    if (!current.isLoading) return current;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  return container.read(roadmapProvider);
}

void main() {
  group('roadmapProvider & firestoreServiceProvider', () {
    test(
      'selects MockFirestoreService automatically when Firebase is absent',
      () {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        expect(
          container.read(firestoreServiceProvider),
          isA<MockFirestoreService>(),
        );
      },
    );

    test(
      'start, archive, delete, and reload persistence for signed-in user',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final authService = MockAuthService(prefs: prefs);
        await authService.signUpWithEmail(
          email: 'maya@bloompath.app',
          password: 'password1',
          displayName: 'Maya',
        );

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authServiceProvider.overrideWithValue(authService),
          ],
        );
        addTearDown(container.dispose);
        container.listen(roadmapProvider, (_, _) {});

        await container.read(authStateProvider.future);
        final initial = await _waitUntilLoaded(container);
        expect(initial.pathways, isEmpty);

        final saved = await container
            .read(roadmapProvider.notifier)
            .startPathway(
              _fixtureRoadmap('h2o-v1', 'Hydration Habit'),
              source: 'ai',
            );

        final afterStart = container.read(roadmapProvider);
        expect(afterStart.activePathways, hasLength(1));
        expect(afterStart.activePathways.first.id, saved.id);
        expect(afterStart.activePathways.first.isAiGenerated, isTrue);
        expect(afterStart.tasksForPathway(saved.id), hasLength(2));
        expect(afterStart.activeTasks, hasLength(2));

        // Reload with a fresh ProviderContainer backed by same prefs.
        final reloadedAuth = MockAuthService(prefs: prefs);
        final reloadedContainer = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authServiceProvider.overrideWithValue(reloadedAuth),
          ],
        );
        addTearDown(reloadedContainer.dispose);
        reloadedContainer.listen(roadmapProvider, (_, _) {});

        await reloadedContainer.read(authStateProvider.future);
        final reloadedState = await _waitUntilLoaded(reloadedContainer);
        expect(reloadedState.activePathways, hasLength(1));
        expect(
          reloadedState.activePathways.first.roadmap.title,
          'Hydration Habit',
        );

        final notifier = reloadedContainer.read(roadmapProvider.notifier);
        await notifier.pausePathway(saved.id);
        expect(reloadedContainer.read(roadmapProvider).activeTasks, isEmpty);
        expect(
          reloadedContainer
              .read(roadmapProvider)
              .pausedPathways
              .single
              .allTasks,
          saved.allTasks,
        );
        final persistedPaused = await reloadedContainer
            .read(firestoreServiceProvider)
            .fetchPathways(saved.uid);
        expect(persistedPaused.single.status, PathwayStatus.paused);
        expect(persistedPaused.single.allTasks, saved.allTasks);

        await notifier.resumePathway(saved.id);
        expect(
          reloadedContainer.read(roadmapProvider).activeTasks,
          hasLength(2),
        );
        expect(reloadedContainer.read(roadmapProvider).pausedPathways, isEmpty);
        final persistedActive = await reloadedContainer
            .read(firestoreServiceProvider)
            .fetchPathways(saved.uid);
        expect(persistedActive.single.status, PathwayStatus.active);
        expect(persistedActive.single.allTasks, saved.allTasks);

        // Archive keeps tasks intact while moving pathway out of activePathways.
        await reloadedContainer
            .read(roadmapProvider.notifier)
            .archivePathway(saved.id);

        final archivedState = reloadedContainer.read(roadmapProvider);
        expect(archivedState.activePathways, isEmpty);
        expect(archivedState.archivedPathways, hasLength(1));
        expect(archivedState.tasksForPathway(saved.id), hasLength(2));

        // Delete removes pathway completely.
        await reloadedContainer
            .read(roadmapProvider.notifier)
            .deletePathway(saved.id);

        final afterDelete = reloadedContainer.read(roadmapProvider);
        expect(afterDelete.pathways, isEmpty);
        expect(afterDelete.tasksForPathway(saved.id), isEmpty);
      },
    );

    test(
      'switches cleanly between two users without cross-user state leakage',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final authController = StreamController<AuthUser?>.broadcast();
        addTearDown(authController.close);

        final service = MockFirestoreService(prefs: prefs);
        addTearDown(service.dispose);

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authStateProvider.overrideWith((ref) => authController.stream),
            firestoreServiceProvider.overrideWithValue(service),
          ],
        );
        addTearDown(container.dispose);
        container.listen(roadmapProvider, (_, _) {});

        final firstAuth = container.read(authStateProvider.future);
        authController.add(
          const AuthUser(id: 'user-a', email: 'a@bloompath.app'),
        );
        await firstAuth;
        await _waitUntilLoaded(container);

        await container
            .read(roadmapProvider.notifier)
            .startPathway(
              _fixtureRoadmap('plan-a', 'User A Pathway'),
              source: 'template',
            );
        expect(container.read(roadmapProvider).activePathways, hasLength(1));

        // Sign out -> state clears and cannot start pathways while signed out.
        authController.add(null);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(container.read(roadmapProvider).pathways, isEmpty);

        await expectLater(
          () => container
              .read(roadmapProvider.notifier)
              .startPathway(_fixtureRoadmap('anon', 'Anon Plan')),
          throwsStateError,
        );

        // Sign in as User B -> starts fresh with User B data only.
        authController.add(
          const AuthUser(id: 'user-b', email: 'b@bloompath.app'),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final userBInitial = await _waitUntilLoaded(container);
        expect(userBInitial.pathways, isEmpty);

        await container
            .read(roadmapProvider.notifier)
            .startPathway(
              _fixtureRoadmap('plan-b', 'User B Pathway'),
              source: 'ai',
            );
        final userBState = container.read(roadmapProvider);
        expect(userBState.activePathways, hasLength(1));
        expect(userBState.activePathways.first.roadmap.title, 'User B Pathway');
        expect(
          (await service.fetchPathways('user-a')).single.roadmap.title,
          'User A Pathway',
        );
      },
    );
  });
}
