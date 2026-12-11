import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/providers/auth_provider.dart';
import 'package:fixcampus_mobile/providers/listings_provider.dart';
import 'package:fixcampus_mobile/routes/app_routes.dart';
import 'package:fixcampus_mobile/screens/admin/admin_category_dialog.dart';
import 'package:fixcampus_mobile/screens/admin/admin_panel_screen.dart';
import 'package:fixcampus_mobile/screens/shell/main_shell_screen.dart';
import 'package:fixcampus_mobile/services/admin_service.dart';
import 'package:fixcampus_mobile/services/api_exception.dart';
import 'package:fixcampus_mobile/services/local_profile_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'listings_service_test.dart' show ListingsAdapter;
import 'role_session_guard_test.dart' show RoleTestService;
import 'support/listings_fakes.dart';

class FakeAdminService implements AdminService {
  FakeAdminService({this.listingsService});

  final FakeListingsService? listingsService;

  final List<AdminComplaint> complaints = [
    AdminComplaint(
      id: 'comp-1',
      ilanId: listingId,
      ilanBaslik: 'Kütüphane Önü Buluşması',
      ilanTur: IlanTuru.sosyal,
      ilanDurum: IlanDurumu.aktif,
      ilanSahibi: 'Emre Kaya',
      bildirenAdSoyad: 'Elif Demir',
      neden: 'Yanıltıcı etkinlik bilgisi içeriyor.',
      durum: SikayetDurumu.bekliyor,
      olusturulmaTarihi: DateTime.utc(2026, 12, 7, 14, 30),
    ),
    AdminComplaint(
      id: 'comp-2',
      ilanId: 'ilan-2',
      ilanBaslik: 'Kayıp Siyah Kulaklık',
      ilanTur: IlanTuru.kayip,
      ilanDurum: IlanDurumu.gizli,
      ilanSahibi: 'Ahmet Yılmaz',
      bildirenAdSoyad: 'Zeynep Aydın',
      neden: 'Tekrarlanan spam ilan.',
      durum: SikayetDurumu.incelendi,
      olusturulmaTarihi: DateTime.utc(2026, 12, 6, 10, 15),
    ),
  ];

  final List<SikayetDurumu> requestedStatuses = [];
  final List<(String id, bool hideListing)> reviewCalls = [];
  final List<(String name, IlanTuru type)> createCalls = [];
  final List<(String id, String name, IlanTuru type)> updateCalls = [];
  final List<String> deleteCalls = [];

  Object? getComplaintsError;
  Object? reviewError;
  Object? createError;
  Object? updateError;
  Object? deleteError;
  Completer<List<AdminComplaint>>? pendingGetComplaints;
  int _nextCategorySeq = 10;

  @override
  Future<List<AdminComplaint>> getComplaints({
    SikayetDurumu durum = SikayetDurumu.bekliyor,
  }) async {
    requestedStatuses.add(durum);
    if (pendingGetComplaints != null) {
      final completer = pendingGetComplaints!;
      pendingGetComplaints = null;
      return completer.future;
    }
    if (getComplaintsError != null) throw getComplaintsError!;
    return List.unmodifiable(
      complaints.where((item) => item.durum == durum).toList(),
    );
  }

  @override
  Future<AdminComplaint> reviewComplaint(
    String id, {
    required bool hideListing,
  }) async {
    reviewCalls.add((id, hideListing));
    if (reviewError != null) throw reviewError!;
    final index = complaints.indexWhere((item) => item.id == id);
    final current = complaints[index];
    final updated = AdminComplaint(
      id: current.id,
      ilanId: current.ilanId,
      ilanBaslik: current.ilanBaslik,
      ilanTur: current.ilanTur,
      ilanDurum: hideListing ? IlanDurumu.gizli : current.ilanDurum,
      ilanSahibi: current.ilanSahibi,
      bildirenAdSoyad: current.bildirenAdSoyad,
      neden: current.neden,
      durum: SikayetDurumu.incelendi,
      olusturulmaTarihi: current.olusturulmaTarihi,
    );
    complaints[index] = updated;
    if (hideListing && listingsService != null) {
      listingsService!.items = listingsService!.items
          .where((item) => item.id != current.ilanId)
          .toList();
    }
    return updated;
  }

  @override
  Future<Kategori> createCategory(String name, IlanTuru type) async {
    createCalls.add((name, type));
    if (createError != null) throw createError!;
    final created = Kategori(
      id: 'cat-${++_nextCategorySeq}',
      ad: name.trim(),
      tur: type,
    );
    listingsService?.categories.add(created);
    return created;
  }

  @override
  Future<Kategori> updateCategory(
    String id,
    String name,
    IlanTuru type,
  ) async {
    updateCalls.add((id, name, type));
    if (updateError != null) throw updateError!;
    final updated = Kategori(id: id, ad: name.trim(), tur: type);
    final list = listingsService?.categories;
    if (list != null) {
      final index = list.indexWhere((item) => item.id == id);
      if (index >= 0) list[index] = updated;
    }
    return updated;
  }

  @override
  Future<void> deleteCategory(String id) async {
    deleteCalls.add(id);
    if (deleteError != null) throw deleteError!;
    listingsService?.categories.removeWhere((item) => item.id == id);
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR', null));

  late RoleTestService authService;
  late AuthProvider auth;
  late FakeListingsService listingsService;
  late ListingsProvider listings;
  late FakeAdminService adminService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalProfileStorage.resetMemoryForTest();
    authService = RoleTestService()
      ..hasSession = true
      ..role = KullaniciRolu.yonetici;
    auth = AuthProvider(service: authService);
    await auth.initialize();

    listingsService = FakeListingsService();
    listings = ListingsProvider(service: listingsService);
    await listings.load();
    adminService = FakeAdminService(listingsService: listingsService);
  });

  tearDown(() async {
    auth.dispose();
    listings.dispose();
    await authService.events.close();
  });

  Future<void> mountPanel(
    WidgetTester tester, {
    bool useRoute = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: listings),
          Provider<AdminService?>.value(value: adminService),
        ],
        child: useRoute
            ? MaterialApp(
                onGenerateRoute: AppRoutes.onGenerateRoute,
                home: Builder(
                  builder: (context) => Scaffold(
                    body: TextButton(
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.adminPanel),
                      child: const Text('Paneli aç'),
                    ),
                  ),
                ),
              )
            : const MaterialApp(home: AdminPanelScreen()),
      ),
    );
    if (useRoute) {
      await tester.tap(find.text('Paneli aç'));
    }
    await tester.pumpAndSettle();
  }

  test('Kategori adı doğrulaması boş, kısa ve uzun değerleri reddeder', () {
    expect(validateCategoryName(null), isNotNull);
    expect(validateCategoryName('   '), isNotNull);
    expect(validateCategoryName('A'), contains('en az 2'));
    expect(validateCategoryName('a' * 65), isNull);
    expect(validateCategoryName('a' * 80), isNull);
    expect(validateCategoryName('a' * 81), contains('en fazla 80'));
    expect(validateCategoryName('  Ders Çalışma  '), isNull);
  });

  testWidgets('Öğrenci yönetici paneline erişemez ve yönetim isteği göndermez', (
    tester,
  ) async {
    authService.role = KullaniciRolu.ogrenci;
    await auth.initialize();

    await mountPanel(tester);
    expect(find.text('Erişim İzniniz Yok'), findsOneWidget);
    expect(adminService.requestedStatuses, isEmpty);
  });

  testWidgets(
    'Yönetici bekleyen şikâyetleri görür ve İncelendi filtresine geçer',
    (tester) async {
      await mountPanel(tester);

      expect(adminService.requestedStatuses, [SikayetDurumu.bekliyor]);
      expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);
      expect(
        find.text('Yanıltıcı etkinlik bilgisi içeriyor.'),
        findsOneWidget,
      );
      expect(find.text('Emre Kaya'), findsOneWidget);
      expect(find.text('Elif Demir'), findsOneWidget);
      expect(find.text('1 bekleyen şikâyet'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('admin_filter_incelendi')));
      await tester.pumpAndSettle();

      expect(adminService.requestedStatuses, [
        SikayetDurumu.bekliyor,
        SikayetDurumu.incelendi,
      ]);
      expect(find.text('Kayıp Siyah Kulaklık'), findsOneWidget);
      expect(
        find.text('İlan gizlendi · İnceleme tamamlandı'),
        findsOneWidget,
      );
      expect(find.text('İncelemeyi kapat'), findsNothing);
      expect(find.text('İlanı gizle'), findsNothing);
    },
  );

  testWidgets('Hızlı filtre değişiminde eski şikâyet yanıtı güncel ekranı ezmez', (
    tester,
  ) async {
    final slowPending = Completer<List<AdminComplaint>>();
    adminService.pendingGetComplaints = slowPending;

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: listings),
          Provider<AdminService?>.value(value: adminService),
        ],
        child: const MaterialApp(home: AdminPanelScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('admin_filter_incelendi')));
    await tester.pumpAndSettle();
    expect(find.text('Kayıp Siyah Kulaklık'), findsOneWidget);

    slowPending.complete([adminService.complaints.first]);
    await tester.pumpAndSettle();
    expect(find.text('Kayıp Siyah Kulaklık'), findsOneWidget);
    expect(find.text('Kütüphane Önü Buluşması'), findsNothing);
  });

  testWidgets('Şikâyet incelemesini kapatma onay ister ve listeden kaldırır', (
    tester,
  ) async {
    await mountPanel(tester);

    await tester.tap(find.byKey(const ValueKey('admin_close_complaint_comp-1')));
    await tester.pumpAndSettle();
    expect(find.text('İncelemeyi kapat'), findsWidgets);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(adminService.reviewCalls, isEmpty);
    expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('admin_close_complaint_comp-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin_confirm_close_comp-1')));
    await tester.pumpAndSettle();

    expect(adminService.reviewCalls, [('comp-1', false)]);
    expect(find.text('Şikâyet incelendi olarak kapatıldı.'), findsOneWidget);
    expect(find.text('Bekleyen Şikâyet Yok'), findsOneWidget);
  });

  testWidgets('İlanı gizle işlemi onay sonrası ilanı gizler ve listeyi yeniler', (
    tester,
  ) async {
    await mountPanel(tester);
    expect(listings.ilanlar, hasLength(1));

    await tester.tap(find.byKey(const ValueKey('admin_hide_listing_comp-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin_confirm_hide_comp-1')));
    await tester.pumpAndSettle();

    expect(adminService.reviewCalls, [('comp-1', true)]);
    expect(find.text('İlan gizlendi ve şikâyet kapatıldı.'), findsOneWidget);
    expect(listings.ilanlar, isEmpty);
  });

  testWidgets('Şikâyet yükleme ve inceleme hataları kurtarılabilir şekilde gösterilir', (
    tester,
  ) async {
    adminService.getComplaintsError = const ApiException(
      ApiFailure.connection,
      'Bağlantı hatası.',
    );
    await mountPanel(tester);
    expect(find.text('Şikâyetler Yüklenemedi'), findsOneWidget);
    expect(find.text('Bağlantı hatası.'), findsOneWidget);

    adminService.getComplaintsError = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);

    adminService.reviewError = const ApiException(
      ApiFailure.http,
      'Şikâyet zaten işlenmiş.',
      statusCode: 409,
    );
    await tester.tap(find.byKey(const ValueKey('admin_close_complaint_comp-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin_confirm_close_comp-1')));
    await tester.pumpAndSettle();

    expect(find.text('Şikâyet zaten işlenmiş.'), findsOneWidget);
    expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);
  });

  testWidgets(
    'Kategoriler sekmesinde filtreleme, ekleme, doğrulama, düzenleme ve silme çalışır',
    (tester) async {
      await mountPanel(tester);

      await tester.tap(find.byKey(const ValueKey('admin_tab_categories')));
      await tester.pumpAndSettle();
      expect(find.text('Spor'), findsOneWidget);
      expect(find.text('Elektronik'), findsNWidgets(2));

      // Tür filtresi
      await tester.tap(find.byKey(const ValueKey('admin_cat_filter_Sosyal')));
      await tester.pumpAndSettle();
      expect(find.text('Spor'), findsOneWidget);
      expect(find.text('Elektronik'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('admin_cat_filter_all')));
      await tester.pumpAndSettle();

      // Yeni kategori ekleme + doğrulama + 409 hatası koruması
      await tester.tap(find.byKey(const ValueKey('admin_add_category_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('admin_category_submit_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kategori adını yazın.'), findsOneWidget);
      expect(adminService.createCalls, isEmpty);

      adminService.createError = const ApiException(
        ApiFailure.http,
        'Bu isimde kategori zaten mevcut.',
        statusCode: 409,
      );
      await tester.enterText(
        find.byKey(const ValueKey('admin_category_name_field')),
        'Ders Çalışma',
      );
      await tester.tap(
        find.byKey(const ValueKey('admin_category_type_Kayip')),
      );
      await tester.tap(
        find.byKey(const ValueKey('admin_category_submit_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bu isimde kategori zaten mevcut.'), findsOneWidget);
      expect(find.text('Ders Çalışma'), findsOneWidget);

      adminService.createError = null;
      await tester.tap(
        find.byKey(const ValueKey('admin_category_submit_button')),
      );
      await tester.pumpAndSettle();
      expect(adminService.createCalls.last, ('Ders Çalışma', IlanTuru.kayip));
      expect(find.text('“Ders Çalışma” kategorisi eklendi.'), findsOneWidget);
      expect(find.text('Ders Çalışma'), findsOneWidget);

      // Kategori düzenleme
      await tester.tap(
        find.byKey(const ValueKey('admin_edit_category_$categoryId')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('admin_category_name_field')),
        'Kampüs Sporları',
      );
      await tester.tap(
        find.byKey(const ValueKey('admin_category_submit_button')),
      );
      await tester.pumpAndSettle();
      expect(adminService.updateCalls, [
        (categoryId, 'Kampüs Sporları', IlanTuru.sosyal),
      ]);
      expect(find.text('Kampüs Sporları'), findsOneWidget);

      // Kategori silme: 409 hatası sonra başarılı silme
      adminService.deleteError = const ApiException(
        ApiFailure.http,
        'İlanlarda kullanılan kategori silinemez.',
        statusCode: 409,
      );
      await tester.tap(
        find.byKey(const ValueKey('admin_delete_category_lost-category')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey('admin_confirm_delete_category_lost-category'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('İlanlarda kullanılan kategori silinemez.'),
        findsOneWidget,
      );

      adminService.deleteError = null;
      await tester.tap(
        find.byKey(const ValueKey('admin_delete_category_lost-category')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey('admin_confirm_delete_category_lost-category'),
        ),
      );
      await tester.pumpAndSettle();
      expect(adminService.deleteCalls.last, 'lost-category');
      expect(find.text('“Elektronik” kategorisi silindi.'), findsOneWidget);
      expect(find.text('Elektronik'), findsOneWidget);
    },
  );

  testWidgets('Yönetici yetkisi düşünce açık paneldeki şikâyet verisi gizlenir', (
    tester,
  ) async {
    await mountPanel(tester, useRoute: true);
    expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);

    authService.role = KullaniciRolu.ogrenci;
    await auth.initialize();
    await tester.pumpAndSettle();

    expect(find.text('Kütüphane Önü Buluşması'), findsNothing);
    expect(find.textContaining('yönetici yetkisi gerekir'), findsOneWidget);
  });

  testWidgets('Ana üst menüdeki YÖNETİCİ rozeti Yönetici Panelini açar', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: listings),
          Provider<AdminService?>.value(value: adminService),
        ],
        child: const MaterialApp(
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: MainShellScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shell_admin_badge_button')));
    await tester.pumpAndSettle();

    expect(find.byType(AdminPanelScreen), findsOneWidget);
    expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);
  });

  testWidgets('AdminService sağlayıcısı yokken panel çökmeden yedek görünüm gösterir', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: listings),
        ],
        child: const MaterialApp(home: AdminPanelScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yönetim Servisi Hazır Değil'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('admin_tab_categories')));
    await tester.pumpAndSettle();
    final addButton = tester.widget<ElevatedButton>(
      find.byKey(const ValueKey('admin_add_category_button')),
    );
    expect(addButton.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dar ekranda (360x640) şikâyet ve kategori sekmeleri taşma yapmaz', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: listings),
          Provider<AdminService?>.value(value: adminService),
        ],
        child: const MaterialApp(home: AdminPanelScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('admin_tab_categories')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin_add_category_button')));
    await tester.pumpAndSettle();
    expect(find.byType(AdminCategoryDialog), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('ApiAdminService HTTP sözleşmesi', () {
    late ListingsAdapter adapter;
    late ApiAdminService apiAdmin;

    setUp(() {
      adapter = ListingsAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
        ..httpClientAdapter = adapter;
      apiAdmin = ApiAdminService(
        ApiClient(dio: dio, tokenProvider: () => 'admin-token'),
      );
      addTearDown(dio.close);
    });

    test('Şikâyet listeleme, inceleme ve kategori CRUD doğru uçlara gider', () async {
      final complaintJson = {
        'id': 'comp-1',
        'ilanId': listingId,
        'ilanBaslik': 'Kampüs Koşusu',
        'ilanTur': 'Sosyal',
        'ilanDurum': 'Aktif',
        'ilanSahibi': 'Emre Kaya',
        'bildirenAdSoyad': 'Elif Demir',
        'neden': 'Yanıltıcı konum',
        'durum': 'Bekliyor',
        'olusturulmaTarihi': '2026-12-07T14:30:00Z',
      };

      adapter
        ..status = 200
        ..body = [complaintJson];
      final list = await apiAdmin.getComplaints(durum: SikayetDurumu.bekliyor);
      expect(list, hasLength(1));
      expect(list.first.ilanBaslik, 'Kampüs Koşusu');
      expect(adapter.requests.last.method, 'GET');
      expect(adapter.requests.last.path, '/api/yonetim/sikayetler');
      expect(adapter.requests.last.queryParameters, {'durum': 'Bekliyor'});
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer admin-token',
      );

      adapter
        ..status = 200
        ..body = {
          ...complaintJson,
          'ilanDurum': 'Gizli',
          'durum': 'Incelendi',
        };
      final reviewed = await apiAdmin.reviewComplaint(
        'comp-1',
        hideListing: true,
      );
      expect(reviewed.durum, SikayetDurumu.incelendi);
      expect(reviewed.ilanDurum, IlanDurumu.gizli);
      expect(adapter.requests.last.method, 'PUT');
      expect(adapter.requests.last.path, '/api/yonetim/sikayetler/comp-1');
      expect(adapter.requests.last.data, {'gizle': true});

      adapter
        ..status = 201
        ..body = {'id': 'cat-1', 'ad': 'Ders Çalışma', 'tur': 'Sosyal'};
      final created = await apiAdmin.createCategory(
        '  Ders Çalışma  ',
        IlanTuru.sosyal,
      );
      expect(created.ad, 'Ders Çalışma');
      expect(adapter.requests.last.method, 'POST');
      expect(adapter.requests.last.path, '/api/kategoriler');
      expect(adapter.requests.last.data, {
        'ad': 'Ders Çalışma',
        'tur': 'Sosyal',
      });

      adapter
        ..status = 200
        ..body = {'id': 'cat-1', 'ad': 'Kültür', 'tur': 'Kayip'};
      final updated = await apiAdmin.updateCategory(
        'cat-1',
        '  Kültür  ',
        IlanTuru.kayip,
      );
      expect(updated.tur, IlanTuru.kayip);
      expect(adapter.requests.last.method, 'PUT');
      expect(adapter.requests.last.path, '/api/kategoriler/cat-1');

      adapter
        ..status = 204
        ..body = null;
      await apiAdmin.deleteCategory('cat-1');
      expect(adapter.requests.last.method, 'DELETE');
      expect(adapter.requests.last.path, '/api/kategoriler/cat-1');
    });

    test('Yetki ve çakışma HTTP hatalarını anlaşılır ApiException olarak döner', () async {
      for (final (status, body, expected) in [
        (401, null, 'Yeniden giriş'),
        (403, null, 'Yönetici yetkisi'),
        (404, null, 'bulunamadı'),
        (409, {'message': 'Kategori kullanımda.'}, 'Kategori kullanımda.'),
      ]) {
        adapter
          ..status = status
          ..body = body;
        await expectLater(
          apiAdmin.deleteCategory('cat-1'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', status)
                .having((e) => e.message, 'message', contains(expected)),
          ),
        );
      }
    });
  });
}
