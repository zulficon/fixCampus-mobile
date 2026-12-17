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
import 'package:fixcampus_mobile/screens/profile/profile_screen.dart';
import 'package:fixcampus_mobile/screens/radar/radar_feed_screen.dart';
import 'package:fixcampus_mobile/screens/radar/radar_meeting_card.dart';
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
  _ViewportCase(
    'küçük telefon + büyük yazı 1.35x (320x568)',
    Size(320, 568),
    textScale: 1.35,
  ),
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
    listingsService.categories.addAll(const [
      Kategori(
        id: 'long-lost-cat',
        ad: 'Elektronik Cihazlar, Şarj Adaptörleri, Kulaklıklar ve Kampüs Aksesuarları',
        tur: IlanTuru.kayip,
      ),
      Kategori(
        id: 'long-found-cat',
        ad: 'Kimlik Kartları, Cüzdanlar, Anahtarlar ve Kişisel Kampüs Eşyaları Grubu',
        tur: IlanTuru.buluntu,
      ),
    ]);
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
    Widget child, {
    EdgeInsets viewPadding = EdgeInsets.zero,
  }) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = viewport.size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
              padding: viewPadding,
              viewPadding: viewPadding,
            ),
            child: home ?? const SizedBox.shrink(),
          ),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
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

          await pumpResponsive(tester, viewport, const AdminPanelScreen());
          await tester.tap(find.byKey(const ValueKey('admin_tab_categories')));
          await tester.pumpAndSettle();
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
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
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
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );

  testWidgets(
    'Web masaüstü önizleme çerçevesi içindeki MediaQuery.size bilgisini 396dp telefon boyutuna günceller',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ResponsiveLayout? capturedLayout;
      Size? capturedSize;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              buildAppViewportFrame(context, child, isWeb: true),
          home: Builder(
            builder: (context) {
              capturedSize = MediaQuery.sizeOf(context);
              capturedLayout = ResponsiveLayout.of(context);
              return const Scaffold(body: Text('Web Önizleme'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(capturedSize?.width, 396.0);
      expect(capturedLayout?.sizeClass, ScreenSizeClass.medium);
      expect(capturedLayout?.horizontalPadding, 16.0);
    },
  );

  testWidgets(
    'RadarMeetingCard 320x568 @ 1.35x üzerinde katılımcı ve düğmeyi alt alta dizer',
    (tester) async {
      const compactLarge = _ViewportCase(
        '320x568 @ 1.35x',
        Size(320, 568),
        textScale: 1.35,
      );
      final social = listingsService.items.firstWhere(
        (item) => item.tur == IlanTuru.sosyal,
      );
      await pumpResponsive(
        tester,
        compactLarge,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(14),
            child: RadarMeetingCard(
              listing: social.copyWith(katilimciSayisi: 14, katiliyor: true),
              category: 'Ders Çalışma',
              onOpen: () {},
              onParticipation: () {},
            ),
          ),
        ),
      );

      final countRect = tester.getRect(find.text('14 kişi'));
      final buttonRect = tester.getRect(find.text('Katıldın'));
      expect(buttonRect.top, greaterThanOrEqualTo(countRect.bottom));
    },
  );

  testWidgets(
    'RadarFeedScreen kısa yatay modda sistem alt çubuk boşluğunu (padding.bottom) ekler',
    (tester) async {
      const landscape = _ViewportCase('yatay 640x360', Size(640, 360));
      await pumpResponsive(
        tester,
        landscape,
        const RadarFeedScreen(bottomClearance: 120),
        viewPadding: const EdgeInsets.only(bottom: 24),
      );

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('radar_bottom_clearance')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      final spacer = tester.widget<SizedBox>(
        find.byKey(const ValueKey('radar_bottom_clearance')),
      );
      expect(spacer.height, 108.0);
    },
  );

  testWidgets(
    'CreateListingScreen Kayıp/Buluntu uzun kategoriler ve Profil düzenleme diyalogu 320x568 @ 1.35x üzerinde taşmaz',
    (tester) async {
      const compactLarge = _ViewportCase(
        '320x568 @ 1.35x',
        Size(320, 568),
        textScale: 1.35,
      );

      for (final tur in const [IlanTuru.kayip, IlanTuru.buluntu]) {
        await pumpResponsive(
          tester,
          compactLarge,
          CreateListingScreen(key: ValueKey(tur), initialTur: tur),
        );
        await tester.ensureVisible(
          find.byType(DropdownButtonFormField<String>),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        final longCat = tur == IlanTuru.kayip
            ? 'Elektronik Cihazlar, Şarj Adaptörleri, Kulaklıklar ve Kampüs Aksesuarları'
            : 'Kimlik Kartları, Cüzdanlar, Anahtarlar ve Kişisel Kampüs Eşyaları Grubu';
        await tester.tap(find.text(longCat).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await pumpResponsive(tester, compactLarge, const ProfileScreen());
      await tester.scrollUntilVisible(
        find.text('Profili düzenle'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Profili düzenle'));
      await tester.pumpAndSettle();
      expect(find.text('Bölüm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ListingDetailScreen Sosyal ilan + şikâyet diyalogu ve Yönetici Paneli yatay SafeArea ile taşmaz',
    (tester) async {
      final social = listingsService.items.firstWhere(
        (item) => item.tur == IlanTuru.sosyal,
      );

      // İkinci öğrenci olarak Sosyal detay + Şikâyet diyalogu (320x568 @ 1.35x ve yatay 640x360)
      authService.profile = Profil(
        id: '00000000-0000-0000-0000-000000000002',
        adSoyad: 'Elif Demir',
        rol: KullaniciRolu.ogrenci,
        olusturulmaTarihi: DateTime.utc(2026, 10, 1),
      );
      await auth.initialize();

      for (final viewport in const [
        _ViewportCase('320x568 @ 1.35x', Size(320, 568), textScale: 1.35),
        _ViewportCase('yatay 640x360', Size(640, 360), textScale: 1.25),
      ]) {
        await pumpResponsive(
          tester,
          viewport,
          ListingDetailScreen(ilan: social),
        );
        await tester.scrollUntilVisible(
          find.text('İlanı Şikâyet Et'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('İlanı Şikâyet Et'));
        await tester.pumpAndSettle();
        expect(find.text('Şikâyet nedeni'), findsOneWidget);
        await tester.tap(find.text('Vazgeç'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Yönetici rolünde yatay 640x360 + çentik/jest çubuğu SafeArea kontrolü
      authService.profile = Profil(
        id: ownerId,
        adSoyad: 'Kampüs Yöneticisi',
        rol: KullaniciRolu.yonetici,
        olusturulmaTarihi: DateTime.utc(2026, 10, 1),
      );
      await auth.initialize();

      const notchedLandscape = _ViewportCase(
        'yatay 640x360 @ 1.25x',
        Size(640, 360),
        textScale: 1.25,
      );
      await pumpResponsive(
        tester,
        notchedLandscape,
        const AdminPanelScreen(),
        viewPadding: const EdgeInsets.only(left: 44, right: 44, bottom: 24),
      );
      expect(
        find.ancestor(
          of: find.byType(TabBarView),
          matching: find.byType(SafeArea),
        ),
        findsWidgets,
      );
      await tester.tap(find.byKey(const ValueKey('admin_tab_categories')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
