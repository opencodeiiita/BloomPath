import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/main.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/onboarding_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/auth_service.dart';

void main() {
  testWidgets('5-tab shell renders and preserves state across tab switches', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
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

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('My Pathways'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    expect(find.text('No active pathways yet'), findsOneWidget);

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tab state check-ins: 0'));
    await tester.pumpAndSettle();
    expect(find.text('Tab state check-ins: 1'), findsOneWidget);

    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Create Custom AI Pathway'), findsOneWidget);

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Tab state check-ins: 1'), findsOneWidget);
  });
}
