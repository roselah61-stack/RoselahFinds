import 'package:dio/dio.dart';

import '../../config/env.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Thin wrapper over Dio: adds the bearer token, unwraps errors into [ApiException]
/// and tells the session when the server says the token is no longer valid.
class ApiClient {
  ApiClient({required TokenStorage tokens, Dio? dio, this.onUnauthorized})
      : _tokens = tokens,
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: Env.apiBaseUrl,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: {'Accept': 'application/json'},
            )) {
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) async {
      final token = await _tokens.read();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
      handler.next(options);
    }));
  }

  final Dio _dio;
  final TokenStorage _tokens;
  void Function()? onUnauthorized;

  Dio get dio => _dio;

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _send(() => _dio.get(path, queryParameters: _clean(query)));
  Future<dynamic> post(String path, {Object? data}) => _send(() => _dio.post(path, data: data));
  Future<dynamic> patch(String path, {Object? data}) => _send(() => _dio.patch(path, data: data));
  Future<dynamic> delete(String path, {Object? data}) => _send(() => _dio.delete(path, data: data));

  Future<dynamic> _send(Future<Response> Function() call) async {
    try {
      final res = await call();
      return res.data;
    } on DioException catch (e) {
      final err = ApiException.fromDio(e);
      if (err.isUnauthorized) onUnauthorized?.call();
      throw err;
    }
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    return Map.fromEntries(q.entries.where((e) => e.value != null && e.value != ''));
  }
}
