-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 04 — İlanlar: oluşturma, güncelleme, moderasyon, durum makinesi
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya', null, '905321112233');
  veli uuid := test.make_user('buyer', 'Veli Can');
  vet uuid := test.make_user('vet', 'Ayşe Demir');
  ekip uuid := test.make_staff();
  v jsonb; v2 jsonb; ilan uuid; diger uuid; istek uuid := gen_random_uuid(); k text;
begin
  update public.profiles set created_at = now() - interval '1 year' where id in (ali, veli, vet);

  -- Oluşturma: doğrulanmış üyenin düzgün ilanı hemen yayına girer
  perform test.login(ali);
  v := public.create_listing(jsonb_build_object(
    'client_id', istek, 'kind', 'animal', 'title', '  Satılık   Simental Düve ', 'price', 85000, 'price_unit', 'per_head',
    'description', 'Aşıları tam, küpe ve pasaportu var.', 'province_id', 25, 'district_id', 1550,
    'details', jsonb_build_object('species', 'cattle', 'breed', 'Simental', 'gender', 'female', 'age_months', 24,
                                  'weight_kg', 450, 'purposes', array['dairy', 'breeding', 'dairy'], 'ear_tag_verified', true),
    'photos', jsonb_build_array(jsonb_build_object('path', ali || '/a.jpg', 'width', 1600, 'height', 1200),
                                jsonb_build_object('path', ali || '/b.jpg'))));
  ilan := (v ->> 'id')::uuid;
  perform test.eq(v ->> 'status', 'active', 'düşük riskli ilan yayında');
  perform test.eq(v ->> 'title', 'Satılık Simental Düve', 'başlık düzeltilir');
  perform test.ok(v ->> 'slug' ~ '^satilik-simental-duve-erzurum-oltu-\d+$', 'slug: ' || (v ->> 'slug'));
  perform test.eq(v ->> 'cover_path', ali || '/a.jpg', 'kapak');
  perform test.eq(jsonb_array_length(v -> 'photos'), 2, 'iki fotoğraf');
  perform test.eq(v #>> '{details,animal_class}', 'large_ruminant', 'sınıf türetilir');
  perform test.eq(v #> '{details,purposes}', '["breeding", "dairy"]'::jsonb, 'amaçlar tekilleşir');
  perform test.eq((v #>> '{details,ear_tag_verified}')::boolean, false, 'küpe doğrulaması istemciden yazılamaz');
  perform test.eq((v ->> 'location_approximate')::boolean, true, 'konum ilçe merkezinden');
  perform test.eq((v ->> 'is_owner')::boolean, true, 'sahibi');
  perform test.eq((public.my_account() #>> '{profile,listing_count}')::int, 1, 'ilan sayacı');
  perform test.eq(public.unread_notification_count(), 1, 'yayında bildirimi');

  -- Aynı istek ikinci kez gelirse yeni ilan açılmaz
  v2 := public.create_listing(jsonb_build_object('client_id', istek, 'kind', 'animal', 'title', 'Başka bir ilan', 'province_id', 25));
  perform test.eq(v2 ->> 'id', v ->> 'id', 'çift gönderim');

  -- Doğrulama hataları
  perform test.raises($q$select public.create_listing('{"kind": "animal", "title": "Abc", "province_id": 25}')$q$, 'invalid_title', 'kısa başlık');
  perform test.raises($q$select public.create_listing('{"kind": "animal", "title": "Satılık inek", "province_id": 25}')$q$, 'missing_field', 'hayvan türü zorunlu');
  perform test.raises($q$select public.create_listing('{"kind": "x", "title": "Satılık inek", "province_id": 25}')$q$, 'invalid_kind', 'geçersiz tür');
  perform test.raises($q$select public.create_listing('{"kind": "other", "title": "Satılık inek"}')$q$, 'missing_field', 'il zorunlu');
  perform test.raises($q$select public.create_listing('{"kind": "other", "title": "Satılık inek", "province_id": 25, "price": -5}')$q$, 'invalid_price', 'eksi fiyat');
  perform test.raises(format($q$select public.create_listing('{"kind": "other", "title": "Satılık inek", "province_id": 25, "photos": [{"path": "%s/x.jpg"}]}')$q$, veli), 'invalid_file_path', 'başkasının fotoğrafı');

  -- Kısmi güncelleme
  v := public.update_listing(ilan, '{"price": 80000, "details": {"weight_kg": 460}}');
  perform test.eq((v ->> 'price')::numeric, 80000::numeric, 'fiyat');
  perform test.eq((v #>> '{details,weight_kg}')::numeric, 460::numeric, 'ağırlık');
  perform test.eq(v #>> '{details,breed}', 'Simental', 'gelmeyen ayrıntı korunur');
  perform test.eq(v ->> 'status', 'active', 'yayında kalır');

  -- Yetki
  perform test.login(veli);
  perform test.raises(format('select public.update_listing(%L, ''{"price": 1}'')', ilan), 'not_found', 'başkası düzenleyemez');
  perform test.raises(format('select public.set_listing_status(%L, ''sold'')', ilan), 'not_found', 'başkası satıldı yapamaz');
  perform test.raises(format('select public.delete_listing(%L)', ilan), 'not_found', 'başkası silemez');
  perform test.raises(format('select public.set_listing_featured(%L, true)', ilan), 'forbidden', 'vitrin personelin');
  v := public.get_listing(ilan::text);
  perform test.eq((v ->> 'is_owner')::boolean, false, 'sahibi değil');
  perform test.ok(not v ? 'address_text', 'adres gösterilmez');

  -- Riskli ilan kuyruğa düşer
  v := public.create_listing('{"kind": "animal", "title": "Acil satılık inek", "description": "Kapora gönder, hemen getireyim. 0532 111 22 33", "price": 100, "province_id": 25, "details": {"species": "cattle"}}');
  diger := (v ->> 'id')::uuid;
  perform test.eq(v ->> 'status', 'pending', 'riskli ilan bekler');
  perform test.raises(format('select public.set_listing_status(%L, ''active'')', diger), 'invalid_status_transition', 'sahip kendini onaylayamaz');
  perform test.login(ali);
  perform test.raises(format('select public.get_listing(%L)', diger), 'not_found', 'bekleyen ilan gizli');
  perform test.login(ekip);
  perform test.raises(format('select public.set_listing_status(%L, ''rejected'')', diger), 'missing_field', 'ret gerekçesi');
  v := public.set_listing_status(diger, 'rejected', 'Kapora istemek yasak.');
  perform test.eq(v ->> 'status', 'rejected', 'reddedildi');

  -- Reddedilen ilan düzeltilse de otomatik onaylanmaz
  perform test.login(veli);
  perform test.eq((public.my_listings('waiting') ->> 'total')::int, 1, 'bekleyenlerim');
  v := public.update_listing(diger, '{"description": "Aşıları tam, sakin bir inek. Yerinde görülebilir.", "price": 90000}');
  perform test.eq(v ->> 'status', 'pending', 'düzeltilince kuyruğa döner');
  perform public.set_listing_status(diger, 'archived');
  v := public.set_listing_status(diger, 'pending');
  perform test.eq(v ->> 'status', 'pending', 'kaldırıp yayınlayarak onay atlanamaz');
  perform test.login(ekip);
  v := public.set_listing_status(diger, 'active');
  perform test.eq(v ->> 'status', 'active', 'personel onayı');
  perform test.ok(v ->> 'reject_reason' is null, 'gerekçe silindi');
  v := public.set_listing_featured(diger, true);
  perform test.eq((v ->> 'is_featured')::boolean, true, 'vitrin');

  -- Durum makinesi
  perform test.login(ali);
  v := public.set_listing_status(ilan, 'reserved');
  v := public.set_listing_status(ilan, 'sold');
  perform test.eq(v ->> 'status', 'sold', 'satıldı');
  perform test.raises(format('select public.set_listing_status(%L, ''active'')', ilan), 'invalid_status_transition', 'satılan geri açılamaz');
  perform test.raises(format('select public.update_listing(%L, ''{"price": 5}'')', ilan), 'listing_not_editable', 'satılan düzenlenemez');
  perform test.eq((public.my_account() #>> '{profile,listing_count}')::int, 0, 'sayaç düştü');

  -- Telefon
  perform test.logout();
  ilan := test.make_listing(ali);
  perform test.login(veli);
  perform test.raises(format('select public.reveal_seller_phone(%L)', ilan), 'phone_hidden', 'izin yoksa gizli');
  perform test.login(ali);
  perform public.update_my_settings('{"show_phone_on_listings": true}');
  perform test.login(veli);
  perform test.eq(public.reveal_seller_phone(ilan), '+905321112233', 'izin varsa görünür');
  perform test.login_anon();
  perform test.raises(format('select public.reveal_seller_phone(%L)', ilan), 'permission denied%', 'ziyaretçi göremez');
  perform test.logout();
  perform test.eq((select count(*) from private.phone_reveals where viewer_id = veli), 1::bigint, 'KVKK izi');

  -- Bütün türler
  foreach k in array array[
    '{"kind": "machinery", "title": "New Holland TD110D", "price": 1250000, "details": {"category": "tractor", "brand": "New Holland", "model": "TD110D", "model_year": 2018, "horsepower": 110, "working_hours": 3200, "has_cabin": true, "drive_type": "4wd"}}',
    '{"kind": "rental", "title": "Operatörlü kiralık traktör", "price": 5000, "price_unit": "per_day", "details": {"category": "tractor", "with_operator": true, "min_days": 2, "fuel_included": false, "equipment_note": "Pulluk"}}',
    '{"kind": "feed", "title": "Arpa dökme", "price": 9500, "price_unit": "per_ton", "details": {"feed_type": "barley", "unit": "ton", "protein_pct": 11}}',
    '{"kind": "job", "title": "Çoban aranıyor", "price": 42000, "price_unit": "per_month", "details": {"side": "employer", "position": "shepherd", "sheep_count": 300, "insurance": true, "accommodation": true, "worker_count": 1}}',
    '{"kind": "transport", "title": "Erzurum Konya boş dönüş", "price": 32, "price_unit": "per_km", "details": {"transport_type": "livestock", "vehicle_type": "truck", "origin_province_id": 25, "destination_province_id": 42, "is_return_trip": true}}',
    '{"kind": "other", "title": "Satılık köy yumurtası", "price": 250}'] loop
    ilan := test.make_listing(ali, k::jsonb);
    perform test.login(ali);
    v := public.get_listing(ilan::text);
    perform test.eq(v ->> 'kind', k::jsonb ->> 'kind', 'tür ' || (k::jsonb ->> 'kind'));
    if k::jsonb ->> 'kind' = 'feed' then
      perform test.eq(v #> '{details,feed_groups}', '["feed", "crop"]'::jsonb, 'arpa iki sekmede');
    elsif k::jsonb ->> 'kind' = 'transport' then
      perform test.eq(v #>> '{details,destination_province_name}', 'Konya', 'varış adı');
    end if;
    perform test.logout();
  end loop;

  -- Veteriner rozeti ilana kaynaktan gelir
  update public.profiles set vet_verified = true where id = vet;
  ilan := test.make_listing(vet, '{"kind": "vet", "title": "Sahada veteriner hizmeti", "price": 1200, "price_unit": "per_visit", "details": {"services": ["examination", "ultrasound"], "emergency_247": true, "license_verified": false}}');
  perform test.eq((public.get_listing(ilan::text) #>> '{details,license_verified}')::boolean, true, 'diploma rozeti');

  -- Süre dolumu
  update public.listings set expires_at = now() - interval '1 minute' where id = ilan;
  v := private.expire_listings();
  perform test.eq((v ->> 'expired')::int, 1, 'süresi dolan');
  perform test.eq((select status::text from public.listings where id = ilan), 'expired', 'durum expired');
  perform test.login(vet);
  v := public.set_listing_status(ilan, 'pending');
  perform test.eq(v ->> 'status', 'active', 'yeniden yayınla (düşük risk)');
  perform public.delete_listing(ilan);
  perform test.raises(format('select public.get_listing(%L)', ilan), 'not_found', 'silindi');

  -- Askıya alınan üye ilan veremez
  perform test.logout();
  update public.profiles set is_suspended = true where id = veli;
  perform test.login(veli);
  perform test.raises($q$select public.create_listing('{"kind": "other", "title": "Deneme ilanı", "province_id": 25}')$q$, 'account_suspended', 'askıda');
end $$;
rollback;

-- ── 105: bozuk veri, kendiliğinden yayın sınırı, şikâyetle durdurma, ekip yetkisi ──
begin;
do $$
declare
  ekip uuid; oya uuid; naz uuid; efe uuid; cem uuid; s1 uuid; s2 uuid;
  v jsonb; a uuid; b uuid; c uuid; acik uuid;
begin
  perform test.logout();
  ekip := test.make_staff();
  oya := test.make_user('producer', 'Oya Er', null, '905321119001');
  naz := test.make_user('producer', 'Naz Er', null, '905321119002');
  efe := test.make_user('producer', 'Efe Er', null, '905321119003');
  cem := test.make_user('producer', 'Cem Er', null, '905321119004');
  s1 := test.make_user('buyer', 'Birinci Üye');
  s2 := test.make_user('buyer', 'İkinci Üye');
  update public.profiles set created_at = now() - interval '1 year' where id in (oya, naz, efe, cem);
  update private.app_settings set value = '1000' where key = 'listing_daily_limit';
  update private.app_settings set value = '2' where key = 'report_auto_hold_count';

  -- Bozuk veri: tekrarlı dev dizi teke iner, NaN maaş reddedilir
  perform test.login(oya);
  v := public.create_listing(jsonb_build_object('kind', 'feed', 'title', 'Bozuk dizili arpa', 'description', 'Dökme arpa, tarladan teslim.', 'province_id', 25,
    'lat', 40.544123456789012, 'lng', 41.987654321098765,
    'details', jsonb_build_object('feed_type', 'barley', 'feed_groups', array_fill('feed'::text, array[200000]))));
  perform test.eq(v #> '{details,feed_groups}', '["feed"]'::jsonb, 'tekrarlı grup teke iner');
  perform test.eq((v ->> 'location_approximate')::boolean, false, 'haritadan gelen uzun koordinat');
  perform test.raises($q$select public.create_listing('{"kind": "job", "title": "Çoban aranıyor", "province_id": 25, "details": {"salary_min": "NaN"}}')$q$, '*', 'NaN maaş');
  perform test.raises($q$select public.create_listing('{"kind": "transport", "title": "Hayvan nakliyesi", "province_id": 25, "details": {"price_per_km": "NaN"}}')$q$, '*', 'NaN ücret');

  -- Günde çok ilan: sınırdan sonrası onay bekler; yayındakini düzenlemek kuyruğa düşürmez
  perform test.logout();
  update private.app_settings set value = '2' where key = 'auto_publish_daily_limit';
  perform test.login(naz);
  v := public.create_listing('{"kind": "other", "title": "Köy yumurtası", "description": "Günlük taze köy yumurtası.", "province_id": 25}');
  a := (v ->> 'id')::uuid;
  perform test.eq(v ->> 'status', 'active', 'birinci ilan');
  perform test.eq(public.create_listing('{"kind": "other", "title": "Süzme çiçek balı", "description": "Yayla balı, kavanozda.", "province_id": 25}') ->> 'status', 'active', 'ikinci ilan');
  v := public.create_listing('{"kind": "other", "title": "Tulum peyniri", "description": "Bir yıllık koyun peyniri.", "province_id": 25}');
  perform test.eq(v ->> 'status', 'pending', 'sınırdan sonraki ilan onay bekler');
  perform test.eq(public.update_listing((v ->> 'id')::uuid, '{"price": 400}') ->> 'status', 'pending', 'düzenlemekle yayına girmez');
  perform test.eq(public.update_listing(a, '{"title": "Taze köy yumurtası"}') ->> 'status', 'active', 'yayındaki ilanı düzenlemek kuyruğa düşürmez');
  -- Meslek / işletme belgesi onaylı üye muaftır
  perform test.logout();
  update public.profiles set professional_verified = true where id = naz;
  perform test.login(naz);
  perform test.eq(public.create_listing('{"kind": "other", "title": "Yayık tereyağı", "description": "Yayıkta yapılmış tereyağı.", "province_id": 25}') ->> 'status', 'active', 'belgeli üye beklemez');

  -- Art arda reddedilen üyenin yeni ilanı bekler; reddedileni silmek kurtarmaz
  perform test.logout();
  update private.app_settings set value = '20' where key = 'auto_publish_daily_limit';
  a := test.make_listing(efe, '{"kind": "other", "title": "Birinci sahte ilan"}');
  b := test.make_listing(efe, '{"kind": "other", "title": "İkinci sahte ilan"}');
  perform test.login(ekip);
  perform public.set_listing_status(a, 'rejected', 'Sahte');
  perform public.set_listing_status(b, 'rejected', 'Sahte');
  perform test.login(efe);
  perform public.delete_listing(a);
  perform public.delete_listing(b);
  perform test.eq(public.create_listing('{"kind": "other", "title": "Üçüncü ilan", "description": "Bahçeden taze domates.", "province_id": 25}') ->> 'status', 'pending', 'sık reddedilen üye onay bekler');

  -- Çok şikâyet alan "ayrıldı" ilanı da durur; sahibi düzenleyerek ya da kaldırıp yayınlayarak açamaz
  perform test.logout();
  c := test.make_listing(cem, '{"kind": "other", "title": "Şikâyetli ilan"}');
  perform test.login(cem);
  perform public.set_listing_status(c, 'reserved');
  perform test.login(s1);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', c, 'reason', 'fraud'));
  perform test.login(s2);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', c, 'reason', 'fraud'));
  perform test.login(cem);
  perform test.eq(public.get_listing(c::text) ->> 'status', 'pending', 'ayrılmış ilan da incelemeye düşer');
  perform test.eq(public.update_listing(c, '{"title": "Düzeltilmiş ilan"}') ->> 'status', 'pending', 'düzenlemek açmaz');
  perform public.set_listing_status(c, 'archived');
  perform test.eq(public.set_listing_status(c, 'pending') ->> 'status', 'pending', 'kaldırıp yayınlamak açmaz');
  -- Ekip onaylayınca şikâyetler kapanır; aynı kişi tek başına yeniden düşüremez
  perform test.login(ekip);
  perform test.eq(public.set_listing_status(c, 'active') ->> 'status', 'active', 'ekip onayı');
  perform test.logout();
  perform test.row_count(format($q$select 1 from public.reports where target_id = %L and status = 'dismissed'$q$, c), 2, 'şikâyetler kapandı');
  perform test.login(s1);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', c, 'reason', 'fraud'));
  perform test.eq(public.get_listing(c::text) ->> 'status', 'active', 'tek şikâyet yetmez');
  perform test.login(s2);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', c, 'reason', 'fraud'));
  perform test.eq(public.get_listing(c::text) ->> 'status', 'active', 'şikâyeti yersiz bulunanlar birlikte de düşüremez');
  perform test.login(cem);
  perform test.eq(public.update_listing(c, '{"price": 90}') ->> 'status', 'active', 'onaylı ilan düzenlenince yayında kalır');
  perform test.login(oya);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', c, 'reason', 'fraud'));
  perform test.login(naz);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', c, 'reason', 'fraud'));
  perform test.login(ekip);
  perform test.eq(public.get_listing(c::text) ->> 'status', 'pending', 'başka üyelerin şikâyeti yine sayılır');
  perform public.set_listing_status(c, 'active');
  perform test.login(cem);

  -- Şikâyetler tek tek kapatılınca, incelemedeki ilanı sahibi düzenleyerek yayına sokamaz
  perform test.logout();
  a := test.make_listing(cem, '{"kind": "other", "title": "Çok şikâyet alan ilan"}');
  perform test.login(s1);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', a, 'reason', 'fraud'));
  perform test.login(s2);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', a, 'reason', 'fraud'));
  perform test.login(ekip);
  perform test.eq(public.get_listing(a::text) ->> 'status', 'pending', 'incelemeye düştü');
  perform test.logout();
  acik := (select r.id from public.reports r where r.target_id = a::text and r.status = 'open' limit 1);
  perform test.login(ekip);
  perform public.resolve_report(acik, 'resolve');
  perform test.logout();
  perform test.row_count(format($q$select 1 from public.reports where target_id = %L and status = 'open'$q$, a), 0, 'şikâyetler sonuçlandı');
  perform test.login(cem);
  perform test.eq(public.update_listing(a, '{"price": 90}') ->> 'status', 'pending', 'ekip onaylayana kadar bekler');
  -- Ekip üyesi kendi ilanına gelen şikâyeti yayına alarak kapatamaz
  perform test.logout();
  a := test.make_listing(ekip, '{"kind": "other", "title": "Ekip üyesinin ilanı"}');
  perform test.login(s1);
  perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', a, 'reason', 'fraud'));
  perform test.login(ekip);
  perform public.set_listing_status(a, 'reserved');
  perform public.set_listing_status(a, 'active');
  perform test.logout();
  perform test.row_count(format($q$select 1 from public.reports where target_id = %L and status = 'open'$q$, a), 1, 'kendi ilanındaki şikâyet açık kalır');
  perform test.login(cem);

  -- Ekip satılmış ve süresi dolmuş ilanı da kaldırabilir
  perform public.set_listing_status(c, 'sold');
  perform test.login(ekip);
  perform test.eq(public.set_listing_status(c, 'rejected', 'Sahte satış') ->> 'status', 'rejected', 'satılmış ilan kaldırılır');
  perform test.logout();
  a := test.make_listing(cem, '{"kind": "other", "title": "Süresi dolan ilan"}');
  update public.listings set expires_at = now() - interval '1 minute' where id = a;
  perform private.expire_listings();
  perform test.login(ekip);
  perform test.eq(public.set_listing_status(a, 'rejected', 'Yasak ürün') ->> 'status', 'rejected', 'süresi dolmuş ilan kaldırılır');

  -- Ayrıntılardaki serbest metne yazılan telefon ve kapora isteği de denetlenir
  perform test.logout();
  b := test.make_listing(cem, '{"kind": "machinery", "title": "Satılık traktör", "details": {"category": "tractor", "brand": "Massey Ferguson"}}');
  perform test.login(cem);
  perform test.eq(public.update_listing(b, '{"details": {"category": "tractor", "brand": "Massey Ferguson", "equipment_note": "Kapora gönder 0532 111 22 33"}}') ->> 'status',
                  'pending', 'ayrıntıdaki telefon ve kapora');

  -- Yayına gönderme sınırı: taslaktan, arşivden, retten — hepsi sayılır
  perform test.logout();
  update private.app_settings set value = '2' where key = 'listing_publish_daily_limit';
  perform test.login(oya);
  a := (public.create_listing('{"kind": "other", "title": "Taslak ilan", "description": "Bahçeden taze biber.", "province_id": 25, "as_draft": true}') ->> 'id')::uuid;
  perform public.set_listing_status(a, 'pending');
  perform public.set_listing_status(a, 'archived');
  perform public.set_listing_status(a, 'pending');
  perform test.login(ekip);
  perform public.set_listing_status(a, 'rejected', 'Eksik bilgi');
  perform test.login(oya);
  perform test.raises(format($q$select public.set_listing_status(%L, 'pending')$q$, a), 'rate_limited', 'üçüncü gönderim sınıra takılır');
end $$;
rollback;
