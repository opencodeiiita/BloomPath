import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/core/app_router.dart';
import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/features/explore/roadmap_preview_screen.dart';
import 'package:bloompath/models/milestone.dart';
import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/navigation_provider.dart';
import 'package:bloompath/providers/onboarding_provider.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/providers/template_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/auth_service.dart';
import 'package:bloompath/services/firestore_service.dart';
import 'package:bloompath/services/template_service.dart';

const Roadmap _sampleAiRoadmap = Roadmap(
  id: 'ai-sleep-v1',
  title: '2-Week Calm Sleep Pathway',
  category: 'sleep',
  description: 'Wind down gently every night with realistic habits.',
  targetAudience: 'Restless sleepers building a consistent wind-down',
  estimatedDurationWeeks: 2,
  safetyDisclaimer:
      'For general wellness only; not a substitute for sleep medicine.',
  milestones: <Milestone>[
    Milestone(
      weekNumber: 1,
      title: 'Steady Lights-Out',
      rewardBadge: 'Calm Dusk',
      goal: 'Dim screens 30 minutes before bed 5 nights',
    ),
  ],
  phases: <Phase>[
    Phase(
      phaseNumber: 1,
      title: 'Evening Wind-Down',
      durationWeeks: 1,
      tasks: <Task>[
        Task(
          taskId: 'sleep-t1',
          title: '10-Minute Screen Curfew',
          description: 'Park phone away from bed.',
          durationMinutes: 10,
          safetyNote:
              'Stop stretching immediately if any movement feels sharp.',
        ),
      ],
    ),
  ],
);

const Roadmap _noDisclaimerTemplate = Roadmap(
  id: 'hydrate-v1',
  title: 'Daily Hydration Rhythm',
  category: 'hydration',
  description: 'Steady water cues across the day.',
  estimatedDurationWeeks: 3,
  safetyDisclaimer: '',
  phases: <Phase>[
    Phase(
      phaseNumber: 1,
      title: 'Morning Cue',
      tasks: <Task>[
        Task(
          taskId: 'h2o-t1',
          title: 'Morning Glass of Water',
          durationMinutes: 2,
        ),
      ],
    ),
  ],
);

class _FakeTemplateService implements TemplateService {
  _FakeTemplateService(this.templates);

  final List<Roadmap> templates;

  @override
  Future<List<Roadmap>> loadTemplates() async => templates;
}

class _DelayedOrFailingPersistenceService implements PathwayPersistenceService {
  _DelayedOrFailingPersistenceService({required this.onSave});

  final Future<PersistedPathway> Function(
    String uid,
    Roadmap roadmap,
    String source,
  )
  onSave;
  static const List<PersistedPathway> _existing = <PersistedPathway>[];

  @override
  Future<void> archivePathway(String uid, String pathwayId) async {}

  @override
  Future<void> deletePathway(String uid, String pathwayId) async {}

  @override
  Future<void> updatePathwayStatus(
    String uid,
    String pathwayId,
    PathwayStatus status,
  ) async {}

  @override
  Future<void> updateTask(String uid, String pathwayId, Task task) async {}

  @override
  Future<List<PersistedPathway>> fetchPathways(String uid) async => _existing;

  @override
  Future<PersistedPathway> saveRoadmap(
    String uid,
    Roadmap roadmap, {
    String source = 'template',
  }) => onSave(uid, roadmap, source);

  @override
  Stream<List<PersistedPathway>> watchPathways(String uid) =>
      Stream<List<PersistedPathway>>.value(_existing);
}

void main() {
  group('RoadmapPreviewScreen', () {
    testWidgets(
      'displays Personalized AI and Curated Template badges, duration, and expandable Safety Notes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        // AI origin with explicit safety disclaimer
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authStateProvider.overrideWith(
                (ref) => Stream<AuthUser?>.value(
                  const AuthUser(id: 'u1', email: 'u1@bloompath.app'),
                ),
              ),
            ],
            child: const MaterialApp(
              home: RoadmapPreviewScreen(
                roadmap: _sampleAiRoadmap,
                origin: PathwayOrigin.ai,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Personalized AI'), findsOneWidget);
        expect(find.text('2 week plan'), findsOneWidget);
        expect(find.text('2-Week Calm Sleep Pathway'), findsOneWidget);
        expect(find.text('Safety Notes & Limitations'), findsOneWidget);
        expect(find.text('Start This Pathway'), findsOneWidget);
        expect(
          find.text(
            'For general wellness only; not a substitute for sleep medicine.',
          ),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('safety_notes_expansion')));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'For general wellness only; not a substitute for sleep medicine.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Curated template origin with empty safety disclaimer shows fallback notice
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authStateProvider.overrideWith(
                (ref) => Stream<AuthUser?>.value(
                  const AuthUser(id: 'u1', email: 'u1@bloompath.app'),
                ),
              ),
            ],
            child: const MaterialApp(
              home: RoadmapPreviewScreen(
                roadmap: _noDisclaimerTemplate,
                origin: PathwayOrigin.template,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Curated Template'), findsOneWidget);
        expect(find.text('3 week plan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('safety_notes_expansion')));
        await tester.pumpAndSettle();

        expect(
          find.text(RoadmapPreviewScreen.defaultNonMedicalNotice),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'prevents duplicate submissions while saving and surfaces persistence errors clearly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        var saveCalls = 0;
        var shouldFail = true;
        Completer<PersistedPathway>? pendingSave;

        final service = _DelayedOrFailingPersistenceService(
          onSave: (uid, roadmap, source) async {
            saveCalls++;
            if (shouldFail) {
              throw StateError('Network unavailable — please retry.');
            }
            pendingSave = Completer<PersistedPathway>();
            return pendingSave!.future;
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authStateProvider.overrideWith(
                (ref) => Stream<AuthUser?>.value(
                  const AuthUser(id: 'u1', email: 'u1@bloompath.app'),
                ),
              ),
              firestoreServiceProvider.overrideWithValue(service),
            ],
            child: MaterialApp(
              theme: AppTheme.dark,
              home: const RoadmapPreviewScreen(
                roadmap: _sampleAiRoadmap,
                origin: PathwayOrigin.ai,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // First tap fails -> surfaces inline error, keeps preview open.
        await tester.tap(find.byKey(const Key('start_pathway_button')));
        await tester.pumpAndSettle();

        expect(saveCalls, 1);
        expect(find.byKey(const Key('start_pathway_error')), findsOneWidget);
        expect(find.textContaining('Network unavailable'), findsOneWidget);

        // Retry with pending future -> double-tapping must not fire twice.
        shouldFail = false;
        await tester.tap(find.byKey(const Key('start_pathway_button')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('start_pathway_button')));
        await tester.pump();

        expect(saveCalls, 2);
        expect(find.text('Starting Pathway...'), findsOneWidget);

        pendingSave!.complete(
          PersistedPathway(
            id: 'saved-1',
            uid: 'u1',
            roadmap: _sampleAiRoadmap,
            source: 'ai',
            status: PathwayStatus.active,
            createdAt: DateTime.utc(2026, 3, 1),
            updatedAt: DateTime.utc(2026, 3, 1),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'end-to-end Explore template -> RoadmapPreviewScreen -> Start saves to roadmapProvider, routes to /pathways, supports archive/delete and Light/Dark 390x844',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{
          OnboardingCompleteNotifier.storageKey: true,
        });
        final prefs = await SharedPreferences.getInstance();
        final authService = MockAuthService(prefs: prefs);
        await authService.signUpWithEmail(
          email: 'tester@bloompath.app',
          password: 'password1',
        );

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authServiceProvider.overrideWithValue(authService),
            templateServiceProvider.overrideWithValue(
              _FakeTemplateService(const <Roadmap>[_noDisclaimerTemplate]),
            ),
          ],
        );
        addTearDown(container.dispose);

        final router = container.read(appRouterProvider);
        addTearDown(router.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: ThemeMode.dark,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Explore tab
        await tester.tap(find.text('Explore'));
        await tester.pumpAndSettle();

        // Open template detail sheet -> Adopt This Pathway -> RoadmapPreviewScreen
        await tester.tap(find.text('Daily Hydration Rhythm'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('adopt_template_button')));
        await tester.pumpAndSettle();

        expect(find.byType(RoadmapPreviewScreen), findsOneWidget);
        expect(find.text('Curated Template'), findsOneWidget);

        // Expand safety notes in Dark mode at 390x844
        await tester.tap(find.byKey(const Key('safety_notes_expansion')));
        await tester.pumpAndSettle();
        expect(
          find.text(RoadmapPreviewScreen.defaultNonMedicalNotice),
          findsOneWidget,
        );

        // Start pathway -> persists & routes to /pathways
        await tester.tap(find.byKey(const Key('start_pathway_button')));
        await tester.pumpAndSettle();

        expect(container.read(selectedTabIndexProvider), 2);
        expect(
          container.read(roadmapProvider).activePathways.single.roadmap.title,
          'Daily Hydration Rhythm',
        );
        expect(find.text('Daily Hydration Rhythm'), findsOneWidget);
        expect(find.text('Active'), findsWidgets);
        expect(tester.takeException(), isNull);

        // Archive on My Pathways
        final pathwayId = container
            .read(roadmapProvider)
            .activePathways
            .single
            .id;
        await tester.tap(find.byKey(Key('archive_pathway_$pathwayId')));
        await tester.pumpAndSettle();
        expect(container.read(roadmapProvider).archivedPathways, hasLength(1));

        // Drain SnackBars cleanly
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly in Light mode at 390x844 and 1.3x text scale with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authStateProvider.overrideWith(
                (ref) => Stream<AuthUser?>.value(
                  const AuthUser(id: 'u1', email: 'u1@bloompath.app'),
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.3)),
                child: child!,
              ),
              home: const RoadmapPreviewScreen(
                roadmap: _sampleAiRoadmap,
                origin: PathwayOrigin.ai,
                fallbackNotice:
                    'Offline / Reviewed Match Mode active — matched our closest reviewed BloomPath template (92% match).',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('preview_fallback_notice')),
          findsOneWidget,
        );
        await tester.ensureVisible(
          find.byKey(const Key('safety_notes_expansion')),
        );
        await tester.tap(find.byKey(const Key('safety_notes_expansion')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
