import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/providers/auth_provider.dart';
import 'package:fixcampus_mobile/providers/listings_provider.dart';
import 'package:fixcampus_mobile/screens/listings/create_listing_screen.dart';
import 'package:fixcampus_mobile/screens/listings/listing_detail_screen.dart';
import 'package:fixcampus_mobile/services/api_exception.dart';
import 'package:fixcampus_mobile/services/complaint_service.dart';
import 'package:fixcampus_mobile/services/listings_service.dart';
import 'package:fixcampus_mobile/services/local_profile_storage.dart';
import 'package:fixcampus_mobile/widgets/app_button.dart';
import 'package:fixcampus_mobile/widgets/listing_card.dart';
import 'package:fixcampus_mobile/widgets/listing_photo.dart';

import 'auth_provider_test.dart' show FakeAuthService;
import 'support/listings_fakes.dart';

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

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalProfileStorage.resetMemoryForTest();
    authService = FakeAuthService()..hasSession = true;
    auth = AuthProvider(service: authService);
    await auth.initialize();
    service = FakeListingsService();
    listings = ListingsProvider(service: service);
    await listings.load();
  });
  tearDown(() async {
    auth.dispose();
    listings.dispose();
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

  Future<void> publish(WidgetTester tester) async {
    final button = find.widgetWithText(ElevatedButton, 'İlanı Yayınla');
    await tester.ensureVisible(button);
    await tester.tap(button);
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
