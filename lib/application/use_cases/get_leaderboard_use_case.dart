import '../leaderboard/leaderboard.dart';
import '../ports/auth_session_repository.dart';
import '../ports/leaderboard_api_client.dart';
import 'authenticated_use_case_decorator.dart';
import 'guest_fallback_use_case_decorator.dart';
import 'use_case.dart';

/// Generic use case querying the **Leaderboard** of any registered variant
/// (`UC-017`, `RF-012`).
///
/// Sends the stored **AuthSession**'s access token only when one exists, so
/// Guests get the ranking without a **Player Standing**, marked as viewed as
/// a Guest so the screen can invite them to log in (`UC-017 E1`).
final class GetLeaderboardUseCase
    implements IUseCase<LeaderboardQuery, Leaderboard> {
  /// Number of top entries requested per **Leaderboard**.
  static const int pageSize = 50;

  /// `null` for the anonymous variant, which always queries as a Guest.
  final IAuthSessionRepository? _authSessionRepository;
  final ILeaderboardApiClient _leaderboardApiClient;

  const GetLeaderboardUseCase({
    required IAuthSessionRepository this._authSessionRepository,
    required this._leaderboardApiClient,
  });

  /// Variant that never reads the stored session and never sends a token.
  const GetLeaderboardUseCase.anonymous({required this._leaderboardApiClient})
    : _authSessionRepository = null;

  @override
  Future<Leaderboard> call(LeaderboardQuery input) async {
    final session = await _authSessionRepository?.load();
    final leaderboard = await _leaderboardApiClient.fetchLeaderboard(
      gameId: input.gameId,
      levelNumber: input.levelNumber,
      limit: pageSize,
      accessToken: session?.accessToken,
    );
    return session == null ? leaderboard.asGuestView() : leaderboard;
  }
}

/// Composes the **Leaderboard** query: a [GuestFallbackUseCaseDecorator]
/// around the unchanged [AuthenticatedUseCaseDecorator] over
/// [GetLeaderboardUseCase], so an expired session runs the usual expiry flow
/// ([onSessionExpired] fires once) and still yields the Guest ranking
/// (`UC-017 E1`, `UC-014 A2`).
IUseCase<LeaderboardQuery, Leaderboard> composeLeaderboardUseCase({
  required IAuthSessionRepository authSessionRepository,
  required ILeaderboardApiClient leaderboardApiClient,
  void Function()? onSessionExpired,
  DateTime Function()? nowUtc,
}) => GuestFallbackUseCaseDecorator<LeaderboardQuery, Leaderboard>(
  authenticated: AuthenticatedUseCaseDecorator<LeaderboardQuery, Leaderboard>(
    inner: GetLeaderboardUseCase(
      authSessionRepository: authSessionRepository,
      leaderboardApiClient: leaderboardApiClient,
    ),
    authSessionRepository: authSessionRepository,
    onSessionExpired: onSessionExpired,
    nowUtc: nowUtc,
  ),
  anonymous: GetLeaderboardUseCase.anonymous(
    leaderboardApiClient: leaderboardApiClient,
  ),
  authSessionRepository: authSessionRepository,
);
