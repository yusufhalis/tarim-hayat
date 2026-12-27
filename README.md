# TarımHayat

Türkiye için tarım ve hayvancılık pazaryeri ile çiftlik yönetim sitesi: hayvan, makine, yem, iş, veteriner ve nakliye
ilanları; mesajlaşma ve teklif; sürü defteri; piyasa fiyatları; eğitim ve destek. Site Flutter Web ile yazıldı, sunucusu
Supabase'tir (PostgreSQL).

## Kendi bilgisayarına kur

1. [Flutter](https://docs.flutter.dev/get-started/install)'ı kur (Dart 3.13.7 ya da üstü gerekir; `flutter --version` gösterir).
2. Bu sayfada **Code → Download ZIP** ile projeyi indirip klasöre çıkar ya da
   `git clone https://github.com/yusufhalis/tarim-hayat.git` komutunu çalıştır.
3. Windows'ta klasördeki `siteyi_ac.bat` dosyasına çift tıkla. İlk açılışta site hazırlanır, birkaç dakika sürebilir.
4. Açılan sitede **Hesap Oluştur** ile kendi e-postanı ve bir şifre yazıp hesap aç; aynı hesapla telefon uygulamasına da girilir.
   Telefon uygulamasını çalıştırmak için [mobile/README.md](mobile/README.md) dosyasına bak.

Veritabanı bağlantısı hazır gelir (`apps/web/config/uretim.json`) ve gerçek veritabanını gösterir: verdiğin ilan gerçekten
yayınlanır.

## Siteyi aç

`siteyi_ac.bat` dosyasına çift tıkla. Site tarayıcıda [http://localhost:3000](http://localhost:3000) adresinde açılır;
kapatmak için açılan siyah pencereyi kapat. VS Code ile açma, ilk yönetici ve yayına alma:
[docs/backend/kurulum.md](docs/backend/kurulum.md).

## Klasörler

| Klasör | İçinde ne var? |
|---|---|
| `apps/web/` | Web sitesi |
| `packages/core_domain/` | Modeller ve iş kuralları (saf Dart) |
| `packages/core_data/` | Sunucuyla konuşan veri katmanı |
| `packages/core_theme/`, `packages/core_ui/` | Renkler, yazı tipleri, görseller ve ortak bileşenler |
| `packages/th_backend_testing/`, `packages/th_testing/` | Yerel deneme sunucusu ve test yardımcıları |
| `seo_gateway/` | Siteyi sunan web sunucusu: arama motoru metinleri, paylaşım önizlemesi, site haritası |
| `supabase/` | Veritabanı: migration'lar, başlangıç bilgileri, testler, yükleme betikleri |
| `docs/` | Rehberler |
| `tools/` | Geliştirme betikleri |
| `third_party/` | Yamalı bir dış paket (simgeler) |
| `mobile/` | Telefon uygulaması (Android ve iPhone) |

## Testleri çalıştır

Git Bash'te, proje klasöründe. İlk kullanımda bir kez `bash supabase/tests/setup_local_tools.sh` yerel PostgreSQL'i indirir;
bilgisayar her açıldığında `bash supabase/tests/local_pg.sh start` onu başlatır.

```bash
bash supabase/tests/run_local.sh                                                # veritabanı kuralları
(cd packages/core_domain && bash ../../tools/heavy.sh dart test)                # modeller ve iş kuralları
(cd packages/core_data && bash ../../tools/heavy.sh dart test --concurrency=1)  # veri katmanı, gerçek PostgreSQL'e karşı
(cd seo_gateway && bash ../tools/heavy.sh dart test --concurrency=1)            # web sunucusu
(cd apps/web && bash ../../tools/heavy.sh flutter test)                         # sayfalar
bash tools/heavy.sh dart analyze apps/web packages seo_gateway                  # kod denetimi
```

## Rehberler

- [Kurulum ve yayına alma rehberi](docs/backend/kurulum.md): site sahibi için, teknik bilgi istemez.
- [Backend anayasası](docs/backend/00-anayasa.md): mimari kararlar ve uyulması gereken kurallar.
- [API özeti](docs/backend/api.md): işlevler, dosya kovaları, canlı olaylar, hata kodları.
- [Ürün dokümanı](docs/urun-ve-mimari-dokumani.md): ürünün hedefi ve sayfaları.
