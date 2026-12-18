# fixCampus Mobile

Üniversite kampüsündeki sosyal buluşma ve kayıp-buluntu ilanları için Flutter
mobil uygulaması. BLM4587 iOS ile Mobil Uygulama Geliştirme I dönem projesidir.

## Tamamlanan çalışmalar

### Birinci hafta

- **Berna Kalkan:** Profil, Kategori, Ilan, Katilim, IlanFotografi ve Sikayet
  modelleri; JSON dönüşümleri ve model doğrulama programı.
- **Berke Mahmut Acar:** Flutter proje iskeleti, Android yapılandırması,
  Material 3 tema, Provider altyapısı, menü geçişleri ve temel ekranlar.
- **Zülfikar Durak:** Dio tabanlı API servisleri, bağlantı ayarları, yanıt
  sözleşmeleri, hata yönetimi ve API bağlantı kontrol programı.

### İkinci hafta

- **Berna Kalkan:** Supabase SDK ile giriş, kayıt ve çıkış; oturum saklama ve
  yenileme; Web API üzerinden profil okuma ve ad soyad güncelleme.
- **Berke Mahmut Acar:** Giriş ve kayıt formları (`LoginScreen`, `RegisterScreen`),
  form validasyonları, şifre gizle/göster ve profil bölüm/sınıf yönetimi.
- **Zülfikar Durak:** Öğrenci/yönetici ekran erişimi, profil doğrulama,
  uygulamaya dönüşte rol yenileme ve oturum kaybında korunan içeriği kapatma.
  Rol doğrulaması sırasında mevcut sekme durumu korunur.

### Üçüncü hafta

- **Berna Kalkan:** `/api/kategoriler` ve `/api/ilanlar` üzerinden gerçek veri yükleme;
  tipli servis ve Provider bağlantısı; Auth ile ortak API istemcisi, güncel Bearer
  belirteci ve hesap değişiminde veri temizliği; API hata yönetimi.
- **Berke Mahmut Acar:** İlan verme ve düzenleme form akışları (`CreateListingScreen`),
  zengin ilan detay görünümü (`ListingDetailScreen`), silme onay iletişim kutusu (`AlertDialog`),
  DatePicker ve TimePicker ile buluşma tarihi/saati seçimi, Material 3 arayüz uyarlamaları ve `AppRoutes.editListing` rotası.
- **Zülfikar Durak:** Ortak ilan doğrulaması (başlık 2–150, açıklama 1–3000, yer 1–200 karakter);
  kategori-tür eşleşmesi ve sosyal ilan için gelecek tarih kontrolü; oluşturma/düzenleme formunda
  güncel oturum ve profil kontrolü; düzenleme/silmede ilan sahipliği denetimi.

### Dördüncü hafta

- **Zülfikar Durak:** Üst menüden açılan İlanlarım sayfası; yalnız güncel
  kullanıcının ilanları, tarih sıralaması, yenileme, yükleme/hata/boş durumları
  ve mevcut ilan detayına geçiş; Tümü/Sosyal/Kayıp/Buluntu filtresi ve Profil
  ekranından Tümünü gör bağlantısı. Ortak API listesi ve oturum kontrolleri kullanılır.
- **Berna Kalkan:** Ortak API üzerinden tür/kategori/metin filtreleme ve sunucu
  sayfalaması; üç ilan ekranının sorgu servisine bağlanması, toplam kayıt/sayfa
  bilgisi, eski yanıt ve oturum koruması; silme sonrası geçersiz sayfadan son
  geçerli sayfaya otomatik dönüş ve regresyon testleri.
- **Berke Mahmut Acar:** Kategori filtreleme, Türkçe karakter duyarlı metin arama,
  sayfalama (`PaginationControls`) ve oturum korumalı İlan Arama ekranı (`ListingSearchScreen`);
  Sosyal Radar ve Kayıp-Buluntu akışlarına anlık arama, filtre sıfırlama ve sayfa geçişlerinin entegrasyonu.

### Beşinci hafta

- **Zülfikar Durak:** Sosyal ilan süre kuralı; Radar ve Arama ekranlarında süre
  dolunca API listesini otomatik yenileme, uygulamaya dönüşte yeniden kontrol ve
  detay ekranında süresi dolmuş buluşmaya katılımı kapatma. Kayıp/buluntuya süre uygulanmaz.

- **Berna Kalkan:** Gerçek katılım servisi (PUT/DELETE /api/ilanlar/{id}/katilim), ilan sahibine katılımcı listesi, Radar tasarımı ve ortak harita bağlantısı tamamlandı. İlk yükleme, kart üzerinden katılım, tarih uyarısı ve oturum doğrulama geri bildirimleri için düzeltmeler eklendi.
- **Berke Mahmut Acar:** Sosyal buluşma formu için kampüs yer seçicisi (`MeetingLocationPicker`), ayrı tarih ve saat seçicileri, hızlı buluşma zamanı çipleri (`MeetingDateTimePicker`) ve tarih değişiminde tarih uyarısının güncellenmesi tamamlandı.
- Radar özetine kaz, Kayıp-Buluntu bilgi kartına anahtarlı rakun ve Profil kartına ilan sayısından bağımsız görünen 80 dp boyutunda kapibara stickerları eklendi. Görseller uygulamaya gömülüdür ve çevrimdışı görünür. AvatarStack ve AppSwitch ortak bileşenleri sonraki ekranlarda kullanılacak.

### Altıncı hafta

- **Berna Kalkan:** Kayıp ve Buluntu etiketleri ilan kartlarında ve detayda gösterilir. İlan sahibi detaydan “Çözüldü olarak işaretle” işlemini yapabilir. Uygulama, .NET API yanıtıyla ilan detayını ve listeleri günceller.
- **Zülfikar Durak**, Kayıp ve Buluntu ilanlarına galeriden veya kameradan tek
  fotoğraf seçme, önizleme ve API üzerinden yükleme ekledi. JPG, PNG ve WebP
  için 5 MiB sınırı uygulanır. Yükleme hata verirse fotoğraf değiştirilip aynı
  ilana tekrar gönderilebilir. Kayıtlı fotoğraf düzenleme ekranında görülebilir
  ve kaldırılabilir.
- **Berke Mahmut Acar:** İlan oluşturma ve düzenleme formuna kayıp-buluntu
  hızlı etiket seçicisi (`LostFoundTagSelector` — *“Kaybettim”* / *“Buldum”*),
  düzenleme modunda API ile senkronize *“Aktif”* / *“Çözüldü”* durum seçicisi
  (`LostFoundStatusSelector`), türe duyarlı başlık/yer ipuçları ve Kayıp-Buluntu
  akışından ön seçili ilan verme yönlendirmesi eklendi; fotoğraf değişiminde
  `ListingPhotoCache` geçersizleştirme uyumu sağlandı.

### Yedinci hafta

- **Berna Kalkan:** Yönetim servisi; bekleyen şikâyetleri listeleme, incelemeyi kapatma veya uygunsuz ilanı gizleme, kategori ekleme/düzenleme/silme uçlarını kullanır. İstekler ortak API istemcisinden güncel Bearer belirteciyle gönderilir; yönetim servisi uygulama sağlayıcısına eklenmiştir.
- **Zülfikar Durak:** İlan detayına öğrenci şikâyet formu eklendi. Form nedeni doğrular, isteği mevcut oturumla gönderir ve API hatasında yazılan nedeni korur.
- **Berke Mahmut Acar:** Yönetici Paneli (`AdminPanelScreen`) gerçek `AdminService` ve `ListingsProvider` ile canlı hâle getirildi; *Bekliyor / İncelendi* filtreli şikâyet inceleme kartları (*“İncelemeyi kapat”* ve onaylı *“İlanı gizle”*), tür filtreli kategori ekleme/düzenleme/silme arayüzü (`AdminCategoryDialog`), rol/oturum düşüşünde veri temizliği ve üst çubuktaki `YÖNETİCİ` rozetinden hızlı erişim eklendi.

### Sekizinci hafta

- **Berna Kalkan:** `ApiAdminService` üzerinde `400 ValidationProblemDetails` alan hata ayrıştırması, zaman aşımı/bağlantı/JSON hata ayrımı ve `followRedirects: false` koruması (`test/admin_service_test.dart`); README kurulum, emülatör/gerçek cihaz `API_BASE_URL` ayarları ve test APK rehberi (`docs/hafta-08-09-kurulum-ve-final-testi.md`).
- **Zülfikar Durak:** İlan formunda doğrulama hataları ilgili alanlarda gösteriliyor. Kategoriler yeniden yüklenebiliyor. İlan detayında bağlantı kesilince tekrar deneme, oturum geçersizse doğrulama seçeneği sunuluyor. Hesap değiştiğinde önceki taslak temizleniyor. Zaten kaydedilmiş şikâyetin aynı formdan tekrar gönderilmesi engelleniyor.
- **Berke Mahmut Acar:** Farklı Android ekran boyutları (`320×568` küçük telefon, `360×640` standart, `640×360`/`844×390` yatay, `768×1024` tablet) ve büyük erişilebilirlik yazı tipi ölçekleri (`1.35×`, `320×568 @ 1.35×` dâhil) için ortak `ResponsiveLayout` / `ResponsiveContent` altyapısı eklendi; `main.dart` telefon çerçevesi gerçek Android yatay/tablet ekranlarını sıkıştırmayacak şekilde `kIsWeb` ile sınırlandırılıp iç `MediaQuery.size` 396 dp olarak güncellendi; `AdminPanelScreen` `SafeArea`, `RadarFeedScreen` `padding.bottom`, `RadarMeetingCard` dar/büyük yazı dizilimi ve uzun dropdown taşma korumaları dahil tüm ekran/bileşen düzenlemeleri `test/week8_screen_adaptability_test.dart` (26 çoklu ekran testi) ile doğrulandı.

### Dokuzuncu hafta

- **Berna Kalkan:** Temiz cihaz kurulumu, emülatör/gerçek cihaz `API_BASE_URL` rehberi, test APK üretimi ve final gösterimi veri tutarlılığı kontrol listesi (`docs/hafta-08-09-kurulum-ve-final-testi.md`).
- **Berke Mahmut Acar:** Final mobil kontrolü tamamlandı; Android 11+ harita yönlendirmeleri için `AndroidManifest.xml` `<queries>` (`https`/`geo`) tanımları, Radar menüsüne yönetici paneli kısayolu, giriş/kayıt ekranlarında Android klavye akışı (`TextInputAction.next`/`done`) ve 23 Aralık final gösterimi provasını uçtan uca doğrulayan `test/week9_mobile_final_check_test.dart` (6 senaryo + manifest testi) eklendi (`docs/hafta-09-mobil-kontrolu.md`).

- **Zülfikar Durak (9. hafta)** — Mobil API sözleşmesi, oturumsuz erişim ve rol kontrolleri eklendi. Radar, Kayıp-Buluntu, arama, filtreler, sayfalama, ilan detayı ve İlanlarım verileri genel akışla karşılaştırılıyor.

## Uygulama ekranları

- Açılış ve oturum durumuna göre yönlendirme.
- Giriş ve kayıt.
- Sosyal Radar ve kategori filtreleri.
- Kayıp-Buluntu ve ilan türü filtreleri.
- İlan detay görünümü, düzenleme ve silme aksiyonları.
- Dinamik tür, kategori ve tarih/saat seçimli yeni ilan verme formu.
- İlan düzenleme formu ve yetki denetimi.
- Profil bilgileri, ad soyad düzenleme, İlanlarım ve çıkış.
- Yönetici paneli (şikâyet inceleme, uygunsuz ilanı gizleme, kategori ekleme/düzenleme/silme) ve rol kontrollü rota erişimi.

İlanlar ve kategoriler ortak ASP.NET Core Web API üzerinden yüklenir.
Oluşturma, detay okuma, güncelleme ve silme aynı Supabase verisi üzerinde çalışır.
Katılım ve geri alma ortak API üzerinden çalışır. İlan sahibi katılımcı listesini görebilir. Öğrenci şikâyet bildirimi (`POST /api/sikayetler`) ve yönetici paneli (şikâyet inceleme, uygunsuz ilanı gizleme, kategori yönetimi) ortak API üzerinden canlı olarak çalışır; yalnızca anlık bildirimler kapsam dışıdır.

## Çalıştırma ve Kurulum (Hafta 8–9)

Gereksinimler: **Flutter `>= 3.35.0`** (CI: `3.47.8`), **Dart `>= 3.9.0 < 4.0.0`**, **Java 17**, **Android SDK (`adb`)** ve çalışan ortak **ASP.NET Core Web API** (`http://localhost:5168`).

1. **Bağımlılıkları yükleyin:**
   ```sh
   flutter pub get --enforce-lockfile
   ```
2. **Ortamınıza göre API adresi (`API_BASE_URL`):**

   | Ortam | `API_BASE_URL` | Not |
   |---|---|---|
   | Android Emülatör (varsayılan) | `http://10.0.2.2:5168` | Yerel `.NET` API `http://localhost:5168` üzerinde açık olmalıdır |
   | USB Bağlı Gerçek Android Telefon | `http://127.0.0.1:5168` | Önce `adb reverse tcp:5168 tcp:5168` çalıştırılmalıdır |
   | Chrome (Flutter Web) | `http://localhost:5168` | `.NET` `LocalFlutterCors` ile doğrudan çalışır |

3. **Çalıştırma komutları** (`SUPABASE_ANON_KEY` yalnızca açık publishable/anon anahtardır; gizli anahtar kullanılmaz):
   ```sh
   # Android Emülatör
   flutter run --dart-define=SUPABASE_URL=https://PROJE.supabase.co --dart-define=SUPABASE_ANON_KEY=PUBLIC_KEY --dart-define=API_BASE_URL=http://10.0.2.2:5168

   # USB Bağlı Gerçek Cihaz
   adb reverse tcp:5168 tcp:5168
   flutter run --dart-define=SUPABASE_URL=https://PROJE.supabase.co --dart-define=SUPABASE_ANON_KEY=PUBLIC_KEY --dart-define=API_BASE_URL=http://127.0.0.1:5168
   ```
   *(Windows üzerinde hızlı başlatma için Android Emülatör’de `run_android.bat`, Chrome Web geliştirici görünümünde `run_phone.bat` betikleri mevcuttur; USB bağlı gerçek Android cihaz için yukarıdaki `adb reverse` + `API_BASE_URL=http://127.0.0.1:5168` komutu kullanılmalıdır.)*

## Test, APK Derleme ve Temiz Cihaz Kurulumu

```sh
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --debug --no-pub
```

USB bağlı gerçek cihaz için test APK’sı üretip temiz kurulum yapmak:

```sh
adb reverse tcp:5168 tcp:5168
flutter build apk --debug --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:5168
adb uninstall com.fixcampus.fixcampus_mobile
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

- **Hafta 8 — API Düzeltme (Berna Kalkan):** `ApiAdminService` üzerinde `400 ValidationProblemDetails` alan hata ayrıştırması, zaman aşımı (`ApiFailure.timeout`) ile bağlantı/bozuk JSON (`ApiFailure.invalidResponse`) ayrımı ve `followRedirects: false` koruması eklendi; `test/admin_service_test.dart` ile kapsandı.
- **CI Doğrulaması:** GitHub Actions (`mobile-validation.yml`) her `main` push ve PR üzerinde `flutter analyze`, tüm `flutter test` dosyaları, Android debug APK (`fixcampus-debug-apk`) ve ortak `.NET` API sözleşme/yetki kontrollerini otomatik koşturur.
- Ayrıntılı kurulum, test APK ve final gösterim provası rehberi: [Hafta 8–9 Mobil Kurulum ve Final Testi](docs/hafta-08-09-kurulum-ve-final-testi.md).

### Canlı API kontrolü

`flutter test` örnek verilerle çalışır. `flutter test tool/live_api_test.dart` geliştirme sunucusunun OpenAPI tanımını ve altı korumalı uçta oturumsuz isteklerin HTTP 401 döndürdüğünü kontrol eder. Kayıt, giriş, oturum yenileme ve çıkış işlemleri için yalnızca OpenAPI tanımı okunur.

Canlı test önce `FIXCAMPUS_API_URL`, ardından `API_BASE_URL` ortam değişkenine bakar. İkisi de boşsa `http://127.0.0.1:5168` kullanılır. Öğrenci ve yönetici kontrolleri sırasıyla `FIXCAMPUS_STUDENT_TOKEN` ve `FIXCAMPUS_ADMIN_TOKEN` varsa çalışır. Belirteçleri yalnızca güvendiğiniz test sunucusuyla kullanın. Canlı kontrol kayıtları değiştirmez.

## Teknik belgeler

- [Dokuzuncu hafta — Berke: Final mobil kontrolü ve gösterim provası](docs/hafta-09-mobil-kontrolu.md)
- [Sekizinci hafta — Berke: Android ekran uyumu, yatay yönelim ve erişilebilirlik](docs/hafta-08-ekran-uyumu.md)
- [Sekizinci & Dokuzuncu hafta — Berna: Mobil kurulum, API adresi, test APK ve final provası](docs/hafta-08-09-kurulum-ve-final-testi.md)
- [Yedinci hafta — Berke: Yönetici paneli (şikâyet inceleme ve kategori yönetimi)](docs/hafta-07-yonetici-paneli.md)
- [Altıncı hafta — Berke: Kayıp-buluntu etiketli ilan formu](docs/hafta-06-ilan-formu.md)
- [Beşinci hafta — Berke: Buluşma formu ve yer/tarih/saat seçicileri](docs/hafta-05-bulusma-formu.md)
- [Android canlı test gözlemleri ve geri bildirim düzeltmeleri](docs/hafta-05-android-canli-test.md)

- [Sosyal ilan süre kuralı](docs/hafta-05-sure-kurali.md)

- [Dördüncü hafta — Berna: API sorguları ve ekran entegrasyonu](docs/hafta-04-berna-sorgular.md)

- [Veri modelleri](docs/hafta-01-veri-modeli.md)
- [Mobil uygulama iskeleti](docs/hafta-01-mobil-iskelet.md)
- [API servisleri](docs/hafta-01-api-servisi.md)
- [Giriş ve profil](docs/hafta-02-auth-profil.md)
- [Rol ve oturum kontrolü](docs/hafta-02-rol-ve-oturum.md)
- [İlan doğrulama ve sahiplik](docs/hafta-03-ilan-dogrulama.md)
- [İlanlarım](docs/hafta-04-ilanlarim.md)
- [Üçüncü hafta ilan API bağlantısı ve doğrulama](docs/hafta-03-api-baglantisi.md)
- [Arama ekranı, kategori filtreleme ve sayfalama](docs/hafta-04-arama-ve-sayfalama.md)

## Ekip

| Ad soyad | Öğrenci numarası | GitHub |
|---|---|---|
| Berna Kalkan | 22290948 | [bernakalkann](https://github.com/bernakalkann) |
| Berke Mahmut Acar | 22290455 | [berke1227](https://github.com/berke1227) |
| Zülfikar Durak | 22290590 | [zulficon](https://github.com/zulficon) |
