import 'package:dio/dio.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/services/api_exception.dart';
import 'package:fixcampus_mobile/services/complaint_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'listings_service_test.dart' show ListingsAdapter;

void main() {
  late ListingsAdapter adapter;
  late ApiComplaintService service;

  setUp(() {
    adapter = ListingsAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = adapter;
    service = ApiComplaintService(
      ApiClient(dio: dio, tokenProvider: () => 'current-token'),
    );
    addTearDown(dio.close);
  });

  test(
    'Şikâyet güncel belirteç, ilan kimliği ve temizlenmiş nedenle gönderilir',
    () async {
      for (final status in [201, 204]) {
        adapter.status = status;
        await service.submit(
          listingId: 'ilan-id',
          reason: '  Yanıltıcı bilgi.  ',
        );
      }
      expect(adapter.requests, hasLength(2));
      for (final request in adapter.requests) {
        expect(request.method, 'POST');
        expect(request.path, '/api/sikayetler');
        expect(request.headers['Authorization'], 'Bearer current-token');
        expect(request.data, {
          'ilanId': 'ilan-id',
          'neden': 'Yanıltıcı bilgi.',
        });
        expect(request.followRedirects, isFalse);
      }
    },
  );

  test('Boş ve 1000 karakteri aşan neden ağ isteği oluşturmaz', () async {
    for (final reason in ['   ', 'a' * 1001]) {
      await expectLater(
        service.submit(listingId: 'ilan-id', reason: reason),
        throwsA(isA<ApiException>()),
      );
    }
    expect(adapter.requests, isEmpty);
  });

  test('Yetki, bulunamayan uç ve tekrar kayıt hataları tanınır', () async {
    for (final (status, message) in [
      (401, 'Yeniden giriş'),
      (403, 'yetkiniz yok'),
      (404, 'erişilemiyor'),
      (409, 'daha önce'),
      (503, 'Tekrar deneyin'),
    ]) {
      adapter.status = status;
      await expectLater(
        service.submit(listingId: 'ilan-id', reason: 'Neden'),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'HTTP', status)
              .having((error) => error.message, 'mesaj', contains(message)),
        ),
      );
    }
  });
}
