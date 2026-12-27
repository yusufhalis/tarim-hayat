-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 105 — İlan, arama ve yayın denetimi düzeltmeleri
--
--  • Bozuk ilan verisi (tekrarlı dev dizi, NaN) sayfaları herkes için çökertemez.
--  • Uzaklık araması da haritadaki gibi ~1 km'ye yuvarlanmış konumla yapılır; ilanın
--    tam yeri aramayla bulunamaz.
--  • Çok şikâyet alan ya da art arda reddedilen ilan kendiliğinden yayına girmez.
--  • Sıcak sorgular (vitrin, benzer ilanlar, fiyat sırası) dizinden okunur.
-- ════════════════════════════════════════════════════════════════════════════

-- ── Bozuk veri ─────────────────────────────────────────────────────────────
-- Sayfalar önce listings'i, sonra ayrıntı tablolarını okur; kilitler de baştan ve bu sırayla alınır
-- (yoksa açık sitede yükleme "deadlock detected" ile yarıda kalabilir).
do $$
begin
  lock table public.listings, public.listing_feed, public.listing_jobs, public.listing_machinery, public.listing_vet, public.listing_transport
    in access exclusive mode;
end
$$;

create function private.listing_feed_clean()
returns trigger
language plpgsql
set search_path = public, extensions, pg_temp
as $$
begin
  new.feed_groups := (select array_agg(distinct g order by g) from unnest(new.feed_groups) g);
  return new;
end
$$;
revoke execute on function private.listing_feed_clean() from public, anon, authenticated;
create trigger listing_feed_clean before insert or update of feed_groups on public.listing_feed
  for each row execute function private.listing_feed_clean();
update public.listing_feed set feed_groups = feed_groups;

-- NaN hiçbir sayıdan küçük değildir: üst sınır onu da reddeder.
-- Daha önce yazılmış bir NaN varsa kural eklenemez ve dosya yarıda kalır; önce boşaltılır.
update public.listing_jobs set salary_min = nullif(salary_min, 'NaN'), salary_max = nullif(salary_max, 'NaN') where 'NaN' in (salary_min, salary_max);
update public.listing_machinery set deposit_amount = null where deposit_amount = 'NaN';
update public.listing_vet set consultation_fee = null where consultation_fee = 'NaN';
update public.listing_transport set capacity_tons = nullif(capacity_tons, 'NaN'), price_per_km = nullif(price_per_km, 'NaN') where 'NaN' in (capacity_tons, price_per_km);
update public.listing_feed set package_weight_kg = nullif(package_weight_kg, 'NaN'), stock_quantity = nullif(stock_quantity, 'NaN'),
  min_order_quantity = nullif(min_order_quantity, 'NaN') where 'NaN' in (package_weight_kg, stock_quantity, min_order_quantity);
alter table public.listing_jobs add constraint listing_jobs_no_nan check (salary_min < 1e12 and salary_max < 1e12);
alter table public.listing_machinery add constraint listing_machinery_no_nan check (deposit_amount < 1e12);
alter table public.listing_vet add constraint listing_vet_no_nan check (consultation_fee < 1e12);
alter table public.listing_transport add constraint listing_transport_no_nan check (capacity_tons < 1e4 and price_per_km < 1e8);
alter table public.listing_feed add constraint listing_feed_no_nan check (package_weight_kg < 1e5 and stock_quantity < 1e10 and min_order_quantity < 1e10);

-- ── Konum gizliliği ────────────────────────────────────────────────────────
alter table public.listings alter column geog set expression as (
  extensions.st_setsrid(extensions.st_makepoint(round(lng::numeric, 2)::double precision, round(lat::numeric, 2)::double precision), 4326)::extensions.geography);
comment on column public.listings.geog is
  'Uzaklık aramalarının noktası; herkese gösterilen ~1 km''ye yuvarlanmış konumdan üretilir (tam konum yalnızca lat / lng''dedir).';

-- ── Yayın denetimi ─────────────────────────────────────────────────────────
insert into private.app_settings (key, value, description) values
  ('auto_publish_daily_limit', '20', 'Bir üyenin 24 saatte kendiliğinden yayına girebilecek ilan sayısı; sonrakiler elle onay bekler'),
  ('listing_publish_daily_limit', '200', 'Bir üyenin günde yayına gönderebileceği taslak sayısı')
on conflict (key) do nothing;

-- Silinen ilanda da ret gerekçesi durur; kural, otomatik onay eşiğini (20) tek başına aşar.
select private.patch_function('private.score_listing_risk(uuid)', $old$o.status = 'rejected'$old$, $new$o.reject_reason is not null$new$);
select private.patch_function('private.score_listing_risk(uuid)',
$old$    score := score + 20; reasons := reasons || 'Son 90 günde birden çok reddedilmiş ilan'::text;
  end if;$old$,
$new$    score := score + 25; reasons := reasons || 'Son 90 günde birden çok reddedilmiş ilan'::text;
  end if;
  -- Yalnızca yayına girmeyi bekleyen ilana bakılır (yayındaki ilanını düzenleyen satıcı kuyruğa
  -- düşmez); işletme / meslek belgesi onaylı üye muaftır.
  if l.status = 'pending' and not p.professional_verified
     and (select count(*) from public.listings o where o.owner_id = l.owner_id and o.id <> l.id
            and o.published_at > now() - interval '24 hours') >= private.setting_int('auto_publish_daily_limit', 20) then
    score := score + 25; reasons := reasons || 'Bir günde çok sayıda ilan yayınladı'::text;
  end if;$new$);
-- Ayrıntılardaki serbest metinlere de (ırk, marka, model, donanım notu, klinik adı) bakılır. Küpe
-- numarası bakılmaz: 12 hanesi telefon numarasına benzer.
select private.patch_function('private.score_listing_risk(uuid)',
$old$  v_text := private.tr_normalize(l.title || ' ' || l.description);$old$,
$new$  v_text := private.tr_normalize(concat_ws(' | ', l.title || ' ' || l.description, (
    select string_agg(x.value, ' | ') from jsonb_each_text(private.listing_details_json(l.id, l.kind)) x
    where x.key in ('breed', 'brand', 'model', 'capacity_label', 'equipment_note', 'clinic_name'))));
  if private.reserved_name((select v.clinic_name from public.listing_vet v where v.listing_id = l.id)) then
    score := score + 25; reasons := reasons || 'Klinik adı ekip adına benziyor'::text;
  end if;$new$);
select private.patch_function('public.update_listing(uuid, jsonb)',
$old$array['title', 'description', 'price', 'photos']$old$, $new$array['title', 'description', 'price', 'photos', 'details']$new$);
-- Aynı ilan için şikâyeti daha önce yersiz bulunan üye, ilanı kendiliğinden düşüren sayıya
-- yeniden katılmaz (yeni şikâyeti ekibin listesine yine girer).
create function private.report_weight(p_listing_id text)
returns integer
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select count(*)::integer from public.reports r
  where r.target_type = 'listing' and r.target_id = p_listing_id and r.status = 'open'
    and not exists (select 1 from public.reports x where x.reporter_id = r.reporter_id
                    and x.target_type = 'listing' and x.target_id = p_listing_id and x.status = 'dismissed')
$$;
revoke execute on function private.report_weight(text) from public, anon, authenticated;
comment on function private.report_weight(text) is 'İlanı kendiliğinden incelemeye düşüren açık şikâyet sayısı.';
-- Şikâyetle askıya alınan ilan, sahibi düzenleyince ya da kaldırıp yayınlayınca kendiliğinden yayına giremez.
select private.patch_function('private.moderate_listing(uuid)', $old$  r record;$old$, $new$  v_held boolean;
  r record;$new$);
select private.patch_function('private.moderate_listing(uuid)',
$old$  perform set_config('th.system_action', 'on', true);$old$,
$new$  v_held := private.report_weight(p_listing_id::text) >= private.setting_int('report_auto_hold_count', 5)
    or (v_status = 'pending' and exists (select 1 from public.listings x where x.id = p_listing_id and 'Çok sayıda şikâyet' = any (x.risk_reasons)));
  if v_held then
    r.reasons := r.reasons || 'Çok sayıda şikâyet'::text;
  end if;
  perform set_config('th.system_action', 'on', true);$new$);
select private.patch_function('private.moderate_listing(uuid)', $old$and reject_reason is null$old$, $new$and reject_reason is null and not v_held$new$);
-- "Ayrıldı" görünen ilan da sitede açıktır: çok şikâyet alınca o da incelemeye düşer.
select private.patch_function('public.submit_report(jsonb)',
$old$where l.id = v_target::uuid and l.status = 'active';$old$,
$new$where l.id = v_target::uuid and l.status in ('active', 'reserved');$new$);
select private.patch_function('public.submit_report(jsonb)',
$old$    select count(*) into v_open from public.reports r
    where r.target_type = 'listing' and r.target_id = v_target and r.status = 'open';$old$,
$new$    v_open := private.report_weight(v_target);$new$);

select private.patch_function('public.set_listing_status(uuid, public.listing_status, text)',
$old$  if p_status = 'rejected' and nullif(btrim(p_reason), '') is null then$old$,
$new$  if p_status in ('pending', 'active') and exists (select 1 from public.profiles x where x.id = v_old.owner_id and x.is_suspended) then
    perform private.raise_error('account_suspended', 'Bu ilanın sahibi askıda; ilan yayınlanamaz.', '42501');
  end if;
  if not v_staff and p_status = 'pending' then -- taslaktan, arşivden, retten: hepsi aynı sınıra bağlı
    perform private.enforce_rate_limit('listing_publish', 'listing_publish_daily_limit', 200, interval '1 day');
  end if;
  if p_status = 'rejected' and nullif(btrim(p_reason), '') is null then$new$);
-- Ekip ilanı inceleyip yayına alınca açık şikâyetler "yersiz" sayılıp kapanır.
select private.patch_function('public.set_listing_status(uuid, public.listing_status, text)',
$old$    from private.score_listing_risk(p_id) r where l.id = p_id;$old$,
$new$    from private.score_listing_risk(p_id) r where l.id = p_id;
    update public.reports set status = 'dismissed', handled_by = v_uid, handled_at = now(), resolution_note = 'İlan incelendi ve yayına alındı.'
    where target_type = 'listing' and target_id = p_id::text and status = 'open' and v_old.owner_id <> v_uid;$new$);
-- Ekip, satılmış ya da süresi dolmuş ilanı da kaldırabilir.
select private.patch_function('private.listing_transition_allowed(public.listing_status, public.listing_status, text)',
$old$('active', 'rejected'), ('active', 'expired'), ('active', 'pending'),$old$,
$new$('active', 'rejected'), ('active', 'expired'), ('active', 'pending'),
        ('sold', 'rejected'), ('expired', 'rejected'),$new$);

-- ── Ekipçe düzenleme ───────────────────────────────────────────────────────
-- Kurum editörü, düzenleyebildiği ilanı yayında değilken de görür.
select private.patch_function('public.get_listing(text)', $old$and not private.is_staff())$old$,
$new$and not private.is_staff()
         and coalesce(private.org_role(l.organization_id) not in ('owner', 'admin', 'editor'), true))$new$);
-- İlanda zaten duran fotoğraf (başka bir ekip üyesi yüklemiş olabilir) korunur.
select private.patch_function('private.save_listing_photos(uuid, jsonb, uuid)',
$old$  v_max integer := private.setting_int('listing_max_photos', 12);$old$,
$new$  v_max integer := private.setting_int('listing_max_photos', 12);
  v_old text[] := array(select ph.path from public.listing_photos ph where ph.listing_id = p_listing_id);$new$);
select private.patch_function('private.save_listing_photos(uuid, jsonb, uuid)',
$old$         private.check_own_path(e.value ->> 'path',
           case when split_part(e.value ->> 'path', '/', 1) = auth.uid()::text then auth.uid() else p_owner_id end),$old$,
$new$         case when e.value ->> 'path' = any (v_old) then e.value ->> 'path' else private.check_own_path(e.value ->> 'path',
           case when split_part(e.value ->> 'path', '/', 1) = auth.uid()::text then auth.uid() else p_owner_id end) end,$new$);

-- ── Arama ──────────────────────────────────────────────────────────────────
-- "İlan No: 10024" (sayfada yazdığı gibi) aranabilir.
select private.patch_function('private.listing_filter_sql(jsonb, boolean)',
$old$(regexp_match(p ->> 'q', '^\s*(?:ilan\s*no\s*:?\s*|#)?(\d{5,12})\s*$', 'i'))[1]$old$,
$new$(regexp_match(private.search_normalize(left(p ->> 'q', 200)), '^(?:ilan )?(?:no )?(\d{5,12})$'))[1]$new$);
-- Çalışma saati yazılmayan sıfır makine 0 saat sayılır. En az maaş aylık ücretle karşılaştırılır
-- (günlük ve sezonluk tutar aylıkla kıyaslanmaz). Saatlik ve dekar başı kiralıklar "günlük" diye
-- kaydedilir; "Günlük" süzgecinde çıkmaz.
select private.patch_function('private.listing_filter_sql(jsonb, boolean)',
$old$0, 1000000, 'm.working_hours')$old$,
$new$0, 1000000, 'case when m.condition = ''brand_new'' then coalesce(m.working_hours, 0) else m.working_hours end')$new$);
select private.patch_function('private.listing_filter_sql(jsonb, boolean)',
$old$'coalesce(j.salary_max, j.salary_min)')$old$,
$new$'case when j.salary_period = ''monthly'' then coalesce(j.salary_max, j.salary_min) end')$new$);
select private.patch_function('private.listing_filter_sql(jsonb, boolean)',
$old$'public.rental_period', 'm.rental_period')$old$,
$new$'public.rental_period', '(case when l.price_unit not in (''per_hour'', ''per_decare'') then m.rental_period end)')$new$);
-- Yemde fiyat sırası kilogram fiyatına göredir; fiyatı 0 yazılan ilan "Fiyat sorunuz" gibi sona gider.
select private.patch_function('public.search_listings(jsonb)', $old$  v_point text;$old$,
$new$  v_point text;
  v_price text := case when private.jsonb_text_array(coalesce(p -> 'kinds', p -> 'kind')) = '{feed}'
    then 'private.feed_price_per_kg(nullif(l.price, 0), l.price_unit, (select x.package_weight_kg from public.listing_feed x where x.listing_id = l.id))'
    else 'nullif(l.price, 0)' end;$new$);
select private.patch_function('public.search_listings(jsonb)', $old$then 'l.price asc nulls last'$old$, $new$then v_price || ' asc nulls last'$new$);
select private.patch_function('public.search_listings(jsonb)', $old$then 'l.price desc nulls last'$old$, $new$then v_price || ' desc nulls last'$new$);
drop index public.listings_active_kind_price_idx;
create index listings_active_kind_price_idx on public.listings (kind, (nullif(price, 0)), id) where status = 'active' and deleted_at is null;
create index listings_active_kind_price_desc_idx on public.listings (kind, (nullif(price, 0)) desc nulls last, id) where status = 'active' and deleted_at is null;

-- Harita: yazım hatasında listeyle aynı ikinci deneme; iş ilanında maaş.
create or replace function public.map_listings(p jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  f record;
  v_none boolean;
  v jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    p := '{}'::jsonb;
  end if;
  select * into f from private.listing_filter_sql(p, false);
  if nullif(private.search_normalize(left(p ->> 'q', 200)), '') is not null then
    execute format('select not exists (select 1 from %s where %s)', f.from_sql, f.where_sql) into v_none;
    if v_none then -- listedeki gibi yazım hatasına hoşgörülü ikinci deneme
      perform set_config('pg_trgm.word_similarity_threshold', '0.5', true);
      select * into f from private.listing_filter_sql(p, true);
    end if;
  end if;
  execute format($q$
    select coalesce(jsonb_agg(jsonb_build_object(
        'id', t.id, 'public_no', t.public_no, 'slug', t.slug, 'kind', t.kind, 'status', t.status, 'title', t.title,
        'price', t.price, 'price_unit', t.price_unit,
        'details', (select jsonb_build_object('salary_min', j.salary_min, 'salary_max', j.salary_max, 'salary_period', j.salary_period)
                    from public.listing_jobs j where j.listing_id = t.id),
        'place', private.place_json(t.province_id, t.district_id),
        'lat', round(t.lat::numeric, 2), 'lng', round(t.lng::numeric, 2),
        'cover_path', t.cover_path, 'is_featured', t.is_featured,
        'published_at', t.published_at, 'created_at', t.created_at)), '[]'::jsonb)
    from (select l.* from %s where %s order by l.is_featured desc, l.published_at desc limit 300) t
  $q$, f.from_sql, f.where_sql) into v;
  return v;
end
$$;

-- ── Vitrin ve benzer ilanlar ───────────────────────────────────────────────
-- Her türden en yeni 60 ilan dizinden okunur; yayındaki bütün ilanlar taranmaz.
create or replace function public.home_feed(p_limit integer default 8)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  with recent as (
    select x.*, row_number() over (partition by x.kind order by (x.cover_path is not null) desc, x.published_at desc) as rn
    from unnest(enum_range(null::public.listing_kind)) as k(kind)
    cross join lateral (
      select l.id, l.kind, l.is_featured, l.published_at, l.cover_path from public.listings l
      where l.status = 'active' and l.deleted_at is null and l.kind = k.kind and l.published_at > now() - interval '90 days'
      order by l.is_featured desc, l.published_at desc limit 60) x
  )
  select jsonb_build_object('featured', coalesce(jsonb_agg(private.listing_card_json(x.id) order by x.ord), '[]'::jsonb))
  from (select r.id, row_number() over (order by r.is_featured desc, r.rn, r.published_at desc) as ord
        from recent r order by ord limit least(greatest(coalesce(p_limit, 8), 1), 24)) x
$$;

-- Aynı ilden ve türün en yenilerinden 60'ar aday, ikisi de dizinden.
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
      where l.id in (
        (select a.id from public.listings a
         where a.status = 'active' and a.deleted_at is null and a.kind = s.kind and a.id <> s.id and a.province_id = s.province_id
         order by a.published_at desc limit 60)
        union
        (select b.id from public.listings b
         where b.status = 'active' and b.deleted_at is null and b.kind = s.kind and b.id <> s.id
         order by b.published_at desc limit 60))
    ) c
    order by score desc, c.published_at desc
    limit least(greatest(coalesce(p_limit, 4), 1), 12)
  ) x;
  return private.listing_cards_json(coalesce(v_ids, '{}'));
end
$$;

-- ── Fiyat düşüşü bildirimi ─────────────────────────────────────────────────
-- Birim değişikliği (85.000 TL → 350 TL/kg) düşüş değildir; aynı ilan için günde tek bildirim gider.
select private.patch_function('private.queue_price_drop()', $old$new.price < old.price then$old$, $new$new.price < old.price and new.price_unit = old.price_unit then$new$);

create or replace function private.notify_price_drops()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  d record;
  f record;
  v_sent integer := 0;
begin
  for d in
    delete from private.price_drops q
    where q.id in (select x.id from private.price_drops x order by x.id limit 200 for update skip locked)
    returning q.listing_id, q.old_price, q.new_price
  loop
    for f in
      -- "Eski fiyat", üyenin favoriye eklerken gördüğünden yüksek olamaz: önce yükseltip sonra
      -- indiren sahte indirim gösteremez. Yeni fiyat, ilanın şu anki fiyatıdır.
      select fv.user_id, l.title, l.slug, l.price, least(d.old_price, coalesce(nullif(fv.price_at, 0), d.old_price)) as old_price
      from public.favorites fv join public.listings l on l.id = fv.listing_id
      where fv.listing_id = d.listing_id and l.status = 'active' and fv.user_id <> l.owner_id
        and l.price > 0 and l.price < least(d.old_price, coalesce(nullif(fv.price_at, 0), d.old_price))
      limit 5000
    loop
      if private.notify(f.user_id, 'price_drops', 'listing.price_drop', 'Favori ilanının fiyatı düştü',
           format('%s: %s → %s', f.title, private.fmt_tl(f.old_price), private.fmt_tl(f.price)),
           jsonb_build_object('route', '/ilan/' || f.slug, 'listing_id', d.listing_id), null,
           format('price_drop:%s:%s', d.listing_id, private.today())) is not null then
        v_sent := v_sent + 1;
      end if;
    end loop;
  end loop;
  return jsonb_build_object('sent', v_sent);
end
$$;

-- ── Arama yolu ─────────────────────────────────────────────────────────────
-- Tek satırlık SQL işlevleri dışında (sorguya gömülüp hızlı çalışsınlar) her işlevin arama yolu sabittir.
do $$
declare
  f regprocedure;
begin
  for f in
    select p.oid::regprocedure from pg_catalog.pg_proc p
    join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    join pg_catalog.pg_language l on l.oid = p.prolang
    where n.nspname in ('public', 'private') and l.lanname = 'plpgsql' and p.prokind = 'f'
      and p.proowner = (select r.oid from pg_catalog.pg_roles r where r.rolname = current_user)
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')
      and not exists (select 1 from pg_catalog.pg_depend d where d.objid = p.oid and d.deptype = 'e')
  loop
    execute format('alter function %s set search_path = public, extensions, pg_temp', f);
  end loop;
end
$$;
