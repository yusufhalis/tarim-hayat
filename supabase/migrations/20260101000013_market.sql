-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 13 — Piyasa endeksi
--
--  Fiyatların iki gerçek kaynağı vardır; ikisi de kaynağıyla birlikte gösterilir:
--    1) Personelin girdiği fiyat (ör. borsa / kurum bülteni) — source alanı zorunludur
--    2) TarımHayat ilan ortalaması: her gece yayındaki ilanların ortanca fiyatı
--       (en az market_min_samples ilan varsa). Aynı gün personel girişi önceliklidir.
--  Kayıt yoksa sayfa "veri bekleniyor" der; örnek fiyat yazılmaz.
-- ════════════════════════════════════════════════════════════════════════════

create type public.price_origin as enum ('staff', 'listings');

create table public.market_products (
  id smallint primary key,
  slug text not null unique,
  name text not null check (char_length(name) between 2 and 60),
  unit text not null check (char_length(unit) between 1 and 20),
  listing_metric text check (listing_metric in ('barley_ton', 'corn_ton', 'alfalfa_bale', 'dairy_feed_bag', 'live_cattle_kg')),
  sort_order smallint not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.market_products is 'Piyasa endeksinde izlenen ürünler. listing_metric doluysa fiyat ilanlardan da türetilir.';
select private.setup_content_table('public.market_products');

create table public.market_prices (
  product_id smallint not null references public.market_products (id) on delete cascade,
  day date not null,
  price numeric(14, 2) not null check (price > 0),
  origin public.price_origin not null default 'staff',
  source text not null check (char_length(source) between 2 and 120),
  sample_count integer,
  entered_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (product_id, day)
);
comment on table public.market_prices is 'Günlük ürün fiyatı ve kaynağı.';
create index market_prices_entered_by_idx on public.market_prices (entered_by) where entered_by is not null;

create table public.regional_prices (
  region public.region not null,
  day date not null,
  beef numeric(10, 2) check (beef > 0),
  lamb numeric(10, 2) check (lamb > 0),
  source text not null check (char_length(source) between 2 and 120),
  entered_by uuid references auth.users (id) on delete set null,
  primary key (region, day)
);
comment on table public.regional_prices is 'Bölgelere göre dana / kuzu karkas fiyatı (TL/kg; personel girer).';
create index regional_prices_entered_by_idx on public.regional_prices (entered_by) where entered_by is not null;
select private.lock_tables('public.market_prices', 'public.regional_prices');

create table public.market_bulletins (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 120),
  body text not null check (char_length(body) between 10 and 1000),
  tone text not null default 'brand' check (tone in ('brand', 'gold', 'sky', 'success', 'warning', 'danger')),
  published_on date not null default ((now() at time zone 'Europe/Istanbul')::date),
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.market_bulletins is 'Haftalık bülten notları (PERSONEL düzenler).';
create index market_bulletins_idx on public.market_bulletins (published_on desc) where is_published;
select private.setup_content_table('public.market_bulletins');

-- Ürünün belirli bir günde geçerli fiyatı (en çok p_max_age gün eski)
create or replace function private.market_price_at(p_product smallint, p_day date, p_max_age integer)
returns numeric
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select m.price from public.market_prices m
  where m.product_id = p_product and m.day <= p_day and m.day > p_day - p_max_age order by m.day desc limit 1
$$;

-- Tek çağrıda bütün sayfa. Seri: son 12 ayın ay sonu değerleri (kaydı olmayan ay null).
create or replace function public.market_overview()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'products', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'slug', p.slug, 'name', p.name, 'unit', p.unit, 'price', l.price, 'day', l.day, 'source', l.source, 'origin', l.origin,
        'change_pct', private.delta_pct(l.price, private.market_price_at(p.id, l.day - 28, 60)),
        'series', (select jsonb_agg(jsonb_build_object('month', to_char(m.d, 'YYYY-MM'), 'price', (
                      select x.price from public.market_prices x
                      where x.product_id = p.id and x.day >= m.d::date and x.day < (m.d + interval '1 month')::date
                      order by x.day desc limit 1)) order by m.d)
                   from generate_series(date_trunc('month', private.today()) - interval '11 months', date_trunc('month', private.today()), interval '1 month') m(d)))
        order by p.sort_order, p.id), '[]'::jsonb)
      from public.market_products p
      left join lateral (select x.price, x.day, x.source, x.origin from public.market_prices x
                         where x.product_id = p.id and x.day > private.today() - 90 order by x.day desc limit 1) l on true
      where p.is_published),
    'regions', (
      select coalesce(jsonb_agg(jsonb_build_object('region', r.region, 'beef', r.beef, 'lamb', r.lamb, 'day', r.day, 'source', r.source) order by r.region), '[]'::jsonb)
      from (select distinct on (x.region) x.* from public.regional_prices x where x.day > private.today() - 90 order by x.region, x.day desc) r),
    'bulletins', (
      select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'title', b.title, 'body', b.body, 'tone', b.tone, 'published_on', b.published_on) order by b.published_on desc, b.created_at desc), '[]'::jsonb)
      from (select * from public.market_bulletins x where x.is_published and x.published_on between private.today() - 45 and private.today()
            order by x.published_on desc, x.created_at desc limit 6) b))
$$;

-- PERSONEL: {source, day?, prices: [{slug, price}], regions: [{region, beef?, lamb?}]}
create or replace function public.save_market_prices(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_staff();
  v_source text := private.arg_text(p, 'source', 'Kaynak', 120, true, 2);
  v_day date := coalesce(private.arg_date(p, 'day', 'Tarih'), private.today());
  r jsonb;
  v_product smallint;
begin
  if v_day > private.today() then
    perform private.raise_error('invalid_day', 'İleri tarihli fiyat girilemez.');
  end if;
  for r in select x from jsonb_array_elements(coalesce(nullif(p -> 'prices', 'null'), '[]')) x loop
    select mp.id into v_product from public.market_products mp where mp.slug = r ->> 'slug';
    if not found then
      perform private.raise_error('invalid_product', format('Ürün bulunamadı: %s', r ->> 'slug'));
    end if;
    insert into public.market_prices (product_id, day, price, origin, source, entered_by)
    values (v_product, v_day, private.arg_num(r, 'price', 'Fiyat', 0.01, 99999999, true), 'staff', v_source, v_uid)
    on conflict (product_id, day) do update
      set price = excluded.price, origin = 'staff', source = excluded.source, sample_count = null, entered_by = excluded.entered_by, updated_at = now();
  end loop;
  for r in select x from jsonb_array_elements(coalesce(nullif(p -> 'regions', 'null'), '[]')) x loop
    insert into public.regional_prices (region, day, beef, lamb, source, entered_by)
    values ((r ->> 'region')::public.region, v_day, private.arg_num(r, 'beef', 'Dana', 0.01, 99999), private.arg_num(r, 'lamb', 'Kuzu', 0.01, 99999), v_source, v_uid)
    on conflict (region, day) do update
      set beef = coalesce(excluded.beef, regional_prices.beef), lamb = coalesce(excluded.lamb, regional_prices.lamb),
          source = excluded.source, entered_by = excluded.entered_by;
  end loop;
  perform private.audit('market_prices_saved', 'market_prices', v_day::text, p);
  return public.market_overview();
exception when invalid_text_representation or not_null_violation then
  perform private.raise_error('invalid_region', 'Bölge adı geçersiz.');
end
$$;

comment on function public.market_overview() is
  'Piyasa sayfası: {products [{slug, name, unit, price, day, source, origin, change_pct (4 haftalık), series (12 ay)}], regions, bulletins}. Verisi olmayan üründe price null.';
comment on function public.save_market_prices(jsonb) is 'PERSONEL: günün fiyatlarını kaynağıyla yazar.';

-- ── Gece işi: yayındaki ilanların ortanca fiyatı ───────────────────────────
create or replace function private.record_listing_prices()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_min integer := private.setting_int('market_min_samples', 5);
  v_count integer;
begin
  with samples as (
    select case f.feed_type when 'barley' then 'barley_ton' else 'corn_ton' end as metric,
           private.feed_price_per_kg(l.price, l.price_unit, f.package_weight_kg) * 1000 as price, l.owner_id
    from public.listing_feed f join public.listings l on l.id = f.listing_id
    where l.status = 'active' and l.deleted_at is null and f.feed_type in ('barley', 'corn')
    union all
    select 'alfalfa_bale', l.price, l.owner_id from public.listing_feed f join public.listings l on l.id = f.listing_id
    where l.status = 'active' and l.deleted_at is null and f.feed_type = 'alfalfa' and l.price_unit = 'per_bale'
    union all
    select 'dairy_feed_bag', l.price, l.owner_id from public.listing_feed f join public.listings l on l.id = f.listing_id
    where l.status = 'active' and l.deleted_at is null and f.feed_type = 'dairy_feed' and l.price_unit = 'per_bag'
    union all
    select 'live_cattle_kg', case l.price_unit when 'per_kg' then l.price else l.price / a.weight_kg end, l.owner_id
    from public.listing_animals a join public.listings l on l.id = a.listing_id
    where l.status = 'active' and l.deleted_at is null and a.species = 'cattle'
      and (l.price_unit = 'per_kg' or (l.price_unit = 'per_head' and a.weight_kg > 100))
  ), medians as (
    -- Bir üyenin çok sayıda ilanı sonucu tek başına belirlemesin: en az 3 farklı satıcı
    select s.metric, round(percentile_cont(0.5) within group (order by s.price)::numeric, 2) as price, count(*)::integer as n
    from samples s where s.price > 0 group by s.metric having count(*) >= v_min and count(distinct s.owner_id) >= least(3, v_min)
  )
  insert into public.market_prices (product_id, day, price, origin, source, sample_count)
  select p.id, private.today(), m.price, 'listings', format('TarımHayat ilanları, orta fiyat (%s ilan)', m.n), m.n
  from medians m join public.market_products p on p.listing_metric = m.metric
  on conflict (product_id, day) do update
    set price = excluded.price, source = excluded.source, sample_count = excluded.sample_count, updated_at = now()
    where market_prices.origin = 'listings';
  get diagnostics v_count = row_count;
  return jsonb_build_object('recorded', v_count);
end
$$;

insert into private.app_settings (key, value, description) values
  ('market_min_samples', '5', 'İlanlardan ortalama fiyat üretmek için gereken en az ilan sayısı')
on conflict (key) do nothing;

select private.expose_rpc(array['public.market_overview()'], p_to_anon => true);
select private.expose_rpc(array['public.save_market_prices(jsonb)']);
-- Her gece 02.30 (Türkiye)
select private.schedule_job('th_market_listing_prices', '30 23 * * *', $$select private.run_job('record_listing_prices')$$);
