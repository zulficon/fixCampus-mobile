import 'dart:io';

import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/services/listings_service.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';

import 'final_api_checks.dart';

// Canlı kontroller yalnızca bu dosya açıkça çalıştırıldığında yapılır.
ApiClient localClient([String? token]) {
  final client = ApiClient(
    baseUrl: liveApiBaseUrl(Platform.environment),
    tokenProvider: () => token,
  );
  client.dio.options.followRedirects = false;
  addTearDown(() => client.dio.close(force: true));
  return client;
}

void main() {
  test('API durumu, mobil OpenAPI işlemleri ve girişsiz erişim', () async {
    await checkAnonymous(localClient());
  });

  final student = Platform.environment['FIXCAMPUS_STUDENT_TOKEN'];
  final admin = Platform.environment['FIXCAMPUS_ADMIN_TOKEN'];
  test(
    'Öğrenci profili, yönetim engeli ve ilan tutarlılığı',
    () async {
      final client = localClient(student);
      final profile = await checkRole(client, KullaniciRolu.ogrenci);
      final result = await checkListings(
        ApiListingsService(client),
        profile.id,
      );
      debugPrint(
        '${result.listings} ilan, ${result.categories} kategori, ${result.personal} kişisel ilan.',
      );
    },
    skip: student == null || student.isEmpty
        ? 'Öğrenci oturumu verilmedi.'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'Yönetici profili ve şikâyet durumları',
    () async {
      await checkRole(localClient(admin), KullaniciRolu.yonetici);
    },
    skip: admin == null || admin.isEmpty
        ? 'Yönetici oturumu verilmedi.'
        : false,
  );
}
