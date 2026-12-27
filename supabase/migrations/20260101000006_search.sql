-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 06 — Arama, süzgeç sayıları, ilan sayfası, görüntülenme
--
--  • search_listings / map_listings : süzgeç + Türkçe metin araması (yazım hatasına
--    dayanıklı) + sıralama + sayfalama
--  • listing_facets                 : süzgeçlerin yanındaki sayılar (özet tablodan)
--  • get_listing / get_listings / similar_listings
--  • feed_price_comparison          : yemlerde kilogram başına fiyat
--  • track_listing_view             : tekil görüntülenme; toplamı zamanlanmış iş işler
--
--  Bütün okuma işlevleri ziyaretçilere açıktır ve yalnızca yayındaki ilanları döndürür.
-- ════════════════════════════════════════════════════════════════════════════

-- ── Süzgeç koşulu üreticileri ──────────────────────────────────────────────
-- Değerler önce doğrulanır, sonra %L ile alıntılanır; istemci metni SQL'e
-- hiçbir zaman ham girmez. Sütun adları yalnızca bu dosyadan gelir.
create or replace function private.cond_enum(p jsonb, p_key text, p_label text, p_type regtype, p_column text)
returns text
language plpgsql
stable
as $$
declare
  v text[] := private.arg_enums(p, p_key, p_label, p_type);
begin
  return case
    when v is null then null
    when cardinality(v) = 1 then format('%s = %L::%s', p_column, v[1], p_type)
    else format('%s = any (%L::%s[])', p_column, v, p_type) end;
end
$$;

-- Dizi sütunu: verilen değerlerden en az biri
create or replace function private.cond_overlap(p jsonb, p_key text, p_label text, p_type regtype, p_column text)
returns text
language plpgsql
stable
as $$
declare
  v text[] := private.arg_enums(p, p_key, p_label, p_type);
begin
  return case when v is not null then format('%s && %L::%s[]', p_column, v, p_type) end;
end
$$;

create or replace function private.cond_range(
  p jsonb, p_min_key text, p_max_key text, p_label text, p_low numeric, p_high numeric, p_column text
)
returns text
language plpgsql
stable
as $$
declare
  v_min numeric := private.arg_num(p, p_min_key, p_label, p_low, p_high);
  v_max numeric := private.arg_num(p, p_max_key, p_label, p_low, p_high);
begin
  return nullif(concat_ws(' and ',
    case when v_min is not null then format('%s >= %s', p_column, v_min) end,
    case when v_max is not null then format('%s <= %s', p_column, v_max) end), '');
end
$$;

-- Yalnızca açıkken uygulanan anahtar
create or replace function private.cond_true(p jsonb, p_key text, p_condition text)
returns text
language sql
immutable
as $$ select case when private.arg_bool(p, p_key) then p_condition end $$;

-- ── Süzgeç → SQL ───────────────────────────────────────────────────────────
-- p_fuzzy: tam eşleşme bulunamadığında yazım hatasına hoşgörülü ikinci deneme.
create or replace function private.listing_filter_sql(
  p jsonb, p_fuzzy boolean default false, out from_sql text, out where_sql text
)
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  w text[] := array['l.status = ''active''', 'l.deleted_at is null'];
  d text[];
  v_kinds text[] := coalesce(private.arg_enums(p, 'kinds', 'İlan türü', 'public.listing_kind'),
                             private.arg_enums(p, 'kind', 'İlan türü', 'public.listing_kind'));
  v_q text := nullif(private.search_normalize(left(p ->> 'q', 200)), '');
  v_no text := (regexp_match(p ->> 'q', '^\s*(?:ilan\s*no\s*:?\s*|#)?(\d{5,12})\s*$', 'i'))[1];
  v_token text;
  v_slugs text[];
  v_lat numeric := private.arg_num(p, 'lat', 'Enlem', -90, 90);
  v_lng numeric := private.arg_num(p, 'lng', 'Boylam', -180, 180);
  v_radius numeric := private.arg_num(p, 'radius_km', 'Yarıçap', 1, 2000);
  v_groups text := private.cond_overlap(p, 'feed_groups', 'Ürün grubu', 'public.feed_group', 'f.feed_groups');
begin
  from_sql := 'public.listings l';

  if v_kinds is not null then
    w := w || case when cardinality(v_kinds) = 1
      then format('l.kind = %L::public.listing_kind', v_kinds[1])
      else format('l.kind = any (%L::public.listing_kind[])', v_kinds) end;
  end if;

  -- Metin: her sözcük ayrı ayrı aranır (hepsi geçmeli)
  if v_no is not null then
    w := w || format('(l.public_no = %s or l.search_text like %L)', v_no, '%' || v_no || '%');
  elsif v_q is not null then
    foreach v_token in array (string_to_array(v_q, ' '))[1:8] loop
      w := w || case
        when p_fuzzy and char_length(v_token) >= 4 then format('l.search_text %%> %L', v_token)
        when char_length(v_token) > 3 then format('l.search_text like %L', '%' || v_token || '%')
        -- kısa sözcük yalnızca sözcük başında ("kars" yazarken "ka")
        else format('l.search_text like %L', '% ' || v_token || '%') end;
    end loop;
  end if;

  -- Ortak süzgeçler
  w := w || array_remove(array[
    'l.province_id = ' || private.arg_int(p, 'province_id', 'İl', 1, 81),
    'l.district_id = ' || private.arg_int(p, 'district_id', 'İlçe', 1, 9999999),
    private.cond_range(p, 'min_price', 'max_price', 'Fiyat', 0, 999999999, 'l.price'),
    private.cond_true(p, 'featured', 'l.is_featured'),
    private.cond_true(p, 'urgent', 'l.is_urgent'),
    private.cond_true(p, 'with_photo', 'l.photo_count > 0'),
    private.cond_true(p, 'verified',
      'exists (select 1 from public.profiles s where s.id = l.owner_id and (s.identity_verified or s.cks_verified or s.professional_verified))'),
    format('l.owner_id = %L', private.arg_uuid(p, 'seller_id', 'Satıcı')),
    format('l.organization_id = %L', private.arg_uuid(p, 'organization_id', 'Kurum')),
    format('l.id <> %L', private.arg_uuid(p, 'exclude_id', 'İlan'))
  ], null);
  -- format(%L, null) "NULL" üretir: boş kimlik süzgeçlerini at
  w := array(select x from unnest(w) x where x not like '%= NULL' and x not like '%<> NULL');

  if v_lat is not null and v_lng is not null and v_radius is not null then
    w := w || format('extensions.st_dwithin(l.geog, extensions.st_setsrid(extensions.st_makepoint(%s, %s), 4326)::extensions.geography, %s)',
                     v_lng, v_lat, v_radius * 1000);
  end if;

  -- Hayvan
  v_slugs := array(select private.slugify(x) from unnest(private.jsonb_text_array(p -> 'breeds')) x where x <> '');
  d := array_remove(array[
    private.cond_enum(p, 'animal_class', 'Hayvan sınıfı', 'public.animal_class', 'a.animal_class'),
    private.cond_enum(p, 'species', 'Hayvan türü', 'public.animal_species', 'a.species'),
    private.cond_overlap(p, 'purposes', 'Kullanım amacı', 'public.animal_purpose', 'a.purposes'),
    case when cardinality(v_slugs) > 0 then format('a.breed_slug = any (%L::text[])', v_slugs) end,
    private.cond_enum(p, 'gender', 'Cinsiyet', 'public.gender', 'a.gender'),
    private.cond_range(p, 'min_age_months', 'max_age_months', 'Yaş', 0, 600, 'a.age_months'),
    private.cond_range(p, 'min_weight_kg', 'max_weight_kg', 'Ağırlık', 0, 5000, 'a.weight_kg'),
    private.cond_range(p, 'min_milk_liters', 'max_milk_liters', 'Süt verimi', 0, 200, 'a.daily_milk_liters'),
    private.cond_true(p, 'vaccinated', 'a.vaccinated'),
    private.cond_true(p, 'health_report', 'a.health_report'),
    private.cond_true(p, 'pregnant', 'a.pregnant')
  ], null);
  if cardinality(d) > 0 then
    from_sql := from_sql || ' join public.listing_animals a on a.listing_id = l.id';
    w := w || d;
  end if;

  -- Makine ve kiralama
  v_slugs := array(select private.slugify(x) from unnest(private.jsonb_text_array(p -> 'brands')) x where x <> '');
  d := array_remove(array[
    private.cond_enum(p, 'categories', 'Makine türü', 'public.machinery_category', 'm.category'),
    case when cardinality(v_slugs) > 0 then format('m.brand_slug = any (%L::text[])', v_slugs) end,
    private.cond_range(p, 'min_year', 'max_year', 'Model yılı', 1950, 2100, 'm.model_year'),
    private.cond_range(p, 'min_hours', 'max_hours', 'Çalışma saati', 0, 1000000, 'm.working_hours'),
    private.cond_range(p, 'min_horsepower', 'max_horsepower', 'Motor gücü', 1, 2000, 'm.horsepower'),
    private.cond_enum(p, 'condition', 'Durum', 'public.machine_condition', 'm.condition'),
    private.cond_enum(p, 'drive_type', 'Çekiş', 'public.drive_type', 'm.drive_type'),
    private.cond_enum(p, 'rental_period', 'Kiralama dönemi', 'public.rental_period', 'm.rental_period'),
    private.cond_true(p, 'has_cabin', 'm.has_cabin'),
    private.cond_true(p, 'with_operator', 'm.with_operator')
  ], null);
  if cardinality(d) > 0 then
    from_sql := from_sql || ' join public.listing_machinery m on m.listing_id = l.id';
    w := w || d;
  end if;

  -- Yem ve ürün. Pazarın "Diğer" sekmesi, türü "diğer" olan ilanları da kapsar.
  if v_kinds @> '{other}' and p -> 'feed_groups' ? 'other' then
    v_groups := format('(l.kind = ''other'' or %s)', v_groups);
  end if;
  d := array_remove(array[
    v_groups,
    private.cond_enum(p, 'feed_types', 'Ürün türü', 'public.feed_type', 'f.feed_type'),
    private.cond_range(p, 'min_protein', 'max_protein', 'Protein', 0, 100, 'f.protein_pct'),
    private.cond_true(p, 'delivery_included', 'f.delivery_included'),
    private.cond_true(p, 'wholesale', 'f.wholesale'),
    private.cond_true(p, 'organic', 'f.organic'),
    private.cond_true(p, 'certified', 'f.certified')
  ], null);
  if cardinality(d) > 0 then
    from_sql := from_sql || ' left join public.listing_feed f on f.listing_id = l.id';
    w := w || d;
  end if;

  -- İş ilanı
  d := array_remove(array[
    private.cond_enum(p, 'side', 'İlan yönü', 'public.job_side', 'j.side'),
    private.cond_enum(p, 'positions', 'Pozisyon', 'public.job_position', 'j."position"'),
    private.cond_range(p, 'min_experience_years', 'max_experience_years', 'Deneyim', 0, 80, 'j.experience_years'),
    private.cond_range(p, 'min_salary', null, 'Maaş', 0, 999999999, 'coalesce(j.salary_max, j.salary_min)'),
    private.cond_true(p, 'insurance', 'j.insurance'),
    private.cond_true(p, 'accommodation', '(j.accommodation or j.family_housing)'),
    private.cond_true(p, 'family_housing', 'j.family_housing'),
    private.cond_true(p, 'meals', 'j.meals')
  ], null);
  if cardinality(d) > 0 then
    from_sql := from_sql || ' join public.listing_jobs j on j.listing_id = l.id';
    w := w || d;
  end if;

  -- Veteriner
  d := array_remove(array[
    private.cond_enum(p, 'vet_listing_type', 'Hizmet türü', 'public.vet_listing_type', 'v.listing_type'),
    private.cond_enum(p, 'provider_type', 'Hekim / klinik', 'public.vet_provider_type', 'v.provider_type'),
    private.cond_overlap(p, 'services', 'Hizmet', 'public.vet_service', 'v.services'),
    private.cond_true(p, 'emergency', 'v.emergency_247'),
    private.cond_true(p, 'license_verified', 'v.license_verified')
  ], null);
  if cardinality(d) > 0 then
    from_sql := from_sql || ' join public.listing_vet v on v.listing_id = l.id';
    w := w || d;
  end if;

  -- Nakliye
  d := array_remove(array[
    private.cond_enum(p, 'transport_type', 'Taşıma türü', 'public.transport_type', 't.transport_type'),
    private.cond_enum(p, 'vehicle_types', 'Araç', 'public.vehicle_type', 't.vehicle_type'),
    't.origin_province_id = ' || private.arg_int(p, 'origin_province_id', 'Çıkış ili', 1, 81),
    't.destination_province_id = ' || private.arg_int(p, 'destination_province_id', 'Varış ili', 1, 81),
    private.cond_true(p, 'return_trip', 't.is_return_trip'),
    private.cond_true(p, 'has_permit', 't.has_permit')
  ], null);
  if cardinality(d) > 0 then
    from_sql := from_sql || ' join public.listing_transport t on t.listing_id = l.id';
    w := w || d;
  end if;

  where_sql := array_to_string(w, ' and ');
end
$$;

comment on function private.listing_filter_sql(jsonb, boolean) is
  'Arama gövdesini doğrulanmış FROM ve WHERE parçalarına çevirir (search_listings, map_listings ve kayıtlı arama bildirimleri ortak kullanır).';

-- ── Arama ──────────────────────────────────────────────────────────────────
create or replace function public.search_listings(p jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_size integer;
  v_page integer;
  v_sort text;
  v_q text;
  f record;
  v_fuzzy boolean := false;
  v_total integer;
  v_order text;
  v_point text;
  v_ids uuid[];
  v_items jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    p := '{}'::jsonb;
  end if;
  v_size := coalesce(private.arg_int(p, 'page_size', 'Sayfa boyutu', 1, 50), 24);
  v_page := least(coalesce(private.arg_int(p, 'page', 'Sayfa', 1, 100000), 1), 2400 / v_size);
  v_sort := coalesce(nullif(p ->> 'sort', ''), 'recommended');
  v_q := nullif(private.search_normalize(left(p ->> 'q', 200)), '');

  select * into f from private.listing_filter_sql(p, false);
  execute format('select count(*) from (select 1 from %s where %s limit 10001) t', f.from_sql, f.where_sql) into v_total;
  if v_total = 0 and v_q is not null then
    -- "simantal" → "simental": harf hatasına hoşgörülü ikinci deneme
    perform set_config('pg_trgm.word_similarity_threshold', '0.5', true);
    select * into f from private.listing_filter_sql(p, true);
    execute format('select count(*) from (select 1 from %s where %s limit 10001) t', f.from_sql, f.where_sql) into v_total;
    v_fuzzy := v_total > 0;
  end if;

  if private.arg_num(p, 'lat', 'Enlem', -90, 90) is not null and private.arg_num(p, 'lng', 'Boylam', -180, 180) is not null then
    v_point := format('extensions.st_setsrid(extensions.st_makepoint(%s, %s), 4326)::extensions.geography',
      private.arg_num(p, 'lng', 'Boylam', -180, 180), private.arg_num(p, 'lat', 'Enlem', -90, 90));
  end if;
  v_order := case
    when v_sort = 'price_asc' then 'l.price asc nulls last'
    when v_sort = 'price_desc' then 'l.price desc nulls last'
    when v_sort = 'most_viewed' then 'l.view_count desc'
    when v_sort = 'newest' then 'l.published_at desc'
    when v_sort = 'nearest' and v_point is not null then format('extensions.st_distance(l.geog, %s) asc', v_point)
    else concat_ws(', ', 'l.is_featured desc',
      -- kullanıcının ilindeki ilanlar önce
      '(l.province_id = ' || private.arg_int(p, 'prefer_province_id', 'İl', 1, 81) || ') desc',
      case when v_q is not null then format('extensions.word_similarity(%L, l.search_text) desc', v_q) end,
      'l.published_at desc')
  end;

  execute format('select array(select l.id from %s where %s order by %s, l.id limit %s offset %s)',
    f.from_sql, f.where_sql, v_order, v_size, (v_page - 1) * v_size) into v_ids;

  if v_point is null then
    v_items := private.listing_cards_json(v_ids);
  else
    execute format($q$
      select coalesce(jsonb_agg(private.listing_card_json(x.id)
               || jsonb_build_object('distance_km', round((extensions.st_distance(l.geog, %s) / 1000)::numeric, 1))
               order by x.ord), '[]'::jsonb)
      from unnest($1) with ordinality as x(id, ord) join public.listings l on l.id = x.id
    $q$, v_point) into v_items using v_ids;
  end if;

  return jsonb_build_object('items', v_items, 'total', least(v_total, 10000), 'total_capped', v_total > 10000,
    'page', v_page, 'page_size', v_size, 'fuzzy', v_fuzzy);
end
$$;

comment on function public.search_listings(jsonb) is
  'İlan arama. Gövde (hepsi isteğe bağlı): q, kind | kinds[], province_id, district_id, lat + lng (+ radius_km), min_price, max_price, featured, urgent, verified, with_photo, seller_id, organization_id, exclude_id, prefer_province_id; hayvan: animal_class, species, purposes[], breeds[], gender, min/max_age_months, min/max_weight_kg, min_milk_liters, vaccinated, health_report, pregnant; makine: categories[], brands[], min/max_year, min/max_hours, min/max_horsepower, condition, drive_type, rental_period, has_cabin, with_operator; yem: feed_groups[], feed_types[], min_protein, delivery_included, wholesale, organic, certified; iş: side, positions[], min_experience_years, min_salary, insurance, accommodation, family_housing, meals; veteriner: vet_listing_type, provider_type, services[], emergency, license_verified; nakliye: transport_type, vehicle_types[], origin_province_id, destination_province_id, return_trip, has_permit; sort: recommended | newest | price_asc | price_desc | most_viewed | nearest; page, page_size. Dönen: {items, total, total_capped, page, page_size, fuzzy}; fuzzy = true ise yazım hatası düzeltilerek bulundu.';

-- Harita: aynı süzgeçlerle en çok 300 hafif iğne.
create or replace function public.map_listings(p jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  f record;
  v jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    p := '{}'::jsonb;
  end if;
  select * into f from private.listing_filter_sql(p, false);
  execute format($q$
    select coalesce(jsonb_agg(jsonb_build_object(
        'id', t.id, 'public_no', t.public_no, 'slug', t.slug, 'kind', t.kind, 'status', t.status, 'title', t.title,
        'price', t.price, 'price_unit', t.price_unit,
        'place', private.place_json(t.province_id, t.district_id),
        'lat', round(t.lat::numeric, 2), 'lng', round(t.lng::numeric, 2),
        'cover_path', t.cover_path, 'is_featured', t.is_featured,
        'published_at', t.published_at, 'created_at', t.created_at)), '[]'::jsonb)
    from (select l.* from %s where %s order by l.is_featured desc, l.published_at desc limit 300) t
  $q$, f.from_sql, f.where_sql) into v;
  return v;
end
$$;

comment on function public.map_listings(jsonb) is
  'Harita görünümü: search_listings ile aynı süzgeçler; en çok 300 ilanın hafif özeti (konum ~1 km yuvarlanmıştır).';

-- ── İlan sayfası ───────────────────────────────────────────────────────────
-- p_ref: uuid, ilan numarası ya da slug (sondaki ilan numarası esas alınır).
create or replace function private.find_listing(p_ref text)
returns uuid
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select case
    when p_ref ~* '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$' then
      (select l.id from public.listings l where l.id = p_ref::uuid)
    else
      (select l.id from public.listings l where l.public_no = substring(p_ref from '(\d{5,12})$')::bigint)
  end
$$;

create or replace function public.get_listing(p_ref text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  l public.listings;
begin
  select * into l from public.listings where id = private.find_listing(p_ref);
  if l.id is null or l.deleted_at is not null
     or (l.status not in ('active', 'reserved', 'sold', 'expired')
         and l.owner_id is distinct from v_uid and not private.is_staff()) then
    perform private.raise_error('not_found', 'Bu ilan yayından kalkmış veya bağlantı hatalı olabilir.', 'PT404');
  end if;
  return private.listing_detail_json(l.id);
end
$$;

comment on function public.get_listing(text) is
  'İlan ayrıntısı. p_ref: slug, ilan numarası veya uuid. Satılmış / süresi dolmuş ilan status alanıyla döner; taslak, onay bekleyen ve reddedilen ilanı yalnızca sahibi ve personel görür.';

create or replace function public.get_listings(p_refs text[])
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.listing_card_json(l.id) order by r.ord), '[]'::jsonb)
  from unnest(p_refs[1:50]) with ordinality as r(ref, ord)
  join public.listings l on l.id = private.find_listing(r.ref)
  where l.deleted_at is null and l.status in ('active', 'reserved', 'sold')
$$;

comment on function public.get_listings(text[]) is
  'Verilen ilanların kartları, verilen sırayla (karşılaştırma ve ziyaretçi favorileri; en çok 50). Yayında olmayanlar atlanır.';

create or replace function public.similar_listings(p_id uuid, p_limit integer default 4)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  s public.listings;
  v_details jsonb;
  v_ids uuid[];
begin
  select * into s from public.listings where id = p_id and deleted_at is null;
  if not found then
    return '[]'::jsonb;
  end if;
  v_details := private.listing_details_json(s.id, s.kind);

  select array_agg(x.id order by x.score desc, x.published_at desc) into v_ids
  from (
    select c.id, c.published_at,
           (select coalesce(sum(k.weight), 0)
            from (values ('species', 4), ('breed_slug', 4), ('category', 5), ('brand_slug', 2), ('feed_type', 6),
                         ('side', 5), ('position', 3), ('listing_type', 3), ('transport_type', 4), ('vehicle_type', 2),
                         ('gender', 1)) as k(key, weight)
            where v_details ->> k.key is not null and v_details ->> k.key = c.details ->> k.key)
           + case when c.province_id = s.province_id then 3 else 0 end
           + case when c.price between s.price * 0.7 and s.price * 1.3 then 2 else 0 end as score
    from (
      select l.id, l.province_id, l.price, l.published_at, private.listing_details_json(l.id, l.kind) as details
      from public.listings l
      where l.status = 'active' and l.deleted_at is null and l.kind = s.kind and l.id <> s.id
      order by (l.province_id = s.province_id) desc, l.published_at desc
      limit 120
    ) c
    order by score desc, c.published_at desc
    limit least(greatest(coalesce(p_limit, 4), 1), 12)
  ) x;
  return private.listing_cards_json(coalesce(v_ids, '{}'));
end
$$;

comment on function public.similar_listings(uuid, integer) is
  'Benzer ilanlar: aynı tür içinde ırk / marka / ürün, il ve fiyat yakınlığına göre puanlanır.';

-- Yem ve ürünlerde kilogram başına fiyat: her ürün türünün en uygun ilanı.
create or replace function private.feed_price_per_kg(p_price numeric, p_unit public.price_unit, p_package_kg numeric)
returns numeric
language sql
immutable
as $$
  select round(case p_unit
    when 'per_kg' then p_price
    when 'per_ton' then p_price / 1000
    when 'per_bag' then p_price / nullif(p_package_kg, 0)
    when 'per_bale' then p_price / nullif(p_package_kg, 0)
  end, 2)
$$;

create or replace function public.feed_price_comparison(p_limit integer default 4)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  with priced as (
    select l.id, l.slug, l.title, l.price, l.price_unit, l.published_at,
           f.feed_type, f.unit, f.package_weight_kg, f.protein_pct, f.min_order_quantity,
           private.feed_price_per_kg(l.price, l.price_unit, f.package_weight_kg) as per_kg
    from public.listings l join public.listing_feed f on f.listing_id = l.id
    where l.status = 'active' and l.deleted_at is null and l.kind = 'feed' and l.price > 0
  ), best as (
    select distinct on (x.feed_type) x.*, count(*) over (partition by x.feed_type) as offers
    from priced x where x.per_kg is not null
    order by x.feed_type, x.per_kg, x.published_at desc
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'listing_id', t.id, 'slug', t.slug, 'title', t.title, 'feed_type', t.feed_type,
      'price', t.price, 'price_unit', t.price_unit, 'package_weight_kg', t.package_weight_kg,
      'protein_pct', t.protein_pct, 'min_order_quantity', t.min_order_quantity,
      'price_per_kg', t.per_kg, 'offer_count', t.offers) order by t.per_kg desc), '[]'::jsonb)
  from (select * from best order by offers desc, per_kg limit least(greatest(coalesce(p_limit, 4), 1), 12)) t
$$;

comment on function public.feed_price_comparison(integer) is
  'Kilogram başına fiyat karşılaştırması: her ürün türünün yayındaki en uygun ilanı. Fiyat birimi kilograma çevrilemeyen (ambalaj ağırlığı girilmemiş) ilanlar katılmaz.';

-- ── Süzgeç sayıları ────────────────────────────────────────────────────────
create table private.listing_facets (
  kind public.listing_kind not null,
  facet text not null,
  key text not null,
  count integer not null,
  primary key (kind, facet, key)
);
comment on table private.listing_facets is
  'Süzgeçlerin yanında gösterilen sayılar (tür × süzgeç × değer). refresh_listing_facets işi 10 dakikada bir baştan yazar.';

create or replace function private.refresh_listing_facets()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_rows integer;
begin
  delete from private.listing_facets;
  insert into private.listing_facets (kind, facet, key, count)
  with live as (
    select l.id, l.kind, l.province_id from public.listings l where l.status = 'active' and l.deleted_at is null
  )
  select x.kind, x.facet, x.key, count(*)::integer
  from (
    select kind, 'total' as facet, 'all' as key from live
    union all select kind, 'province', province_id::text from live
    union all select l.kind, 'breed', a.breed_slug from live l join public.listing_animals a on a.listing_id = l.id
    union all select l.kind, 'species', a.species::text from live l join public.listing_animals a on a.listing_id = l.id
    union all select l.kind, 'animal_class', a.animal_class::text from live l join public.listing_animals a on a.listing_id = l.id
    union all select l.kind, 'purpose', u::text from live l join public.listing_animals a on a.listing_id = l.id, unnest(a.purposes) u
    union all select l.kind, 'category', m.category::text from live l join public.listing_machinery m on m.listing_id = l.id
    union all select l.kind, 'brand', m.brand_slug from live l join public.listing_machinery m on m.listing_id = l.id
    union all select l.kind, 'feed_type', f.feed_type::text from live l join public.listing_feed f on f.listing_id = l.id
    union all select l.kind, 'side', j.side::text from live l join public.listing_jobs j on j.listing_id = l.id
    union all select l.kind, 'service', u::text from live l join public.listing_vet v on v.listing_id = l.id, unnest(v.services) u
    union all select l.kind, 'transport_type', t.transport_type::text from live l join public.listing_transport t on t.listing_id = l.id
  ) x
  where x.key is not null
  group by 1, 2, 3;
  get diagnostics v_rows = row_count;
  return jsonb_build_object('rows', v_rows);
end
$$;

create or replace function public.listing_facets(p_kind public.listing_kind)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  perform private.run_job_if_stale('refresh_listing_facets', interval '20 minutes');
  return coalesce((
    select jsonb_object_agg(t.facet, t.vals)
    from (select f.facet, jsonb_object_agg(f.key, f.count) as vals
          from private.listing_facets f where f.kind = p_kind group by f.facet) t
  ), '{}'::jsonb);
end
$$;

comment on function public.listing_facets(public.listing_kind) is
  'Süzgeç sayıları: {total: {all: n}, province: {"25": n}, breed: {"simental": n}, species, animal_class, purpose, category, brand, feed_type, side, service, transport_type}. En çok 10-20 dakikalık gecikmelidir.';

-- ── Görüntülenme ───────────────────────────────────────────────────────────
create table private.listing_views (
  day date not null default private.today(),
  listing_id uuid not null,
  viewer uuid not null,
  created_at timestamptz not null default now(),
  primary key (day, listing_id, viewer)
) partition by range (day);
comment on table private.listing_views is
  'Tekil görüntülenme: bir kişi bir ilanı günde bir kez sayar. viewer = kullanıcı kimliği ya da ziyaretçi özeti. Ham kayıt 2 ay saklanır; günlük toplamlar listing_daily_views tablosundadır.';
create index listing_views_created_idx on private.listing_views (created_at);
select private.register_partitioned_table('private.listing_views', private.setting_int('view_events_keep_months', 2));

create table private.listing_daily_views (
  listing_id uuid not null references public.listings (id) on delete cascade,
  day date not null,
  views integer not null default 0,
  primary key (listing_id, day)
);
comment on table private.listing_daily_views is 'İlanların günlük tekil görüntülenme toplamı (ilan sahibinin istatistikleri).';

create or replace function public.track_listing_view(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if not private.hit_rate_limit(coalesce(v_uid, private.visitor_key(false)), 'listing_view', 600, interval '1 hour') then
    return;
  end if;
  insert into private.listing_views (listing_id, viewer)
  select l.id, coalesce(v_uid, private.visitor_key())
  from public.listings l
  where l.id = p_id and l.status in ('active', 'reserved') and l.deleted_at is null
    and l.owner_id is distinct from v_uid
  on conflict do nothing;
end
$$;

comment on function public.track_listing_view(uuid) is
  'İlan sayfası açıldığında çağrılır. Aynı kişi günde bir kez sayılır, ilan sahibinin kendi ziyareti sayılmaz.';

create or replace function private.aggregate_listing_views()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_from timestamptz;
  v_to timestamptz := now() - interval '20 seconds'; -- süren işlemleri kaçırma
  v_listings integer;
begin
  select js.watermark into v_from from private.job_state js where js.job = 'aggregate_listing_views';
  v_from := coalesce(v_from, '2000-01-01');

  with agg as (
    select v.listing_id, v.day, count(*)::integer as n
    from private.listing_views v
    where v.created_at > v_from and v.created_at <= v_to
      and exists (select 1 from public.listings l where l.id = v.listing_id)
    group by v.listing_id, v.day
  ), daily as (
    insert into private.listing_daily_views as d (listing_id, day, views)
    select agg.listing_id, agg.day, agg.n from agg
    on conflict (listing_id, day) do update set views = d.views + excluded.views
  )
  update public.listings l set view_count = l.view_count + s.n
  from (select agg.listing_id, sum(agg.n)::integer as n from agg group by agg.listing_id) s
  where l.id = s.listing_id;
  get diagnostics v_listings = row_count;

  insert into private.job_state as js (job, watermark) values ('aggregate_listing_views', v_to)
  on conflict (job) do update set watermark = excluded.watermark;
  return jsonb_build_object('listings', v_listings);
end
$$;

comment on function private.aggregate_listing_views() is
  'Zamanlanmış iş: yeni görüntülenmeleri günlük toplamlara ve listings.view_count alanına ekler.';

-- Bir üyenin / kurumun ilanlarının belirli günler arasındaki görüntülenmesi.
create or replace function private.owner_views(p_owner_id uuid, p_organization_id uuid, p_from date, p_to date)
returns integer
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(sum(d.views), 0)::integer
  from private.listing_daily_views d
  join public.listings l on l.id = d.listing_id
  where d.day between p_from and p_to
    and (l.owner_id = p_owner_id or l.organization_id = p_organization_id)
$$;

-- Yüzde değişim (önceki dönem yoksa null: arayüz rozet göstermez).
create or replace function private.delta_pct(p_now numeric, p_before numeric)
returns numeric
language sql
immutable
as $$ select case when p_before > 0 then round((p_now - p_before) * 100 / p_before, 1) end $$;

-- ── Yetkiler ve zamanlama ──────────────────────────────────────────────────
select private.expose_rpc(array[
  'public.search_listings(jsonb)',
  'public.map_listings(jsonb)',
  'public.get_listing(text)',
  'public.get_listings(text[])',
  'public.similar_listings(uuid, integer)',
  'public.feed_price_comparison(integer)',
  'public.listing_facets(public.listing_kind)',
  'public.track_listing_view(uuid)'
], p_to_anon => true);

select private.schedule_job('th_listings_expire', '*/10 * * * *', $$select private.run_job('expire_listings')$$);
select private.schedule_job('th_search_views', '*/5 * * * *', $$select private.run_job('aggregate_listing_views')$$);
select private.schedule_job('th_search_facets', '*/10 * * * *', $$select private.run_job('refresh_listing_facets')$$);
