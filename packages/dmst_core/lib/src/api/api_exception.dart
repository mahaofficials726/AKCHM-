import 'dart:convert';

import 'package:dio/dio.dart';

/// Why a request failed.
enum ApiErrorKind {
  /// The server answered with an error status and (usually) an error envelope.
  http,

  /// The server could not be reached (offline, DNS, CORS, connection refused).
  network,

  /// The request or response timed out.
  timeout,

  /// The request was cancelled by the caller.
  cancelled,

  /// Anything else (bad payload, programming error).
  unknown,
}

/// Typed error for every failed API call.
///
/// The backend error envelope is `{error: {code, message, details}}`; it is
/// parsed into [code], [message] and [details]. Validation failures
/// (`VALIDATION_FAILED`, HTTP 422) and some 400s carry
/// `details.fields = {fieldPath: message}`, exposed as [fieldErrors].
class ApiException implements Exception {
  /// Creates an exception.
  const ApiException({
    required this.kind,
    required this.code,
    required this.message,
    this.statusCode,
    this.details,
  });

  /// Network failure with a friendly message.
  const ApiException.network([
    this.message =
        'Could not reach the server. Check your internet connection and try again.',
  ])  : kind = ApiErrorKind.network,
        code = 'NETWORK_ERROR',
        statusCode = null,
        details = null;

  /// Timeout with a friendly message.
  const ApiException.timeout([
    this.message = 'The server took too long to respond. Please try again.',
  ])  : kind = ApiErrorKind.timeout,
        code = 'TIMEOUT',
        statusCode = null,
        details = null;

  /// Cancelled request.
  const ApiException.cancelled()
      : kind = ApiErrorKind.cancelled,
        code = 'CANCELLED',
        message = 'The request was cancelled.',
        statusCode = null,
        details = null;

  /// Unknown failure.
  const ApiException.unknown([
    this.message = 'Something went wrong. Please try again.',
  ])  : kind = ApiErrorKind.unknown,
        code = 'UNKNOWN',
        statusCode = null,
        details = null;

  /// Builds an exception from an HTTP error response body.
  ///
  /// [body] may be a decoded map, a JSON string or raw bytes (downloads).
  factory ApiException.fromResponse(int? statusCode, Object? body) {
    final Object? decoded = _decode(body);
    if (decoded is Map && decoded['error'] is Map) {
      final Map<dynamic, dynamic> e = decoded['error'] as Map<dynamic, dynamic>;
      return ApiException(
        kind: ApiErrorKind.http,
        statusCode: statusCode,
        code: (e['code'] ?? _defaultCode(statusCode)).toString(),
        message: (e['message'] ?? _defaultMessage(statusCode)).toString(),
        details: e['details'],
      );
    }
    // Fastify's own errors: {statusCode, error, message}.
    if (decoded is Map && decoded['message'] is String) {
      return ApiException(
        kind: ApiErrorKind.http,
        statusCode: statusCode,
        code: (decoded['code'] ?? _defaultCode(statusCode)).toString(),
        message: decoded['message'] as String,
      );
    }
    return ApiException(
      kind: ApiErrorKind.http,
      statusCode: statusCode,
      code: _defaultCode(statusCode),
      message: _defaultMessage(statusCode),
    );
  }

  /// Converts anything thrown by Dio (or anything else) to an [ApiException].
  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final DioExceptionType type = error.type;
      // Matches connection/send/receive (and any future) timeout types.
      if (type.name.endsWith('Timeout')) return const ApiException.timeout();
      if (type == DioExceptionType.cancel) return const ApiException.cancelled();
      if (error.response != null) {
        return ApiException.fromResponse(
          error.response?.statusCode,
          error.response?.data,
        );
      }
      if (error.error is ApiException) return error.error! as ApiException;
      // Browsers report offline / CORS / refused as an opaque XHR error.
      return const ApiException.network();
    }
    if (error is FormatException || error is TypeError) {
      return const ApiException.unknown(
        'The server sent a response this app could not read.',
      );
    }
    return const ApiException.unknown();
  }

  /// Failure category.
  final ApiErrorKind kind;

  /// Backend error code (`VALIDATION_FAILED`, `FORBIDDEN`, `NOT_FOUND`,
  /// `CONFLICT`, `INVALID_CREDENTIALS`, …) or a client code such as
  /// `NETWORK_ERROR` / `TIMEOUT`.
  final String code;

  /// Human-readable message, safe to show to the user.
  final String message;

  /// HTTP status, when the server answered.
  final int? statusCode;

  /// Raw `details` of the error envelope.
  final Object? details;

  /// Field-level messages (`details.fields`), keyed by the request field path
  /// (`email`, `address.line1`, `members.0.fullName`). Empty when none.
  Map<String, String> get fieldErrors {
    final Object? d = details;
    if (d is Map && d['fields'] is Map) {
      return (d['fields'] as Map<dynamic, dynamic>).map(
        (dynamic k, dynamic v) => MapEntry<String, String>('$k', '$v'),
      );
    }
    return const <String, String>{};
  }

  /// Message for one field, or null.
  String? fieldError(String field) => fieldErrors[field];

  /// 401.
  bool get isUnauthorized => statusCode == 401;

  /// 403.
  bool get isForbidden => statusCode == 403;

  /// 404.
  bool get isNotFound => statusCode == 404;

  /// 409.
  bool get isConflict => statusCode == 409;

  /// 422 or any error that carries field messages.
  bool get isValidation =>
      code == 'VALIDATION_FAILED' || fieldErrors.isNotEmpty;

  /// Offline or timeout: worth offering "Retry".
  bool get isConnectivity =>
      kind == ApiErrorKind.network || kind == ApiErrorKind.timeout;

  static Object? _decode(Object? body) {
    try {
      if (body is List<int>) {
        if (body.isEmpty) return null;
        return jsonDecode(utf8.decode(body, allowMalformed: true));
      }
      if (body is String) {
        if (body.trim().isEmpty) return null;
        return jsonDecode(body);
      }
    } on FormatException {
      return null;
    }
    return body;
  }

  static String _defaultCode(int? status) => switch (status) {
        400 => 'BAD_REQUEST',
        401 => 'UNAUTHORIZED',
        403 => 'FORBIDDEN',
        404 => 'NOT_FOUND',
        409 => 'CONFLICT',
        413 => 'TOO_LARGE',
        422 => 'VALIDATION_FAILED',
        429 => 'RATE_LIMITED',
        _ => status != null && status >= 500 ? 'INTERNAL' : 'HTTP_ERROR',
      };

  static String _defaultMessage(int? status) => switch (status) {
        400 => 'The request could not be processed.',
        401 => 'Please sign in to continue.',
        403 => 'You do not have permission to do this.',
        404 => 'The requested record was not found.',
        409 => 'This conflicts with an existing record.',
        413 => 'The file is too large.',
        422 => 'Please correct the highlighted fields.',
        429 => 'Too many attempts. Please wait a moment and try again.',
        _ => status != null && status >= 500
            ? 'Something went wrong on our side. Please try again.'
            : 'Something went wrong. Please try again.',
      };

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}
