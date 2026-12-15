import 'package:dio/dio.dart';

import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import '../models/kategori.dart';
import '../models/model_enums.dart';
import 'api_exception.dart';

class AdminComplaint {
  const AdminComplaint({
    required this.id,
    required this.ilanId,
    required this.ilanBaslik,
    required this.ilanTur,
    required this.ilanDurum,
    required this.ilanSahibi,
    required this.bildirenAdSoyad,
    required this.neden,
    required this.durum,
    required this.olusturulmaTarihi,
  });

  final String id;
  final String ilanId;
  final String ilanBaslik;
  final IlanTuru ilanTur;
  final IlanDurumu ilanDurum;
  final String ilanSahibi;
  final String bildirenAdSoyad;
  final String neden;
  final SikayetDurumu durum;
  final DateTime olusturulmaTarihi;

  factory AdminComplaint.fromJson(Map<String, dynamic> json) => AdminComplaint(
    id: _string(json, 'id'),
    ilanId: _string(json, 'ilanId'),
    ilanBaslik: _string(json, 'ilanBaslik'),
    ilanTur: IlanTuru.fromJson(_string(json, 'ilanTur')),
    ilanDurum: IlanDurumu.fromJson(_string(json, 'ilanDurum')),
    ilanSahibi: _string(json, 'ilanSahibi'),
    bildirenAdSoyad: _string(json, 'bildirenAdSoyad'),
    neden: _string(json, 'neden'),
    durum: SikayetDurumu.fromJson(_string(json, 'durum')),
    olusturulmaTarihi: _date(json, 'olusturulmaTarihi'),
  );
}

abstract interface class AdminService {
  Future<List<AdminComplaint>> getComplaints({
    SikayetDurumu durum = SikayetDurumu.bekliyor,
  });

  Future<AdminComplaint> reviewComplaint(String id, {required bool hideListing});

  Future<Kategori> createCategory(String name, IlanTuru type);

  Future<Kategori> updateCategory(String id, String name, IlanTuru type);

  Future<void> deleteCategory(String id);
}

/// Yönetim uçları aynı ApiClient'ı kullanır; Bearer belirteci her istekte günceldir.
class ApiAdminService implements AdminService {
  ApiAdminService(this.api);

  final ApiClient api;
  static const _adminPath = '/api/yonetim';

  @override
  Future<List<AdminComplaint>> getComplaints({
    SikayetDurumu durum = SikayetDurumu.bekliyor,
  }) => _request(
    () => api.dio.get<Object>(
      '$_adminPath/sikayetler',
      queryParameters: {'durum': durum.apiValue},
      options: Options(followRedirects: false),
    ),
    (data) => _list(data, AdminComplaint.fromJson),
    expectedStatus: 200,
  );

  @override
  Future<AdminComplaint> reviewComplaint(
    String id, {
    required bool hideListing,
  }) => _request(
    () => api.dio.put<Object>(
      '$_adminPath/sikayetler/${Uri.encodeComponent(id)}',
      data: {'gizle': hideListing},
      options: Options(followRedirects: false),
    ),
    (data) => AdminComplaint.fromJson(_object(data)),
    expectedStatus: 200,
  );

  @override
  Future<Kategori> createCategory(String name, IlanTuru type) => _request(
    () => api.dio.post<Object>(
      ApiEndpoints.categories,
      data: {'ad': name.trim(), 'tur': type.apiValue},
      options: Options(followRedirects: false),
    ),
    (data) => Kategori.fromJson(_object(data)),
    expectedStatus: 201,
  );

  @override
  Future<Kategori> updateCategory(String id, String name, IlanTuru type) =>
      _request(
        () => api.dio.put<Object>(
          '${ApiEndpoints.categories}/${Uri.encodeComponent(id)}',
          data: {'ad': name.trim(), 'tur': type.apiValue},
          options: Options(followRedirects: false),
        ),
        (data) => Kategori.fromJson(_object(data)),
        expectedStatus: 200,
      );

  @override
  Future<void> deleteCategory(String id) => _request<void>(
    () => api.dio.delete<Object>(
      '${ApiEndpoints.categories}/${Uri.encodeComponent(id)}',
      options: Options(followRedirects: false),
    ),
    (_) {},
    expectedStatus: 204,
  );

  Future<T> _request<T>(
    Future<Response<Object>> Function() send,
    T Function(Object?) decode, {
    required int expectedStatus,
  }) async {
    try {
      final response = await send();
      if (response.statusCode != expectedStatus) {
        throw const FormatException('Beklenmeyen HTTP yanıtı.');
      }
      return decode(response.data);
    } on FormatException {
      throw const ApiException(
        ApiFailure.invalidResponse,
        'Yönetim servisi beklenmeyen bir yanıt verdi.',
      );
    } on DioException catch (error) {
      if (error.error is FormatException) {
        throw const ApiException(
          ApiFailure.invalidResponse,
          'Yönetim servisi geçerli JSON yanıtı vermedi.',
        );
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw const ApiException(
          ApiFailure.timeout,
          'Yönetim servisi zamanında yanıt vermedi. Tekrar deneyin.',
        );
      }
      final status = error.response?.statusCode;
      if (status == null) {
        throw const ApiException(
          ApiFailure.connection,
          'API’ye bağlanılamadı. Bağlantıyı kontrol edip tekrar deneyin.',
        );
      }
      final payload = error.response?.data;
      final detail = payload is Map ? payload['message'] : null;
      final validationMessage = _validationMessage(payload);
      final message = switch (status) {
        400 =>
          validationMessage ??
              (detail is String ? detail : 'Gönderilen bilgileri kontrol edin.'),
        401 => 'Oturum geçersiz veya süresi dolmuş. Yeniden giriş yapın.',
        403 => 'Yönetici yetkisi gerekli.',
        404 => 'İstenen kayıt bulunamadı.',
        409 => detail is String ? detail : 'Kayıt başka bir işlemle çakışıyor.',
        _ => 'Yönetim servisi şu anda kullanılamıyor. Tekrar deneyin.',
      };
      throw ApiException(ApiFailure.http, message, statusCode: status);
    }
  }
}

String? _validationMessage(Object? payload) {
  if (payload is! Map || payload['errors'] is! Map) return null;
  final messages = <String>{};
  for (final value in (payload['errors'] as Map).values) {
    if (value is List) {
      for (final item in value) {
        if (item is String && item.trim().isNotEmpty) {
          messages.add(item.trim());
        }
      }
    }
  }
  return messages.isEmpty ? null : messages.join('\n');
}

List<T> _list<T>(Object? data, T Function(Map<String, dynamic>) decode) {
  if (data is! List) throw const FormatException('JSON listesi bekleniyor.');
  return List.unmodifiable(data.map((item) => decode(_object(item))));
}

Map<String, dynamic> _object(Object? data) {
  if (data is! Map<String, dynamic>) {
    throw const FormatException('JSON nesnesi bekleniyor.');
  }
  return data;
}

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) throw FormatException('$key metin olmalıdır.');
  return value;
}

DateTime _date(Map<String, dynamic> json, String key) {
  final value = DateTime.tryParse(_string(json, key));
  if (value == null) throw FormatException('$key geçerli bir tarih olmalıdır.');
  return value.toUtc();
}
