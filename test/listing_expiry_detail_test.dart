import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fixcampus_mobile/models/models.dart';
import 'package:fixcampus_mobile/providers/auth_provider.dart';
import 'package:fixcampus_mobile/providers/listings_provider.dart';
import 'package:fixcampus_mobile/screens/listings/listing_detail_screen.dart';
import 'package:fixcampus_mobile/services/local_profile_storage.dart';
import 'auth_provider_test.dart' show FakeAuthService;
import 'support/listings_fakes.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('tr_TR', null));
  testWidgets('Buluntu ilanını yalnızca sahibi çözüldü olarak işaretler', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    LocalProfileStorage.resetMemoryForTest();
    final authService = FakeAuthService()..hasSession = true;
    final auth = AuthProvider(service: authService);
    await auth.initialize();
    final item = Ilan.fromJson({
      ...listingJson(),
      'tur': 'Buluntu',
      'bulusmaTarihi': null,
    });
    final otherItem = item.copyWith(id: 'other-listing', sahipId: 'other-owner');
    final service = FakeListingsService()..items = [item, otherItem];
    final provider = ListingsProvider(service: service)
      ..setSession(auth.currentUser!.id);
    addTearDown(() async {
      auth.dispose();
      provider.dispose();
      await authService.events.close();
    });

    Future<void> show(Ilan listing) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: provider),
          ],
          child: MaterialApp(
            home: ListingDetailScreen(key: ValueKey(listing.id), ilan: listing),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final resolve = find.text('Çözüldü olarak işaretle');
    await show(otherItem);
    expect(resolve, findsNothing);
    await show(item);
    expect(find.text('Buluntu'), findsOneWidget);
    await tester.ensureVisible(resolve);
    await tester.tap(resolve);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Çözüldü olarak işaretle'));
    await tester.pumpAndSettle();

    expect(find.text('Çözüldü', skipOffstage: false), findsOneWidget);
    expect(resolve, findsNothing);
    final saved = provider.getUserListings(ownerId).single;
    expect(saved.durum, IlanDurumu.cozuldu);
  });

  for (final expired in [true, false]) {
    testWidgets(
      'Detay katılımı ${expired ? 'geçmiş ilanda kapalı' : 'gelecek ilanda açık'}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        LocalProfileStorage.resetMemoryForTest();
        final authService = FakeAuthService()..hasSession = true;
        final auth = AuthProvider(service: authService);
        await auth.initialize();
        final item = Ilan.fromJson({
          ...listingJson(),
          'bulusmaTarihi': DateTime.now()
              .toUtc()
              .add(Duration(days: expired ? -1 : 1))
              .toIso8601String(),
        });
        final service = FakeListingsService()..items = [item];
        final provider = ListingsProvider(service: service);
        addTearDown(() async {
          auth.dispose();
          provider.dispose();
          await authService.events.close();
        });
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider.value(value: provider),
            ],
            child: MaterialApp(home: ListingDetailScreen(ilan: item)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Bu buluşmanın süresi doldu. Katılım kapalı.'),
          expired ? findsOneWidget : findsNothing,
        );
        expect(find.text('Geliyorum'), expired ? findsNothing : findsOneWidget);
        expect(find.text('İlanı Düzenle'), findsOneWidget);
        if (!expired) {
          await tester.ensureVisible(find.text('Geliyorum'));
          await tester.tap(find.text('Geliyorum'));
          await tester.pumpAndSettle();
          expect(find.text('Katılımı Geri Al'), findsOneWidget);
          expect(find.text('Katılımcı sayısı: 1'), findsOneWidget);
          await tester.tap(find.text('Katılımı Geri Al'));
          await tester.pumpAndSettle();
          expect(find.text('Geliyorum'), findsOneWidget);
          expect(find.text('Katılımcı sayısı: 0'), findsOneWidget);
          authService.profileFails = true;
          await auth.initialize();
          await tester.pumpAndSettle();
          final button = tester.widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Geliyorum'),
          );
          expect(button.onPressed, isNull);
        }
      },
    );
  }
}
