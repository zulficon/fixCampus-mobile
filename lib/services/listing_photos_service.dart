import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import 'api_exception.dart';
import 'listing_photo_selection.dart';

/// İlan fotoğrafı işlemlerini mevcut oturumla Web API üzerinden yapar.
class ListingPhotosService {
  ListingPhotosService(this.api);

  final ApiClient api;

  Future<String> upload(String id, ListingPhoto photo) async {
    final extension = switch (photo.contentType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    try {
      final response = await api.dio.post<Object>(
        _path(id),
        data: FormData.fromMap({
          'dosya': MultipartFile.fromBytes(
            photo.bytes,
            filename: 'ilan.$extension',
            contentType: DioMediaType.parse(photo.contentType),
          ),
        }),
        options: Options(contentType: Headers.multipartFormDataContentType),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = response.data;
        final url = body is Map ? body['fotografUrl'] : null;
        return url is String && url.trim().isNotEmpty ? url.trim() : _path(id);
      }
      throw const ApiException(
        ApiFailure.invalidResponse,
        'Fotoğraf yüklemesi doğrulanamadı. Tekrar deneyin.',
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Future<Uint8List?> download(String id) async {
    try {
      final response = await api.dio.get<List<int>>(
        _path(id),
        options: Options(
          responseType: ResponseType.bytes,
          headers: {Headers.acceptHeader: 'image/*'},
          followRedirects: false,
        ),
      );
      final bytes = response.data;
      if (response.statusCode == 200 &&
          bytes != null &&
          bytes.isNotEmpty &&
          bytes.length <= ListingPhoto.maxBytes) {
        return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      }
      throw const ApiException(
        ApiFailure.invalidResponse,
        'Fotoğraf açılamadı.',
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      throw _failure(error);
    }
  }

  Future<void> delete(String id) async {
    try {
      final response = await api.dio.delete<Object>(_path(id));
      if (response.statusCode == 204) return;
      throw const ApiException(
        ApiFailure.invalidResponse,
        'Fotoğrafın kaldırıldığı doğrulanamadı.',
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  String _path(String id) =>
      '${ApiEndpoints.listings}/${Uri.encodeComponent(id)}/fotograf';

  ApiException _failure(DioException error) {
    final status = error.response?.statusCode;
    if (status == null) {
      final timeout =
          error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout;
      return timeout
          ? const ApiException(
              ApiFailure.timeout,
              'Fotoğraf isteği zaman aşımına uğradı.',
            )
          : const ApiException(
              ApiFailure.connection,
              'Fotoğraf servisine bağlanılamadı.',
            );
    }
    final message = switch (status) {
      400 || 415 => 'Geçerli bir JPG, PNG veya WebP fotoğraf seçin.',
      401 => 'Oturumunuzun süresi doldu. Yeniden giriş yapın.',
      403 => 'Bu fotoğraf işlemi için yetkiniz yok.',
      404 => 'İlan bulunamadı veya artık erişilemiyor.',
      409 => 'Bu ilanda zaten bir fotoğraf var.',
      413 => 'Fotoğraf en fazla 5 MB olabilir.',
      _ => 'Fotoğraf işlemi tamamlanamadı. Tekrar deneyin.',
    };
    return ApiException(ApiFailure.http, message, statusCode: status);
  }
}
