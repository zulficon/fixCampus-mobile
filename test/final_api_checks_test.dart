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

Map<String, Map<String, Map<String, dynamic>>> _paths() => {
  for (final entry in mobileOperations.entries)
    entry.key: {for (final method in entry.value) method: <String, dynamic>{}},
};

ApiClient _anonymousClient(List<String> requests, {String? publicPath}) {
  final client = ApiClient(baseUrl: 'https://example.invalid');
  addTearDown(() => client.dio.close(force: true));
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (request, handler) {
        expect(request.method, 'GET');
        expect(request.headers.containsKey('Authorization'), isFalse);
        requests.add(request.path);
        final data = switch (request.path) {
          '/api/durum' => <String, dynamic>{
            'application': 'fixCampus',
            'status': 'ok',
            'stage': 'test',
            'checkedAtUtc': '2026-12-16T09:00:00Z',
          },
          '/openapi/v1.json' => <String, dynamic>{'paths': _paths()},
          _ => null,
        };
        handler.resolve(
          Response<Object>(
            requestOptions: request,
            data: data,
            statusCode: data != null || request.path == publicPath ? 200 : 401,
          ),
        );
      },
    ),
  );
  return client;
}

class _IgnoredFilter extends FakeListingsService {
  _IgnoredFilter(this.parameter);
  final String parameter;

  @override
  Future<ListingPage> searchListings(ListingQuery query) {
    if (!query.toQueryParameters().containsKey(parameter)) {
      return super.searchListings(query);
    }
    return super.searchListings(
      ListingQuery(tur: query.tur, page: query.page, pageSize: query.pageSize),
    );
  }
}

List<Ilan> _mixedListings() {
  final social = Ilan.fromJson(listingJson(title: 'İstanbul koşusu'));
  return [
    social,
    social.copyWith(id: 'closed', baslik: 'Satranç', durum: IlanDurumu.cozuldu),
    social.copyWith(
      id: 'lost',
      baslik: 'Defter',
      tur: IlanTuru.kayip,
      kategoriId: 'lost-category',
      clearBulusmaTarihi: true,
    ),
    social.copyWith(
      id: 'found',
      baslik: 'Çanta',
      tur: IlanTuru.buluntu,
      kategoriId: 'found-category',
      clearBulusmaTarihi: true,
    ),
  ];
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
  test('Canlı API adresinde uygulamaya özel değişken önceliklidir', () {
    expect(liveApiBaseUrl({}), 'http://127.0.0.1:5168');
    expect(
      liveApiBaseUrl({
        'API_BASE_URL': ' http://localhost:6050/ ',
        'FIXCAMPUS_API_URL': ' ',
      }),
      'http://localhost:6050',
    );
    expect(
      liveApiBaseUrl({
        'API_BASE_URL': 'http://localhost:6050',
        'FIXCAMPUS_API_URL': 'https://example.invalid/api-test/',
      }),
      'https://example.invalid/api-test',
    );
    expect(
      () => liveApiBaseUrl({'FIXCAMPUS_API_URL': 'geçersiz'}),
      throwsArgumentError,
    );
  });

  test('Mobil oturum işlemlerinin tamamı OpenAPI içinde POST olmalı', () {
    for (final action in ['giris', 'kayit', 'yenile', 'cikis']) {
      final paths = _paths();
      final path = '/api/auth/$action';
      paths.remove(path);
      expect(
        () => checkOperations({'paths': paths}),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'işlem',
            contains('POST $path'),
          ),
        ),
      );
    }
  });

  test(
    'Girişsiz kontrol durum ve sözleşmeyi okuyup altı korumalı yolu sınar',
    () async {
      final requests = <String>[];
      await checkAnonymous(_anonymousClient(requests));
      expect(
        requests,
        unorderedEquals([
          '/api/durum',
          '/openapi/v1.json',
          '/api/profil',
          '/api/kategoriler',
          '/api/ilanlar',
          '/api/ilanlar/benim',
          '/api/ilanlar/sayfali',
          '/api/yonetim/sikayetler',
        ]),
      );
    },
  );

  for (final path in ['/api/kategoriler', '/api/ilanlar/sayfali']) {
    test('Girişsiz $path isteğinin 200 dönmesi hatadır', () async {
      await expectLater(
        checkAnonymous(_anonymousClient([], publicPath: path)),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'yanıt',
            allOf(contains(path), contains('401')),
          ),
        ),
      );
    });
  }

  test(
    'Radar, kayıp-buluntu ve arama sorguları mobil parametreleri kullanır',
    () async {
      final service = FakeListingsService()..items = _mixedListings();
      await checkListings(service, ownerId);
      final params = service.queries.map((q) => q.toQueryParameters());
      expect(
        params.any((p) => p['aktifSosyal'] == true && p['tur'] == 'Sosyal'),
        isTrue,
      );
      expect(params.any((p) => p['kayipBuluntu'] == true), isTrue);
      expect(params.any((p) => p['q'] == 'İstanbul koşusu'), isTrue);
    },
  );

  for (final filter in ['aktifSosyal', 'kayipBuluntu', 'q']) {
    test('API $filter filtresini yok sayarsa kontrol başarısız olur', () async {
      final service = _IgnoredFilter(filter)..items = _mixedListings();
      await expectLater(checkListings(service, ownerId), throwsStateError);
    });
  }

  test('Eski API sürümünde eksik yöntemleri birlikte bildirir', () {
    final paths = _paths();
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
