import 'package:dio/dio.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/models/model_enums.dart';
import 'package:fixcampus_mobile/services/admin_service.dart';
import 'package:fixcampus_mobile/services/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

import 'listings_service_test.dart' show ListingsAdapter;

void main() {
  late ListingsAdapter adapter;
  late ApiAdminService service;

  setUp(() {
    adapter = ListingsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = adapter;
    service = ApiAdminService(
      ApiClient(dio: dio, tokenProvider: () => 'admin-token'),
    );
    addTearDown(dio.close);
  });

  test('Tüm yönetim istekleri followRedirects: false kullanır', () async {
    adapter
      ..status = 200
      ..body = <Object>[];
    await service.getComplaints();

    adapter
      ..status = 201
      ..body = {'id': 'cat-1', 'ad': 'Spor', 'tur': 'Sosyal'};
    await service.createCategory('Spor', IlanTuru.sosyal);

    adapter
      ..status = 200
      ..body = {'id': 'cat-1', 'ad': 'Spor', 'tur': 'Sosyal'};
    await service.updateCategory('cat-1', 'Spor', IlanTuru.sosyal);

    adapter
      ..status = 204
      ..body = null;
    await service.deleteCategory('cat-1');

    expect(adapter.requests, hasLength(4));
    for (final request in adapter.requests) {
      expect(request.followRedirects, isFalse);
      expect(request.headers['Authorization'], 'Bearer admin-token');
    }
  });

  test('400 ValidationProblemDetails alan hatalarını ayrıştırır', () async {
    adapter
      ..status = 400
      ..body = {
        'title': 'One or more validation errors occurred.',
        'status': 400,
        'errors': {
          'Ad': ['Kategori adı 2–80 karakter olmalıdır.'],
        },
      };

    await expectLater(
      service.createCategory('A', IlanTuru.sosyal),
      throwsA(
        isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailure.http)
            .having((e) => e.statusCode, 'statusCode', 400)
            .having(
              (e) => e.message,
              'message',
              contains('Kategori adı 2–80 karakter olmalıdır.'),
            ),
      ),
    );
  });

  test('Zaman aşımı ve bağlantı hataları doğru ApiFailure türüne ayrılır', () async {
    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      adapter.failure = type;
      await expectLater(
        service.getComplaints(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiFailure.timeout)
              .having((e) => e.message, 'message', contains('zamanında')),
        ),
      );
    }

    adapter.failure = DioExceptionType.connectionError;
    await expectLater(
      service.getComplaints(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiFailure.connection,
        ),
      ),
    );
  });

  test('Bozuk JSON yanıtı invalidResponse hatası üretir', () async {
    adapter
      ..status = 200
      ..raw = '<html>login</html>';

    await expectLater(
      service.getComplaints(),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiFailure.invalidResponse,
        ),
      ),
    );
  });
}
