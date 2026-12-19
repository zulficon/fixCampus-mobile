# Hafta 9 — Berke Mahmut Acar: Final Mobil Kontrolü, Android Yapılandırma ve Gösterim Provası

Dönem projesi 9. hafta görev dağılımı (**Berke: mobil kontrolü**) kapsamında; 23 Aralık final gösterimi öncesinde tüm öğrenci ve yönetici mobil akışları uçtan uca sınanmış, Android 11+ harita yönlendirmesi ve son kullanıcı deneyimi pürüzleri giderilmiş ve otomatik final provası test paketi eklenmiştir.

## 1. Son Mobil Düzeltmeler ve Kontroller

| Dosya | Yapılan Kontrol / Düzeltme |
|---|---|
| `android/app/src/main/AndroidManifest.xml` | Android 11+ (API 30+) cihazlarda Radar ekranındaki *"Haritada gör"* bağlantısının (`url_launcher`) harita/tarayıcı uygulamasını açabilmesi için `https` ve `geo` `<queries>` bildirimleri eklendi; `INTERNET`, `CAMERA`, `READ_MEDIA_IMAGES` ve `usesCleartextTraffic="true"` ayarları doğrulandı. |
| `lib/screens/radar/radar_feed_screen.dart` | Yönetici hesaplarının açılış sekmesi olan Radar menüsünden (`PopupMenuButton`) doğrudan **Yönetici Paneli**ne geçiş yapabilmesi sağlandı; bildirim/hata SnackBar'ları anlık güncellenecek şekilde düzenlendi. |
| `lib/screens/auth/login_screen.dart` & `lib/screens/auth/register_screen.dart` | Android ekran klavyesinde alanlar arası geçiş (`TextInputAction.next`) ve parola alanında klavyeden doğrudan giriş (`TextInputAction.done`) ile çakışmasız SnackBar temizliği eklendi. |
| `test/week9_mobile_final_check_test.dart` | 23 Aralık final gösterimi provasının tüm adımlarını kapsayan 6 uçtan uca senaryo testi: (1) temiz açılış, giriş, profil güncelleme, yeniden açılışta oturumun korunması ve çıkış; (2) Sosyal buluşma ve fotoğraflı Kayıp/Buluntu ilanı oluşturma; (3) ikinci öğrenciyle arama, filtreleme, *Geliyorum / Katılımı Geri Al* ve *İlanı Şikâyet Et* (`204` + tekrarda `409`); (4) ilan sahibinde katılımcı listesi, *Çözüldü / Yeniden aktif* ve *İlanı Sil*; (5) rol koruması ve Radar menüsünden Yönetici Paneli şikâyet kapatma / ilanı gizleme / kategori ekleme; (6) rota hata güvenliği ve `AndroidManifest.xml` bütünlük testi. |

## 2. Test APK ve Temiz Cihaz Kurulum Notu

- Android debug APK (`fixcampus-debug-apk`) GitHub Actions (`.github/workflows/mobile-validation.yml`) üzerinde Flutter `3.47.8` ve Java 17 ile her `main` push / PR koşusunda otomatik üretilmektedir.
- Temiz emülatör veya USB bağlı gerçek cihazda kurulum komutları `docs/hafta-08-09-kurulum-ve-final-testi.md` belgesinde yer almaktadır (`adb uninstall com.fixcampus.fixcampus_mobile` → `adb install -r app-debug.apk`; USB cihazda `adb reverse tcp:5168 tcp:5168`).

## 3. Doğrulama Komutları

```sh
flutter analyze
flutter test --reporter expanded test/week9_mobile_final_check_test.dart
flutter test
flutter build web
```
