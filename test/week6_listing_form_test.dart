import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/providers/auth_provider.dart';
import 'package:fixcampus_mobile/providers/listings_provider.dart';
import 'package:fixcampus_mobile/routes/app_routes.dart';
import 'package:fixcampus_mobile/screens/listings/create_listing_screen.dart';
import 'package:fixcampus_mobile/services/listing_photo_selection.dart'
    as photo_selection;
import 'package:fixcampus_mobile/services/listing_photos_service.dart';
import 'package:fixcampus_mobile/services/local_profile_storage.dart';
import 'package:fixcampus_mobile/theme/app_theme.dart';
import 'package:fixcampus_mobile/widgets/listing_photo_picker.dart';
import 'package:fixcampus_mobile/widgets/lost_found_tag_selector.dart';
import 'package:fixcampus_mobile/widgets/role_session_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_provider_test.dart' show FakeAuthService;
import 'listings_service_test.dart' show ListingsAdapter;
import 'support/listings_fakes.dart';

final _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4xcDwHwAE7AH6dJkNrQAAAABJRU5ErkJggg==',
);

void main() {
  late FakeAuthService authService;
  late AuthProvider auth;
  late FakeListingsService service;
  late ListingsProvider listings;
  late Dio photoDio;
  late ListingsAdapter photoApi;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalProfileStorage.resetMemoryForTest();
    authService = FakeAuthService()
      ..hasSession = true
      ..userId = ownerId;
    auth = AuthProvider(service: authService);
    await auth.initialize();
    service = FakeListingsService();
    photoApi = ListingsAdapter();
    photoDio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      ..httpClientAdapter = photoApi;
    listings = ListingsProvider(
      service: service,
      photoService: ListingPhotosService(
        ApiClient(dio: photoDio, tokenProvider: () => 'test-session'),
      ),
    )..setSession(ownerId);
    await listings.load();
  });

  tearDown(() async {
    auth.dispose();
    listings.dispose();
    photoDio.close();
    await authService.events.close();
  });

  Future<void> mountScreen(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ListingsProvider>.value(value: listings),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'AppRoutes.createListing Buluntu ön seçimiyle açılır ve Kaybettim etiketiyle senkron değişir',
    (tester) async {
      await mountScreen(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.createListing,
                  arguments: IlanTuru.buluntu,
                ),
                child: const Text('Buluntu Formunu Aç'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buluntu Formunu Aç'));
      await tester.pumpAndSettle();

      expect(find.byType(LostFoundTagSelector), findsOneWidget);
      expect(find.byType(ListingPhotoPicker), findsOneWidget);
      expect(
        find.textContaining('Bulduğunuz eşyayı ve teslim ettiğiniz'),
        findsOneWidget,
      );

      final foundCategory = service.categories.firstWhere(
        (c) => c.tur == IlanTuru.buluntu,
      );
      final categoryDropdown = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(categoryDropdown);
      await tester.tap(categoryDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(foundCategory.ad).last);
      await tester.pumpAndSettle();

      // Etiket butonundan Kaybettim'e geçince uyumsuz kategori sıfırlanır
      final lostTag = find.byKey(const ValueKey('lost_found_tag_kayip'));
      await tester.ensureVisible(lostTag);
      await tester.tap(lostTag);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Kaybettiğiniz eşyanın ayırt edici özelliklerini'),
        findsOneWidget,
      );
      final typeDropdown = tester.widget<DropdownButtonFormField<IlanTuru>>(
        find.byType(DropdownButtonFormField<IlanTuru>),
      );
      expect(typeDropdown.initialValue, IlanTuru.kayip);

      final publishButton = find.widgetWithText(ElevatedButton, 'İlanı Yayınla');
      await tester.ensureVisible(publishButton);
      await tester.tap(publishButton);
      await tester.pumpAndSettle();

      expect(find.text('Kategori seçin.'), findsOneWidget);
      expect(service.creates, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Kayıp-buluntu formunda isteğe bağlı fotoğrafla veya fotoğrafsız ilan yayınlanır',
    (tester) async {
      await mountScreen(
        tester,
        const CreateListingScreen(initialTur: IlanTuru.kayip),
      );

      final lostCategory = service.categories.firstWhere(
        (c) => c.tur == IlanTuru.kayip,
      );
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(lostCategory.ad).last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Siyah Deri Cüzdan',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Mühendislik Kantini',
      );
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Öğrenci kartı içindeydi.',
      );
      FocusManager.instance.primaryFocus?.unfocus();

      final photo = await tester.runAsync(
        () => photo_selection.ListingPhoto.read(XFile.fromData(_samplePng)),
      );
      tester
          .widget<ListingPhotoPicker>(find.byType(ListingPhotoPicker))
          .onChanged(photo);
      await tester.pumpAndSettle();

      photoApi.status = 201;
      photoApi.body = {'fotografUrl': '/api/ilanlar/new-id/fotograf'};

      final publishButton = find.widgetWithText(ElevatedButton, 'İlanı Yayınla');
      await tester.ensureVisible(publishButton);
      await tester.tap(publishButton);
      await tester.pumpAndSettle();

      expect(service.creates, 1);
      expect(service.savedRequest?.tur, IlanTuru.kayip);
      expect(listings.ilanlar.first.fotografUrl, '/api/ilanlar/new-id/fotograf');
      expect(find.text('İlan fotoğrafıyla yayınlandı.'), findsOneWidget);
      // initialTur korunduğu için yeni form da Kayıp modunda kalır
      expect(find.byType(LostFoundTagSelector), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Kayıp-buluntu düzenleme modunda Çözüldü ve Yeniden Aktif durumları API ile kaydedilir; Sosyal türde gizlenir',
    (tester) async {
      final foundCategory = service.categories.firstWhere(
        (c) => c.tur == IlanTuru.buluntu,
      );
      final foundListing = Ilan(
        id: 'found-1',
        sahipId: ownerId,
        kategoriId: foundCategory.id,
        baslik: 'Bulunan Anahtarlık',
        aciklama: 'Güvenliğe teslim edildi.',
        tur: IlanTuru.buluntu,
        yer: 'Merkez Kütüphane',
        bulusmaTarihi: null,
        durum: IlanDurumu.aktif,
        olusturulmaTarihi: DateTime.utc(2026, 11, 20),
      );
      service.items = [foundListing];
      await listings.load();

      await mountScreen(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => CreateListingScreen(
                    ilan: listings.ilanlar.single,
                  ),
                ),
              ),
              child: const Text('Düzenlemeyi Aç'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Düzenlemeyi Aç'));
      await tester.pumpAndSettle();

      expect(find.byType(LostFoundStatusSelector), findsOneWidget);

      // Sosyal türe geçildiğinde kayıp/buluntu etiket, durum ve fotoğraf alanları gizlenir
      final typeDropdown = find.byType(DropdownButtonFormField<IlanTuru>);
      await tester.ensureVisible(typeDropdown);
      await tester.tap(typeDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sosyal').last);
      await tester.pumpAndSettle();

      expect(find.byType(LostFoundTagSelector), findsNothing);
      expect(find.byType(LostFoundStatusSelector), findsNothing);
      expect(find.byType(ListingPhotoPicker), findsNothing);

      // Tekrar Buluntu türüne dönüp kategoriyi ve Çözüldü durumunu seç
      await tester.tap(find.byType(DropdownButtonFormField<IlanTuru>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buluntu').last);
      await tester.pumpAndSettle();

      final categoryDropdown = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(categoryDropdown);
      await tester.tap(categoryDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(foundCategory.ad).last);
      await tester.pumpAndSettle();

      final resolvedChip = find.byKey(
        const ValueKey('lost_found_status_cozuldu'),
      );
      await tester.ensureVisible(resolvedChip);
      await tester.tap(resolvedChip);
      await tester.pumpAndSettle();

      expect(
        find.text('Bulunan eşya sahibine teslim edildi (Çözüldü).'),
        findsOneWidget,
      );

      final saveButton = find.widgetWithText(
        ElevatedButton,
        'Değişiklikleri Kaydet',
      );
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(listings.ilanlar.single.durum, IlanDurumu.cozuldu);

      // Tekrar düzenlemeyi açıp Aktif'e geri döndür
      await tester.tap(find.text('Düzenlemeyi Aç'));
      await tester.pumpAndSettle();
      final activeChip = find.byKey(const ValueKey('lost_found_status_aktif'));
      await tester.ensureVisible(activeChip);
      await tester.tap(activeChip);
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(listings.ilanlar.single.durum, IlanDurumu.aktif);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Galeri dönüşünde anlık oturum doğrulaması seçilen fotoğrafı kaybetmez',
    (tester) async {
      await mountScreen(
        tester,
        const RoleSessionGuard(
          child: CreateListingScreen(initialTur: IlanTuru.kayip),
        ),
      );

      final pendingRefresh = Completer<void>();
      authService.profilePending = pendingRefresh;
      final refresh = auth.initialize();
      await tester.pump();
      expect(find.text('Oturum ve rol doğrulanıyor.'), findsOneWidget);

      // Oturum doğrulanırken (offstage) fotoğraf seçimi tamamlanır
      final pickerFinder = find.byType(
        ListingPhotoPicker,
        skipOffstage: false,
      );
      expect(pickerFinder, findsOneWidget);
      final photo = await tester.runAsync(
        () => photo_selection.ListingPhoto.read(XFile.fromData(_samplePng)),
      );
      tester.widget<ListingPhotoPicker>(pickerFinder).onChanged(photo);
      await tester.pump();

      pendingRefresh.complete();
      await refresh;
      await tester.pumpAndSettle();

      expect(find.text('Oturum ve rol doğrulanıyor.'), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Fotoğrafı kaldır'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
