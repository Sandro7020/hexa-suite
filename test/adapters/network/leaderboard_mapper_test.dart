import 'dart:convert';
import 'dart:io';

import 'package:hexa/adapters/adapters.dart';
import 'package:test/test.dart';

String _fixture(String name) =>
    File('test/_support/fixtures/leaderboard/$name').readAsStringSync();

void main() {
  group('LeaderboardMapper', () {
    const mapper = LeaderboardMapper();

    test('should_decode_entries_in_server_order_and_player_standing_when_response_is_authenticated', () {
      // Given
      final body = _fixture('get_leaderboard_authenticated_200.json');

      // When
      final leaderboard = mapper.decode(body);

      // Then
      expect(leaderboard.gameId, 'hexa_lines');
      expect(leaderboard.levelNumber, isNull);
      expect(leaderboard.totalEntries, 3);
      expect(leaderboard.entries.map((e) => (e.rank, e.username, e.score)), [
        (1, 'carlos', 1500),
        (2, 'ana_player', 1000),
        (3, 'luis', 1000),
      ]);
      expect(leaderboard.entries[1].achievedAt, DateTime.utc(2026, 12, 1, 10));
      expect(leaderboard.playerStanding?.username, 'ana_player');
      expect(leaderboard.playerStanding?.rank, 2);
    });

    test(
      'should_decode_level_number_and_no_standing_when_guest_queries_a_level',
      () {
        // Given
        final body = _fixture('get_leaderboard_guest_level_200.json');

        // When
        final leaderboard = mapper.decode(body);

        // Then
        expect(leaderboard.gameId, 'hexa_fit');
        expect(leaderboard.levelNumber, 1);
        expect(leaderboard.playerStanding, isNull);
        expect(leaderboard.entries.single.username, 'maria');
      },
    );

    test('should_round_trip_leaderboard_when_encoded_then_decoded', () {
      // Given
      final original = mapper.decode(
        _fixture('get_leaderboard_authenticated_200.json'),
      );

      // When
      final restored = mapper.decode(jsonEncode(mapper.toJson(original)));

      // Then
      expect(restored, original);
    });

    test(
      'should_round_trip_leaderboard_when_level_and_standing_are_absent',
      () {
        // Given
        final original = mapper.decode(
          _fixture('get_leaderboard_empty_200.json'),
        );

        // When
        final restored = mapper.decode(jsonEncode(mapper.toJson(original)));

        // Then
        expect(restored, original);
        expect(restored.isEmpty, isTrue);
      },
    );

    test('should_throw_format_exception_when_response_body_is_malformed', () {
      // Given
      const malformedBodies = <String>[
        '[]',
        '{"totalEntries":0,"entries":[]}',
        '{"gameId":"hexa_lines","totalEntries":0,"entries":{}}',
        '{"gameId":"hexa_lines","totalEntries":1,"entries":[{"rank":1,"userId":"u","username":"a","achievedAt":"2026-12-01T10:00:00.000Z"}]}',
        '{"gameId":"hexa_lines","totalEntries":1,"entries":[{"rank":1,"userId":"u","username":"a","score":5,"achievedAt":"yesterday"}]}',
        '{"gameId":"hexa_lines","totalEntries":1,"entries":[{"rank":1.7,"userId":"u","username":"a","score":5,"achievedAt":"2026-12-01T10:00:00.000Z"}]}',
      ];

      // When / Then
      for (final body in malformedBodies) {
        expect(() => mapper.decode(body), throwsFormatException, reason: body);
      }
    });
  });
}
