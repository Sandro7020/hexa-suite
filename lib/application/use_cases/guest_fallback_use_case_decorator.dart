import '../auth/auth_exceptions.dart';
import '../ports/auth_session_repository.dart';
import 'use_case.dart';

/// Library-free AOP decorator for use cases that also work without an
/// **AuthSession** (`UC-017 E1`, `ADR-0012`).
///
/// - With no stored session it calls [_anonymous] directly, so Guests never
///   trigger the session-expiry flow.
/// - Otherwise it calls [_authenticated], normally an unchanged
///   `AuthenticatedUseCaseDecorator` that clears the session and notifies on
///   expiry; on [SessionExpiredException] it retries [_anonymous] exactly
///   once, so the caller still gets the Guest result.
final class GuestFallbackUseCaseDecorator<TInput, TOutput>
    implements IUseCase<TInput, TOutput> {
  final IUseCase<TInput, TOutput> _authenticated;
  final IUseCase<TInput, TOutput> _anonymous;
  final IAuthSessionRepository _authSessionRepository;

  const GuestFallbackUseCaseDecorator({
    required this._authenticated,
    required this._anonymous,
    required this._authSessionRepository,
  });

  @override
  Future<TOutput> call(TInput input) async {
    final session = await _authSessionRepository.load();
    if (session == null) return _anonymous(input);
    try {
      return await _authenticated(input);
    } on SessionExpiredException {
      return _anonymous(input);
    }
  }
}
