import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/core/theme/app_typography.dart';
import 'package:bloompath/main.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/onboarding_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Design tokens & AppTheme', () {
    test('brand and semantic color tokens match specification', () {
      expect(AppColors.emerald, const Color(0xFF0F4C3A));
      expect(AppColors.teal, const Color(0xFF14B8A6));
      expect(AppColors.cream, const Color(0xFFF8FAF9));
      expect(AppColors.slate, const Color(0xFF0F172A));
      expect(AppColors.success, const Color(0xFF16A34A));
      expect(AppColors.warning, const Color(0xFFD97706));
      expect(AppColors.error, const Color(0xFFDC2626));

      expect(AppTheme.emerald, AppColors.emerald);
      expect(AppTheme.teal, AppColors.teal);
      expect(AppTheme.cream, AppColors.cream);
      expect(AppTheme.slate, AppColors.slate);
      expect(AppSpacing.md, 16);
      expect(AppSpacing.radiusCard, 16);
      expect(AppTypography.fontFamily, 'Inter');
    });

    test('light and dark Material 3 themes style core components', () {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        expect(theme.useMaterial3, isTrue);
        expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
        expect(theme.chipTheme.shape, isA<RoundedRectangleBorder>());
        expect(theme.filledButtonTheme.style, isNotNull);
        expect(theme.elevatedButtonTheme.style, isNotNull);
        expect(theme.outlinedButtonTheme.style, isNotNull);
        expect(theme.inputDecorationTheme.filled, isTrue);
        expect(theme.inputDecorationTheme.border, isA<OutlineInputBorder>());
      }

      expect(AppTheme.light.brightness, Brightness.light);
      expect(AppTheme.light.scaffoldBackgroundColor, AppColors.cream);
      expect(AppTheme.light.colorScheme.primary, AppColors.emerald);

      expect(AppTheme.dark.brightness, Brightness.dark);
      expect(AppTheme.dark.scaffoldBackgroundColor, AppColors.slate);
      expect(AppTheme.dark.colorScheme.primary, AppColors.teal);
    });

    testWidgets(
      'themed cards, chips, buttons, and text fields render cleanly at 390x844',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final theme in [AppTheme.light, AppTheme.dark]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                appBar: AppBar(title: const Text('Theme Showcase')),
                body: ListView(
                  padding: AppSpacing.screenPadding,
                  children: [
                    Card(
                      child: Padding(
                        padding: AppSpacing.cardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Morning Breathwork',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            const Wrap(
                              spacing: AppSpacing.sm,
                              children: [
                                Chip(label: Text('Calm')),
                                ChoiceChip(
                                  label: Text('5 min'),
                                  selected: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const TextField(
                      decoration: InputDecoration(
                        labelText: 'Wellness goal',
                        hintText: 'e.g. Sleep before 11 PM',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () {},
                            child: const Text('Continue'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {},
                            child: const Text('Reset'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('themeModeProvider & SharedPreferences persistence', () {
    test('hydrates stored mode and handles invalid values safely', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        ThemeModeNotifier.storageKey: 'dark',
      });
      final darkPrefs = await SharedPreferences.getInstance();
      final darkContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(darkPrefs)],
      );
      addTearDown(darkContainer.dispose);
      expect(darkContainer.read(themeModeProvider), ThemeMode.dark);

      SharedPreferences.setMockInitialValues(<String, Object>{
        ThemeModeNotifier.storageKey: 'unexpected_value',
      });
      final invalidPrefs = await SharedPreferences.getInstance();
      final fallbackContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(invalidPrefs)],
      );
      addTearDown(fallbackContainer.dispose);
      expect(fallbackContainer.read(themeModeProvider), ThemeMode.system);
    });

    test('toggleTheme updates state and persists across restarts', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      final firstContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(firstContainer.dispose);

      expect(firstContainer.read(themeModeProvider), ThemeMode.system);

      await firstContainer
          .read(themeModeProvider.notifier)
          .toggleTheme(Brightness.light);
      expect(firstContainer.read(themeModeProvider), ThemeMode.dark);
      expect(prefs.getString(ThemeModeNotifier.storageKey), 'dark');

      // Simulate Chrome refresh / app restart with the same SharedPreferences.
      final restartedContainer = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(restartedContainer.dispose);
      expect(restartedContainer.read(themeModeProvider), ThemeMode.dark);

      await restartedContainer
          .read(themeModeProvider.notifier)
          .toggleTheme(Brightness.dark);
      expect(restartedContainer.read(themeModeProvider), ThemeMode.light);
      expect(prefs.getString(ThemeModeNotifier.storageKey), 'light');
    });
  });

  group('AppShell theme toggle', () {
    testWidgets(
      'switches light/dark mode from shell app bar and restores on rebuild',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues(<String, Object>{
          ThemeModeNotifier.storageKey: 'light',
          OnboardingCompleteNotifier.storageKey: true,
        });
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authStateProvider.overrideWith(
                (ref) => Stream.value(
                  const AuthUser(id: 'test-user', email: 'test@bloompath.dev'),
                ),
              ),
            ],
            child: const BloomPathApp(),
          ),
        );
        await tester.pumpAndSettle();

        final toggleFinder = find.byKey(const Key('theme_toggle_button'));
        expect(toggleFinder, findsOneWidget);
        expect(
          Theme.of(tester.element(toggleFinder)).brightness,
          Brightness.light,
        );
        expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);

        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(
          Theme.of(tester.element(toggleFinder)).brightness,
          Brightness.dark,
        );
        expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
        expect(prefs.getString(ThemeModeNotifier.storageKey), 'dark');

        // Remount fresh ProviderScope using persisted SharedPreferences.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              authStateProvider.overrideWith(
                (ref) => Stream.value(
                  const AuthUser(id: 'test-user', email: 'test@bloompath.dev'),
                ),
              ),
            ],
            child: const BloomPathApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Theme.of(tester.element(toggleFinder)).brightness,
          Brightness.dark,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
