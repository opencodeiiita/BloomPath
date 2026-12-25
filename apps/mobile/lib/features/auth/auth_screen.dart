import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/features/auth/forgot_password_screen.dart';
import 'package:bloompath/features/auth/login_screen.dart';
import 'package:bloompath/features/auth/signup_screen.dart';
import 'package:bloompath/providers/auth_provider.dart';

enum AuthView { login, signup, forgotPassword }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  AuthView _view = AuthView.login;

  void _switchTo(AuthView view) {
    ref.read(authControllerProvider.notifier).clearStatus();
    setState(() => _view = view);
  }

  @override
  Widget build(BuildContext context) {
    return switch (_view) {
      AuthView.login => LoginScreen(
        onSwitchToSignup: () => _switchTo(AuthView.signup),
        onSwitchToForgotPassword: () => _switchTo(AuthView.forgotPassword),
      ),
      AuthView.signup => SignupScreen(
        onSwitchToLogin: () => _switchTo(AuthView.login),
      ),
      AuthView.forgotPassword => ForgotPasswordScreen(
        onSwitchToLogin: () => _switchTo(AuthView.login),
      ),
    };
  }
}
