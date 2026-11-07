import 'package:dio/dio.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;

  factory ApiException.fromDio(DioException e) {
    final res = e.response;
    final body = res?.data;

    if (res != null && body is Map) {
      final errors = <String, List<String>>{};
      final raw = body['errors'];
      if (raw is Map) {
        raw.forEach((key, value) {
          if (value is List) {
            errors[key.toString()] = value.map((x) => x.toString()).toList();
          }
        });
      }
      return ApiException(
        body['message']?.toString() ?? 'Terjadi kesalahan pada server.',
        statusCode: res.statusCode,
        fieldErrors: errors,
      );
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException('Server terlalu lama merespons. Periksa koneksi lalu coba lagi.');
      case DioExceptionType.connectionError:
        return ApiException(
          'Tidak dapat terhubung ke server. Pastikan server berjalan dan koneksi internet aktif.',
        );
      default:
        return ApiException(
          res != null
              ? 'Terjadi kesalahan pada server (kode ${res.statusCode}).'
              : 'Terjadi kesalahan jaringan. Silakan coba lagi.',
          statusCode: res?.statusCode,
        );
    }
  }

  /// Pesan utama, atau rincian per kolom jika ada (untuk error validasi 422).
  String get fullMessage {
    if (fieldErrors.isEmpty) return message;
    return fieldErrors.values.expand((l) => l).join('\n');
  }

  @override
  String toString() => message;
}