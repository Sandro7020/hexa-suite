import 'level_record_dto.dart';

/// JSON-serializable DTO for a player's cumulative progress in one game variant.
final class ProgressDto {
  final String gameId;
  final int bestScore;
  final Map<String, LevelRecordDto> levelRecords;
  final Map<String, int> metrics;

  ProgressDto({
    required this.gameId,
    required this.bestScore,
    Map<String, LevelRecordDto> levelRecords = const {},
    Map<String, int> metrics = const {},
  }) : levelRecords = Map<String, LevelRecordDto>.unmodifiable(levelRecords),
       metrics = Map<String, int>.unmodifiable(metrics);

  factory ProgressDto.fromJson(Map<String, Object?> json) {
    final rawLevels = json['levelRecords'] as Map<Object?, Object?>?;
    final parsedLevels = <String, LevelRecordDto>{};
    if (rawLevels != null) {
      for (final entry in rawLevels.entries) {
        final key = entry.key as String;
        final value = entry.value as Map<Object?, Object?>;
        parsedLevels[key] = LevelRecordDto.fromJson(
          value.cast<String, Object?>(),
        );
      }
    }
    final rawMetrics = json['metrics'] as Map<Object?, Object?>?;
    final parsedMetrics = <String, int>{};
    if (rawMetrics != null) {
      for (final entry in rawMetrics.entries) {
        parsedMetrics[entry.key as String] = (entry.value as num).toInt();
      }
    }
    return ProgressDto(
      gameId: json['gameId'] as String,
      bestScore: (json['bestScore'] as num).toInt(),
      levelRecords: parsedLevels,
      metrics: parsedMetrics,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'gameId': gameId,
    'bestScore': bestScore,
    'levelRecords': <String, Object?>{
      for (final entry in levelRecords.entries) entry.key: entry.value.toJson(),
    },
    if (metrics.isNotEmpty) 'metrics': Map<String, int>.of(metrics),
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ProgressDto) return false;
    if (other.gameId != gameId || other.bestScore != bestScore) return false;
    if (other.levelRecords.length != levelRecords.length) return false;
    for (final entry in levelRecords.entries) {
      if (other.levelRecords[entry.key] != entry.value) return false;
    }
    if (other.metrics.length != metrics.length) return false;
    for (final entry in metrics.entries) {
      if (other.metrics[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    gameId,
    bestScore,
    Object.hashAllUnordered(
      levelRecords.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAllUnordered(
      metrics.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() =>
      'ProgressDto(gameId: $gameId, bestScore: $bestScore, levels: ${levelRecords.length}, metrics: ${metrics.length})';
}
