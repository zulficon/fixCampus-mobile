import 'package:dio/dio.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/services/listings_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/final_api_checks.dart';
import 'support/listings_fakes.dart';

ApiClient roleClient(
  KullaniciRolu role,
  List<String> filters, {
  bool wrongState = false,
}) {
  final client = ApiClient(
    baseUrl: 'https://example.invalid',
    tokenProvider: () => 'test',
  );
  addTearDown(() => client.dio.close(force: true));
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (request, handler) {
        expect(request.method, 'GET');
        expect(request.headers['Authorization'], 'Bearer test');
        final profile = request.path == '/api/profil';
        if (!profile) {
          expect(request.path, '/api/yonetim/sikayetler');
          filters.add(request.queryParameters['durum'] as String);
        }
        handler.resolve(
          Response<Object>(
            requestOptions: request,
            statusCode: 200,
            data: profile
                ? {
                    'id': ownerId,
                    'adSoyad': 'Test',
                    'rol': role.apiValue,
                    'olusturulmaTarihi': '2026-12-01T10:00:00Z',
                  }
                : [
                    {
                      'id': 'complaint',
                      'ilanId': listingId,
                      'ilanBaslik': 'İlan',
                      'ilanTur': 'Sosyal',
                      'ilanDurum': 'Aktif',
                      'ilanSahibi': 'Öğrenci',
                      'bildirenAdSoyad': 'Test',
                      'neden': 'Hatalı bilgi',
                      'durum': wrongState ? 'Incelendi' : filters.last,
                      'olusturulmaTarihi': '2026-12-02T10:00:00Z',
                    },
                  ],
          ),
        );
      },
    ),
  );
  return client;
}

class _MismatchedDetails extends FakeListingsService {
  @override
  Future<Ilan> getListing(String id) async =>
      (await super.getListing(id)).copyWith(baslik: 'Farklı başlık');
}

class _RepeatedPage extends FakeListingsService {
  @override
  Future<ListingPage> searchListings(ListingQuery query) async {
    final page = await super.searchListings(query);
    if (query.page == 1) return page;
    return ListingPage(
      items: [items.first],
      totalCount: page.totalCount,
      page: page.page,
      pageSize: page.pageSize,
      totalPages: page.totalPages,
    );
  }
}

void main() {
  test('Eski API sürümünde eksik yöntemleri birlikte bildirir', () {
    final paths = {
      for (final entry in mobileOperations.entries)
        entry.key: {
          for (final method in entry.value) method: <String, dynamic>{},
        },
    };
    paths.remove('/api/sikayetler');
    paths['/api/ilanlar/{id}/fotograf']!.remove('delete');
    expect(
      () => checkOperations({'paths': paths}),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'eksik uçlar',
          allOf(
            contains('POST /api/sikayetler'),
            contains('DELETE /api/ilanlar/{id}/fotograf'),
          ),
        ),
      ),
    );
  });

  test('Yönetici iki şikâyet durumunu mobil servis üzerinden okur', () async {
    final filters = <String>[];
    final client = roleClient(KullaniciRolu.yonetici, filters);
    await checkRole(client, KullaniciRolu.yonetici);
    expect(filters, ['Bekliyor', 'Incelendi']);
  });

  test('Yanlış durumdaki şikâyet kabul edilmez', () async {
    final client = roleClient(KullaniciRolu.yonetici, [], wrongState: true);
    await expectLater(
      checkRole(client, KullaniciRolu.yonetici),
      throwsStateError,
    );
  });

  test('Öğrencinin yönetim listesini okuyabilmesi hatadır', () async {
    final client = roleClient(KullaniciRolu.ogrenci, []);
    await expectLater(
      checkRole(client, KullaniciRolu.ogrenci),
      throwsStateError,
    );
  });

  test('Yanlış role ait oturumla yönetim sorgusu yapılmaz', () async {
    final filters = <String>[];
    final client = roleClient(KullaniciRolu.ogrenci, filters);
    await expectLater(
      checkRole(client, KullaniciRolu.yonetici),
      throwsStateError,
    );
    expect(filters, isEmpty);
  });

  test('Geçmiş buluşma yalnızca kişisel listede bulunabilir', () async {
    final service = FakeListingsService();
    final item = service.items.single;
    service.personalItems = [
      item,
      item.copyWith(id: 'old', bulusmaTarihi: DateTime.utc(2020)),
    ];
    final result = await checkListings(service, ownerId);
    expect(result.personal, 2);
    expect(result.listings, 1);
  });

  test('Başkasının ilanı kişisel listede bulunamaz', () async {
    final service = FakeListingsService();
    service.personalItems = [service.items.single.copyWith(sahipId: 'other')];
    await expectLater(checkListings(service, ownerId), throwsStateError);
  });

  test('Genel akıştaki kendi ilanı kişisel listeden eksilemez', () async {
    final service = FakeListingsService()..personalItems = [];
    await expectLater(checkListings(service, ownerId), throwsStateError);
  });

  test('İlan ayrıntısının listeyle çelişmesi hatadır', () async {
    await expectLater(
      checkListings(_MismatchedDetails(), ownerId),
      throwsStateError,
    );
  });

  test('İkinci sayfada ilk kaydın tekrarlanması hatadır', () async {
    final service = _RepeatedPage();
    service.items = List.generate(
      13,
      (i) => service.items.first.copyWith(id: 'item-$i'),
    );
    await expectLater(checkListings(service, ownerId), throwsStateError);
  });

  test('Genel akışta eksik olan aktif kişisel ilan bildirilir', () async {
    final service = FakeListingsService();
    service.personalItems = [
      service.items.single,
      service.items.single.copyWith(id: 'missing'),
    ];
    await expectLater(checkListings(service, ownerId), throwsStateError);
  });

  test('Gizli ilan genel akışta kabul edilmez', () async {
    final service = FakeListingsService();
    service.items = [service.items.single.copyWith(durum: IlanDurumu.gizli)];
    await expectLater(checkListings(service, ownerId), throwsStateError);
  });

  test('Kategori türü ilanla uyuşmalı', () async {
    final service = FakeListingsService();
    service.items = [
      service.items.single.copyWith(kategoriId: 'lost-category'),
    ];
    await expectLater(checkListings(service, ownerId), throwsStateError);
  });
}
