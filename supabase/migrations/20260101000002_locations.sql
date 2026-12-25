-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 02 — Konum: iller, ilçeler
--
--  lat / lng (double precision) asıl kaynaktır; geog sütunu bunlardan üretilir
--  ve GiST dizini ile "yakınımdaki" sorgularına hizmet eder.
--  Veriler supabase/seed/02_locations.sql ile yüklenir (81 il, 973 ilçe).
-- ════════════════════════════════════════════════════════════════════════════

create type public.region as enum (
  'marmara', 'ege', 'akdeniz', 'ic_anadolu', 'karadeniz', 'dogu_anadolu', 'guneydogu_anadolu'
);
comment on type public.region is 'Coğrafi bölge.';

-- ── İller ──────────────────────────────────────────────────────────────────
create table public.provinces (
  id smallint primary key check (id between 1 and 81),
  name text not null,
  slug text not null unique,
  region public.region not null,
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  population integer,
  name_normalized text generated always as (private.tr_normalize(name)) stored,
  geog extensions.geography(Point, 4326) generated always as (
    extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography
  ) stored
);

comment on table public.provinces is 'Türkiye''nin 81 ili. id = plaka kodu.';
comment on column public.provinces.id is 'Plaka kodu (1..81).';
comment on column public.provinces.slug is 'URL parçası: "erzurum".';
comment on column public.provinces.lat is 'İl merkezinin enlemi (WGS84).';
comment on column public.provinces.lng is 'İl merkezinin boylamı (WGS84).';
comment on column public.provinces.name_normalized is 'tr_normalize(name): önek araması ve karşılaştırma için.';
comment on column public.provinces.geog is 'lat/lng değerinden üretilen coğrafi nokta (GiST dizinli).';

create index provinces_geog_idx on public.provinces using gist (geog);
create index provinces_name_prefix_idx on public.provinces (name_normalized text_pattern_ops);
create index provinces_region_idx on public.provinces (region);

-- ── İlçeler ────────────────────────────────────────────────────────────────
create table public.districts (
  id integer primary key,
  province_id smallint not null references public.provinces (id) on delete cascade,
  name text not null,
  slug text not null,
  lat double precision check (lat between -90 and 90),
  lng double precision check (lng between -180 and 180),
  population integer,
  name_normalized text generated always as (private.tr_normalize(name)) stored,
  geog extensions.geography(Point, 4326) generated always as (
    case when lat is null or lng is null then null
         else extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography
    end
  ) stored,
  unique (province_id, slug)
);

comment on table public.districts is 'Türkiye''nin tüm ilçeleri (973). id = kaynak veri kümesindeki resmî ilçe kodu.';
comment on column public.districts.slug is 'URL parçası; il içinde benzersizdir ("oltu", "merkez").';
comment on column public.districts.lat is 'İlçe merkezinin enlemi; kaynak veri kümesinde yoksa NULL (il merkezi kullanılır).';
comment on column public.districts.lng is 'İlçe merkezinin boylamı; kaynak veri kümesinde yoksa NULL.';

create index districts_province_idx on public.districts (province_id, name_normalized);
create index districts_name_prefix_idx on public.districts (name_normalized text_pattern_ops);
create index districts_geog_idx on public.districts using gist (geog);

-- ── RLS: herkes okur, kimse yazmaz ─────────────────────────────────────────
alter table public.provinces enable row level security;
alter table public.districts enable row level security;

create policy provinces_select_all on public.provinces
  for select to anon, authenticated using (true);
create policy districts_select_all on public.districts
  for select to anon, authenticated using (true);

revoke insert, update, delete, truncate, references, trigger
  on public.provinces, public.districts from anon, authenticated;

-- ── Yardımcılar ────────────────────────────────────────────────────────────
-- Bir il/ilçe çifti için en iyi bilinen koordinat (ilçe → il merkezi).
create or replace function private.place_point(p_province_id integer, p_district_id integer)
returns table (lat double precision, lng double precision)
language sql
stable
set search_path = public, extensions, pg_temp
as $$
  select coalesce(d.lat, p.lat), coalesce(d.lng, p.lng)
  from public.provinces p
  left join public.districts d
    on d.id = p_district_id and d.province_id = p.id and d.lat is not null and d.lng is not null
  where p.id = p_province_id
$$;

comment on function private.place_point(integer, integer) is
  'İlçe merkezinin (yoksa il merkezinin) koordinatı. Konumu girilmemiş kayıtlar için yedek.';

grant execute on function private.place_point(integer, integer) to anon, authenticated, service_role;

-- Verilen noktaya en yakın il (ve koordinatı bilinen en yakın ilçe).
create or replace function public.nearest_place(p_lat double precision, p_lng double precision)
returns jsonb
language sql
stable
set search_path = public, extensions, pg_temp
as $$
  with pt as (
    select extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography as g
  ),
  pr as (
    select p.id, p.name, p.slug, extensions.st_distance(p.geog, pt.g) as meters
    from public.provinces p, pt
    order by p.geog <-> pt.g
    limit 1
  ),
  di as (
    select d.id, d.name, d.slug, d.province_id, extensions.st_distance(d.geog, pt.g) as meters
    from public.districts d, pt
    where d.geog is not null
    order by d.geog <-> pt.g
    limit 1
  )
  select jsonb_build_object(
    'province_id', coalesce((select province_id from di where di.meters < pr.meters), pr.id),
    'province_name', (select p2.name from public.provinces p2
                      where p2.id = coalesce((select province_id from di where di.meters < pr.meters), pr.id)),
    'district_id', (select id from di where di.meters < pr.meters),
    'district_name', (select name from di where di.meters < pr.meters),
    'distance_km', round((least(pr.meters, coalesce((select meters from di), pr.meters)) / 1000.0)::numeric, 1)
  )
  from pr
  where p_lat between -90 and 90 and p_lng between -180 and 180
$$;

comment on function public.nearest_place(double precision, double precision) is
  'Bir koordinata en yakın il / ilçe (konum seçicide "konumumu kullan" için). Dönen: {province_id, province_name, district_id?, district_name?, distance_km}.';

revoke execute on function public.nearest_place(double precision, double precision) from public;
grant execute on function public.nearest_place(double precision, double precision)
  to anon, authenticated, service_role;
