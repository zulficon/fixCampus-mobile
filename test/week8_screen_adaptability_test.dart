import 'dart:async';

import 'package:fixcampus_mobile/main.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/providers/auth_provider.dart';
import 'package:fixcampus_mobile/providers/listings_provider.dart';
import 'package:fixcampus_mobile/routes/app_routes.dart';
import 'package:fixcampus_mobile/screens/admin/admin_panel_screen.dart';
import 'package:fixcampus_mobile/screens/auth/login_screen.dart';
import 'package:fixcampus_mobile/screens/auth/register_screen.dart';
import 'package:fixcampus_mobile/screens/listings/create_listing_screen.dart';
import 'package:fixcampus_mobile/screens/listings/listing_detail_screen.dart';
import 'package:fixcampus_mobile/screens/listings/listing_search_screen.dart';
import 'package:fixcampus_mobile/screens/listings/my_listings_screen.dart';
import 'package:fixcampus_mobile/screens/shell/main_shell_screen.dart';
import 'package:fixcampus_mobile/screens/splash/splash_screen.dart';
import 'package:fixcampus_mobile/services/admin_service.dart';
import 'package:fixcampus_mobile/services/auth_service.dart';
import 'package:fixcampus_mobile/services/complaint_service.dart';
import 'package:fixcampus_mobile/services/local_profile_storage.dart';
import 'package:fixcampus_mobile/widgets/pagination_controls.dart';
import 'package:fixcampus_mobile/widgets/responsive_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/listings_fakes.dart';
import 'week7_admin_panel_test.dart' show FakeAdminService;

class _ResponsiveAuthService implements AuthService {
  @override
  bool hasSession = true;

  @override
  String? get email => hasSession ? 'berke@ogrenci.ankara.edu.tr' : null;

  final events = StreamController<void>.broadcast(sync: true);

  Profil profile = Profil(
    id: ownerId,
    adSoyad: 'Berke Mahmut Acar',
    rol: KullaniciRolu.yonetici,
    bolum: 'Bilgisayar Mühendisliği',
    sinif: 'Yüksek Lisans / Doktora',
    olusturulmaTarihi: DateTime.utc(2026, 10, 1),
  );

  @override
  Stream<void> get changes => events.stream;

  @override
  Future<Profil> loadProfile() async => profile;

  @override
  Future<Profil> saveProfile(String name, {String? bolum, String? sinif}) async {
    profile = Profil(
      id: profile.id,
      adSoyad: name,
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

class _NoopComplaintService implements ComplaintService {
  @override
  Future<void> submit({required String listingId, required String reason}) async {}
}

class _ViewportCase {
  const _ViewportCase(this.name, this.size, {this.textScale = 1.0});

  final String name;
  final Size size;
  final double textScale;
}

const _viewports = [
  _ViewportCase('küçük telefon (320x568)', Size(320, 568)),
  _ViewportCase('standart Android (360x640)', Size(360, 640)),
  _ViewportCase('yatay telefon (640x360)', Size(640, 360)),
  _ViewportCase('tablet (768x1024)', Size(768, 1024)),
  _ViewportCase('büyük yazı tipi 1.35x (360x640)', Size(360, 640), textScale: 1.35),
];

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR', null));

  late _ResponsiveAuthService authService;
  late AuthProvider auth;
  late FakeListingsService listingsService;
  late ListingsProvider listings;
  late FakeAdminService adminService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalProfileStorage.resetMemoryForTest();
    authService = _ResponsiveAuthService();
    auth = AuthProvider(service: authService);
    await auth.initialize();

    listingsService = FakeListingsService();
    listingsService.items = [
      for (var i = 1; i <= 12; i++)
        Ilan.fromJson({
          ...listingJson(
            id: '20000000-0000-0000-0000-${i.toString().padLeft(12, '0')}',
            title: i.isEven
                ? 'Kütüphane Önü Algoritma Çalışma Buluşması #$i'
                : 'Mühendislik Kantininde Kayıp Kulaklık #$i',
          ),
          'tur': i.isEven ? 'Sosyal' : 'Kayip',
          'kategoriId': i.isEven ? categoryId : 'lost-category',
          'kategori': i.isEven ? 'Spor' : 'Elektronik',
          'bulusmaTarihi': i.isEven ? '2030-12-20T15:30:00Z' : null,
          'katilimciSayisi': i,
        }),
    ];
    listings = ListingsProvider(service: listingsService);
    await listings.load();
    await listings.loadMyListings();

    adminService = FakeAdminService(listingsService: listingsService);
  });

  tearDown(() async {
    auth.dispose();
    listings.dispose();
    await authService.events.close();
  });

  Future<void> pumpResponsive(
    WidgetTester tester,
    _ViewportCase viewport,
    Widget child,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.binding.setSurfaceSize(viewport.size);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: listings),
          Provider<AdminService?>.value(value: adminService),
          Provider<ComplaintService?>.value(value: _NoopComplaintService()),
        ],
        child: MaterialApp(
          onGenerateRoute: AppRoutes.onGenerateRoute,
          builder: (context, home) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(viewport.textScale),
            ),
            child: home ?? const SizedBox.shrink(),
          ),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  group('ResponsiveLayout sınıflandırması', () {
    test('Dar, standart, geniş ve kısa yatay ekranları doğru ayırır', () {
      const compact = ResponsiveLayout(size: Size(320, 568), textScale: 1.0);
      expect(compact.sizeClass, ScreenSizeClass.compact);
      expect(compact.isCompact, isTrue);
      expect(compact.shouldStack, isTrue);

      const medium = ResponsiveLayout(size: Size(390, 844), textScale: 1.0);
      expect(medium.sizeClass, ScreenSizeClass.medium);
      expect(medium.shouldStack, isFalse);

      const landscape = ResponsiveLayout(size: Size(640, 360), textScale: 1.0);
      expect(landscape.sizeClass, ScreenSizeClass.expanded);
      expect(landscape.isShortLandscape, isTrue);

      const largeFont = ResponsiveLayout(size: Size(390, 844), textScale: 1.35);
      expect(largeFont.isLargeText, isTrue);
      expect(largeFont.shouldStack, isTrue);
    });
  });

  group('Çoklu Android ekran ve büyük yazı tipi taşma testleri', () {
    for (final viewport in _viewports) {
      testWidgets('Giriş ve Kayıt ekranları ${viewport.name} üzerinde taşmaz', (
        tester,
      ) async {
        await pumpResponsive(tester, viewport, const LoginScreen());
        expect(find.text('Giriş Yap'), findsOneWidget);

        await tester.tap(find.text('Yönetici'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await pumpResponsive(tester, viewport, const RegisterScreen());
        expect(find.text('Kayıt Ol'), findsOneWidget);
      });

      testWidgets(
        'Ana sekmeler (Radar, Kayıp-Buluntu, İlan Ver, Profil) ${viewport.name} üzerinde taşmaz',
        (tester) async {
          await pumpResponsive(tester, viewport, const MainShellScreen());

          for (final tab in ['Kayıp-Buluntu', 'İlan Ver', 'Profil', 'Radar']) {
            await tester.tap(find.text(tab).last);
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '$tab sekmesinde taşma oluştu',
            );
          }
        },
      );

      testWidgets(
        'Arama, İlanlarım, Detay ve Yönetici Paneli ${viewport.name} üzerinde taşmaz',
        (tester) async {
          await pumpResponsive(
            tester,
            viewport,
            const ListingSearchScreen(pageSize: 5),
          );
          await tester.scrollUntilVisible(
            find.byType(PaginationControls),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.byType(PaginationControls), findsOneWidget);
          expect(tester.takeException(), isNull);

          await pumpResponsive(tester, viewport, const MyListingsScreen());

          await pumpResponsive(
            tester,
            viewport,
            ListingDetailScreen(ilan: listingsService.items.first),
          );
          await tester.drag(
            find.byType(SingleChildScrollView).first,
            const Offset(0, -400),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await pumpResponsive(tester, viewport, const AdminPanelScreen());
          await tester.tap(find.byKey(const ValueKey('admin_tab_categories')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  testWidgets(
    'Splash, İlan Formu ve Yetkisiz Yönetici ekranı kısa yatay (640x360) modda taşmaz',
    (tester) async {
      const landscape = _ViewportCase(
        'yatay 640x360',
        Size(640, 360),
        textScale: 1.25,
      );

      await pumpResponsive(
        tester,
        landscape,
        const CreateListingScreen(initialTur: IlanTuru.sosyal),
      );

      authService.profile = Profil(
        id: 'student-only',
        adSoyad: 'Öğrenci',
        rol: KullaniciRolu.ogrenci,
        olusturulmaTarihi: DateTime.utc(2026, 10, 1),
      );
      await auth.initialize();
      await pumpResponsive(tester, landscape, const AdminPanelScreen());
      expect(find.text('Erişim İzniniz Yok'), findsOneWidget);

      // SplashScreen render kontrolü (kısa yatay)
      await pumpResponsive(tester, landscape, const SplashScreen());
    },
  );

  testWidgets(
    'Android yatay (844x390) ve tablet (768x1024) ekranları masaüstü telefon çerçevesine sıkıştırılmaz',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

      for (final size in const [Size(844, 390), Size(768, 1024)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          FixCampusApp(
            authService: authService,
            listingsService: listingsService,
            adminService: adminService,
          ),
        );
        await tester.pumpAndSettle();

        final shellSize = tester.getSize(find.byType(MainShellScreen));
        expect(shellSize.width, size.width);
        expect(shellSize.height, size.height);
      }
      addTearDown(() => tester.binding.setSurfaceSize(null));
    },
  );
}
