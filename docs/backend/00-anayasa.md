# TarımHayat Backend Anayasası

Bu belge backend'in **bağlayıcı kurallarını** ve modüller arası **sabit sözleşmeleri** tanımlar.
SQL, Dart ve betikler bu belgeye uymak zorundadır; çelişki olursa bu belge kazanır. Belgeyi yalnızca ana
koordinatör değiştirir.

- Ürün tanımı (hedefler ve sayfalar): [`docs/urun-ve-mimari-dokumani.md`](../urun-ve-mimari-dokumani.md). Oradaki
  teknoloji önerileri yerine bu belgedeki seçimler geçerlidir.
- İşlev, kova, olay ve hata listesi: [`docs/backend/api.md`](api.md).
- Site sahibinin rehberi (kurulum, yönetim, yayın): [`docs/backend/kurulum.md`](kurulum.md).
- Arayüz: `apps/web/lib/`. Gerçek backend'e bağlıdır; örnek veri yoktur.

---

## 1. Hedef ve ilkeler

1. **Gerçek backend.** Demo / bellek içi / sahte veri kaynağı YOK. Üretim kodunda (`lib/`) sahte depo
   (repository) bulunmaz; sahte nesneler yalnızca `test/` altında olabilir. Bağlantı ayarı verilmeden derlenen
   uygulama sahte veri göstermez, durumu söyleyen tek bir ekran açar.
2. **Supabase üzerinde PostgreSQL.** Backend = PostgreSQL şeması + RLS + RPC (PostgREST) + Supabase Auth +
   Realtime (Broadcast) + Storage. Ayrı uygulama sunucusu yok (tek istisna: `seo_gateway`). Edge Function yok.
3. **Güvenlik veritabanındadır.** İstemciye asla güvenilmez: tablolar API rollerine kapalıdır, okuma ve yazma
   `SECURITY DEFINER` RPC ile yapılır, KVKK verisi ayrı tabloda durur.
4. **Milyonluk ölçek.** Her liste sayfalanır, sayımlar sınırlıdır, sıcak yollar kısmi dizinlidir, sayaçlar
   tetikleyiciyle tutulur, ağır toplamlar zamanlanmış işle önceden hesaplanır, kullanıcı tetiklemeli yazmalar
   hız sınırlıdır. (Ayrıntı: §7.)
5. **Sayfadaki her zerre beslenir.** Bir modül, sahibi olduğu sayfalardaki *her* veri öğesini ve *her*
   eylemi (buton, form, süzgeç, sayaç, rozet, grafik) karşılayan API'yi sunar. Karşılığı olmayan öğe sayfaya konmaz.
6. **Doğrulanmış kod.** SQL gerçek PostgreSQL'de çalıştırılır ve SQL testleriyle sınanır; Dart veri katmanı gerçek
   PostgREST'e karşı bütünleşme testiyle, gerçek proje de canlı kontrolle sınanır (§10, §12).

## 2. Katmanlar

```
apps/web (Flutter Web)  ──►  packages/core_data  ──►  Supabase (PostgREST / Auth / Realtime / Storage)
   sayfalar, widget'lar        depolar + sağlayıcılar        │
   packages/core_ui, theme     packages/core_domain          ▼
                               (saf Dart modeller)        PostgreSQL: public (API) + private (iç) şemaları
seo_gateway (Dart shelf)  ──►  core_data (ziyaretçi yetkisi)  supabase/migrations/*.sql
```

- `supabase/migrations/20260101000NNN_<ad>.sql` — şema (ada göre sırayla uygulanır). Uygulanmış dosya değişmez (§12).
- `supabase/seed/NN_<ad>.sql` — tohum (NN = bağlı olduğu migration numarası). Yalnızca **başvuru verisi**
  (iller, ilçeler, ırklar, markalar, piyasa ürünlerinin adları, genel bilgi kartları, başlangıç dersleri, yardım
  soruları). Sahte kullanıcı / ilan / mesaj tohumlanmaz. **Zamana bağlı gerçek dünya verisi** (faiz oranı, hibe tutarı,
  son başvuru tarihi, piyasa fiyatı, seminer tarihi, video bağlantısı) de tohumlanmaz ve uydurulmaz: bunları personel
  girer; veri yokken sayfa dürüst bir boş durum gösterir.
- `supabase/tests/NN_<ad>.test.sql` — SQL testleri; `supabase/tests/shim/*.sql` — yalnızca yerel test için
  Supabase taklidi ve test yardımcıları.
- `packages/core_domain/` — saf Dart modeller, enum'lar, değer nesneleri, saf iş kuralları.
- `packages/core_data/` — Supabase depoları, satır→model eşleyiciler, Riverpod sağlayıcıları.
- `packages/core_theme/`, `packages/core_ui/` — tema, marka, ortak bileşenler ve görseller.
- `packages/th_backend_testing/` — yerel backend (testler ve deneme sitesi için); `packages/th_testing/` — ekran görüntüsü testi.

**Bağlayıcı seçimler**

| Seçim | Sonucu |
|---|---|
| API yalnızca RPC | Sözlük ve içerik tabloları dışında hiçbir tablo istemciye açılmaz (§4, §6). |
| Fotoğraf yolu saklanır | Veritabanında adres değil depo yolu durur. İlan fotoğrafının yanında `_k` ekli küçük hâli de yüklenir (`a/b.jpg` → `a/b_k.jpg`, `thumbPath`); kartlar onu gösterir. |
| JSON yalnızca `core_data` içinde okunur | Arayüz modellerle çalışır. Tek istisna yönetim panelinin içerik tablolarıdır. |
| Yeniden deneme | `ProviderScope(retry: backendRetry)`: yalnızca ağ hatasında, en çok 3 kez. İş kuralı hatası hemen gösterilir. |
| Ayarlar derlemede verilir | `--dart-define-from-file=config/uretim.json` (`SUPABASE_URL`, `SUPABASE_KEY`). Dosyadaki anahtar herkese açık olandır; gizli anahtar bu dosyaya yazılmaz. |
| Pazar sayfasının durumu adrestedir | Süzgeç, sıralama, görünüm ve sayfa numarası sorgu parametresidir; yenileme, geri tuşu, paylaşılan bağlantı ve kayıtlı arama aynı sonucu açar. |

## 3. Modül haritası ve dosya sahipliği

`NN` = migration numarası = tohum / test dosyası öneki. 100 ve sonrası, uygulanmış modüllere sonradan gelen
değişikliklerdir.

| NN | Modül | SQL | core_domain · core_data dizini | Beslediği sayfalar |
|---|---|---|---|---|
| 01, 05, 99 | **platform** (temel) | `01_extensions_helpers`, `05_platform`, `99_guards`, `tests/shim/*` | `common/` · `backend/` | — (herkesin altyapısı: yetki, bildirim, tercih, depolama, zamanlanmış iş) |
| 02, 03 | **identity** | `02_locations`, `03_identity` | `location/`, `user/` · `auth/`, `location/`, `profile/` | `/giris`, `/kayit`, `/sifre-yenile`, `/profil`, `/uye/:id`, `/kvkk`, üst bar (avatar, konum seçici) |
| 04, 06 | **listing** | `04_listings`, `06_search` | `listing/` · `listing/` | `/ilanlar/hayvan`, `/makine-pazari`, `/kiralama`, `/yem-ve-urunler`, `/ilan/:slug`, `/karsilastir`, `/ilan-ver`, üst bar araması; `/coban-ilanlari`, `/veteriner-hizmetleri`, `/nakliye-agi` sayfalarının **ilan listeleri** (iş / veteriner / nakliye de ilan türüdür) |
| 07 | **engagement** | `07_engagement` | `engagement/` · `engagement/` | favoriler, kayıtlı aramalar, değerlendirme, şikâyet, son bakılanlar, bildirim zili |
| 08 | **messaging** | `08_messaging` | `messaging/` · `messaging/` | `/mesajlar`, ilan sayfasındaki mesaj ve teklif |
| 09 | **herd** | `09_herd` | `herd/` · `herd/` | `/suru-yonetimi` |
| 10, 100 | **services** | `10_services`, `100_service_rules` | `services/` · `services/` | `/coban-ilanlari` (başvuru), `/veteriner-hizmetleri` (randevu, acil çağrı), `/nakliye-agi` (taşıma talebi), `/kiralama` (müsaitlik, kira talebi), `/yem-ve-urunler` (toplu sipariş) |
| 11 | **trust** | `11_trust` | `trust/` · `trust/` | `/guven-sistemi` (doğrulama, emanet, uyuşmazlık) |
| 12 | **finance** | `12_finance` | `finance/` · `finance/` | `/finansman` |
| 13 | **market** | `13_market` | `market/` · `market/` | `/piyasa-raporlari`, pano ve karşılama sayfasındaki fiyatlar |
| 14 | **education** | `14_education` | `education/` · `education/` | `/egitim-danismanlik` |
| 15 | **support** | `15_support` | `support/` · `support/` | `/yardim` |
| 16, 101 | **organization** | `16_organization`, `101_documents_and_org` (ayrıca belge silme) | `organization/` · `organization/` | `/kurumsal` (ekip, davet, devir, kapatma, toplu yükleme) |
| 17 | **home** | `17_home` | `home/` · `home/` | `/` (karşılama), `/ana-sayfa` (pano), site haritası beslemesi |
| 18 | **admin** | `18_admin` | `admin/` · `admin/` | `/admin` |
| 102–105 | **inceleme düzeltmeleri** (birden çok modül) | `102_review_fixes` (hesap, kurum, güven, yükleme sınırı), `103_messaging_services_fixes`, `104_herd_content_fixes` (sürü, piyasa, eğitim, toplu yükleme), `105_listing_fixes` (ilan, arama, favori, ana sayfa) | değişen işlevin modül dizini | değişen işlevin sayfaları; testleri ilgili modülün `NN_*.test.sql` dosyasındadır |
| — | **seo** | (SQL yok; ziyaretçiye açık RPC'leri kullanır) | — | `seo_gateway/`: her adrese kendi başlığı, paylaşım etiketi, yapısal veri ve metin; `sitemap.xml`, `robots.txt` |

Bağımlılık yönü: bir modülün SQL'i yalnızca **kendinden küçük numaralı** dosyalardaki nesnelere bağlanabilir. Daha büyük
numaralı dosyadaki bir işlev **yalnızca plpgsql gövdesinden** çağrılabilir (geç bağlama; ör. `03` içindeki hesap kapatma,
`18` içindeki `private.purge_user_data`); `language sql` gövdelerinden çağrılamaz.

Her modül **kendi tablolarının personel (moderasyon / içerik yönetimi) işlemlerini kendisi** yazar.
`admin` modülü yalnızca çapraz görünümleri sağlar: pano metrikleri, ilan onay kuyruğu, personel yönetimi, kullanıcı
askıya alma, ayarlar, sistem sağlığı, denetim kaydı okuma.

## 4. SQL kuralları

Mevcut dosyaların üslubu örnektir; yeni dosyalar aynı üslupla yazılır.

**Genel**
- Küçük harf SQL, 2 boşluk girinti, dosya başında kutu yorum (kapsam + yazma yolu özeti), bölüm başlıkları
  `-- ── Başlık ───` biçiminde. Yorumlar ve `comment on` metinleri **Türkçe**.
- `public` = API işlevleri ve onların tabloları. `private` = yardımcı işlevler, tetikleyici işlevleri, iç
  tablolar (PostgREST'e kapalı). Eklenti nesneleri `extensions.` önekiyle çağrılır.
- Migration'lar temiz veritabanına sırayla hatasız uygulanmalıdır. **Gerçek projeye uygulanmış dosya değiştirilmez**;
  her değişiklik bir sonraki numarayla yeni dosya olur (100, 101, …). İşlevin küçük bir parçası değişecekse gövde yeniden
  yazılmaz: `private.patch_function('public.x(uuid)', eski, yeni)` parçayı yerinde değiştirir, parça tam bir kez geçmiyorsa durur.
- Zaman: `timestamptz`. "Bugün" gereken yerde `private.today()` (Türkiye saati).
- Para: `numeric(14, 2)` (TRY). Telefon: E.164 (`+905xxxxxxxxx`, `private.normalize_phone`).
- Kimlik: kullanıcıya dönük varlıklar `uuid default gen_random_uuid()`; yüksek hacimli, yalnızca eklenen
  satırlar (mesaj, bildirim, olay, kayıt satırı) `bigint generated always as identity`.
- Kullanıcı metninin uzunluğu sütunda (`check (char_length(x) <= N)`) ve RPC'de (`private.arg_text`) sınırlanır. Kapalı
  kümeler PostgreSQL `enum` türüdür; Türkçe karşılıkları `core_domain` içindedir.
- `created_at timestamptz not null default now()`; değişen tablolarda `updated_at` +
  `before update ... execute function private.set_updated_at()`.
- Yumuşak silme gereken varlıklarda (`listings`, `messages`, `profiles`, `organizations`) `deleted_at`.
- Sorguda kullanılan her yabancı anahtar sütunu dizinlidir. Türkçe metin araması `private.tr_normalize` /
  `private.search_normalize` ile üretilmiş sütun + uygun dizin (önek: `text_pattern_ops`, içerik: `gin_trgm_ops`).

**İşlevler**
- Parametreler `p_` önekli; büyük girdiler tek `p jsonb` gövdesiyle alınır ve `private.arg_*` ile okunur.
- `public` şemasında **aynı adla iki işlev olmaz** (PostgREST aşırı yüklemede belirsizleşir).
- `SECURITY DEFINER` işlevlerde `set search_path = public, extensions, pg_temp` (ya da `''`) zorunludur.
- Tablo tetikleyicileri `private.<tablo>_<zaman>_<olay>()` biçiminde adlandırılır (ör. `listings_before_insert`).
- Salt okuma RPC'leri `stable` işaretlenir (PostgREST GET ile çağrılabilir, CDN önbelleğine girebilir).

**Hata sözleşmesi** — `private.raise_error(p_code, p_detail, p_sqlstate default 'P0001')`
- `MESSAGE` = makinece okunur kod (snake_case, İngilizce); `DETAIL` = kullanıcıya gösterilen Türkçe cümle ("sen" dili).
- SQLSTATE: `42501` yetki / oturum, `PT404` bulunamadı, `P0001` iş kuralı. (`P0002` kullanılmaz:
  PostgREST onu 500 sayar ve açıklamayı "Something went wrong" diye gizler.)
- Ortak kodlar: `auth_required`, `forbidden`, `account_suspended`, `not_found`, `invalid_payload`,
  `missing_field`, `invalid_<alan>`, `rate_limited`, `<şey>_limit`, `already_<durum>`, `<şey>_taken`,
  `invalid_status_transition`. Kodların tam listesi `api.md` belgesindedir; yeni kod oraya da eklenir.
- Dart tarafı bu kodları `AppFailure` alt türlerine çevirir (§9.3) ve `DETAIL` metnini gösterir.

**RLS ve yetkiler**
- Tablo `private.lock_tables('public.x', …)` ile kapatılır: RLS açılır, `anon` ve `authenticated` yetkileri kalkar.
  Politika yazılmaz; erişim yalnızca RPC iledir.
- RPC `select private.expose_rpc(array['public.x(uuid)'], p_to_anon => false)` ile açılır: `PUBLIC` ve `anon` kapanır,
  `authenticated` açılır. Ziyaretçiye açılan her işlev `99_security.test.sql` listesine de yazılır.
- **İçerik (CMS) tabloları** (`faqs`, `info_cards`, `webinars`, `market_bulletins`, `market_products`, `courses`,
  `course_lessons`) `private.setup_content_table('public.x')` ile kurulur: yalnızca personel okur ve yazar, değişiklikler
  `private.audit_row_change()` ile denetim kaydına düşer. Ziyaretçi bu içeriği RPC ile okur.
- Herkese açık okunan tablolar yalnızca sözlüklerdir: `provinces`, `districts`, `breeds`, `machinery_brands`.
- `99_guards` bütün `private` işlevleri kilitler. Ondan sonra çalışan (100+) dosya, yeni `private` işlevini kendisi
  kapatır: `revoke execute on function private.x(...) from public, anon, authenticated;`. Yalnızca RLS politikasının
  çağırdığı yardımcı `authenticated`'a açılır.
- Depolama ve realtime politikaları `th_` önekli; oturum `(select auth.uid())`, personel `(select private.is_staff())`
  biçiminde (initplan) yazılır.
- Kurum paylaşımlı ilan: `owner_id` + isteğe bağlı `organization_id`; düzenleme sahibine, personele ve kurumun
  `owner` / `admin` / `editor` rollerine açıktır (`private.can_edit_listing`).

## 5. Platform (temel) sözleşmeleri — sabit adlar

Aşağıdaki nesneler **platform** modülünce (01, 05) sağlanır; diğer modüller adlarına ve imzalarına güvenebilir.

```sql
-- Metin, hata, ayar (01)
private.tr_normalize(text) · private.search_normalize(text) · private.slugify(text) · private.normalize_phone(text)
private.raise_error(p_code text, p_detail text, p_sqlstate text default 'P0001') returns void
private.setting_int(p_key, p_default) · private.setting_text(...) · private.setting_bool(...)   -- private.app_settings

-- Yetki kısayolları (01, 05)
private.require_user() returns uuid                 -- oturum yoksa auth_required
private.require_active_user() returns uuid          -- + askıda / kapatılmış değil; aksi: auth_required / account_suspended
private.require_staff() · private.require_admin() returns uuid      -- değilse forbidden (42501)
private.is_staff() · private.is_admin() · private.is_system() returns boolean
private.enforce_rate_limit(p_action text, p_setting_key text, p_default integer, p_window interval) returns void
                                                    -- kullanıcı (ziyaretçide IP özeti) sayacını artırır; aşımda rate_limited

-- Erişim kurma: private.lock_tables(...), private.expose_rpc(...), private.setup_content_table(...)   (§4)

-- Girdi okuma: gövdeden doğrulanmış alan; hatada missing_field / invalid_<alan>
private.arg_text(p, 'alan', 'Etiket', en_çok, zorunlu, en_az) · arg_num / arg_int(p, 'alan', 'Etiket', az, çok, zorunlu)
private.arg_bool(p, 'alan', varsayılan) · arg_date / arg_uuid(p, 'alan', 'Etiket', zorunlu)
private.arg_enum(p, 'alan', 'Etiket', 'public.tür', zorunlu) · arg_enums(...)
private.check_own_path(p_path text, p_user_id uuid) returns text     -- dosya kendi klasöründe mi; değilse invalid_file_path

-- Türkçe biçim: private.today(), private.fmt_tl(numeric), private.fmt_date(date), private.fmt_datetime(timestamptz)

-- Bildirimler
private.notify(
  p_user_id uuid, p_category public.notification_category, p_type text,
  p_title text, p_body text default null, p_data jsonb default '{}'::jsonb,
  p_actor_id uuid default null, p_dedupe_key text default null) returns bigint
  -- Kullanıcı konuyu kapattıysa kayıt açmaz ve null döner ('system' her zaman yazılır). dedupe_key verilmişse aynı
  -- kullanıcı + anahtar için ikinci kayıt açılmaz. Kayıttan sonra kullanıcının kanalına 'notification.new' yayınlar.
  -- p_type: '<varlık>.<olay>' (ör. 'listing.approved'). p_data: en az {"route": "/mesajlar?sohbet=<id>"}.

-- Gerçek zamanlı (Supabase Realtime · Broadcast · özel kanal 'user:<uuid>')
private.broadcast_to_user(p_user_id uuid, p_event text, p_payload jsonb) returns void
  -- Yük KÜÇÜK tutulur (kimlikler); istemci ayrıntıyı API'den yeniden çeker. Yayın hatası işlemi asla bozmaz.
  -- Olaylar: message.new, conversation.read, offer.updated, emergency.updated, notification.new. Yeni olay istemcideki
  -- RealtimeHub listesine de eklenir. postgres_changes KULLANILMAZ.

-- Zamanlanmış işler (pg_cron)
private.schedule_job('th_<modül>_<iş>', '*/10 * * * *', $$select private.run_job('<iş>')$$)
  -- <iş> = private.<iş>() returns jsonb. run_job süreyi, sonucu ve hatayı private.job_state tablosuna yazar.
private.run_job_if_stale(p_name text, p_max_age interval) returns void      -- özet bayatsa hemen tazeler

-- Denetim kaydı
private.audit(p_action text, p_entity text, p_entity_id text, p_data jsonb default '{}'::jsonb) returns void

-- Aylık bölümleme (yalnızca eklenen + saklama süreli olay tabloları: audit_log 24 ay, listing_views 2 ay)
private.register_partitioned_table(p_parent regclass, p_keep_months integer) returns void

-- Depolama kovaları (05): listing-photos, avatars, org-media, content-media (herkese açık);
--   verification-docs, chat-media, herd-docs, support-files, escrow-docs (özel). Yol: '<kullanıcı uuid>/<dosya>'.
--   Kendi klasörüne yazma / okuma / silme politikaları hazırdır; farklı erişim gereken kovaya (sohbet, uyuşmazlık)
--   ilgili modül EK politika yazar.

-- Güvenlik denetimi (99_guards): her public tabloda RLS açık mı, SECURITY DEFINER işlevlerde search_path sabit mi, PUBLIC'e
-- açık ya da aynı adlı RPC var mı, API rollerinde beklenmeyen tablo yetkisi var mı → varsa migration HATA verir.
```

**Modüller arası diğer sabit adlar** (sahibi modül sağlar, diğerleri kullanır):

| Ad | Sahibi | Açıklama |
|---|---|---|
| `private.profile_card_json(uuid)` | identity | Herkese açık üye özeti (Dart: `sellerFromJson` → `SellerSummary`) |
| `private.org_role(uuid)`, `private.is_blocked_between(uuid, uuid)` | identity | Kurumdaki rol; engelleme denetimi |
| `private.listing_card_json(uuid)`, `private.listing_cards_json(uuid[])` | listing | İlan kartı (Dart: `listingFromJson` → `Listing`); görünürlük denetimi ÇAĞIRANA aittir |
| `private.moderate_listing(uuid)` | listing | Risk puanını hesaplar, ilanı yayına alır ya da onaya düşürür |
| `private.open_conversation(...)`, `private.post_message(...)`, `private.create_offer(...)` | messaging | Sohbet, mesaj ve teklif açmanın tek yolu; engel, sınır, sayaç, olay ve bildirim burada işlenir |
| `private.purge_user_data(uuid)` | admin | Hesap kapanınca silinecek kişisel kayıtlar; kişisel tablo ekleyen modül buraya da ekler |
| Dart `supabaseClientProvider`, `currentUserIdProvider`, `realtimeHubProvider`, `fileStoreProvider` | platform | §9.3 |

## 6. API biçimi

**Okuma**
- Bütün okumalar **RPC** ile ve **tek gidiş-dönüşte** `jsonb` belge olarak döner (N+1 istemci çağrısı yasak). Bir sayfanın
  açılışı en fazla 2–3 paralel istekle tamamlanır. Doğrudan tablo okuması yalnızca sözlüklerde ve personelin içerik
  tablolarındadır; orada da istemci daima `limit()` kullanır.
- JSON anahtarları `snake_case`; zaman damgaları ISO-8601; para `numeric` → JSON sayı; boş alanlar `null`.

**Sayfalama (zorunlu)**
- Sayfa numaralı listeler (arama sonuçları, tablolar): girdi `p_page integer default 1`, `p_page_size integer default 24`
  (işlev 1..50 aralığına kıstırır; derinlik sınırı `p_page * p_page_size <= 2400`); çıktı
  `{"items": [...], "total": 1234, "total_capped": false, "page": 1, "page_size": 24}`.
  Büyüyebilen listelerde `total` en fazla 10 000'e kadar sayılır (`select count(*) from (select 1 ... limit 10001)`),
  aşarsa `total = 10000, total_capped = true` ("10.000+").
- Akışlar (sohbet, mesaj, bildirim, denetim kaydı): imleçli — girdi `p_before` (kimlik / zaman) + `p_limit` (1..50);
  çıktı `{"items": [...], "next_cursor": <değer|null>}`.

**Yazma**
- Her yazma RPC'dir; RPC yetkiyi, hesabın etkin olduğunu (`private.require_active_user()`), girdiyi ve hız sınırını
  denetler; sonucu gösterilecekse güncel belgeyi döndürür (istemci ikinci kez okumaz). Personelin içerik tabloları istisnadır.
- Yeniden denenebilen oluşturma çağrıları istemcinin ürettiği `client_id` (`uuid`) ile **idempotenttir**.
- Durum makineleri (ilan `04`, teklif `08`, emanet `11`) hem RPC'de hem tetikleyicide ya da tek geçiş işlevinde denetlenir;
  izinli geçişler o migration'larda yazılıdır.

## 7. Ölçek kuralları (milyonlarca kullanıcı)

1. **Her sorgunun dizini vardır.** Sıcak yollar kısmi dizin kullanır
   (`where status = 'active' and deleted_at is null` gibi). Sıralama sütunu dizinin sonundadır.
2. **Sınırsız tarama yok:** her liste `limit`'lidir; `offset` derinliği sınırlıdır; akışlar imleçlidir.
3. **Sayaçlar denormalizedir:** (`favorite_count`, `unread_count`, `listing_count`, `rating_avg`…) tetikleyiciyle
   tutulur; listelerde `count(*)` alt sorgusu çalıştırılmaz.
4. **Ağır toplamlar önceden hesaplanır:** süzgeç sayıları, görüntülenme toplamları, ilanlardan piyasa fiyatı ve yanıt
   oranı zamanlanmış işle özet tablolara yazılır; istek anında özet okunur.
5. **Yalnızca eklenen olay tabloları** (görüntülenme, denetim kaydı) aylık bölümlenir ve saklama süresi dolunca
   bölüm düşürülür. Sohbet mesajları bölümlenmez; `(conversation_id, id)` dizini ve imleçli sayfalama kullanılır.
6. **Yazma yükü hafifletilir:** görüntülenme gibi çok sık olaylar tek satırlık `insert` ile kaydedilir, sayaç
   toplu işle güncellenir; satır kilidi süresi kısa tutulur; `for update` yalnızca gerektiğinde.
7. **Hız sınırı:** başkasına ulaşan ya da depoyu büyüten yazmalar (ilan, mesaj, teklif, şikâyet, destek, sürü kaydı…)
   `private.enforce_rate_limit` ile sınırlanır; kişisel kayıtların (favori, sürü, hesap, arama) ayrıca üst sayısı vardır.
   Panelden ayarlanacak sınır `private.app_settings` satırıdır.
8. **Gerçek zamanlı:** kullanıcı başına tek özel Broadcast kanalı (`user:<uid>`); yükler küçük.
9. **Politika maliyeti:** politikalarda `(select auth.uid())` initplan kalıbı; politika içinde başka tabloya
   bakılacaksa `SECURITY DEFINER` + `stable` yardımcı ve ilgili dizin.
10. **İstemci:** aynı veri iki kez istenmez (Riverpod önbelleği), liste kartları tek çağrıda gelir, görseller
    yüklenmeden önce istemcide küçültülür.

## 8. Güvenlik ve KVKK

- Kişisel veri (telefon, e-posta, ad-soyad, belge) yalnızca `profile_private` ve özel kovalardadır; başka
  tabloya **kopyalanmaz**, herkese açık JSON'a **girmez**. İstisna, işlemin kendi iletişim bilgisidir (acil çağrıdaki telefon,
  destek talebindeki ve davetteki adres); hesap kapanınca silinir. Üyenin telefonu yalnızca `reveal_seller_phone` ve
  `reveal_contact_phone` ile, sahibi izin verdiyse ve kayıt tutularak gösterilir.
- Personel yetkisi JWT alanına değil `private.staff` tablosuna dayanır. İlk yönetici SQL Editor'den
  `private.make_admin('e-posta')` ile, sonrakiler panelden (`admin_set_staff`) atanır.
- `SECURITY DEFINER` RPC, çağıranın kimliğini **yalnızca** `auth.uid()`'den alır; gövdedeki `owner_id` /
  `user_id` gibi alanlara güvenmez. İstemcinin yazamayacağı sütunlar (rozet, sayaç, durum, onay) gövdeden okunmaz.
- Engelleme (`user_blocks`) mesajlaşma, teklif, başvuru, randevu, acil çağrı gibi kişiler arası her işlemde uygulanır.
- Askıya alınmış (`profiles.is_suspended`) hesap yazma yapamaz; yayındaki ilanları kalkar.
- Depolama: yol ilk klasörü yükleyenin `uid`'sidir; özel kovalar süreli imzalı URL ile okunur; günlük yükleme sayısı
  sınırlıdır. Personel sohbet ve sürü dosyalarını okuyamaz. Üye, incelemesi biten doğrulama belgesini silebilir.
- IP adresi yazılmaz; hız sınırı ve tekil görüntülenme için günlük, geri çevrilemeyen özeti kullanılır (`private.visitor_key`).
- Dinamik SQL'de daima `format('%I', ...)` / `%L`; arama girdileri `private.search_normalize` ile
  temizlenir (LIKE joker karakterleri dahil).
- Hesap silme: istemci önce `check_account_closing` ile sorar, dosyaları siler, sonra `delete_my_account` çağırır.
  `private.close_account` ilanları kaldırır, kişisel veriyi siler, profili "Ayrılmış üye" yapar ve giriş bilgisini kaldırır.
  Askıdaki ya da uyuşmazlığı süren hesap kapatılamaz.
- `apps/web/lib/pages/legal.dart` (KVKK metni) gerçekte saklananı anlatır: tablo, saklama süresi, dış hizmet ya da silme
  kuralı değişirse metin de değişir.

## 9. Dart kuralları

### 9.1 Genel
- Dart 3.13, `analysis_options.yaml` kuralları (tek tırnak, dönüş türü zorunlu, `avoid_dynamic_calls`,
  `strict-casts`, `strict-raw-types`). `dart analyze` **sıfır** uyarı / hata ile geçmelidir.
- `packages/` altında her public üye Türkçe `///` belge yorumuna sahiptir. Arayüz metinleri Türkçe ve "sen" dilindedir.
- Kod üretimi (build_runner, freezed, json_serializable) **yok**. Riverpod 3.x elle yazılır
  (`Provider`, `FutureProvider.autoDispose.family`, `NotifierProvider`, `AsyncNotifierProvider`).

### 9.2 core_domain (saf Dart)
- Değişmez (`const` kuruculu, `final` alanlı) sınıflar ve kayıt türleri (record); eşitlik gereken yerde `ValueEquality`.
  JSON bilgisi içermez.
- Veritabanı karşılığı olan enum'lar `implements DbEnum, Labeled` (+ gerekiyorsa `Sluggable`); `dbValue`
  PostgreSQL enum değeriyle **birebir aynı**; `fromDb / tryFromDb` yardımcıları vardır.
- Kullanıcıya gösterilen etiket, birim ve özet satırları burada üretilir (`label`, `priceLabel`…); biçimlendirme `Fmt` /
  `TrText` ile, girdi denetimi `Validators` ile yapılır.
- Tüm modüller `core_domain.dart` / `core_data.dart` üzerinden tek ad alanına aktarıldığından sınıf ve sağlayıcı adları
  **depo genelinde benzersizdir**.
- Sayfalama türleri: `Paged<T>` (sayfa numaralı; `totalLabel`, `totalPages`, `hasMore`), `CursorPage<T>`
  (`items`, `nextCursor`, `append`).

### 9.3 core_data
Her modül dizininde `<modül>.dart` (yalnızca export) ve `<modül>_repository.dart` (depo sınıfı + sağlayıcıları) bulunur;
eşleyiciler büyükse `<modül>_mappers.dart` dosyasına ayrılır (`xFromJson`).
- Depo tek bir sınıftır, arayüzü yoktur. Testte sağlayıcısı değiştirilir (`xRepositoryProvider.overrideWith…`).
- Depo metotları **yalnızca `AppFailure` fırlatır**: RPC çağrıları `callMap` / `callMapOrNull` / `callList` / `call` ile
  yapılır (hata burada çevrilir); tablo, Auth ve Storage çağrıları `guard(() async { ... })` ile sarılır.
- Depo, kullanıcı kimliğini parametre olarak almaz; sunucu `auth.uid()` kullanır.
- Kullanıcıya bağlı sağlayıcılar `ref.watch(currentUserIdProvider)` ile oturum değişiminde yenilenir; canlı olayla
  yenilenecek olan `ref.refreshOn(const ['message.new', …])` kullanır (kopan bağlantı kurulunca da çalışır).
- Platformun sağladığı `backend/` API'si (sabit adlar):

```dart
class BackendConfig { url, key; const BackendConfig.fromEnvironment(); bool get isConfigured; }

final supabaseClientProvider = Provider<SupabaseClient>(...);        // uygulama ve testler verir
final currentUserIdProvider  = NotifierProvider<..., String?>(...);  // null = ziyaretçi
final isSignedInProvider     = Provider<bool>(...);
final realtimeHubProvider    = Provider<RealtimeHub?>(...);          // ziyaretçide null
final fileStoreProvider      = Provider<FileStore>(...);
final clockProvider          = Provider<DateTime Function()>(...);   // testte sabitlenir
Duration? backendRetry(int retryCount, Object error);

Future<T> guard<T>(Future<T> Function() body);                       // her hatayı AppFailure'a çevirir
AppFailure mapBackendError(Object error);

extension JsonRead on JsonMap {                                      // str, integer, dbl, boolean, time, obj, mapList,
  ...                                                                // strList, listOf + ...OrNull çeşitleri
}                                                                    // time: yerel saate çevirir; yalın gün yerel gece yarısı
Paged<T> pagedFromJson<T>(JsonMap json, T Function(JsonMap) item);
CursorPage<T> cursorPageFromJson<T>(JsonMap json, T Function(JsonMap) item);

class RealtimeHub { Stream<RealtimeEvent> get events; Stream<void> get reconnected; }     // RealtimeEvent(name, payload)
class FileStore {
  Future<String> upload(FileBucket bucket, Uint8List bytes, {required String extension, required String contentType, String? name});
  String publicUrl(FileBucket bucket, String path);
  Future<String> signedUrl(FileBucket bucket, String path, {Duration expiresIn = const Duration(minutes: 30)});
  Future<void> remove(FileBucket bucket, List<String> paths);
}
String thumbPath(String path);                                       // 'a/b.jpg' → 'a/b_k.jpg'
```
- Hata eşlemesi (`mapBackendError`): `auth_required` → `UnauthorizedFailure`; SQLSTATE `42501` → `ForbiddenFailure`
  (oturum yoksa `UnauthorizedFailure`); `PT404` / `not_found` → `NotFoundFailure`; `rate_limited` / `*_limit` →
  `RateLimitFailure`; `already_*` / `*_taken` / `conflict` / `invalid_status_transition` / `23505` → `ConflictFailure`;
  kalan iş kuralları ve `23514` / `22P02` / `23502` / `22003` / `22007` / `22008` → `ValidationFailure`; ağ / zaman aşımı /
  502–504 → `NetworkFailure`; diğerleri `UnknownFailure`. İleti olarak PostgREST `details` (Türkçe) kullanılır.

### 9.4 Arayüz (`apps/web/lib`)
- `app/` (yönlendirme, kabuk, tarayıcı ve dosya işleri), `pages/` (sayfa başına bir dosya), `widgets/` (paylaşılanlar).
- Veri `AsyncBody` ile (yükleniyor / hata + yeniden dene / içerik), eylem `runAction` ve `ActionButton` ile
  çalıştırılır (hata iletisi, meşgul düğme, girişe yönlendirme tek yerdedir). Boş durum `EmptyState` ile dürüstçe söylenir.

### 9.5 Testler
- `packages/core_domain/test/`, `packages/core_data/test/unit/` — ağsız birim testleri. `rpc_contract_test.dart`, depoların
  çağırdığı her işlevi ve parametre adını migration'larla karşılaştırır.
- `packages/core_data/test/integration/` — `th_backend_testing` ile **gerçek PostgREST + PostgreSQL**'e karşı uçtan uca depo
  testleri. `packages/core_data/test/live/` — gerçek projede uçtan uca kontrol (yalnızca §12'deki betikle).
- `apps/web/test/` — sahte depolarla sayfa testleri; `seo_gateway/test/` — web sunucusunun testleri.
- `supabase/tests/NN_<modül>.test.sql` — RLS, RPC, tetikleyici, durum makinesi testleri; `99_security.test.sql` — dışa
  açık yüzey.

## 10. Yerel test altyapısı

Bu makinede Docker / Supabase CLI yoktur. Yerine `<depo>/.devtools` altında taşınabilir **PostgreSQL 17** ve
**PostgREST** vardır (`supabase/tests/setup_local_tools.sh` indirir; `supabase/tests/local_pg.sh start` başlatır;
sunucu `127.0.0.1:54329`, kullanıcı `postgres`, parolasız).

```bash
bash supabase/tests/run_local.sh                                   # tüm migration + tohum + test
bash supabase/tests/run_local.sh th_b --legacy-grants              # aynısı, tabloları API'ye açık başlayan eski proje düzeninde
bash supabase/tests/run_local.sh th_herd --tests="09 99"          # hepsini kurar, yalnızca seçilen testleri koşar
bash supabase/tests/run_local.sh th_herd --keep --no-tests         # veritabanını sakla
```

- **Veritabanı adı çakışması olmasın:** aynı anda çalışan her iş kendi `th_<ad>` adını verir.
- `tests/shim/00_supabase_shim.sql` Supabase'in hazır nesnelerini taklit eder (roller, `auth.users`,
  `auth.uid()`, `storage.*`, `realtime.*`, `cron.*`, PostGIS'in kullanılan işlevleri). Gerçek PostGIS / Realtime
  yerine geçmez; eksik bir Supabase nesnesi gerekiyorsa taklide eklenir.
- **SQL test yardımcıları** (`tests/shim/01_test_helpers.sql`, `test` şeması):

```sql
test.make_user(p_role text default 'producer', p_full_name text default null, p_email text default null,
               p_phone text default null, p_meta jsonb default '{}'::jsonb) returns uuid  -- auth.users'a ekler (tetikleyici profili açar)
test.make_staff(p_role text default 'moderator') returns uuid
test.login(p_user_id uuid) · test.login_anon() · test.logout()    -- üye / ziyaretçi / sistem bağlamı
test.ok(koşul, 'etiket') · test.eq(gelen, beklenen, 'etiket')
test.raises(p_sql text, p_code text, p_label text)                -- p_sql çalışınca MESSAGE = p_code hatası beklenir
test.row_count(p_sql text, p_expected bigint, p_label text)
```
  Test dosyası biçimi: `begin; ... do $$ ... $$; ... rollback;` — başarısızlıkta `raise exception`
  (betiği durdurur), başarıda sessiz. Her senaryo hem **izinli** hem **izinsiz** yolu sınar.
- **Yerel backend** (`packages/th_backend_testing`): PostgREST'in önünde Supabase'in Auth, Storage ve Realtime uçlarını
  karşılayan küçük bir geçit; istemci gerçek `supabase` paketidir.

```dart
final backend = await LocalBackend.start();                        // migration'lı şablonu kopyalar, PostgREST'i başlatır
final ali = await backend.createUser(fullName: 'Ali Kaya', role: 'producer');   // gerçek kayıt ucundan; ali.client oturumlu
final ziyaretci = backend.anonClient();
await backend.makeStaff(ali.id);                                   // 'admin' ya da role: 'moderator'
await backend.sql(r'update … where id = $1::uuid', [id]);          // süper kullanıcı SQL'i
await backend.dispose();
```

- **Deneme sitesi:** aşağıdaki komut aynı backend'i sabit portta açık tutar ve `apps/web/config/<ayar>.json` dosyasını
  yazar; site o ayarla derlenince gerçek projeye dokunmadan denenir (`--sms` ile SMS kodu daima `123456`).

```bash
dart run packages/th_backend_testing/bin/serve.dart --port=54700 --db=th_yerel2 --ayar=yerel2 --sms
cd apps/web && flutter build web --release --dart-define-from-file=config/yerel2.json --output=build/yerel2
```

## 11. Paralel çalışma kuralları

- Aynı anda çalışan herkes **aynı çalışma ağacındadır** (worktree kullanılmaz: `.devtools` ve `.dart_tool` oraya taşınmaz):
  - Yalnızca sana verilen dosyalara yaz (§3). Başka dosyada değişiklik gerekiyorsa yapma; raporunda bildir.
  - Depoyu değiştiren git komutlarını (`git add`, `commit`, `stash`, `checkout`, `switch`, `restore`, `reset`,
    `clean`) **çalıştırma**; kayıt noktalarını yalnızca ana koordinatör alır. `git status` / `git diff` /
    `git log` serbesttir.
- Ağır komutlar **daima** `bash tools/heavy.sh <komut>` ile çalıştırılır (`dart analyze`, `dart test`,
  `dart pub get`, `flutter …`): betik komutları makine genelinde sıraya sokar (aynı anda en fazla 2).
  `dart test` daima `--concurrency=1`; `flutter analyze` (tüm depo) yerine `dart analyze <ilgili dizinler>`.
- Mevcut dosyalar topluca yeniden biçimlendirilmez (fark okunabilir kalmalı).
- Yerel PostgreSQL sunucusunu durdurma / yeniden başlatma; yalnızca kendi `th_<ad>` veritabanını kullan.
- `.yedek/`, `.devtools/` ve `third_party/` klasörlerine dokunma.

## 12. Betikler ve yayın akışı

| Komut | Ne yapar |
|---|---|
| `siteyi_ac.bat` (`yenile`) | Siteyi derler (yoksa ya da `yenile` ile), `seo_gateway` ile `http://localhost:3000` adresinde açar |
| `bash supabase/uzak.sh -c "…"` / `-f dosya` | Gerçek projenin veritabanında `psql` çalıştırır |
| `bash supabase/yukle.sh --deneme` | Yüklenmemiş migration ve tohumları gerçek sunucuda tek işlemde dener, sonunda geri alır; projede üye yoksa SQL testlerini de koşar |
| `bash supabase/yukle.sh` | Yüklenmemiş dosyaları, her birini kendi işleminde yükler ve kaydeder |
| `bash supabase/canli_kontrol.sh` | Gerçek projede iki geçici üyeyle uçtan uca kontrol; sonunda açtıklarını siler |

- Bağlantı bilgisi yalnızca kökteki `.env.supabase` dosyasındadır (git'e girmez, ekrana yazılmaz). Gizli
  (`secret` / `service_role`) anahtar hiçbir istemciye ve `seo_gateway`'e verilmez.
- Yüklenen dosyalar `supabase_migrations.schema_migrations` ve `seed_files` tablolarında özetleriyle tutulur. Uygulanmış bir
  migration değişirse `yukle.sh` "DURDU" der ve hiçbir şey yüklemez. Değişen tohum yeniden çalıştırılır; `on conflict` ile
  yazıldığı için personelin düzenlediği içeriği ezmez.
- Veritabanı değişikliğinin sırası: yeni migration → `run_local.sh` (iki yetki düzeninde) → bütünleşme testleri →
  `yukle.sh --deneme` → `yukle.sh` → `canli_kontrol.sh` → siteyi yeniden derle. Yeni site eski veritabanına çıkmaz.
- Hangi dosyaların yüklü olduğunu veritabanı bilir; `yukle.sh --deneme` yüklenmemişlerin sayısını yazar.
