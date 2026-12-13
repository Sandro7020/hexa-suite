import 'dart:async';

import 'package:hexa/application/application.dart';

/// Deterministic in-memory [IAuthApiClient] fake with optional gates, handler
/// override, and fault injection for pure-Dart and widget tests (`ADR-0004`).
final class FakeAuthApiClient implements IAuthApiClient {
  AuthSession? nextSession;
  Object? loginError;
  Completer<void>? loginGate;
  Future<AuthSession> Function({
    required String identifier,
    required String password,
  })?
  onLogin;

  Object? registerError;
  Completer<void>? registerGate;
  Future<AuthSession> Function({
    required String username,
    required String email,
    required String password,
  })?
  onRegister;

  Object? logoutError;

  final List<String> recordedIdentifiers = <String>[];
  int loginCallCount = 0;

  final List<String> recordedRegisterUsernames = <String>[];
  final List<String> recordedRegisterEmails = <String>[];
  final List<String> recordedRegisterPasswords = <String>[];
  int registerCallCount = 0;

  final List<String> recordedLogoutTokens = <String>[];
  int logoutCallCount = 0;

  FakeAuthApiClient({
    this.nextSession,
    this.loginError,
    this.loginGate,
    this.onLogin,
    this.registerError,
    this.registerGate,
    this.onRegister,
    this.logoutError,
  });

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    loginCallCount += 1;
    recordedIdentifiers.add(identifier);

    final gate = loginGate;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }

    if (loginError != null) {
      throw loginError!;
    }

    final handler = onLogin;
    if (handler != null) {
      return handler(identifier: identifier, password: password);
    }

    final session = nextSession;
    if (session == null) {
      throw const InvalidCredentialsException();
    }
    return session;
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String email,
    required String password,
  }) async {
    registerCallCount += 1;
    recordedRegisterUsernames.add(username);
    recordedRegisterEmails.add(email);
    recordedRegisterPasswords.add(password);

    final gate = registerGate;
    if (gate != null && !gate.isCompleted) {
      await gate.future;
    }

    if (registerError != null) {
      throw registerError!;
    }

    final handler = onRegister;
    if (handler != null) {
      return handler(username: username, email: email, password: password);
    }

    final session = nextSession;
    if (session == null) {
      throw const NetworkUnavailableException();
    }
    return session;
  }

  @override
  Future<void> logout({required String accessToken}) async {
    logoutCallCount += 1;
    recordedLogoutTokens.add(accessToken);
    if (logoutError != null) {
      throw logoutError!;
    }
  }
}
