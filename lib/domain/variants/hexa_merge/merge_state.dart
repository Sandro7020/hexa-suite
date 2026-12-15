import '../../engine/core/game_state.dart';
import '../../engine/core/mergeable.dart';
import '../../topology/hex_board.dart';

/// Immutable Hexa Merge play state holding the hexagonal [board], victory
/// [target] cell value, and whether the session has entered **Continued Play**
/// after victory (`ADR-0014`).
final class MergeState<TCell extends IMergeable<TCell>>
    implements IGameState<TCell> {
  @override
  final HexBoard<TCell> board;

  final TCell target;

  final bool isContinued;

  const MergeState({
    required this.board,
    required this.target,
    this.isContinued = false,
  });

  MergeState<TCell> copyWith({
    HexBoard<TCell>? board,
    TCell? target,
    bool? isContinued,
  }) => MergeState<TCell>(
    board: board ?? this.board,
    target: target ?? this.target,
    isContinued: isContinued ?? this.isContinued,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MergeState<TCell> &&
          other.board == board &&
          other.target == target &&
          other.isContinued == isContinued;

  @override
  int get hashCode => Object.hash(board, target, isContinued);

  @override
  String toString() =>
      'MergeState(occupied: ${board.occupiedCount}, target: $target, '
      'isContinued: $isContinued)';
}
