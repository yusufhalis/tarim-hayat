# TarımHayat API özeti

Site (ve ileride mobil uygulama) sunucuyla yalnızca burada yazanlar üzerinden konuşur. İşlev tabloları gerçek
veritabanı kataloğundan üretildi: `001`–`105` numaralı migration'lar, 161 işlev. Bağlayıcı kurallar
[00-anayasa.md](00-anayasa.md) belgesindedir; bir işlevin tam tanımı `supabase/migrations/`, Dart karşılığı
`packages/core_data/lib/src/<modül>/` içindedir.

1. [Nasıl çağrılır?](#1-nasıl-çağrılır)
2. [Üyelik](#2-üyelik)
3. [Bütün işlevler](#3-bütün-işlevler)
4. [Gövde alanları ve arama süzgeçleri](#4-gövde-alanları-ve-arama-süzgeçleri)
5. [Doğrudan açık tablolar](#5-doğrudan-açık-tablolar)
6. [Dosya kovaları](#6-dosya-kovaları)
7. [Canlı olaylar ve bildirimler](#7-canlı-olaylar-ve-bildirimler)
8. [Sınırlar ve ayarlar](#8-sınırlar-ve-ayarlar)
9. [Zamanlanmış işler](#9-zamanlanmış-işler)
10. [Hata kodları](#10-hata-kodları)
11. [Listeyi denetlemek](#11-listeyi-denetlemek)

## 1. Nasıl çağrılır?

```
POST <SUPABASE_URL>/rest/v1/rpc/<işlev>
apikey: <herkese açık (publishable) anahtar>
Authorization: Bearer <üyenin oturum belirteci>      (ziyaretçide gönderilmez)
{"p_ref": "satilik-simental-duve-erzurum-10024"}
```

- Dart tarafında bu çağrı yalnızca `core_data` depolarında yapılır (`callMap`, `callList`, `call`).
- Tabloda adı `p` olan tek parametre bir JSON gövdesidir: `{"p": {"title": "…"}}`. `*` zorunlu alandır.
  Güncellemede gönderilmeyen alan değişmez, zorunluluk da aranmaz (`save_herd_finance` ve `save_vet_hours` kaydın
  tamamını yeniden yazar).
- `client_id`, istemcinin ürettiği `uuid`'dir. Aynı `client_id` ile yinelenen istek ikinci kayıt açmaz, ilk kaydı döndürür.
- Sayfalı yanıt: `{items, total, total_capped, page, page_size}`; sayfa en çok 50 kayıttır.
- İmleçli yanıt: `{items, next_cursor}`; daha eskisi için `next_cursor` değeri `p_before` ile gönderilir.
- Tutarlar TL, zaman damgaları ISO-8601, gün alanları `YYYY-MM-DD` ve Türkiye saatine göredir. Fotoğraf alanları
  adres değil, depodaki yoldur (bkz. §6).

**Kim** sütunu: *herkes* ziyaretçi dahil · *üye* oturum açmış kişi, yalnızca kendi kayıtları · *ekip* moderatör ve
yönetici · *yönetici* yalnızca yönetici · *sunucu* yalnızca gizli sunucu anahtarı. **○** işareti olan işlev salt
okurdur; `GET` ile de çağrılabilir.

## 2. Üyelik

Supabase Auth kullanılır (`auth_repository.dart`).

| İş | Çağrı |
|---|---|
| Açık giriş yolları | `GET /auth/v1/settings`: `external.phone`, `external.email`, `disable_signup`, `mailer_autoconfirm` |
| Kayıt | E-posta ve şifreyle `signUp`; SMS açıksa telefonla `signInWithOtp` |
| Kayıtta gönderilen bilgi | `full_name`, `role`, `phone`, `province_id`, `district_id`, `kvkk_consent`, `kvkk_version`, `marketing_consent` |
| Giriş | `signInWithPassword` ya da SMS koduyla `signInWithOtp` + `verifyOTP(sms)` |
| Şifre yenileme | `resetPasswordForEmail` (dönüş adresi `/sifre-yenile`), sonra `updateUser(password)` |
| Telefon doğrulama | `updateUser(phone)`, sonra `verifyOTP(phoneChange)`; rozet kendiliğinden işlenir |

Profil satırlarını `auth.users` üzerindeki tetikleyici açar; istemci ayrıca bir şey yazmaz. Ekip yetkisi oturum
belirtecinde değil `private.staff` tablosundadır; ilk yönetici SQL Editor'de `private.make_admin('e-posta')` ile atanır.

## 3. Bütün işlevler

### Konum

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `nearest_place(p_lat float8, p_lng float8)` ○ | jsonb | herkes | Koordinata en yakın il ve ilçe ("konumumu kullan") |

### Hesap ve doğrulama

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `my_account()` ○ | jsonb | üye | Profilim, hesap bilgilerim, tercihlerim, ekip ve kurum yetkim |
| `get_public_profile(p_user_id uuid)` ○ | jsonb | herkes | Üyenin herkese açık profili |
| `my_blocked_users()` ○ | jsonb | üye | Engellediğim üyeler (en çok 200) |
| `my_verifications()` ○ | jsonb | üye | Doğrulama adımlarımın durumu ve incelemesi biten belgelerin yolları |
| `list_verification_requests(p_status verification_status = 'pending', p_page int = 1, p_page_size int = 20)` ○ | jsonb | ekip | Doğrulama başvuruları kuyruğu |
| `check_account_closing()` ○ | — | üye | Hesap şimdi kapatılabilir mi? İstemci dosyaları silmeden önce sorar |
| `update_my_profile(p: {province_id, district_id, display_name*, role*, bio, lat, lng, full_name*, avatar_path, phone})` | jsonb | üye | Profili kısmi günceller; doğrulanmış telefon buradan değişmez, kimliği onaylı üyenin görünen adında onaylanan ad ya da soyad geçer |
| `update_my_settings(p: {show_phone_on_listings, marketing_consent, notify_messages, notify_offers, notify_listing_updates, notify_price_drops, notify_reminders, notify_appointments, notify_campaigns})` | jsonb | üye | Bildirim, telefonu gösterme ve tanıtım iznini günceller |
| `record_kvkk_consent(p_version text = '1', p_marketing bool?)` | — | üye | KVKK metninin okunduğunu (sürümüyle) ve tanıtım iznini kaydeder |
| `touch_last_seen()` | — | üye | Son görülme zamanını tazeler (en sık 2 dakikada bir yazar) |
| `block_user(p_user_id uuid, p_blocked bool = true)` | — | üye | Üyeyi engeller; `p_blocked = false` engeli kaldırır |
| `submit_verification(p: {type*, note, document_path})` | jsonb | üye | Belgeyle rozet başvurusu (kimlik, ÇKS, diploma, işletme, taşıma belgesi). İşletme belgesi bir kurum adı içindir: kurum açılınca ya da adı değişince başvuru yeniden incelemeye döner, belge silinmişse yeniden istenir |
| `review_verification(p_request_id uuid, p_approve bool, p_reason text?)` | jsonb | ekip | Başvuruyu onaylar ya da gerekçeyle reddeder; rozeti işler. Moderatör kendi başvurusunu sonuçlandıramaz |
| `delete_my_account(p_confirm text)` | — | üye | Hesabı kalıcı kapatır, kişisel veriyi siler; `p_confirm` = "Hesabımı sil" |
| `forget_verification_document(p_type verification_type)` | — | üye | İncelemesi biten belgenin yolunu kayıttan siler; dosyayı istemci siler |
| `revoke_verification(p_user_id uuid, p_type verification_type, p_reason text)` | — | yönetici | Onaylı doğrulamayı gerekçesiyle geri alır, rozetleri yeniden hesaplar; diploması geri alınanın yanıtlarındaki uzman işareti de kalkar |

### İlan yazma

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `my_listings(p_status text = 'all', p_page int = 1, p_page_size int = 24)` ○ | jsonb | üye | İlanlarım; `p_status`: `all`, `live`, `waiting`, `closed` |
| `create_listing(p: {kind*, title*, province_id*, district_id, lat, lng, address_text, description, price, price_unit, negotiable, is_urgent, details, photos, as_draft, client_id})` | jsonb | üye | İlan açar; riski düşük olan hemen yayına girer, öteki onay bekler |
| `update_listing(p_id uuid, p: {title, description, price, price_unit, negotiable, province_id, district_id, lat, lng, address_text, is_urgent, details, photos})` | jsonb | üye, ekip | İlanı kısmi günceller; metin, fiyat ya da fotoğraf değişince risk yeniden hesaplanır |
| `set_listing_status(p_id uuid, p_status listing_status, p_reason text?)` | jsonb | üye, ekip | Yayından kaldır, rezerve et, satıldı yap, yeniden yayınla; ekip onaylar ya da reddeder |
| `delete_listing(p_id uuid)` | — | üye, ekip | İlanı kaldırır (kayıt gizlenir, geri alınmaz) |
| `set_listing_featured(p_id uuid, p_featured bool, p_until timestamptz?)` | jsonb | ekip | İlanı vitrine alır ya da çıkarır; süre verilmezse 7 gün |
| `reveal_seller_phone(p_listing_id uuid)` | text | üye | İlan sahibinin telefonu (izin verdiyse); her görüntüleme kaydedilir |

### Arama ve ilan sayfası

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `search_listings(p: {süzgeçler (§4), sort, page, page_size, prefer_province_id})` ○ | jsonb | herkes | İlan arama: süzgeç, yazım hatasına dayanıklı metin, sıralama, sayfalama |
| `map_listings(p: {süzgeçler (§4)})` ○ | jsonb | herkes | Aynı süzgeçlerle harita noktaları (en çok 300) |
| `get_listing(p_ref text)` ○ | jsonb | herkes | İlan sayfası; `p_ref` adres parçası, ilan numarası ya da kimliktir |
| `get_listings(p_refs text[])` ○ | jsonb | herkes | Verilen ilanların kartları, verilen sırayla (en çok 50) |
| `similar_listings(p_id uuid, p_limit int = 4)` ○ | jsonb | herkes | Benzer ilanlar |
| `feed_price_comparison(p_limit int = 4)` ○ | jsonb | herkes | Yem türü başına kilogram fiyatı en uygun ilan |
| `listing_facets(p_kind listing_kind)` | jsonb | herkes | Süzgeçlerin yanındaki ilan sayıları (özet tablodan; en çok 20 dakika eski) |
| `track_listing_view(p_id uuid)` | — | herkes | Görüntülenmeyi sayar (kişi başına günde bir) |

### Favori, arama kaydı, değerlendirme, şikâyet

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `my_favorite_ids()` ○ | uuid[] | üye | Favori ilanlarımın kimlikleri (en çok 1.000) |
| `my_favorites(p_page int = 1, p_page_size int = 24)` ○ | jsonb | üye | Favori ilanlarım ve eklendikleri andaki fiyat |
| `my_saved_searches()` ○ | jsonb | üye | Kayıtlı aramalarım |
| `my_recent_listings(p_limit int = 8)` ○ | jsonb | üye | Son baktığım, hâlâ yayında olan ilanlar |
| `list_reviews(p_user_id uuid, p_page int = 1, p_page_size int = 10)` ○ | jsonb | herkes | Üyenin aldığı değerlendirmeler ve puan dağılımı |
| `list_reports(p_status report_status = 'open', p_page int = 1, p_page_size int = 20)` ○ | jsonb | ekip | Şikâyet kuyruğu |
| `set_favorite(p_listing_id uuid, p_on bool = true)` | bool | üye | İlanı favoriye ekler ya da çıkarır; son durumu döndürür |
| `merge_favorites(p_listing_ids uuid[])` | uuid[] | üye | Ziyaretçiyken eklenen favorileri hesaba taşır |
| `save_search(p: {id, name*, route, notify, params})` | jsonb | üye | Aramayı kaydeder ya da günceller (en çok 20) |
| `delete_saved_search(p_id uuid)` | — | üye | Kayıtlı aramayı siler |
| `submit_review(p: {user_id*, listing_id, rating*, comment})` | jsonb | üye | Üyeyi puanlar; ikinci gönderim öncekini günceller |
| `reply_review(p_id uuid, p_reply text)` | jsonb | üye | Hakkımdaki değerlendirmeye yanıt; boş metin yanıtı siler |
| `submit_report(p: {target_type*, target_id*, reason*, detail})` | — | üye | İlan, üye, yorum, mesaj, soru ya da yanıt şikâyeti |
| `resolve_report(p_id uuid, p_action text, p_note text?)` | — | ekip | `dismiss` yersiz, `resolve` gereği yapıldı, `remove` içeriği kaldır |

### Mesaj ve teklif

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `list_conversations(p_query text?, p_archived bool = false, p_before timestamptz?, p_limit int = 30)` ○ | jsonb | üye | Sohbetlerim (son mesaja göre, imleçli) |
| `get_conversation(p_id uuid)` ○ | jsonb | üye | Tek sohbetin özeti |
| `list_messages(p_conversation_id uuid, p_before bigint?, p_limit int = 40)` ○ | jsonb | üye | Mesajlar (yeniden eskiye, imleçli) |
| `my_offers(p_box text = 'received', p_status offer_status?, p_kind offer_kind?, p_page int = 1, p_page_size int = 20)` ○ | jsonb | üye | Tekliflerim; `p_box`: `received` ya da `sent` |
| `my_badges()` ○ | jsonb | üye | Üst çubuk sayıları: okunmamış mesaj ve bildirim, bekleyen teklif |
| `start_conversation(p_listing_id uuid?, p_user_id uuid?)` | jsonb | üye | İlan sahibiyle ya da bir üyeyle sohbeti bulur, yoksa açar |
| `send_message(p: {conversation_id, client_id, body, listing_id, user_id, attachment_name, attachment_path})` | jsonb | üye | Mesaj ya da dosya gönderir; sohbet yoksa açar |
| `mark_conversation_read(p_conversation_id uuid)` | — | üye | Sohbeti okundu yapar, karşı tarafa haber verir |
| `archive_conversation(p_conversation_id uuid, p_archived bool = true)` | — | üye | Sohbeti arşivler ya da arşivden çıkarır |
| `delete_message(p_id bigint)` | — | üye | Kendi mesajımı siler (ilk bir saat) |
| `reveal_contact_phone(p_conversation_id uuid)` | text | üye | Sohbet ettiğim üyenin telefonu (izin verdiyse); her görüntüleme kaydedilir |
| `make_offer(p: {amount*, listing_id, conversation_id, note, client_id})` | jsonb | üye | Fiyat teklifi; ilan ya da sohbet verilir, sahibi sohbetten karşı teklif yapabilir |
| `respond_offer(p_offer_id uuid, p_accept bool, p_note text?)` | jsonb | üye | Bana gelen teklifi (her tür) kabul ya da reddeder |
| `withdraw_offer(p_offer_id uuid)` | jsonb | üye | Bekleyen teklifimi geri çeker |
| `close_offer(p_offer_id uuid, p_completed bool, p_note text?)` | jsonb | üye | Kabul edilmiş kaydı tamamlandı ya da iptal yapar (iki taraf da) |

### Sürü yönetimi

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `list_herd_animals(p_query text?, p_group herd_group?, p_status herd_status?, p_exited bool = false, p_page int = 1, p_page_size int = 50)` ○ | jsonb | üye | Sürü listesi: arama, grup, durum, sürüden çıkanlar. `pregnant`, kurudaki ve tedavideki gebeleri de getirir |
| `export_herd_animals()` ○ | jsonb | üye | Rapor için sürünün tamamı (en çok 5.000) |
| `get_herd_animal(p_id uuid)` ○ | jsonb | üye | Hayvan sayfası: soy ağacı, laktasyon eğrisi, sağlık geçmişi |
| `herd_calendar(p_from date, p_to date)` ○ | jsonb | üye | Tarih aralığındaki işler ve beklenen doğumlar |
| `list_herd_finance(p_month date?, p_page int = 1, p_page_size int = 30)` ○ | jsonb | üye | Gelir ve gider kayıtları (ay süzgeçli) |
| `herd_overview()` ○ | jsonb | üye | Sürü özeti: sayılar, süt (`herd_total`: o gün sürü toplamı yazılmış mı), yaklaşan işler, gelir-gider |
| `save_herd_animal(p: {id, ear_tag*, gender*, name, species, breed, birth_date, birth_approximate, group, status, weight_kg, daily_milk_liters, expected_birth, mother_id, mother_name, father_id, father_name, notes, photo_path, last_vaccine, client_id})` | jsonb | üye | Hayvan ekler; `id` verilirse kısmi günceller |
| `exit_herd_animal(p_id uuid, p_type herd_exit, p_date date?, p_amount numeric?)` | — | üye | Hayvanı sürüden çıkarır (satış, kesim, ölüm, devir); tutar gelir yazılır |
| `delete_herd_animal(p_id uuid)` | — | üye | Yanlış açılmış hayvan kaydını siler |
| `save_herd_event(p: {animal_id*, type*, event_date, positive, title*, note, expected_birth, weight_kg, attachment_path, task_id, client_id})` | jsonb | üye | Aşı, hastalık, tohumlama, doğum, tartım… kaydı; hayvanın durumunu günceller. `task_id` verilirse takvimdeki iş de tamamlanır |
| `delete_herd_event(p_id uuid)` | — | üye | Sağlık kaydını siler |
| `save_herd_task(p: {id, title*, due_date*, type, note, group, animal_ids, repeat_days, client_id})` | jsonb | üye | Takvime iş ekler ya da günceller |
| `complete_herd_task(p_id uuid, p_date date?)` | jsonb | üye | İşi tamamlar, toplu yapılan işi hayvanların geçmişine yazar, tekrarlıysa sonrakini açar |
| `delete_herd_task(p_id uuid)` | — | üye | Takvimdeki işi siler |
| `record_herd_milk(p: {animal_id, day, liters})` | — | üye | Günlük süt (sürü toplamı ya da hayvan başına); `liters` boşsa kaydı siler |
| `save_herd_finance(p: {id, client_id, category*, amount*, entry_date, note})` | jsonb | üye | Gelir ya da gider ekler, günceller; aynı `client_id` yeniden gelirse son yazılan geçerlidir |
| `delete_herd_finance(p_id uuid)` | — | üye | Gelir-gider kaydını siler |

### Hizmetler: kiralama, sipariş, iş, veteriner, nakliye

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `rental_quote(p_listing_id uuid, p_start date, p_end date)` ○ | jsonb | herkes | Seçilen günlerin kira hesabı |
| `rental_availability(p_listing_id uuid, p_from date?, p_to date?)` ○ | jsonb | herkes | Kiralık makinenin dolu günleri |
| `transport_estimate(p_from int, p_to int, p_type transport_type = 'livestock')` ○ | jsonb | herkes | İki il arası yaklaşık mesafe, süre ve ücret aralığı |
| `vet_slots(p_listing_id uuid, p_date date?)` ○ | jsonb | herkes | Hekimin randevu saatleri; tarih verilmezse boş saati olan ilk gün |
| `my_vet_hours()` ○ | jsonb | üye | Haftalık randevu saatlerim |
| `my_emergencies()` ○ | jsonb | üye | Açık çağrım ve bana gelen çağrılar; engellenen, askıya alınan ya da onayı geri alınan hekim açık çağrıyı görmez |
| `set_rental_blocked(p_listing_id uuid, p_start date, p_end date, p_blocked bool)` | jsonb | üye | İlan sahibi günleri kapatır ya da açar |
| `request_rental(p: {listing_id*, start_date*, end_date*, note, client_id})` | jsonb | üye | Kira talebi |
| `request_bulk_order(p: {listing_id*, quantity*, quantity_unit, note, client_id})` | jsonb | üye | Yem ve ürün için toplu sipariş talebi; tutarı sunucu hesaplar |
| `apply_to_job(p: {listing_id*, salary, experience_years, start_date, note, client_id})` | jsonb | üye | İş ilanına başvuru ya da iş arayana iş teklifi |
| `request_transport(p: {listing_id*, from_province_id*, to_province_id*, start_date*, from_district_id, to_district_id, amount, quantity, quantity_unit, note, client_id})` | jsonb | üye | Nakliyeciye taşıma talebi |
| `save_vet_hours(p: [{weekday, slots}])` | jsonb | üye | Haftalık randevu saatlerimi yazar (1 = pazartesi) |
| `request_appointment(p: {listing_id*, scheduled_at*, service, animal_count, note, client_id})` | jsonb | üye | Veteriner randevusu talebi |
| `call_emergency_vet(p: {client_id, province_id, district_id, lat, lng, phone, description*})` | jsonb | üye | Menzildeki, diploması onaylı 7/24 hekimlere aynı anda çağrı gönderir |
| `accept_emergency(p_id uuid)` | jsonb | üye | Çağrılan hekim çağrıyı üstlenir (ilk kabul eden alır) |
| `close_emergency(p_id uuid)` | jsonb | üye | Çağrıyı kapatır (çağıran ya da üstlenen hekim) |

### Güven: emanet ve uyuşmazlık

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `my_escrows()` ○ | jsonb | üye | Emanet işlemlerim |
| `my_disputes()` ○ | jsonb | üye | Taraf olduğum uyuşmazlık kayıtları |
| `get_dispute(p_id uuid)` ○ | jsonb | üye, ekip | Kayıt ve yazışması (taraflar ve ekip) |
| `list_disputes(p_open bool = true, p_page int = 1, p_page_size int = 20)` ○ | jsonb | ekip | Uyuşmazlık kuyruğu |
| `start_escrow(p_offer_id uuid)` | jsonb | üye | Kabul edilmiş teklif için emanet başlatır (`escrow_enabled` açıkken) |
| `update_escrow(p_id uuid, p_action text, p_note text?)` | jsonb | üye | `cancel` ödeme öncesi iptal, `deliver` teslim ettim, `approve` teslim aldım |
| `escrow_payment_received(p_id uuid, p_provider text, p_provider_ref text, p_amount numeric)` | — | sunucu | Ödeme kuruluşunun "ödeme geldi" bildirimi |
| `settle_escrow(p_id uuid, p_release bool, p_note text)` | jsonb | yönetici | Uyuşmazlıktaki tutarı satıcıya aktarır ya da alıcıya iade eder |
| `open_dispute(p: {listing_ref, escrow_id, reason*, description*, attachment_paths, client_id})` | jsonb | üye | Uyuşmazlık kaydı açar; ilan numarası ya da emanet verilir |
| `reply_dispute(p_id uuid, p_body text)` | jsonb | üye, ekip | Kayda mesaj ekler |
| `close_dispute(p_id uuid, p_resolution text?)` | jsonb | üye, ekip | Açan kişi kapatır; ekip çözüm yazarak sonuçlandırır (moderatör, karşı tarafı olduğu kaydı sonuçlandıramaz) |

### Finans

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `my_calculations(p_kind calculation_kind?)` ○ | jsonb | üye | Kayıtlı kredi, besi ve yem karışımı hesaplarım (`loan`, `fattening`, `ration`) |
| `finance_content()` ○ | jsonb | herkes | Hibe ve sigorta kartları |
| `save_calculation(p: {kind*, title, client_id, input, result})` | jsonb | üye | Hesabı kaydeder (en çok 100). Yem karışımı (`ration`): `input` `{heads?, feeds: [{name, kg, price, protein?}]}`, `result` `{cost_per_head, kg_per_head}` |
| `delete_calculation(p_id uuid)` | — | üye | Kayıtlı hesabı siler |

### Piyasa

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `market_overview()` ○ | jsonb | herkes | Piyasa sayfası: ürün fiyatları, 12 aylık seri, bölgeler, notlar |
| `save_market_prices(p: {source*, day, prices [{slug, price}], regions [{region, beef, lamb}]})` | jsonb | ekip | Günün ürün ve bölge fiyatlarını kaynağıyla yazar |

### Eğitim

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `list_courses()` ○ | jsonb | herkes | Yayındaki dersler ve üyenin ilerlemesi |
| `get_course(p_slug text)` ○ | jsonb | herkes | Ders ve bölümlerinin metni |
| `list_webinars(p_limit int = 10)` ○ | jsonb | herkes | Yaklaşan seminerler; katılım bağlantısı yalnızca kayıtlı üyeye gelir |
| `list_questions(p_topic question_topic?, p_page int = 1, p_page_size int = 10)` ○ | jsonb | herkes | Uzmana sorulan sorular |
| `get_question(p_id uuid)` ○ | jsonb | herkes | Soru ve yanıtları |
| `set_course_enrollment(p_course_id uuid, p_enrolled bool)` | — | üye | Dersi listeme ekler ya da çıkarır |
| `set_lesson_done(p_lesson_id uuid, p_done bool)` | — | üye | Bölümü tamamlandı yapar ya da geri alır |
| `set_webinar_registration(p_webinar_id uuid, p_registered bool)` | — | üye | Seminere kaydolur ya da kaydı siler |
| `ask_question(p: {client_id, topic*, body*})` | jsonb | üye | Soru sorar (herkese açık yayınlanır) |
| `answer_question(p_question_id uuid, p_body text)` | jsonb | üye | Yanıt yazar; diploması onaylı hekimin ve ekibin yanıtı rozetlidir |
| `delete_question(p_id uuid)` | — | üye | Kendi sorumu siler |
| `delete_answer(p_id uuid)` | — | üye | Kendi yanıtımı siler |

### Destek

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `list_faqs()` ○ | jsonb | herkes | Sık sorulan sorular |
| `my_tickets()` ○ | jsonb | üye | Destek taleplerim (en çok 50) |
| `get_ticket(p_id uuid)` ○ | jsonb | üye, ekip | Talep ve yazışması |
| `list_tickets(p_status ticket_status = 'open', p_page int = 1, p_page_size int = 20)` ○ | jsonb | ekip | Destek kuyruğu (öncelikli talepler önce) |
| `create_ticket(p: {client_id, contact, body*, contact_name, topic, is_live})` | jsonb | herkes | Destek talebi; `is_live` öncelikli destektir, kuyrukta öne geçer. Üye olmayan `contact` yazar |
| `reply_ticket(p_id uuid, p_body text)` | jsonb | üye, ekip | Talebe mesaj ekler; ekip yazınca üyeye bildirim gider |
| `close_ticket(p_id uuid)` | jsonb | üye, ekip | Talebi kapatır |

### Kurum

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `my_organization()` ○ | jsonb | üye | Kurumsal panel: bilgiler, sayılar, ekip, davetler, yüklemeler |
| `get_invite(p_token uuid)` ○ | jsonb | herkes | Davetin özeti (kurum, yetki, davet eden) |
| `save_organization(p: {province_id, district_id, name*, type*, description, logo_path})` | jsonb | üye | Kurum açar; kurumun yöneticisi bilgilerini günceller. Kurum onaysız açılır, adı değişince onayı düşer |
| `invite_member(p: {email*, role, name})` | jsonb | kurum yöneticisi | Ekip daveti; bağlantı `/kurumsal?davet=<token>` |
| `respond_invite(p_token uuid, p_accept bool)` | jsonb | üye | Daveti kabul ya da reddeder |
| `cancel_invite(p_id uuid)` | — | kurum yöneticisi | Bekleyen daveti iptal eder |
| `set_member_role(p_user_id uuid, p_role org_member_role)` | — | kurum yöneticisi | Ekip üyesinin yetkisini değiştirir (yöneticininkini yalnızca sahip) |
| `remove_member(p_user_id uuid)` | — | üye | Yönetici üyeyi çıkarır (yöneticiyi yalnızca sahip); herkes kendi kimliğiyle ayrılabilir |
| `import_listings(p: {file_name*, total_rows*, rows*, kind, job_id})` | jsonb | kurum editörü | Tablo satırlarını taslak ilan yapar (çağrı başına en çok 100 satır) |
| `transfer_organization(p_user_id uuid)` | jsonb | kurum sahibi | Kurumu bir ekip üyesine devreder; onay düşer, yeni sahip kendi belgesini gönderir |
| `close_organization()` | — | kurum sahibi | Kurumu kapatır; ilanlar üyelerde kalır |

### Bildirim, tercih, açık ayarlar

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `app_config()` ○ | jsonb | herkes | Herkese açık ayarlar: emanet açık mı, destek e-postası, telefonu, saatleri |
| `list_notifications(p_before bigint?, p_limit int = 20)` ○ | jsonb | üye | Bildirimlerim (yeniden eskiye, imleçli) |
| `unread_notification_count()` ○ | int | üye | Okunmamış bildirim sayısı (en çok 100); `my_badges` içinde de gelir |
| `get_my_prefs()` ○ | jsonb | üye | Kayıtlı arayüz tercihlerim |
| `mark_notifications_read(p_ids bigint[]?)` | int | üye | Verilen ya da bütün bildirimleri okundu yapar |
| `set_my_pref(p_key text, p_value jsonb)` | — | üye | Tek tercihi yazar; `null` siler |

### Ana sayfa ve özetler

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `home_feed(p_limit int = 8)` ○ | jsonb | herkes | Karşılama sayfası vitrini |
| `my_dashboard()` ○ | jsonb | üye | Pano özeti: teklifler, yaklaşan işler, süt, son sohbetler |
| `my_profile_stats()` ○ | jsonb | üye | Profil kutuları: ilan, görüntülenme, teklif, favori |
| `seller_listings(p_user_id uuid, p_page int = 1, p_page_size int = 24)` ○ | jsonb | herkes | Bir üyenin yayındaki ilanları |
| `sitemap_listings(p_after bigint = 0, p_limit int = 5000)` ○ | jsonb | herkes | Site haritası için yayındaki ilan adresleri (5.000'lik parçalar) |

### Yönetim

| İşlev | Döner | Kim | Ne yapar |
|---|---|---|---|
| `admin_overview()` ○ | jsonb | ekip | Panel sayıları ve 14 günlük ilan hacmi |
| `admin_listing_queue(p_page int = 1, p_page_size int = 20)` ○ | jsonb | ekip | Onay bekleyen ilanlar, risk puanı ve nedenleriyle |
| `admin_health()` ○ | jsonb | ekip | Veritabanı boyutu, bağlantı, önbellek, zamanlanmış işlerin durumu |
| `admin_users(p_query text?, p_page int = 1, p_page_size int = 20)` ○ | jsonb | ekip | Üye arama (ad, e-posta, telefon); `verified_types` onaylı belgeleridir |
| `admin_settings()` ○ | jsonb | yönetici | Sunucu ayarları |
| `admin_audit(p_before bigint?, p_limit int = 50)` ○ | jsonb | yönetici | Ekip işlemlerinin kaydı (imleçli) |
| `admin_set_suspended(p_user_id uuid, p_suspended bool, p_reason text?)` | — | yönetici | Üyeyi askıya alır (gerekçe zorunlu) ya da açar |
| `admin_set_staff(p_user_id uuid, p_role text?)` | — | yönetici | Ekip yetkisi verir ya da kaldırır (`moderator`, `admin`, `null`) |
| `admin_set_setting(p_key text, p_value jsonb)` | — | yönetici | Ayar değiştirir (türü değişmez) |

## 4. Gövde alanları ve arama süzgeçleri

`create_listing` ve `update_listing` gövdesindeki `details`, ilan türüne göre şu alanları alır (alan adları ilgili
tablonun sütun adlarıdır). `photos` dizisi `[{path, width, height}]` biçimindedir; ilk fotoğraf kapaktır.

| İlan türü (`kind`) | Tablo | `details` alanları |
|---|---|---|
| `animal` | `listing_animals` | `animal_class`, `species`, `purposes`, `breed`, `gender`, `age_months`, `weight_kg`, `quantity`, `ear_tag_no`, `vaccinated`, `health_report`, `pregnant`, `pregnancy_months`, `with_offspring`, `pedigree_registered`, `daily_milk_liters`, `lactation_no`, `herd_animal_id` (`species` zorunlu) |
| `machinery`, `rental` | `listing_machinery` | `category`, `brand`, `model`, `model_year`, `working_hours`, `horsepower`, `capacity_label`, `condition`, `has_cabin`, `drive_type`, `rental_period`, `with_operator`, `min_days`, `deposit_amount`, `fuel_included`, `equipment_note` (`rental_period`, `with_operator`, `min_days`, `deposit_amount`, `fuel_included` yalnızca kiralamada) |
| `feed` | `listing_feed` | `feed_groups`, `feed_type`, `unit`, `package_weight_kg`, `protein_pct`, `stock_quantity`, `min_order_quantity`, `wholesale`, `delivery_included`, `organic`, `certified`, `harvest_year` |
| `job` | `listing_jobs` | `side`, `position`, `cattle_count`, `sheep_count`, `experience_years`, `salary_min`, `salary_max`, `salary_period`, `insurance`, `accommodation`, `family_housing`, `meals`, `seasonal`, `worker_count`, `start_date` |
| `vet` | `listing_vet` | `listing_type`, `provider_type`, `clinic_name`, `services`, `emergency_247`, `service_radius_km`, `consultation_fee`, `experience_years` (`license_verified` alanını sunucu, hekim rozetinden yazar) |
| `transport` | `listing_transport` | `transport_type`, `vehicle_type`, `capacity_large_animals`, `capacity_small_animals`, `capacity_tons`, `has_ramp`, `has_ventilation`, `has_permit`, `origin_province_id`, `destination_province_id`, `is_return_trip`, `available_from`, `price_per_km` |
| `other` | — | ayrıntı yok |

`search_listings` ve `map_listings` süzgeçleri (hepsi isteğe bağlı; seçenekli alanlar tek değer ya da dizi alır):

| Konu | Alanlar |
|---|---|
| Ortak | `q`, `kinds`, `province_id`, `district_id`, `lat` + `lng` + `radius_km`, `min_price`, `max_price`, `featured`, `urgent`, `verified`, `with_photo`, `seller_id`, `organization_id`, `exclude_id` |
| Hayvan | `animal_class`, `species`, `purposes`, `breeds`, `gender`, `min_age_months`, `max_age_months`, `min_weight_kg`, `max_weight_kg`, `min_milk_liters`, `max_milk_liters`, `vaccinated`, `health_report`, `pregnant` |
| Makine, kiralama | `categories`, `brands`, `min_year`, `max_year`, `min_hours`, `max_hours`, `min_horsepower`, `max_horsepower`, `condition`, `drive_type`, `rental_period`, `has_cabin`, `with_operator` |
| Yem ve ürün | `feed_groups`, `feed_types`, `min_protein`, `max_protein`, `delivery_included`, `wholesale`, `organic`, `certified` |
| İş | `side`, `positions`, `min_experience_years`, `max_experience_years`, `min_salary`, `insurance`, `accommodation`, `family_housing`, `meals` |
| Veteriner | `vet_listing_type`, `provider_type`, `services`, `emergency`, `license_verified` |
| Nakliye | `transport_type`, `vehicle_types`, `origin_province_id`, `destination_province_id`, `return_trip`, `has_permit` |

`sort`: `recommended` (varsayılan; `prefer_province_id` ilindekiler önce), `newest`, `price_asc`, `price_desc`,
`most_viewed`, `nearest` (`lat` ve `lng` ister). Yanıttaki `fuzzy = true`, sonucun yazım hatası düzeltilerek
bulunduğunu gösterir. Seçenek değerlerinin Türkçe karşılıkları `core_domain` enum'larındadır (`dbValue`, `label`).

## 5. Doğrudan açık tablolar

`public` şemasındaki 59 tablonun hepsinde RLS açıktır; aşağıdaki 11 tablo dışında hepsi istemciye tümüyle
kapalıdır:

| Tablo | Kim | Ne için |
|---|---|---|
| `provinces`, `districts` | herkes okur | 81 il ve 973 ilçe, merkez koordinatlarıyla |
| `breeds`, `machinery_brands` | herkes okur | Irk ve marka önerileri; ilanda ikisi de serbest metindir |
| `faqs`, `info_cards`, `webinars`, `market_bulletins`, `market_products`, `courses`, `course_lessons` | ekip okur ve yazar | Panelin **İçerik** sekmesi. Ziyaretçi bu içeriği işlevlerle okur; her değişiklik işlem kaydına düşer |

Sözlük tablolarına istemciden yazılamaz; değişiklik tohum ya da yeni migration ile gelir.

## 6. Dosya kovaları

Yol her zaman `<üye kimliği>/<rastgele ad>.<uzantı>` biçimindedir. Herkese açık kovalar adresle, özel kovalar süreli
imzalı adresle okunur. Her ilan fotoğrafının yanında adı `_k` ile biten küçük hâli de yüklenir (`thumbPath`).

| Kova | Erişim | En çok | Türler | Kim okur | Ne için |
|---|---|---|---|---|---|
| `listing-photos` | açık | 10 MB | JPG, PNG, WebP | herkes | İlan fotoğrafları |
| `avatars` | açık | 5 MB | JPG, PNG, WebP | herkes | Profil fotoğrafı |
| `org-media` | açık | 5 MB | JPG, PNG, WebP | herkes | Kurum logosu |
| `content-media` | açık | 20 MB | JPG, PNG, WebP, PDF | herkes | Ders kapağı ve içerik görselleri |
| `verification-docs` | özel | 10 MB | JPG, PNG, PDF | sahibi, ekip | Doğrulama belgeleri |
| `chat-media` | özel | 10 MB | JPG, PNG, WebP, PDF | sahibi, sohbetin iki tarafı | Sohbet ekleri (ekip okuyamaz) |
| `herd-docs` | özel | 10 MB | JPG, PNG, WebP, PDF | yalnızca sahibi | Sürü fotoğraf ve belgeleri (web arayüzü henüz kullanmıyor) |
| `support-files` | özel | 10 MB | JPG, PNG, WebP, PDF | sahibi, ekip | Destek ekleri (web arayüzü henüz kullanmıyor) |
| `escrow-docs` | özel | 10 MB | JPG, PNG, PDF | sahibi, uyuşmazlığın tarafları, ekip | Uyuşmazlık kanıtları |

- **Yükleme:** üye yalnızca kendi klasörüne, günlük sayı ve boyut sınırı içinde (§8); askıdaki hesap yükleyemez. `content-media` yalnızca
  ekibe açıktır.
- **Üzerine yazma:** kapalıdır; yüklenen dosya değiştirilemez, her yükleme yeni bir ad alır (ekip yalnızca `content-media` dosyalarını yenileyebilir).
- **Silme:** sahibi siler. Süren bir uyuşmazlığa eklenmiş `escrow-docs` dosyası kayıt kapanana kadar silinmez. İlanda kullanılan
  bir fotoğraf silinse bile aynı adla yeniden yüklenemez; onaylanan fotoğraf sonradan başkasıyla değişmez.

## 7. Canlı olaylar ve bildirimler

Her üyenin tek bir özel yayın kanalı vardır: `user:<üye kimliği>` (Supabase Realtime, Broadcast). Üye yalnızca kendi
kanalını dinler; istemciden yayın yapılamaz. Yük küçüktür, ayrıntı API'den yeniden okunur. Bağlantı kopup yeniden
kurulunca istemci bağlı verileri tazeler (`RealtimeHub.reconnected`).

| Olay | Yük | Kime |
|---|---|---|
| `message.new` | `conversation_id`, `message_id`, `sender_id` (mesaj silinince `sender_id` gelmez) | sohbetin iki tarafı |
| `conversation.read` | `conversation_id`, `last_read_id` | sohbetin iki tarafı |
| `offer.updated` | `offer_id`, `conversation_id`, `status` | teklifin iki tarafı |
| `emergency.updated` | `emergency_id`, `status` | acil çağrıyı açan üye ve çağrılan hekimler |
| `notification.new` | `id`, `category`, `type` | bildirimin sahibi |

Bildirim türleri (`list_notifications` içindeki `type`; `route` tıklanınca açılacak sayfadır). Üye bir konuyu
kapattıysa o konuda bildirim oluşmaz; `system` her zaman gelir.

| Konu | Tür | Ne zaman |
|---|---|---|
| `messages` | `message.new` | Yeni mesaj (okunana kadar sohbet başına bir bildirim) |
| `offers`; randevuda `appointments` | `offer.received`, `offer.accepted`, `offer.rejected`, `offer.completed`, `offer.cancelled` | Teklif, kira, sipariş, başvuru, taşıma ya da randevu geldi, sonuçlandı |
| `offers` | `offer.expired` | Gönderdiğin teklifin süresi doldu |
| `appointments` | `offer.reminder` | Randevudan 24 ve 2 saat, kiradan bir gün önce (iki tarafa) |
| `system` | `emergency.new`, `emergency.accepted`, `emergency.expired`, `emergency.closed` | Hekime acil çağrı geldi · çağrını bir hekim üstlendi · üstlenen olmadı · hekim kapattı |
| `listing_updates` | `listing.approved`, `listing.rejected`, `listing.expiring`, `listing.expired` | İlan onaylandı, reddedildi, 3 günü kaldı, süresi doldu |
| `listing_updates` | `search.match` | Kayıtlı aramaya uyan yeni ilan var |
| `price_drops` | `listing.price_drop` | Favori ilanın fiyatı düştü |
| `reminders` | `herd.task_due`, `herd.birth_near`, `webinar.soon` | Takvimdeki iş, yaklaşan doğum, başlayan seminer |
| `system` | `verification.approved`, `verification.rejected`, `account.suspension` | Doğrulama sonucu, hesabın askıya alınması ya da açılması |
| `system` | `review.new`, `report.resolved`, `question.answered`, `ticket.answered` | Değerlendirme, sonuçlanan şikâyet, soruya ve destek talebine yanıt |
| `system` | `dispute.opened`, `dispute.reply`, `dispute.resolved`, `escrow.<durum>` | Uyuşmazlık ve emanet adımları |
| `system` | `org.invite`, `org.joined`, `org.transferred`, `org.closed` | Kurum daveti, katılım, devir, kapanış |

## 8. Sınırlar ve ayarlar

Sınırlar üye başınadır (ziyaretçide IP'nin günlük özeti kullanılır); aşılınca `rate_limited` döner. "Ayar" sütunundaki
değerler **Yönetim Paneli → Ayarlar** sekmesinden değişir. Ayarı "sabit" olanlar panelde yoktur.

| İşlem | Sınır | Ayar |
|---|---|---|
| İlan verme | 24 saatte 10; büyük çiftlik, bayi ve kurum üyelerinde 50 | `listing_daily_limit`, `listing_daily_limit_enterprise` |
| İlan düzenleme | saatte 120 | sabit |
| İlanı yayına gönderme (onaya düşen her geçiş) | günde 200 | `listing_publish_daily_limit` |
| Toplu ilan yükleme | kurum ve üye başına 24 saatte 5.000 satır; yüklenen taslaklar günlük ilan sınırına sayılmaz | `import_daily_rows` |
| Mesaj | dakikada 30 | `message_minute_limit` |
| Yeni sohbet | günde 40 | `conversation_daily_limit` |
| Teklif, kira, sipariş, başvuru, randevu, taşıma talebi | saatte toplam 20 | `offer_hourly_limit` |
| Telefon numarası görme | saatte 20, günde 60 | `phone_reveal_hourly_limit`, `phone_reveal_daily_limit` |
| Acil hekim çağrısı | günde 5, aynı anda bir açık çağrı | `emergency_daily_limit` |
| Uyuşmazlık kaydı · kayda mesaj · ilan numarası arama | günde 5 · saatte 30 · saatte 20 | `dispute_daily_limit` · sabit · sabit |
| Kurum daveti | günde 30 | `org_invite_daily_limit` |
| Sürü kaydı (hayvan, olay, iş, süt, gelir-gider) | saatte 1.000 | `herd_write_hourly_limit` |
| Takvim işi tamamlama | günde 100 | `herd_task_done_daily_limit` |
| Sürü geçmişine yazılan satır (toplu iş her hayvana bir satır yazar) | 24 saatte 20.000 | `herd_events_daily_limit` |
| Dosya yükleme | 24 saatte 600 dosya ve 150 MB (her fotoğraf iki dosyadır) | `upload_daily_limit`, `upload_daily_mb` |
| Favori · değerlendirme · şikâyet · engelleme | saatte 300 · günde 20 · günde 20 · günde 100 | sabit |
| Doğrulama başvurusu · profil güncelleme | günde 10 · saatte 30 | sabit |
| Soru · yanıt | günde 10 · saatte 20 | sabit |
| Destek talebi · talebe mesaj | günde 10 · saatte 30 | sabit |

Öteki ayarlar:

| Ayar | Varsayılan | Ne yapar |
|---|---|---|
| `auto_approve_max_risk` | 20 | Risk puanı bu değere kadar olan ilan kendiliğinden yayına girer; -1 hepsini onaya düşürür, 100 hepsini yayınlar |
| `auto_publish_daily_limit` | 20 | Bir üyenin 24 saatte kendiliğinden yayına girebilecek ilan sayısı; sonrakiler onay bekler (işletme ya da meslek belgesi onaylı üye hariç) |
| `report_auto_hold_count` | 5 | Bu kadar farklı üyenin şikâyet ettiği ilan (yayında ya da rezerve) incelenene kadar yayından kalkar; ekip onaylamadan geri dönmez. Bu ilandaki şikâyeti daha önce yersiz bulunan üye sayıya katılmaz |
| `listing_lifetime_days` | 60 | İlanın yayında kalma süresi (gün) |
| `listing_max_photos` | 12 | İlan başına fotoğraf (web formu en çok 6 fotoğraf seçtirir) |
| `offer_lifetime_hours` · `offer_min_ratio_pct` | 48 · 50 | Teklifin yanıt süresi (saat) · ilan fiyatına göre en düşük teklif (%) |
| `escrow_enabled` · `escrow_inspection_hours` | kapalı · 48 | Emanet ödeme açık mı · teslimattan sonraki itiraz süresi (saat) |
| `emergency_max_vets` · `vet_default_slots` | 15 · 09:00, 10:30, 13:00, 14:30, 16:00 | Acil çağrının gideceği hekim sayısı · saatini ayarlamamış hekimin randevu saatleri |
| `herd_max_animals` · `herd_max_events` · `herd_reminder_days` | 5.000 · 200.000 · 2 | Sürü defterindeki en çok hayvan · geçmişteki en çok kayıt · işin kaç gün önce hatırlatılacağı |
| `market_min_samples` · `transport_min_samples` · `road_factor_pct` | 5 · 3 · 130 | İlanlardan fiyat üretmek için en az ilan · nakliye ücreti için en az ilan · kuş uçuşu uzaklığı yola çevirme yüzdesi |
| `support_email` · `support_phone` · `support_hours` | boş · boş · boş | Yardım sayfasındaki iletişim bilgileri (herkese açık). Saatler yazılınca "Öncelikli destek" kutusu görünür |
| `database_limit_mb` | 500 | Paneldeki doluluk çubuğunun üst sınırı |
| `view_events_keep_months` | 2 | Yalnızca kurulumda okunur; panelden değiştirmek bir şey değiştirmez |

## 9. Zamanlanmış işler

`pg_cron` çalıştırır; saatler UTC'dir (Türkiye 3 saat ileride). Son sonuç ve hata `private.job_state` tablosuna
yazılır, panelde **Sistem sağlığı** kutusunda görünür.

| İş | Zamanlama | Ne yapar |
|---|---|---|
| `th_platform_partitions` | her gün 01:15 | Olay kayıtlarının gelecek ay bölümlerini açar, süresi dolanları siler (işlem kaydı 24 ay, ham görüntülenme 2 ay) |
| `th_platform_cleanup` | her gün 01:30 | 2 günden eski hız sayaçlarını, 180 günden eski bildirimleri ve 7 günden eski iş günlüklerini siler |
| `th_listings_expire` | 10 dakikada bir | Süresi dolan ilanları ve vitrinleri kapatır, bitişe 3 gün kalan ilanı hatırlatır |
| `th_search_views` | 5 dakikada bir | Yeni görüntülenmeleri günlük toplamlara ve ilan sayacına ekler |
| `th_search_facets` | 10 dakikada bir | Süzgeçlerin yanındaki ilan sayılarını yeniler |
| `th_engagement_price_drops` | 5 dakikada bir | Fiyatı düşen ilanı favorileyenlere bildirir |
| `th_engagement_saved_searches` | 15 dakikada bir | Kayıtlı aramaya uyan yeni ilanları bildirir (arama başına en sık yarım saatte bir) |
| `th_messaging_expire_offers` | 10 dakikada bir | Yanıtlanmayan teklifleri kapatır, göndereni bilgilendirir |
| `th_messaging_response_stats` | her gün 02:10 | Üyelerin yanıt oranını ve süresini hesaplar (son 90 gün, en az 3 sohbet) |
| `th_herd_reminders` | her gün 04:00 | Bugünkü ve 2 gün sonraki sürü işlerini, bir hafta sonraki doğumları hatırlatır |
| `th_services_housekeeping` | 15 dakikada bir | Geçmiş randevu ve kiraları tamamlar, yanıtsız acil çağrıyı 6 saatte kapatır, randevu ve kira hatırlatmalarını gönderir |
| `th_trust_escrow` | her saat, 20 geçe | İtiraz süresi dolan teslimatı onaylar, 3 gün ödenmeyen emaneti iptal eder |
| `th_market_listing_prices` | her gün 23:30 | Yayındaki ilanların orta fiyatını piyasa sayfasına yazar (en az 5 ilan ve 3 satıcı; ekibin o gün girdiği fiyat değişmez) |
| `th_education_webinars` | 10 dakikada bir | Yaklaşık bir saat içinde başlayacak semineri kayıtlılara hatırlatır |

## 10. Hata kodları

İş kuralı hatasında PostgREST yanıtının `message` alanı makine kodu, `details` alanı üyeye gösterilecek Türkçe
cümledir. HTTP durumu: `P0001` 400, `42501` 403 (oturumsuzsa 401), `PT404` 404.
`packages/core_data/lib/src/backend/errors.dart` yanıtı tek bir `AppFailure` türüne çevirir;
kurallar bu sırayla uygulanır:

| Gelen | İstemcideki tür |
|---|---|
| `auth_required`, `PGRST301`, `PGRST303`; oturumsuz çağrıda `42501` | `UnauthorizedFailure` (giriş sayfasına götürür) |
| SQLSTATE `42501` | `ForbiddenFailure` |
| SQLSTATE `PT404`, `not_found` | `NotFoundFailure` |
| `rate_limited`, `*_limit` | `RateLimitFailure` |
| `already_*`, `conflict`, `invalid_status_transition`, `*_taken`, SQLSTATE `23505` | `ConflictFailure` |
| Öteki iş kuralları; SQLSTATE `23514`, `22P02`, `23502`, `22003`, `22007`, `22008` | `ValidationFailure` |
| Zaman aşımı, bağlantı hatası, HTTP `502`–`504` | `NetworkFailure` (okumalar en çok 3 kez kendiliğinden yeniden denenir) |
| Diğerleri | `UnknownFailure` |

Üyelik hataları (`invalid_credentials`, `email_not_confirmed`, `otp_expired`, `over_email_send_rate_limit` …) ve dosya
hataları (`413` dosya büyük, `415` tür desteklenmiyor, `403` izin yok, `404` dosya yok) aynı dosyada Türkçe iletiye çevrilir.

| Kod | SQLSTATE | İstemcide | Nerede | Anlamı |
|---|---|---|---|---|
| `auth_required` | 42501 | Unauthorized | oturum isteyen her işlev | Oturum yok ya da hesap kapatılmış |
| `forbidden` | 42501 | Forbidden | ekip, yönetici ve kurum işlemleri | Bu işlem için yetki yok |
| `account_suspended` | 42501 | Forbidden | yazma işlemleri | Hesap askıya alınmış |
| `not_found` | PT404 | NotFound | kimlik alan her işlev | Kayıt yok ya da çağıran göremez |
| `listing_not_found` | PT404 | NotFound | `open_dispute` | Bu numarada ilan yok |
| `listing_not_active` | P0001 / PT404 | Validation / NotFound | teklif, kiralama, sipariş, başvuru, randevu, taşıma | İlan yayında değil |
| `invite_invalid` | PT404 | NotFound | `get_invite`, `respond_invite` | Davet kullanılmış, iptal edilmiş ya da süresi dolmuş |
| `no_organization` | PT404 | NotFound | kurum işlemleri | Üyenin kurumu yok |
| `rate_limited` | P0001 | RateLimit | §8'deki işlemler | Kısa sürede çok fazla işlem |
| `listing_daily_limit` | P0001 | RateLimit | `create_listing` | 24 saatlik ilan sınırı doldu |
| `favorite_limit` | P0001 | RateLimit | `set_favorite` | En çok 1.000 favori |
| `saved_search_limit` | P0001 | RateLimit | `save_search` | En çok 20 kayıtlı arama |
| `calculation_limit` | P0001 | RateLimit | `save_calculation` | En çok 100 kayıtlı hesap |
| `herd_limit` | P0001 | RateLimit | `save_herd_animal` | Sürü defteri dolu (`herd_max_animals`) |
| `task_limit` | P0001 | RateLimit | `save_herd_task` | En çok 500 bekleyen iş |
| `already_exists` | P0001 | Conflict | `apply_to_job`, `call_emergency_vet`, `open_dispute`, `request_appointment`, `save_herd_animal` | Aynı başvuru, açık çağrı, açık kayıt ya da küpe numarası zaten var |
| `already_pending` | P0001 | Conflict | `submit_verification` | Bu belge için bekleyen başvuru var |
| `already_approved` | P0001 | Conflict | `submit_verification` | Bu doğrulama zaten onaylı |
| `already_reviewed` | P0001 | Conflict | `review_verification`, `resolve_report` | Kayıt daha önce sonuçlanmış |
| `already_member` | P0001 | Conflict | `invite_member`, `respond_invite` | Kişi zaten ekipte ya da bir kuruma bağlı |
| `already_taken` | P0001 | Conflict | `accept_emergency` | Çağrıyı başka hekim aldı ya da çağrı kapandı |
| `dates_taken` | P0001 | Conflict | `request_rental`, `set_rental_blocked`, `respond_offer` | Kiralama günleri dolu |
| `slot_taken` | P0001 | Conflict | `request_appointment`, `respond_offer` | Randevu saati dolu |
| `invalid_status_transition` | P0001 | Conflict | `set_listing_status`, `respond_offer`, `close_offer`, emanet | Kayıt bu duruma geçirilemez |
| `missing_field` | P0001 | Validation | form alan her işlev | Zorunlu alan boş |
| `invalid_<alan>` | P0001 | Validation | form alan her işlev | Değer sayı, tarih, seçenek, aralık ya da uzunluk kuralına uymuyor |
| `invalid_payload` | P0001 | Validation | gövde alan işlevler | Gövde beklenen biçimde değil |
| `invalid_file_path` | P0001 | Validation | dosya yolu alan işlevler | Dosya çağıranın kendi klasöründe değil |
| `invalid_place` | P0001 | Validation | il ve ilçe alan işlevler | İl yok ya da ilçe o ile ait değil |
| `invalid_range` | P0001 | Validation | `herd_calendar`, `rental_quote`, `request_rental`, `set_rental_blocked` | Tarih aralığı ters, geçmişte ya da çok uzun |
| `invalid_user` | P0001 | Validation | `start_conversation`, `block_user`, `submit_review`, `accept_emergency`, `start_escrow` | Kişi bu işlemi kendisiyle yapamaz |
| `invalid_action` | P0001 | Validation | `resolve_report`, `update_escrow` | İşlem bu adımda ya da bu içerikte yapılamaz |
| `invalid_role` | P0001 | Validation | `invite_member`, `set_member_role`, `remove_member`, `transfer_organization`, `admin_set_staff` | Yetki geçersiz ya da sahiplik bu yolla değişmez |
| `invalid_status` | P0001 | Validation | `my_listings` | `p_status` geçersiz |
| `invalid_type` | P0001 | Validation | `submit_verification` | Telefon belgeyle doğrulanmaz |
| `invalid_value` | P0001 | Validation | `admin_set_setting` | Ayarın türü değişmez |
| `invalid_confirm` | P0001 | Validation | `delete_my_account` | Onay metni yanlış |
| `invalid_contact` | P0001 | Validation | `create_ticket` | Geçerli bir e-posta ya da telefon değil |
| `invalid_email` | P0001 | Validation | `invite_member` | E-posta geçersiz |
| `invalid_phone` | P0001 | Validation | `update_my_profile` | Telefon geçersiz |
| `invalid_ear_tag` | P0001 | Validation | `save_herd_animal` | Küpe numarası TR ve 10-12 rakam değil |
| `invalid_birth_date` | P0001 | Validation | `save_herd_animal` | Doğum tarihi ileride |
| `invalid_gender` | P0001 | Validation | `save_herd_animal` | Erkek hayvana gebelik ya da süt bilgisi |
| `invalid_parent` | P0001 | Validation | `save_herd_animal` | Anne dişi, baba erkek ve aynı sürüde olmalı |
| `invalid_event_date` | P0001 | Validation | `save_herd_event` | İleri tarihli sağlık kaydı |
| `invalid_entry_date` | P0001 | Validation | `save_herd_finance` | Tarih ileride ya da 10 yıldan eski |
| `invalid_day` | P0001 | Validation | `record_herd_milk`, `save_market_prices` | Gün ileride ya da çok eski |
| `invalid_product` | P0001 | Validation | `save_market_prices` | Böyle bir piyasa ürünü yok |
| `invalid_region` | P0001 | Validation | `save_market_prices` | Böyle bir bölge yok |
| `invalid_hours` | P0001 | Validation | `save_vet_hours` | Saat `09:00` biçiminde değil |
| `invalid_slot` | P0001 | Validation | `request_appointment` | Saat hekimin listesinde yok |
| `invalid_start_date` | P0001 | Validation | `request_transport` | Taşıma tarihi geçmişte |
| `listing_not_editable` | P0001 | Validation | `update_listing` | Satılmış ya da kaldırılmış ilan |
| `too_many_photos` | P0001 | Validation | `create_listing`, `update_listing` | Fotoğraf sayısı `listing_max_photos` sınırını aşıyor |
| `own_listing` | P0001 | Validation | teklif, sohbet, kiralama, sipariş, başvuru, randevu, taşıma | İlan çağıranın kendisinin |
| `offer_too_low` | P0001 | Validation | `make_offer` | Teklif `offer_min_ratio_pct` oranının altında |
| `offer_expired` | P0001 | Validation | `respond_offer` | Teklifin süresi dolmuş ya da randevu saati geçmiş |
| `min_days` | P0001 | Validation | `request_rental` | En az kiralama gününden kısa |
| `min_order` | P0001 | Validation | `request_bulk_order` | En az sipariş miktarının altında |
| `out_of_stock` | P0001 | Validation | `request_bulk_order` | Satıcının stoğu yetersiz |
| `blocked` | 42501 / P0001 | Forbidden / Validation | mesaj, teklif ve talepler | Taraflardan biri ötekini engellemiş |
| `user_unavailable` | P0001 | Validation | mesaj, teklif ve talepler | Üye hesabını kapatmış |
| `message_not_deletable` | P0001 | Validation | `delete_message` | Mesaj başkasının ya da bir saatten eski |
| `phone_hidden` | P0001 | Validation | `reveal_seller_phone`, `reveal_contact_phone` | Üye numarasını paylaşmıyor |
| `phone_locked` | P0001 | Validation | `update_my_profile` | Doğrulanmış numara buradan değişmez |
| `name_locked` | P0001 | Validation | `update_my_profile` | Kimliği onaylı üyenin ad soyadı buradan değişmez; görünen adında adı ya da soyadı geçmelidir |
| `invalid_display_name` | P0001 | Validation | `update_my_profile` | Ad TarımHayat ekibini çağrıştırıyor ya da farklı alfabeleri karıştırıyor |
| `invalid_name` | P0001 | Validation | `save_organization` | Kurum adı TarımHayat ekibini çağrıştırıyor ya da farklı alfabeleri karıştırıyor (boş ya da çok uzun ad da bu kodu verir) |
| `review_not_allowed` | P0001 | Validation | `submit_review` | Bu üyeyle hiç iletişim kurulmamış |
| `dispute_closed` | P0001 | Validation | `reply_dispute`, `close_dispute` | Kayıt kapanmış |
| `escrow_pending` | P0001 | Validation | `close_dispute` | Kayda bağlı emanet henüz sonuçlanmadı |
| `escrow_disabled` | P0001 | Validation | `start_escrow` | Emanet ödeme kapalı (`escrow_enabled`) |
| `amount_mismatch` | P0001 | Validation | `escrow_payment_received` | Tutar emanet kaydıyla eşleşmiyor |
| `organization_has_members` | P0001 | Validation | `check_account_closing`, `delete_my_account` | Kurumda başka üyeler var |
| `account_under_review` | P0001 | Validation | `check_account_closing`, `delete_my_account` | Askıdaki hesap inceleme bitmeden kapatılamaz |
| `open_dispute` | P0001 | Validation | `check_account_closing`, `delete_my_account` | Süren uyuşmazlık ya da emanet işlemi var |
| `immutable_column` | P0001 | Validation | iç denetim | İlanın ya da teklifin değişmez alanı değiştirilmek istendi |

## 11. Listeyi denetlemek

Aşağıdaki sorgu, istemciye açık işlevlerin güncel listesini verir (yerel veritabanında ya da SQL Editor'de):

```sql
select p.proname, pg_get_function_arguments(p.oid) as girdiler, pg_get_function_result(p.oid) as doner,
       has_function_privilege('anon', p.oid, 'execute') as ziyaretciye_acik,
       obj_description(p.oid, 'pg_proc') as aciklama
from pg_proc p
where p.pronamespace = 'public'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')
order by 1;
```

Ziyaretçiye açık 29 işlevin listesi `supabase/tests/99_security.test.sql` içinde sabittir; başka bir işlev ziyaretçiye
açılırsa test kırılır.
