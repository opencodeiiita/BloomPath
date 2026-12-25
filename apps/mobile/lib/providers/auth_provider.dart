import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/auth_service.dart';

const bool _useMockAuth = bool.fromEnvironment(
  'USE_MOCK_AI',
  defaultValue: false,
);

final authServiceProvider = Provider<AuthService>((ref) {
  if (_useMockAuth) {
    return MockAuthService(prefs: ref.watch(sharedPreferencesProvider));
  }
  return FirebaseAuthService();
});

final authStateProvider = StreamProvider<AuthUser?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

/// UI state for the auth flow, with a friendly error/success message.
class AuthControllerState {
  const AuthControllerState({
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
  });

  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;
}

class AuthController extends Notifier<AuthControllerState> {
  @override
  AuthControllerState build() => const AuthControllerState();

  AuthService get _service => ref.read(authServiceProvider);

  /// Clears the error/success banner, e.g. when the user edits a field.
  void clearStatus() {
    state = const AuthControllerState();
  }

  Future<bool> signIn({required String email, required String password}) async {
    state = const AuthControllerState(isLoading: true);
    try {
      await _service.signInWithEmail(email: email, password: password);
      state = const AuthControllerState();
      return true;
    } on AuthFailure catch (error) {
      state = AuthControllerState(errorMessage: error.message);
      return false;
    } catch (_) {
      state = const AuthControllerState(
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    state = const AuthControllerState(isLoading: true);
    try {
      await _service.signUpWithEmail(
        email: email,
        password: password,
        displayName: displayName,
      );
      state = const AuthControllerState();
      return true;
    } on AuthFailure catch (error) {
      state = AuthControllerState(errorMessage: error.message);
      return false;
    } catch (_) {
      state = const AuthControllerState(
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    }
  }

  Future<bool> resetPassword(String email) async {
    state = const AuthControllerState(isLoading: true);
    try {
      await _service.sendPasswordResetEmail(email);
      state = const AuthControllerState(
        successMessage: 'Password reset email sent. Check your inbox.',
      );
      return true;
    } on AuthFailure catch (error) {
      state = AuthControllerState(errorMessage: error.message);
      return false;
    } catch (_) {
      state = const AuthControllerState(
        errorMessage: 'Something went wrong. Please try again.',
      );
      return false;
    }
  }

  Future<void> signOut() async {
    state = const AuthControllerState(isLoading: true);
    try {
      await _service.signOut();
      state = const AuthControllerState();
    } on AuthFailure catch (error) {
      state = AuthControllerState(errorMessage: error.message);
    } catch (_) {
      state = const AuthControllerState(
        errorMessage: 'Something went wrong. Please try again.',
      );
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthControllerState>(AuthController.new);
