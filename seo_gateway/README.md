# SEO geçidi

TarımHayat'ın web sunucusu. Derlenmiş uygulamayı (`apps/web/build/web`) sunar ve her adrese kendi
başlığını, açıklamasını, paylaşım görselini, yapısal verisini ve okunabilir metnini ekler. Böylece
Google ilanları bulur, WhatsApp'ta paylaşılan ilan fotoğrafı ve fiyatıyla görünür.

Uygulama tek bir boş sayfadan açıldığı için bunu kendisi yapamaz; site yayında bu sunucuyla çalışmalıdır.

| Adres | Ne döner |
|---|---|
| `/ilan/…`, `/uye/…`, pazarlar, `/egitim-danismanlik?kurs=…` | Uygulama + o sayfanın güncel bilgisi (veritabanından, ziyaretçi yetkisiyle) |
| Olmayan ilan, üye, kurs ya da sayfa | Uygulama, 404 durumuyla |
| `/profil`, `/mesajlar`, `/giris` … | Uygulama; aramaya kapalı, hiçbir yerde saklanmaz |
| `/sitemap.xml`, `/robots.txt` | Site haritası (10 dakikada bir yenilenir) ve tarama kuralları |
| `/saglik` | `tamam` (barındırma hizmetinin sağlık denetimi için) |

Veritabanı yanıt vermezse site yine açılır: ziyaretçi en çok 3 saniye bekler, sayfa genel başlıkla gelir.

Sayfa metni, uygulama açılana kadar açılış ekranının altında durur; ziyaretçinin ilk hareketinde silinir.
Uygulama başlayamazsa (çok eski tarayıcı) açılış ekranı kalkar ve metin okunur.

## Bu bilgisayarda çalıştırma

Depo kökünde (kısayolu: `siteyi_ac.bat`):

```bash
cd apps/web && flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/uretim.json && cd ../..
dart run seo_gateway/bin/server.dart apps/web/build/web 3000 --config=apps/web/config/uretim.json
```

Uygulama yeniden derlenince geçidi yeniden başlatmak gerekmez. Windows derlemeyi `font-subset.exe` yüzünden durdurursa
komuta `--no-tree-shake-icons` eklenir (kısayol bunu zaten yapar).

## Ayarlar

Sıra: komut satırı, `--config` dosyası, ortam değişkenleri.

| Ad | Anlamı | Varsayılan |
|---|---|---|
| `SITE_URL` | Sitenin ziyaretçiye görünen adresi, ör. `https://ornek.com`. Arama motorlarına ve paylaşımlara bu yazılır; yayında zorunludur. | `http://localhost:<port>` |
| `SUPABASE_URL`, `SUPABASE_KEY` | Uygulamanın derlendiği değerlerle aynı olmalı. Yalnızca herkese açık (publishable) anahtar; gizli anahtar kabul edilmez. | — |
| `PORT` ya da 2. değer | Dinlenen port | `8080` |
| `HOST` | Dinlenen ağ adresi; dışarıya açmak için `0.0.0.0` | `127.0.0.1` |
| `WEB_ROOT` ya da 1. değer | Derlenmiş uygulamanın klasörü | `apps/web/build/web` |

## Yayınlama

Docker imajı uygulamayı da derler; 512 MB bellekli en küçük sunucu yeter. Depo kökünde:

```bash
docker build -f seo_gateway/Dockerfile -t tarimhayat .
docker run -p 8080:8080 -e SITE_URL=https://ornek.com --restart unless-stopped tarimhayat
```

`apps/web/config/uretim.json` olmayan yerde (depodan derleyen barındırma hizmetleri) bağlantı ayarları
derlemeye verilir: `--build-arg SUPABASE_URL=… --build-arg SUPABASE_KEY=…`. HTTPS'i ve `www` adresinin
asıl adrese yönlendirilmesini barındırma hizmeti sağlar.

Yayından sonra:

1. Supabase → Authentication → URL Configuration: *Site URL* = sitenin adresi, *Redirect URLs* = `https://ornek.com/**`.
2. [Google Search Console](https://search.google.com/search-console): siteyi ekle, `sitemap.xml` adresini gönder.
3. Bir ilanın bağlantısını WhatsApp'ta kendine gönder; fotoğrafı, başlığı ve fiyatı görünmeli.

Önüne Cloudflare konursa sayfaya betik ekleyen özellikleri (Rocket Loader, Email Obfuscation, Web
Analytics) kapalı olmalı; güvenlik kuralı yabancı betikleri çalıştırmaz.

## Geliştirirken

- Uygulamaya yeni bir sayfa eklenince `lib/src/site_map.dart` dosyasına da eklenir (testler unutulanı söyler).
- Uygulama yeni bir dış adrese bağlanınca `lib/src/security.dart` dosyasına da yazılır; yoksa tarayıcı engeller.
- Denetim (depo kökünde): `bash tools/heavy.sh dart analyze seo_gateway` ve `(cd seo_gateway && bash ../tools/heavy.sh dart test)`.
