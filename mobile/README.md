# Telefon uygulaması

TarımHayat'ın Android ve iPhone uygulaması. Web sitesiyle aynı veritabanını, aynı hesapları ve aynı ortak paketleri
(`../packages`) kullanır; içinde örnek veri yoktur.

## Çalıştır

VS Code'da proje klasörünün tamamını aç, "Çalıştır ve Hata Ayıkla" listesinden **TarımHayat telefon uygulaması**nı
başlat; sanal telefon kapalıysa kendisi açılır. Sanal telefonunun adı farklıysa `.vscode/launch.json` içindeki
`emulatorId` değerini değiştir (adlar: `flutter emulators`). Kabloyla bağlı bir telefon için ya da komut satırından:

```bash
cd mobile
flutter run --dart-define-from-file=../apps/web/config/uretim.json
```

Bağlantı ayarı web sitesiyle ortaktır (`apps/web/config/uretim.json`, git'e girmez). Ayar verilmezse uygulama yalnızca
"Veritabanı bağlantısı ayarlanmamış" ekranını açar.

## Telefona kurulacak dosya (APK)

```bash
flutter build apk --release --no-tree-shake-icons --target-platform android-arm,android-arm64 --dart-define-from-file=../apps/web/config/uretim.json
```

Sonuç: `build/app/outputs/flutter-apk/app-release.apk`. İki ek seçenek, Windows'un Akıllı Uygulama Denetimi yüzünden var:

- `--target-platform …`: yalnızca gerçek telefonlar (64 ve 32 bit ARM) için derler. Bilgisayar tipi (x86_64) sanal
  telefonların derleyicisi engellidir; bu seçenek olmadan komut hata verir.
- `--no-tree-shake-icons`: engellenen simge küçültme programını atlar.

Mağazaya yüklemeden önce iki iş daha gerekir: kendi imza anahtarın (şimdilik deneme anahtarıyla imzalanır,
`android/app/build.gradle.kts`) ve iPhone sürümü için bir Mac.

## Klasörler

| Yol | İçinde ne var? |
|---|---|
| `lib/main.dart` | Açılış: Supabase bağlantısı, telefon ayarları |
| `lib/app/` | Adresler (`router.dart`), alt menü (`shell.dart`), tercihler, kamera / konum / paylaşma işleri (`device.dart`) |
| `lib/kit/` | Bütün ekranların paylaştığı parçalar: sayfa iskeleti, alt sayfalar, form alanları, ilan kartları, pazar ekranı |
| `lib/features/` | Ekranlar, konularına göre |
| `test/` | Ekran testleri; sahte sunucu ve örnek veri web sitesinin testleriyle ortaktır (`../apps/web/test/support`) |

Sayfa adresleri web sitesiyle aynıdır (`lib/app/links.dart` farklı olanları çevirir); sunucunun yolladığı bildirim
bağlantıları iki yerde de açılır.

## Test

```bash
flutter test
```
