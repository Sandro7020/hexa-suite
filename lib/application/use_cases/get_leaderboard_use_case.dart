import '../auth/auth_exceptions.dart';
import '../auth/profile_ids.dart';
import '../leaderboard/leaderboard.dart';
import '../ports/auth_session_repository.dart';
import '../ports/leaderboard_api_client.dart';
import '../ports/leaderboard_cache_repository.dart';
import 'authenticated_use_case_decorator.dart';
import 'guest_fallback_use_case_decorator.dart';
import 'use_case.dart';

/// Generic use case querying the **Leaderboard** of any registered variant
/// (`UC-017`, `RF-012`).
///
/// Sends the stored **AuthSession**'s access token only when one exists, so
/// Guests get the ranking without a **Player Standing**, marked as viewed as
/// a Guest so the screen can invite them to log in (`UC-017 E1`).
///
/// Network first: every successful fetch is cached for the active
/// **Profile**; when the server cannot be reached the cached ranking is
/// returned marked stale, and with nothing cached the failure propagates
/// (`UC-017 E2`).
final class GetLeaderboardUseCase
    implements IUseCase<LeaderboardQuery, Leaderboard> {
  /// Number of top entries requested per **Leaderboard**.
  static const int pageSize = 50;

  /// `null` for the anonymous variant, which always queries as a Guest.
  final IAuthSessionRepository? _authSessionRepository;
  final ILeaderboardApiClient _leaderboardApiClient;
  final ILeaderboardCacheRepository _leaderboardCache;
  final DateTime Function() _nowUtc;

  GetLeaderboardUseCase({
    required IAuthSessionRepository this._authSessionRepository,
    required this._leaderboardApiClient,
    required this._leaderboardCache,
    DateTime Function()? nowUtc,
  }) : _nowUtc = nowUtc ?? _systemNowUtc;

  /// Variant that never reads the stored session and never sends a token.
  GetLeaderboardUseCase.anonymous({
    required this._leaderboardApiClient,
    required this._leaderboardCache,
    DateTime Function()? nowUtc,
  }) : _authSessionRepository = null,
       _nowUtc = nowUtc ?? _systemNowUtc;

  static DateTime _systemNowUtc() => DateTime.now().toUtc();

  @override
  Future<Leaderboard> call(LeaderboardQuery input) async {
    final session = await _authSessionRepository?.load();
    final profileId = session?.account.id ?? ProfileIds.guest;
    final Leaderboard fetched;
    try {
      fetched = await _leaderboardApiClient.fetchLeaderboard(
        gameId: input.gameId,
        levelNumber: input.levelNumber,
        limit: pageSize,
        accessToken: session?.accessToken,
      );
    } on NetworkUnavailableException {
      final cached = await _loadCached(profileId, input);
      if (cached == null) rethrow;
      return cached.asStale();
    }

    final leaderboard = (session == null ? fetched.asGuestView() : fetched)
        .fetchedOn(_nowUtc());
    await _saveToCache(profileId, leaderboard);
    return leaderboard;
  }

  Future<Leaderboard?> _loadCached(
    String profileId,
    LeaderboardQuery input,
  ) async {
    try {
      return await _leaderboardCache.load(
        profileId: profileId,
        gameId: input.gameId,
        levelNumber: input.levelNumber,
      );
    } on Exception {
      // An unreadable cache is the same as no cache: surface the outage.
      return null;
    }
  }

  Future<void> _saveToCache(String profileId, Leaderboard leaderboard) async {
    try {
      await _leaderboardCache.save(profileId, leaderboard);
    } on Exception {
      // A failed cache write must not hide a ranking that was just fetched.
    }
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
  required ILeaderboardCacheRepository leaderboardCache,
  void Function()? onSessionExpired,
  DateTime Function()? nowUtc,
}) => GuestFallbackUseCaseDecorator<LeaderboardQuery, Leaderboard>(
  authenticated: AuthenticatedUseCaseDecorator<LeaderboardQuery, Leaderboard>(
    inner: GetLeaderboardUseCase(
      authSessionRepository: authSessionRepository,
      leaderboardApiClient: leaderboardApiClient,
      leaderboardCache: leaderboardCache,
      nowUtc: nowUtc,
    ),
    authSessionRepository: authSessionRepository,
    onSessionExpired: onSessionExpired,
    nowUtc: nowUtc,
  ),
  anonymous: GetLeaderboardUseCase.anonymous(
    leaderboardApiClient: leaderboardApiClient,
    leaderboardCache: leaderboardCache,
    nowUtc: nowUtc,
  ),
  authSessionRepository: authSessionRepository,
);
