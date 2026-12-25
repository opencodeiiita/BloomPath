import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/services/auth_service.dart';

void main() {
  group('authFailureForCode', () {
    test('maps known codes to friendly messages with no raw codes', () {
      const cases = <String, String>{
        'invalid-credential': 'Incorrect email or password.',
        'wrong-password': 'Incorrect email or password.',
        'user-not-found': 'No account found with this email.',
        'email-already-in-use': 'This email is already registered.',
        'weak-password': 'Password must be at least 6 characters.',
        'invalid-email': 'Enter a valid email address.',
        'user-disabled': 'This account has been disabled.',
        'too-many-requests': 'Too many attempts. Please try again later.',
        'network-request-failed':
            'Network error. Check your connection and try again.',
      };

      cases.forEach((code, expected) {
        final failure = authFailureForCode(code);
        expect(failure.message, expected);
        expect(failure.message, isNot(contains('firebase_auth')));
        expect(failure.message, isNot(contains('[')));
      });
    });

    test('falls back to a generic message for unknown codes', () {
      final failure = authFailureForCode('some-unknown-code');
      expect(failure.message, 'Something went wrong. Please try again.');
      expect(failure.message, isNot(contains('firebase_auth')));
    });
  });

  group('MockAuthService', () {
    test('signs up and restores the session across instances', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final first = MockAuthService(prefs: prefs);
      expect(first.currentUser, isNull);

      final user = await first.signUpWithEmail(
        email: 'ada@example.com',
        password: 'secret1',
        displayName: 'Ada',
      );
      expect(user.email, 'ada@example.com');
      expect(user.displayName, 'Ada');
      expect(first.currentUser?.email, 'ada@example.com');

      final second = MockAuthService(prefs: prefs);
      expect(second.currentUser?.email, 'ada@example.com');
    });

    test('rejects a duplicate email on sign up', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = MockAuthService(prefs: prefs);

      await service.signUpWithEmail(
        email: 'ada@example.com',
        password: 'secret1',
      );

      await expectLater(
        service.signUpWithEmail(email: 'ADA@example.com', password: 'secret1'),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.message,
            'message',
            'This email is already registered.',
          ),
        ),
      );
    });

    test(
      'signs in with valid credentials and fails on a wrong password',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final service = MockAuthService(prefs: prefs);
        await service.signUpWithEmail(
          email: 'ada@example.com',
          password: 'secret1',
        );

        final user = await service.signInWithEmail(
          email: 'ada@example.com',
          password: 'secret1',
        );
        expect(user.email, 'ada@example.com');

        await expectLater(
          service.signInWithEmail(email: 'ada@example.com', password: 'wrong'),
          throwsA(
            isA<AuthFailure>().having(
              (e) => e.message,
              'message',
              'Incorrect email or password.',
            ),
          ),
        );
      },
    );

    test('fails sign in for an unknown email', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = MockAuthService(prefs: prefs);

      await expectLater(
        service.signInWithEmail(
          email: 'nobody@example.com',
          password: 'secret1',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.message,
            'message',
            'No account found with this email.',
          ),
        ),
      );
    });

    test('resets password without throwing and signs out cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = MockAuthService(prefs: prefs);
      await service.signUpWithEmail(
        email: 'ada@example.com',
        password: 'secret1',
      );

      await service.sendPasswordResetEmail('ada@example.com');

      await service.signOut();
      expect(service.currentUser, isNull);

      final restarted = MockAuthService(prefs: prefs);
      expect(restarted.currentUser, isNull);
    });
  });
}
