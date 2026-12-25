# TarımHayat Backend Anayasası

Bu belge backend'in **bağlayıcı kurallarını** ve modüller arası **sabit sözleşmeleri** tanımlar.
Her modülün tasarımı (`docs/backend/tasarim/NN-<modül>.md`) ve kodu bu belgeye uymak zorundadır.
Çelişki olursa bu belge kazanır; belgeyi yalnızca ana koordinatör değiştirir.

Ürün tanımı: [`docs/urun-ve-mimari-dokumani.md`](../urun-ve-mimari-dokumani.md) (18 sayfa / modül).
Onaylanmış arayüz: `apps/web/lib/` (şu an örnek veriyle çalışıyor: `apps/web/lib/data/data.dart`).

---

## 1. Hedef ve ilkeler

1. **Gerçek backend.** Demo / bellek içi / sahte veri kaynağı YOK. Üretim kodunda (`lib/`) sahte depo
   (repository) bulunmaz; sahte nesneler yalnızca `test/` altında olabilir.
2. **Supabase üzerinde PostgreSQL.** Backend = PostgreSQL şeması + RLS + RPC (PostgREST) + Supabase Auth +
   Realtime (Broadcast) + Storage. Ayrı uygulama sunucusu yok (tek istisna: `seo_gateway`). Edge Function yok.
3. **Güvenlik veritabanındadır.** İstemciye asla güvenilmez: her `public` tabloda RLS açık, iş kuralı içeren
   her yazma `SECURITY DEFINER` RPC ile, sütun düzeyinde yetki, KVKK verisi ayrı tabloda.
4. **Milyonluk ölçek.** Her liste sayfalanır, sayımlar sınırlıdır, sıcak yollar kısmi dizinlidir, sayaçlar
   tetikleyiciyle tutulur, ağır toplamlar zamanlanmış işle önceden hesaplanır, kullanıcı tetiklemeli yazmalar
   hız sınırlıdır. (Ayrıntı: §7.)
5. **Sayfadaki her zerre beslenir.** Bir modül, sahibi olduğu sayfalardaki *her* veri öğesini ve *her*
   eylemi (buton, form, süzgeç, sayaç, rozet, grafik) karşılayan API'yi tanımlar. Ürün dokümanındaki
   "Ana Bileşenler" de API düzeyinde desteklenir.
6. **Doğrulanmış kod.** SQL gerçek PostgreSQL'de (yerel) çalıştırılır ve SQL testleriyle sınanır; Dart
   veri katmanı gerçek PostgREST'e karşı bütünleşme testiyle sınanır (§10).

## 2. Katmanlar

```
apps/web (Flutter Web)  ──►  packages/core_data  ──►  Supabase (PostgREST / Auth / Realtime / Storage)
   sayfalar, widget'lar        depolar + sağlayıcılar        │
   packages/core_ui/theme      packages/core_domain          ▼
                               (saf Dart modeller)        PostgreSQL: public (API) + private (iç) şemaları
seo_gateway (Dart shelf)  ──►  PostgREST (anon)           supabase/migrations/*.sql
```

- `supabase/migrations/2026010100000NN_<ad>.sql` — şema (ada göre sırayla uygulanır).
- `supabase/seed/NN_<ad>.sql` — tohum (NN = bağlı olduğu migration numarası). Yalnızca **başvuru verisi**
  (iller, ilçeler, ırklar, markalar, kategori sözlükleri, yardım içerikleri). Sahte kullanıcı / ilan / mesaj
  tohumlanmaz. **Zamana bağlı gerçek dünya verisi** (faiz oranı, hibe tutarı, son başvuru tarihi, piyasa
  fiyatı, seminer tarihi, video bağlantısı) de tohumlanmaz ve uydurulmaz: bunları personel girer; veri yokken
  sayfa dürüst bir boş durum gösterir.
- `supabase/tests/NN_<ad>.test.sql` — SQL testleri; `supabase/tests/shim/*.sql` — yalnızca yerel test için
  Supabase taklidi ve test yardımcıları.
- `packages/core_domain/lib/src/<modül>/` — saf Dart modeller, enum'lar, değer nesneleri, saf iş kuralları.
- `packages/core_data/lib/src/<modül>/` — depo arayüzü + Supabase uygulaması + satır→model eşleyiciler +
  Riverpod sağlayıcıları.
- `packages/th_backend_testing/` — Dart bütünleşme testi altyapısı (yerel PostgreSQL + PostgREST).

## 3. Modül haritası ve dosya sahipliği

`NN` = migration numarası = tohum / test dosyası öneki. Bir ajan **yalnızca kendi modülünün dosyalarını**
düzenler (bkz. §11).

| NN | Modül | SQL | core_domain / core_data dizini | Beslediği sayfalar |
|---|---|---|---|---|
| 01, 05, 99 | **platform** (temel) | `01_extensions_helpers`, `05_platform`, `99_guards`, `tests/shim/*` | `common/` · `backend/` | — (herkesin altyapısı) |
| 02, 03 | **identity** | `02_locations`, `03_identity` (yerinde düzenlenir) | `location/`, `user/` · `auth/`, `location/`, `profile/` | `/giris`, `/kayit`, `/profil` (profil + hesap + doğrulama), üst bar (avatar, konum seçici) |
| 04, 06 | **listing** | `04_listings` (yerinde), `06_search` | `listing/` · `listing/` | `/ilanlar/hayvan`, `/makine-pazari`, `/kiralama`, `/yem-ve-urunler`, `/ilan/:slug`, `/karsilastir`, `/ilan-ver` (form), ve `/coban-ilanlari`, `/veteriner-hizmetleri`, `/nakliye-agi` sayfalarının **ilan listeleri** (job / vet / transport türleri de ilandır), üst bar global arama |
| 07 | **engagement** | `07_engagement` | `engagement/` · `engagement/` | favoriler, kayıtlı aramalar, değerlendirme / yorum, ilan şikâyeti, son görüntülenenler, bildirim zili (üst bar) |
| 08 | **messaging** | `08_messaging` | `messaging/` · `messaging/` | `/mesajlar`, ilan detayındaki "Mesaj Gönder / Teklif Ver" |
| 09 | **herd** | `09_herd` | `herd/` · `herd/` | `/suru-yonetimi` |
| 10 | **services** | `10_services` | `services/` · `services/` | `/coban-ilanlari` (başvuru), `/veteriner-hizmetleri` (randevu, acil çağrı), `/nakliye-agi` (taşıma talebi / teklif), `/kiralama` (müsaitlik + kira teklifi), `/yem-ve-urunler` (toplu sipariş teklifi) |
| 11 | **trust** | `11_trust` | `trust/` · `trust/` | `/guven-sistemi` (emanet, uyuşmazlık), ilan / sohbet içindeki emanet akışı |
| 12 | **finance** | `12_finance` | `finance/` · `finance/` | `/finansman` |
| 13 | **market** | `13_market` | `market/` · `market/` | `/piyasa-raporlari`, pano / karşılama sayfasındaki fiyat şeritleri |
| 14 | **education** | `14_education` | `education/` · `education/` | `/egitim-danismanlik` |
| 15 | **support** | `15_support` | `support/` · `support/` | `/yardim` |
| 16 | **organization** | `16_organization` | `organization/` · `organization/` | `/kurumsal`, `/ilan-ver` içindeki Excel/CSV toplu yükleme |
| 17 | **home** | `17_home` | `home/` · `home/` | `/` (karşılama), `/ana-sayfa` (pano), site haritası beslemeleri |
| 18 | **admin** | `18_admin` | `admin/` · `admin/` | `/admin` |
| — | **seo** | (SQL yok; 06 / 17 RPC'lerini kullanır) | — | `seo_gateway/` (bot / sosyal önizleme HTML'i, sitemap, robots) |

Bağımlılık yönü: bir modülün SQL'i yalnızca **kendinden küçük numaralı** dosyalardaki nesnelere bağlanabilir.
İstisna: `01–04` dosyaları `05_platform` yardımcılarını (`private.notify` vb.) **yalnızca plpgsql gövdelerinden**
çağırabilir (geç bağlama); `language sql` gövdelerinden çağıramaz.

Her modül **kendi tablolarının personel (moderasyon / içerik yönetimi) işlemlerini kendisi** yazar.
`admin` modülü yalnızca çapraz görünümleri sağlar: pano metrikleri, birleşik kuyruklar, personel yönetimi,
kullanıcı askıya alma, denetim kaydı okuma.

## 4. SQL kuralları

Mevcut `01–04` dosyalarının üslubu örnektir; yeni dosyalar aynı üslupla yazılır.

**Genel**
- Küçük harf SQL, 2 boşluk girinti, dosya başında kutu yorum (kapsam + yazma yolu özeti), bölüm başlıkları
  `-- ── Başlık ───` biçiminde. Yorumlar ve `comment on` metinleri **Türkçe**.
- `public` = PostgREST'e açık tablolar ve RPC'ler. `private` = yardımcı işlevler, tetikleyici işlevleri, iç
  tablolar (PostgREST'e kapalı). Eklenti nesneleri `extensions.` önekiyle çağrılır.
- Migration'lar **idempotent olmak zorunda değildir** ama temiz veritabanına sırayla hatasız uygulanmalıdır.
  Henüz hiçbir ortama uygulanmadıkları için `01–04` dosyaları yerinde düzeltilebilir (yalnızca sahibi modül).
- Zaman: `timestamptz`. "Bugün" gereken yerde `(now() at time zone 'Europe/Istanbul')::date`.
- Para: `numeric(14, 2)` (TRY). Telefon: E.164 (`+905xxxxxxxxx`).
- Kimlik: kullanıcıya dönük varlıklar `uuid default gen_random_uuid()`; yüksek hacimli, yalnızca eklenen
  satırlar (mesaj, bildirim, olay, kayıt satırı) `bigint generated always as identity`.
- Her kullanıcı metni `check (char_length(x) <= N)` ile sınırlanır. Kapalı kümeler PostgreSQL `enum` türüdür
  ve değerleri Türkçe karşılıklarıyla `comment on type` içinde belgelenir.
- `created_at timestamptz not null default now()`; değişen tablolarda `updated_at` + 
  `before update ... execute function private.set_updated_at()`.
- Yumuşak silme gereken varlıklarda `deleted_at`.
- Her yabancı anahtar sütunu dizinlidir. Türkçe metin araması `private.tr_normalize` /
  `private.search_normalize` ile üretilmiş sütun + uygun dizin (önek: `text_pattern_ops`, içerik: `gin_trgm_ops`).

**İşlevler**
- Parametreler `p_` önekli; büyük girdiler tek `p jsonb` gövdesiyle alınır (bkz. `create_listing`).
- `public` şemasında **aynı adla iki işlev olmaz** (PostgREST aşırı yüklemede belirsizleşir).
- `SECURITY DEFINER` işlevlerde `set search_path = public, extensions, pg_temp` (ya da `''`) zorunludur.
- Tetikleyici işlevleri `private.<tablo>_<zaman>_<olay>()` adını taşır.
- Yetki: Supabase varsayılanı `public` şemasındaki işlevlere herkese `EXECUTE` verir. Bu yüzden her RPC için
  açıkça: `revoke execute on function ... from public, anon;` + `grant execute ... to authenticated, service_role;`
  (ziyaretçiye açık okuma RPC'lerinde `anon` da eklenir). `private` işlevlerde `revoke ... from public` ve
  yalnızca RLS politikalarında kullanılan yardımcılara `grant execute`.
- Salt okuma RPC'leri `stable` işaretlenir (PostgREST GET ile çağrılabilir, CDN önbelleğine girebilir).

**Hata sözleşmesi** — `private.raise_error(p_code, p_detail, p_sqlstate default 'P0001')`
- `MESSAGE` = makinece okunur kod (snake_case, İngilizce); `DETAIL` = kullanıcıya gösterilebilir Türkçe cümle.
- SQLSTATE: `42501` yetki / oturum, `P0002` bulunamadı, `P0001` iş kuralı.
- Ortak kodlar: `auth_required`, `forbidden`, `account_suspended`, `not_found`, `invalid_payload`,
  `missing_field`, `invalid_<alan>`, `rate_limited`, `conflict`, `already_<durum>`,
  `invalid_status_transition`. Modüle özgü kodlar tasarım belgesinde listelenir.
- Dart tarafı bu kodları `AppFailure` alt türlerine çevirir (§9.3) ve `DETAIL` metnini kullanıcıya gösterir.

**RLS ve yetkiler**
- Her `public` tablo: `alter table ... enable row level security;` (bölümlenmiş tablolarda ana tablo).
- Politika adı `<tablo>_<eylem>_<kim>`; oturum `(select auth.uid())`, personel `(select private.is_staff())`
  biçiminde (initplan) yazılır.
- Supabase varsayılanı `public` tablolara `anon` / `authenticated` için tüm yetkileri verir. Her tabloda açıkça:
  `revoke insert, update, delete, truncate, references, trigger on ... from anon, authenticated;` ardından
  gerekiyorsa **sütun düzeyinde** `grant insert (...) / update (...)`. Ziyaretçinin hiç görmemesi gereken
  tabloda `revoke all on ... from anon;`.
- Varsayılan yazma yolu RPC'dir. Doğrudan tablo yazımı yalnızca iş kuralı içermeyen sahip-verisi için
  (ör. tercih satırı) ve personelin yönettiği içerik tabloları için serbesttir.
- **İçerik (CMS) tabloları** (hibe, kredi, eğitim, yardım, duyuru…): okuma `anon, authenticated` için
  `is_published` koşuluyla; yazma `authenticated` için `(select private.is_staff())` politikasıyla doğrudan
  tabloya; değişiklikler `private.audit_row_change()` tetikleyicisiyle denetim kaydına düşer.
- Kurum paylaşımlı veri: `owner_id` + isteğe bağlı `organization_id`; erişim
  `owner_id = (select auth.uid()) or (select private.org_role(organization_id)) in (...)`.

## 5. Platform (temel) sözleşmeleri — sabit adlar

Aşağıdaki nesneler **platform** modülünce sağlanır; diğer modüller adlarına ve imzalarına güvenebilir.
Zaten var olanlar (01): `private.set_updated_at()`, `private.tr_normalize(text)`,
`private.search_normalize(text)`, `private.slugify(text)`, `private.jsonb_text_array(jsonb)`,
`private.raise_error(text, text, text)`, `private.require_user() → uuid`, `private.is_staff()`,
`private.is_admin()`, `private.is_system()`, `private.setting_int(text, integer)`,
`private.hit_rate_limit(uuid, text, integer, interval) → boolean`, `private.app_settings`,
`private.job_state`, `private.staff`. (03): `private.org_role(uuid)`, `private.is_blocked_between(uuid, uuid)`.

**Yeni (05_platform ve 01'e eklenecekler):**

```sql
-- Yetki kısayolları
private.require_active_user() returns uuid          -- oturum + askıda / silinmiş değil; aksi: auth_required / account_suspended
private.require_staff() returns uuid                -- personel değilse forbidden (42501)
private.require_admin() returns uuid
private.enforce_rate_limit(p_action text, p_setting_key text, p_default integer, p_window interval) returns void
                                                    -- geçerli kullanıcı için sayaç artırır; aşımda rate_limited fırlatır
private.setting_text(p_key text, p_default text) returns text
private.setting_bool(p_key text, p_default boolean) returns boolean

-- Bildirimler
create type public.notification_category as enum
  ('messages', 'offers', 'listing_updates', 'price_drops', 'reminders', 'appointments', 'campaigns', 'system');
public.notifications (id bigint identity pk, user_id uuid, category, type text, title text, body text,
                      data jsonb, actor_id uuid, dedupe_key text, read_at timestamptz, created_at timestamptz)
private.notify(
  p_user_id uuid, p_category public.notification_category, p_type text,
  p_title text, p_body text default null, p_data jsonb default '{}'::jsonb,
  p_actor_id uuid default null, p_dedupe_key text default null) returns bigint
  -- Kullanıcı kategoriyi kapattıysa (profile_private.notify_<kategori>) kayıt açmaz ve null döner
  -- ('system' her zaman yazılır). dedupe_key verilmişse aynı kullanıcı + anahtar için ikinci kayıt açılmaz.
  -- Başarılı kayıttan sonra kullanıcının kanalına 'notification.new' yayınlar.
  -- p_type: '<varlık>.<olay>' (ör. 'message.new', 'offer.received', 'listing.approved').
  -- p_data: en az {"route": "/mesajlar?sohbet=<id>"} — tıklanınca gidilecek uygulama yolu.
public.list_notifications(p_before bigint default null, p_limit integer default 20) returns jsonb   -- {items, next_cursor}
public.mark_notifications_read(p_ids bigint[] default null) returns integer   -- null = hepsi
public.unread_notification_count() returns integer

-- Gerçek zamanlı (Supabase Realtime · Broadcast · özel kanal)
private.broadcast_to_user(p_user_id uuid, p_event text, p_payload jsonb) returns void
  -- Konu: 'user:<uuid>'. realtime.send(p_payload, p_event, 'user:' || p_user_id, true) çağırır;
  -- hata olursa yutar (yayın hatası işlemi asla bozmaz).
  -- Yük KÜÇÜK tutulur (kimlikler + sayaçlar); istemci ayrıntıyı API'den yeniden çeker.
  -- Olay adı '<varlık>.<olay>' (ör. 'message.new', 'conversation.updated', 'offer.updated').
  -- İstemci yalnızca kendi 'user:<uid>' konusuna abone olabilir (realtime.messages RLS politikası).
  -- postgres_changes KULLANILMAZ (ölçeklenmez).

-- Zamanlanmış işler (pg_cron)
private.schedule_job(p_name text, p_schedule text, p_command text) returns void
  -- pg_cron kuruluysa cron.schedule(...) çağırır, değilse NOTICE ile geçer. Ad: 'th_<modül>_<iş>'.
  -- Her modül kendi iş işlevini (private.<iş>() returns jsonb) yazar ve migration sonunda zamanlar.
private.record_job_run(p_job text, p_result jsonb) returns void      -- private.job_state günceller

-- Denetim kaydı
private.audit(p_action text, p_entity text, p_entity_id text, p_data jsonb default '{}'::jsonb) returns void
private.audit_row_change() returns trigger   -- after insert or update or delete ... for each row (CMS tabloları)

-- Aylık bölümleme (yalnızca eklenen + saklama süreli olay tabloları için)
private.register_partitioned_table(p_parent regclass, p_keep_months integer) returns void
  -- İçinde bulunulan ve sonraki 2 ayın bölümlerini açar; zamanlanmış iş yenilerini açar, eskilerini düşürür.

-- Depolama kovaları (05_platform oluşturur)
--   herkese açık : listing-photos, avatars, org-media, content-media (yalnızca personel yazar)
--   özel         : verification-docs, chat-media, herd-docs, import-files, support-files, escrow-docs
-- Yol kuralı: '<kullanıcı uuid>/<dosya>' (ilk klasör = yükleyenin kimliği). 05_platform, "kendi klasörüne
-- yaz / sil, kendi klasörünü oku (+ personel okur)" politikalarını TÜM kovalar için kurar.
-- Farklı erişim gereken kova (ör. chat-media: sohbet üyeleri okur) için EK politikayı ilgili modül yazar.

-- Son güvenlik denetimi (99_guards): her public tabloda RLS açık mı, SECURITY DEFINER işlevlerde
-- search_path sabit mi, anon'un yazma yetkisi kalmış mı → değilse migration HATA verir.
```

**Modüller arası diğer sabit adlar** (sahibi modül sağlar, diğerleri kullanır):

| Ad | Sahibi | Açıklama |
|---|---|---|
| `private.profile_card_json(p_user_id uuid) returns jsonb` | identity | Herkese açık satıcı / kullanıcı özeti (Dart: `SellerSummary`) |
| `private.listing_card_json(p_listing_id uuid) returns jsonb` | listing | İlan kartı (Dart: `ListingCard`); görünürlük denetimi ÇAĞIRANA aittir |
| `private.listing_cards_json(p_ids uuid[]) returns jsonb` | listing | Sıra korunarak kart dizisi |
| `private.is_conversation_member(p_conversation_id uuid) returns boolean` | messaging | RLS ve depolama politikaları için |
| `public.start_conversation(...)` | messaging | Başka modüller sohbet açmak için bu RPC'yi / iç eşdeğerini kullanır |
| Dart `ListingCardMapper.fromJson`, `SellerSummaryMapper.fromJson` | listing / identity | Kart JSON'unu modele çevirir |
| Dart `currentUserIdProvider`, `supabaseClientProvider`, `realtimeHubProvider`, `fileStoreProvider` | platform | §9 |

## 6. API biçimi

**Okuma**
- Basit, RLS ile korunabilen, tek tablolu (ya da sığ gömmeli) okumalar doğrudan PostgREST tablo sorgusuyla
  yapılabilir (ör. kullanıcının kendi sürü hayvanları).
- Birleştirme / süzgeç / sıralama / yüz sayımı / kişiselleştirme (favori mi?) gerektiren okumalar **RPC** ile
  ve **tek gidiş-dönüşte** `jsonb` belge olarak döner (N+1 istemci çağrısı yasak). Bir sayfanın açılışı en fazla
  2–3 paralel istekle tamamlanmalıdır.
- JSON anahtarları `snake_case`; zaman damgaları ISO-8601; para `numeric` → JSON sayı; boş alanlar `null`.

**Sayfalama (zorunlu)**
- Sayfa numaralı listeler (arama sonuçları, tablolar):
  girdi `p_page integer default 1`, `p_page_size integer default 24` (işlev 1..50 aralığına kıstırır; derinlik
  sınırı `p_page * p_page_size <= 2400`); çıktı
  `{"items": [...], "total": 1234, "total_capped": false, "page": 1, "page_size": 24}`.
  `total` en fazla 10 000'e kadar sayılır (`select count(*) from (select 1 ... limit 10001)`), aşarsa
  `total = 10000, total_capped = true` ("10.000+").
- Akışlar (mesaj, bildirim, etkinlik): imleçli — girdi `p_before` (kimlik / zaman) + `p_limit` (1..50);
  çıktı `{"items": [...], "next_cursor": <değer|null>}`.
- Doğrudan tablo sorgularında istemci daima `range()` / `limit()` kullanır; sınırsız `select` yasak.

**Yazma**
- İş kuralı olan her yazma RPC'dir; RPC yetkiyi, hesabın etkin olduğunu (`private.require_active_user()`),
  girdiyi ve hız sınırını denetler; güncel satırı / belgeyi döndürür (istemci ikinci kez okumaz).
- Yeniden denenebilen oluşturma çağrıları (mesaj gönderme, teklif, başvuru) istemcinin ürettiği bir `uuid`
  (`client_id` / `idempotency_key`) ile **idempotent** olmalıdır.
- Durum makineleri (ilan, teklif, randevu, emanet…) hem RPC'de hem tetikleyicide denetlenir (çift güvence)
  ve geçiş tablosu tasarım belgesinde açıkça yazılır.

## 7. Ölçek kuralları (milyonlarca kullanıcı)

1. **Her sorgunun dizini tasarımda yazılır** ("sorgu → dizin" tablosu). Sıcak yollar kısmi dizin kullanır
   (`where status = 'active' and deleted_at is null` gibi). Sıralama sütunu dizinin sonundadır.
2. **Sınırsız tarama yok:** her liste `limit`'lidir; `offset` derinliği sınırlıdır; akışlar imleçlidir.
3. **Sayaçlar denormalizedir:** (`favorite_count`, `unread_count`, `listing_count`, `rating_avg`…) tetikleyiciyle
   tutulur; listelerde `count(*)` alt sorgusu çalıştırılmaz.
4. **Ağır toplamlar önceden hesaplanır:** pano istatistikleri, piyasa endeksleri, yüz (facet) sayımları gibi
   toplamlar zamanlanmış işle özet tablolara yazılır; istek anında özet tablo okunur.
5. **Yalnızca eklenen olay tabloları** (görüntülenme, denetim kaydı) aylık bölümlenir ve saklama süresi dolunca
   bölüm düşürülür (`private.register_partitioned_table`). Sohbet mesajları bölümlenmez; `(conversation_id, id)`
   dizini ve imleçli sayfalama kullanılır.
6. **Yazma yükü hafifletilir:** görüntülenme gibi çok sık olaylar tek satırlık `insert` ile kaydedilir, sayaç
   toplu işle güncellenir; satır kilidi süresi kısa tutulur; `for update` yalnızca gerektiğinde.
7. **Hız sınırı:** kullanıcı tetiklemeli her yazma türü `private.enforce_rate_limit` ile sınırlanır; sınırlar
   `private.app_settings` içindedir (kod değiştirmeden ayarlanır).
8. **Gerçek zamanlı:** kullanıcı başına tek özel Broadcast kanalı (`user:<uid>`); yükler küçük.
9. **RLS maliyeti:** politikalarda `(select auth.uid())` initplan kalıbı; politika içinde başka tabloya
   bakılacaksa `SECURITY DEFINER` + `stable` yardımcı ve ilgili dizin.
10. **İstemci:** aynı veri iki kez istenmez (Riverpod önbelleği), liste kartları tek çağrıda gelir, görseller
    yüklenmeden önce istemcide küçültülür.

## 8. Güvenlik ve KVKK

- Kişisel veri (telefon, e-posta, ad-soyad, belge) yalnızca `profile_private` ve özel kovalardadır; başka
  tabloya **kopyalanmaz**, herkese açık JSON'a **girmez**. Telefon yalnızca `reveal_seller_phone` ile, kayıt
  tutularak gösterilir.
- Personel yetkisi JWT alanına değil `private.staff` tablosuna dayanır.
- `SECURITY DEFINER` RPC, çağıranın kimliğini **yalnızca** `auth.uid()`'den alır; gövdedeki `owner_id` /
  `user_id` gibi alanlara güvenmez. İstemcinin yazamayacağı sütunlar (rozet, sayaç, durum, onay) gövdeden okunmaz.
- Engelleme (`user_blocks`) mesajlaşma, teklif, başvuru, randevu gibi kişiler arası her işlemde uygulanır.
- Askıya alınmış (`profiles.is_suspended`) hesap yazma yapamaz.
- Depolama: yol ilk klasörü yükleyenin `uid`'sidir; özel kovalar imzalı URL ile okunur.
- Dinamik SQL'de daima `format('%I', ...)` / `quote_literal`; arama girdileri `private.search_normalize` ile
  temizlenir (LIKE joker karakterleri dahil).
- Hesap silme (KVKK): yumuşak silme + kişisel verinin silinmesi / anonimleştirilmesi tasarımda tarif edilir.

## 9. Dart kuralları

### 9.1 Genel
- Dart 3.13, `analysis_options.yaml` kuralları (tek tırnak, dönüş türü zorunlu, `avoid_dynamic_calls`,
  `strict-casts`, `strict-raw-types`). `dart analyze` **sıfır** uyarı / hata ile geçmelidir.
- Her public üye Türkçe `///` belge yorumuna sahiptir (mevcut `core_domain/src/user/` örnektir).
- Kod üretimi (build_runner, freezed, json_serializable) **yok**. Riverpod 3.x elle yazılır
  (`Provider`, `FutureProvider.autoDispose.family`, `NotifierProvider`, `AsyncNotifierProvider`, `StreamProvider`).

### 9.2 core_domain (saf Dart)
- `@immutable` sınıflar, `with ValueEquality` (`props`), `copyWith`. JSON bilgisi içermez.
- Veritabanı karşılığı olan enum'lar `implements DbEnum, Labeled` (+ gerekiyorsa `Sluggable`); `dbValue`
  PostgreSQL enum değeriyle **birebir aynı**; `static fromDb / tryFromDb` yardımcıları vardır.
- Kullanıcıya gösterilen her metin (etiket, birim, özet satırı) burada üretilir (`label`, `priceLabel`…),
  biçimlendirme `Fmt` / `TrText` ile yapılır.
- Mevcut modeller (`user/`, `location/`, `common/`) korunur; gerekirse sahibi modül genişletir.
- **Arayüz uyumu:** onaylanmış sayfaların bugün `apps/web/lib/data/data.dart` sınıflarından (ve sayfa içi
  sabitlerden) okuduğu her alan, alan modelinde bir alan ya da getter olarak karşılanır (uygunsa aynı adla:
  `priceLabel`, `location`, `ago`, `specs`, `tags`…). Böylece sayfanın gerçek veriye bağlanması görünümü
  değiştirmeyen, mekanik bir iştir. Tüm modüller `core_domain.dart` / `core_data.dart` üzerinden tek ad
  alanına aktarıldığından sınıf ve sağlayıcı adları **depo genelinde benzersiz** olmalıdır.
- Sayfalama türleri (`common/`, platform sağlar): `Paged<T>` (sayfa numaralı; `totalCapped` alanı eklenecek),
  `CursorPage<T>` (`items`, `nextCursor`, `hasMore`), `PageRequest` (`page`, `pageSize`).

### 9.3 core_data
Her modül dizininde:
```
<modül>.dart                      # barrel (yalnızca export)
<modül>_repository.dart           # abstract interface class XRepository
supabase_<modül>_repository.dart  # final class SupabaseXRepository implements XRepository
<modül>_mappers.dart              # satır / JSON → model (XMapper.fromJson), model → RPC gövdesi
<modül>_providers.dart            # xRepositoryProvider + sorgu / eylem sağlayıcıları
```
- Depo metotları `Future<T>` / `Stream<T>` döndürür ve **yalnızca `AppFailure` fırlatır**: gövde
  `guard(() async { ... })` ile sarılır.
- Depo, kullanıcı kimliğini parametre olarak almaz; sunucu `auth.uid()` kullanır.
- Kullanıcıya bağlı sağlayıcılar `ref.watch(currentUserIdProvider)` ile oturum değişiminde yenilenir.
- Platformun sağladığı `backend/` API'si (sabit adlar):

```dart
typedef JsonMap = Map<String, dynamic>;

class BackendConfig { supabaseUrl, supabaseAnonKey, imageTransformEnabled; factory BackendConfig.fromEnvironment(); bool get isConfigured; }

final supabaseClientProvider = Provider<SupabaseClient>(...);      // uygulama / test override eder
final currentUserIdProvider  = NotifierProvider<..., String?>(...);  // auth olaylarını dinler; null = ziyaretçi
final realtimeHubProvider    = Provider<RealtimeHub>(...);
final fileStoreProvider      = Provider<FileStore>(...);

Future<T> guard<T>(Future<T> Function() body);                     // her hatayı AppFailure'a çevirir
AppFailure mapBackendError(Object error, [StackTrace? stackTrace]);

extension JsonRead on JsonMap {                                      // tür güvenli okuma (strict-casts uyumlu)
  String str(String key); String? strOrNull(String key);
  int integer(String key); int? intOrNull(String key);
  double dbl(String key); double? dblOrNull(String key);            // numeric → double
  bool boolean(String key, {bool orElse = false});
  DateTime time(String key); DateTime? timeOrNull(String key);       // yerel saate çevirmez (UTC korunur)
  JsonMap map(String key); JsonMap? mapOrNull(String key);
  List<JsonMap> mapList(String key); List<String> strList(String key);
}

extension RpcX on SupabaseClient {
  Future<JsonMap> rpcMap(String fn, {JsonMap? params});            // jsonb nesne dönen RPC
  Future<List<JsonMap>> rpcList(String fn, {JsonMap? params});     // dizi / satır kümesi dönen RPC
  Future<T> rpcScalar<T>(String fn, {JsonMap? params});
}
Paged<T> pagedFromJson<T>(JsonMap json, T Function(JsonMap) item);
CursorPage<T> cursorPageFromJson<T>(JsonMap json, T Function(JsonMap) item);

abstract interface class RealtimeHub {                               // 'user:<uid>' özel kanalı
  Stream<RealtimeEvent> get events;                                  // RealtimeEvent(name, payload)
  Stream<RealtimeEvent> on(String eventName);                        // tam ad ya da 'message.' gibi önek
}
abstract interface class FileStore {
  Future<StoredFile> upload({required String bucket, required String path, required Uint8List bytes, required String contentType, bool upsert = false});
  String publicUrl(String bucket, String path, {int? width, int? height});
  Future<String> signedUrl(String bucket, String path, {Duration expiresIn = const Duration(minutes: 10)});
  Future<void> remove(String bucket, List<String> paths);
}
```
- Hata eşlemesi (`mapBackendError`): `auth_required` → `UnauthorizedFailure`; SQLSTATE `42501` / `forbidden` /
  `account_suspended` → `ForbiddenFailure`; `P0002` / `not_found` → `NotFoundFailure`; `rate_limited` /
  `*_limit` → `RateLimitFailure`; `invalid_*` / `missing_field` / `23514` / `22P02` / `23502` →
  `ValidationFailure`; `23505` / `conflict` / `already_*` / `invalid_status_transition` → `ConflictFailure`;
  ağ / zaman aşımı → `NetworkFailure`; diğerleri `UnknownFailure`. İleti olarak PostgREST `details`
  (Türkçe) kullanılır.

### 9.4 Testler
- `packages/core_data/test/<modül>/*_test.dart` — eşleyici / saf mantık birim testleri (ağ yok).
- `packages/core_data/test/integration/<modül>_it_test.dart` — `th_backend_testing` ile **gerçek PostgREST +
  PostgreSQL**'e karşı uçtan uca depo testleri (araçlar yoksa kendini atlar).
- `supabase/tests/NN_<modül>.test.sql` — RLS, RPC, tetikleyici, durum makinesi testleri.

## 10. Yerel test altyapısı

Bu makinede Docker / Supabase CLI yoktur. Yerine `<depo>/.devtools` altında taşınabilir **PostgreSQL 17** ve
**PostgREST** vardır (`supabase/tests/setup_local_tools.sh` indirir; `supabase/tests/local_pg.sh start` başlatır;
sunucu `127.0.0.1:54329`, kullanıcı `postgres`, parolasız).

```bash
# Tüm migration + tohum + test:
bash supabase/tests/run_local.sh
# Yalnızca bağımlılık kapanışı + kendi modülün (paralel ajanlar birbirini kırmasın diye):
bash supabase/tests/run_local.sh th_herd --modules="01 02 03 04 05 06 09"
# Veritabanını sakla (Dart bütünleşme testleri şablon olarak kullanır):
bash supabase/tests/run_local.sh th_herd --modules="01 02 03 04 05 06 09" --keep --no-tests
```

- **Veritabanı adı çakışması olmasın:** her ajan `th_<modül>` adını kullanır.
- `tests/shim/00_supabase_shim.sql` Supabase'in hazır nesnelerini taklit eder (roller, `auth.users`,
  `auth.uid()`, `storage.*`, `realtime.*`, `cron.*`, PostGIS'in kullanılan işlevleri). Gerçek PostGIS / Realtime
  yerine geçmez; eksik bir Supabase nesnesi gerekiyorsa platform modülü taklide ekler.
- **SQL test yardımcıları** (`tests/shim/01_test_helpers.sql`, `test` şeması — platform sağlar):

```sql
test.make_user(p_role text default 'producer', p_full_name text default null, p_email text default null,
               p_phone text default null, p_meta jsonb default '{}'::jsonb) returns uuid  -- auth.users'a ekler (tetikleyici profili açar)
test.make_staff(p_role text default 'moderator') returns uuid
test.login(p_user_id uuid) returns void     -- rol = authenticated + JWT claim'leri (işlem sonuna kadar)
test.login_anon() returns void              -- rol = anon
test.logout() returns void                  -- sistem bağlamına (postgres) döner
test.ok(p_condition boolean, p_label text) returns void
test.eq(p_actual anyelement, p_expected anyelement, p_label text) returns void
test.raises(p_sql text, p_code text, p_label text) returns void   -- p_sql çalışınca MESSAGE = p_code hatası beklenir
test.no_raise(p_sql text, p_label text) returns void
test.row_count(p_sql text, p_expected bigint, p_label text) returns void
```
  Test dosyası biçimi: `begin; ... do $$ ... $$; ... rollback;` — başarısızlıkta `raise exception`
  (betiği durdurur), başarıda sessiz. Her senaryo hem **izinli** hem **izinsiz** yolu sınar (RLS / yetki).
- **Dart bütünleşme altyapısı** (`packages/th_backend_testing`, platform sağlar):

```dart
final backend = await LocalBackend.start(templateDb: 'th_herd');   // şablonu kopyalar + PostgREST başlatır
if (backend == null) { /* araç yok → testi atla */ }
final ali = await backend.createUser(role: 'producer', fullName: 'Ali Kaya');   // auth.users'a ekler
final client = backend.clientFor(ali);       // o kullanıcı olarak oturum açmış SupabaseClient
final anon = backend.anonClient();
await backend.sql("insert into private.staff ...");                 // süper kullanıcı SQL'i
await backend.dispose();                     // PostgREST'i ve kopya veritabanını kapatır
```
  Çalıştırma: `dart test --concurrency=1 test/integration/<modül>_it_test.dart` (RAM sınırlı: 16 GB).

## 11. Paralel çalışma kuralları

- Tüm ajanlar **aynı çalışma ağacındadır** (worktree kullanılmaz: `.devtools` ve `.dart_tool` oraya taşınmaz).
  Bu yüzden:
  - Yalnızca **kendi modülünün** dosyalarına yaz (§3). Başka modülün dosyasında değişiklik gerekiyorsa yapma;
    raporunda "şu modülden şu isteniyor" diye bildir.
  - Paylaşılan dosyalar (`pubspec.yaml`'lar, `core_data.dart`, `core_domain.dart`, `analysis_options.yaml`,
    `run_local.sh`, `tools/*`, `tests/shim/*`, `common/`, `backend/`) yalnızca **platform** ajanına aittir.
  - Depoyu değiştiren git komutlarını (`git add`, `commit`, `stash`, `checkout`, `switch`, `restore`, `reset`,
    `clean`) **çalıştırma**; kayıt noktalarını yalnızca ana koordinatör alır. `git status` / `git diff` /
    `git log` serbesttir. (`mobile/` klasörünün kendi git deposu vardır; ona da dokunma.)
- Ağır komutlar **daima** `bash tools/heavy.sh <komut>` ile çalıştırılır (`dart analyze`, `dart test`,
  `dart pub get`, `flutter …`): betik komutları makine genelinde sıraya sokar (aynı anda en fazla 2).
  Bash aracında bu komutlara uzun süre sınırı ver (600000 ms). `flutter analyze` (tüm depo) yerine
  `dart analyze <kendi dizinlerin>`; `dart test` daima `--concurrency=1`.
- `dart format` yalnızca kendi oluşturduğun dosyalara uygulanır; `apps/web/lib` altındaki mevcut dosyalar
  yeniden biçimlendirilmez (onaylanmış arayüzün farkı okunabilir kalmalı).
- Yerel PostgreSQL sunucusunu durdurma / yeniden başlatma; yalnızca kendi `th_<modül>` veritabanını kullan.
- `.yedek/` ve `.devtools/` klasörlerine dokunma.

## 12. Tasarım belgesi şablonu (`docs/backend/tasarim/NN-<modül>.md`)

```
# NN — <Modül> Tasarımı
## 1. Kapsam ve sayfa eşlemesi      (tablo: sayfa / öğe / eylem → tablo / RPC / sağlayıcı — HER öğe)
## 2. Veri modeli                    (enum'lar; tablolar: sütun | tür | kısıt | açıklama; tetikleyiciler)
## 3. RLS ve yetkiler                (tablo başına politika özeti + grant / revoke)
## 4. RPC sözleşmeleri               (imza · kim çağırır · doğrulama · iş kuralları · hata kodları · dönüş JSON şeması · hız sınırı)
## 5. Olaylar                        (realtime olayları · bildirim türleri · zamanlanmış işler · depolama yolları)
## 6. Dart alan modelleri            (core_domain/<modül>: sınıflar, alanlar, enum'lar ve dbValue'ları)
## 7. Dart veri katmanı              (core_data/<modül>: depo arayüzü metot imzaları, sağlayıcı adları)
## 8. Bağımlılıklar                  (başka modüllerden beklenen / başka modüllere sunulan nesnelerin TAM adları)
## 9. Ölçek notları                  (sorgu → dizin tablosu, sayaçlar, sınırlar, bölümleme)
## 10. Test planı                    (SQL test senaryoları · Dart bütünleşme senaryoları)
## 11. Varsayımlar ve açık sorular
```
