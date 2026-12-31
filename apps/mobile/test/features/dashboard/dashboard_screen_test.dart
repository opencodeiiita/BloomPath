import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/core/app_router.dart';
import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/features/dashboard/dashboard_provider.dart';
import 'package:bloompath/features/dashboard/dashboard_screen.dart';
import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/models/user_profile.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/navigation_provider.dart';
import 'package:bloompath/providers/onboarding_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/providers/user_provider.dart';
import 'package:bloompath/services/auth_service.dart';
import 'package:bloompath/services/firestore_service.dart';

PersistedPathway _pathwayFixture({
  required String id,
  required String title,
  String category = 'sleep',
  String source = 'template',
  PathwayStatus status = PathwayStatus.active,
  List<Phase>? phases,
  DateTime? createdAt,
}) {
  final timestamp = createdAt ?? DateTime.now().toUtc();
  return PersistedPathway(
    id: id,
    uid: 'user-1',
    source: source,
    status: status,
    createdAt: timestamp,
    updatedAt: timestamp,
    roadmap: Roadmap(
      id: id,
      title: title,
      category: category,
      description: 'Daily wellness rhythm.',
      estimatedDurationWeeks: 2,
      phases:
          phases ??
          const <Phase>[
            Phase(
              phaseNumber: 1,
              title: 'Phase 1',
              tasks: <Task>[
                Task(
                  taskId: 't1',
                  title: 'Morning Sunlight Walk',
                  durationMinutes: 10,
                  recommendedTime: '08:00',
                  easierVariation: 'Step onto the balcony for 3 minutes',
                ),
                Task(
                  taskId: 't2',
                  title: 'Afternoon Caffeine Cutoff',
                  durationMinutes: 5,
                  recommendedTime: '14:00',
                ),
              ],
            ),
          ],
    ),
  );
}

class _FakePathwayService implements PathwayPersistenceService {
  _FakePathwayService({
    List<PersistedPathway>? initialPathways,
    this.errorOnWatch,
  }) : _pathways = initialPathways ?? <PersistedPathway>[];

  List<PersistedPathway> _pathways;
  final Object? errorOnWatch;
  int refreshCalls = 0;

  @override
  Future<void> archivePathway(String uid, String pathwayId) async {}

  @override
  Future<void> deletePathway(String uid, String pathwayId) async {}

  @override
  Future<List<PersistedPathway>> fetchPathways(String uid) async {
    refreshCalls++;
    return _pathways;
  }

  @override
  Future<PersistedPathway> saveRoadmap(
    String uid,
    Roadmap roadmap, {
    String source = 'template',
  }) {
    throw UnimplementedError();
  }

  @override
  Stream<List<PersistedPathway>> watchPathways(String uid) {
    if (errorOnWatch != null) {
      return Stream<List<PersistedPathway>>.error(errorOnWatch!);
    }
    return Stream<List<PersistedPathway>>.value(_pathways);
  }
}

Future<Widget> _buildDashboardApp({
  required ThemeData theme,
  List<PersistedPathway>? pathways,
  PathwayPersistenceService? persistenceService,
  AuthUser? authUser = const AuthUser(
    id: 'user-1',
    email: 'maya@bloompath.app',
    displayName: 'Maya Auth',
  ),
  UserProfile? userProfile,
  bool useRouter = false,
  double textScale = 1.0,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    OnboardingCompleteNotifier.storageKey: true,
  });
  final prefs = await SharedPreferences.getInstance();
  final service =
      persistenceService ?? _FakePathwayService(initialPathways: pathways);

  final overrides = [
    sharedPreferencesProvider.overrideWithValue(prefs),
    authStateProvider.overrideWith((ref) => Stream.value(authUser)),
    firestoreServiceProvider.overrideWithValue(service),
    if (userProfile != null)
      userProfileProvider.overrideWith(
        () => _FixedUserProfileNotifier(userProfile),
      ),
  ];

  if (useRouter) {
    return ProviderScope(
      overrides: overrides,
      child: _RouterHarness(theme: theme, textScale: textScale),
    );
  }

  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const Scaffold(body: DashboardScreen()),
    ),
  );
}

class _FixedUserProfileNotifier extends UserProfileNotifier {
  _FixedUserProfileNotifier(this.profile);

  final UserProfile profile;

  @override
  UserProfile? build() => profile;
}

class _RouterHarness extends ConsumerWidget {
  const _RouterHarness({required this.theme, required this.textScale});

  final ThemeData theme;
  final double textScale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      theme: theme,
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    );
  }
}

void main() {
  group('Dashboard helpers', () {
    test('formatReminderLabel converts 24-hour times and uses fallbacks', () {
      expect(formatReminderLabel('08:00'), '8:00 AM');
      expect(formatReminderLabel('00:15'), '12:15 AM');
      expect(formatReminderLabel('12:30'), '12:30 PM');
      expect(formatReminderLabel('14:45'), '2:45 PM');
      expect(formatReminderLabel('7:30 AM'), '7:30 AM');
      expect(formatReminderLabel(null, fallbackTime: '09:00'), '9:00 AM');
      expect(formatReminderLabel(null), 'Flexible');
    });

    test(
      'selectTodayTasksForPathway filters by weekday with safe fallback',
      () {
        final monday = DateTime(2026, 12, 28, 9, 0); // Monday
        final pathway = _pathwayFixture(
          id: 'p-days',
          title: 'Day Filter',
          createdAt: monday,
          phases: const <Phase>[
            Phase(
              phaseNumber: 1,
              title: 'Week 1',
              tasks: <Task>[
                Task(
                  taskId: 'mon-task',
                  title: 'Monday Only',
                  dayOfWeek: <String>['Mon'],
                ),
                Task(
                  taskId: 'tue-task',
                  title: 'Tuesday Only',
                  dayOfWeek: <String>['Tue'],
                ),
                Task(
                  taskId: 'any-task',
                  title: 'Every Day',
                  dayOfWeek: <String>[],
                ),
              ],
            ),
          ],
        );

        final selectedMon = selectTodayTasksForPathway(pathway, now: monday);
        expect(selectedMon.map((t) => t.taskId).toList(), <String>[
          'mon-task',
          'any-task',
        ]);
      },
    );
  });

  group('DashboardScreen core behavior', () {
    testWidgets(
      'TEST 1 & 2: displays empty state when no active pathways and Explore CTA routes to /explore',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final widget = await _buildDashboardApp(
          theme: AppTheme.light,
          pathways: const <PersistedPathway>[],
          userProfile: const UserProfile(
            id: 'user-1',
            displayName: '',
            streakDays: 0,
          ),
          authUser: const AuthUser(id: 'user-1', email: 'test@bloompath.app'),
          useRouter: true,
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dashboard_empty_state_card')),
          findsOneWidget,
        );
        expect(find.text('No active pathways yet'), findsOneWidget);
        expect(find.text('0 Day Streak'), findsOneWidget);
        expect(find.text('0 / 0 done'), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
        // No fake name invented when both profile and auth names are empty.
        final greeting = tester.widget<Text>(
          find.byKey(const Key('dashboard_greeting_text')),
        );
        expect(greeting.data, isNot(contains(',')));

        await tester.ensureVisible(
          find.byKey(const Key('dashboard_explore_cta')),
        );
        await tester.tap(find.byKey(const Key('dashboard_explore_cta')));
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(Navigator).first),
        );
        expect(container.read(selectedTabIndexProvider), 1);
        expect(find.text('Create Custom AI Pathway'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TEST 3 & 4: displays active pathways and tapping pathway card navigates to /pathways',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final activeSleep = _pathwayFixture(
          id: 'p1',
          title: '2-Week Circadian Sleep Reset',
          category: 'sleep',
          source: 'ai',
        );
        final activeHydration = _pathwayFixture(
          id: 'p2',
          title: 'Daily Hydration Rhythm',
          category: 'hydration',
          source: 'template',
          phases: const <Phase>[
            Phase(
              phaseNumber: 1,
              title: 'Phase 1',
              tasks: <Task>[
                Task(
                  taskId: 'h1',
                  title: 'Morning Water Glass',
                  durationMinutes: 2,
                  recommendedTime: '07:30',
                ),
              ],
            ),
          ],
        );

        final widget = await _buildDashboardApp(
          theme: AppTheme.light,
          pathways: <PersistedPathway>[activeSleep, activeHydration],
          userProfile: const UserProfile(
            id: 'user-1',
            displayName: 'Aarav',
            streakDays: 6,
          ),
          useRouter: true,
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        expect(find.textContaining('Aarav.'), findsOneWidget);
        expect(find.text('6 Day Streak'), findsOneWidget);
        expect(find.text('Active Pathways'), findsOneWidget);
        expect(find.text('AI Plan'), findsOneWidget);
        expect(find.text('Curated'), findsOneWidget);
        expect(find.text('Sleep'), findsOneWidget);
        expect(find.text('Hydration'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashboard_pathway_card_p1')));
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(Navigator).first),
        );
        expect(container.read(selectedTabIndexProvider), 2);
        expect(find.byKey(const Key('persisted_pathway_p1')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TEST 5, 6, 7, 8 & 9: completing, skipping, undoing, and reaching 100% celebration update ring immediately',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final pathway = _pathwayFixture(
          id: 'p-live',
          title: 'Circadian Reset',
          phases: const <Phase>[
            Phase(
              phaseNumber: 1,
              title: 'Phase 1',
              tasks: <Task>[
                Task(
                  taskId: 't1',
                  title: 'Morning Sunlight',
                  durationMinutes: 10,
                  recommendedTime: '08:00',
                ),
                Task(
                  taskId: 't2',
                  title: 'Caffeine Cutoff',
                  durationMinutes: 5,
                  recommendedTime: '14:00',
                ),
              ],
            ),
          ],
        );

        final widget = await _buildDashboardApp(
          theme: AppTheme.light,
          pathways: <PersistedPathway>[pathway],
          userProfile: const UserProfile(
            id: 'user-1',
            displayName: 'Maya',
            streakDays: 4,
          ),
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        final ringPercentFinder = find.byKey(
          const Key('completion_ring_percent'),
        );
        String ringPercentText() =>
            tester.widget<Text>(ringPercentFinder).data ?? '';

        expect(find.text('0 / 2 done'), findsOneWidget);
        expect(ringPercentText(), '0%');
        expect(
          find.byKey(const Key('dashboard_celebration_card')),
          findsNothing,
        );

        // Complete first task via TaskCard toggle
        final firstCard = find.byKey(const Key('dashboard_task_p-live::t1'));
        final firstToggle = find.descendant(
          of: firstCard,
          matching: find.byKey(const Key('task_card_toggle')),
        );
        await tester.ensureVisible(firstToggle);
        await tester.tap(firstToggle);
        await tester.pumpAndSettle();

        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('1 / 2 done'), findsOneWidget);
        expect(ringPercentText(), '50%');
        expect(
          find.byKey(const Key('dashboard_celebration_card')),
          findsNothing,
        );

        // Skip second task via quick-action menu -> 100% handled + celebration
        final secondCard = find.byKey(const Key('dashboard_task_p-live::t2'));
        final secondMenu = find.byKey(const Key('task_actions_p-live::t2'));
        await tester.ensureVisible(secondMenu);
        await tester.tap(secondMenu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Skip for today'));
        await tester.pumpAndSettle();

        expect(find.text('2 / 2 done'), findsOneWidget);
        expect(ringPercentText(), '100%');
        expect(
          find.byKey(const Key('dashboard_celebration_card')),
          findsOneWidget,
        );
        expect(find.text('Today\'s plan is wrapped up'), findsOneWidget);

        final verticalScrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          secondCard,
          120,
          scrollable: verticalScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Skipped'), findsOneWidget);

        // Undo skip -> drops back to 50% and hides celebration
        await tester.ensureVisible(secondMenu);
        await tester.tap(secondMenu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Undo skip'));
        await tester.pumpAndSettle();

        expect(find.text('Skipped'), findsNothing);
        expect(find.text('1 / 2 done'), findsOneWidget);
        expect(ringPercentText(), '50%');
        expect(
          find.byKey(const Key('dashboard_celebration_card')),
          findsNothing,
        );

        // Undo completion -> back to 0 / 2 done, 0%
        await tester.scrollUntilVisible(
          firstCard,
          -120,
          scrollable: verticalScrollable,
        );
        await tester.ensureVisible(firstToggle);
        await tester.tap(firstToggle);
        await tester.pumpAndSettle();

        expect(find.text('Completed'), findsNothing);
        expect(find.text('0 / 2 done'), findsOneWidget);
        expect(ringPercentText(), '0%');

        // Complete both -> pure all-completed celebration message
        await tester.ensureVisible(firstToggle);
        await tester.tap(firstToggle);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          secondCard,
          120,
          scrollable: verticalScrollable,
        );
        final secondToggle = find.descendant(
          of: secondCard,
          matching: find.byKey(const Key('task_card_toggle')),
        );
        await tester.ensureVisible(secondToggle);
        await tester.tap(secondToggle);
        await tester.pumpAndSettle();

        expect(find.text('2 / 2 done'), findsOneWidget);
        expect(ringPercentText(), '100%');
        await tester.scrollUntilVisible(
          find.byKey(const Key('dashboard_celebration_card')),
          -120,
          scrollable: verticalScrollable,
        );
        expect(find.text('All daily habits complete'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TEST 10: zero-task active pathway avoids division-by-zero and celebration',
      (WidgetTester tester) async {
        final emptyTasksPathway = _pathwayFixture(
          id: 'p-zero',
          title: 'Rest Week',
          phases: const <Phase>[
            Phase(phaseNumber: 1, title: 'Phase 1', tasks: <Task>[]),
          ],
        );

        final widget = await _buildDashboardApp(
          theme: AppTheme.light,
          pathways: <PersistedPathway>[emptyTasksPathway],
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        expect(find.text('0 / 0 done'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('completion_ring_percent')))
              .data,
          '0%',
        );
        expect(find.text('No tasks scheduled for today'), findsOneWidget);
        expect(
          find.byKey(const Key('dashboard_celebration_card')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TEST 16 & 17: Modify Task and Edit Reminder dialogs update card locally',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final pathway = _pathwayFixture(id: 'p-edit', title: 'Sleep Reset');
        final widget = await _buildDashboardApp(
          theme: AppTheme.light,
          pathways: <PersistedPathway>[pathway],
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        final menuFinder = find.byKey(const Key('task_actions_p-edit::t1'));
        await tester.ensureVisible(menuFinder);
        await tester.tap(menuFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Modify Task'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Easier option:'), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('modify_task_title_input')),
          'Balcony Daylight Pause',
        );
        await tester.tap(find.text('20 min'));
        await tester.tap(find.byKey(const Key('modify_task_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Balcony Daylight Pause'), findsOneWidget);
        expect(find.text('20 min'), findsOneWidget);

        await tester.ensureVisible(menuFinder);
        await tester.tap(menuFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit Reminder'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('9:30 PM'));
        await tester.tap(find.byKey(const Key('edit_reminder_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('9:30 PM'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Responsiveness, Themes, and Error/Loading states', () {
    testWidgets(
      'TEST 11, 12, 13, 14 & 15: zero overflow across 360x800, 390x844, 412x915, Light/Dark modes, and 1.3x TextScaler',
      (WidgetTester tester) async {
        final longPathway = _pathwayFixture(
          id: 'p-long',
          title: '2-Week Holistic Sleep & Circadian Alignment Pathway',
          category: 'wellness',
          source: 'ai',
          phases: const <Phase>[
            Phase(
              phaseNumber: 1,
              title: 'Phase 1',
              tasks: <Task>[
                Task(
                  taskId: 'long-1',
                  title:
                      'Step Outside for Morning Daylight Exposure & Hydration',
                  durationMinutes: 15,
                  recommendedTime: '07:30',
                  isCompleted: true,
                ),
                Task(
                  taskId: 'long-2',
                  title: 'Evening Digital Sunset & Breathwork Wind-Down',
                  durationMinutes: 20,
                  recommendedTime: '22:15',
                ),
              ],
            ),
          ],
        );
        final secondPathway = _pathwayFixture(
          id: 'p-long-2',
          title: 'Daily Hostel Nutrition & Hydration Foundation',
          category: 'nutrition',
        );

        final viewports = <Size>[
          const Size(360, 800),
          const Size(390, 844),
          const Size(412, 915),
        ];

        for (final size in viewports) {
          for (final theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            final widget = await _buildDashboardApp(
              theme: theme,
              pathways: <PersistedPathway>[longPathway, secondPathway],
              userProfile: const UserProfile(
                id: 'user-1',
                displayName: 'Alexandria',
                streakDays: 14,
              ),
              textScale: 1.3,
            );

            await tester.pumpWidget(widget);
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason:
                  'Overflow or layout exception at $size (${theme.brightness})',
            );
          }
        }
        addTearDown(tester.view.reset);
      },
    );

    testWidgets(
      'uses authStateProvider displayName fallback when profile name is empty',
      (WidgetTester tester) async {
        final widget = await _buildDashboardApp(
          theme: AppTheme.light,
          pathways: <PersistedPathway>[
            _pathwayFixture(id: 'p-auth', title: 'Calm Focus'),
          ],
          authUser: const AuthUser(
            id: 'user-1',
            email: 'sam@bloompath.app',
            displayName: 'Sam',
          ),
          userProfile: const UserProfile(id: 'user-1', displayName: ''),
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        expect(find.textContaining('Sam.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders error state with working Retry action when loading pathways fails',
      (WidgetTester tester) async {
        final failingService = _FakePathwayService(
          errorOnWatch: Exception('Network unavailable'),
        );
        final widget = await _buildDashboardApp(
          theme: AppTheme.dark,
          persistenceService: failingService,
        );

        await tester.pumpWidget(widget);
        await tester.pumpAndSettle();

        expect(
          find.text('Could not load your saved pathways.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(failingService.refreshCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
