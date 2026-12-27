# Web sitesi

TarımHayat'ın Flutter Web arayüzü (`tarimhayat_web`). Veriyi `packages/core_data` üzerinden Supabase'ten alır; içinde örnek
veri yoktur.

## Çalıştır

1. Bağlantı ayarı `config/uretim.json` dosyasındadır. Başka bir Supabase projesi kullanacaksan
   `config/uretim.example.json` dosyasındaki biçimle kendi proje adresini ve herkese açık (publishable) anahtarını yaz.
2. `flutter run -d chrome --dart-define-from-file=config/uretim.json`

Ayar verilmezse uygulama yalnızca "Veritabanı bağlantısı ayarlanmamış" ekranını açar.

## Derle

```bash
flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/uretim.json
```

Windows'un Akıllı Uygulama Denetimi, derlemenin kullandığı `font-subset.exe` dosyasını engelleyebilir. O zaman komuta
`--no-tree-shake-icons` eklenir: simge yazı tipleri küçültülmez (yaklaşık 4,7 MB kalır), başka fark yoktur.

Sonuç `build/web` klasörüne yazılır; onu `seo_gateway` sunar. Kökteki `siteyi_ac.bat` ikisini birlikte yapar. Gerçek
veritabanına dokunmadan denemek için yerel backend: [anayasa §10](../../docs/backend/00-anayasa.md#10-yerel-test-altyapısı).

## Klasörler

| Yol | İçinde ne var? |
|---|---|
| `lib/main.dart` | Açılış: Supabase bağlantısı, tema, dil |
| `lib/app/` | Adresler (`router.dart`), menü ve üst çubuk (`shell.dart`), tercihler, tarayıcı ve dosya işleri |
| `lib/pages/` | Sayfalar |
| `lib/widgets/` | Sayfaların paylaştığı parçalar |
| `web/` | `index.html`, simgeler, uygulama bildirimi |
| `test/` | Sayfa testleri (sahte depolarla) |

Yeni adres eklenince `lib/app/router.dart` ile birlikte `seo_gateway/lib/src/site_map.dart` de güncellenir.
