-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 100 — Nakliye araması ve ulaşılamayan acil çağrı
--
--  • Güzergâhını boş bırakan nakliyeci "her yerden, her yere" taşır; il seçilen
--    aramada da görünür.
--  • Menzilde 7/24 hekim yoksa çağrı kimseye gitmez. Böyle bir çağrı açık
--    kalmaz (kişi yeni bir çağrı açabilsin), yalnızca en yakın hekimler döner.
-- ════════════════════════════════════════════════════════════════════════════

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
    'coalesce(t.origin_province_id, 0) in (0, ' || private.arg_int(p, 'origin_province_id', 'Çıkış ili', 1, 81) || ')',
    'coalesce(t.destination_province_id, 0) in (0, ' || private.arg_int(p, 'destination_province_id', 'Varış ili', 1, 81) || ')',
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

create or replace function public.call_emergency_vet(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_province integer := private.arg_int(p, 'province_id', 'İl', 1, 81);
  v_district integer := private.arg_int(p, 'district_id', 'İlçe', 1, 999999);
  v_lat double precision := private.arg_num(p, 'lat', 'Enlem', 34, 44);
  v_lng double precision := private.arg_num(p, 'lng', 'Boylam', 24, 47);
  v_phone text := private.arg_text(p, 'phone', 'Telefon', 20);
  v_place jsonb;
  e public.vet_emergencies;
  c record;
begin
  if v_client is not null then
    select * into e from public.vet_emergencies x where x.requester_id = v_uid and x.client_id = v_client;
    if found then
      return private.emergency_json(e);
    end if;
  end if;
  if exists (select 1 from public.vet_emergencies x where x.requester_id = v_uid and x.status = 'open') then
    perform private.raise_error('already_exists', 'Zaten açık bir acil çağrın var. Önce onu kapatmalısın.');
  end if;
  perform private.enforce_rate_limit('emergency', 'emergency_daily_limit', 5, interval '1 day');

  if v_province is null and v_lat is not null and v_lng is not null then
    v_place := public.nearest_place(v_lat, v_lng);
    v_province := (v_place ->> 'province_id')::integer;
    v_district := (v_place ->> 'district_id')::integer;
  elsif v_province is null then
    select pr.province_id, pr.district_id into v_province, v_district from public.profiles pr where pr.id = v_uid;
  end if;
  if v_province is null then
    perform private.raise_error('missing_field', 'Hekimlerin seni bulabilmesi için konum seçmelisin.');
  end if;
  perform private.check_place(v_province, v_district);
  if v_lat is null or v_lng is null then
    select pp.lat, pp.lng into v_lat, v_lng from private.place_point(v_province, v_district) pp;
  end if;
  v_phone := coalesce(private.normalize_phone(v_phone), (select a.phone from public.profile_private a where a.user_id = v_uid));
  if v_phone is null then
    perform private.raise_error('missing_field', 'Hekimin seni arayabilmesi için telefon numarası gereklidir.');
  end if;

  insert into public.vet_emergencies (requester_id, description, phone, province_id, district_id, lat, lng, client_id)
  values (v_uid, private.arg_text(p, 'description', 'Durum açıklaması', 1000, true, 5), v_phone, v_province, v_district, v_lat, v_lng, v_client)
  returning * into e;
  insert into public.vet_emergency_calls (emergency_id, vet_id, listing_id, distance_km)
  select e.id, x.vet_id, x.listing_id, x.distance_km
  from private.emergency_vets(v_lat, v_lng, true, private.setting_int('emergency_max_vets', 15), v_uid) x
  where not private.is_blocked_between(v_uid, x.vet_id);
  for c in select * from public.vet_emergency_calls k where k.emergency_id = e.id loop
    perform private.notify(c.vet_id, 'appointments', 'emergency.new',
      format('Acil çağrı • %s km', trim_scale(c.distance_km)), e.description,
      jsonb_build_object('route', '/veteriner-hizmetleri?acil=' || e.id, 'emergency_id', e.id), v_uid, 'emergency:' || e.id);
  end loop;
  if exists (select 1 from public.vet_emergency_calls k where k.emergency_id = e.id) then
    return private.emergency_json(e);
  end if;
  update public.vet_emergencies set status = 'cancelled', closed_at = now() where id = e.id returning * into e;
  return private.emergency_json(e) || jsonb_build_object('nearest', (
    select coalesce(jsonb_agg(private.listing_card_json(x.listing_id) || jsonb_build_object('distance_km', x.distance_km) order by x.distance_km), '[]'::jsonb)
    from private.emergency_vets(v_lat, v_lng, false, 5, v_uid) x));
end
$$;
