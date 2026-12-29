import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/features/explore/ai_generating_screen.dart';
import 'package:bloompath/features/explore/create_pathway_screen.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/models/user_profile.dart';
import 'package:bloompath/providers/user_provider.dart';
import 'package:bloompath/services/ai_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUserProfileNotifier extends UserProfileNotifier {
  _FakeUserProfileNotifier(this._initialProfile);

  final UserProfile? _initialProfile;

  @override
  UserProfile? build() => _initialProfile;
}

class _QuickAIService implements AIService {
  @override
  Future<Roadmap> generateRoadmap({
    required String goal,
    String? category,
    int durationWeeks = 2,
    String? experienceLevel,
    int? dailyAvailableMinutes,
    String? environment,
  }) async {
    return Roadmap(
      id: 'ai-test-1',
      title: 'Custom Plan: $goal',
      category: category ?? 'wellness',
      description:
          'Generated for $experienceLevel ($dailyAvailableMinutes min)',
    );
  }

  @override
  Future<Task> adaptTask({required Task task, required String reason}) {
    throw UnimplementedError();
  }
}

void main() {
  Future<ProviderContainer> pumpCreateScreen(
    WidgetTester tester, {
    ThemeData? theme,
    UserProfile? profile,
  }) async {
    final container = ProviderContainer(
      overrides: [
        userProfileProvider.overrideWith(
          () => _FakeUserProfileNotifier(profile),
        ),
        aiServiceProvider.overrideWithValue(_QuickAIService()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: theme ?? AppTheme.light,
          home: const CreatePathwayScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  group('CreatePathwayScreen', () {
    testWidgets('renders heading, inputs, chips, disclaimer in Light & Dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpCreateScreen(tester, theme: AppTheme.light);
      expect(find.text('Create Custom Pathway'), findsOneWidget);
      expect(find.text('Describe your wellness goal'), findsOneWidget);
      expect(
        find.textContaining('not a substitute for professional medical'),
        findsOneWidget,
      );
      expect(find.text('0 / 300'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await pumpCreateScreen(tester, theme: AppTheme.dark);
      expect(find.text('Create Custom Pathway'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rejects empty prompt and whitespace-only prompt', (
      tester,
    ) async {
      await pumpCreateScreen(tester);

      await tester.ensureVisible(find.text('Generate My Pathway'));
      await tester.tap(find.text('Generate My Pathway'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a wellness goal.'), findsOneWidget);
      expect(find.byType(AiGeneratingScreen), findsNothing);

      await tester.enterText(find.byType(TextFormField), '          ');
      await tester.ensureVisible(find.text('Generate My Pathway'));
      await tester.tap(find.text('Generate My Pathway'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter a wellness goal.'), findsOneWidget);
      expect(find.byType(AiGeneratingScreen), findsNothing);
    });

    testWidgets('rejects prompt under 10 characters and over 300 characters', (
      tester,
    ) async {
      await pumpCreateScreen(tester);

      await tester.enterText(find.byType(TextFormField), 'sleep');
      await tester.pumpAndSettle();
      expect(find.text('5 / 300'), findsOneWidget);

      await tester.ensureVisible(find.text('Generate My Pathway'));
      await tester.tap(find.text('Generate My Pathway'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter at least 10 characters.'), findsOneWidget);

      final tooLong = 'a' * 301;
      await tester.enterText(find.byType(TextFormField), tooLong);
      await tester.pumpAndSettle();
      expect(find.text('301 / 300'), findsOneWidget);

      await tester.ensureVisible(find.text('Generate My Pathway'));
      await tester.tap(find.text('Generate My Pathway'));
      await tester.pumpAndSettle();
      expect(
        find.text('Please keep your goal within 300 characters.'),
        findsOneWidget,
      );
    });

    testWidgets('starter chips populate field and update counter', (
      tester,
    ) async {
      await pumpCreateScreen(tester);

      const chipText = 'Improve my sleep routine.';
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, chipText));
      await tester.tap(find.widgetWithText(ChoiceChip, chipText));
      await tester.pumpAndSettle();

      expect(find.text('${chipText.length} / 300'), findsOneWidget);
      final field = tester.widget<TextFormField>(find.byType(TextFormField));
      expect(field.controller?.text, chipText);
    });

    testWidgets(
      'pre-fills profile preferences and overrides do not mutate profile',
      (tester) async {
        const profile = UserProfile(
          id: 'u1',
          experienceLevel: 'intermediate',
          dailyAvailableMinutes: 30,
          environment: 'gym',
        );
        final container = await pumpCreateScreen(tester, profile: profile);

        expect(find.text('Intermediate · 30 min · Gym'), findsOneWidget);

        await tester.ensureVisible(find.text('Session preferences'));
        await tester.tap(find.text('Session preferences'));
        await tester.pumpAndSettle();

        final intermediateChip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, 'Intermediate'),
        );
        expect(intermediateChip.selected, isTrue);

        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Advanced'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'Advanced'));
        await tester.pumpAndSettle();

        expect(
          container.read(userProfileProvider)?.experienceLevel,
          'intermediate',
        );
      },
    );

    testWidgets('valid prompt submits and navigates to AiGeneratingScreen', (
      tester,
    ) async {
      await pumpCreateScreen(tester);

      await tester.enterText(
        find.byType(TextFormField),
        'I want to improve my sleep routine.',
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Generate My Pathway'));
      await tester.tap(find.text('Generate My Pathway'));
      await tester.pumpAndSettle();

      expect(find.byType(AiGeneratingScreen), findsOneWidget);
    });
  });
}
