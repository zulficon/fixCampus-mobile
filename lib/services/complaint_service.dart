import 'package:dio/dio.dart';

import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import 'api_exception.dart';

const maxComplaintReasonLength = 1000;

String? validateComplaintReason(String? value) {
  final reason = value?.trim() ?? '';
  if (reason.isEmpty) return 'Şikâyet nedenini yazın.';
  if (reason.length > maxComplaintReasonLength) {
    return 'Şikâyet nedeni en fazla $maxComplaintReasonLength karakter olabilir.';
  }
  return null;
}

abstract interface class ComplaintService {
  Future<void> submit({required String listingId, required String reason});
}

class ApiComplaintService implements ComplaintService {
  ApiComplaintService(this.api);

  final ApiClient api;

  @override
  Future<void> submit({
    required String listingId,
    required String reason,
  }) async {
    final error = validateComplaintReason(reason);
    if (error != null) throw ApiException(ApiFailure.http, error);

    try {
      final response = await api.dio.post<Object>(
        ApiEndpoints.complaints,
        data: {'ilanId': listingId, 'neden': reason.trim()},
        options: Options(followRedirects: false),
      );
      if (response.statusCode != 201 && response.statusCode != 204) {
        throw const ApiException(
          ApiFailure.invalidResponse,
          'Şikâyet kaydı doğrulanamadı. Tekrar deneyin.',
        );
      }
    } on DioException catch (error) {
      if (const {
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      }.contains(error.type)) {
        throw const ApiException(
          ApiFailure.timeout,
          'İstek zaman aşımına uğradı. Tekrar deneyin.',
        );
      }
      final status = error.response?.statusCode;
      if (status == null) {
        throw const ApiException(
          ApiFailure.connection,
          'Şikâyet servisine bağlanılamadı. Bağlantınızı kontrol edin.',
        );
      }
      final message = switch (status) {
        400 => 'Şikâyet nedenini ve ilanı kontrol edin.',
        401 => 'Oturumunuzun süresi doldu. Yeniden giriş yapın.',
        403 => 'Bu ilanı şikâyet etme yetkiniz yok.',
        404 => 'İlana veya şikâyet servisine erişilemiyor.',
        409 => 'Bu ilan için daha önce bir şikâyet gönderdiniz.',
        _ => 'Şikâyet gönderilemedi. Tekrar deneyin.',
      };
      throw ApiException(ApiFailure.http, message, statusCode: status);
    }
  }
}
