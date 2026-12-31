import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/features/roadmap/roadmap_detail_screen.dart';
import 'package:bloompath/features/roadmap/roadmap_screen.dart';
import 'package:bloompath/features/roadmap/task_detail_sheet.dart';
import 'package:bloompath/models/milestone.dart';
import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/auth_service.dart';
import 'package:bloompath/services/firestore_service.dart';

PersistedPathway _pathway({
  String id = 'p1',
  PathwayStatus status = PathwayStatus.active,
  String title = 'Sleep Reset Pathway',
}) {
  return PersistedPathway(
    id: id,
    uid: 'u1',
    source: 'template',
    status: status,
    createdAt: DateTime.utc(2026, 12, 31),
    updatedAt: DateTime.utc(2026, 12, 31),
    roadmap: Roadmap(
      id: id,
      title: title,
      category: 'sleep',
      description: 'Fix a late sleep schedule in small steps.',
      estimatedDurationWeeks: 4,
      safetyDisclaimer: 'Stop if you feel dizzy and talk to a doctor.',
      milestones: const [
        Milestone(
          weekNumber: 1,
          title: 'Consistent wake time',
          goal: 'Wake at the same time daily',
          rewardBadge: 'Starter',
        ),
      ],
      phases: const [
        Phase(
          phaseNumber: 1,
          title: 'Foundation Week',
          description: 'Build the base routine.',
          weeks: 'Week 1',
          tasks: [
            Task(
              taskId: 't1',
              title: 'Morning sunlight walk',
              description: 'Walk outside for ten minutes after waking up.',
              durationMinutes: 10,
              frequency: 'daily',
              dayOfWeek: ['Mon', 'Tue', 'Wed'],
              recommendedTime: '07:30',
              equipmentNeeded: ['Walking shoes'],
              safetyNote: 'Use sunscreen on bright days.',
              progressionTip: 'Add two minutes every three days.',
              isCompleted: true,
            ),
            Task(
              taskId: 't2',
              title: 'Screens off before bed',
              description: 'Dim lights and keep the phone away for one hour.',
              durationMinutes: 60,
              frequency: 'daily',
              easierVariation: 'Start with thirty minutes.',
            ),
          ],
        ),
        Phase(
          phaseNumber: 2,
          title: 'Deepen Week',
          weeks: 'Week 2',
          tasks: [
            Task(
              taskId: 't3',
              title: 'Evening wind-down stretch',
              description: 'Gentle stretching before bed.',
              durationMinutes: 8,
            ),
          ],
        ),
      ],
    ),
  );
}

Widget _app(
  Widget home, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('RoadmapDetailScreen', () {
    for (final brightness in Brightness.values) {
      for (final size in const [Size(360, 800), Size(390, 844)]) {
        testWidgets('renders progress, safety, milestones, timeline '
            '(${brightness.name}, ${size.width.toInt()}px, 1.3x text)', (
          tester,
        ) async {
          _setSize(tester, size);
          final pathway = _pathway();
          await tester.pumpWidget(
            _app(
              RoadmapDetailScreen(pathwayId: pathway.id, pathway: pathway),
              brightness: brightness,
              textScale: 1.3,
            ),
          );
          await tester.pump();

          expect(find.text('Sleep Reset Pathway'), findsOneWidget);
          expect(
            find.byKey(const Key('roadmap_progress_ring')),
            findsOneWidget,
          );
          expect(find.text('33%'), findsOneWidget);
          expect(find.text('Safety Notes'), findsOneWidget);
          expect(find.textContaining('Consistent wake time'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.scrollUntilVisible(
            find.text('Screens off before bed'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Screens off before bed'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('task row opens TaskDetailSheet with actions', (tester) async {
      _setSize(tester, const Size(390, 844));
      final pathway = _pathway();
      await tester.pumpWidget(
        _app(
          RoadmapDetailScreen(
            pathwayId: pathway.id,
            pathway: pathway,
            highlightTaskId: 't2',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Screens off before bed'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Screens off before bed'));
      await tester.pumpAndSettle();

      expect(find.byType(TaskDetailSheet), findsOneWidget);
      expect(find.text('Instructions'), findsOneWidget);
      expect(find.byKey(const Key('task_complete_button')), findsOneWidget);
      expect(find.byKey(const Key('task_skip_button')), findsOneWidget);
      expect(find.byKey(const Key('task_reminder_button')), findsOneWidget);
      expect(find.text('Modify / Adapt Task'), findsOneWidget);
    });
  });

  group('TaskDetailSheet', () {
    testWidgets('complete, skip, and adapt report updated task', (
      tester,
    ) async {
      _setSize(tester, const Size(390, 844));
      final pathway = _pathway();
      final task = pathway.allTasks[1];
      Task? changed;

      await tester.pumpWidget(
        _app(
          Scaffold(
            body: TaskDetailSheet(
              pathway: pathway,
              task: task,
              onTaskChanged: (updated) => changed = updated,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Easier option'), findsOneWidget);

      await tester.tap(find.byKey(const Key('task_complete_button')));
      await tester.pumpAndSettle();
      expect(changed?.isCompleted, isTrue);
      expect(changed?.completedAt, isNotNull);

      await tester.tap(find.byKey(const Key('task_skip_button')));
      await tester.pumpAndSettle();
      expect(changed?.isSkipped, isTrue);
      expect(changed?.isCompleted, isFalse);

      await tester.ensureVisible(find.byKey(const Key('task_adapt_button')));
      await tester.tap(find.byKey(const Key('task_adapt_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task_adapt_shorter')));
      await tester.pumpAndSettle();
      expect(changed?.durationMinutes, 30);
    });
  });

  group('RoadmapScreen tabs and persistence', () {
    test('pause/resume and task updates persist in mock storage', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final authService = MockAuthService(prefs: prefs);
      await authService.signUpWithEmail(
        email: 'maya@bloompath.app',
        password: 'password123',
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

      final saved = await container
          .read(roadmapProvider.notifier)
          .startPathway(_pathway().roadmap);
      expect(container.read(roadmapProvider).activePathways, hasLength(1));

      await container.read(roadmapProvider.notifier).pausePathway(saved.id);
      var state = container.read(roadmapProvider);
      expect(state.activePathways, isEmpty);
      expect(state.pausedPathways, hasLength(1));

      await container.read(roadmapProvider.notifier).resumePathway(saved.id);
      state = container.read(roadmapProvider);
      expect(state.activePathways, hasLength(1));

      final task = state.tasksForPathway(saved.id)[1];
      await container
          .read(roadmapProvider.notifier)
          .setTaskCompleted(saved.id, task, true);
      state = container.read(roadmapProvider);
      expect(state.pathwayById(saved.id)?.completedTaskCount, 2);

      final reloaded = await MockFirestoreService(
        prefs: prefs,
      ).fetchPathways(state.pathways.first.uid);
      expect(reloaded.single.status, PathwayStatus.active);
      expect(reloaded.single.completedTaskCount, 2);
    });

    testWidgets('tabs group pathways and delete asks for confirmation', (
      tester,
    ) async {
      _setSize(tester, const Size(390, 844));
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final authService = MockAuthService(prefs: prefs);
      await authService.signUpWithEmail(
        email: 'tabs@bloompath.app',
        password: 'password123',
        displayName: 'Tabs',
      );
      final service = MockFirestoreService(prefs: prefs);
      addTearDown(service.dispose);
      final uid = authService.currentUser!.id;
      await service.saveRoadmap(uid, _pathway(id: 'a').roadmap);
      final paused = await service.saveRoadmap(
        uid,
        _pathway(id: 'b', title: 'Paused Plan').roadmap,
      );
      await service.updatePathwayStatus(uid, paused.id, PathwayStatus.paused);
      final archived = await service.saveRoadmap(
        uid,
        _pathway(id: 'c', title: 'Old Plan').roadmap,
      );
      await service.archivePathway(uid, archived.id);

      await tester.pumpWidget(
        _app(
          const Scaffold(body: RoadmapScreen()),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authServiceProvider.overrideWithValue(authService),
            firestoreServiceProvider.overrideWithValue(service),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Active (1)'), findsOneWidget);
      expect(find.text('Paused (1)'), findsOneWidget);
      expect(find.text('Completed / Archived (1)'), findsOneWidget);
      expect(find.text('Sleep Reset Pathway'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);

      await tester.tap(find.text('Paused (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Paused Plan'), findsOneWidget);
      expect(find.text('Resume'), findsOneWidget);

      await tester.tap(find.text('Delete').first);
      await tester.pumpAndSettle();
      expect(find.text('Delete pathway?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Paused Plan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
