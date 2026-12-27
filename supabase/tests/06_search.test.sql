-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 06 — Arama, süzgeçler, görüntülenme
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya', null, '905321112233');
  veli uuid := test.make_user('buyer', 'Veli Can');
  simental uuid; holstein uuid; koyun uuid; traktor uuid; konya uuid; v jsonb;
begin
  simental := test.make_listing(ali);
  holstein := test.make_listing(ali, '{"title": "Holstein sağmal inek", "price": 95000, "details": {"species": "cattle", "breed": "Holstein", "gender": "female", "age_months": 48, "purposes": ["dairy"], "daily_milk_liters": 28}}');
  koyun := test.make_listing(ali, '{"title": "Akkaraman koyun", "price": 9000, "province_id": 42, "district_id": null, "details": {"species": "sheep", "breed": "Akkaraman", "gender": "female"}}');
  traktor := test.make_listing(ali, '{"kind": "machinery", "title": "Massey Ferguson 5710", "price": 1500000, "price_unit": "total", "details": {"category": "tractor", "brand": "Massey Ferguson", "model_year": 2020}}');
  konya := test.make_listing(ali, '{"kind": "rental", "title": "Kiralık biçerdöver", "price": 90, "price_unit": "per_decare", "province_id": 42, "district_id": null, "details": {"category": "combine"}}');
  update public.listings set is_featured = true where id = koyun;

  perform test.login_anon();
  v := public.search_listings();
  perform test.eq((v ->> 'total')::int, 5, 'hepsi');
  perform test.eq(v #>> '{items,0,id}', koyun::text, 'vitrin önce');
  perform test.ok(v::text not like '%905321112233%', 'telefon sızmaz');

  -- Metin araması
  perform test.eq((public.search_listings('{"q": "SİMENTAL erzurum"}') #>> '{items,0,id}'), simental::text, 'ırk + şehir');
  perform test.eq((public.search_listings('{"q": "büyükbaş"}') ->> 'total')::int, 2, 'kategori sözcüğü');
  perform test.eq((public.search_listings('{"q": "traktör"}') #>> '{items,0,id}'), traktor::text, 'makine türü sözcüğü');
  v := public.search_listings('{"q": "simantal"}');
  perform test.eq((v ->> 'total')::int, 1, 'yazım hatası');
  perform test.eq((v ->> 'fuzzy')::boolean, true, 'yakın eşleşme işareti');
  perform test.eq((public.search_listings('{"q": "zürafa"}') ->> 'total')::int, 0, 'sonuç yok');
  perform test.eq((public.search_listings('{"q": "zürafa"}') ->> 'fuzzy')::boolean, false, 'sonuç yoksa yakın eşleşme işareti de yok');
  perform test.eq((public.search_listings(jsonb_build_object('q', '#' || (public.get_listing(holstein::text) ->> 'public_no'))) #>> '{items,0,id}'), holstein::text, 'ilan numarası');
  perform test.no_raise($q$select public.search_listings('{"q": "%_\\'' or 1=1 --"}')$q$, 'özel karakterler');

  -- Süzgeçler
  perform test.eq((public.search_listings('{"kind": "animal"}') ->> 'total')::int, 3, 'tür');
  perform test.eq((public.search_listings('{"kinds": ["machinery", "rental"]}') ->> 'total')::int, 2, 'iki tür');
  perform test.eq((public.search_listings('{"kind": "animal", "breeds": ["Simental", "Holstein"]}') ->> 'total')::int, 2, 'ırklar');
  perform test.eq((public.search_listings('{"kind": "animal", "purposes": ["dairy"]}') ->> 'total')::int, 1, 'süt hayvanı');
  perform test.eq((public.search_listings('{"kind": "animal", "animal_class": "small_ruminant"}') ->> 'total')::int, 1, 'küçükbaş');
  perform test.eq((public.search_listings('{"kind": "animal", "vaccinated": true}') ->> 'total')::int, 1, 'aşılı');
  perform test.eq((public.search_listings('{"kind": "animal", "min_price": 80000, "max_price": 90000}') ->> 'total')::int, 1, 'fiyat aralığı');
  perform test.eq((public.search_listings('{"kind": "machinery", "categories": ["tractor"], "brands": ["massey ferguson"], "min_year": 2019}') ->> 'total')::int, 1, 'makine süzgeçleri');
  perform test.eq((public.search_listings('{"province_id": 42}') ->> 'total')::int, 2, 'il');
  perform test.eq((public.search_listings('{"lat": 37.87, "lng": 32.48, "radius_km": 50}') ->> 'total')::int, 2, 'yakınımda');
  v := public.search_listings('{"kind": "animal", "lat": 37.87, "lng": 32.48, "sort": "nearest"}');
  perform test.eq(v #>> '{items,0,id}', koyun::text, 'en yakın');
  perform test.ok((v #>> '{items,0,distance_km}')::numeric < 30, 'uzaklık');
  perform test.eq((public.search_listings('{"verified": true}') ->> 'total')::int, 0, 'onaylı satıcı yok');
  perform test.eq((public.search_listings(jsonb_build_object('seller_id', ali, 'exclude_id', simental)) ->> 'total')::int, 4, 'satıcının diğer ilanları');
  perform test.raises($q$select public.search_listings('{"kind": "yok"}')$q$, 'invalid_kind', 'geçersiz tür');

  -- Sıralama ve sayfalama
  v := public.search_listings('{"kind": "animal", "sort": "price_desc", "page_size": 2}');
  perform test.eq(v #>> '{items,0,id}', holstein::text, 'fiyat azalan');
  perform test.eq(jsonb_array_length(v -> 'items'), 2, 'sayfa boyutu');
  v := public.search_listings('{"kind": "animal", "sort": "price_desc", "page_size": 2, "page": 2}');
  perform test.eq(v #>> '{items,0,id}', koyun::text, 'ikinci sayfa');
  perform test.eq((public.search_listings('{"prefer_province_id": 25, "kind": "machinery"}') ->> 'total')::int, 1, 'il önceliği süzgeç değildir');

  -- Harita, karşılaştırma, benzerler
  perform test.eq(jsonb_array_length(public.map_listings('{"kind": "animal"}')), 3, 'harita');
  v := public.get_listings(array[traktor::text, public.get_listing(simental::text) ->> 'slug', 'olmayan-ilan-99999']);
  perform test.eq(jsonb_array_length(v), 2, 'karşılaştırma');
  perform test.eq(v #>> '{0,id}', traktor::text, 'sıra korunur');
  v := public.similar_listings(simental);
  perform test.eq(v #>> '{0,id}', holstein::text, 'benzer: aynı tür ve il');
  perform test.raises($q$select public.get_listing('yok-123456')$q$, 'not_found', 'olmayan ilan');

  -- Süzgeç sayıları
  v := public.listing_facets('animal');
  perform test.eq((v #>> '{total,all}')::int, 3, 'toplam');
  perform test.eq((v #>> '{breed,simental}')::int, 1, 'ırk sayısı');

  -- Görüntülenme: ziyaretçi bir kez, sahibi hiç sayılmaz
  perform public.track_listing_view(simental);
  perform public.track_listing_view(simental);
  perform test.login(ali);
  perform public.track_listing_view(simental);
  perform test.login(veli);
  perform public.track_listing_view(simental);
  perform test.logout();
  update private.listing_views set created_at = now() - interval '1 minute';
  perform private.run_job('aggregate_listing_views');
  perform private.run_job('aggregate_listing_views');
  perform test.eq((select view_count from public.listings where id = simental), 2, 'görüntülenme');
  perform test.eq(private.owner_views(ali, null, private.today() - 1, private.today()), 2, 'sahip istatistiği');

  -- Yem karşılaştırması
  perform test.make_listing(ali, '{"kind": "feed", "title": "Süt yemi 21 protein", "price": 720, "price_unit": "per_bag", "details": {"feed_type": "dairy_feed", "unit": "bag", "package_weight_kg": 50, "protein_pct": 21}}');
  perform test.make_listing(ali, '{"kind": "feed", "title": "Süt yemi 19 protein", "price": 800, "price_unit": "per_bag", "details": {"feed_type": "dairy_feed", "unit": "bag", "package_weight_kg": 50, "protein_pct": 19}}');
  perform test.make_listing(ali, '{"kind": "feed", "title": "Arpa dökme", "price": 9500, "price_unit": "per_ton", "details": {"feed_type": "barley"}}');
  v := public.feed_price_comparison();
  perform test.eq(jsonb_array_length(v), 2, 'iki ürün türü');
  perform test.eq((v #>> '{0,price_per_kg}')::numeric, 14.40, 'süt yemi 14,40 TL/kg');
  perform test.eq((v #>> '{1,price_per_kg}')::numeric, 9.50, 'arpa 9,50 TL/kg');

  -- "Diğer" sekmesi: diğer yem grubu + türü "diğer" olan ilanlar
  perform test.make_listing(ali, '{"kind": "feed", "title": "Üre gübresi", "price": 24000, "price_unit": "per_ton", "details": {"feed_type": "fertilizer", "delivery_included": true}}');
  perform test.make_listing(ali, '{"kind": "other", "title": "Süzme çiçek balı", "price": 600, "price_unit": "per_kg", "details": {}}');
  perform test.eq((public.search_listings('{"kinds": ["feed", "other"], "feed_groups": ["other"]}') ->> 'total')::int, 2, 'diğer sekmesi');
  perform test.eq((public.search_listings('{"kinds": ["feed", "other"], "feed_groups": ["other"], "delivery_included": true}') ->> 'total')::int, 1, 'diğer sekmesi, nakliye dahil');
  perform test.eq((public.search_listings('{"kind": "feed", "feed_groups": ["other"]}') ->> 'total')::int, 1, 'yalnızca yem');
  perform test.eq((public.search_listings('{"kind": "feed", "feed_groups": ["feed"]}') ->> 'total')::int, 3, 'yem sekmesi');

  -- Güzergâh: ilini yazmayan nakliyeci her yere gider
  perform test.make_listing(ali, '{"kind": "transport", "title": "Erzurum Konya hayvan nakli", "price": 32, "price_unit": "per_km", "details": {"transport_type": "livestock", "vehicle_type": "truck", "origin_province_id": 25, "destination_province_id": 42}}');
  perform test.make_listing(ali, '{"kind": "transport", "title": "Her yere hayvan nakli", "price": 35, "price_unit": "per_km", "details": {"transport_type": "livestock", "vehicle_type": "semi"}}');
  perform test.eq((public.search_listings('{"kind": "transport", "origin_province_id": 25, "destination_province_id": 42}') ->> 'total')::int, 2, 'güzergâh + her yer');
  perform test.eq((public.search_listings('{"kind": "transport", "origin_province_id": 25, "destination_province_id": 6}') ->> 'total')::int, 1, 'başka varış ili');
  perform test.eq((public.search_listings('{"kind": "transport"}') ->> 'total')::int, 2, 'güzergâhsız arama');
end $$;
rollback;

-- ── 105: yuvarlanmış konum, ilan numarası, kilogram fiyatı, harita ──
begin;
do $$
declare
  sevgi uuid; a uuid; b uuid; c uuid; v jsonb;
begin
  perform test.logout();
  sevgi := test.make_user('producer', 'Sevgi Ün');

  -- Uzaklık, herkese gösterilen ~1 km'ye yuvarlanmış noktadan ölçülür
  a := test.make_listing(sevgi, '{"kind": "other", "title": "Konumu gizli ilan", "lat": 40.5449, "lng": 41.9849}');
  perform test.login_anon();
  v := public.search_listings(jsonb_build_object('seller_id', sevgi, 'lat', 40.54, 'lng', 41.98, 'sort', 'nearest'));
  perform test.eq((v #>> '{items,0,distance_km}')::numeric, 0.0, 'uzaklık yuvarlanmış noktaya');
  perform test.eq(v #>> '{items,0,lat}', '40.54', 'gösterilen nokta');

  -- İlan sayfasında yazdığı gibi numara araması
  perform test.logout();
  update public.listings set public_no = 9870011 where id = a;
  perform test.login_anon();
  perform test.eq(public.search_listings('{"q": "İlan No: 9870011"}') #>> '{items,0,id}', a::text, 'İlan No: …');
  perform test.eq(public.search_listings('{"q": "ilan no 9870011"}') #>> '{items,0,id}', a::text, 'ilan no …');

  -- Yemde fiyat sırası kilogram fiyatına göre; 0 yazılan fiyat sona gider
  a := test.make_listing(sevgi, '{"kind": "feed", "title": "Çuvallı yem", "price": 700, "price_unit": "per_bag", "details": {"feed_type": "dairy_feed", "unit": "bag", "package_weight_kg": 50}}');
  b := test.make_listing(sevgi, '{"kind": "feed", "title": "Dökme arpa", "price": 9500, "price_unit": "per_ton", "details": {"feed_type": "barley"}}');
  c := test.make_listing(sevgi, '{"kind": "feed", "title": "Fiyatsız yem", "price": 0, "price_unit": "per_ton", "details": {"feed_type": "barley"}}');
  perform test.login_anon();
  perform test.eq((select string_agg(x ->> 'title', ' < ') from jsonb_array_elements(public.search_listings(
    jsonb_build_object('kind', 'feed', 'seller_id', sevgi, 'sort', 'price_asc')) -> 'items') x), 'Dökme arpa < Çuvallı yem < Fiyatsız yem', 'ucuzdan pahalıya (TL/kg)');
  perform test.eq((select string_agg(x ->> 'title', ' > ') from jsonb_array_elements(public.search_listings(
    jsonb_build_object('kinds', array['feed'], 'seller_id', sevgi, 'sort', 'price_desc')) -> 'items') x), 'Çuvallı yem > Dökme arpa > Fiyatsız yem', 'pahalıdan ucuza (TL/kg)');

  -- Sıfır makine 0 saat sayılır; "Günlük" dekar başı kiralığı, en az maaş aylık olmayan ücreti getirmez
  perform test.logout();
  perform test.make_listing(sevgi, '{"kind": "machinery", "title": "Sıfır traktör", "details": {"category": "tractor", "condition": "brand_new"}}');
  perform test.make_listing(sevgi, '{"kind": "machinery", "title": "Saati yazılmayan traktör", "details": {"category": "tractor", "condition": "used"}}');
  perform test.make_listing(sevgi, '{"kind": "machinery", "title": "Yorgun traktör", "details": {"category": "tractor", "condition": "used", "working_hours": 9000}}');
  perform test.make_listing(sevgi, '{"kind": "rental", "title": "Günlük balya makinesi", "price_unit": "per_day", "details": {"category": "baler", "rental_period": "daily"}}');
  perform test.make_listing(sevgi, '{"kind": "rental", "title": "Dekar başı biçerdöver", "price_unit": "per_decare", "details": {"category": "combine", "rental_period": "daily"}}');
  perform test.make_listing(sevgi, '{"kind": "job", "title": "Aylıkçı çoban", "price": null, "details": {"side": "employer", "position": "shepherd", "salary_min": 32000, "salary_period": "monthly"}}');
  perform test.make_listing(sevgi, '{"kind": "job", "title": "Sezonluk çoban", "price": null, "details": {"side": "employer", "position": "shepherd", "salary_min": 60000, "salary_period": "seasonal"}}');
  perform test.login_anon();
  perform test.eq((select string_agg(x ->> 'title', ',') from jsonb_array_elements(public.search_listings(
    jsonb_build_object('kind', 'machinery', 'seller_id', sevgi, 'max_hours', 5000)) -> 'items') x), 'Sıfır traktör', 'en çok çalışma saati');
  perform test.eq((select string_agg(x ->> 'title', ',') from jsonb_array_elements(public.search_listings(
    jsonb_build_object('kind', 'rental', 'seller_id', sevgi, 'rental_period', 'daily')) -> 'items') x), 'Günlük balya makinesi', 'günlük kiralık');
  perform test.eq((select string_agg(x ->> 'title', ',') from jsonb_array_elements(public.search_listings(
    jsonb_build_object('kind', 'job', 'seller_id', sevgi, 'min_salary', 30000)) -> 'items') x), 'Aylıkçı çoban', 'en az aylık maaş');

  -- Harita: yazım hatasına listeyle aynı hoşgörü; iş ilanında maaş
  perform test.make_listing(sevgi, '{"kind": "job", "title": "Mandıraya sağımcı aranıyor", "price": null, "details": {"side": "employer", "position": "milker", "salary_min": 30000, "salary_max": 35000}}');
  perform test.login_anon();
  v := public.map_listings(jsonb_build_object('q', 'mandraya', 'seller_id', sevgi));
  perform test.eq(jsonb_array_length(v), 1, 'haritada yazım hatası');
  perform test.eq((v #>> '{0,details,salary_min}')::numeric, 30000::numeric, 'haritada maaş');
  perform test.eq(public.map_listings(jsonb_build_object('q', 'zürafa', 'seller_id', sevgi)), '[]'::jsonb, 'olmayan sözcük');
end $$;
rollback;
