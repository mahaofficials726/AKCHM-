import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dmst_core/dmst_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiException.fromResponse', () {
    test('parses the backend error envelope with field details', () {
      final ApiException e = ApiException.fromResponse(422, <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'VALIDATION_FAILED',
          'message': 'Please correct the highlighted fields.',
          'details': <String, dynamic>{
            'fields': <String, dynamic>{'email': 'Enter a valid email.', 'address.line1': 'Required'},
          },
        },
      });
      expect(e.kind, ApiErrorKind.http);
      expect(e.statusCode, 422);
      expect(e.code, 'VALIDATION_FAILED');
      expect(e.message, 'Please correct the highlighted fields.');
      expect(e.isValidation, isTrue);
      expect(e.fieldErrors, <String, String>{'email': 'Enter a valid email.', 'address.line1': 'Required'});
      expect(e.fieldError('email'), 'Enter a valid email.');
      expect(e.fieldError('nope'), isNull);
    });

    test('envelope without details has no field errors', () {
      final ApiException e = ApiException.fromResponse(401, <String, dynamic>{
        'error': <String, dynamic>{'code': 'INVALID_CREDENTIALS', 'message': 'The email or password is incorrect.'},
      });
      expect(e.code, 'INVALID_CREDENTIALS');
      expect(e.isUnauthorized, isTrue);
      expect(e.fieldErrors, isEmpty);
      expect(e.isValidation, isFalse);
    });

    test('decodes JSON strings and raw bytes (download errors)', () {
      final String json = jsonEncode(<String, dynamic>{
        'error': <String, dynamic>{'code': 'FORBIDDEN', 'message': 'You may not export contact details.'},
      });
      expect(ApiException.fromResponse(403, json).message, 'You may not export contact details.');
      final ApiException fromBytes = ApiException.fromResponse(403, utf8.encode(json));
      expect(fromBytes.code, 'FORBIDDEN');
      expect(fromBytes.isForbidden, isTrue);
    });

    test('falls back by status when the body is not an envelope', () {
      expect(ApiException.fromResponse(404, '<html>').code, 'NOT_FOUND');
      expect(ApiException.fromResponse(500, null).code, 'INTERNAL');
      expect(ApiException.fromResponse(429, '').code, 'RATE_LIMITED');
      expect(ApiException.fromResponse(409, null).isConflict, isTrue);
    });

    test('accepts plain Fastify errors', () {
      final ApiException e = ApiException.fromResponse(
        413,
        <String, dynamic>{'statusCode': 413, 'code': 'FST_REQ_FILE_TOO_LARGE', 'message': 'request file too large'},
      );
      expect(e.code, 'FST_REQ_FILE_TOO_LARGE');
      expect(e.message, 'request file too large');
    });
  });

  group('ApiException.from', () {
    final RequestOptions ro = RequestOptions(path: '/x');

    test('timeouts', () {
      for (final DioExceptionType t in <DioExceptionType>[
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        final ApiException e = ApiException.from(DioException(requestOptions: ro, type: t));
        expect(e.kind, ApiErrorKind.timeout);
        expect(e.code, 'TIMEOUT');
        expect(e.isConnectivity, isTrue);
      }
    });

    test('network errors', () {
      final ApiException a =
          ApiException.from(DioException(requestOptions: ro, type: DioExceptionType.connectionError));
      final ApiException b = ApiException.from(DioException(requestOptions: ro));
      expect(a.kind, ApiErrorKind.network);
      expect(b.kind, ApiErrorKind.network);
      expect(a.message, contains('Could not reach the server'));
    });

    test('cancel, bad response and passthrough', () {
      expect(
        ApiException.from(DioException(requestOptions: ro, type: DioExceptionType.cancel)).kind,
        ApiErrorKind.cancelled,
      );
      final ApiException bad = ApiException.from(DioException(
        requestOptions: ro,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: ro,
          statusCode: 409,
          data: <String, dynamic>{
            'error': <String, dynamic>{'code': 'CONFLICT', 'message': 'Already exists.'},
          },
        ),
      ));
      expect(bad.code, 'CONFLICT');
      const ApiException same = ApiException.network();
      expect(identical(ApiException.from(same), same), isTrue);
      expect(ApiException.from(const FormatException('x')).kind, ApiErrorKind.unknown);
    });
  });
}
