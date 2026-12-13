import 'package:hexa/application/application.dart';

import 'account_dto.dart';

/// Pure-Dart JSON DTO mapping REST authentication responses
/// (`POST /api/v1/auth/login` and `POST /api/v1/auth/register`,
/// `AuthSessionResponseDto`) into [AuthSession] (`UC-012`, `UC-013`,
/// `ADR-0012`).
final class AuthResponseDto {
  final String accessToken;
  final int expiresInSeconds;
  final AccountDto user;

  const AuthResponseDto({
    required this.accessToken,
    required this.expiresInSeconds,
    required this.user,
  });

  factory AuthResponseDto.fromJson(Map<String, Object?> json) {
    final rawToken = json['accessToken'];
    if (rawToken is! String || rawToken.trim().isEmpty) {
      throw const FormatException('Missing or invalid "accessToken"');
    }

    final rawExpiresIn = json['expiresInSeconds'];
    if (rawExpiresIn is! num ||
        !rawExpiresIn.isFinite ||
        rawExpiresIn <= 0 ||
        rawExpiresIn != rawExpiresIn.truncateToDouble()) {
      throw const FormatException('Missing or invalid "expiresInSeconds"');
    }

    final rawUser = json['user'];
    if (rawUser is! Map<Object?, Object?>) {
      throw const FormatException('Missing or invalid "user" object');
    }
    final userMap = <String, Object?>{
      for (final entry in rawUser.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };

    return AuthResponseDto(
      accessToken: rawToken,
      expiresInSeconds: rawExpiresIn.toInt(),
      user: AccountDto.fromJson(userMap),
    );
  }

  /// Converts this DTO into an [AuthSession], deriving [AuthSession.expiresAt]
  /// from [expiresInSeconds] relative to [now] (UTC).
  AuthSession toApplication({required DateTime now}) {
    final parsedExpiry = now.toUtc().add(Duration(seconds: expiresInSeconds));
    return AuthSession(
      accessToken: accessToken,
      expiresAt: parsedExpiry,
      account: user.toApplication(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'accessToken': accessToken,
    'expiresInSeconds': expiresInSeconds,
    'user': user.toJson(),
  };

  /// Redacts [accessToken] so bearer credentials are never leaked in logs
  /// (`RNF-09`).
  @override
  String toString() =>
      'AuthResponseDto(user: ${user.username}, '
      'expiresInSeconds: $expiresInSeconds, '
      'hasToken: ${accessToken.isNotEmpty})';
}
