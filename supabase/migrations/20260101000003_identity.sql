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
  avatar_url text,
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
comment on column public.profile_private.notify_reminders is 'Bildirim tercihi: aşı / randevu hatırlatmaları.';

create trigger profile_private_set_updated_at
  before update on public.profile_private
  for each row execute function private.set_updated_at();

-- ── Kurumlar ───────────────────────────────────────────────────────────────
create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 120),
  slug text not null unique,
  type public.organization_type not null,
  logo_url text,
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

-- ════════════════════════════════════════════════════════════════════════════
--  RLS
-- ════════════════════════════════════════════════════════════════════════════
alter table public.profiles enable row level security;
alter table public.profile_private enable row level security;
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.verification_requests enable row level security;
alter table public.user_blocks enable row level security;

-- profiles: herkes okur (kapatılmış hesaplar hariç); sahibi yalnızca zararsız
-- sütunları günceller (sütun yetkileri aşağıda). INSERT/DELETE yok: satırı
-- auth.users tetikleyicisi açar, auth.users silinince kendiliğinden gider.
create policy profiles_select_public on public.profiles
  for select to anon, authenticated
  using (deleted_at is null or id = (select auth.uid()) or (select private.is_staff()));

create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

revoke insert, update, delete, truncate, references, trigger on public.profiles from anon, authenticated;
grant update (role, display_name, avatar_url, bio, province_id, district_id, lat, lng)
  on public.profiles to authenticated;

-- profile_private: yalnızca sahibi (ve personel) okur.
create policy profile_private_select_own on public.profile_private
  for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_staff()));

create policy profile_private_update_own on public.profile_private
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

revoke all on public.profile_private from anon;
revoke insert, update, delete, truncate, references, trigger on public.profile_private from authenticated;
grant update (
  full_name, marketing_consent, show_phone_on_listings,
  notify_messages, notify_offers, notify_listing_updates,
  notify_price_drops, notify_reminders, notify_campaigns
) on public.profile_private to authenticated;

-- organizations: herkes okur; giriş yapan açar; sahibi / yöneticisi günceller.
create policy organizations_select_public on public.organizations
  for select to anon, authenticated
  using (deleted_at is null or owner_id = (select auth.uid()) or (select private.is_staff()));

create policy organizations_insert_own on public.organizations
  for insert to authenticated
  with check (owner_id = (select auth.uid()));

create policy organizations_update_admins on public.organizations
  for update to authenticated
  using (owner_id = (select auth.uid()) or (select private.org_role(id)) in ('owner', 'admin'))
  with check (owner_id = (select auth.uid()) or (select private.org_role(id)) in ('owner', 'admin'));

revoke insert, update, delete, truncate, references, trigger on public.organizations from anon, authenticated;
grant insert (name, type, logo_url, description, province_id, district_id, lat, lng, owner_id)
  on public.organizations to authenticated;
grant update (name, logo_url, description, province_id, district_id, lat, lng, deleted_at)
  on public.organizations to authenticated;

-- organization_members: üyeler birbirini görür; sahibi / yöneticisi yönetir.
create policy organization_members_select on public.organization_members
  for select to authenticated
  using (user_id = (select auth.uid())
         or (select private.org_role(organization_id)) is not null
         or (select private.is_staff()));

create policy organization_members_insert on public.organization_members
  for insert to authenticated
  with check ((select private.org_role(organization_id)) in ('owner', 'admin') and role <> 'owner');

create policy organization_members_update on public.organization_members
  for update to authenticated
  using ((select private.org_role(organization_id)) in ('owner', 'admin') and role <> 'owner')
  with check ((select private.org_role(organization_id)) in ('owner', 'admin') and role <> 'owner');

create policy organization_members_delete on public.organization_members
  for delete to authenticated
  using (role <> 'owner'
         and (user_id = (select auth.uid())
              or (select private.org_role(organization_id)) in ('owner', 'admin')));

revoke all on public.organization_members from anon;
revoke truncate, references, trigger on public.organization_members from authenticated;

-- verification_requests: sahibi başvurur ve kendi başvurularını görür.
create policy verification_requests_select on public.verification_requests
  for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_staff()));

create policy verification_requests_insert_own on public.verification_requests
  for insert to authenticated
  with check (user_id = (select auth.uid()) and status = 'pending');

revoke all on public.verification_requests from anon;
revoke insert, update, delete, truncate, references, trigger on public.verification_requests from authenticated;
grant insert (type, document_path, note) on public.verification_requests to authenticated;

-- user_blocks: yalnızca engelleyen görür / yönetir.
create policy user_blocks_select_own on public.user_blocks
  for select to authenticated using (blocker_id = (select auth.uid()));
create policy user_blocks_insert_own on public.user_blocks
  for insert to authenticated with check (blocker_id = (select auth.uid()));
create policy user_blocks_delete_own on public.user_blocks
  for delete to authenticated using (blocker_id = (select auth.uid()));

revoke all on public.user_blocks from anon;
revoke update, truncate, references, trigger on public.user_blocks from authenticated;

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
-- kvkk_version, marketing_consent (bool), province_id, district_id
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
    new.id, v_full_name, new.phone, new.email,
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
    set phone = new.phone, email = new.email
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
--  RPC
-- ════════════════════════════════════════════════════════════════════════════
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

-- Personel: doğrulama başvurusunu sonuçlandırır ve rozeti işler.
create or replace function public.review_verification(
  p_request_id uuid,
  p_approve boolean,
  p_reason text default null
)
returns public.verification_requests
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_req public.verification_requests;
begin
  if not private.is_staff() then
    perform private.raise_error('forbidden', 'Bu işlem yalnızca personel tarafından yapılabilir.', '42501');
  end if;

  select * into v_req from public.verification_requests where id = p_request_id for update;
  if not found then
    perform private.raise_error('not_found', 'Başvuru bulunamadı.', 'P0002');
  end if;
  if v_req.status <> 'pending' then
    perform private.raise_error('already_reviewed', 'Bu başvuru daha önce sonuçlandırılmış.');
  end if;

  update public.verification_requests
  set status = case when p_approve then 'approved' else 'rejected' end::public.verification_status,
      reject_reason = case when p_approve then null else left(p_reason, 500) end,
      reviewed_by = v_uid,
      reviewed_at = now()
  where id = p_request_id
  returning * into v_req;

  if p_approve then
    update public.profiles
    set identity_verified = identity_verified or v_req.type = 'identity',
        cks_verified = cks_verified or v_req.type = 'cks',
        professional_verified = professional_verified
          or v_req.type in ('vet_diploma', 'company', 'vehicle_permit')
    where id = v_req.user_id;

    if v_req.type = 'company' then
      update public.organizations set verified = true
      where owner_id = v_req.user_id and deleted_at is null;
    end if;
  end if;

  return v_req;
end
$$;

comment on function public.review_verification(uuid, boolean, text) is
  'PERSONEL: doğrulama başvurusunu onaylar / reddeder; onayda ilgili profil rozetini (ve şirket ise kurumun verified alanını) işler.';

-- Geçerli kullanıcının rozet durumu (her doğrulama türü için tek satır).
create or replace function public.my_verifications()
returns table (type public.verification_type, status public.verification_status, reject_reason text, updated_at timestamptz)
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select t.type,
         case
           when t.type = 'phone' then
             case when p.phone_verified then 'approved' else 'none' end::public.verification_status
           else coalesce(r.status, 'none'::public.verification_status)
         end,
         r.reject_reason,
         r.updated_at
  from unnest(enum_range(null::public.verification_type)) as t(type)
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
  'Geçerli kullanıcı için her doğrulama türünün durumu (none / pending / approved / rejected).';

revoke execute on function
  public.record_kvkk_consent(text, boolean),
  public.touch_last_seen(),
  public.review_verification(uuid, boolean, text),
  public.my_verifications()
from public, anon;
grant execute on function
  public.record_kvkk_consent(text, boolean),
  public.touch_last_seen(),
  public.review_verification(uuid, boolean, text),
  public.my_verifications()
to authenticated, service_role;
