import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fixcampus_mobile/core/network/api_client.dart';
import 'package:fixcampus_mobile/main.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/providers/auth_provider.dart';
import 'package:fixcampus_mobile/providers/listings_provider.dart';
import 'package:fixcampus_mobile/routes/app_routes.dart';
import 'package:fixcampus_mobile/screens/admin/admin_panel_screen.dart';
import 'package:fixcampus_mobile/screens/auth/login_screen.dart';
import 'package:fixcampus_mobile/screens/listings/create_listing_screen.dart';
import 'package:fixcampus_mobile/screens/listings/listing_detail_screen.dart';
import 'package:fixcampus_mobile/screens/listings/listing_search_screen.dart';
import 'package:fixcampus_mobile/screens/shell/main_shell_screen.dart';
import 'package:fixcampus_mobile/services/admin_service.dart';
import 'package:fixcampus_mobile/services/api_exception.dart';
import 'package:fixcampus_mobile/services/auth_service.dart';
import 'package:fixcampus_mobile/services/complaint_service.dart';
import 'package:fixcampus_mobile/services/listing_photo_selection.dart'
    as photo_selection;
import 'package:fixcampus_mobile/services/listing_photos_service.dart';
import 'package:fixcampus_mobile/services/listings_service.dart';
import 'package:fixcampus_mobile/services/local_profile_storage.dart';
import 'package:fixcampus_mobile/widgets/listing_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'listings_service_test.dart' show ListingsAdapter;
import 'support/listings_fakes.dart';
import 'week7_admin_panel_test.dart' show FakeAdminService;

final _validPngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4xcDwHwAE7AH6dJkNrQAAAABJRU5ErkJggg==',
);

const _studentOneId = ownerId;
const _studentTwoId = '00000000-0000-0000-0000-000000000002';
const _adminId = '00000000-0000-0000-0000-000000000099';

class _RehearsalAuthService implements AuthService {
  _RehearsalAuthService({
    required this.profile,
    this.hasSession = false,
  });

  @override
  bool hasSession;

  Profil profile;

  final events = StreamController<void>.broadcast(sync: true);

  @override
  String? get email => hasSession ? '${profile.id}@ogr.edu.tr' : null;

  @override
  Stream<void> get changes => events.stream;

  @override
  Future<Profil> loadProfile() async => profile;

  @override
  Future<Profil> saveProfile(
    String name, {
    String? bolum,
    String? sinif,
  }) async {
    profile = Profil(
      id: profile.id,
      adSoyad: name.trim(),
      rol: profile.rol,
      bolum: bolum ?? profile.bolum,
      sinif: sinif ?? profile.sinif,
      olusturulmaTarihi: profile.olusturulmaTarihi,
    );
    return profile;
  }

  @override
  Future<void> signIn(String email, String password) async {
    hasSession = true;
  }

  @override
  Future<void> signUp(String name, String email, String password) async {
    hasSession = true;
  }

  @override
  Future<void> signOut() async {
    hasSession = false;
    events.add(null);
  }
}

class _RehearsalListingsService extends FakeListingsService {
  List<ListingParticipant> participants = const [
    (
      adSoyad: 'Elif Demir',
      bolum: 'Yazılım Mühendisliği',
      sinif: '2. Sınıf',
    ),
  ];

  @override
  Future<List<ListingParticipant>> getParticipants(String id) async {
    check();
    return participants;
  }
}

class _RehearsalComplaintService implements ComplaintService {
  final Set<String> submittedListingIds = {};
  final List<(String listingId, String reason)> submissions = [];

  @override
  Future<void> submit({
    required String listingId,
    required String reason,
  }) async {
    submissions.add((listingId, reason));
    if (!submittedListingIds.add(listingId)) {
      throw const ApiException(
        ApiFailure.http,
        'Bu ilan için daha önce bir şikâyet gönderdiniz.',
        statusCode: 409,
      );
    }
  }
}

Profil _studentProfile(String id, String name) => Profil(
  id: id,
  adSoyad: name,
  rol: KullaniciRolu.ogrenci,
  bolum: 'Bilgisayar Mühendisliği',
  sinif: '3. Sınıf',
  olusturulmaTarihi: DateTime.utc(2026, 10, 1),
);

Profil _adminProfile() => Profil(
  id: _adminId,
  adSoyad: 'Kampüs Yöneticisi',
  rol: KullaniciRolu.yonetici,
  bolum: 'Yönetim',
  sinif: 'Mezun',
  olusturulmaTarihi: DateTime.utc(2026, 10, 1),
);

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR', null));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalProfileStorage.resetMemoryForTest();
  });

  group('Hafta 9 — Final Gösterimi Mobil Kontrol Provası', () {
    testWidgets(
      'Senaryo 1: Temiz açılış, giriş, profil güncelleme, yeniden açılışta oturum ve çıkış',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final authService = _RehearsalAuthService(
          profile: _studentProfile(_studentOneId, 'Emre Kaya'),
          hasSession: false,
        );
        addTearDown(authService.events.close);
        final listingsService = _RehearsalListingsService();
        final adminService = FakeAdminService(listingsService: listingsService);
        final complaints = _RehearsalComplaintService();

        await tester.pumpWidget(
          FixCampusApp(
            authService: authService,
            listingsService: listingsService,
            adminService: adminService,
            complaintService: complaints,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LoginScreen), findsOneWidget);

        // E-posta ve parola girip Android klavyesindeki Done aksiyonuyla giriş yap.
        await tester.enterText(
          find.byType(TextField).at(0),
          '2304163311@ogr.edu.tr',
        );
        await tester.enterText(find.byType(TextField).at(1), '12345678');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(find.byType(MainShellScreen), findsOneWidget);

        // Profil sekmesinde ad soyad güncelle.
        await tester.tap(find.text('Profil').last);
        await tester.pumpAndSettle();
        expect(find.text('Emre Kaya'), findsOneWidget);

        await tester.tap(find.text('Profili düzenle'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Emre Kaya Güncel');
        await tester.tap(find.text('Kaydet'));
        await tester.pumpAndSettle();
        expect(find.text('Emre Kaya Güncel'), findsOneWidget);

        // Uygulamayı yeniden başlatınca aktif oturum korunur.
        await tester.pumpWidget(
          FixCampusApp(
            key: const ValueKey('restarted-app'),
            authService: authService,
            listingsService: listingsService,
            adminService: adminService,
            complaintService: complaints,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(MainShellScreen), findsOneWidget);

        // Profil sekmesinden çıkış yapılınca LoginScreen'e dönülür.
        await tester.tap(find.text('Profil').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Çıkış yap'));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Senaryo 2: Sosyal buluşma ve fotoğraflı Kayıp/Buluntu ilanı oluşturma',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final authService = _RehearsalAuthService(
          profile: _studentProfile(_studentOneId, 'Emre Kaya'),
          hasSession: true,
        );
        final auth = AuthProvider(service: authService);
        await auth.initialize();
        addTearDown(() async {
          auth.dispose();
          await authService.events.close();
        });

        final listingsService = _RehearsalListingsService()..items = [];
        final photoAdapter = ListingsAdapter()
          ..status = 200
          ..body = {'fotografUrl': '/api/ilanlar/new-id/fotograf'};
        final photoDio = Dio(BaseOptions(baseUrl: 'https://api.example.test'))
          ..httpClientAdapter = photoAdapter;
        final listings = ListingsProvider(
          service: listingsService,
          photoService: ListingPhotosService(
            ApiClient(dio: photoDio, tokenProvider: () => 'student-token'),
          ),
        );
        await listings.load();
        addTearDown(() {
          listings.dispose();
          photoDio.close();
        });

        // 1) Sosyal buluşma oluşturma
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
            ],
            child: MaterialApp(
              home: CreateListingScreen(
                nowProvider: () => DateTime(2026, 12, 23, 10, 0),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Final Öncesi Algoritma Çalışması',
        );
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Spor').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Merkez Kütüphane'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField).at(2),
          'Kütüphane 2. kat çalışma masasında buluşuyoruz.',
        );
        await tester.scrollUntilVisible(
          find.text('+2 Saat Sonra'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('+2 Saat Sonra'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('İlanı Yayınla'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('İlanı Yayınla'));
        await tester.pumpAndSettle();

        expect(listingsService.creates, 1);
        expect(listings.radarListings, hasLength(1));

        // 2) Fotoğraflı Buluntu ilanı oluşturma
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
            ],
            child: const MaterialApp(
              key: ValueKey('create-buluntu-app'),
              home: CreateListingScreen(initialTur: IlanTuru.buluntu),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Mavi Öğrenci Kartı Bulundu',
        );
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Elektronik').last);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'Yemekhane Girişi',
        );
        await tester.enterText(
          find.byType(TextFormField).at(2),
          'Güvenlik masasına teslim edildi.',
        );

        await tester.scrollUntilVisible(
          find.byType(ListingPhotoPicker),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        final selectedPhoto = await tester.runAsync(
          () => photo_selection.ListingPhoto.read(
            XFile.fromData(_validPngBytes, name: 'kart.png'),
          ),
        );
        expect(selectedPhoto, isNotNull);
        tester
            .widget<ListingPhotoPicker>(find.byType(ListingPhotoPicker))
            .onChanged(selectedPhoto);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        await tester.scrollUntilVisible(
          find.text('İlanı Yayınla'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('İlanı Yayınla'));
        await tester.pumpAndSettle();

        expect(listingsService.creates, 2);
        expect(photoAdapter.requests, hasLength(1));
        expect(photoAdapter.requests.single.method, 'POST');
      },
    );

    testWidgets(
      'Senaryo 3 & 4: İkinci öğrenci arama/katılım/şikâyet (204 ve 409) ile ilan sahibi yönetimi',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final authService = _RehearsalAuthService(
          profile: _studentProfile(_studentTwoId, 'Elif Demir'),
          hasSession: true,
        );
        final auth = AuthProvider(service: authService);
        await auth.initialize();
        addTearDown(() async {
          auth.dispose();
          await authService.events.close();
        });

        final socialListing = Ilan.fromJson({
          ...listingJson(id: 'social-1', title: 'Kampüs Kahve Buluşması'),
          'sahipId': _studentOneId,
          'tur': 'Sosyal',
          'kategoriId': categoryId,
          'katilimciSayisi': 1,
        });
        final lostListing = Ilan.fromJson({
          ...listingJson(id: 'lost-1', title: 'Kayıp Siyah Şemsiye'),
          'sahipId': _studentOneId,
          'tur': 'Kayip',
          'kategoriId': 'lost-category',
          'kategori': 'Elektronik',
          'bulusmaTarihi': null,
        });
        final listingsService = _RehearsalListingsService()
          ..items = [socialListing, lostListing];
        final listings = ListingsProvider(service: listingsService);
        await listings.load();
        addTearDown(listings.dispose);

        final complaints = _RehearsalComplaintService();

        // İkinci öğrenci: Arama ekranında filtreleme
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
              Provider<ComplaintService?>.value(value: complaints),
            ],
            child: const MaterialApp(home: ListingSearchScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Kampüs Kahve Buluşması'), findsOneWidget);
        expect(find.text('Kayıp Siyah Şemsiye'), findsOneWidget);

        await tester.tap(find.text('Kayıp').first);
        await tester.pumpAndSettle();
        expect(find.text('Kayıp Siyah Şemsiye'), findsOneWidget);
        expect(find.text('Kampüs Kahve Buluşması'), findsNothing);

        // İkinci öğrenci: Sosyal buluşmada Geliyorum / Geri Al + Şikâyet (204)
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
              Provider<ComplaintService?>.value(value: complaints),
            ],
            child: MaterialApp(home: ListingDetailScreen(ilan: socialListing)),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(find.text('Geliyorum'), 200);
        await tester.tap(find.text('Geliyorum'));
        await tester.pumpAndSettle();
        expect(find.text('Katılımı Geri Al'), findsOneWidget);
        expect(find.text('Katılımcı sayısı: 2'), findsOneWidget);

        await tester.tap(find.text('Katılımı Geri Al'));
        await tester.pumpAndSettle();
        expect(find.text('Geliyorum'), findsOneWidget);
        expect(find.text('Katılımcı sayısı: 1'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('İlanı Şikâyet Et'), 200);
        await tester.tap(find.text('İlanı Şikâyet Et'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextFormField),
          'Yanıltıcı buluşma saati belirtilmiş.',
        );
        await tester.tap(find.text('Gönder'));
        await tester.pumpAndSettle();
        expect(complaints.submissions, hasLength(1));
        expect(
          find.text('Şikâyetiniz incelemeye gönderildi.'),
          findsWidgets,
        );

        // Aynı ilanı yeniden açıp tekrar şikâyet gönderince 409 kilidi devreye girer.
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
              Provider<ComplaintService?>.value(value: complaints),
            ],
            child: MaterialApp(
              key: const ValueKey('reopen-detail'),
              home: ListingDetailScreen(ilan: socialListing),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('İlanı Şikâyet Et'), 200);
        await tester.tap(find.text('İlanı Şikâyet Et'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'Tekrar bildirim');
        await tester.tap(find.text('Gönder'));
        await tester.pumpAndSettle();
        expect(
          find.text('Bu ilan için daha önce bir şikâyet gönderdiniz.'),
          findsOneWidget,
        );
        expect(find.text('Gönder'), findsNothing);

        // İlan sahibi (Öğrenci 1): kendi ilanında şikâyet düğmesi gizli,
        // katılımcı listesi görünür, kayıp ilanda Çözüldü/Yeniden aktif ve Sil çalışır.
        authService.profile = _studentProfile(_studentOneId, 'Emre Kaya');
        await auth.initialize();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
              Provider<ComplaintService?>.value(value: complaints),
            ],
            child: MaterialApp(
              key: const ValueKey('owner-social'),
              home: ListingDetailScreen(ilan: socialListing),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('İlanı Şikâyet Et'), findsNothing);

        await tester.scrollUntilVisible(
          find.textContaining('Katılımcı sayısı:'),
          200,
        );
        await tester.tap(find.textContaining('Katılımcı sayısı:'));
        await tester.pumpAndSettle();
        expect(find.text('Elif Demir'), findsOneWidget);
        await tester.tap(find.text('Kapat'));
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
              Provider<ComplaintService?>.value(value: complaints),
            ],
            child: MaterialApp(
              key: const ValueKey('owner-lost'),
              home: ListingDetailScreen(ilan: lostListing),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Çözüldü olarak işaretle'),
          200,
        );
        await tester.tap(find.text('Çözüldü olarak işaretle'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Çözüldü olarak işaretle'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Yeniden aktif et'), findsOneWidget);

        await tester.tap(find.text('Yeniden aktif et'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Yeniden aktif et'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Çözüldü olarak işaretle'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('İlanı Sil'), 200);
        await tester.tap(find.text('İlanı Sil'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sil'));
        await tester.pumpAndSettle();
        expect(listingsService.deletes, 1);
      },
    );

    testWidgets(
      'Senaryo 5: Öğrenci panel erişimi reddedilir; Yönetici Radar menüsünden şikâyet kapatır, ilanı gizler ve kategori yönetir',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final authService = _RehearsalAuthService(
          profile: _studentProfile(_studentOneId, 'Emre Kaya'),
          hasSession: true,
        );
        final auth = AuthProvider(service: authService);
        await auth.initialize();
        addTearDown(() async {
          auth.dispose();
          await authService.events.close();
        });

        final listingsService = _RehearsalListingsService();
        final listings = ListingsProvider(service: listingsService);
        await listings.load();
        addTearDown(listings.dispose);

        final adminService = FakeAdminService(listingsService: listingsService);
        adminService.complaints.add(
          AdminComplaint(
            id: 'comp-hide',
            ilanId: listingId,
            ilanBaslik: 'Uygunsuz İçerikli İlan',
            ilanTur: IlanTuru.sosyal,
            ilanDurum: IlanDurumu.aktif,
            ilanSahibi: 'Emre Kaya',
            bildirenAdSoyad: 'Elif Demir',
            neden: 'Spam ve uygunsuz bağlantı.',
            durum: SikayetDurumu.bekliyor,
            olusturulmaTarihi: DateTime.utc(2026, 12, 22, 12, 0),
          ),
        );

        // Öğrenci yönetici rotasına erişemez.
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
              Provider<AdminService?>.value(value: adminService),
            ],
            child: MaterialApp(
              onGenerateRoute: AppRoutes.onGenerateRoute,
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.adminPanel),
                    child: const Text('Paneli Dene'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Paneli Dene'));
        await tester.pumpAndSettle();
        expect(find.textContaining('yönetici yetkisi gerekir'), findsOneWidget);

        // Yönetici Radar açılış menüsünden Yönetici Panelini açar.
        authService.profile = _adminProfile();
        await auth.initialize();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: listings),
              Provider<AdminService?>.value(value: adminService),
            ],
            child: const MaterialApp(
              key: ValueKey('admin-radar-shell'),
              onGenerateRoute: AppRoutes.onGenerateRoute,
              home: MainShellScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Bildirimler ve menü'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Yönetici Paneli'));
        await tester.pumpAndSettle();

        expect(find.byType(AdminPanelScreen), findsOneWidget);
        expect(find.text('Kütüphane Önü Buluşması'), findsOneWidget);

        // 1. şikâyeti kapat (gizle: false)
        await tester.tap(
          find.byKey(const ValueKey('admin_close_complaint_comp-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('admin_confirm_close_comp-1')),
        );
        await tester.pumpAndSettle();

        // 2. şikâyette uygunsuz ilanı gizle (gizle: true -> akıştan kalkar)
        expect(listings.ilanlar, hasLength(1));
        await tester.tap(
          find.byKey(const ValueKey('admin_hide_listing_comp-hide')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('admin_confirm_hide_comp-hide')),
        );
        await tester.pumpAndSettle();
        expect(listings.ilanlar, isEmpty);

        // Kategoriler sekmesinde yeni kategori ekle.
        await tester.tap(find.byKey(const ValueKey('admin_tab_categories')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('admin_add_category_button')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('admin_category_name_field')),
          'Final Etkinlikleri',
        );
        await tester.tap(
          find.byKey(const ValueKey('admin_category_submit_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Final Etkinlikleri'), findsOneWidget);
      },
    );

    testWidgets(
      'Senaryo 6: Eksik argümanlı ve bilinmeyen rotalar çökmeden hata ekranı gösterir',
      (tester) async {
        for (final route in const [
          AppRoutes.editListing,
          AppRoutes.listingDetail,
          '/tanimsiz-rota',
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('route-check-$route'),
              onGenerateRoute: AppRoutes.onGenerateRoute,
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.pushNamed(context, route),
                    child: const Text('Rota Aç'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Rota Aç'));
          await tester.pumpAndSettle();
          expect(find.text('Hata'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test(
      'AndroidManifest izinleri ve Android 11+ harita <queries> tanımları eksiksizdir',
      () {
        final manifest = File(
          'android/app/src/main/AndroidManifest.xml',
        ).readAsStringSync();
        expect(manifest, contains('android.permission.INTERNET'));
        expect(manifest, contains('android.permission.CAMERA'));
        expect(manifest, contains('android.permission.READ_MEDIA_IMAGES'));
        expect(manifest, contains('android:usesCleartextTraffic="true"'));
        expect(manifest, contains('<queries>'));
        expect(manifest, contains('android:scheme="https"'));
        expect(manifest, contains('android:scheme="geo"'));
      },
    );
  });
}
