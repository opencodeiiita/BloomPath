import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/features/splash/splash_screen.dart';
import 'package:bloompath/widgets/streak_pill.dart';
import 'package:bloompath/widgets/task_card.dart';

void main() {
  Widget wrapAtWidth({
    required Widget child,
    required ThemeData theme,
    double width = 360,
  }) {
    return MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
  }

  group('TaskCard', () {
    testWidgets(
      'renders pending state cleanly and triggers onToggle with >= 48x48 tap target',
      (WidgetTester tester) async {
        var toggleCount = 0;

        await tester.pumpWidget(
          wrapAtWidth(
            theme: AppTheme.light,
            child: TaskCard(
              title: 'Morning Sunlight Walk',
              pathwayLabel: 'Circadian Reset',
              durationMinutes: 15,
              reminderTime: '7:30 AM',
              isCompleted: false,
              isSkipped: false,
              onToggle: () => toggleCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Morning Sunlight Walk'), findsOneWidget);
        expect(find.text('Circadian Reset'), findsOneWidget);
        expect(find.text('15 min'), findsOneWidget);
        expect(find.text('7:30 AM'), findsOneWidget);
        expect(find.text('Completed'), findsNothing);
        expect(find.text('Skipped'), findsNothing);

        final toggleFinder = find.byKey(const Key('task_card_toggle'));
        expect(toggleFinder, findsOneWidget);

        final toggleSize = tester.getSize(toggleFinder);
        expect(toggleSize.width, greaterThanOrEqualTo(48));
        expect(toggleSize.height, greaterThanOrEqualTo(48));

        await tester.tap(toggleFinder);
        await tester.pump();
        expect(toggleCount, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders completed state with check icon and strikethrough title',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          wrapAtWidth(
            theme: AppTheme.light,
            child: const TaskCard(
              title: 'Hydration Check-In',
              pathwayLabel: 'Hydration Mastery',
              durationMinutes: 5,
              reminderTime: '9:00 AM',
              isCompleted: true,
              isSkipped: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hydration Check-In'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);

        final titleWidget = tester.widget<Text>(
          find.text('Hydration Check-In'),
        );
        expect(titleWidget.style?.decoration, TextDecoration.lineThrough);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('renders skipped state cleanly with skip icon and badge', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        wrapAtWidth(
          theme: AppTheme.light,
          child: const TaskCard(
            title: 'Evening Mobility Stretch',
            pathwayLabel: 'Mobility',
            durationMinutes: 10,
            reminderTime: '8:30 PM',
            isCompleted: false,
            isSkipped: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Evening Mobility Stretch'), findsOneWidget);
      expect(find.text('Skipped'), findsOneWidget);
      expect(find.byIcon(Icons.fast_forward_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('has zero overflow at 360px width in Light and Dark modes', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: const [
                  TaskCard(
                    title: 'Morning Sunlight & Outdoor Breathwork Session',
                    pathwayLabel: 'Circadian Rhythm Reset',
                    durationMinutes: 15,
                    reminderTime: '7:30 AM',
                    isCompleted: false,
                    isSkipped: false,
                  ),
                  SizedBox(height: 12),
                  TaskCard(
                    title: 'Drink 500ml Water Before Coffee',
                    pathwayLabel: 'Hydration Mastery',
                    durationMinutes: 5,
                    reminderTime: '8:00 AM',
                    isCompleted: true,
                    isSkipped: false,
                  ),
                  SizedBox(height: 12),
                  TaskCard(
                    title: 'Desk Posture & Neck Release Routine',
                    pathwayLabel: 'Ergonomics',
                    durationMinutes: 10,
                    reminderTime: '3:00 PM',
                    isCompleted: false,
                    isSkipped: true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('StreakPill', () {
    testWidgets(
      'renders flame icon and formatted streak days at 360px in Light and Dark modes',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final theme in [AppTheme.light, AppTheme.dark]) {
          await tester.pumpWidget(
            wrapAtWidth(
              theme: theme,
              child: const Center(child: StreakPill(streakDays: 5)),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byIcon(Icons.local_fire_department_rounded),
            findsOneWidget,
          );
          expect(find.text('5 Day Streak'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('SplashScreen', () {
    testWidgets('renders branding and tagline without navigating on its own', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const SplashScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('BloomPath'), findsOneWidget);
      expect(find.text('Every step, a quiet becoming'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
