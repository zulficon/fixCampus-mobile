# Hafta 8 & 9 — Mobil Kurulum, API Adresi Ayarları, Test APK ve Final Provası (Berna Kalkan)

Bu belge, **fixCampus-mobile** (Flutter) uygulamasını temiz bir bilgisayarda kurmak, ortak ASP.NET Core Web API’ye emülatör/gerçek cihaz/Web üzerinden bağlamak, Android test APK’sını üretip temiz cihaza kurmak ve final gösteriminin provasını yapmak için hazırlanmıştır.

> **Güvenlik kuralı:** Gizli anahtarlar, kullanıcı şifreleri veya erişim belirteçleri depoya, ekran görüntülerine veya videolara eklenmez.

---

## 1. Gereksinimler

- **Flutter SDK** `>= 3.35.0` (CI doğrulaması: `3.47.8`, Dart SDK `>= 3.9.0 < 4.0.0`)
- **Java 17** + **Android SDK** (`adb` dahil) + Android Emülatör veya USB hata ayıklaması açık Android cihaz
- Çalışan ortak **fixCampus ASP.NET Core Web API** (`http://localhost:5168`)

---

## 2. Kurulum ve Bağımlılıklar

```sh
git clone https://github.com/zulficon/fixCampus-mobile.git
cd fixCampus-mobile
flutter pub get --enforce-lockfile
```

---

## 3. Ortama Göre `API_BASE_URL` Ayarları

| Çalıştırma Ortamı | `API_BASE_URL` | Ek Adım |
|---|---|---|
| **Android Emülatör** (varsayılan) | `http://10.0.2.2:5168` | Bilgisayarda `.NET` API `http://localhost:5168` üzerinde açık olmalı |
| **USB Bağlı Gerçek Android Telefon** | `http://127.0.0.1:5168` | Önce `adb reverse tcp:5168 tcp:5168` çalıştırılmalı |
| **Chrome / Flutter Web** | `http://localhost:5168` | `.NET` Development ortamındaki `LocalFlutterCors` ile doğrudan çalışır |

### Komutlar

**Android Emülatör:**
```sh
flutter run \
  --dart-define=SUPABASE_URL=https://<PROJE>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<PUBLIC_ANON_KEY> \
  --dart-define=API_BASE_URL=http://10.0.2.2:5168
```

**USB Bağlı Gerçek Android Cihaz:**
```sh
adb devices
adb reverse tcp:5168 tcp:5168
flutter run \
  --dart-define=SUPABASE_URL=https://<PROJE>.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=<PUBLIC_ANON_KEY> \
  --dart-define=API_BASE_URL=http://127.0.0.1:5168
```

---

## 4. Android Test APK Üretimi ve Temiz Cihaza Kurulum (Hafta 9)

### Yerelde APK üretme
- **Emülatör için test APK’sı:**
  ```sh
  flutter build apk --debug --no-pub
  ```
- **USB bağlı gerçek cihaz için test APK’sı (`adb reverse` ile):**
  ```sh
  flutter build apk --debug --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:5168
  ```
  Çıktı yolu: `build/app/outputs/flutter-apk/app-debug.apk`

### GitHub Actions üzerinden güncel emülatör APK’sını alma
1. `https://github.com/zulficon/fixCampus-mobile/actions` sayfasında son yeşil `main` koşusunu açın.
2. **Artifacts → `fixcampus-debug-apk`** arşivini indirip `app-debug.apk` dosyasını çıkarın.

### Temiz cihaza / emülatöre kurulum
```sh
adb uninstall com.fixcampus.fixcampus_mobile
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```
*(USB telefonda kurulumdan sonra `adb reverse tcp:5168 tcp:5168` bağlantısının aktif olduğundan emin olun.)*

---

## 5. Analiz ve Otomatik Testler

```sh
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
```

---

## 6. Final Gösterimi (23 Aralık) Mobil + Web Veri Tutarlılığı Provası

- [ ] Temiz kurulum sonrası öğrenci hesabıyla giriş, profil okuma/güncelleme ve yeniden açılışta oturumun korunması.
- [ ] Mobil uygulamada açılan Sosyal buluşma ve fotoğraflı Kayıp/Buluntu ilanının Web portalında anında görünmesi.
- [ ] İkinci öğrenci hesabıyla arama, kategori filtresi, sayfalama, **Geliyorum / Geri Al**, **İlanı Şikâyet Et** (`204`, tekrarda `409`) ve kendi ilanında şikâyet düğmesinin gizli olması.
- [ ] İlan sahibinin Sosyal buluşmada katılımcı listesini görmesi, Kayıp/Buluntu ilanını **Çözüldü / Yeniden aktif** yapması.
- [ ] Öğrenci hesabının yönetici paneline girememesi; yönetici hesabının üst çubuktaki **YÖNETİCİ** rozetinden bekleyen şikâyeti kapatması, uygunsuz ilanı gizlemesi (hem mobil hem Web akışından kalkması) ve kategori ekleme/düzenleme/silme (`409` dâhil) yapması.
