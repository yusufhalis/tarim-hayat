-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 01 — Eklentiler, şemalar ve ortak yardımcılar
--
--  • extensions şeması : postgis, pg_trgm, unaccent, citext, btree_gist, pgcrypto
--  • private şeması    : PostgREST'e AÇILMAYAN yardımcı işlevler ve tablolar
--  • Ortak tetikleyiciler (updated_at), Türkçe normalleştirme, slug üretimi,
--    personel (moderatör / yönetici) tablosu, ayarlar ve hız sınırlama.
--
--  Kural: SECURITY DEFINER işlevlerde arama yolu sabittir
--  (public, extensions, pg_temp) ve private nesneleri daima şema adıyla çağrılır.
-- ════════════════════════════════════════════════════════════════════════════

create schema if not exists extensions;
create schema if not exists private;

create extension if not exists postgis with schema extensions;
create extension if not exists pg_trgm with schema extensions;
create extension if not exists unaccent with schema extensions;
create extension if not exists citext with schema extensions;
create extension if not exists btree_gist with schema extensions;
create extension if not exists pgcrypto with schema extensions;

-- pg_cron yalnızca sunucuda kuruluysa etkinleştirilir (Supabase'te hazırdır).
-- Yoksa migration'lar yine de uygulanır; işler private.schedule_job() (05) ile
-- zamanlanır ve pg_cron yoksa sessizce atlanır.
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    execute 'create extension if not exists pg_cron with schema pg_catalog';
  end if;
exception when others then
  raise notice 'pg_cron etkinleştirilemedi (%). Zamanlanmış işler atlanacak.', sqlerrm;
end
$$;

comment on schema private is
  'PostgREST üzerinden açılmayan yardımcı işlevler ve tablolar. API rolleri yalnızca açıkça yetki verilen işlevleri çağırabilir.';

-- private şeması: varsayılan olarak kimseye açık değil; API rolleri şemayı
-- "görebilir" (RLS politikalarındaki yardımcılar için) ama nesnelere tek tek
-- yetki verilir.
revoke all on schema private from public;
grant usage on schema private to anon, authenticated, service_role;
alter default privileges in schema private revoke all on tables from anon, authenticated;
alter default privileges in schema private revoke all on sequences from anon, authenticated;
alter default privileges in schema private revoke execute on functions from anon, authenticated;

-- ── updated_at ─────────────────────────────────────────────────────────────
create or replace function private.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end
$$;

comment on function private.set_updated_at() is
  'BEFORE UPDATE tetikleyicisi: updated_at sütununu now() yapar. Modül tabloları da bunu kullanmalıdır.';

-- ── Türkçe normalleştirme ──────────────────────────────────────────────────
-- Küçük harfe çevirir, Türkçe ve şapkalı harfleri ASCII karşılığına indirger,
-- boşlukları teke düşürür. IMMUTABLE olduğu için üretilmiş sütunlarda ve
-- dizinlerde kullanılabilir. (translate önce çalışır; böylece İ/I/ı dönüşümü
-- veritabanı yerel ayarından bağımsızdır.)
create or replace function private.tr_normalize(p_text text)
returns text
language sql
immutable
parallel safe
returns null on null input
as $$
  select btrim(regexp_replace(
    lower(translate(p_text,
      'çğıİöşüÇĞIÖŞÜâîûÂÎÛ',
      'cgiiosucgiosuaiuaiu')),
    '\s+', ' ', 'g'))
$$;

comment on function private.tr_normalize(text) is
  'Türkçe duyarlı normalleştirme: küçük harf + ç ğ ı İ ö ş ü â î û → ASCII + tek boşluk. Arama ve karşılaştırma için.';

-- Arama metni: normalleştir + harf/rakam dışındaki her şeyi boşluğa çevir.
-- LIKE joker karakterleri (% _ \) de böylece temizlenmiş olur.
create or replace function private.search_normalize(p_text text)
returns text
language sql
immutable
parallel safe
returns null on null input
as $$
  select btrim(regexp_replace(private.tr_normalize(p_text), '[^a-z0-9]+', ' ', 'g'))
$$;

comment on function private.search_normalize(text) is
  'Arama için normalleştirme: tr_normalize + yalnızca a-z, 0-9 ve tek boşluk kalır.';

-- Telefonu E.164 biçimine getirir: "0532 111 22 33", "905321112233" → "+905321112233".
-- (Supabase Auth numarayı başında + olmadan saklar.) Numaraya benzemiyorsa null.
create or replace function private.normalize_phone(p_text text)
returns text
language sql
immutable
parallel safe
returns null on null input
as $$
  select case
    when d ~ '^0?[1-9]\d{9}$' then '+90' || right(d, 10)
    when d ~ '^(00)?90[1-9]\d{9}$' then '+' || right(d, 12)
    when d ~ '^[1-9]\d{7,14}$' then '+' || d end
  from (select regexp_replace(p_text, '\D', '', 'g') as d) x
$$;

comment on function private.normalize_phone(text) is 'Telefon numarasını +905xxxxxxxxx biçimine getirir; geçersizse null.';

-- SEO dostu slug: "Satılık Simental Düve" → "satilik-simental-duve"
create or replace function private.slugify(p_text text)
returns text
language sql
immutable
parallel safe
returns null on null input
as $$
  select btrim(regexp_replace(private.tr_normalize(p_text), '[^a-z0-9]+', '-', 'g'), '-')
$$;

comment on function private.slugify(text) is
  'Türkçe duyarlı slug üretir (küçük harf, ASCII, tire ile ayrılmış).';

-- jsonb dizi → text[] (arama süzgeçlerinde ve RPC gövdelerinde kullanılır).
create or replace function private.jsonb_text_array(p_value jsonb)
returns text[]
language sql
immutable
parallel safe
as $$
  select case
    when p_value is null or jsonb_typeof(p_value) = 'null' then null
    when jsonb_typeof(p_value) = 'array' then
      (select coalesce(array_agg(x), '{}'::text[]) from jsonb_array_elements_text(p_value) as t(x))
    else array[p_value #>> '{}']
  end
$$;

comment on function private.jsonb_text_array(jsonb) is
  'jsonb dizisini (veya tek değeri) text[] yapar; null → null.';

grant execute on function
  private.tr_normalize(text),
  private.search_normalize(text),
  private.slugify(text),
  private.jsonb_text_array(jsonb)
to anon, authenticated, service_role;

-- ── Hata yardımcıları ──────────────────────────────────────────────────────
-- Sözleşme: MESSAGE = makinece okunur kod (snake_case, İngilizce),
--           DETAIL  = kullanıcıya gösterilebilir Türkçe açıklama.
create or replace function private.raise_error(p_code text, p_detail text, p_sqlstate text default 'P0001')
returns void
language plpgsql
as $$
begin
  raise exception using message = p_code, detail = p_detail, errcode = p_sqlstate;
end
$$;

comment on function private.raise_error(text, text, text) is
  'Tek tip hata: message = makine kodu (ör. listing_daily_limit), detail = Türkçe açıklama. 42501 = yetki, PT404 = bulunamadı, P0001 = iş kuralı.';

-- Oturum açmış kullanıcının kimliği; yoksa 42501 hatası.
create or replace function private.require_user()
returns uuid
language plpgsql
stable
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using message = 'auth_required',
      detail = 'Bu işlem için giriş yapmalısınız.', errcode = '42501';
  end if;
  return v_uid;
end
$$;

comment on function private.require_user() is
  'auth.uid() değerini döndürür; oturum yoksa auth_required (42501) hatası verir.';

-- ── Personel ───────────────────────────────────────────────────────────────
create table if not exists private.staff (
  user_id uuid primary key references auth.users (id) on delete cascade,
  role text not null check (role in ('moderator', 'admin')),
  note text,
  created_at timestamptz not null default now()
);

comment on table private.staff is
  'Platform personeli. Yetki kontrolü İSTEMCİ JWT alanlarına değil bu tabloya dayanır. Satırlar yalnızca SQL editöründen / service_role ile eklenir.';

create or replace function private.is_staff()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from private.staff s where s.user_id = (select auth.uid())
  )
$$;

create or replace function private.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from private.staff s
    where s.user_id = (select auth.uid()) and s.role = 'admin'
  )
$$;

comment on function private.is_staff() is 'Geçerli kullanıcı moderatör veya yönetici mi? (RLS politikalarında (select private.is_staff()) biçiminde kullanın.)';
comment on function private.is_admin() is 'Geçerli kullanıcı yönetici mi?';

revoke execute on function private.is_staff(), private.is_admin() from public;
grant execute on function private.is_staff(), private.is_admin() to anon, authenticated, service_role;

-- İşlemi bir son kullanıcı mı yapıyor? (JWT yoksa: migration, cron, service_role.)
create or replace function private.is_system()
returns boolean
language sql
stable
as $$
  select auth.uid() is null
$$;

comment on function private.is_system() is
  'JWT''siz bağlam (cron işi, service_role, SQL editörü) için true. Tetikleyicilerde "sistem işlemi" ayrımı.';

-- ── Ayarlar ────────────────────────────────────────────────────────────────
create table if not exists private.app_settings (
  key text primary key,
  value jsonb not null,
  description text,
  is_public boolean not null default false,
  updated_at timestamptz not null default now()
);

comment on table private.app_settings is
  'Kod değiştirmeden ayarlanabilen sınırlar (günlük ilan sayısı, ilan süresi …).';

insert into private.app_settings (key, value, description) values
  ('listing_daily_limit', '10', 'Bir kullanıcının 24 saatte oluşturabileceği en fazla ilan'),
  ('listing_daily_limit_enterprise', '50', 'Kurumsal / bayi hesapları için 24 saatlik ilan sınırı'),
  ('listing_lifetime_days', '60', 'Yayına alınan ilanın yayında kalma süresi (gün)'),
  ('listing_max_photos', '12', 'Bir ilana eklenebilecek en fazla fotoğraf'),
  ('phone_reveal_hourly_limit', '20', 'Bir kullanıcının saatte görebileceği satıcı telefonu sayısı'),
  ('phone_reveal_daily_limit', '60', 'Bir kullanıcının günde görebileceği satıcı telefonu sayısı'),
  ('message_minute_limit', '30', 'Bir kullanıcının dakikada gönderebileceği mesaj sayısı'),
  ('conversation_daily_limit', '40', 'Bir kullanıcının günde başlatabileceği yeni sohbet sayısı'),
  ('offer_hourly_limit', '20', 'Bir kullanıcının saatte verebileceği teklif sayısı'),
  ('offer_lifetime_hours', '48', 'Yanıtlanmayan teklifin geçerlilik süresi (saat)'),
  ('view_events_keep_months', '2', 'Ham görüntülenme kayıtlarının saklanacağı ay sayısı (günlük toplamlar kalıcıdır)')
on conflict (key) do nothing;

create or replace function private.setting_int(p_key text, p_default integer)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select (s.value #>> '{}')::integer from private.app_settings s where s.key = p_key),
    p_default)
$$;

comment on function private.setting_int(text, integer) is
  'private.app_settings içinden tamsayı ayar okur; yoksa varsayılanı döndürür.';

create or replace function private.setting_text(p_key text, p_default text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select s.value #>> '{}' from private.app_settings s where s.key = p_key),
    p_default)
$$;

create or replace function private.setting_bool(p_key text, p_default boolean)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select (s.value #>> '{}')::boolean from private.app_settings s where s.key = p_key),
    p_default)
$$;

comment on function private.setting_text(text, text) is 'private.app_settings içinden metin ayar okur.';
comment on function private.setting_bool(text, boolean) is 'private.app_settings içinden açık / kapalı ayar okur.';

-- ── Hız sınırlama ──────────────────────────────────────────────────────────
create table if not exists private.rate_limits (
  user_id uuid not null,
  action text not null,
  window_start timestamptz not null,
  hits integer not null default 1,
  primary key (user_id, action, window_start)
);

comment on table private.rate_limits is
  'Sabit pencereli sayaçlar (kullanıcı + eylem + pencere başlangıcı). Eski satırlar zamanlanmış işle temizlenir.';

create index if not exists rate_limits_window_idx on private.rate_limits (window_start);

-- Sayaç artırır; sınır aşıldıysa false döner (satır yine artar — ısrarlı
-- denemeler pencereyi doldurmaya devam eder).
create or replace function private.hit_rate_limit(
  p_user_id uuid,
  p_action text,
  p_max integer,
  p_window interval
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_secs double precision := greatest(extract(epoch from p_window), 1);
  v_start timestamptz := to_timestamp(floor(extract(epoch from clock_timestamp()) / v_secs) * v_secs);
  v_hits integer;
begin
  insert into private.rate_limits as r (user_id, action, window_start, hits)
  values (p_user_id, p_action, v_start, 1)
  on conflict (user_id, action, window_start)
    do update set hits = r.hits + 1
  returning r.hits into v_hits;
  return v_hits <= p_max;
end
$$;

comment on function private.hit_rate_limit(uuid, text, integer, interval) is
  'Sabit pencereli hız sınırı. true = izin var, false = sınır aşıldı.';

-- ── Zamanlanmış iş durumu ──────────────────────────────────────────────────
create table if not exists private.job_state (
  job text primary key,
  watermark timestamptz,
  last_run_at timestamptz,
  last_result jsonb,
  last_error text,
  duration_ms integer
);

comment on table private.job_state is
  'Zamanlanmış işlerin kaldığı yer, son sonucu ve son hatası (yönetim panelindeki sistem sağlığı buradan okur).';

revoke execute on function
  private.set_updated_at(),
  private.raise_error(text, text, text),
  private.setting_int(text, integer),
  private.hit_rate_limit(uuid, text, integer, interval)
from public;
grant execute on function private.require_user(), private.is_system(), private.raise_error(text, text, text)
  to anon, authenticated, service_role;
