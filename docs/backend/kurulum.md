# Kurulum ve yayına alma rehberi

Bu rehber teknik bilgi istemez. Adımları sırayla yap; her adımda tek bir iş var. Takılırsan dur, ekranda yazanı
olduğu gibi kopyalayıp Claude'a gönder.

1. [Şu an ne hazır?](#1-şu-an-ne-hazır)
2. [Siteyi kendi bilgisayarında aç](#2-siteyi-kendi-bilgisayarında-aç)
3. [Kendini yönetici yap](#3-kendini-yönetici-yap)
4. [Yönetim panelini doldur](#4-yönetim-panelini-doldur)
5. [Herkese açmadan önce](#5-herkese-açmadan-önce)
6. [Siteyi yayınla](#6-siteyi-yayınla)
7. [Veritabanı değişikliği yükle](#7-veritabanı-değişikliği-yükle)
8. [Sık karşılaşılan sorunlar](#8-sık-karşılaşılan-sorunlar)
9. [Telefon uygulaması](#9-telefon-uygulaması)

**Rehberde geçen iki yer**

- **Proje klasörü:** Masaüstündeki `tarim_hayat` klasörü.
- **Supabase:** Sitenin veritabanını, üyeliklerini ve fotoğraflarını tutan hizmet. Adresi
  [supabase.com/dashboard](https://supabase.com/dashboard). Rehberdeki Supabase bağlantıları doğru sayfayı açar;
  hangi proje diye sorarsa **tarimhayat** projesini seç.

**Gizli kalacaklar:** Proje klasöründeki `.env.supabase` dosyası ve Supabase'teki adı `secret` ya da `service_role`
olan anahtar. Bunları kimseye gönderme, bir sohbete yapıştırma.

---

## 1. Şu an ne hazır?

| Parça | Durum |
|---|---|
| Veritabanı (Supabase, Frankfurt) | Canlı. Bütün tablolar ve güvenlik kuralları yüklü. |
| Başlangıç bilgileri | Yüklü: 81 il, 973 ilçe, hayvan ırkları, makine markaları, 7 hibe ve sigorta kartı, 6 ders, 5 sık sorulan soru. |
| Uçtan uca kontrol | Geçti. Giriş, fotoğraf, ilan, arama, anlık mesaj, teklif ve hesap silme gerçek veritabanında denendi. |
| Site | Hazır. Şimdilik yalnızca senin bilgisayarında açılır (2. bölüm). İnternete koymak 6. bölümde. |
| Telefon uygulaması | Hazır. Android telefona dosyadan kurulur (9. bölüm). Siteyle aynı hesapları ve aynı veritabanını kullanır. |
| Senin gireceklerin | Piyasa fiyatları, seminerler ve piyasa notları boş. Uydurma bilgi konmadı; sen girince sitede görünür (4. bölüm). |

---

## 2. Siteyi kendi bilgisayarında aç

### Kolay yol: çift tıkla

1. Proje klasörünü aç.
2. `siteyi_ac.bat` dosyasına çift tıkla (adı `siteyi_ac` olarak da görünebilir).
3. Siyah bir pencere açılır. Onu kapatma; site o pencere açıkken çalışır.
4. "Site hazirlaniyor" yazarsa bekle. Yalnızca ilk açılışta olur ve birkaç dakika sürebilir.
5. Site hazır olunca tarayıcın kendiliğinden [http://localhost:3000](http://localhost:3000) adresini açar.
6. İşin bitince siyah pencereyi kapat.

Bilmen gerekenler:

- Bu adres yalnızca senin bilgisayarında çalışır; başkasına gönderirsen açılmaz.
- Site gerçek veritabanına bağlıdır. Burada açtığın üyelik ve ilan gerçektir.
- Kod değiştiyse site eski hâliyle açılır. Yenilemek için önce siyah pencereyi kapat. Sonra VS Code'da üst menüden
  **Terminal → New Terminal** aç, şunu yaz ve `Enter`'a bas: `.\siteyi_ac.bat yenile`

### VS Code ile

1. VS Code'da **File → Open Folder** ile proje klasörünü aç.
2. `F5` tuşuna bas (dizüstünde olmazsa `Fn+F5`). `siteyi_ac.bat` çalışır ve yukarıdaki siyah pencere açılır.
3. Site hazır olunca tarayıcın kendiliğinden açılır. Site zaten açıksa `F5` yalnızca tarayıcıyı getirir.
4. İşin bitince siyah pencereyi kapat.

`siteyi_ac.bat` dosyasına VS Code'un içinde tıklarsan çalışmaz, yalnızca içindeki yazılar görünür; onun yerine `F5` kullan.
`F5` başka bir şey açarsa soldaki **Run and Debug** simgesine tıkla (üçgen ve böcek; kısayolu `Ctrl+Shift+D`), üstteki
listeden **TarımHayat sitesi** seçeneğini seç ve yeniden dene.

---

## 3. Kendini yönetici yap

Önce siteye üye ol, sonra hesabına yönetici yetkisi ver.

1. Siteyi aç (2. bölüm) ve sağ üstteki **Hesap Oluştur** düğmesine bas.
2. Rolünü seç ve **Devam Et** düğmesine bas.
3. Ad soyadını, e-postanı ve en az 8 karakterli bir şifre yaz. E-posta olarak **Supabase'e üye olduğun adresi** kullan;
   Supabase'in hazır e-posta göndericisi başka adreslere ileti atmaz
   ([kaynak](https://supabase.com/docs/guides/auth/auth-smtp)).
4. "KVKK aydınlatma metnini okudum." kutusunu işaretle ve **Hesap Oluştur** düğmesine bas.
5. "E-postanı onayla" yazarsa, site açıkken gelen kutundaki bağlantıya tıkla. Yazmazsa zaten giriş yapmışsındır.
6. Supabase'te [SQL Editor](https://supabase.com/dashboard/project/_/sql/new) sayfasını aç.
7. Boş alana aşağıdaki satırı yapıştır. Tırnakların arasına kendi e-postanı yaz:

   ```sql
   select private.make_admin('ornek@eposta.com');
   ```

8. **Run** düğmesine bas.
9. Altta "ornek@eposta.com artık yönetici." yazar. "Bu e-postayla kayıtlı üye yok" yazarsa adresi kontrol et.
10. Siteye dön ve sayfayı yenile (`F5`).
11. Sol menünün altında **Yönetim Paneli** çıkar. Adres çubuğuna `localhost:3000/admin` yazarak da açabilirsin.

**Ekibine birini eklemek** için SQL gerekmez: kişi siteye üye olur, sen **Yönetim Paneli → Üyeler** sekmesinde onu
ararsın, **Ekip Yetkisi** düğmesine basar, **Moderatör** ya da **Yönetici** seçip **Kaydet** dersin. Moderatör ilanları,
belgeleri, şikâyetleri, uyuşmazlıkları, destek taleplerini, piyasa fiyatını ve içerikleri yönetir. Üyeleri askıya almak, yetki
vermek ve ayarları değiştirmek yalnızca yöneticiye açıktır.

---

## 4. Yönetim panelini doldur

Hepsi **Yönetim Paneli** içindedir. Üstteki sekmelerden birine tıklayarak geçersin.

### 4.1 İletişim bilgilerin (Ayarlar)

1. **Ayarlar** sekmesini aç. En üstte **Ödeme ve iletişim** kutusu vardır.
2. **Destek e-postası** satırında kaleme bas, adresini yaz, **Kaydet** de.
3. **Destek telefonu** satırını aynı şekilde doldur.
4. **Öncelikli destek saatleri** satırı boştur. Belli saatlerde hemen yanıt verebileceksen o saatleri yaz (örneğin
   "Hafta içi 09:00 – 18:00"); Yardım Merkezi'nde **Öncelikli destek** kutusu görünür ve oradan yazılanlar sırada öne
   geçer. Söz veremiyorsan boş bırak.
5. **Emanet ödeme** kapalı kalsın (5.6'da anlatılıyor).

Boş bıraktığın bilgi sitede hiç görünmez.

### 4.2 Piyasa fiyatları

1. **Piyasa fiyatı** sekmesini aç.
2. **Kaynak** kutusuna fiyatı nereden aldığını yaz. Sitede fiyatın yanında görünür.
3. Yanındaki tarih düğmesinden günü seç.
4. Bildiğin ürünlerin fiyatını yaz, bilmediklerini boş bırak. Örnek yazım: `1.250,50`
5. İstersen alttaki bölge tablosuna dana ve kuzu karkas fiyatlarını yaz.
6. **Fiyatları Kaydet** düğmesine bas.

90 günden eski fiyat sitede görünmez; ayda en az bir kez güncelle. Arpa, mısır, yonca balyası, süt yemi ve canlı
büyükbaş için yayında yeterli ilan olunca site her gece orta fiyatı kendisi hesaplar. Aynı gün için senin yazdığın
fiyat önceliklidir.

### 4.3 Hibe ve sigorta kartları

7 kart hazır: genel bilgi ve resmî sayfa bağlantısı içerir, tutar ve tarih yazmaz. Yeni bir program eklemek için:

1. **İçerik** sekmesini aç, **Hibe ve sigorta** düğmesine bas.
2. **Yeni Bilgi Kartı** düğmesine bas.
3. Bölümü, başlığı, açıklamayı ve varsa resmî sayfanın adresini yaz.
4. **Kaydet** düğmesine bas. Kart hemen **Finansman** sayfasında görünür.

Kredi için bir şey girmen gerekmez: hesaplayıcıda faiz oranını ziyaretçi kendisi ayarlar.

### 4.4 Canlı seminerler

1. **İçerik → Canlı seminerler** bölümünü aç, **Yeni Seminer** düğmesine bas.
2. Başlığı, günü ve saati, süreyi, konuşmacıyı yaz.
3. **Katılım bağlantısı** kutusuna toplantı adresini yapıştır (`https://` ile başlar).
4. **Kaydet** düğmesine bas.

Bağlantıyı yalnızca seminere kaydolan üyeler görür. Onlara başlamadan yaklaşık bir saat önce hatırlatma gider.

### 4.5 Duyurular

Piyasayla ilgili duyuruların yeri **İçerik → Piyasa notları** bölümüdür. **Yeni Piyasa Notu** ile yazdığın not, Piyasa
Endeksi sayfasındaki "Piyasa bülteni" bölümünde görünür ve 45 gün sonra kendiliğinden kalkar. En çok son 6 not
gösterilir. Bunun dışında genel bir duyuru alanı yoktur.

Sık gelen soruları **İçerik → Sık sorulanlar** bölümüne eklersen Yardım Merkezi'nde görünür.

### 4.6 Dersler

6 dersin (24 bölüm) metni başlangıç için yazıldı; içlerinde video yok. **Siteyi duyurmadan önce bir veteriner hekime ve bir
ziraat mühendisine okut.** Düzeltmek için **İçerik → Dersler** bölümünde dersin **Bölümler** düğmesine, sonra bölümün
yanındaki kaleme bas. Bir dersi gizlemek için dersin kalemine bas, **Sitede yayında** düğmesini kapat ve kaydet.

### 4.7 Onay bekleyen ilanlar

Her yeni ilan 0 ile 100 arasında bir risk puanı alır. Puanı **20 ve altında** olan hemen yayınlanır, üstünde olan
**İlan onayı** sekmesinde seni bekler. Puanlar toplanır:

| Neden | Puan |
|---|---|
| Üyenin hiçbir doğrulaması yok (telefon, kimlik, ÇKS, meslek ya da işletme belgesi) | 20 |
| Hesap 3 günden yeni | 15 |
| Hayvan, makine, kiralama ya da yem ilanında fotoğraf yok | 15 |
| Açıklama 20 karakterden kısa | 8 |
| Metinde telefon ya da bağlantı var | 25 |
| Kapora, ön ödeme ya da IBAN isteniyor | 30 |
| Aynı ilan zaten var | 15 |
| Son 90 günde en az iki ilanı reddedilmiş | 25 |
| Son 24 saatte 20 ilanı zaten yayına girmiş (işletme ya da meslek belgesi onaylı üyeler hariç) | 25 |
| Fiyat benzer ilanlardan çok düşük ya da çok yüksek | 30 |

Örnek: yeni üye olmuş, hiçbir belgesi olmayan birinin ilk ilanı 20 + 15 = 35 puan alır ve onayını bekler. Aynı kişinin
hesabı 3 günü doldurunca sorunsuz bir ilanı 20 puan alır ve hemen yayınlanır. SMS kurulana kadar (5.7) telefon
doğrulanamadığı için başta ilanların çoğu buraya düşer.

1. **İlan onayı** sekmesinde ilana tıkla, fotoğraflarına ve metnine bak.
2. Uygunsa **Onayla**, değilse **Reddet** düğmesine bas. Ret gerekçesi üyeye gönderilir.

Kuralı değiştirmek için **Ayarlar → İlanlar** kutusunda **Kendiliğinden onaylanan en yüksek risk puanı** satırını bul:
`-1` yazarsan her ilan seni bekler, `35` yazarsan yeni üyelerin sorunsuz ilanları da beklemez, `100` yazarsan hepsi
anında yayınlanır.

Bir ilanı 5 farklı üye şikâyet ederse site onu yayından alır ve bu sekmeye düşürür. Sahibi ilanı düzenlese de sen
onaylamadan yayına dönmez; onaylarsan o ilanın açık şikâyetleri kapanır.

Bir üye günde en çok 200 ilanı yayına gönderebilir (`listing_publish_daily_limit`); tabloyla toplu yüklenen taslaklar
yayına gönderilene kadar günlük ilan sınırına sayılmaz.

### 4.8 Panelde her gün bakacakların

Sekme adının yanındaki sayı, bekleyen iş sayısıdır.

| Sekme | Ne yaparsın? |
|---|---|
| **İlan onayı** | Bekleyen ilanları onaylar ya da reddedersin. Yanındaki **Sistem sağlığı** kutusu veritabanının doluluğunu ve otomatik görevleri gösterir. |
| **Doğrulamalar** | **Belgeyi Aç** ile bakar, adı eşleşiyorsa onaylarsın; üyeye rozet verilir. |
| **Şikâyetler** | **Yersiz**, **Gereği Yapıldı** ya da **Kaldır** dersin. |
| **Uyuşmazlıklar** | Alıcı ve satıcıyla yazışır, sonunda **Kaydı Sonuçlandır** dersin. |
| **Destek** | Soruları yanıtlarsın. "Öncelikli" etiketli olanlar üstte durur. |

---

## 5. Herkese açmadan önce

Aşağıdakiler bitmeden siteyi duyurma.

- [ ] 5.1 E-posta gönderimi kuruldu
- [ ] 5.2 E-posta onayı açık
- [ ] 5.3 Site adresi Supabase'e yazıldı
- [ ] 5.4 KVKK metni tamamlandı ve hukukçuya okutuldu
- [ ] 5.5 Yedek, plan ve hesap güvenliği
- [ ] 5.6 Emanet ödeme kapalı
- [ ] 5.7 SMS kuruldu (isteğe bağlı)
- [ ] 5.8 Harita (ziyaretçi artınca)
- [ ] 5.9 Son deneme yapıldı

### 5.1 E-posta gönderimi (zorunlu)

Üyelere hesap onayı ve şifre yenileme e-postası gider. Supabase'in hazır göndericisi yalnızca proje ekibindeki
adreslere, saatte en çok 2 e-posta atar ([kaynak](https://supabase.com/docs/guides/auth/auth-smtp)). Bu yüzden kendi
göndericini bağlaman gerekir.

1. Alan adını al (6. bölümdeki 1. adım). E-postalar bu adla gidecek.
2. Bir e-posta gönderme hizmetine üye ol. Supabase'in belgesinde anılanlar: Resend, AWS SES, Postmark, Twilio SendGrid,
   ZeptoMail, Brevo ([kaynak](https://supabase.com/docs/guides/auth/auth-smtp)).
3. Hizmetin yönergesini izleyip alan adını orada doğrula.
4. Hizmette "link tracking" (bağlantı izleme) varsa kapat; onay bağlantılarını bozabilir
   ([kaynak](https://supabase.com/docs/guides/deployment/going-into-prod)).
5. Hizmetin "SMTP" sayfasındaki sunucu adresini (host), portu, kullanıcı adını ve şifreyi bul.
6. Supabase'te [Authentication → Emails → SMTP Settings](https://supabase.com/dashboard/project/_/auth/smtp) sayfasını aç.
7. **Enable custom SMTP** düğmesini aç.
8. Gönderen adresini (ör. `bilgi@alanadin.com`), gönderen adını (TarımHayat) ve 5. adımdaki bilgileri yaz, kaydet.
9. [Authentication → Rate Limits](https://supabase.com/dashboard/project/_/auth/rate-limits) sayfasını aç. Saatlik
   e-posta sınırı 30'dur ([kaynak](https://supabase.com/docs/guides/auth/auth-smtp)); çok üye bekliyorsan yükselt.

**E-postaları Türkçeleştir.** Hazır metin İngilizcedir. Türkçe, TarımHayat görünümlü iki şablon proje klasöründe hazır
durur: `supabase/eposta/kayit-onayi.html` ve `supabase/eposta/sifre-yenileme.html`. Ücretsiz planda Supabase, şablonu ancak
kendi göndericin bağlıyken değiştirmene izin verir
([kaynak](https://supabase.com/docs/guides/auth/auth-email-templates)); bu yüzden önce yukarıdaki adımları bitir.

1. [Email Templates](https://supabase.com/dashboard/project/_/auth/templates) sayfasını aç.
2. **Confirm sign up** şablonuna tıkla. Konu (Subject) kutusuna şunu yaz: `TarımHayat hesabını onayla`
3. VS Code'da `supabase/eposta/kayit-onayi.html` dosyasını aç. `Ctrl+A` ile hepsini seç, `Ctrl+C` ile kopyala.
4. Supabase'teki metin kutusunun içini sil, `Ctrl+V` ile yapıştır ve **Save** düğmesine bas.
5. **Reset password** şablonunda aynısını `supabase/eposta/sifre-yenileme.html` dosyasıyla yap. Konu:
   `TarımHayat: yeni şifre bağlantın`

Şablonlardaki `{{ .SiteURL }}` ve `{{ .TokenHash }}` yazılarına dokunma; bağlantı onlardan oluşur. Bağlantı doğrudan
siteni açar (`/onay` ve `/sifre-yenile` sayfaları) ve üye oradaki düğmeye basınca geçerli olur. Bu yüzden 5.3'teki
**Site URL** doğru yazılmış olmalı.

### 5.2 E-posta onayı açık olsun (zorunlu)

Önce 5.1'i bitir. Yoksa yeni üyeler onay e-postasını alamaz ve giriş yapamaz.

1. Supabase'te [Authentication → Sign In / Providers](https://supabase.com/dashboard/project/_/auth/providers) sayfasını aç.
2. **Email** satırına tıkla.
3. **Confirm email** düğmesi açık değilse aç.
4. Aynı yerdeki **Minimum password length** kutusuna `8` yaz. Site zaten en az 8 karakter ister; bu ayar kuralı
   veritabanı tarafında da zorunlu kılar ([kaynak](https://supabase.com/docs/guides/auth/password-security)).
5. **Save** düğmesine bas.

Şu an bu düğme kapalıdır: üye olan kişi e-postasını onaylamadan girer. Deneme için kolaylıktır; siteyi duyurmadan önce aç.

### 5.3 Site adresini Supabase'e yaz (zorunlu)

E-postadaki bağlantılar bu ayara göre açılır. Site yayına çıkınca yap.

1. [Authentication → URL Configuration](https://supabase.com/dashboard/project/_/auth/url-configuration) sayfasını aç.
2. **Site URL** kutusuna sitenin adresini yaz: `https://alanadin.com` (sonunda `/` olmasın).
3. **Redirect URLs** listesine `https://alanadin.com/**` ekle. Bu satır `/sifre-yenile` ve üyelikten sonra açılan bütün
   sayfaları kapsar.
4. Siteyi kendi bilgisayarında denemeyi sürdüreceksen `http://localhost:3000/**` ve `http://localhost:3001/**` satırlarını
   da ekle.
5. Kaydet.

Supabase, yayındaki sitede yıldız yerine tam adres yazmayı öneriyor
([kaynak](https://supabase.com/docs/guides/auth/redirect-urls)). Öyle yapacaksan en az şu ikisini ekle:
`https://alanadin.com/ana-sayfa` ve `https://alanadin.com/sifre-yenile`.

### 5.4 KVKK metni (zorunlu)

1. VS Code'da `apps/web/lib/pages/legal.dart` dosyasını aç.
2. Dosyanın başında şu iki satırı bul:

   ```dart
   const _controller = '[Veri sorumlusunun adı ya da unvanı]';
   const _address = '[Veri sorumlusunun açık adresi]';
   ```

3. Köşeli ayraçları ve içindekileri silip kendi adını ya da şirket unvanını ve açık adresini yaz. Baştaki ve sondaki tek
   tırnaklar kalsın, yazdığın metinde kesme işareti kullanma.
4. `Ctrl+S` ile kaydet ve siteyi yeniden hazırla (2. bölümdeki `yenile` satırı).
   Aynı iki satır telefon uygulamasında da vardır: `mobile/lib/features/legal/privacy.dart`. Onları da doldur ve kurulum
   dosyasını yeniden hazırla (9.2).
5. Sitede **KVKK Aydınlatma Metni** sayfasını (`/kvkk`) aç. "Site sahibi tamamlamalı" uyarısı kalkmış olmalı.
6. Metni bir hukukçuya okut. Özellikle şunları sor:
   - Veriler Almanya'da (Frankfurt) saklanıyor. Yurt dışına aktarım için ne yapmam gerekiyor?
     ([KVKK duyurusu](https://www.kvkk.gov.tr/Icerik/8170/Yurt-Disina-Kisisel-Veri-Aktariminda-Kullanilacak-Standart-Sozlesmelerde-Dikkat-Edilmesi-Gereken-Hususlara-Iliskin-Kamuoyu-Duyurusu))
   - Veri sorumluları siciline (VERBİS) kaydolmam gerekiyor mu?
     ([kayıt istisnası duyurusu](https://www.kvkk.gov.tr/Icerik/7646/Kamuoyu-Duyurusu-Veri-Sorumlulari-Siciline-Kayit-Yukumlulugune-Iliskin-Istisna-Kriterinde-Degisiklik-Yapilmasi-Hakkinda-))
   - İlan sitesi olarak Ticaret Bakanlığı'nın ETBİS sistemine kaydolmam gerekiyor mu?
     ([ETBİS](https://ticaret.gov.tr/ic-ticaret/elektronik-ticaret/elektronik-ticaret-bilgi-sistemi-etbis))

Metin, sitenin gerçekte sakladığı bilgileri anlatır. Mesaj, teklif, uyuşmazlık ve telefon görüntüleme kayıtlarının
kendiliğinden silinme süresi yoktur; hukukçun süre isterse Claude'a söyle.

### 5.5 Yedek, plan ve hesap güvenliği

Supabase projesi ücretsiz planda açıldı. Ücretsiz planda:

- Otomatik yedek yoktur ([kaynak](https://supabase.com/docs/guides/platform/backups)).
- Yedi gün boyunca az kullanılan proje duraklatılır, site o sürede çalışmaz
  ([kaynak](https://supabase.com/docs/guides/platform/free-project-pausing)).
- Veritabanı 500 MB, dosyalar 1 GB ile sınırlıdır ([kaynak](https://supabase.com/pricing)).

Yapılacaklar:

1. Siteyi duyurmadan önce [plan sayfasına](https://supabase.com/pricing) bak. Pro planda günlük yedek 7 gün saklanır ve
   proje duraklatılmaz. Güncel ücret o sayfada yazar.
2. Ücretsiz planda kalacaksan haftada bir Claude'a "Supabase veritabanının yedeğini al" yaz.
3. İki durumda da yedeğe üyelerin yüklediği fotoğraf ve belgeler girmez
   ([kaynak](https://supabase.com/docs/guides/platform/backups)).
4. Supabase hesabında iki adımlı girişi aç; bu hesaba giren biri bütün siteyi yönetebilir
   ([yönerge](https://supabase.com/docs/guides/platform/multi-factor-authentication)).
5. [Realtime → Settings](https://supabase.com/dashboard/project/_/realtime/settings) sayfasında **Allow public access**
   düğmesini kapat ve kaydet. Site anlık mesaj ve bildirimleri yalnızca üyeye özel kanallardan alır; düğme kapalıyken
   başkası senin projende herkese açık kanal açamaz ([kaynak](https://supabase.com/docs/guides/realtime/settings)).
   Kapattıktan sonra iki hesapla mesajlaşmayı dene; mesaj anında düşmüyorsa düğmeyi geri aç ve Claude'a yaz.

### 5.6 Emanet ödeme kapalı kalsın

Emanet ödemede alıcının parasını TarımHayat değil, bu işe izinli (lisanslı) bir ödeme kuruluşu tutar. İzinli kuruluşların
listesini Merkez Bankası yayımlar
([TCMB listesi](https://www.tcmb.gov.tr/wps/wcm/connect/tr/tcmb+tr/main+menu/temel+faaliyetler/odeme+hizmetleri/odeme+kuruluslari)).
Böyle bir kuruluşla sözleşme yapılıp bağlantısı koda eklenene kadar bu hizmet kapalı kalır; **Ayarlar**'daki **Emanet
ödeme** düğmesi de bu sürümde açılmaz.

### 5.7 SMS (isteğe bağlı)

SMS olmadan site e-posta ve şifreyle çalışır; telefon doğrulama adımında "Yakında" yazar. SMS'i açınca:

- Yeni üyeler e-posta yerine telefon numarası ve SMS koduyla kaydolur. E-postayla açılmış hesaplar çalışmaya devam eder.
- Üyeler telefonunu doğrulayabilir ve "Telefon" rozeti alır.
- Her kod için SMS firmasına ücret ödersin.

1. Supabase'in desteklediği bir firmaya üye ol: Twilio, MessageBird, Vonage ya da TextLocal
   ([kaynak](https://supabase.com/docs/guides/auth/phone-login)).
2. Türkiye için gönderen adını kaydettir. Twilio'nun belgesine göre bu kayıt zorunludur ve yaklaşık iki hafta sürer
   ([kaynak](https://www.twilio.com/en-us/guidelines/tr/sms)); erken başla.
3. Supabase'te [Authentication → Sign In / Providers](https://supabase.com/dashboard/project/_/auth/providers) sayfasında
   **Phone** satırını aç, firmanı seç, verdiği bilgileri yaz ve kaydet.
4. Kendi numaranla dene: **Güven Sistemi → Doğrulama adımların → Telefon → Doğrula**.

### 5.8 Harita (ziyaretçi artınca)

Haritalar OpenStreetMap'in ücretsiz sunucusundan gelir. Bu sunucu için hizmet sözü verilmez; fazla kullanan siteyi haber
vermeden kapatabilir ([kaynak](https://operations.osmfoundation.org/policies/tiles/)). Ziyaretçi artınca ücretli bir harita
sağlayıcısına geçmek gerekir. Sağlayıcıya üye olup anahtarını aldığında değişikliği Claude yapar.

### 5.9 Son deneme

1. Başka bir e-posta adresiyle üye ol. Onay e-postası geldi mi?
2. Çıkış yap, giriş sayfasında **Şifremi unuttum** bağlantısına bas. E-posta geldi mi, yeni şifre kaydoldu mu?
3. Telefonundan siteyi aç, fotoğraflı bir ilan ver.
4. Yönetici hesabınla ilanı onayla. İlan pazarda görünüyor mu?
5. İki hesap arasında mesaj ve teklif gönder.
6. İlanın bağlantısını WhatsApp'ta kendine at. Başlık ve fotoğraf çıkıyor mu? (6. bölümdeki ilk iki seçenekte çıkar.)
7. Deneme hesabını sil: **Profil → Ayarlar → Hesabımı Sil**. İlanı da yayından kalkar.

---

## 6. Siteyi yayınla

Üç şey gerekir: bir **alan adı** (`alanadin.com`), siteyi çalıştıracak bir **barındırma hizmeti** ve **HTTPS** (tarayıcıdaki
kilit işareti). HTTPS'siz yayınlama; şifreler korunmaz.

### 6.1 Hangi barındırma?

| Seçenek | Nasıl çalışır? | Kazandırdığı | Dikkat edilecek |
|---|---|---|---|
| **Konteyner çalıştıran hizmet** (ör. [Google Cloud Run](https://docs.cloud.google.com/run/docs/overview/what-is-cloud-run), [Render](https://render.com/docs/docker), [Fly.io](https://docs.fly.io/languages-and-frameworks/dockerfile)) | Site, kendi web sunucusuyla (`seo_gateway`) tek paket hâlinde yüklenir | Google her ilanı kendi başlığı ve metniyle görür, WhatsApp'ta paylaşılan ilan fotoğraflı çıkar, site haritası vardır. HTTPS'i hizmet sağlar | İlk kurulum teknik; ücreti hizmete ve kullanıma göre değişir |
| **Kiralık sunucu (VPS)** | Aynı paket, senin yönettiğin bir sunucuda çalışır | Yukarıdakilerin aynısı ve tam denetim | Güncelleme, güvenlik ve HTTPS sertifikası senin sorumluluğunda; teknik biri gerekir |
| **Yalnızca dosya barındırma** (ör. [Cloudflare Pages](https://developers.cloudflare.com/pages/configuration/serving-pages/), [Netlify](https://docs.netlify.com/manage/routing/redirects/rewrites-proxies/), [Firebase Hosting](https://firebase.google.com/docs/hosting/full-config)) | Yalnızca hazır site dosyaları yüklenir, sunucu programı yoktur | En basit kurulum; site bütün özellikleriyle çalışır | Arama motoru bölümü yoktur: Google ilanların metnini göremez, bu yüzden ilanlar aramada çıkmaz; paylaşılan her bağlantı aynı genel başlıkla görünür, site haritası olmaz |

Ziyaretçilerin çoğunun Google'dan ve WhatsApp'tan gelmesini istiyorsan ilk iki seçenekten biri gerekir. Ücretler sık
değişir; hizmetin kendi fiyat sayfasına bak.

### 6.2 Adımlar

1. Bir alan adı firmasından alan adını al.
2. Seçtiğin barındırma hizmetine üye ol.
3. Claude'a hangi hizmeti seçtiğini yaz ve "siteyi oraya yayınla" de. Şifre istemez; giriş gerektiren adımları sen yaparsın.
4. Alan adını hizmete bağla. Hizmet sana iki üç satırlık bir "DNS kaydı" verir; bunu alan adını aldığın firmanın
   panelindeki DNS bölümüne yazarsın.
5. Tarayıcıda `https://alanadin.com` adresini aç. Kilit işareti görünmeli.
6. 5.3'teki **Site URL** adımını yap.
7. `https://alanadin.com/sitemap.xml` adresini aç. Sayfa adreslerinin listesi görünmeli (dosya barındırmada bu adım yok).
8. [Google Search Console](https://search.google.com/search-console)'a siteni ekle ve site haritası olarak `sitemap.xml` yaz.

### 6.3 Kurulumu yapan kişi için

- **İlk iki seçenek:** paket tarifi `seo_gateway/Dockerfile` dosyasıdır; komutlar ve ayarlar
  [seo_gateway/README.md](../../seo_gateway/README.md) belgesindedir. Tarif Docker olmayan bir bilgisayarda yazıldı ve henüz
  denenmedi; ilk kurulumda küçük bir düzeltme gerekebilir. Yayında `SITE_URL` (sitenin adresi) zorunludur. Sunucu ayaktaysa
  `/saglik` adresi "tamam" yazar.
- **Yalnızca dosya barındırma:** yüklenecek dosyalar aşağıdaki komutla `apps/web/build/web` klasörüne hazırlanır. Bulunamayan
  bütün adresler `index.html` sayfasına yönlendirilmelidir; yoksa ilan bağlantıları açılmaz
  ([kaynak](https://docs.flutter.dev/ui/navigation/url-strategies)).

  ```bash
  cd apps/web
  flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/uretim.json
  ```

  Windows derlemeyi "Uygulama Denetimi ilkesi" yazan bir hatayla durdurursa komutun sonuna `--no-tree-shake-icons` ekle:
  simge dosyaları büyük kalır, site aynıdır.

---

## 7. Veritabanı değişikliği yükle

Bunu çoğunlukla Claude yapar. Kendin yapman gerekirse:

1. VS Code'da üst menüden **Terminal → New Terminal** aç.
2. Terminal bölümünün sağ üstündeki **+** işaretinin yanındaki oka bas ve **Git Bash** seç.
3. Şunu yaz, `Enter`'a bas ve bitmesini bekle:

   ```bash
   bash supabase/yukle.sh --deneme
   ```

   Yeni dosyaları gerçek veritabanında dener, sonra geri alır; hiçbir şey değişmez. Sonunda "✔ Deneme başarılı; her şey
   geri alındı." yazmalı. Yazmıyorsa dur ve ekrandakini Claude'a gönder.
4. Deneme başarılıysa yükle:

   ```bash
   bash supabase/yukle.sh
   ```

   Sonunda "✔ Tamam: … dosya yüklendi." yazar.
5. Sitenin sağlam olduğunu kontrol et:

   ```bash
   bash supabase/canli_kontrol.sh
   ```

   İki geçici üye açar, siteyi baştan sona dener ve açtıklarını siler. Sonunda "All tests passed!" yazmalı.

İki kural:

- `supabase/migrations` klasöründeki yüklenmiş dosyalar **değiştirilmez**. Her değişiklik, sıradaki numarayla yeni bir
  dosya olarak eklenir. Eski dosya değişmişse `yukle.sh` "DURDU" yazar ve hiçbir şey yüklemez.
- Önce veritabanı yüklenir, sonra site yenilenir.

Supabase'te veritabanı şifresini değiştirirsen `.env.supabase` dosyasındaki `VERITABANI_SIFRESI` satırını da güncelle.

---

## 8. Sık karşılaşılan sorunlar

| Gördüğün | Nedeni | Ne yapmalı? |
|---|---|---|
| "Bu siteye ulaşılamıyor" | Siyah pencere kapalı | `siteyi_ac.bat` dosyasını aç; site hazır olunca tarayıcı kendiliğinden açılır |
| Siyah pencerede "port kullanımda olabilir" | Başka bir program 3000 numaralı kapıyı kullanıyor | O programı kapat ya da bilgisayarı yeniden başlat, sonra `siteyi_ac.bat` dosyasını yeniden aç |
| "Veritabanı bağlantısı ayarlanmamış" | Site bağlantı ayarı olmadan hazırlanmış | `apps/web/config/uretim.json` dosyası duruyor mu bak, sonra siteyi `yenile` ile yeniden hazırla |
| Yaptığın değişiklik görünmüyor | Site eski hâliyle açılıyor | `yenile` ile yeniden hazırla, tarayıcıda `Ctrl+F5` bas |
| Her sayfada "Yüklenemedi" | İnternet kesik ya da Supabase projesi duraklatılmış | [Supabase panosunu](https://supabase.com/dashboard) aç; projende **Resume project** düğmesi varsa bas, birkaç dakika bekle |
| Onay ya da şifre e-postası gelmiyor; "Bu adrese e-posta gönderilemiyor" yazıyor | Hazır gönderici yalnızca proje ekibine, saatte 2 e-posta atar | İstenmeyen klasörüne bak; 5.1'i yap |
| Üye olurken "Çok fazla deneme yaptın" | Saatlik e-posta sınırı doldu | Bir saat bekle; kalıcı çözüm 5.1 |
| E-postadaki bağlantı yanlış adresi açıyor | Supabase'te eski site adresi yazıyor | 5.3'ü yap |
| "Bağlantı geçersiz" | Bağlantı daha önce kullanılmış ya da süresi dolmuş | Giriş sayfasından **Şifremi unuttum** ile yenisini iste |
| **Yönetim Paneli** menüde yok | Hesabın yönetici değil ya da sayfa yenilenmedi | `F5` bas; olmadıysa 3. bölümün 6–9. adımlarını yinele |
| Verdiğin ilan pazarda yok | Onay bekliyor | **Profil → İlanlarım**'da durumu yazar; **Yönetim Paneli → İlan onayı**'ndan onayla |
| Telefon doğrulamada "Yakında" | SMS kurulmadı | 5.7 |
| Piyasa sayfasında fiyat yok | Fiyat girilmemiş ya da 90 günden eski | 4.2 |
| `yukle.sh`: "DURDU: … yüklendikten sonra değişmiş" | Yüklenmiş bir dosya değiştirilmiş | Dosyayı eski hâline getirip değişikliği yeni dosyaya yazmak gerekir; Claude'a söyle |
| `yukle.sh`: "Veritabanına bağlanılamadı" | İnternet yok, proje duraklatılmış ya da şifre değişmiş | Supabase panosunu aç; şifreyi değiştirdiysen `.env.supabase` dosyasını güncelle |
| "Bulunamadı: .env.supabase" | Bağlantı dosyası yerinde değil | Dosyayı proje klasörünün en üstüne geri koy |

---

## 9. Telefon uygulaması

Uygulama siteyle aynı veritabanına bağlıdır: sitede açtığın hesapla girersin, telefondan verdiğin ilan sitede de görünür.

### 9.1 Android telefona kur

1. Proje klasöründe `mobile` klasörünü aç. İçindeki `TarimHayat.apk` dosyasını telefonuna gönder (USB kablosu, Google Drive
   ya da WhatsApp'ta kendine mesaj).
2. Telefonda dosyaya dokun.
3. Telefon "bilinmeyen uygulama" diye sorarsa, dosyayı açtığın uygulamaya izin ver ve geri dön. Uygulama mağazadan gelmediği
   için bu soru normaldir.
4. **Yükle** düğmesine bas, bitince **Aç** de.

Aynı dosyayı arkadaşlarına da gönderebilirsin. Yeni bir dosya hazırladığında eskisinin üstüne kurulur; hesaplar ve
ilanlar silinmez.

### 9.2 Kurulum dosyasını yeniden hazırla

Kod ya da KVKK metni değişince gerekir. VS Code'da **Terminal → New Terminal** aç, şu satırları sırayla yaz:

```powershell
cd mobile
flutter build apk --release --no-tree-shake-icons --target-platform android-arm,android-arm64 --dart-define-from-file=../apps/web/config/uretim.json
copy build\app\outputs\flutter-apk\app-release.apk TarimHayat.apk
```

İkinci satır birkaç dakika sürebilir; sonunda "Built build\app\outputs\flutter-apk\app-release.apk" yazar. Hata yazarsa
ekrandakini Claude'a gönder.

### 9.3 Kod yazarken aç

1. Telefonunu USB ile bağla (telefonda "USB hata ayıklama" açık olmalı) ya da Android Studio'dan bir sanal telefon başlat.
2. VS Code'da sağ alttaki cihaz adına tıkla ve telefonu seç.
3. Soldaki **Run and Debug** listesinden **TarımHayat telefon uygulaması** seçeneğini seç, üçgene bas.

### 9.4 Site yayına çıkınca

`apps/web/config/uretim.json` dosyasına sitenin adresini ekle ve dosyayı yeniden hazırla (9.2):

```json
"SITE_URL": "https://alanadin.com"
```

O zamana kadar paylaşılan ilanda bağlantı olmaz; başlık, fiyat, yer ve ilan numarası gider. Şifre yenileme ve
e-posta onayı bağlantıları siteyi açar; bu yüzden onlar da site yayına çıkınca telefonda çalışır.

### 9.5 Mağazaya koymak için eksik olanlar

- **Google Play:** geliştirici hesabı ve sana özel bir imza anahtarı. Bugünkü dosya deneme anahtarıyla imzalıdır; mağaza
  kabul etmez, telefona elle kurulur.
- **iPhone:** kod hazır ama iPhone dosyası yalnızca bir Mac bilgisayarda hazırlanır; ayrıca Apple geliştirici hesabı gerekir.
- **Uygulama kapalıyken bildirim:** Google'ın Firebase hizmetine ücretsiz bir proje açmak gerekir. O zamana kadar
  bildirimler uygulama açıkken görünür.
