import 'package:dio/dio.dart';

import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import 'api_exception.dart';
import 'listing_photo_selection.dart';

/// İlan fotoğrafını mevcut oturumla Web API'ye yükler.
class ListingPhotosService {
  ListingPhotosService(this.api);

  final ApiClient api;

  Future<void> upload(String id, ListingPhoto photo) async {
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
      final body = response.data;
      final path = body is Map ? body['fotografUrl'] : null;
      if (response.statusCode == 201 && path is String && path.isNotEmpty) {
        return;
      }
      throw const ApiException(
        ApiFailure.invalidResponse,
        'Fotoğraf yüklemesi doğrulanamadı. Tekrar deneyin.',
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
