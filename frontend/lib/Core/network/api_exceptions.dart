import 'package:dio/dio.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:flutter/foundation.dart';

class ApiExceptions {
  static ApiError handleError(DioException error) {
    final status = error.response?.statusCode;
    final body = error.response?.data;
    if (kDebugMode) {
      debugPrint(
        'API error ${error.requestOptions.method} '
        '${error.requestOptions.uri} status=$status response=$body',
      );
    }
    if (body is Map && body['error'] is Map) {
      final envelope = Map<String, dynamic>.from(body['error'] as Map);
      return ApiError(
        message: envelope['message']?.toString() ?? 'Request failed',
        statusCode: status,
        code: envelope['code']?.toString(),
        details: envelope['details'] is List
            ? List<dynamic>.from(envelope['details'] as List)
            : const [],
      );
    }
    if (body is Map && body['message'] != null) {
      return ApiError(message: body['message'].toString(), statusCode: status);
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
        return ApiError(
          message: 'Connection timeout. Check your internet.',
          networkError: true,
        );
      case DioExceptionType.receiveTimeout:
        return ApiError(
          message: 'The server took too long to respond.',
          networkError: true,
        );
      case DioExceptionType.connectionError:
        return ApiError(
          message: 'Could not connect to FitGuard.',
          networkError: true,
        );
      default:
        return ApiError(
          message: status == 401
              ? 'Your session expired. Please sign in again.'
              : 'Request failed (${status ?? 'network'}).',
          statusCode: status,
        );
    }
  }
}
