import 'dart:convert';

import 'package:hexa/application/application.dart';

/// Parsed backend JSON error envelope (`ErrorEnvelopeDto`) used by HTTP
/// adapters (`ADR-0012`).
final class ApiErrorEnvelope {
  final int statusCode;
  final String? code;
  final String message;
  final List<String> details;
  final String? field;
  final Map<String, String> fieldErrors;

  const ApiErrorEnvelope({
    required this.statusCode,
    required this.message,
    this.code,
    this.details = const <String>[],
    this.field,
    this.fieldErrors = const <String, String>{},
  });

  /// Combines [message] and [details] into a single human-readable summary.
  String get combinedMessage {
    if (details.isEmpty) {
      return message;
    }
    final detailText = details.join('; ');
    if (message.isEmpty) {
      return detailText;
    }
    return '$message: $detailText';
  }

  /// Defensively parses a JSON error payload; tolerates plain-text or empty
  /// bodies without throwing.
  factory ApiErrorEnvelope.parse({
    required int statusCode,
    required String body,
  }) {
    if (body.trim().isEmpty) {
      return ApiErrorEnvelope(statusCode: statusCode, message: '');
    }

    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return ApiErrorEnvelope(statusCode: statusCode, message: '');
    }

    if (decoded is! Map<Object?, Object?>) {
      return ApiErrorEnvelope(statusCode: statusCode, message: '');
    }

    final rawCode = decoded['code'];
    final code = rawCode is String && rawCode.trim().isNotEmpty
        ? rawCode.trim()
        : null;

    final rawMessage = decoded['message'];
    final message = switch (rawMessage) {
      final String text => text.trim(),
      final List<Object?> items => items
          .whereType<String>()
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .join('; '),
      _ => '',
    };

    final details = _parseDetails(decoded['details']);

    final rawField = decoded['field'];
    final field = rawField is String && rawField.trim().isNotEmpty
        ? rawField.trim()
        : null;

    final fieldErrors = _parseFieldErrors(
      decoded['fieldErrors'] ?? decoded['errors'],
    );

    return ApiErrorEnvelope(
      statusCode: statusCode,
      code: code,
      message: message,
      details: details,
      field: field,
      fieldErrors: fieldErrors,
    );
  }

  static List<String> _parseDetails(Object? raw) {
    if (raw is! List<Object?>) {
      return const <String>[];
    }
    final parsed = raw
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
    return List<String>.unmodifiable(parsed);
  }

  static Map<String, String> _parseFieldErrors(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return const <String, String>{};
    }
    final parsed = <String, String>{};
    for (final entry in raw.entries) {
      final key = entry.key;
      final value = entry.value;
      if (key is! String || key.trim().isEmpty) {
        continue;
      }
      if (value is String && value.trim().isNotEmpty) {
        parsed[key] = value.trim();
      } else if (value is List<Object?>) {
        final joined = value
            .whereType<String>()
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .join('; ');
        if (joined.isNotEmpty) {
          parsed[key] = joined;
        }
      }
    }
    return Map<String, String>.unmodifiable(parsed);
  }
}

/// Maps HTTP error status codes and bodies on authentication endpoints into
/// typed [AuthSyncException]s (`UC-012`, `UC-013`, `UC-014`, `BR-013-3`,
/// `ADR-0012`).
abstract final class AuthApiErrorMapper {
  static AuthSyncException mapAuthError({
    required int statusCode,
    required String body,
  }) {
    final envelope = ApiErrorEnvelope.parse(statusCode: statusCode, body: body);

    return switch (statusCode) {
      // Never surface server hints that distinguish unknown identifier vs wrong
      // password (`BR-013-3`, `AC-013-2`).
      401 => const InvalidCredentialsException(),
      400 || 422 => ApiValidationException(
        message: envelope.combinedMessage.isEmpty
            ? 'Validation failed'
            : envelope.combinedMessage,
        fieldErrors: envelope.fieldErrors,
      ),
      // Keep decoupled from backend message text: preserve explicit `field`
      // only if supplied, otherwise leave `field: null` (`DUPLICATE_ACCOUNT`).
      409 => DuplicateAccountException(
        field: envelope.field,
        message: envelope.message.isEmpty
            ? 'Account already exists'
            : envelope.message,
      ),
      429 => const NetworkUnavailableException(
        'Too many authentication requests (HTTP 429)',
      ),
      _ => NetworkUnavailableException(
        'Backend authentication request failed (HTTP $statusCode)',
      ),
    };
  }

  /// Maps HTTP error status codes on authenticated `/api/v1/auth/*` endpoints
  /// such as `POST /api/v1/auth/logout` (`UC-014`).
  static AuthSyncException mapAuthenticatedAuthError({
    required int statusCode,
    required String body,
  }) {
    final envelope = ApiErrorEnvelope.parse(statusCode: statusCode, body: body);

    return switch (statusCode) {
      401 => SessionExpiredException(
        envelope.message.isEmpty ? 'Session expired' : envelope.message,
      ),
      429 => const NetworkUnavailableException(
        'Too many authentication requests (HTTP 429)',
      ),
      _ => NetworkUnavailableException(
        'Backend authentication request failed (HTTP $statusCode)',
      ),
    };
  }
}

/// Shared HTTP error status mapper for endpoints that report `401`, `400`/`422`,
/// optional `429`, and generic transport/server failures as [AuthSyncException]s.
abstract final class AuthSyncErrorMapper {
  static AuthSyncException mapError({
    required int statusCode,
    required String body,
    required String requestLabel,
    String? rateLimitMessage,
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
      429 when rateLimitMessage != null => NetworkUnavailableException(
        rateLimitMessage,
      ),
      _ => NetworkUnavailableException(
        'Backend $requestLabel request failed (HTTP $statusCode)',
      ),
    };
  }
}
