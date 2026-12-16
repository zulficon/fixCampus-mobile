import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/providers/auth_provider.dart';
import 'package:fixcampus_mobile/providers/listings_provider.dart';
import 'package:fixcampus_mobile/screens/listings/create_listing_screen.dart';
import 'package:fixcampus_mobile/screens/listings/listing_detail_screen.dart';
import 'package:fixcampus_mobile/services/api_exception.dart';
import 'package:fixcampus_mobile/services/complaint_service.dart';
import 'package:fixcampus_mobile/services/listing_photo_selection.dart'
    as photo_selection;
import 'package:fixcampus_mobile/services/listing_photos_service.dart';
import 'package:fixcampus_mobile/services/listings_service.dart';
import 'package:fixcampus_mobile/services/local_profile_storage.dart';
import 'package:fixcampus_mobile/widgets/app_button.dart';
import 'package:fixcampus_mobile/widgets/listing_card.dart';
import 'package:fixcampus_mobile/widgets/listing_photo.dart';
import 'package:fixcampus_mobile/widgets/listing_photo_picker.dart';
import 'package:fixcampus_mobile/widgets/role_session_guard.dart';
import 'auth_provider_test.dart' show FakeAuthService;
import 'listings_service_test.dart' show ListingsAdapter;
import 'support/listings_fakes.dart';

final _testPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4xcDwHwAE7AH6dJkNrQAAAABJRU5ErkJggg==',
);
final _replacementPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYPj1HwAC+AH6MoIxDAAAAABJRU5ErkJggg==',
);

class _Complaints implements ComplaintService {
  final requests = <(String, String)>[];
  final responses = <Completer<void>>[];

  @override
  Future<void> submit({required String listingId, required String reason}) {
    requests.add((listingId, reason));
    final response = Completer<void>();
    responses.add(response);
    return response.future;
  }
}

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
    authService = FakeAuthService()..hasSession = true;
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
    );
    await listings.load();
  });
  tearDown(() async {
    auth.dispose();
    listings.dispose();
    photoDio.close();
    await authService.events.close();
  });

  Future<void> mount(
    WidgetTester tester,
    Widget screen, {
    ComplaintService? complaints,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ComplaintService?>.value(value: complaints),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: listings),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => screen),
                ),
                child: const Text('Ekranı aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ekranı aç'));
    await tester.pumpAndSettle();
  }

  Future<void> fillFields(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'Kayıp defter');
    await tester.enterText(find.byType(TextFormField).at(1), 'Kütüphane');
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'Mavi kapaklı defter.',
    );
    FocusManager.instance.primaryFocus?.unfocus();
  }

  testWidgets(
    'Şikâyet formu boş nedeni reddeder, hatada metni korur ve yeniden gönderebilir',
    (tester) async {
      authService.userId = 'another-student';
      await auth.initialize();
      final listing = service.items.single;
      final complaints = _Complaints();
      await mount(
        tester,
        ListingDetailScreen(ilan: listing),
        complaints: complaints,
      );
      final open = find.widgetWithText(OutlinedButton, 'İlanı Şikâyet Et');
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();

      final reason = find.byType(TextFormField);
      final send = find.widgetWithText(FilledButton, 'Gönder');
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text('Şikâyet nedenini yazın.'), findsOneWidget);
      expect(complaints.requests, isEmpty);
      await tester.enterText(reason, '  Yanıltıcı ilan.  ');
      await tester.tap(send);
      await tester.pump();
      expect(complaints.requests, [(listing.id, 'Yanıltıcı ilan.')]);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Gönderiliyor…'),
            )
            .onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);

      complaints.responses.single.completeError(
        const ApiException(ApiFailure.connection, 'Bağlantı kesildi.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı kesildi.'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(reason).controller!.text,
        '  Yanıltıcı ilan.  ',
      );
      await tester.tap(send);
      await tester.pump();
      complaints.responses.last.complete();
      await tester.pumpAndSettle();
      expect(complaints.requests, hasLength(2));
      expect(find.byType(AlertDialog), findsNothing);
      expect(open, findsNothing);
      expect(find.text('Şikâyetiniz incelemeye gönderildi.'), findsWidgets);
    },
  );

  testWidgets('İlan sahibi ve yönetici için şikâyet işlemi görünmez', (
    tester,
  ) async {
    final listing = service.items.single;
    final complaints = _Complaints();
    await mount(
      tester,
      ListingDetailScreen(ilan: listing),
      complaints: complaints,
    );
    expect(
      find.widgetWithText(OutlinedButton, 'İlanı Şikâyet Et'),
      findsNothing,
    );

    authService.userId = 'another-admin';
    authService.role = KullaniciRolu.yonetici;
    await auth.initialize();
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(OutlinedButton, 'İlanı Şikâyet Et'),
      findsNothing,
    );
    expect(complaints.requests, isEmpty);
  });

  Future<void> selectCategory(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> fillLost(WidgetTester tester) async {
    await tester.tap(find.byType(DropdownButtonFormField<IlanTuru>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kayıp').last);
    await tester.pumpAndSettle();
    await selectCategory(tester, 'Elektronik');
    await fillFields(tester);
  }

  Future<void> press(WidgetTester tester, Finder button) async {
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> publish(WidgetTester tester) =>
      press(tester, find.widgetWithText(ElevatedButton, 'İlanı Yayınla'));

  Future<void> selectPhoto(WidgetTester tester, Uint8List bytes) async {
    final photo = await tester.runAsync(
      () => photo_selection.ListingPhoto.read(XFile.fromData(bytes)),
    );
    expect(photo, isNotNull);
    tester
        .widget<ListingPhotoPicker>(find.byType(ListingPhotoPicker))
        .onChanged(photo);
    await tester.pumpAndSettle();
  }

  testWidgets('Boş ilan formu servis çağrısı yapmaz', (tester) async {
    await mount(tester, const CreateListingScreen());
    await publish(tester);
    expect(service.creates, 0);
    expect(find.text('Bu alan zorunludur.'), findsWidgets);
  });

  testWidgets('Kayıp formu gerçek kategori kimliği ve null tarih gönderir', (
    tester,
  ) async {
    await mount(tester, const CreateListingScreen());
    await fillLost(tester);
    await publish(tester);
    expect(service.creates, 1);
    expect(service.savedRequest!.kategoriId, 'lost-category');
    expect(service.savedRequest!.tur, IlanTuru.kayip);
    expect(service.savedRequest!.bulusmaTarihi, isNull);
    expect(service.savedRequest!.yer, 'Kütüphane');
    expect(listings.ilanlar.first.baslik, 'Kayıp defter');
    expect(find.text('İlan yayınlandı.'), findsOneWidget);
    final type = tester.widget<DropdownButtonFormField<IlanTuru>>(
      find.byType(DropdownButtonFormField<IlanTuru>),
    );
    expect(type.initialValue, IlanTuru.sosyal);
  });

  testWidgets('Reddedilen fotoğraf değiştirilerek aynı ilana yüklenir', (
    tester,
  ) async {
    listings.setSession(ownerId);
    await mount(tester, const CreateListingScreen());
    expect(find.byType(ListingPhotoPicker), findsNothing);
    await fillLost(tester);
    await selectPhoto(tester, _testPng);

    photoApi.status = 415;
    await publish(tester);
    expect(service.creates, 1);
    expect(
      find.text('Geçerli bir JPG, PNG veya WebP fotoğraf seçin.'),
      findsOneWidget,
    );
    expect(photoApi.requests.single.path, '/api/ilanlar/new-id/fotograf');
    for (final label in ['Galeriden seç', 'Fotoğraf çek']) {
      expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, label))
            .onPressed,
        isNotNull,
      );
    }
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField).first).enabled,
      isFalse,
    );

    await press(tester, find.text('Fotoğrafı kaldır'));
    final retry = find.widgetWithText(ElevatedButton, 'Fotoğrafı tekrar yükle');
    expect(tester.widget<ElevatedButton>(retry).onPressed, isNull);
    await selectPhoto(tester, _replacementPng);

    const url = '/api/ilanlar/new-id/fotograf';
    photoApi.status = 200;
    photoApi.body = {'fotografUrl': url};
    final queryRevision = listings.queryRevision;
    await press(tester, retry);

    expect(service.creates, 1);
    expect(photoApi.requests.map((r) => r.path), [url, url]);
    final upload = photoApi.requests.last;
    final file = (upload.data as FormData).files.single;
    expect(upload.method, 'POST');
    expect(upload.contentType, startsWith('multipart/form-data;'));
    expect(upload.headers['Authorization'], 'Bearer test-session');
    expect(file.key, 'dosya');
    expect(file.value.contentType?.mimeType, 'image/png');
    expect(
      await file.value.clone().finalize().expand((bytes) => bytes).toList(),
      _replacementPng,
    );
    expect(listings.ilanlar.first.fotografUrl, url);
    expect(listings.getUserListings(ownerId).first.fotografUrl, url);
    expect(listings.queryRevision, greaterThan(queryRevision));
    expect(find.text('İlan fotoğrafıyla yayınlandı.'), findsOneWidget);
  });

  testWidgets('409 yanıtında kayıtlı fotoğraf mevcut ilandan doğrulanır', (
    tester,
  ) async {
    await mount(tester, const CreateListingScreen());
    await fillLost(tester);
    await selectPhoto(tester, _testPng);
    photoApi.status = 503;
    await publish(tester);

    const url = '/api/ilanlar/new-id/fotograf';
    service.items.first = service.items.first.copyWith(fotografUrl: url);
    photoApi.status = 409;
    await press(tester, find.text('Fotoğrafı tekrar yükle'));

    expect(service.creates, 1);
    expect(service.detailsRead, 1);
    expect(listings.ilanlar.first.fotografUrl, url);
    expect(find.text('İlanda zaten kayıtlı bir fotoğraf var.'), findsOneWidget);
    expect(find.text('Fotoğrafı tekrar yükle'), findsNothing);
  });

  testWidgets('Fotoğraf servisi olmayan form ilanı fotoğrafsız kaydeder', (
    tester,
  ) async {
    listings.dispose();
    listings = ListingsProvider(service: service);
    await listings.load();

    await mount(tester, const CreateListingScreen());
    await fillLost(tester);
    expect(find.byType(ListingPhotoPicker), findsNothing);
    await publish(tester);
    expect(service.creates, 1);
    expect(photoApi.requests, isEmpty);
  });

  testWidgets(
    'Düzenlemede kayıtlı fotoğraf görülür, kaldırılır ve yenisi eklenir',
    (tester) async {
      const url = '/api/ilanlar/$listingId/fotograf';
      final ilan = Ilan.fromJson({
        ...listingJson(),
        'tur': 'Kayip',
        'kategoriId': 'lost-category',
        'bulusmaTarihi': null,
        'fotografUrl': url,
      });
      service.items = [ilan];
      await listings.load();
      service.photoBytes = _testPng;

      await mount(tester, CreateListingScreen(ilan: ilan));
      expect(find.text('Kayıtlı fotoğraf'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(photoApi.requests, isEmpty);

      await press(tester, find.text('Kayıtlı fotoğrafı kaldır'));
      expect(photoApi.requests, isEmpty);
      photoApi.status = 204;
      await press(tester, find.text('Kaldır'));
      expect(photoApi.requests.last.method, 'DELETE');
      expect(listings.ilanlar.single.fotografUrl, isNull);

      await selectPhoto(tester, _replacementPng);
      photoApi.status = 201;
      photoApi.body = {'fotografUrl': url};
      await press(tester, find.text('Değişiklikleri Kaydet'));
      expect(service.creates, 0);
      expect(photoApi.requests.last.method, 'POST');
      expect(photoApi.requests.last.path, url);
      expect(listings.ilanlar.single.fotografUrl, url);
      expect(find.text('Ekranı aç'), findsOneWidget);
    },
  );

  testWidgets('Sosyal ilanda gelecek zaman seçilmeden istek gönderilmez', (
    tester,
  ) async {
    await mount(tester, const CreateListingScreen());
    await selectCategory(tester, 'Spor');
    await fillFields(tester);
    await publish(tester);
    expect(service.creates, 0);
    expect(find.textContaining('gelecekte bir buluşma zamanı'), findsOneWidget);
  });

  testWidgets(
    'Alan hataları ilgili kutuda gösterilir ve ayrı ayrı temizlenir',
    (tester) async {
      await mount(tester, const CreateListingScreen());
      await fillLost(tester);
      service.error = const ListingApiException(
        ApiFailure.http,
        'Geçersiz ilan.',
        statusCode: 400,
        fieldErrors: {
          'request.Baslik': ['Başlığı değiştirin.', 'Başlığı değiştirin.'],
          'Yer': ['Yeri kontrol edin.'],
          'aciklama': ['Açıklamayı genişletin.'],
          'KategoriId': ['Kategori etkin değil.'],
          '': ['Genel uyarı.'],
        },
      );
      await publish(tester);
      expect(find.text('Başlığı değiştirin.'), findsOneWidget);
      expect(find.text('Yeri kontrol edin.'), findsOneWidget);
      expect(find.text('Açıklamayı genişletin.'), findsOneWidget);
      expect(find.text('Kategori etkin değil.'), findsOneWidget);
      expect(find.text('Genel uyarı.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Mavi defter');
      await tester.pumpAndSettle();
      expect(find.text('Başlığı değiştirin.'), findsNothing);
      expect(find.text('Yeri kontrol edin.'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Merkez kütüphane',
      );
      await tester.pumpAndSettle();
      expect(find.text('Yeri kontrol edin.'), findsNothing);
      expect(find.text('Kategori etkin değil.'), findsOneWidget);
    },
  );

  testWidgets('Buluşma tarihi ve diğer form hataları birlikte görünür', (
    tester,
  ) async {
    await mount(tester, CreateListingScreen(ilan: service.items.single));
    service.error = const ListingApiException(
      ApiFailure.http,
      'Form hatası',
      statusCode: 400,
      fieldErrors: {
        'BulusmaTarihi': ['Buluşma saati uygun değil.'],
        'Baslik': ['Başlık uygun değil.'],
      },
    );
    await press(tester, find.text('Değişiklikleri Kaydet'));
    expect(find.text('Buluşma saati uygun değil.'), findsOneWidget);
    expect(find.text('Başlık uygun değil.'), findsOneWidget);
  });

  testWidgets('Kategori yoksa formdan yenilenebilir', (tester) async {
    final lost = service.categories.removeAt(1);
    await listings.load();
    await mount(tester, const CreateListingScreen(initialTur: IlanTuru.kayip));
    expect(find.text('Uygun kategori yok'), findsOneWidget);
    service.categories.add(lost);
    await press(tester, find.text('Kategorileri yenile'));
    expect(find.text('Kategorileri yenile'), findsNothing);
    expect(find.text('Kategori seçin'), findsOneWidget);
  });

  testWidgets(
    'Zaman aşımında taslak kalır ve yeniden yayınlama uyarısı çıkar',
    (tester) async {
      await mount(tester, const CreateListingScreen());
      await fillLost(tester);
      service.error = const ListingApiException(
        ApiFailure.timeout,
        'Zaman aşımı',
      );
      await publish(tester);
      expect(
        find.textContaining('İlanlarım sayfasını kontrol edin'),
        findsOneWidget,
      );
      expect(find.text('Kayıp defter'), findsOneWidget);
      service.error = null;
      await publish(tester);
      expect(service.creates, 1);
      expect(find.text('İlan yayınlandı.'), findsOneWidget);
    },
  );

  testWidgets('401 sonrası oturum kontrolü ilanı kendiliğinden göndermez', (
    tester,
  ) async {
    await mount(tester, const RoleSessionGuard(child: CreateListingScreen()));
    await fillLost(tester);
    service.error = const ListingApiException(
      ApiFailure.http,
      'Oturum geçersiz.',
      statusCode: 401,
    );
    await publish(tester);
    expect(find.text('İlanı Yayınla'), findsNothing);
    service.error = null;
    authService.profilePending = Completer<void>();
    await tester.ensureVisible(find.text('Oturumu doğrula'));
    await tester.tap(find.text('Oturumu doğrula'));
    await tester.pump();
    expect(find.text('Oturum ve rol doğrulanıyor.'), findsOneWidget);
    expect(find.text('Kayıp defter'), findsNothing);
    authService.profilePending!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Kayıp defter'), findsOneWidget);
    expect(service.creates, 0);
    await publish(tester);
    expect(service.creates, 1);
  });

  testWidgets('Doğrulanan hesap değişince önceki ilan taslağı temizlenir', (
    tester,
  ) async {
    await mount(tester, const RoleSessionGuard(child: CreateListingScreen()));
    await fillLost(tester);
    authService.userId = 'other-student';
    await auth.initialize();
    await tester.pumpAndSettle();
    expect(find.text('Kayıp defter'), findsNothing);
    expect(find.text('İlanı Yayınla'), findsOneWidget);
    expect(service.creates, 0);
  });

  testWidgets('Detay ekranı bağlantı döndüğünde tekrar yüklenir', (
    tester,
  ) async {
    service.error = const ListingApiException(
      ApiFailure.connection,
      'Bağlantı yok.',
    );
    await mount(tester, ListingDetailScreen(ilan: service.items.single));
    expect(find.text('Bağlantı yok.'), findsOneWidget);
    service.error = null;
    await press(tester, find.text('Tekrar dene'));
    expect(find.text('API ilanı'), findsOneWidget);
    expect(service.detailsRead, 1);
  });

  testWidgets('Detay 401 sonrası profil doğrulanamazsa içerik açılmaz', (
    tester,
  ) async {
    service.error = const ListingApiException(
      ApiFailure.http,
      'Geçersiz oturum.',
      statusCode: 401,
    );
    await mount(
      tester,
      RoleSessionGuard(child: ListingDetailScreen(ilan: service.items.single)),
    );
    service.error = null;
    authService.profileFails = true;
    await press(tester, find.text('Oturumu doğrula'));
    expect(find.text('Profil doğrulanamadı'), findsOneWidget);
    expect(service.detailsRead, 0);
    authService.profileFails = false;
    await press(tester, find.text('Tekrar dene'));
    expect(find.text('API ilanı'), findsOneWidget);
    expect(service.detailsRead, 1);
  });

  for (final code in [403, 404]) {
    testWidgets('Detay $code hatasında geri dönülebilir', (tester) async {
      service.error = ListingApiException(
        ApiFailure.http,
        'Erişilemiyor.',
        statusCode: code,
      );
      await mount(tester, ListingDetailScreen(ilan: service.items.single));
      expect(find.text('Tekrar dene'), findsNothing);
      await press(tester, find.text('Geri dön'));
      expect(find.text('Ekranı aç'), findsOneWidget);
    });
  }

  testWidgets(
    'Fotoğraf 401 sonrası yeni ilana geçiş doğrulama uyarısını temizler',
    (tester) async {
      await mount(tester, const CreateListingScreen());
      await fillLost(tester);
      await selectPhoto(tester, _testPng);
      photoApi.status = 401;
      await publish(tester);
      expect(find.text('Oturumu doğrula'), findsOneWidget);
      await selectPhoto(tester, _replacementPng);
      expect(find.textContaining('Oturum doğrulanamadı.'), findsOneWidget);
      await press(tester, find.text('Yeni ilana geç'));
      expect(find.text('Oturumu doğrula'), findsNothing);
      expect(find.textContaining('Oturum doğrulanamadı.'), findsNothing);
      expect(find.text('İlanı Yayınla'), findsOneWidget);
      expect(service.creates, 1);
      expect(photoApi.requests, hasLength(1));
    },
  );

  for (final changeType in [true, false]) {
    testWidgets(
      '401 sonrası ${changeType ? 'ilan türü' : 'oturum'} değişince yayınlama geri gelir',
      (tester) async {
        await mount(tester, const CreateListingScreen());
        await fillLost(tester);
        service.error = const ListingApiException(
          ApiFailure.http,
          'Geçersiz oturum.',
          statusCode: 401,
        );
        await publish(tester);
        expect(find.text('Oturumu doğrula'), findsOneWidget);
        service.error = null;
        if (changeType) {
          await press(tester, find.byType(DropdownButtonFormField<IlanTuru>));
          await tester.tap(find.text('Buluntu').last);
        } else {
          listings.setSession(ownerId);
        }
        await tester.pumpAndSettle();
        expect(find.text('Oturumu doğrula'), findsNothing);
        expect(find.textContaining('Oturum doğrulanamadı.'), findsNothing);
        expect(find.text('İlanı Yayınla'), findsOneWidget);
        expect(service.creates, 0);
      },
    );
  }

  testWidgets(
    'Fotoğraf silme 401 sonrası doğrulama silmeyi kendiliğinden tekrarlamaz',
    (tester) async {
      final ilan = Ilan.fromJson({
        ...listingJson(),
        'tur': 'Kayip',
        'kategoriId': 'lost-category',
        'bulusmaTarihi': null,
        'fotografUrl': '/api/ilanlar/$listingId/fotograf',
      });
      service.items = [ilan];
      service.photoBytes = _testPng;
      await listings.load();
      await mount(tester, CreateListingScreen(ilan: ilan));
      final remove = find.text('Kayıtlı fotoğrafı kaldır');
      photoApi.status = 401;
      await press(tester, remove);
      await press(tester, find.text('Kaldır'));
      expect(find.text('Oturumu doğrula'), findsOneWidget);
      expect(find.text('Kayıtlı fotoğraf'), findsOneWidget);
      expect(listings.ilanlar.single.fotografUrl, isNotNull);
      photoApi.status = 204;
      await press(tester, find.text('Oturumu doğrula'));
      expect(photoApi.requests, hasLength(1));
      expect(find.text('Değişiklikleri Kaydet'), findsOneWidget);
      await press(tester, remove);
      await press(tester, find.text('Kaldır'));
      expect(photoApi.requests.map((r) => r.method), ['DELETE', 'DELETE']);
      expect(listings.ilanlar.single.fotografUrl, isNull);
    },
  );

  for (final back in [false, true]) {
    testWidgets(
      'Şikâyet 409 sonrası ${back ? 'geri' : 'kapat'} ile detayda tekrar gönderilemez',
      (tester) async {
        authService.userId = 'another-student';
        await auth.initialize();
        final complaints = _Complaints();
        await mount(
          tester,
          ListingDetailScreen(ilan: service.items.single),
          complaints: complaints,
        );
        await press(
          tester,
          find.widgetWithText(OutlinedButton, 'İlanı Şikâyet Et'),
        );
        await tester.enterText(find.byType(TextFormField), 'Yanıltıcı ilan.');
        await tester.tap(find.text('Gönder'));
        await tester.pump();
        complaints.responses.single.completeError(
          const ApiException(
            ApiFailure.http,
            'Şikâyet zaten var.',
            statusCode: 409,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Şikâyet zaten var.'), findsOneWidget);
        expect(find.text('Gönder'), findsNothing);
        if (back) {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        } else {
          await press(tester, find.text('Kapat'));
        }
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('İlanı Şikâyet Et'), findsNothing);
        expect(
          find.text('Bu ilan için daha önce bir şikâyet gönderdiniz.'),
          findsOneWidget,
        );
        expect(find.text('Şikâyetiniz incelemeye gönderildi.'), findsNothing);
        expect(complaints.requests, hasLength(1));
      },
    );
  }

  testWidgets('Sunucu hatası formu ve girilmiş bilgileri korur', (
    tester,
  ) async {
    await mount(tester, const CreateListingScreen());
    await fillLost(tester);
    service.error = const ListingApiException(
      ApiFailure.http,
      'Kategori bulunamadı.',
      statusCode: 400,
    );
    await publish(tester);
    expect(find.text('Kategori bulunamadı.'), findsOneWidget);
    expect(find.text('Kayıp defter'), findsOneWidget);
    expect(find.byType(CreateListingScreen), findsOneWidget);
    expect(listings.ilanlar.length, 1);
  });

  testWidgets('Düzenleme sunucu yanıtını listeye yansıtır ve geri döner', (
    tester,
  ) async {
    await mount(tester, CreateListingScreen(ilan: service.items.single));
    await tester.enterText(
      find.byType(TextFormField).first,
      'Güncellenen ilan',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    final button = find.widgetWithText(ElevatedButton, 'Değişiklikleri Kaydet');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(service.savedRequest!.baslik, 'Güncellenen ilan');
    expect(listings.ilanlar.single.baslik, 'Güncellenen ilan');
    expect(find.text('Ekranı aç'), findsOneWidget);
  });

  testWidgets('Düzenleme ekranı doğrudan fotoğraf adresini kullanır', (
    tester,
  ) async {
    const url =
        'https://example.com/storage/v1/object/sign/ilan-fotograflari/defter.png'
        '?token=test-token';
    final ilan = service.items.single.copyWith(
      tur: IlanTuru.buluntu,
      kategoriId: 'found-category',
      fotografUrl: url,
      clearBulusmaTarihi: true,
    );
    service.items = [ilan];

    await mount(tester, CreateListingScreen(ilan: ilan));

    expect(tester.widget<ListingPhoto>(find.byType(ListingPhoto)).url, url);
    expect(photoApi.requests, isEmpty);
  });

  testWidgets('Detay API den okunur; sahibine düzenleme ve silme gösterilir', (
    tester,
  ) async {
    await mount(tester, ListingDetailScreen(ilan: service.items.single));
    expect(service.detailsRead, 1);
    expect(find.text('İlanı Düzenle'), findsOneWidget);
    expect(find.text('İlanı Sil'), findsOneWidget);
    expect(find.text('Yer: Kampüs'), findsOneWidget);
  });

  testWidgets('Durum değişikliği onay ister ve kendi düğmesinde yüklenir', (
    tester,
  ) async {
    final lost = service.items.single.copyWith(
      tur: IlanTuru.kayip,
      clearBulusmaTarihi: true,
    );
    service.items = [lost];
    await mount(tester, ListingDetailScreen(ilan: lost));

    const resolveLabel = 'Çözüldü olarak işaretle';
    const reopenLabel = 'Yeniden aktif et';
    Future<void> openConfirmation(String label) async {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> confirm(String label) async {
      await tester.tap(find.widgetWithText(TextButton, label));
      await tester.pump();
    }

    await openConfirmation(resolveLabel);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(service.items.single.durum, IlanDurumu.aktif);

    final pending = service.pendingStatusChange = Completer<void>();
    await openConfirmation(resolveLabel);
    await confirm(resolveLabel);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AppButton &&
            widget.label == resolveLabel &&
            widget.isLoading,
      ),
      findsOneWidget,
    );
    expect(find.text('İlanı Sil'), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'İlanı Sil'),
          )
          .onPressed,
      isNull,
    );
    pending.complete();
    await tester.pumpAndSettle();
    expect(listings.ilanlar.single.durum, IlanDurumu.cozuldu);

    await openConfirmation(reopenLabel);
    await confirm(reopenLabel);
    await tester.pumpAndSettle();
    expect(listings.ilanlar.single.durum, IlanDurumu.aktif);
    expect(find.text(resolveLabel), findsOneWidget);
  });

  testWidgets('409 durum çakışması güncel ilanı yeniden yükler', (
    tester,
  ) async {
    final lost = service.items.single.copyWith(
      tur: IlanTuru.kayip,
      clearBulusmaTarihi: true,
    );
    service.items = [lost];
    await mount(tester, ListingDetailScreen(ilan: lost));

    const resolveLabel = 'Çözüldü olarak işaretle';
    final action = find.text(resolveLabel);
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    final pending = service.pendingStatusChange = Completer<void>();
    await tester.tap(find.widgetWithText(TextButton, resolveLabel));
    await tester.pump();

    service.items = [lost.copyWith(durum: IlanDurumu.cozuldu)];
    const message = 'İlan bu durum değişikliğine uygun değil.';
    pending.completeError(
      const ListingApiException(ApiFailure.http, message, statusCode: 409),
    );
    await tester.pumpAndSettle();

    expect(service.detailsRead, 2);
    expect(find.text(message), findsOneWidget);
    expect(find.text('Yeniden aktif et'), findsOneWidget);
    expect(find.text(resolveLabel), findsNothing);
  });

  testWidgets('Harici fotoğraf yüklenmezse ilan kartı görünür kalır', (
    tester,
  ) async {
    const photoUrl = 'https://example.com/test-listing.jpg';
    final ilan = Ilan.fromJson({...listingJson(), 'fotografUrl': photoUrl});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListingCard(ilan: ilan, onTap: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<ListingPhoto>(find.byType(ListingPhoto)).url,
      photoUrl,
    );
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(find.text(ilan.baslik), findsOneWidget);
  });

  testWidgets('Kart ve detay korumalı fotoğrafı bir kez indirir', (
    tester,
  ) async {
    final ilan = Ilan.fromJson({
      ...listingJson(),
      'fotografUrl': '/api/ilanlar/$listingId/fotograf',
    });
    service.items = [ilan];
    service.photoBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGD4DwABBAEAX+XDSwAAAABJRU5ErkJggg==',
    );
    final photo = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is ResizeImage &&
          (widget.image as ResizeImage).imageProvider is MemoryImage,
    );

    await mount(tester, ListingDetailScreen(ilan: ilan));
    expect(photo, findsOneWidget);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: listings,
        child: MaterialApp(
          home: Scaffold(
            body: ListingCard(ilan: ilan, onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(photo, findsOneWidget);
    final resized = tester.widget<Image>(photo).image as ResizeImage;
    expect(resized.width, 840);
    expect(resized.height, 840);
    expect(service.photosRead, 1);

    listings.setSession(authService.userId);
    await tester.pumpAndSettle();
    expect(photo, findsOneWidget);
    expect(service.photosRead, 2);
  });

  test(
    'Eşzamanlı istekler birleşir ve başarısız fotoğraf tekrar istenebilir',
    () async {
      service.error = StateError('Fotoğraf geçici olarak alınamadı.');
      final first = listings.getListingPhoto(listingId);
      final second = listings.getListingPhoto(listingId);
      expect(identical(first, second), isTrue);
      await expectLater(first, throwsStateError);
      expect(service.photosRead, 1);

      service.error = null;
      service.photoBytes = base64Decode('AQID');
      expect(await listings.getListingPhoto(listingId), [1, 2, 3]);
      expect(service.photosRead, 2);
    },
  );

  test(
    'Fotoğraf kaldırılıp yenisi yüklendiğinde önbellekteki eski baytlar temizlenir',
    () async {
      const url = '/api/ilanlar/$listingId/fotograf';
      final ilan = Ilan.fromJson({
        ...listingJson(),
        'tur': 'Kayip',
        'kategoriId': 'lost-category',
        'bulusmaTarihi': null,
        'fotografUrl': url,
      });
      service.items = [ilan];
      await listings.load();
      service.photoBytes = _testPng;

      // İlk okuma önbelleğe (_photos) yazılır
      expect(await listings.getListingPhoto(listingId), _testPng);
      expect(service.photosRead, 1);

      // Mevcut fotoğraf kaldırılıp yeni fotoğraf aynı URL ile yüklenir
      photoApi.status = 204;
      await listings.removeListingPhoto(listingId);

      final replacement = await photo_selection.ListingPhoto.read(
        XFile.fromData(_replacementPng),
      );
      photoApi.status = 201;
      photoApi.body = {'fotografUrl': url};
      await listings.uploadListingPhoto(listingId, replacement);

      // Önbellek temizlendiği için eski _testPng yerine yeni _replacementPng okunur
      service.photoBytes = _replacementPng;
      expect(await listings.getListingPhoto(listingId), _replacementPng);
      expect(service.photosRead, 2);
    },
  );

  testWidgets('İkinci hesap başkasının ilanında sahip düğmelerini görmez', (
    tester,
  ) async {
    authService.userId = '00000000-0000-0000-0000-000000000002';
    await auth.initialize();
    await mount(tester, ListingDetailScreen(ilan: service.items.single));
    expect(find.text('İlanı Düzenle'), findsNothing);
    expect(find.text('İlanı Sil'), findsNothing);
  });

  testWidgets(
    '404 detay hatasında eski içerik ve sahip düğmeleri gösterilmez',
    (tester) async {
      final stale = service.items.single;
      service.error = const ListingApiException(
        ApiFailure.http,
        'İlan bulunamadı.',
        statusCode: 404,
      );
      await mount(tester, ListingDetailScreen(ilan: stale));
      expect(find.text('İlan bulunamadı.'), findsOneWidget);
      expect(find.text('API ilanı'), findsNothing);
      expect(find.text('İlanı Sil'), findsNothing);
      expect(listings.ilanlar, isEmpty);
    },
  );

  testWidgets('Silme iptal edilince kayıt kalır; onaydan sonra kaldırılır', (
    tester,
  ) async {
    await mount(tester, ListingDetailScreen(ilan: service.items.single));
    await tester.tap(find.text('İlanı Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(service.deletes, 0);
    await tester.tap(find.text('İlanı Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(service.deletes, 1);
    expect(listings.ilanlar, isEmpty);
    expect(find.text('Ekranı aç'), findsOneWidget);
  });

  testWidgets('403 silme hatası kayıt ve detay ekranını korur', (tester) async {
    await mount(tester, ListingDetailScreen(ilan: service.items.single));
    service.error = const ListingApiException(
      ApiFailure.http,
      'Bu işlem için yetkiniz yok.',
      statusCode: 403,
    );
    await tester.tap(find.text('İlanı Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sil'));
    await tester.pumpAndSettle();
    expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
    expect(find.byType(ListingDetailScreen), findsOneWidget);
    expect(listings.ilanlar.length, 1);
  });
}
