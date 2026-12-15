import 'package:hexa/domain/domain.dart';

import 'level_record_dto.dart';
import 'progress_dto.dart';

/// Maps between domain [Progress] / [LevelRecord] entities and JSON-ready DTOs.
final class ProgressMapper {
  const ProgressMapper();

  ProgressDto toDto(Progress progress) {
    return ProgressDto(
      gameId: progress.gameId,
      bestScore: progress.bestScore,
      levelRecords: <String, LevelRecordDto>{
        for (final entry in progress.levelRecords.entries)
          entry.key: _levelRecordToDto(entry.value),
      },
      metrics: progress.metrics,
    );
  }

  Progress toDomain(ProgressDto dto) {
    return Progress(
      gameId: dto.gameId,
      bestScore: dto.bestScore,
      levelRecords: <String, LevelRecord>{
        for (final entry in dto.levelRecords.entries)
          entry.key: _levelRecordToDomain(entry.value),
      },
      metrics: dto.metrics,
    );
  }

  Map<String, Object?> toJson(Progress progress) => toDto(progress).toJson();

  Progress fromJson(Map<String, Object?> json) =>
      toDomain(ProgressDto.fromJson(json));

  LevelRecordDto _levelRecordToDto(LevelRecord record) => LevelRecordDto(
    stars: record.stars,
    bestScore: record.bestScore,
    bestMoves: record.bestMoves,
    bestElapsedMs: record.bestElapsed.inMilliseconds,
  );

  LevelRecord _levelRecordToDomain(LevelRecordDto dto) => LevelRecord(
    stars: dto.stars,
    bestScore: dto.bestScore,
    bestMoves: dto.bestMoves,
    bestElapsed: Duration(milliseconds: dto.bestElapsedMs),
  );
}
