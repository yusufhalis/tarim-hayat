-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 03 — Kimlik: profiller, KVKK kapsamındaki özel bilgiler,
--  kurumlar, doğrulama başvuruları, engelleme
--
--  • profiles          : herkese açık profil (ad, konum, rozetler, puan)
--  • profile_private   : KVKK — telefon, e-posta, ad-soyad, izinler (yalnızca sahibi)
--  • organizations (+ organization_members)
--  • verification_requests : telefon dışındaki rozetler için belge başvurusu
--  • user_blocks       : kullanıcı engelleme (mesajlaşmada uygulanır)
--  • auth.users tetikleyicisi: kayıt olan herkese profil + özel kayıt açar
-- ════════════════════════════════════════════════════════════════════════════

create type public.user_role as enum (
  'producer', 'enterprise', 'buyer', 'shepherd', 'vet', 'carrier', 'dealer'
);
comment on type public.user_role is
  'Kullanıcı rolü: producer (Bireysel Üretici / Çiftçi), enterprise (Büyük Çiftlik / Kooperatif), buyer (Alıcı / Tüccar / Kasap), shepherd (Çoban / Tarım İşçisi), vet (Veteriner Hekim / Klinik), carrier (Nakliyeci / Lojistik), dealer (Makine / Yem Bayisi).';

create type public.verification_type as enum (
  'phone', 'identity', 'cks', 'vet_diploma', 'company', 'vehicle_permit'
);
comment on type public.verification_type is
  'Doğrulama türü: phone, identity (kimlik), cks (Çiftçi Kayıt Sistemi), vet_diploma, company (şirket / vergi levhası), vehicle_permit (hayvan nakil yetki belgesi).';

create type public.verification_status as enum ('none', 'pending', 'approved', 'rejected');

create type public.organization_type as enum ('farm', 'cooperative', 'dealer', 'clinic', 'logistics');
create type public.org_member_role as enum ('owner', 'admin', 'editor', 'viewer');

-- ── Profiller (herkese açık kısım) ─────────────────────────────────────────
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  role public.user_role not null default 'producer',
  display_name text not null check (char_length(display_name) between 2 and 60),
  avatar_path text check (avatar_path is null or char_length(avatar_path) <= 300),
  bio text check (bio is null or char_length(bio) <= 1000),
  province_id smallint references public.provinces (id),
  district_id integer references public.districts (id),
  lat double precision check (lat between -90 and 90),
  lng double precision check (lng between -180 and 180),
  geog extensions.geography(Point, 4326) generated always as (
    case when lat is null or lng is null then null
         else extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography
    end
  ) stored,
  -- Rozetler: yalnızca tetikleyiciler / personel işlevleri değiştirir
  phone_verified boolean not null default false,
  identity_verified boolean not null default false,
  cks_verified boolean not null default false,
  professional_verified boolean not null default false,
  vet_verified boolean not null default false,
  -- Türetilmiş sayaçlar: yalnızca tetikleyiciler değiştirir
  rating_avg numeric(3, 2) not null default 0 check (rating_avg between 0 and 5),
  rating_count integer not null default 0 check (rating_count >= 0),
  listing_count integer not null default 0 check (listing_count >= 0),
  response_rate numeric(5, 2) check (response_rate between 0 and 100),
  response_time_minutes integer check (response_time_minutes >= 0),
  organization_id uuid,
  is_suspended boolean not null default false,
  last_seen_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

comment on table public.profiles is
  'Herkese açık profil. id = auth.users.id. Kişisel veriler (telefon, e-posta, ad-soyad) burada DEĞİL, profile_private tablosundadır.';
comment on column public.profiles.display_name is 'Görünen ad ("Ahmet Y." veya çiftlik adı). Yasal ad-soyad profile_private.full_name içindedir.';
comment on column public.profiles.lat is 'Kullanıcının seçtiği konumun enlemi (isteğe bağlı).';
comment on column public.profiles.geog is 'lat/lng değerinden üretilen coğrafi nokta.';
comment on column public.profiles.phone_verified is 'Rozet: telefon SMS ile doğrulandı (auth.users.phone_confirmed_at). İstemci değiştiremez.';
comment on column public.profiles.identity_verified is 'Rozet: kimlik doğrulandı. Yalnızca personel onayıyla değişir.';
comment on column public.profiles.cks_verified is 'Rozet: ÇKS (Çiftçi Kayıt Sistemi) kaydı doğrulandı.';
comment on column public.profiles.professional_verified is 'Rozet: meslekî belge doğrulandı (veteriner diploması, şirket, nakil yetki belgesi).';
comment on column public.profiles.vet_verified is 'Veteriner diploması / oda kaydı onaylandı. Veteriner ilanlarındaki "Diploma doğrulandı" rozetinin tek kaynağı budur (rol değil).';
comment on column public.profiles.avatar_path is 'avatars kovasındaki dosya yolu (<uid>/<dosya>).';
comment on column public.profiles.rating_avg is 'Değerlendirme ortalaması (1..5); reviews tetikleyicisi günceller.';
comment on column public.profiles.rating_count is 'Değerlendirme sayısı; reviews tetikleyicisi günceller.';
comment on column public.profiles.listing_count is 'Yayındaki (active) ilan sayısı; listings tetikleyicisi günceller.';
comment on column public.profiles.response_rate is 'Mesajlara yanıt verme oranı (%); zamanlanmış iş hesaplar.';
comment on column public.profiles.response_time_minutes is 'Ortalama ilk yanıt süresi (dakika); zamanlanmış iş hesaplar.';
comment on column public.profiles.is_suspended is 'Personel tarafından askıya alındı: ilan veremez, mesaj gönderemez.';
comment on column public.profiles.created_at is 'Üyelik tarihi ("memberSince").';
comment on column public.profiles.deleted_at is 'Yumuşak silme (hesap kapatma). Dolu ise profil herkese gizlenir.';

create index profiles_province_idx on public.profiles (province_id);
create index profiles_district_idx on public.profiles (district_id);
create index profiles_role_idx on public.profiles (role);
create index profiles_organization_idx on public.profiles (organization_id) where organization_id is not null;
create index profiles_geog_idx on public.profiles using gist (geog);
create index profiles_verified_idx on public.profiles (id)
  where identity_verified or cks_verified or professional_verified;

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

-- ── Özel profil bilgileri (KVKK) ───────────────────────────────────────────
create table public.profile_private (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  full_name text check (full_name is null or char_length(full_name) between 2 and 120),
  phone text,
  email extensions.citext,
  kvkk_consent_at timestamptz,
  kvkk_consent_version text,
  marketing_consent boolean not null default false,
  marketing_consent_at timestamptz,
  show_phone_on_listings boolean not null default false,
  notify_messages boolean not null default true,
  notify_offers boolean not null default true,
  notify_listing_updates boolean not null default true,
  notify_price_drops boolean not null default true,
  notify_reminders boolean not null default true,
  notify_appointments boolean not null default true,
  notify_campaigns boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.profile_private is
  'KVKK kapsamındaki kişisel veriler ve tercihler. RLS: yalnızca hesabın sahibi (ve personel) okur. Başka tablolara KOPYALANMAZ.';
comment on column public.profile_private.full_name is 'Yasal ad-soyad.';
comment on column public.profile_private.phone is 'E.164 biçiminde telefon (+905xxxxxxxxx). auth.users ile eşitlenir; istemci doğrudan değiştiremez.';
comment on column public.profile_private.email is 'E-posta. auth.users ile eşitlenir; istemci doğrudan değiştiremez.';
comment on column public.profile_private.kvkk_consent_at is 'KVKK aydınlatma metninin onaylandığı an. record_kvkk_consent() ile yazılır.';
comment on column public.profile_private.show_phone_on_listings is 'true ise giriş yapmış kullanıcılar reveal_seller_phone() ile telefonu görebilir.';
comment on column public.profile_private.notify_messages is 'Bildirim tercihi: yeni mesaj.';
comment on column public.profile_private.notify_reminders is 'Bildirim tercihi: aşı ve sürü görevi hatırlatmaları.';
comment on column public.profile_private.notify_appointments is 'Bildirim tercihi: veteriner randevuları ve acil çağrılar.';
comment on column public.profile_private.notify_campaigns is 'Bildirim tercihi: haftalık bülten ve kampanyalar.';

create trigger profile_private_set_updated_at
  before update on public.profile_private
  for each row execute function private.set_updated_at();

-- ── Kurumlar ───────────────────────────────────────────────────────────────
create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 120),
  slug text not null unique,
  type public.organization_type not null,
  logo_path text check (logo_path is null or char_length(logo_path) <= 300),
  description text check (description is null or char_length(description) <= 2000),
  province_id smallint references public.provinces (id),
  district_id integer references public.districts (id),
  lat double precision check (lat between -90 and 90),
  lng double precision check (lng between -180 and 180),
  verified boolean not null default false,
  owner_id uuid not null references public.profiles (id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

comment on table public.organizations is 'Kurumsal hesaplar: çiftlik, kooperatif, bayi, klinik, lojistik firması.';
comment on column public.organizations.verified is 'Şirket belgeleri personel tarafından doğrulandı. İstemci değiştiremez.';
comment on column public.organizations.slug is 'URL parçası; ad + kısa kimlikten otomatik üretilir.';

create index organizations_owner_idx on public.organizations (owner_id);
create index organizations_province_idx on public.organizations (province_id);
create index organizations_district_idx on public.organizations (district_id);

create trigger organizations_set_updated_at
  before update on public.organizations
  for each row execute function private.set_updated_at();

alter table public.profiles
  add constraint profiles_organization_id_fkey
  foreign key (organization_id) references public.organizations (id) on delete set null;

create table public.organization_members (
  organization_id uuid not null references public.organizations (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role public.org_member_role not null default 'viewer',
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

comment on table public.organization_members is 'Kurum üyeleri ve kurum içi rolleri (owner, admin, editor, viewer).';

create index organization_members_user_idx on public.organization_members (user_id);

-- Üyelik kontrolü (RLS içinde özyinelemeyi önlemek için SECURITY DEFINER).
create or replace function private.org_role(p_organization_id uuid)
returns public.org_member_role
language sql
stable
security definer
set search_path = ''
as $$
  select m.role from public.organization_members m
  where m.organization_id = p_organization_id and m.user_id = (select auth.uid())
$$;

comment on function private.org_role(uuid) is 'Geçerli kullanıcının verilen kurumdaki rolü (üye değilse NULL).';
revoke execute on function private.org_role(uuid) from public;
grant execute on function private.org_role(uuid) to authenticated, service_role;

-- Kurum slug'ı + sahibin üyeliği.
create or replace function private.organizations_before_insert()
returns trigger
language plpgsql
as $$
begin
  if not private.is_system() then
    new.owner_id := auth.uid();
    new.verified := false;
  end if;
  new.slug := private.slugify(new.name) || '-' || left(replace(new.id::text, '-', ''), 6);
  return new;
end
$$;

create or replace function private.organizations_after_insert()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  insert into public.organization_members (organization_id, user_id, role)
  values (new.id, new.owner_id, 'owner')
  on conflict do nothing;
  update public.profiles set organization_id = new.id
  where id = new.owner_id and organization_id is null;
  return null;
end
$$;

create trigger organizations_before_insert
  before insert on public.organizations
  for each row execute function private.organizations_before_insert();
create trigger organizations_after_insert
  after insert on public.organizations
  for each row execute function private.organizations_after_insert();

-- ── Doğrulama başvuruları ──────────────────────────────────────────────────
create table public.verification_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  type public.verification_type not null check (type <> 'phone'),
  status public.verification_status not null default 'pending' check (status <> 'none'),
  document_path text,
  note text check (note is null or char_length(note) <= 1000),
  reject_reason text,
  reviewed_by uuid references auth.users (id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.verification_requests is
  'Rozet başvuruları (kimlik, ÇKS, veteriner diploması, şirket, nakil belgesi). Belgeler verification-docs kovasındadır. Telefon doğrulaması Auth (SMS OTP) ile yapılır, başvuru gerektirmez.';
comment on column public.verification_requests.document_path is 'verification-docs kovasındaki dosya yolu: <uid>/<dosya>.';
comment on column public.verification_requests.status is 'pending → approved / rejected (yalnızca personel, review_verification() ile).';

create index verification_requests_user_idx on public.verification_requests (user_id, created_at desc);
create index verification_requests_queue_idx on public.verification_requests (created_at) where status = 'pending';
create unique index verification_requests_one_pending_idx
  on public.verification_requests (user_id, type) where status = 'pending';

create trigger verification_requests_set_updated_at
  before update on public.verification_requests
  for each row execute function private.set_updated_at();

-- ── Engelleme ──────────────────────────────────────────────────────────────
create table public.user_blocks (
  blocker_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

comment on table public.user_blocks is 'Kullanıcı engelleme. Engellenen kişi engelleyene sohbet başlatamaz, mesaj / teklif gönderemez.';
create index user_blocks_blocked_idx on public.user_blocks (blocked_id);

create or replace function private.is_blocked_between(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_blocks b
    where (b.blocker_id = p_a and b.blocked_id = p_b)
       or (b.blocker_id = p_b and b.blocked_id = p_a)
  )
$$;
revoke execute on function private.is_blocked_between(uuid, uuid) from public;

-- ── Telefon gösterim kaydı (KVKK erişim izi) ───────────────────────────────
create table private.phone_reveals (
  id bigint generated always as identity primary key,
  viewer_id uuid not null,
  target_id uuid not null,
  listing_id uuid,
  created_at timestamptz not null default now()
);

comment on table private.phone_reveals is
  'Kim, kimin telefonunu, hangi ilan üzerinden, ne zaman gördü. KVKK erişim izi; yalnızca reveal_seller_phone() yazar.';
create index phone_reveals_target_idx on private.phone_reveals (target_id, created_at desc);
create index phone_reveals_viewer_idx on private.phone_reveals (viewer_id, created_at desc);

-- RLS: bu dosyadaki tablolara API rolleri doğrudan erişemez; 05_platform hepsini
-- private.lock_tables() ile kapatır. Okuma ve yazma aşağıdaki RPC'ler üzerindendir.
alter table public.profiles enable row level security;
alter table public.profile_private enable row level security;
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.verification_requests enable row level security;
alter table public.user_blocks enable row level security;

-- ════════════════════════════════════════════════════════════════════════════
--  Auth bütünleşmesi
-- ════════════════════════════════════════════════════════════════════════════
-- "Ahmet Yılmaz" → "Ahmet Y."  (görünen ad verilmediyse)
create or replace function private.short_display_name(p_full_name text)
returns text
language sql
immutable
as $$
  select case
    when p_full_name is null or btrim(p_full_name) = '' then null
    when position(' ' in btrim(p_full_name)) = 0 then btrim(p_full_name)
    else regexp_replace(btrim(p_full_name), '\s+(\S)\S*$', ' \1.')
  end
$$;

comment on function private.short_display_name(text) is
  'Ad-soyaddan görünen ad üretir: son sözcük baş harfine indirilir ("Ahmet Yılmaz" → "Ahmet Y.").';

-- Yeni auth kullanıcısı → profiles + profile_private.
-- raw_user_meta_data alanları: role, full_name, display_name, kvkk_consent (bool),
-- kvkk_version, marketing_consent (bool), province_id, district_id, phone
-- (phone: e-posta ile kayıtta iletişim numarası; SMS ile doğrulanana kadar rozetsizdir)
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_role public.user_role := 'producer';
  v_full_name text := nullif(btrim(left(v_meta ->> 'full_name', 120)), '');
  v_display text := nullif(btrim(left(v_meta ->> 'display_name', 60)), '');
  v_province smallint;
  v_district integer;
  v_kvkk boolean := lower(coalesce(v_meta ->> 'kvkk_consent', 'false')) in ('true', '1');
  v_marketing boolean := lower(coalesce(v_meta ->> 'marketing_consent', 'false')) in ('true', '1');
begin
  if (v_meta ->> 'role') = any (enum_range(null::public.user_role)::text[]) then
    v_role := (v_meta ->> 'role')::public.user_role;
  end if;

  if v_full_name is not null and char_length(v_full_name) < 2 then
    v_full_name := null;
  end if;
  v_display := coalesce(v_display, private.short_display_name(v_full_name), 'TarımHayat Üyesi');
  if char_length(v_display) < 2 then
    v_display := 'TarımHayat Üyesi';
  end if;

  if (v_meta ->> 'province_id') ~ '^\d{1,2}$' then
    select p.id into v_province from public.provinces p where p.id = (v_meta ->> 'province_id')::smallint;
  end if;
  if v_province is not null and (v_meta ->> 'district_id') ~ '^\d{1,6}$' then
    select d.id into v_district from public.districts d
    where d.id = (v_meta ->> 'district_id')::integer and d.province_id = v_province;
  end if;

  insert into public.profiles (id, role, display_name, province_id, district_id, phone_verified)
  values (new.id, v_role, v_display, v_province, v_district, new.phone_confirmed_at is not null)
  on conflict (id) do nothing;

  insert into public.profile_private (
    user_id, full_name, phone, email,
    kvkk_consent_at, kvkk_consent_version, marketing_consent, marketing_consent_at
  )
  values (
    new.id, v_full_name, private.normalize_phone(coalesce(new.phone, v_meta ->> 'phone')), new.email,
    case when v_kvkk then now() end,
    case when v_kvkk then coalesce(nullif(v_meta ->> 'kvkk_version', ''), '1') end,
    v_marketing,
    case when v_marketing then now() end
  )
  on conflict (user_id) do nothing;

  return new;
end
$$;

comment on function private.handle_new_user() is
  'auth.users INSERT tetikleyicisi: raw_user_meta_data içinden (role, full_name, display_name, kvkk_consent, kvkk_version, marketing_consent, province_id, district_id) profil ve özel kayıt açar.';

-- Telefon / e-posta değişikliği ve SMS doğrulaması profile yansıtılır.
create or replace function private.handle_user_contact_change()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if new.phone is distinct from old.phone or new.email is distinct from old.email then
    update public.profile_private
    set phone = coalesce(private.normalize_phone(new.phone), phone), email = new.email
    where user_id = new.id;
  end if;
  if (new.phone_confirmed_at is not null) is distinct from (old.phone_confirmed_at is not null)
     or new.phone is distinct from old.phone then
    update public.profiles
    set phone_verified = (new.phone_confirmed_at is not null and new.phone is not null)
    where id = new.id;
  end if;
  return new;
end
$$;

comment on function private.handle_user_contact_change() is
  'auth.users UPDATE tetikleyicisi: telefon / e-posta ve telefon doğrulama rozetini eşitler.';

revoke execute on function private.handle_new_user(), private.handle_user_contact_change() from public;

drop trigger if exists th_on_auth_user_created on auth.users;
create trigger th_on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

drop trigger if exists th_on_auth_user_contact_changed on auth.users;
create trigger th_on_auth_user_contact_changed
  after update of phone, email, phone_confirmed_at on auth.users
  for each row execute function private.handle_user_contact_change();

-- ════════════════════════════════════════════════════════════════════════════
--  JSON biçimleri (diğer modüller de kullanır)
-- ════════════════════════════════════════════════════════════════════════════
-- Herkese açık satıcı / kullanıcı özeti (Dart: SellerSummary).
create or replace function private.profile_card_json(p_user_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', p.id,
    'display_name', case when p.deleted_at is null then p.display_name else 'Ayrılmış üye' end,
    'avatar_path', p.avatar_path,
    'role', p.role,
    'organization_name', o.name,
    'organization_type', o.type,
    'phone_verified', p.phone_verified,
    'identity_verified', p.identity_verified,
    'cks_verified', p.cks_verified,
    'professional_verified', p.professional_verified,
    'vet_verified', p.vet_verified,
    'rating_avg', p.rating_avg,
    'rating_count', p.rating_count,
    'listing_count', p.listing_count,
    'response_rate', p.response_rate,
    'response_time_minutes', p.response_time_minutes,
    'last_seen_at', p.last_seen_at,
    'member_since', p.created_at)
  from public.profiles p
  left join public.organizations o on o.id = p.organization_id and o.deleted_at is null
  where p.id = p_user_id
$$;

comment on function private.profile_card_json(uuid) is
  'Herkese açık kullanıcı özeti: ad, rol, rozetler, puan, üyelik. Telefon / e-posta / ad-soyad ASLA eklenmez.';

create or replace function private.place_json(p_province_id integer, p_district_id integer)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'province_id', p.id, 'province_name', p.name,
    'district_id', d.id, 'district_name', d.name)
  from public.provinces p
  left join public.districts d on d.id = p_district_id and d.province_id = p.id
  where p.id = p_province_id
$$;

comment on function private.place_json(integer, integer) is 'Konum etiketi: {province_id, province_name, district_id, district_name}.';

-- İl / ilçe çiftini doğrular (ilçe o ile ait mi?).
create or replace function private.check_place(p_province_id integer, p_district_id integer)
returns void
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if p_province_id is null and p_district_id is null then
    return;
  end if;
  if not exists (select 1 from public.provinces p where p.id = p_province_id) then
    perform private.raise_error('invalid_place', 'Geçerli bir il seçmelisiniz.');
  end if;
  if p_district_id is not null and not exists (
    select 1 from public.districts d where d.id = p_district_id and d.province_id = p_province_id
  ) then
    perform private.raise_error('invalid_place', 'Seçilen ilçe bu ile ait değil.');
  end if;
end
$$;

-- ════════════════════════════════════════════════════════════════════════════
--  RPC — hesap
-- ════════════════════════════════════════════════════════════════════════════
create or replace function private.account_json(p_user_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'profile', private.profile_card_json(p.id) || jsonb_build_object(
      'bio', p.bio,
      'place', private.place_json(p.province_id, p.district_id),
      'lat', p.lat, 'lng', p.lng,
      'is_suspended', p.is_suspended,
      'organization_id', p.organization_id),
    'account', jsonb_build_object(
      'full_name', pp.full_name, 'phone', pp.phone, 'email', pp.email,
      'kvkk_consent_at', pp.kvkk_consent_at, 'kvkk_consent_version', pp.kvkk_consent_version,
      'marketing_consent', pp.marketing_consent,
      'show_phone_on_listings', pp.show_phone_on_listings,
      'notify_messages', pp.notify_messages, 'notify_offers', pp.notify_offers,
      'notify_listing_updates', pp.notify_listing_updates, 'notify_price_drops', pp.notify_price_drops,
      'notify_reminders', pp.notify_reminders, 'notify_appointments', pp.notify_appointments,
      'notify_campaigns', pp.notify_campaigns),
    'is_staff', exists (select 1 from private.staff s where s.user_id = p.id),
    'is_admin', exists (select 1 from private.staff s where s.user_id = p.id and s.role = 'admin'),
    'organization_role', (select m.role from public.organization_members m
                          where m.organization_id = p.organization_id and m.user_id = p.id))
  from public.profiles p
  join public.profile_private pp on pp.user_id = p.id
  where p.id = p_user_id
$$;

create or replace function public.my_account()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  return private.account_json(private.require_user());
end
$$;

comment on function public.my_account() is
  'Oturum açmış kullanıcının profili, özel hesap bilgileri, bildirim tercihleri, personel ve kurum rolü.';

-- Kısmi güncelleme: yalnızca gövdede GELEN anahtarlar değişir.
create or replace function public.update_my_profile(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_province integer;
  v_district integer;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    perform private.raise_error('invalid_payload', 'Profil bilgisi okunamadı.');
  end if;
  perform private.enforce_rate_limit('profile_update', 'profile_update_hourly_limit', 30, interval '1 hour');

  if p ? 'province_id' then
    v_province := private.arg_int(p, 'province_id', 'İl', 1, 81);
    v_district := private.arg_int(p, 'district_id', 'İlçe', 1, 9999999);
    perform private.check_place(v_province, v_district);
  end if;

  update public.profiles pr set
    display_name = case when p ? 'display_name'
      then private.arg_text(p, 'display_name', 'Görünen ad', 60, true, 2) else pr.display_name end,
    role = case when p ? 'role'
      then private.arg_enum(p, 'role', 'Rol', 'public.user_role', true)::public.user_role else pr.role end,
    bio = case when p ? 'bio' then private.arg_text(p, 'bio', 'Hakkında', 1000) else pr.bio end,
    avatar_path = case when p ? 'avatar_path'
      then private.check_own_path(p ->> 'avatar_path', v_uid) else pr.avatar_path end,
    province_id = case when p ? 'province_id' then v_province else pr.province_id end,
    district_id = case when p ? 'province_id' then v_district else pr.district_id end,
    lat = case when p ? 'lat' then private.arg_num(p, 'lat', 'Enlem', -90, 90)
               when p ? 'province_id' then null else pr.lat end,
    lng = case when p ? 'lng' then private.arg_num(p, 'lng', 'Boylam', -180, 180)
               when p ? 'province_id' then null else pr.lng end
  where pr.id = v_uid;

  if p ? 'full_name' then
    update public.profile_private
    set full_name = private.arg_text(p, 'full_name', 'Ad soyad', 120, true, 2)
    where user_id = v_uid;
  end if;
  if p ? 'phone' then
    -- Doğrulanmış numara yalnızca SMS doğrulamasıyla (Supabase Auth) değişir.
    if (select u.phone is not null from auth.users u where u.id = v_uid) then
      perform private.raise_error('phone_locked', 'Doğrulanmış telefon numaran buradan değiştirilemez.');
    end if;
    if nullif(btrim(p ->> 'phone'), '') is not null and private.normalize_phone(p ->> 'phone') is null then
      perform private.raise_error('invalid_phone', 'Geçerli bir telefon numarası gir (ör. 0532 111 22 33).');
    end if;
    update public.profile_private set phone = private.normalize_phone(nullif(btrim(p ->> 'phone'), '')) where user_id = v_uid;
  end if;
  return private.account_json(v_uid);
end
$$;

comment on function public.update_my_profile(jsonb) is
  'Profili kısmi günceller: display_name, full_name, phone (SMS ile doğrulanmamışsa), role, bio, avatar_path, province_id + district_id, lat, lng. my_account() belgesini döndürür.';

create or replace function public.update_my_settings(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    perform private.raise_error('invalid_payload', 'Ayar bilgisi okunamadı.');
  end if;
  update public.profile_private pp set
    show_phone_on_listings = private.arg_bool(p, 'show_phone_on_listings', pp.show_phone_on_listings),
    marketing_consent_at = case
      when private.arg_bool(p, 'marketing_consent', pp.marketing_consent) = pp.marketing_consent then pp.marketing_consent_at
      when private.arg_bool(p, 'marketing_consent', pp.marketing_consent) then now() end,
    marketing_consent = private.arg_bool(p, 'marketing_consent', pp.marketing_consent),
    notify_messages = private.arg_bool(p, 'notify_messages', pp.notify_messages),
    notify_offers = private.arg_bool(p, 'notify_offers', pp.notify_offers),
    notify_listing_updates = private.arg_bool(p, 'notify_listing_updates', pp.notify_listing_updates),
    notify_price_drops = private.arg_bool(p, 'notify_price_drops', pp.notify_price_drops),
    notify_reminders = private.arg_bool(p, 'notify_reminders', pp.notify_reminders),
    notify_appointments = private.arg_bool(p, 'notify_appointments', pp.notify_appointments),
    notify_campaigns = private.arg_bool(p, 'notify_campaigns', pp.notify_campaigns)
  where pp.user_id = v_uid;
  return private.account_json(v_uid);
end
$$;

comment on function public.update_my_settings(jsonb) is
  'Tercihleri kısmi günceller: notify_messages / offers / listing_updates / price_drops / reminders / appointments / campaigns, show_phone_on_listings, marketing_consent.';

-- KVKK aydınlatma metni onayı (ve isteğe bağlı ticari ileti izni).
create or replace function public.record_kvkk_consent(
  p_version text default '1',
  p_marketing boolean default null
)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  update public.profile_private
  set kvkk_consent_at = now(),
      kvkk_consent_version = left(coalesce(nullif(btrim(p_version), ''), '1'), 20),
      marketing_consent = coalesce(p_marketing, marketing_consent),
      marketing_consent_at = case
        when p_marketing is null or p_marketing = marketing_consent then marketing_consent_at
        when p_marketing then now()
        else null
      end
  where user_id = v_uid;
end
$$;

comment on function public.record_kvkk_consent(text, boolean) is
  'KVKK aydınlatma metni onayını (sürümüyle) ve isteğe bağlı ticari ileti iznini kaydeder.';

-- "Son görülme" damgası (istemci en fazla birkaç dakikada bir çağırmalı).
create or replace function public.touch_last_seen()
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$
  update public.profiles
  set last_seen_at = now()
  where id = (select auth.uid())
    and (last_seen_at is null or last_seen_at < now() - interval '2 minutes')
$$;

comment on function public.touch_last_seen() is
  'Geçerli kullanıcının last_seen_at değerini günceller (2 dakikadan sık yazmaz).';

-- Herkese açık profil (satıcı sayfası).
create or replace function public.get_public_profile(p_user_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_result jsonb;
begin
  select private.profile_card_json(p.id) || jsonb_build_object(
           'bio', p.bio, 'place', private.place_json(p.province_id, p.district_id))
  into v_result
  from public.profiles p where p.id = p_user_id and p.deleted_at is null;
  if v_result is null then
    perform private.raise_error('not_found', 'Üye bulunamadı.', 'PT404');
  end if;
  return v_result;
end
$$;

comment on function public.get_public_profile(uuid) is 'Herkese açık üye profili (özet + tanıtım + il / ilçe).';

-- ── Engelleme ──────────────────────────────────────────────────────────────
create or replace function public.block_user(p_user_id uuid, p_blocked boolean default true)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  if p_user_id is null or p_user_id = v_uid then
    perform private.raise_error('invalid_user', 'Bu üye engellenemez.');
  end if;
  if not p_blocked then
    delete from public.user_blocks where blocker_id = v_uid and blocked_id = p_user_id;
    return;
  end if;
  if not exists (select 1 from public.profiles p where p.id = p_user_id) then
    perform private.raise_error('not_found', 'Üye bulunamadı.', 'PT404');
  end if;
  perform private.enforce_rate_limit('block_user', 'block_daily_limit', 100, interval '1 day');
  insert into public.user_blocks (blocker_id, blocked_id) values (v_uid, p_user_id)
  on conflict do nothing;
end
$$;

create or replace function public.my_blocked_users()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.profile_card_json(b.blocked_id) order by b.created_at desc), '[]'::jsonb)
  from (select * from public.user_blocks x where x.blocker_id = (select auth.uid())
        order by x.created_at desc limit 200) b
$$;

comment on function public.block_user(uuid, boolean) is 'Üyeyi engeller (p_blocked = false ise engeli kaldırır).';
comment on function public.my_blocked_users() is 'Engellediğim üyeler.';

-- ════════════════════════════════════════════════════════════════════════════
--  RPC — doğrulama
-- ════════════════════════════════════════════════════════════════════════════
create or replace function private.verification_json(v public.verification_requests)
returns jsonb
language sql
stable
as $$
  select jsonb_build_object(
    'id', v.id, 'type', v.type, 'status', v.status, 'document_path', v.document_path,
    'note', v.note, 'reject_reason', v.reject_reason,
    'created_at', v.created_at, 'reviewed_at', v.reviewed_at)
$$;

create or replace function public.submit_verification(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_type public.verification_type := private.arg_enum(p, 'type', 'Doğrulama türü', 'public.verification_type', true);
  v_path text := private.check_own_path(p ->> 'document_path', v_uid);
  v_row public.verification_requests;
begin
  if v_type = 'phone' then
    perform private.raise_error('invalid_type', 'Telefon, SMS koduyla doğrulanır; belge gerekmez.');
  end if;
  if v_path is null then
    perform private.raise_error('missing_field', 'Belge yüklemelisiniz.');
  end if;
  perform private.enforce_rate_limit('verification', 'verification_daily_limit', 10, interval '1 day');

  if exists (select 1 from public.verification_requests r
             where r.user_id = v_uid and r.type = v_type and r.status = 'pending') then
    perform private.raise_error('already_pending', 'Bu belge için başvurunuz zaten inceleniyor.');
  end if;
  if exists (select 1 from public.verification_requests r
             where r.user_id = v_uid and r.type = v_type and r.status = 'approved') then
    perform private.raise_error('already_approved', 'Bu doğrulama zaten onaylanmış.');
  end if;

  insert into public.verification_requests (user_id, type, document_path, note)
  values (v_uid, v_type, v_path, private.arg_text(p, 'note', 'Not', 1000))
  returning * into v_row;
  return private.verification_json(v_row);
exception when unique_violation then
  perform private.raise_error('already_pending', 'Bu belge için başvurunuz zaten inceleniyor.');
end
$$;

comment on function public.submit_verification(jsonb) is
  'Rozet başvurusu: {type, document_path (verification-docs kovasında kendi klasörü), note}. Hatalar: already_pending, already_approved, invalid_file_path.';

-- Geçerli kullanıcının rozet durumu (her doğrulama türü için tek satır).
create or replace function public.my_verifications()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'type', t.type,
      'status', case
        when t.type = 'phone' then case when p.phone_verified then 'approved' else 'none' end
        else coalesce(r.status::text, 'none') end,
      'reject_reason', r.reject_reason,
      'updated_at', r.updated_at) order by t.ord), '[]'::jsonb)
  from unnest(enum_range(null::public.verification_type)) with ordinality as t(type, ord)
  join public.profiles p on p.id = (select auth.uid())
  left join lateral (
    select v.status, v.reject_reason, v.updated_at
    from public.verification_requests v
    where v.user_id = p.id and v.type = t.type
    order by (v.status = 'approved') desc, v.created_at desc
    limit 1
  ) r on true
$$;

comment on function public.my_verifications() is
  'Her doğrulama türünün durumu: [{type, status (none / pending / approved / rejected), reject_reason, updated_at}].';

-- Personel: bekleyen başvurular (eskiden yeniye).
create or replace function public.list_verification_requests(
  p_status public.verification_status default 'pending',
  p_page integer default 1,
  p_page_size integer default 20
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_size integer := least(greatest(coalesce(p_page_size, 20), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_total integer;
  v_items jsonb;
begin
  perform private.require_staff();
  select count(*) into v_total from (
    select 1 from public.verification_requests r where r.status = p_status limit 10001) t;
  select coalesce(jsonb_agg(private.verification_json(r)
           || jsonb_build_object('user', private.profile_card_json(r.user_id),
                'full_name', (select pp.full_name from public.profile_private pp where pp.user_id = r.user_id))
           order by r.created_at), '[]'::jsonb)
  into v_items
  from (select * from public.verification_requests x where x.status = p_status
        order by x.created_at limit v_size offset (v_page - 1) * v_size) r;
  return jsonb_build_object('items', v_items, 'total', least(v_total, 10000),
    'total_capped', v_total > 10000, 'page', v_page, 'page_size', v_size);
end
$$;

comment on function public.list_verification_requests(public.verification_status, integer, integer) is
  'PERSONEL: doğrulama başvuruları (başvuranın özeti ve yasal adıyla).';

-- Personel: başvuruyu sonuçlandırır ve rozeti işler.
create or replace function public.review_verification(
  p_request_id uuid,
  p_approve boolean,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_staff();
  v_req public.verification_requests;
  v_label text;
begin
  select * into v_req from public.verification_requests where id = p_request_id for update;
  if not found then
    perform private.raise_error('not_found', 'Başvuru bulunamadı.', 'PT404');
  end if;
  if v_req.status <> 'pending' then
    perform private.raise_error('already_reviewed', 'Bu başvuru daha önce sonuçlandırılmış.');
  end if;
  if not p_approve and nullif(btrim(p_reason), '') is null then
    perform private.raise_error('missing_field', 'Ret gerekçesi zorunludur.');
  end if;

  update public.verification_requests
  set status = case when p_approve then 'approved' else 'rejected' end::public.verification_status,
      reject_reason = case when p_approve then null else left(btrim(p_reason), 500) end,
      reviewed_by = v_uid,
      reviewed_at = now()
  where id = p_request_id
  returning * into v_req;

  if p_approve then
    update public.profiles
    set identity_verified = identity_verified or v_req.type = 'identity',
        cks_verified = cks_verified or v_req.type = 'cks',
        vet_verified = vet_verified or v_req.type = 'vet_diploma',
        professional_verified = professional_verified
          or v_req.type in ('vet_diploma', 'company', 'vehicle_permit')
    where id = v_req.user_id;

    if v_req.type = 'company' then
      update public.organizations set verified = true
      where owner_id = v_req.user_id and deleted_at is null;
    elsif v_req.type = 'vet_diploma' then
      update public.listing_vet lv set license_verified = true
      from public.listings l where l.id = lv.listing_id and l.owner_id = v_req.user_id;
    end if;
  end if;

  v_label := case v_req.type
    when 'identity' then 'Kimlik' when 'cks' then 'ÇKS' when 'vet_diploma' then 'Veteriner diploması'
    when 'company' then 'İşletme belgesi' when 'vehicle_permit' then 'Taşıma yetki belgesi' else 'Telefon' end;
  perform private.notify(v_req.user_id, 'system',
    case when p_approve then 'verification.approved' else 'verification.rejected' end,
    case when p_approve then v_label || ' doğrulaman onaylandı' else v_label || ' doğrulaman reddedildi' end,
    case when p_approve then 'Rozetin profilinde ve ilanlarında görünüyor.' else v_req.reject_reason end,
    '{"route": "/guven-sistemi"}'::jsonb);
  perform private.audit(case when p_approve then 'verification_approve' else 'verification_reject' end,
    'verification_requests', v_req.id::text, jsonb_build_object('type', v_req.type, 'user_id', v_req.user_id));
  return private.verification_json(v_req);
end
$$;

comment on function public.review_verification(uuid, boolean, text) is
  'PERSONEL: başvuruyu onaylar / reddeder (rette gerekçe zorunlu); onayda profil rozetini, şirket ise kurumun, veteriner ise ilanlarının rozetini işler ve üyeye bildirim gönderir.';

-- ════════════════════════════════════════════════════════════════════════════
--  Hesap kapatma (KVKK)
-- ════════════════════════════════════════════════════════════════════════════
-- Kişisel veri silinir / anonimleştirilir. Karşı tarafı ilgilendiren kayıtlar
-- (mesaj, teklif, emanet, uyuşmazlık) "Ayrılmış üye" adıyla kalır.
create or replace function private.close_account(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_table text;
begin
  update public.listings set status = 'archived', deleted_at = now()
  where owner_id = p_user_id and deleted_at is null;
  delete from public.organization_members where user_id = p_user_id and role <> 'owner';
  update public.organizations set deleted_at = now() where owner_id = p_user_id and deleted_at is null;
  delete from public.user_blocks where blocker_id = p_user_id;
  delete from public.verification_requests where user_id = p_user_id;
  delete from private.staff where user_id = p_user_id;
  perform private.purge_user_data(p_user_id); -- diğer modüllerdeki kişisel kayıtlar (18)

  update public.profiles
  set display_name = 'Ayrılmış üye', avatar_path = null, bio = null,
      lat = null, lng = null, organization_id = null, last_seen_at = null,
      phone_verified = false, identity_verified = false, cks_verified = false,
      professional_verified = false, vet_verified = false, deleted_at = now()
  where id = p_user_id;
  update public.profile_private
  set full_name = null, phone = null, email = null, marketing_consent = false,
      show_phone_on_listings = false,
      notify_messages = false, notify_offers = false, notify_listing_updates = false,
      notify_price_drops = false, notify_reminders = false, notify_appointments = false,
      notify_campaigns = false
  where user_id = p_user_id;

  -- Auth kaydı: oturumlar düşer, giriş bilgisi silinir; aynı e-posta / telefonla
  -- ileride yeni hesap açılabilir.
  foreach v_table in array array['auth.sessions', 'auth.identities', 'auth.mfa_factors', 'auth.one_time_tokens'] loop
    if to_regclass(v_table) is not null then
      execute format('delete from %s where user_id = $1', v_table) using p_user_id;
    end if;
  end loop;
  update auth.users
  set email = null, phone = null, encrypted_password = null,
      raw_user_meta_data = '{}'::jsonb, deleted_at = now()
  where id = p_user_id;
end
$$;

create or replace function public.delete_my_account(p_confirm text)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  if private.tr_normalize(coalesce(p_confirm, '')) <> 'hesabimi sil' then
    perform private.raise_error('invalid_confirm', 'Onaylamak için "Hesabımı sil" yazmalısınız.');
  end if;
  if exists (
    select 1 from public.organizations o
    join public.organization_members m on m.organization_id = o.id and m.user_id <> v_uid
    where o.owner_id = v_uid and o.deleted_at is null
  ) then
    perform private.raise_error('organization_has_members',
      'Kurumunuzda başka üyeler var. Önce üyeleri çıkarmalı veya kurumu devretmelisiniz.');
  end if;
  perform private.close_account(v_uid);
end
$$;

comment on function private.close_account(uuid) is
  'Hesabı kapatır: ilanları arşivler, kişisel veriyi siler, profili "Ayrılmış üye" yapar, giriş bilgisini kaldırır.';
comment on function public.delete_my_account(text) is
  'KVKK: hesabı kalıcı olarak kapatır. p_confirm = "Hesabımı sil". Hatalar: invalid_confirm, organization_has_members.';

revoke execute on function
  public.my_account(), public.update_my_profile(jsonb), public.update_my_settings(jsonb),
  public.record_kvkk_consent(text, boolean), public.touch_last_seen(), public.get_public_profile(uuid),
  public.block_user(uuid, boolean), public.my_blocked_users(),
  public.submit_verification(jsonb), public.my_verifications(),
  public.list_verification_requests(public.verification_status, integer, integer),
  public.review_verification(uuid, boolean, text), public.delete_my_account(text)
from public, anon;
grant execute on function
  public.my_account(), public.update_my_profile(jsonb), public.update_my_settings(jsonb),
  public.record_kvkk_consent(text, boolean), public.touch_last_seen(), public.get_public_profile(uuid),
  public.block_user(uuid, boolean), public.my_blocked_users(),
  public.submit_verification(jsonb), public.my_verifications(),
  public.list_verification_requests(public.verification_status, integer, integer),
  public.review_verification(uuid, boolean, text), public.delete_my_account(text)
to authenticated, service_role;
grant execute on function public.get_public_profile(uuid) to anon;
