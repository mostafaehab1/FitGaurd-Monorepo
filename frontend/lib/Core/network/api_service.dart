import 'package:dio/dio.dart';
import 'package:fit_guard_app/Core/network/api_exceptions.dart';
import 'package:fit_guard_app/Core/network/dio_client.dart';

class ApiService {
  final DioClient _client = DioClient.instance;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      return (await _client.dio.get(_path(path), queryParameters: query)).data;
    } on DioException catch (error) {
      return ApiExceptions.handleError(error);
    }
  }

  Future<dynamic> post(String path, dynamic body) async {
    try {
      return (await _client.dio.post(_path(path), data: body)).data;
    } on DioException catch (error) {
      return ApiExceptions.handleError(error);
    }
  }

  Future<dynamic> postMultipart(String path, FormData body) async {
    try {
      return (await _client.dio.post(
        _path(path),
        data: body,
        options: Options(contentType: 'multipart/form-data'),
      )).data;
    } on DioException catch (error) {
      return ApiExceptions.handleError(error);
    }
  }

  Future<dynamic> patch(String path, dynamic body) async {
    try {
      return (await _client.dio.patch(_path(path), data: body)).data;
    } on DioException catch (error) {
      return ApiExceptions.handleError(error);
    }
  }

  Future<dynamic> put(String path, dynamic body) async {
    try {
      return (await _client.dio.put(_path(path), data: body)).data;
    } on DioException catch (error) {
      return ApiExceptions.handleError(error);
    }
  }

  Future<dynamic> delete(String path, [dynamic body]) async {
    try {
      return (await _client.dio.delete(_path(path), data: body)).data;
    } on DioException catch (error) {
      return ApiExceptions.handleError(error);
    }
  }

  String _path(String value) =>
      value.startsWith('/') ? value.substring(1) : value;
}
