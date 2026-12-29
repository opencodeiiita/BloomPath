import 'dart:async';

import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/features/explore/ai_generating_screen.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/template_provider.dart';
import 'package:bloompath/services/ai_service.dart';
import 'package:bloompath/services/template_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _ControlledAIService implements AIService {
  _ControlledAIService(this._onGenerate);

  final Future<Roadmap> Function(String goal) _onGenerate;

  @override
  Future<Roadmap> generateRoadmap({
    required String goal,
    String? category,
    int durationWeeks = 2,
    String? experienceLevel,
    int? dailyAvailableMinutes,
    String? environment,
  }) => _onGenerate(goal);

  @override
  Future<Task> adaptTask({required Task task, required String reason}) {
    throw UnimplementedError();
  }
}

class _FakeTemplateService implements TemplateService {
  _FakeTemplateService(this.templates);

  final List<Roadmap> templates;

  @override
  Future<List<Roadmap>> loadTemplates() async => templates;
}

final List<Roadmap> _curatedFixtures = <Roadmap>[
  const Roadmap(
    id: 'sleep-circadian-reset',
    title: 'Circadian Reset Plan',
    category: 'sleep',
    description:
        'Reset your sleep schedule with morning light and evening wind-down.',
    estimatedDurationWeeks: 2,
    safetyDisclaimer: 'General wellness guidance only.',
  ),
];

void main() {
  Future<void> pumpGeneratingScreen(
    WidgetTester tester, {
    required AIService aiService,
    String goal = 'I want to fix my sleep schedule',
    List<Roadmap>? templates,
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiServiceProvider.overrideWithValue(aiService),
          templateServiceProvider.overrideWithValue(
            _FakeTemplateService(templates ?? _curatedFixtures),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.light,
          home: AiGeneratingScreen(goal: goal),
        ),
      ),
    );
  }

  group('AiGeneratingScreen', () {
    testWidgets('renders breathing loader while generation is in progress', (
      tester,
    ) async {
      final completer = Completer<Roadmap>();
      await pumpGeneratingScreen(
        tester,
        aiService: _ControlledAIService((_) => completer.future),
      );
      await tester.pump();

      expect(
        find.text('Building your personalized pathway...'),
        findsOneWidget,
      );
      expect(find.text('Breathe in... Breathe out...'), findsOneWidget);
      expect(tester.takeException(), isNull);

      completer.complete(
        const Roadmap(id: 'done', title: 'Done Plan', category: 'sleep'),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('displays AI-generated roadmap on success', (tester) async {
      await pumpGeneratingScreen(
        tester,
        aiService: _ControlledAIService(
          (_) async => const Roadmap(
            id: 'ai-sleep-1',
            title: 'AI Sleep Pathway',
            category: 'sleep',
            description: 'Custom AI sleep plan.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI-Generated Pathway'), findsOneWidget);
      expect(find.text('AI Sleep Pathway'), findsOneWidget);
      expect(find.text('Reviewed Template Matched'), findsNothing);
    });

    testWidgets('offline error triggers FallbackMatcher and shows notice', (
      tester,
    ) async {
      await pumpGeneratingScreen(
        tester,
        aiService: _ControlledAIService(
          (_) async => throw const AIServiceException(
            'Device is offline',
            kind: AIServiceErrorKind.offline,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reviewed Template Matched'), findsOneWidget);
      expect(find.text('Circadian Reset Plan'), findsOneWidget);
      expect(find.text('AI-Generated Pathway'), findsNothing);
    });

    testWidgets('HTTP 429 triggers FallbackMatcher', (tester) async {
      await pumpGeneratingScreen(
        tester,
        aiService: _ControlledAIService(
          (_) async => throw const AIServiceException(
            'Too many requests',
            statusCode: 429,
            kind: AIServiceErrorKind.rateLimited,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reviewed Template Matched'), findsOneWidget);
      expect(find.text('Circadian Reset Plan'), findsOneWidget);
    });

    testWidgets('unavailable service triggers FallbackMatcher', (tester) async {
      await pumpGeneratingScreen(
        tester,
        aiService: _ControlledAIService(
          (_) async => throw const AIServiceException(
            'Service unavailable',
            statusCode: 503,
            kind: AIServiceErrorKind.unavailable,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reviewed Template Matched'), findsOneWidget);
      expect(find.text('Circadian Reset Plan'), findsOneWidget);
    });

    testWidgets('no suitable template displays honest failure state', (
      tester,
    ) async {
      await pumpGeneratingScreen(
        tester,
        goal: 'Quantum carburetor calibration routine',
        aiService: _ControlledAIService(
          (_) async => throw const AIServiceException(
            'Offline',
            kind: AIServiceErrorKind.offline,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No Matching Pathway Available'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
      expect(find.text('Reviewed Template Matched'), findsNothing);
    });

    testWidgets('safety refusal does NOT trigger fallback', (tester) async {
      await pumpGeneratingScreen(
        tester,
        goal: 'Prescribe medication for insomnia',
        aiService: _ControlledAIService(
          (_) async => throw const AISafetyRefusalException(
            'BloomPath cannot provide medical prescriptions.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Outside BloomPath Wellness Scope'), findsOneWidget);
      expect(
        find.text('BloomPath cannot provide medical prescriptions.'),
        findsOneWidget,
      );
      expect(find.text('Reviewed Template Matched'), findsNothing);
      expect(find.text('Circadian Reset Plan'), findsNothing);
    });

    testWidgets(
      'back navigation during loading and late completion after disposal cause no exceptions',
      (tester) async {
        final completer = Completer<Roadmap>();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              aiServiceProvider.overrideWithValue(
                _ControlledAIService((_) => completer.future),
              ),
              templateServiceProvider.overrideWithValue(
                _FakeTemplateService(_curatedFixtures),
              ),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AiGeneratingScreen(
                              goal: 'Improve my sleep routine',
                            ),
                          ),
                        );
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump();
        expect(find.byType(AiGeneratingScreen), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(AiGeneratingScreen), findsNothing);

        // Complete pending future after disposal: must not throw or trigger navigation.
        completer.complete(
          const Roadmap(id: 'late', title: 'Late Plan', category: 'sleep'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AiGeneratingScreen), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
