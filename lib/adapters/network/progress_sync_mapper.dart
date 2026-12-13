import 'dart:convert';

import 'package:hexa/adapters/levels/level_id_codec.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

import 'auth_api_error_mapper.dart';
import 'progress_list_response_dto.dart';

/// Pure-Dart JSON codec/mapper for `GET /api/v1/progress` and
/// `PUT /api/v1/progress/{gameId}` payloads (`SyncProgressRequestDto`,
/// `PlayerProgressResponseDto`, `GetPlayerProgressResponseDto`)
/// (`UC-016`, `RF-011`, `ADR-0012`).
final class ProgressSyncMapper {
  const ProgressSyncMapper();

  /// Encodes [progress] into the `PUT /api/v1/progress/{gameId}` request body
  /// (`SyncProgressRequestDto`: `{ bestScore, levelRecords? }`).
  ///
  /// - `gameId` is sent in the URL path, not the request body.
  /// - `levelRecords` is omitted when empty so endless variants (`hexa_lines`,
  ///   `hexa_merge`) are never rejected by backend validation.
  /// - Records with `stars < 1` are skipped (`LevelRecordSyncDto.stars >= 1`).
  /// - `fewestMoves` is sent as `null` when `bestMoves < 1`.
  Map<String, Object?> encodeUpsertRequest(Progress progress) {
    final encodedRecords = <Map<String, Object?>>[];
    final entries = progress.levelRecords.entries.toList(growable: false);

    final numbered = <({int levelNumber, LevelRecord record})>[];
    for (final entry in entries) {
      if (entry.value.stars < 1) {
        continue;
      }
      final levelNumber = LevelIdCodec.parseLevelNumber(entry.key);
      numbered.add((levelNumber: levelNumber, record: entry.value));
    }
    numbered.sort((a, b) => a.levelNumber.compareTo(b.levelNumber));

    for (final item in numbered) {
      final record = item.record;
      encodedRecords.add(<String, Object?>{
        'levelNumber': item.levelNumber,
        'stars': record.stars.clamp(1, 3),
        'bestScore': record.bestScore < 0 ? 0 : record.bestScore,
        'fewestMoves': record.bestMoves >= 1 ? record.bestMoves : null,
        'shortestTimeMs': record.bestElapsed.inMilliseconds >= 0
            ? record.bestElapsed.inMilliseconds
            : null,
      });
    }

    return <String, Object?>{
      'bestScore': progress.bestScore < 0 ? 0 : progress.bestScore,
      if (encodedRecords.isNotEmpty) 'levelRecords': encodedRecords,
    };
  }

  /// Decodes a `GET /api/v1/progress` response body into a map keyed by
  /// canonical `gameId`, monotonically merging any duplicate `gameId` entries
  /// (`BR-G3`).
  ///
  /// Throws [FormatException] when the response body is malformed.
  Map<String, Progress> decodeFetchResponse(String body) {
    final map = _decodeJsonObject(body);
    final listDto = ProgressListResponseDto.fromJson(map);
    final result = <String, Progress>{};
    for (final progress in listDto.items) {
      final existing = result[progress.gameId];
      result[progress.gameId] = existing == null
          ? progress
          : existing.merge(progress);
    }
    return Map<String, Progress>.unmodifiable(result);
  }

  /// Decodes a `PUT /api/v1/progress/{gameId}` response body
  /// (`PlayerProgressResponseDto`) into domain [Progress].
  ///
  /// Throws [FormatException] when the response body is malformed.
  Progress decodeUpsertResponse(String body) {
    final map = _decodeJsonObject(body);
    return parseValidatedProgress(map);
  }

  /// Validates and parses a `PlayerProgressResponseDto` JSON object into domain
  /// [Progress], throwing [FormatException] when malformed.
  static Progress parseValidatedProgress(Map<String, Object?> json) {
    final rawGameId = json['gameId'];
    if (rawGameId is! String || rawGameId.trim().isEmpty) {
      throw const FormatException('Missing or empty gameId in progress payload');
    }
    final rawBestScore = json['bestScore'];
    if (rawBestScore is! num || !rawBestScore.isFinite) {
      throw const FormatException(
        'Missing or invalid bestScore in progress payload',
      );
    }

    final rawLevels = json['levelRecords'];
    final parsedLevels = <String, LevelRecord>{};
    if (rawLevels != null) {
      if (rawLevels is! List<Object?>) {
        throw const FormatException(
          'Expected "levelRecords" to be a JSON array',
        );
      }
      for (final rawItem in rawLevels) {
        if (rawItem is! Map<Object?, Object?>) {
          throw const FormatException(
            'Expected JSON object inside "levelRecords"',
          );
        }
        final item = <String, Object?>{
          for (final entry in rawItem.entries)
            if (entry.key is String) entry.key as String: entry.value,
        };
        final parsed = _parseLevelRecord(rawGameId, item);
        final existing = parsedLevels[parsed.levelId];
        parsedLevels[parsed.levelId] = existing == null
            ? parsed.record
            : existing.merge(parsed.record);
      }
    }

    return Progress(
      gameId: rawGameId,
      bestScore: rawBestScore.toInt(),
      levelRecords: parsedLevels,
    );
  }

  static ({String levelId, LevelRecord record}) _parseLevelRecord(
    String gameId,
    Map<String, Object?> json,
  ) {
    final rawLevelNumber = json['levelNumber'];
    if (rawLevelNumber is! num ||
        !rawLevelNumber.isFinite ||
        rawLevelNumber < 1) {
      throw const FormatException('Missing or invalid "levelNumber"');
    }
    final rawStars = json['stars'];
    if (rawStars is! num || !rawStars.isFinite) {
      throw const FormatException('Missing or invalid "stars"');
    }
    final rawBestScore = json['bestScore'];
    if (rawBestScore is! num || !rawBestScore.isFinite) {
      throw const FormatException('Missing or invalid "bestScore"');
    }

    final rawFewestMoves = json['fewestMoves'];
    final int bestMoves;
    if (rawFewestMoves == null) {
      bestMoves = 0;
    } else if (rawFewestMoves is num && rawFewestMoves.isFinite) {
      bestMoves = rawFewestMoves.toInt();
    } else {
      throw const FormatException('Invalid "fewestMoves" value');
    }

    final rawShortestTimeMs = json['shortestTimeMs'];
    final int bestElapsedMs;
    if (rawShortestTimeMs == null) {
      bestElapsedMs = 0;
    } else if (rawShortestTimeMs is num && rawShortestTimeMs.isFinite) {
      bestElapsedMs = rawShortestTimeMs.toInt();
    } else {
      throw const FormatException('Invalid "shortestTimeMs" value');
    }

    return (
      levelId: LevelIdCodec.formatLevelId(gameId, rawLevelNumber.toInt()),
      record: LevelRecord(
        stars: rawStars.toInt(),
        bestScore: rawBestScore.toInt(),
        bestMoves: bestMoves,
        bestElapsed: Duration(milliseconds: bestElapsedMs),
      ),
    );
  }

  static Map<String, Object?> _decodeJsonObject(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<Object?, Object?>) {
      throw const FormatException('Expected JSON object');
    }
    return <String, Object?>{
      for (final entry in decoded.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
  }
}

/// Maps HTTP error status codes and bodies on authenticated progress endpoints
/// into typed [AuthSyncException]s (`UC-016`, `AC-016-2`, `UC-016 E2`,
/// `ADR-0012`).
abstract final class ProgressSyncErrorMapper {
  static AuthSyncException mapError({
    required int statusCode,
    required String body,
  }) {
    final envelope = ApiErrorEnvelope.parse(statusCode: statusCode, body: body);

    return switch (statusCode) {
      401 => SessionExpiredException(
        envelope.message.isEmpty ? 'Session expired' : envelope.message,
      ),
      400 || 422 => ApiValidationException(
        message: envelope.combinedMessage.isEmpty
            ? 'Validation failed'
            : envelope.combinedMessage,
        fieldErrors: envelope.fieldErrors,
      ),
      429 => const NetworkUnavailableException(
        'Too many progress sync requests (HTTP 429)',
      ),
      _ => NetworkUnavailableException(
        'Backend progress sync request failed (HTTP $statusCode)',
      ),
    };
  }
}
