import 'package:bloompath/features/roadmap/roadmap_screen.dart';
import 'package:bloompath/features/roadmap/roadmap_detail_screen.dart';
import 'package:bloompath/features/roadmap/widgets/task_detail_sheet.dart';
import 'package:bloompath/models/milestone.dart';
import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/auth_service.dart';
import 'package:bloompath/services/firestore_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const fixture = Roadmap(
  id: 'demo',
  title: 'Mindful routine',
  category: 'wellness',
  description: 'Build a manageable daily routine, one small habit at a time.',
  safetyDisclaimer: 'Pause if you feel uncomfortable.',
  estimatedDurationWeeks: 2,
  milestones: [
    Milestone(
      weekNumber: 1,
      title: 'Get started',
      goal: 'Choose a regular time',
    ),
  ],
  phases: [
    Phase(
      phaseNumber: 1,
      title: 'Start small',
      weeks: '1',
      tasks: [
        Task(
          taskId: 't1',
          title: 'Morning stretch',
          description: 'Stretch gently.',
          durationMinutes: 5,
          equipmentNeeded: ['Mat'],
          safetyNote: 'Stop if uncomfortable.',
          easierVariation: 'Try seated movements.',
        ),
      ],
    ),
    Phase(
      phaseNumber: 2,
      title: 'Find your rhythm',
      weeks: '2',
      tasks: [
        Task(
          taskId: 't2',
          title: 'Evening pause',
          description: 'Take a quiet moment.',
          durationMinutes: 3,
        ),
      ],
    ),
  ],
);

Future<({ProviderContainer container, PersistedPathway saved})> setup(
  WidgetTester tester,
) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  final service = MockFirestoreService(prefs: prefs);
  addTearDown(service.dispose);
  final saved = await service.saveRoadmap('user', fixture);
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authStateProvider.overrideWith(
        (ref) =>
            Stream.value(const AuthUser(id: 'user', email: 'user@example.com')),
      ),
      firestoreServiceProvider.overrideWithValue(service),
    ],
  );
  addTearDown(container.dispose);
  return (container: container, saved: saved);
}

Widget app(ProviderContainer container, Widget child, {bool dark = false}) =>
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: ThemeData.light(useMaterial3: true),
        darkTheme: ThemeData.dark(useMaterial3: true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: child,
      ),
    );

void main() {
  testWidgets(
    'tabs, pause, resume, delete confirmation and archive preserve tasks',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final data = await setup(tester);
      await tester.pumpWidget(
        app(data.container, const Scaffold(body: RoadmapScreen())),
      );
      await tester.pumpAndSettle();

      final id = data.saved.id;
      expect(find.text('Mindful routine'), findsOneWidget);
      final toggle = find.byKey(Key('toggle_pathway_$id'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(
        data.container.read(roadmapProvider).pausedPathways.single.taskCount,
        2,
      );
      expect(find.text('Mindful routine'), findsNothing);

      await tester.tap(find.byKey(const Key('pathway_tab_1')));
      await tester.pumpAndSettle();
      expect(find.text('Mindful routine'), findsOneWidget);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(
        data.container.read(roadmapProvider).activePathways.single.taskCount,
        2,
      );

      await tester.tap(find.byKey(const Key('pathway_tab_0')));
      await tester.pumpAndSettle();
      final delete = find.byKey(Key('delete_pathway_$id'));
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(find.text('Delete pathway?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(data.container.read(roadmapProvider).pathways, hasLength(1));

      final archive = find.byKey(Key('archive_pathway_$id'));
      await tester.ensureVisible(archive);
      await tester.tap(archive);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pathway_tab_2')));
      await tester.pumpAndSettle();
      expect(find.text('Mindful routine'), findsOneWidget);
      expect(
        data.container.read(roadmapProvider).archivedPathways.single.taskCount,
        2,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [360.0, 390.0]) {
    for (final dark in [false, true]) {
      testWidgets(
        'detail highlights task and preview at ${width.toInt()}px dark=$dark',
        (tester) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final data = await setup(tester);
          await tester.pumpWidget(
            app(
              data.container,
              RoadmapDetailScreen(
                pathwayId: data.saved.id,
                highlightTaskId: 't2',
              ),
              dark: dark,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(TaskDetailSheet), findsOneWidget);
          expect(find.text('Evening pause'), findsWidgets);
          final complete = find.byKey(const Key('complete_task_preview'));
          await tester.ensureVisible(complete);
          await tester.tap(complete);
          await tester.pumpAndSettle();
          expect(find.text('Completed'), findsOneWidget);
          expect(tester.takeException(), isNull);
          Navigator.of(tester.element(find.byType(TaskDetailSheet))).pop();
          await tester.pumpAndSettle();
          expect(find.text('1 of 2 tasks complete'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
