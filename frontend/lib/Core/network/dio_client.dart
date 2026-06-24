import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:flutter/foundation.dart';

class DioClient {
  DioClient._internal() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await PrefHelper.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          if (kDebugMode) debugPrint('API ${options.method} ${options.uri}');
          handler.next(options);
        },
        onError: _handleError,
      ),
    );
  }

  static final DioClient instance = DioClient._internal();
  factory DioClient() => instance;
  static VoidCallback? onSessionExpired;

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiEndpoints.baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      headers: const {'Accept': 'application/json'},
    ),
  );
  Future<Map<String, String>>? _refreshing;
  Dio get dio => _dio;

  Future<void> _handleError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    final request = error.requestOptions;
    if (error.response?.statusCode != 401 ||
        request.extra['authRetried'] == true ||
        request.path.contains(ApiEndpoints.refresh)) {
      handler.next(error);
      return;
    }
    try {
      final tokens = await (_refreshing ??= _refreshTokens());
      request.extra['authRetried'] = true;
      request.headers['Authorization'] = 'Bearer ${tokens['accessToken']}';
      handler.resolve(await _dio.fetch<dynamic>(request));
    } catch (_) {
      await PrefHelper.clearAll();
      onSessionExpired?.call();
      handler.next(error);
    } finally {
      _refreshing = null;
    }
  }

  Future<Map<String, String>> _refreshTokens() async {
    final refreshToken = await PrefHelper.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      throw StateError('Missing refresh token');
    }
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.refresh,
      data: {'refreshToken': refreshToken},
      options: Options(extra: const {'authRetried': true}),
    );
    final data = response.data ?? const <String, dynamic>{};
    final access = data['accessToken']?.toString() ?? '';
    final rotatedRefresh = data['refreshToken']?.toString() ?? '';
    if (access.isEmpty || rotatedRefresh.isEmpty) {
      throw StateError('Invalid refresh response');
    }
    await PrefHelper.saveTokens(
      accessToken: access,
      refreshToken: rotatedRefresh,
    );
    return {'accessToken': access, 'refreshToken': rotatedRefresh};
  }
}
