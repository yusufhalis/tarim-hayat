-- ════════════════════════════════════════════════════════════════════════════
--  YALNIZCA YEREL TEST İÇİN — Supabase + PostGIS taklit katmanı
--
--  Düz (vanilla) bir PostgreSQL üzerinde migration'ları çalıştırabilmek için
--  Supabase'in hazır getirdiği nesnelerin en küçük taklidini kurar:
--    • roller        : anon, authenticated, service_role
--    • auth şeması   : auth.users, auth.uid(), auth.role(), auth.jwt()
--    • storage şeması: storage.buckets, storage.objects, storage.foldername()
--    • realtime      : supabase_realtime yayını
--    • pg_cron       : cron.schedule() / cron.unschedule() (yalnızca kayıt tutar)
--    • PostGIS       : extensions.geography / geometry + kullanılan ST_* işlevleri
--                      (nokta + haversine; gerçek PostGIS'in yerine GEÇMEZ)
--
--  Supabase'e (gerçek ortama) ASLA uygulanmaz. Bkz. supabase/tests/run_local.sh
-- ════════════════════════════════════════════════════════════════════════════

-- ── Roller ─────────────────────────────────────────────────────────────────
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin noinherit;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin noinherit;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role nologin noinherit bypassrls;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticator') then
    create role authenticator login noinherit password 'authenticator';
  end if;
  if not exists (select 1 from pg_roles where rolname = 'supabase_auth_admin') then
    create role supabase_auth_admin nologin noinherit;
  end if;
end
$$;

grant anon, authenticated, service_role to authenticator;
grant anon, authenticated, service_role to postgres;

-- ── Şemalar ────────────────────────────────────────────────────────────────
create schema if not exists extensions;
create schema if not exists auth;
create schema if not exists storage;
create schema if not exists cron;

grant usage on schema public, extensions to anon, authenticated, service_role;
grant usage on schema auth, storage to anon, authenticated, service_role;

-- Supabase varsayılanı: public şemasındaki nesnelere API rollerinin erişimi
-- GRANT ile açıktır; asıl koruma RLS politikalarıdır.
alter default privileges in schema public
  grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public
  grant all on sequences to anon, authenticated, service_role;
alter default privileges in schema public
  grant execute on functions to anon, authenticated, service_role;

-- ── Gerçek (imzalı) contrib eklentileri ────────────────────────────────────
create extension if not exists pg_trgm with schema extensions;
create extension if not exists unaccent with schema extensions;
create extension if not exists citext with schema extensions;
create extension if not exists btree_gist with schema extensions;
create extension if not exists pgcrypto with schema extensions;

-- ── auth ───────────────────────────────────────────────────────────────────
create table if not exists auth.users (
  id uuid primary key default gen_random_uuid(),
  instance_id uuid,
  aud text default 'authenticated',
  role text default 'authenticated',
  email text unique,
  phone text unique,
  encrypted_password text,
  email_confirmed_at timestamptz,
  phone_confirmed_at timestamptz,
  raw_app_meta_data jsonb not null default '{}'::jsonb,
  raw_user_meta_data jsonb not null default '{}'::jsonb,
  is_anonymous boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_sign_in_at timestamptz,
  deleted_at timestamptz
);

create or replace function auth.jwt() returns jsonb
language sql stable
as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim', true), ''),
    nullif(current_setting('request.jwt.claims', true), '')
  )::jsonb
$$;

create or replace function auth.uid() returns uuid
language sql stable
as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.sub', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')
  )::uuid
$$;

create or replace function auth.role() returns text
language sql stable
as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.role', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role')
  )::text
$$;

create or replace function auth.email() returns text
language sql stable
as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.email', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'email')
  )::text
$$;

grant execute on function auth.jwt(), auth.uid(), auth.role(), auth.email()
  to anon, authenticated, service_role;

-- ── storage ────────────────────────────────────────────────────────────────
create table if not exists storage.buckets (
  id text primary key,
  name text not null unique,
  owner uuid,
  owner_id text,
  public boolean not null default false,
  avif_autodetection boolean default false,
  file_size_limit bigint,
  allowed_mime_types text[],
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets (id),
  name text,
  owner uuid,
  owner_id text,
  metadata jsonb,
  user_metadata jsonb,
  path_tokens text[] generated always as (string_to_array(name, '/')) stored,
  version text,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  last_accessed_at timestamptz default now(),
  unique (bucket_id, name)
);

alter table storage.buckets enable row level security;
alter table storage.objects enable row level security;
grant all on storage.buckets, storage.objects to anon, authenticated, service_role;

create or replace function storage.foldername(name text) returns text[]
language sql immutable
as $$
  select (string_to_array(name, '/'))[1 : array_length(string_to_array(name, '/'), 1) - 1]
$$;

create or replace function storage.filename(name text) returns text
language sql immutable
as $$
  select (string_to_array(name, '/'))[array_length(string_to_array(name, '/'), 1)]
$$;

create or replace function storage.extension(name text) returns text
language sql immutable
as $$
  select reverse(split_part(reverse(storage.filename(name)), '.', 1))
$$;

-- ── realtime ───────────────────────────────────────────────────────────────
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
end
$$;

-- ── pg_cron taklidi ────────────────────────────────────────────────────────
create table if not exists cron.job (
  jobid bigint generated always as identity primary key,
  jobname text unique,
  schedule text not null,
  command text not null,
  active boolean not null default true
);

create or replace function cron.schedule(job_name text, schedule text, command text)
returns bigint
language plpgsql
as $$
declare
  v_id bigint;
begin
  insert into cron.job (jobname, schedule, command)
  values (job_name, schedule, command)
  on conflict (jobname) do update
    set schedule = excluded.schedule, command = excluded.command
  returning jobid into v_id;
  return v_id;
end
$$;

create or replace function cron.unschedule(job_name text) returns boolean
language plpgsql
as $$
begin
  delete from cron.job where jobname = job_name;
  return found;
end
$$;

-- ── PostGIS taklidi (nokta + haversine) ────────────────────────────────────
-- Gerçek ortamda: create extension postgis with schema extensions;
-- Burada geography/geometry, yerleşik `point` türü üzerine alan (domain) olarak
-- tanımlanır; point(x = boylam, y = enlem). GiST dizini point_ops ile çalışır.
create domain extensions.geometry as point;
create domain extensions.geography as point;

create or replace function extensions.st_makepoint(double precision, double precision)
returns extensions.geometry
language sql immutable parallel safe
as $$ select point($1, $2)::extensions.geometry $$;

create or replace function extensions.st_point(double precision, double precision)
returns extensions.geometry
language sql immutable parallel safe
as $$ select point($1, $2)::extensions.geometry $$;

create or replace function extensions.st_point(double precision, double precision, integer)
returns extensions.geometry
language sql immutable parallel safe
as $$ select point($1, $2)::extensions.geometry $$;

create or replace function extensions.st_setsrid(extensions.geometry, integer)
returns extensions.geometry
language sql immutable parallel safe
as $$ select $1 $$;

create or replace function extensions.st_x(extensions.geometry)
returns double precision
language sql immutable parallel safe
as $$ select ($1::point)[0] $$;

create or replace function extensions.st_y(extensions.geometry)
returns double precision
language sql immutable parallel safe
as $$ select ($1::point)[1] $$;

-- Metre cinsinden büyük çember (haversine) uzaklığı.
create or replace function extensions.st_distance(extensions.geography, extensions.geography)
returns double precision
language sql immutable parallel safe
as $$
  select case
    when $1 is null or $2 is null then null
    else 2 * 6371008.8 * asin(least(1.0, sqrt(
      power(sin(radians((($2::point)[1] - ($1::point)[1]) / 2)), 2)
      + cos(radians(($1::point)[1])) * cos(radians(($2::point)[1]))
        * power(sin(radians((($2::point)[0] - ($1::point)[0]) / 2)), 2)
    )))
  end
$$;

create or replace function extensions.st_distance(extensions.geography, extensions.geography, boolean)
returns double precision
language sql immutable parallel safe
as $$ select extensions.st_distance($1, $2) $$;

create or replace function extensions.st_dwithin(extensions.geography, extensions.geography, double precision)
returns boolean
language sql immutable parallel safe
as $$ select extensions.st_distance($1, $2) <= $3 $$;

create or replace function extensions.st_dwithin(extensions.geography, extensions.geography, double precision, boolean)
returns boolean
language sql immutable parallel safe
as $$ select extensions.st_distance($1, $2) <= $3 $$;

create or replace function extensions.postgis_version() returns text
language sql immutable
as $$ select 'SHIM (yerel test taklidi — gerçek PostGIS değil)'::text $$;

grant execute on all functions in schema extensions to anon, authenticated, service_role;
grant usage on schema cron to postgres;
