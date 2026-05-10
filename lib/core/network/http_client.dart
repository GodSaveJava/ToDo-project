import 'package:dio/dio.dart';

import 'exceptions.dart';
import 'network_config.dart';

class HttpClient {
  HttpClient._(this._dio);

  final Dio _dio;

  factory HttpClient.create({NetworkConfig? config}) {
    final c = config ?? NetworkConfig.fromEnv();
    final dio = Dio(
      BaseOptions(
        baseUrl: c.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 30),
        responseType: ResponseType.json,
        contentType: 'application/json',
        headers: const {
          'User-Agent': 'Dart/3.0 (dart:io)',
          'Accept': 'application/json',
        },
      ),
    );
    return HttpClient._(dio);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        path,
        data: body,
        queryParameters: queryParameters,
        options: headers != null ? Options(headers: headers) : null,
      );
      return res.data ?? const <String, dynamic>{};
    } on DioException catch (e) {
      throw _mapDioException(e);
    } catch (e) {
      throw NetworkException('网络请求失败', cause: e);
    }
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: queryParameters,
        options: headers != null ? Options(headers: headers) : null,
      );
      return res.data ?? const <String, dynamic>{};
    } on DioException catch (e) {
      throw _mapDioException(e);
    } catch (e) {
      throw NetworkException('网络请求失败', cause: e);
    }
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    required Map<String, dynamic> body,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        path,
        data: body,
        queryParameters: queryParameters,
        options: headers != null ? Options(headers: headers) : null,
      );
      return res.data ?? const <String, dynamic>{};
    } on DioException catch (e) {
      throw _mapDioException(e);
    } catch (e) {
      throw NetworkException('网络请求失败', cause: e);
    }
  }

  AppException _mapDioException(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return TimeoutException('网络有点慢，我们等一下再试～', cause: e);
    }

    final status = e.response?.statusCode;
    if (status != null) {
      if (status == 401 || status == 403) {
        return ApiException(
          '鉴权失败：请检查登录状态或凭证（如 API Key）',
          statusCode: status,
          cause: e,
        );
      }
      if (status >= 500) {
        return ApiException(
          '服务端有点累，我们稍后再试～',
          statusCode: status,
          cause: e,
        );
      }
      return ApiException('请求失败', statusCode: status, cause: e);
    }

    return NetworkException('网络出错了（可能断网或被拦截）', cause: e);
  }
}
