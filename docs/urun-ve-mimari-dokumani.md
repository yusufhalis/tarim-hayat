# TarımHayat Web Platformu — Kapsamlı Ürün ve Teknik Mimari Dokümantasyonu

TarımHayat, Türkiye'nin tarım ve hayvancılık ekosistemini uçtan uca dijitalleştiren, üreticiyi, alıcıyı, çobanı, veterineri, nakliyeciyi ve finansal kurumları tek çatı altında buluşturan yeni nesil bir Tarım-Ticaret (Agri-Commerce) ve Dijital Çiftlik Yönetimi (Agri-SaaS) platformudur. Mobil uygulamanın ardından geliştirilecek olan TarımHayat Web Platformu, milyonlarca kullanıcının masaüstü, tablet ve mobil tarayıcılar üzerinden yüksek hızda ticaret yapabilmesini, büyük ölçekli çiftlik ve kooperatiflerin sürülerini geniş ekranda yönetebilmesini ve arama motorları üzerinden milyonlarca ilana anında ulaşabilmesini hedefler.

## 1. Projenin Amacı, Vizyonu ve Çözdüğü Sorunlar

Türkiye tarım ve hayvancılık sektörü yüksek ticaret hacmine rağmen büyük ölçüde geleneksel, dağınık ve kayıt dışı yöntemlerle işlemektedir. TarımHayat Web Platformu bu yapıyı modernize etmek için tasarlanmıştır.

- **Aracısız ve Şeffaf Ticaret:** Üreticinin hayvanını, yemini, mahsulünü veya tarım makinesini doğrudan gerçek alıcıya ulaştırarak komisyon kayıplarını azaltmak ve bölgesel fiyat şeffaflığı sağlamak.
- **Uçtan Uca Güven Mekanizması:** Kimlik, telefon ve ÇKS (Çiftçi Kayıt Sistemi) doğrulaması ile sahte ilan ve dolandırıcılık riskini ortadan kaldırmak; emanet (escrow) ödeme modeliyle yüksek tutarlı alım-satımları güvence altına almak.
- **Dijital Sürü ve İşletme Yönetimi:** Defter ve kâğıt üzerinde tutulan küpe, aşı, doğum, süt verimi ve yem gideri kayıtlarını bulut tabanlı, raporlanabilir ve hatırlatmalı bir dijital sisteme taşımak.
- **Kırsal İş Gücü ve Hizmet Erişimi:** Güvenilir çoban/tarım işçisi bulma, 7/24 acil veteriner hekime ulaşma ve canlı hayvan standartlarına uygun nakliye aracı temin etme süreçlerini dakikalara indirmek.
- **Finansal ve Bilgiye Dayalı Güçlenme:** Çiftçilerin devlet hibeleri, tarım kredileri, TARSİM sigortaları ve güncel ziraat/hayvancılık eğitimlerine tek merkezden erişmesini sağlamak.

### Ekosistem Paydaşları ve Kullanıcı Rolleri

| Kullanıcı Rolü | Platformdaki Temel İhtiyacı | Web Platformunun Sağladığı Avantaj |
|---|---|---|
| Bireysel Üretici / Çiftçi | Hayvan/ürün satışı, sürü takibi, hibe ve veteriner erişimi | Kolay ilan yönetimi, aşı/gider tabloları, ücretsiz eğitim |
| Büyük Çiftlik & Kooperatifler | Çoklu sürü yönetimi, toplu alım-satım, personel bulma | Geniş ekranda toplu Excel/CSV veri aktarımı ve finansal raporlar |
| Alıcı / Tüccar / Kasap | Bölgeye ve ırka göre hızlı, güvenilir hayvan tedariki | Harita tabanlı gelişmiş filtreleme ve yan yana ilan karşılaştırma |
| Çoban & Tarım İşçileri | Güvenilir işveren, şeffaf maaş ve konaklama şartları | Doğrulanmış işveren profilleri ve tek tıkla başvuru |
| Veteriner Hekim & Klinikler | Saha randevuları, toplu aşılama talepleri, acil müdahale | Bölgesel hizmet vitrini, dijital muayene/aşı kayıt entegrasyonu |
| Nakliyeci & Lojistik Firmaları | Boş dönüş yapmadan sürekli canlı hayvan/ürün yükü bulma | Güzergâh bazlı talep eşleştirme ve araç kapasite vitrini |
| Makine & Yem Bayileri | Traktör, ekipman, kiralama ve toptan yem satışı | Kurumsal mağaza sayfası ve yüksek hacimli teklif yönetimi |

## 2. Teknoloji Yığını ve Milyonluk Ölçek Mimarisi

Milyonlarca eşzamanlı kullanıcıya kesintisiz hizmet verebilmek için web platformu Flutter Web (WebAssembly) ve bulut tabanlı ölçeklenebilir mikroservis/modüler backend mimarisi üzerine inşa edilir.

### 2.1. Ön Yüz (Frontend) — Flutter Web & Dart 3.x

| Katman | Teknoloji / Yaklaşım | Kullanım Amacı |
|---|---|---|
| Framework & Dil | Flutter Web (Dart 3.x) | Mobil uygulama ile %75–85 oranında ortak kod paylaşımı (domain, data, providers, theme) |
| Derleme Motoru | WebAssembly (wasm / skwasm) | JavaScript yerine Wasm ile tarayıcıda 60–120 FPS akıcılık, daha hızlı ilk açılış ve düşük bellek tüketimi |
| Durum Yönetimi | Riverpod (Code Generation) | Tip güvenli, reaktif ve test edilebilir global/sayfa bazlı durum ve önbellek yönetimi |
| Yönlendirme (Routing) | GoRouter (Path URL Strategy) | `#` işareti olmadan temiz web adresleri (`/ilanlar/buyukbas/simental-duve`), tarayıcı ileri/geri ve derin bağlantı (deep link) desteği |
| Tasarım & Tema | Adaptive Material 3 + Orman-Obsidyen Tema | Aydınlık ve karanlık mod desteği; Masaüstü (>=1200px), Tablet (600-1199px) ve Mobil Web (<600px) kırılım noktaları |
| Çevrimdışı & Kurulum | PWA (Progressive Web App) | Kırsalda zayıf internet bağlantısında dahi temel verilerin önbellekten açılması ve masaüstüne uygulama olarak kurulabilmesi |
| Harita & Veri Görselleştirme | Mapbox / Google Maps Web + fl_chart | İlan yoğunluk haritası, nakliye rotaları, süt verimi ve çiftlik gelir-gider grafikleri |

**Kritik Mimari Karar — Hibrit SEO Stratejisi:** Flutter Web doğası gereği tek sayfa uygulaması (SPA) olarak çalışır. Milyonlarca kullanıcının Google'da "Konya satılık Simental düve" veya "Erzurum çoban ilanı" aradığında doğrudan TarımHayat'a ulaşabilmesi için Hibrit Mimari uygulanır: Arama motoru botlarına (Googlebot vb.) ve sosyal medya önizlemelerine hafif, statik/SSR (Server-Side Rendered) HTML meta etiketleri ile ilan özetleri sunulurken, etkileşimli uygulama deneyimi yüksek hızlı Flutter Web Wasm katmanında çalışır.

### 2.2. Arka Yüz (Backend) ve Milyonluk Trafik Altyapısı

```text
[Kullanıcılar: Web (Flutter Wasm) / Mobil (iOS & Android)]
                          │
            [Global CDN & WAF (Cloudflare)]
       (DDoS Koruması, Görsel WebP/AVIF, Edge Cache)
                          │
                 [API Gateway & Load Balancer]
                          │
    ┌─────────────────────┼─────────────────────┐
    ▼                     ▼                     ▼
[Çekirdek API]     [Arama Motoru]       [Gerçek Zamanlı Katman]
(İlan, Kullanıcı,  (Meilisearch /       (WebSocket: Mesajlaşma,
 Sürü, Finans)      Elasticsearch)       Canlı Teklif, Bildirim)
    │                     │                     │
    ▼                     ▼                     ▼
[PostgreSQL + PostGIS]  [Redis Cluster]   [Nesne Depolama (S3/R2)]
(Read Replicas,         (Oturum, Hız      (İlan Fotoğrafları,
 Konum Sorguları)        Sınırlama, Önbellek)  Aşı/ÇKS Belgeleri)
```

- **Veritabanı (PostgreSQL + PostGIS):** İlişkisel veriler, emanet işlem kayıtları ve PostGIS eklentisi sayesinde "bana 25 km mesafedeki veterinerler ve büyükbaş ilanları" gibi coğrafi sorgular milisaniyeler içinde yürütülür. Milyonluk trafikte Primary (Yazma) + Read Replicas (Okuma) ayrımı yapılır.
- **Arama ve Filtreleme (Elasticsearch veya Meilisearch):** Yazım hatalarını tolere eden (ör. "simantal" yazınca "Simental" getiren), ırk, yaş, ağırlık, il/ilçe ve fiyat aralığına göre anlık sayım yapan yüksek hızlı arama katmanı.
- **Önbellekleme (Redis Cluster):** Popüler vitrin ilanları, il/ilçe listeleri, piyasa fiyatları ve kullanıcı oturumları bellekte tutularak veritabanı yükü %80'in üzerinde azaltılır.
- **Medya ve CDN:** Yüklenen tüm ilan fotoğrafları sunucu tarafında otomatik olarak sıkıştırılıp WebP/AVIF formatına çevrilir ve kenar sunuculardan (Edge CDN) servis edilir.
- **Güvenlik ve KVKK:** TLS 1.3 şifreleme, JWT + Refresh Token mimarisi, SMS/2FA doğrulama, rol tabanlı erişim kontrolü (RBAC), rate-limiting ve Türkiye KVKK mevzuatına tam uyumlu veri maskeleme (telefon numarası gizleme, şifreli belge saklama).

## 3. Web Sitesi Sayfa Haritası ve Her Sayfanın Detaylı Amacı

TarımHayat Web Platformu toplam 18 ana sayfa/modül etrafında kurgulanır. Mobil uygulamadaki tüm ekranlar geniş ekran ergonomisine uyarlanırken, web'in doğasına özgü kurumsal, analitik ve yönetim sayfaları da sisteme eklenir.

### A. Vitrin, Keşif ve Kimlik Sayfaları

**1. Kurumsal Tanıtım ve Karşılama Sayfası (`/`)**
- Amacı: Platforma ilk kez gelen ziyaretçilere TarımHayat'ın değer önerisini saniyeler içinde anlatmak, güven oluşturmak ve kullanıcıyı ilan aramaya veya kayıt olmaya yönlendirmek.
- Ana Bileşenler: Hızlı kategori/konum arama çubuğu, canlı ekosistem istatistikleri (aktif ilan, doğrulanmış üretici, kayıtlı hayvan sayısı), modül tanıtım kartları, mobil uygulama (App Store / Google Play) QR kod bağlantıları ve başarı hikâyeleri.

**2. Giriş, Kayıt ve Çoklu Doğrulama Merkezi (`/giris`, `/kayit`)**
- Amacı: Kullanıcıların bireysel üretici, kurumsal işletme, veteriner, nakliyeci veya çoban rolüyle güvenli şekilde hesap açmasını sağlamak.
- Ana Bileşenler: Telefon/OTP ve e-posta ile giriş, rol seçimi, KVKK/açık rıza onayı ve ilerleyen aşamada e-Devlet/ÇKS kimlik doğrulama akışı.

**3. Ana Sayfa — Akıllı Tarım Panosu (`/ana-sayfa`)**
- Amacı: Giriş yapmış kullanıcının platforma açılan ana komuta merkezidir. Kullanıcının seçtiği il/ilçeye göre kişiselleştirilmiş ilanları, hızlı modül kısayollarını ve güncel duyuruları tek ekranda sunar.
- Web'e Özel Avantaj: Mobildeki dikey akış yerine sol kenarda sabit navigasyon menüsü, üstte global arama + konum seçici + karanlık/aydınlık mod anahtarı, ortada geniş vitrin banner'ı, 8'li hızlı kategori ızgarası ve çok sütunlu Öne Çıkan İlanlar vitrini yer alır.

### B. Pazaryeri ve Ticaret Sayfaları

**4. Hayvan Alım-Satım Pazaryeri (`/ilanlar/hayvan`)**
- Amacı: Büyükbaş, küçükbaş, damızlık, kurbanlık, süt hayvanı ve besilik kategorilerinde Türkiye genelindeki tüm canlı hayvan ilanlarının aranması, filtrelenmesi ve incelenmesi.
- Web'e Özel Avantaj: Masaüstünde sol sabit filtre paneli (Irk, Yaş, Canlı Ağırlık, Cinsiyet, Fiyat Aralığı, İl/İlçe, Onaylı Satıcı, Aşı Durumu), ortada liste/ızgara görünüm seçeneği ve sağda isteğe bağlı etkileşimli harita görünümü aynı anda kullanılır.

**5. İlan Detay ve Yan Yana Karşılaştırma Sayfası (`/ilan/:slug`)**
- Amacı: Alıcının satın alma kararını güvenle vermesi için hayvanın/ürünün tüm teknik, sağlık ve satıcı bilgilerini şeffaf biçimde sunmak.
- Ana Bileşenler: Tam ekran yakınlaştırılabilir fotoğraf/video galerisi, temel özellik kartları (yaş, ağırlık, ırk, cinsiyet, küpe doğrulaması), konum haritası, satıcı güven puanı ve doğrulama rozetleri, Anlık Mesaj Gönder / Teklif Ver / Ara aksiyonları, İlanları Karşılaştır aracı (en fazla 4 ilanı tablo halinde kıyaslama) ve benzer ilan önerileri.

**6. Tarım Makinesi Pazarı ve Kiralama Hizmetleri (`/makine-pazari`, `/kiralama`)**
- Amacı: Traktör, biçerdöver, römork, balya makinesi ve tarımsal ekipmanların hem satılık hem de günlük/sezonluk/operatörlü kiralık ticaretini tek merkezden yürütmek.
- Ana Bileşenler: Satılık / Kiralık / Tüm İlanlar sekmeleri, marka-model-yıl-çalışma saati filtreleri, kiralama müsaitlik takvimi ve anlık kira teklifi isteme modülü.

**7. Yem ve Tarımsal Ürün Pazarı (`/yem-ve-urunler`)**
- Amacı: Üreticilerin süt yemi, besi yemi, arpa, mısır silajı, yonca balyası, sertifikalı tohum ve organik gübre gibi girdilere doğrudan üreticiden veya fabrikadan toptan/perakende ulaşmasını sağlamak.
- Ana Bileşenler: Protein oranı, tonaj/çuval bazlı birim fiyat karşılaştırması, nakliye dahil/hariç filtresi ve toplu sipariş teklif formu.

**8. İlan Verme Sihirbazı ve Toplu İlan Yükleme (`/ilan-ver`)**
- Amacı: Hem bireysel çiftçinin 2 dakikada hatasız ilan yayınlamasını hem de büyük çiftliklerin/bayilerin yüzlerce ilanı tek seferde sisteme aktarmasını sağlamak.
- Ana Bileşenler: 3 adımlı yönlendirmeli akış (1. Kategori ve Teknik Bilgiler → 2. Sürükle-Bırak Fotoğraf/Video Yükleme → 3. Haritada Konum İşaretleme ve Önizleme). Web sürümünde ek olarak kurumsal hesaplar için Excel/CSV Toplu İlan Yükleme aracı bulunur.

### C. İş Gücü ve Saha Hizmetleri Sayfaları

**9. Çoban ve Tarım İşçisi İstihdam Ağı (`/coban-ilanlari`)**
- Amacı: Sürü sahipleri ile deneyimli çobanları ve mevsimlik tarım işçilerini şeffaf çalışma koşullarıyla eşleştirmek.
- Ana Bileşenler: İş Arayan ve İş Veren sekmeleri, hayvan sayısı (büyükbaş/küçükbaş), maaş aralığı, SSK/konaklama/aile evi filtreleri, deneyim yılı ve önceki işveren referans rozetleri.

**10. Veteriner Hizmetleri ve 7/24 Acil Saha Desteği (`/veteriner-hizmetleri`)**
- Amacı: Hayvan sağlığı acillerinde veya rutin sürü bakımında en yakın uzman veteriner hekime ve kliniğe hızla ulaşılmasını sağlamak.
- Ana Bileşenler: Veterinerler / Klinikler ve Hizmet Türleri (Toplu Aşılama, 7/24 Acil Doğum, Ultrason/Gebelik, Suni Tohumlama) sekmeleri, mesafe sıralaması, puan/yorum sistemi, tek tıkla randevu ve acil arama kartı.

**11. Canlı Hayvan ve Tarımsal Ürün Nakliye Ağı (`/nakliye-agi`)**
- Amacı: Satın alınan hayvanların hayvan refahına uygun, belgeli araçlarla; yem ve mahsullerin ise zamanında ve ekonomik biçimde taşınmasını sağlamak.
- Ana Bileşenler: Hayvan Nakli ve Ürün Nakli sekmeleri, çıkış–varış ili seçerek güzergâh bazlı araç arama, araç kapasitesi (kamyonet, çift katlı tır), rampa/havalandırma özellikleri ve boş dönüş (ekonomik yük) eşleştirme listesi.

### D. Akıllı Çiftlik Yönetimi, Veri ve Finans Sayfaları

**12. Hayvan Sağlık ve Dijital Sürü Kayıt Sistemi (`/suru-yonetimi`)**
- Amacı: Çiftliklerin her bir hayvanını küpe numarasıyla dijital ikiz olarak takip ettiği, sağlık, verim ve kârlılık analizlerini yaptığı SaaS yönetim paneli.
- Web'e Özel Avantaj: Geniş ekranda tüm sürünün aranabilir veri tablosu, yaklaşan aşıların aylık takvim görünümü, hayvan bazlı süt verimi eğrisi grafikleri, soy ağacı (pedigree) diyagramı, yem/veteriner gider dökümü ve tek tıkla PDF/Excel Çiftlik Raporu dışa aktarımı.

**13. Çiftçi Finansmanı, Hibe ve Maliyet Merkezi (`/finansman`)**
- Amacı: Üreticilerin finansmana erişimini kolaylaştırmak ve tarımsal yatırımlarını veriye dayalı planlamalarına yardımcı olmak.
- Ana Bileşenler: Güncel devlet hibeleri ve TKDK/IPARD destek rehberi, banka tarım kredisi karşılaştırma ve taksit hesaplama aracı, TARSİM hayvan/ürün sigortası bilgilendirme ekranı, Besi Kârlılık ve Yem Rasyon Maliyet Hesaplayıcısı.

**14. Canlı Tarım ve Hayvancılık Piyasa Endeksi (`/piyasa-raporlari`)**
- Amacı: Platforma her gün milyonlarca organik ziyaretçi çeken, sektörün referans fiyat kaynağı olmak.
- Ana Bileşenler: Bölgelere göre güncel dana/kuzu karkas kesim fiyatları, çiğ süt tavsiye fiyatları, ortalama canlı hayvan ve yem/arpa/yonca endeks grafikleri, haftalık piyasa bülteni.

### E. İletişim, Eğitim ve Güven Sayfaları

**15. Gerçek Zamanlı Mesajlaşma ve Teklif Merkezi (`/mesajlar`)**
- Amacı: Alıcı, satıcı, veteriner, nakliyeci ve işverenlerin telefon numarası paylaşma zorunluluğu olmadan güvenli, kayıtlı ve anlık iletişim kurmasını sağlamak.
- Web'e Özel Avantaj: Masaüstü split-view (sol sütun sohbet listesi, orta alan canlı mesajlaşma, sağ sütun ilgili ilan özeti ve hızlı fiyat teklifi/pazarlık kartı) düzeni.

**16. Eğitim ve Uzman Danışmanlık Akademisi (`/egitim-danismanlik`)**
- Amacı: Modern hayvancılık, sürü besleme, buzağı ölümlerini azaltma, tarımsal sulama ve dijital çiftçilik konularında üretici bilincini artırmak.
- Ana Bileşenler: Video ders kütüphanesi, mevsimsel bakım rehberleri, ziraat mühendisleri ve veteriner hekimlere soru sorma forumu ve canlı çevrimiçi seminer (webinar) takvimi.

**17. Güven Sistemi ve Emanet Ödeme Merkezi (`/guven-sistemi`)**
- Amacı: Yüksek tutarlı tarım ve hayvancılık ticaretinde tarafların birbirine güvenle ödeme yapmasını ve olası anlaşmazlıkların adil çözülmesini sağlamak.
- Ana Bileşenler: TarımHayat Emanet (Escrow) çalışma şeması (alıcı ödemeyi havuza yatırır, hayvan/ürün teslim edilip onaylanınca para satıcıya aktarılır), kimlik/ÇKS doğrulama adımları, güvenli ticaret kontrol listesi ve 7/24 uyuşmazlık çözüm merkezi.

### F. Hesap, Kurumsal Yönetim ve Destek Sayfaları

**18. Profil, Kurumsal İşletme Paneli ve Yardım Merkezi (`/profil`, `/kurumsal`, `/yardim`)**
- Amacı: Kullanıcının kendi ilanlarını, favorilerini, bildirim tercihlerini, doğrulama belgelerini ve tema ayarlarını tek yerden yönetmesini; kurumsal üyelerin ise ekip arkadaşlarına alt yetkiler tanımlamasını sağlamak.
- **Yönetim & Moderasyon Paneli (`/admin` — Sadece Yetkili Ekip):** İlan onay kuyruğu, yapay zekâ destekli spam/sahte ilan tespiti, ÇKS/veteriner diploma doğrulama, emanet ödeme takibi ve anlık sistem sağlığı metrikleri.

## 4. Mobil ve Web Ortak Kod Mimarisi (Monorepo Yapısı)

Mevcut Flutter mobil uygulamasını sıfırdan yeniden yazmak yerine Melos veya standart Dart Workspace tabanlı bir Monorepo yapısına geçilerek bakım maliyeti yarı yarıya düşürülür:

```text
tarim-hayat/
├── packages/
│   ├── core_theme/          # AppColors (Orman-Obsidyen Dark/Light), tipografi, TarimLogo
│   ├── core_domain/         # ListingModel, AnimalRecord, Job, Vet, Logistics modelleri
│   ├── core_data/           # REST/GraphQL/WebSocket istemcileri, Riverpod provider'ları
│   └── core_ui/             # Responsive yardımcılar, ortak kartlar ve butonlar
├── apps/
│   ├── mobile/              # Mevcut Android & iOS uygulaması (alt navigasyon barlı)
│   └── web/                 # Yeni Flutter Web Wasm uygulaması (sol sidebar + çok sütunlu grid)
└── seo_gateway/             # İlan ve piyasa sayfaları için hafif SSR/SEO ön katmanı
```

## 5. Milyonluk Ölçek İçin Performans ve Kalite Hedefleri

| Metrik | Hedef Değer | Uygulanan Teknik Strateji |
|---|---|---|
| İlk Anlamlı Boyama (FCP) | < 1.5 saniye | Flutter WebAssembly (skwasm), ertelenmiş kütüphane yükleme (deferred loading), CDN |
| API Yanıt Süresi (P95) | < 150 ms | Redis önbellekleme, Elasticsearch indeksleme, PostgreSQL okuma replikaları |
| Eşzamanlı Kullanıcı Kapasitesi | 500.000+ anlık / Milyonlarca aylık | Yatay otomatik ölçekleme (Kubernetes HPA), stateless servisler, kuyruk (RabbitMQ/Kafka) |
| Hizmet Sürekliliği (Uptime) | %99.95 | Çoklu erişilebilirlik bölgesi (Multi-AZ), otomatik yedekleme, sıfır kesintili dağıtım |
| Görsel Trafik Tasarrufu | %65+ daha az veri | Otomatik WebP/AVIF dönüşümü, cihaza uygun çözünürlükte önbellekli yükleme |

## 6. Aşamalı Geliştirme Yol Haritası

- **Faz 1 — Çekirdek Web ve Monorepo Kurulumu (1–3. Hafta):** Mevcut mobile projesindeki theme, models ve providers katmanlarının ortak pakete taşınması; Flutter Web Wasm yapılandırması, Responsive kabuk (WebShell: üst bar + sol menü + karanlık mod) ve Landing Page'in yayına alınması.
- **Faz 2 — Pazaryeri ve Saha Hizmetleri (4–7. Hafta):** Hayvan Alım-Satım, İlan Detay + Karşılaştırma, Makine/Kiralama, Yem Pazarı, Çoban İlanları, Veteriner ve Nakliye sayfalarının çok sütunlu masaüstü arayüzleriyle tamamlanması.
- **Faz 3 — Akıllı Çiftlik, Mesajlaşma ve Finans (8–11. Hafta):** Hayvan Sağlık & Sürü Yönetimi grafik/tablo paneli, gerçek zamanlı WebSocket Mesajlaşma, Çiftçi Finansmanı, Eğitim Akademisi ve Güven/Emanet modüllerinin devreye alınması.
- **Faz 4 — SEO, Kurumsal Portal ve Yük Testi (12–14. Hafta):** Hibrit SEO katmanının bağlanması, Piyasa Endeksi sayfası, Kurumsal Toplu İlan Yükleme, güvenlik/sızma testleri ve milyonluk trafik simülasyonu (k6/Locust) sonrası canlıya geçiş.
