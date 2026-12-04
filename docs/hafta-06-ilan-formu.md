# Hafta 6 — Berke Mahmut Acar: Kayıp-Buluntu Etiketli, Çözüldü Durumlu ve Tek Fotoğraflı İlan Formu

Dönem projesi plan belgesinin 6. hafta görev dağılımı (**Berke: ilan formu**) kapsamında; kayıp ve buluntu ilanları için **"Kaybettim" / "Buldum"** etiket seçicisi, düzenleme modunda ortak API (`resolveLostFound` / `reopenLostFound`) ile çalışan **"Aktif" / "Çözüldü"** durum seçicisi, isteğe bağlı **tek fotoğraf** akışı ve Kayıp-Buluntu → İlan Ver ön seçimi entegre edilmiştir.

## 1. Geliştirilen ve Güncellenen Bileşenler

| Dosya | Sorumluluk |
|---|---|
| `lib/widgets/lost_found_tag_selector.dart` | Kayıp-buluntu ilanları için `LostFoundTagSelector` (`Kaybettim` / `Buldum` etiket seçimi ve türe özgü yönlendirme açıklaması) ile düzenleme modunda `LostFoundStatusSelector` (`Aktif` / `Çözüldü` durum seçimi). |
| `lib/screens/listings/create_listing_screen.dart` | `LostFoundTagSelector`, `LostFoundStatusSelector` ve `ListingPhotoPicker` / `ListingPhoto` entegrasyonu; `initialTur` ön seçimi, türe göre dinamik başlık/yer ipuçları ve düzenleme modunda `resolveLostFound` / `reopenLostFound` senkronizasyonu. |
| `lib/providers/listings_provider.dart` & `lib/widgets/listing_photo.dart` | Fotoğraf yüklendiğinde, değiştirildiğinde veya kaldırıldığında `ListingPhotoCache` önbelleğinin ve `ListingPhoto` widget anahtarının anında geçersizleştirilmesi (`photoRevisionOf`). |
| `lib/routes/app_routes.dart` & `lib/screens/lost_found/lost_found_feed_screen.dart` | Kayıp-Buluntu akışındaki *"Bir şey mi buldun? → İlan ver"* düğmesinin `AppRoutes.createListing` rotasına aktif filtreyi veya varsayılan `IlanTuru.buluntu` ("Buldum") türünü iletmesi. |
| `test/week6_listing_form_test.dart` | Kaybettim/Buldum etiket geçişi, Kayıp-Buluntu akışından ön seçili form açılışı, düzenleme modunda `Çözüldü` / `Aktif` durum geçişi, isteğe bağlı tek fotoğraf seçimi ve dar ekran (`390×844`) taşma testleri. |

## 2. Doğrulama

```sh
flutter analyze
flutter test
```
