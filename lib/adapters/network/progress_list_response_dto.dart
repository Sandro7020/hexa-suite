import 'package:hexa/domain/domain.dart';

import 'progress_sync_mapper.dart';

/// Response DTO for `GET /api/v1/progress`
/// (`GetPlayerProgressResponseDto`: `{ items: [ PlayerProgressResponseDto, ... ] }`)
/// (`UC-016`, `RF-011`, `ADR-0012`).
final class ProgressListResponseDto {
  final List<Progress> items;

  ProgressListResponseDto({required List<Progress> items})
    : items = List<Progress>.unmodifiable(items);

  /// Parses `{ "items": [ ... ] }`, throwing [FormatException] when the
  /// structure or any item is malformed.
  factory ProgressListResponseDto.fromJson(Map<String, Object?> json) {
    final rawItems = json['items'];
    if (rawItems is! List<Object?>) {
      throw const FormatException('Missing or invalid items list');
    }

    final parsed = <Progress>[];
    for (final rawItem in rawItems) {
      if (rawItem is! Map<Object?, Object?>) {
        throw const FormatException('Expected JSON object in progress items');
      }
      final itemMap = <String, Object?>{
        for (final entry in rawItem.entries)
          if (entry.key is String) entry.key as String: entry.value,
      };
      parsed.add(ProgressSyncMapper.parseValidatedProgress(itemMap));
    }
    return ProgressListResponseDto(items: parsed);
  }
}
