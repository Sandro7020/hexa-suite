import 'dart:convert';

import 'package:hexa/application/application.dart';

import 'auth_api_error_mapper.dart';
import 'json_object_helper.dart';

/// Maps `GET /api/v1/leaderboard` HTTP error responses into typed
/// [AuthSyncException]s (`UC-017`).
abstract final class LeaderboardErrorMapper {
  static AuthSyncException mapError({
    required int statusCode,
    required String body,
  }) => AuthSyncErrorMapper.mapError(
    statusCode: statusCode,
    body: body,
    requestLabel: 'leaderboard',
  );
}

/// Pure-Dart JSON codec for the `GET /api/v1/leaderboard` response
/// (`GetLeaderboardResponseDto`: `{ gameId, levelNumber, totalEntries,
/// entries[], currentPlayer }`) (`UC-017`, `RF-012`).
///
/// [toJson] writes the same shape back so a **Leaderboard** can be stored and
/// restored losslessly.
final class LeaderboardMapper {
  const LeaderboardMapper();

  /// Decodes a response [body] into a [Leaderboard], keeping server order.
  ///
  /// Throws [FormatException] when the body is malformed.
  Leaderboard decode(String body) {
    return fromJson(coerceJsonObject(jsonDecode(body), label: 'response'));
  }

  /// Parses a `GetLeaderboardResponseDto` JSON object.
  Leaderboard fromJson(Map<String, Object?> json) {
    final gameId = json['gameId'];
    if (gameId is! String || gameId.trim().isEmpty) {
      throw const FormatException('Missing or empty "gameId"');
    }
    final levelNumber = json['levelNumber'];
    if (levelNumber != null && levelNumber is! int) {
      throw const FormatException('Invalid "levelNumber"');
    }
    final rawEntries = json['entries'];
    if (rawEntries is! List<Object?>) {
      throw const FormatException('Expected "entries" to be a JSON array');
    }
    final entries = [
      for (final raw in rawEntries)
        _entryFromJson(coerceJsonObject(raw, label: 'entry')),
    ];
    final rawStanding = json['currentPlayer'];
    return Leaderboard(
      gameId: gameId,
      levelNumber: levelNumber as int?,
      totalEntries: _requireInt(json, 'totalEntries'),
      entries: entries,
      playerStanding: rawStanding == null
          ? null
          : _entryFromJson(coerceJsonObject(rawStanding, label: 'currentPlayer')),
    );
  }

  /// Encodes [leaderboard] in the `GetLeaderboardResponseDto` shape.
  Map<String, Object?> toJson(Leaderboard leaderboard) => <String, Object?>{
    'gameId': leaderboard.gameId,
    'levelNumber': leaderboard.levelNumber,
    'totalEntries': leaderboard.totalEntries,
    'entries': [for (final entry in leaderboard.entries) _entryToJson(entry)],
    'currentPlayer': leaderboard.playerStanding == null
        ? null
        : _entryToJson(leaderboard.playerStanding!),
  };

  static Map<String, Object?> _entryToJson(LeaderboardEntry entry) =>
      <String, Object?>{
        'rank': entry.rank,
        'userId': entry.userId,
        'username': entry.username,
        'score': entry.score,
        'achievedAt': entry.achievedAt.toUtc().toIso8601String(),
      };

  static LeaderboardEntry _entryFromJson(Map<String, Object?> json) {
    final userId = json['userId'];
    final username = json['username'];
    final achievedAt = json['achievedAt'];
    if (userId is! String || username is! String) {
      throw const FormatException('Missing "userId" or "username" in entry');
    }
    final parsedAt = achievedAt is String
        ? DateTime.tryParse(achievedAt)
        : null;
    if (parsedAt == null) {
      throw const FormatException('Missing or invalid "achievedAt" in entry');
    }
    return LeaderboardEntry(
      rank: _requireInt(json, 'rank'),
      userId: userId,
      username: username,
      score: _requireInt(json, 'score'),
      achievedAt: parsedAt.toUtc(),
    );
  }

  static int _requireInt(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! int) {
      throw FormatException('Missing or invalid "$key"');
    }
    return value;
  }
}
