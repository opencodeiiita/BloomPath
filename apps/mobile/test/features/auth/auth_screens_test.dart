import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/core/app_theme.dart';
import 'package:bloompath/features/auth/auth_screen.dart';
import 'package:bloompath/features/auth/forgot_password_screen.dart';
import 'package:bloompath/features/auth/login_screen.dart';
import 'package:bloompath/features/auth/signup_screen.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/services/auth_service.dart';

Future<MockAuthService> _mockService() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return MockAuthService(prefs: prefs);
}

Widget _wrap(Widget child, AuthService service) {
  return ProviderScope(
    overrides: [authServiceProvider.overrideWithValue(service)],
    child: MaterialApp(theme: AppTheme.light, home: child),
  );
}

void _useMobileViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

class _DelayedAuthService implements AuthService {
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  final Completer<AuthUser> _completer = Completer<AuthUser>();

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  AuthUser? get currentUser => null;

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _completer.future;
  }

  @override
  Future<AuthUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    throw const AuthFailure('Not used in this test.');
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> signOut() async {}

  void complete(AuthUser user) => _completer.complete(user);
}

void main() {
  group('LoginScreen', () {
    testWidgets('shows validation errors for empty fields', (tester) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await tester.pumpWidget(
        _wrap(
          LoginScreen(onSwitchToSignup: () {}, onSwitchToForgotPassword: () {}),
          service,
        ),
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Enter your email.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
    });

    testWidgets('shows a validation error for an invalid email', (
      tester,
    ) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await tester.pumpWidget(
        _wrap(
          LoginScreen(onSwitchToSignup: () {}, onSwitchToForgotPassword: () {}),
          service,
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, 'not-an-email');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
    });

    testWidgets('toggles password visibility', (tester) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await tester.pumpWidget(
        _wrap(
          LoginScreen(onSwitchToSignup: () {}, onSwitchToForgotPassword: () {}),
          service,
        ),
      );

      final before = tester.widget<EditableText>(
        find.byType(EditableText).last,
      );
      expect(before.obscureText, isTrue);

      await tester.tap(find.byKey(const Key('password_visibility_toggle')));
      await tester.pump();

      final after = tester.widget<EditableText>(find.byType(EditableText).last);
      expect(after.obscureText, isFalse);
    });

    testWidgets('shows a friendly error banner on failed sign in', (
      tester,
    ) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await tester.pumpWidget(
        _wrap(
          LoginScreen(onSwitchToSignup: () {}, onSwitchToForgotPassword: () {}),
          service,
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).first,
        'nobody@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'wrongpass');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('No account found with this email.'), findsOneWidget);
    });

    testWidgets('shows a loading indicator and disables submit while busy', (
      tester,
    ) async {
      _useMobileViewport(tester);
      final service = _DelayedAuthService();
      await tester.pumpWidget(
        _wrap(
          LoginScreen(onSwitchToSignup: () {}, onSwitchToForgotPassword: () {}),
          service,
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).first,
        'ada@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'secret1');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);

      service.complete(const AuthUser(id: 'x', email: 'ada@example.com'));
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('SignupScreen', () {
    testWidgets('validates password length and confirm match', (tester) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await tester.pumpWidget(
        _wrap(SignupScreen(onSwitchToLogin: () {}), service),
      );

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'ada@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), '123');
      await tester.enterText(find.byType(TextFormField).at(2), '456');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign up'));
      await tester.pumpAndSettle();

      expect(
        find.text('Password must be at least 6 characters.'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match.'), findsOneWidget);
    });

    testWidgets('shows a duplicate email error from the mock service', (
      tester,
    ) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await service.signUpWithEmail(
        email: 'ada@example.com',
        password: 'secret1',
      );

      await tester.pumpWidget(
        _wrap(SignupScreen(onSwitchToLogin: () {}), service),
      );

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'ada@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
      await tester.enterText(find.byType(TextFormField).at(2), 'secret1');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign up'));
      await tester.pumpAndSettle();

      expect(find.text('This email is already registered.'), findsOneWidget);
    });
  });

  group('ForgotPasswordScreen', () {
    testWidgets('shows a validation error then a success confirmation', (
      tester,
    ) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await service.signUpWithEmail(
        email: 'ada@example.com',
        password: 'secret1',
      );

      await tester.pumpWidget(
        _wrap(ForgotPasswordScreen(onSwitchToLogin: () {}), service),
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Send reset link'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your email.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'ada@example.com');
      await tester.tap(find.widgetWithText(FilledButton, 'Send reset link'));
      await tester.pumpAndSettle();

      expect(
        find.text('Password reset email sent. Check your inbox.'),
        findsOneWidget,
      );
    });
  });

  group('AuthScreen', () {
    testWidgets('switches between login, signup, and forgot password views', (
      tester,
    ) async {
      _useMobileViewport(tester);
      final service = await _mockService();
      await tester.pumpWidget(_wrap(const AuthScreen(), service));

      expect(find.text('Welcome back'), findsOneWidget);

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Already have an account?'), findsOneWidget);

      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);

      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Reset password'), findsOneWidget);

      await tester.tap(find.text('Back to sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    });
  });
}
