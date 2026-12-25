import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A minimal authenticated user exposed by [AuthService].
@immutable
class AuthUser {
  const AuthUser({required this.id, this.email, this.displayName});

  final String id;
  final String? email;
  final String? displayName;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    if (email != null) 'email': email,
    if (displayName != null) 'displayName': displayName,
  };

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String? ?? '',
    email: json['email'] as String?,
    displayName: json['displayName'] as String?,
  );
}

/// A user-facing auth error with a short, friendly message.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Maps a Firebase auth code to a friendly [AuthFailure] message.
AuthFailure authFailureForCode(String code) {
  final message = switch (code) {
    'invalid-credential' || 'wrong-password' => 'Incorrect email or password.',
    'user-not-found' => 'No account found with this email.',
    'email-already-in-use' => 'This email is already registered.',
    'weak-password' => 'Password must be at least 6 characters.',
    'invalid-email' => 'Enter a valid email address.',
    'user-disabled' => 'This account has been disabled.',
    'too-many-requests' => 'Too many attempts. Please try again later.',
    'network-request-failed' =>
      'Network error. Check your connection and try again.',
    _ => 'Something went wrong. Please try again.',
  };
  return AuthFailure(message);
}

/// Contract for email/password authentication.
abstract class AuthService {
  Stream<AuthUser?> get authStateChanges;

  AuthUser? get currentUser;

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  });

  Future<void> sendPasswordResetEmail(String email);

  Future<void> signOut();
}

/// Production implementation backed by Firebase Auth.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AuthUser?> get authStateChanges =>
      _auth.authStateChanges().map(_mapUser);

  @override
  AuthUser? get currentUser => _mapUser(_auth.currentUser);

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return _requireUser(result.user);
    } on FirebaseAuthException catch (error) {
      throw authFailureForCode(error.code);
    }
  }

  @override
  Future<AuthUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final name = displayName?.trim();
      if (name != null && name.isNotEmpty) {
        await result.user?.updateDisplayName(name);
      }
      return _requireUser(result.user);
    } on FirebaseAuthException catch (error) {
      throw authFailureForCode(error.code);
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      throw authFailureForCode(error.code);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (error) {
      throw authFailureForCode(error.code);
    }
  }

  AuthUser _requireUser(User? user) {
    if (user == null) {
      throw const AuthFailure('Something went wrong. Please try again.');
    }
    return _mapUser(user)!;
  }

  AuthUser? _mapUser(User? user) => user == null
      ? null
      : AuthUser(
          id: user.uid,
          email: user.email,
          displayName: user.displayName,
        );
}

/// Offline mock used when `USE_MOCK_AI=true` so the full auth flow runs
/// without Firebase. Mock accounts and the session persist in
/// [SharedPreferences] as JSON, so a refresh keeps the user signed in.
/// These are offline test fixtures only and never hold real credentials.
class MockAuthService implements AuthService {
  MockAuthService({SharedPreferences? prefs}) {
    _prefs = prefs;
    _hydrate();
  }

  static const String accountsKey = 'bloompath_mock_accounts';
  static const String sessionKey = 'bloompath_mock_session';

  SharedPreferences? _prefs;
  final Map<String, _MockAccount> _accounts = <String, _MockAccount>{};
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  @override
  Stream<AuthUser?> get authStateChanges async* {
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> signUpWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    await _resolvePrefs();
    final normalized = email.trim().toLowerCase();
    if (_accounts.containsKey(normalized)) {
      throw const AuthFailure('This email is already registered.');
    }
    final name = displayName?.trim();
    final user = AuthUser(
      id: 'mock-$normalized',
      email: normalized,
      displayName: (name == null || name.isEmpty) ? null : name,
    );
    _accounts[normalized] = _MockAccount(
      id: user.id,
      email: normalized,
      password: password,
      displayName: user.displayName,
    );
    _currentUser = user;
    await _persist();
    _emitCurrent();
    return user;
  }

  @override
  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _resolvePrefs();
    final normalized = email.trim().toLowerCase();
    final account = _accounts[normalized];
    if (account == null) {
      throw const AuthFailure('No account found with this email.');
    }
    if (account.password != password) {
      throw const AuthFailure('Incorrect email or password.');
    }
    _currentUser = AuthUser(
      id: account.id,
      email: account.email,
      displayName: account.displayName,
    );
    await _persistSession();
    _emitCurrent();
    return _currentUser!;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await _resolvePrefs();
    // Simulated success: no-op for offline testing.
  }

  @override
  Future<void> signOut() async {
    await _resolvePrefs();
    _currentUser = null;
    await _persistSession();
    _emitCurrent();
  }

  void _hydrate() {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      final accountsRaw = prefs.getString(accountsKey);
      if (accountsRaw != null && accountsRaw.isNotEmpty) {
        final decoded = jsonDecode(accountsRaw);
        if (decoded is Map<String, dynamic>) {
          decoded.forEach((email, value) {
            if (value is Map<String, dynamic>) {
              _accounts[email] = _MockAccount.fromJson(value);
            }
          });
        }
      }

      final sessionRaw = prefs.getString(sessionKey);
      if (sessionRaw != null && sessionRaw.isNotEmpty) {
        final decoded = jsonDecode(sessionRaw);
        if (decoded is Map<String, dynamic>) {
          _currentUser = AuthUser.fromJson(decoded);
        }
      }
    } catch (_) {
      // Ignore malformed mock data and start fresh.
    }
  }

  Future<SharedPreferences> _resolvePrefs() async {
    if (_prefs == null) {
      _prefs = await SharedPreferences.getInstance();
      _hydrate();
    }
    return _prefs!;
  }

  Future<void> _persist() async {
    final prefs = await _resolvePrefs();
    final accountsJson = <String, dynamic>{
      for (final entry in _accounts.entries) entry.key: entry.value.toJson(),
    };
    await prefs.setString(accountsKey, jsonEncode(accountsJson));
    await _persistSession();
  }

  Future<void> _persistSession() async {
    final prefs = await _resolvePrefs();
    final user = _currentUser;
    if (user == null) {
      await prefs.remove(sessionKey);
    } else {
      await prefs.setString(sessionKey, jsonEncode(user.toJson()));
    }
  }

  void _emitCurrent() {
    if (!_controller.isClosed) {
      _controller.add(_currentUser);
    }
  }
}

class _MockAccount {
  const _MockAccount({
    required this.id,
    required this.email,
    required this.password,
    this.displayName,
  });

  final String id;
  final String email;
  final String password;
  final String? displayName;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'email': email,
    'password': password,
    if (displayName != null) 'displayName': displayName,
  };

  factory _MockAccount.fromJson(Map<String, dynamic> json) => _MockAccount(
    id: json['id'] as String? ?? '',
    email: json['email'] as String? ?? '',
    password: json['password'] as String? ?? '',
    displayName: json['displayName'] as String?,
  );
}
