import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_exception.dart';
import 'config.dart';

class TokenStorage {
  static const _key = 'auth_token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<String?> read() => _storage.read(key: _key);
  Future<void> save(String token) => _storage.write(key: _key, value: token);
  Future<void> clear() => _storage.delete(key: _key);
}

class ApiClient {
  ApiClient(this._tokens)
      : dio = Dio(
          BaseOptions(
            baseUrl: AppConfig.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 60),
            headers: {'Accept': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokens.read();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (e, handler) {
          final isAuthCall = e.requestOptions.path.contains('/auth/login') ||
              e.requestOptions.path.contains('/auth/register');
          if (e.response?.statusCode == 401 && !isAuthCall) {
            onUnauthorized?.call();
          }
          handler.next(e);
        },
      ),
    );
  }

  final Dio dio;
  final TokenStorage _tokens;

  /// Dipanggil ketika server menolak token (sesi berakhir).
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> request(String method, String path, {Object? data}) async {
    try {
      final res = await dio.request<Map<String, dynamic>>(
        path,
        data: data,
        options: Options(method: method),
      );
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, dynamic>> upload(
    String path,
    FormData form, {
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final res = await dio.post<Map<String, dynamic>>(
        path,
        data: form,
        onSendProgress: onSendProgress,
        options: Options(
          sendTimeout: const Duration(minutes: 2),
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
      return res.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}