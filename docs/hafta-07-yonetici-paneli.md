# Hafta 7 — Berke Mahmut Acar: Yönetici Paneli (Şikâyet İnceleme ve Kategori Yönetimi)

Dönem projesi 7. hafta görev dağılımı kapsamında; statik yönetici paneli taslağı ortak `AdminService` ve `ListingsProvider` ile canlı olarak bağlanmış, rol ve oturum güvenliğiyle korunan **Şikâyetler** ve **Kategoriler** yönetim arayüzü geliştirilmiştir.

## 1. Geliştirilen ve Güncellenen Bileşenler

| Dosya | Sorumluluk |
|---|---|
| `lib/screens/admin/admin_panel_screen.dart` | `AdminService` ve `ListingsProvider` bağlantılı ana yönetici paneli; `RoleSessionPolicy(adminOnly: true)` ile oturum/rol denetimi, hesap veya rol değişiminde durum temizliği, eski ağ yanıtı koruması, onay diyalogları ve anlık liste senkronizasyonu. |
| `lib/screens/admin/admin_complaint_card.dart` | İlan türü/durumu ve şikâyet rozetleri, vurgulanan şikâyet nedeni kutusu, ilan sahibi/bildiren/tarih bilgileri, bekleyen şikâyetler için *“İncelemeyi kapat”* ve *“İlanı gizle”* düğmeleri ile incelenmiş kayıtlar için sonuç özeti. |
| `lib/screens/admin/admin_complaints_tab.dart` | *“Bekliyor”* / *“İncelendi”* durum filtresi, kayıt sayısı, aşağı çekerek yenileme (`RefreshIndicator`), yükleme, hata (*“Tekrar dene”*) ve boş durum görünümleri. |
| `lib/screens/admin/admin_category_dialog.dart` | Kategori ekleme ve düzenleme iletişim kutusu; `validateCategoryName` (2–80 karakter), `Sosyal` / `Kayıp` / `Buluntu` tür seçimi, istek sürerken kapatma koruması ve API hatasında (ör. `409` çakışma) girilen metni koruyan satır içi hata gösterimi. |
| `lib/screens/admin/admin_categories_tab.dart` | İlan türüne göre filtreleme (*Tümü / Sosyal / Kayıp / Buluntu*), kategori ekleme, düzenleme ve onaylı silme işlemleri. |
| `lib/screens/shell/main_shell_screen.dart` & `lib/screens/profile/profile_screen.dart` | Yönetici hesapları için üst çubuktaki `YÖNETİCİ` rozetinden tek dokunuşla panele erişim, dar ekran taşma düzeltmesi ve Profil ekranındaki Yönetici Paneli kartının `Material` uyumu. |
| `test/week7_admin_panel_test.dart` | Kategori adı doğrulaması, rol/oturum güvenliği, bekleyen/incelenen şikâyet filtresi ve eski yanıt koruması, incelemeyi kapatma ve ilanı gizleme onay akışları, kategori CRUD + 409 hata yönetimi ve üst çubuk yönlendirme testleri. |

## 2. Doğrulama

```sh
flutter analyze
flutter test
```
