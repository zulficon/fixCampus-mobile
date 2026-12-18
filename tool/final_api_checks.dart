import 'package:dio/dio.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/security/listing_expiry_policy.dart';
import 'package:fixcampus_mobile/services/admin_service.dart';
import 'package:fixcampus_mobile/services/api_config.dart';
import 'package:fixcampus_mobile/services/api_exception.dart';
import 'package:fixcampus_mobile/services/api_responses.dart';
import 'package:fixcampus_mobile/services/listings_service.dart';
import 'package:fixcampus_mobile/utils/listing_search_filter.dart';
import 'package:flutter/foundation.dart' show mapEquals;

String liveApiBaseUrl(Map<String, String> environment) {
  for (final key in ['FIXCAMPUS_API_URL', 'API_BASE_URL']) {
    final address = environment[key]?.trim();
    if (address != null && address.isNotEmpty) {
      return ApiConfig(
        baseUrl: address,
      ).baseUri.toString().replaceFirst(RegExp(r'/+$'), '');
    }
  }
  return 'http://127.0.0.1:5168';
}

/// Yazma uçlarını yalnızca OpenAPI üzerinden denetler.
const mobileOperations = <String, Set<String>>{
  '/api/auth/giris': {'post'},
  '/api/auth/kayit': {'post'},
  '/api/auth/yenile': {'post'},
  '/api/auth/cikis': {'post'},
  '/api/profil': {'get', 'put'},
  '/api/kategoriler': {'get', 'post'},
  '/api/kategoriler/{id}': {'put', 'delete'},
  '/api/ilanlar': {'get', 'post'},
  '/api/ilanlar/benim': {'get'},
  '/api/ilanlar/sayfali': {'get'},
  '/api/ilanlar/{id}': {'get', 'put', 'delete'},
  '/api/ilanlar/{id}/fotograf': {'get', 'post', 'delete'},
  '/api/ilanlar/{id}/katilim': {'put', 'delete'},
  '/api/ilanlar/{id}/katilimcilar': {'get'},
  '/api/ilanlar/{id}/cozuldu': {'put'},
  '/api/ilanlar/{id}/aktif': {'put'},
  '/api/sikayetler': {'post'},
  '/api/yonetim/sikayetler': {'get'},
  '/api/yonetim/sikayetler/{id}': {'put'},
};

void checkOperations(Map<String, dynamic> document) {
  final paths = document['paths'];
  if (paths is! Map) throw StateError('OpenAPI yolları bulunamadı.');
  final missing = <String>[];
  for (final entry in mobileOperations.entries) {
    final path = paths[entry.key];
    for (final method in entry.value) {
      if (path is! Map || path[method] is! Map) {
        missing.add('${method.toUpperCase()} ${entry.key}');
      }
    }
  }
  if (missing.isNotEmpty) {
    throw StateError('Eksik API işlemleri: ${missing.join(', ')}');
  }
}

Future<void> checkAnonymous(ApiClient client) async {
  final dio = client.dio;
  final response = await dio.get<Map<String, dynamic>>('/api/durum');
  final status = ApiStatus.fromJson(response.data!);
  if (status.application != 'fixCampus' || status.status != 'ok') {
    throw StateError('fixCampus API hazır değil.');
  }
  final spec = await dio.get<Map<String, dynamic>>('/openapi/v1.json');
  checkOperations(spec.data!);
  for (final path in [
    '/api/profil',
    '/api/kategoriler',
    '/api/ilanlar',
    '/api/ilanlar/sayfali',
    '/api/ilanlar/benim',
    '/api/yonetim/sikayetler',
  ]) {
    final result = await dio.get<Object>(
      path,
      options: Options(validateStatus: (_) => true),
    );
    if (result.statusCode != 401) {
      throw StateError(
        'Girişsiz GET $path için 401 bekleniyordu. HTTP ${result.statusCode}',
      );
    }
  }
}

Future<Profil> checkRole(ApiClient client, KullaniciRolu expected) async {
  final response = await client.dio.get<Map<String, dynamic>>('/api/profil');
  final profile = Profil.fromJson(response.data!);
  if (profile.id.isEmpty || profile.rol != expected) {
    throw StateError('Profil beklenen test rolüyle eşleşmiyor.');
  }
  final admin = ApiAdminService(client);
  if (expected == KullaniciRolu.ogrenci) {
    try {
      await admin.getComplaints();
    } on ApiException catch (error) {
      if (error.statusCode == 403) return profile;
      rethrow;
    }
    throw StateError('Öğrenci yönetim listesine erişebildi.');
  }
  for (final state in SikayetDurumu.values) {
    final complaints = await admin.getComplaints(durum: state);
    if (complaints.any((item) => item.durum != state)) {
      throw StateError('Şikâyetler istenen durumla eşleşmiyor.');
    }
  }
  return profile;
}

Future<({int listings, int categories, int personal})> checkListings(
  ListingsService service,
  String ownerId,
) async {
  final categories = await service.getCategories();
  final items = await service.getListings();
  if (items.isEmpty) {
    throw StateError('Kontrol için görünür örnek ilan gerekli.');
  }
  final byId = {for (final item in items) item.id: item};
  if (byId.length != items.length) {
    throw StateError('Tekrarlanan ilan kimliği.');
  }
  final now = DateTime.now().toUtc();
  final types = {for (final category in categories) category.id: category.tur};
  for (final item in items) {
    if (item.durum == IlanDurumu.gizli ||
        const ListingExpiryPolicy().isExpired(item, now)) {
      throw StateError('Genel akışta gizli veya süresi dolmuş ilan var.');
    }
    if (types[item.kategoriId] != item.tur) {
      throw StateError('Kategori ve ilan türü uyuşmuyor.');
    }
  }

  // Çıktıya başlık, profil, ilan kimliği veya oturum bilgisi yazma.
  void compare(Ilan item, String source) {
    final original = byId[item.id];
    if (original == null || !mapEquals(original.toJson(), item.toJson())) {
      throw StateError('$source ile genel akıştaki ilan bilgileri farklı.');
    }
  }

  Future<void> checkPages(
    String source,
    ListingQuery query,
    Iterable<Ilan> expected,
  ) async {
    final remaining = expected.map((item) => item.id).toSet();
    final count = remaining.length;
    final size = query.pageSize;
    // Sonuç yoksa da ilk sayfayı iste. Sunucu filtreyi yok saymış olabilir.
    final pages = count == 0 ? 1 : (count + size - 1) ~/ size;
    for (var page = 1; page <= pages; page++) {
      final result = await service.searchListings(query.copyWith(page: page));
      if (result.page != page ||
          result.pageSize != size ||
          result.totalCount != count ||
          result.totalPages != pages ||
          result.items.length != remaining.length.clamp(0, size)) {
        throw StateError('$source sayfa veya ilan toplamı uyuşmuyor.');
      }
      for (final item in result.items) {
        if (!remaining.remove(item.id)) {
          throw StateError('$source içinde beklenmeyen veya tekrarlanan ilan.');
        }
        compare(item, source);
      }
    }
  }

  await checkPages('Genel akış', const ListingQuery(), items);
  await checkPages(
    'Radar',
    const ListingQuery(tur: IlanTuru.sosyal, activeSocialOnly: true),
    items.where((i) => i.tur == IlanTuru.sosyal && i.durum == IlanDurumu.aktif),
  );
  await checkPages(
    'Kayıp-Buluntu',
    const ListingQuery(lostFoundOnly: true),
    items.where((i) => i.tur == IlanTuru.kayip || i.tur == IlanTuru.buluntu),
  );
  final search = items.first.baslik
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .join(' ');
  if (search.isEmpty) throw StateError('Arama için ilan başlığı gerekli.');
  await checkPages(
    'Arama',
    ListingQuery(text: search),
    ListingSearchFilter.filter(items, query: search, kategoriler: categories),
  );

  for (final type in items.map((i) => i.tur).toSet()) {
    final sample = items.firstWhere((i) => i.tur == type);
    final detail = await service.getListing(sample.id);
    if (detail.id != sample.id) throw StateError('Yanlış ilan detayı döndü.');
    compare(detail, 'Detay');
    await checkPages(
      'Tür ve kategori',
      ListingQuery(tur: type, kategoriId: sample.kategoriId),
      items.where((i) => i.tur == type && i.kategoriId == sample.kategoriId),
    );
  }

  final mine = await service.getMyListings();
  final ownIds = <String>{};
  for (final item in mine) {
    if (item.sahipId != ownerId || !ownIds.add(item.id)) {
      throw StateError(
        'İlanlarım listesinde yanlış sahip veya mükerrer kayıt.',
      );
    }
    // Geçmiş buluşmalar yalnızca sahibinin listesinde kalabilir.
    if (byId.containsKey(item.id)) {
      compare(item, 'İlanlarım');
    } else if (item.durum != IlanDurumu.gizli &&
        !const ListingExpiryPolicy().isExpired(item, now)) {
      throw StateError('Görünür kişisel ilan genel akışta bulunamadı.');
    }
  }
  if (items.any((i) => i.sahipId == ownerId && !ownIds.contains(i.id))) {
    throw StateError('Sahibinin listesinde eksik ilan.');
  }
  return (
    listings: items.length,
    categories: categories.length,
    personal: mine.length,
  );
}
