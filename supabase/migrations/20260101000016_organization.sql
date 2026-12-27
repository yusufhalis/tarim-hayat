-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 16 — Kurumsal panel
--
--  Kurum kaydı (03_identity'deki tablolar), ekip ve yetkiler, davetler, toplu ilan yükleme.
--  Yetkiler:  owner / admin → kurum bilgisi ve ekip   ·   editor → kurumun ilanları   ·   viewer → yalnızca görür
--  Davet, gizli bağlantıyla kabul edilir: /kurumsal?davet=<token>
-- ════════════════════════════════════════════════════════════════════════════

create type public.invite_status as enum ('pending', 'accepted', 'declined', 'cancelled');

create table public.organization_invites (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete cascade,
  token uuid not null unique default gen_random_uuid(),
  email text not null check (email = lower(email) and char_length(email) <= 160),
  name text check (name is null or char_length(name) <= 120),
  role public.org_member_role not null default 'viewer' check (role <> 'owner'),
  status public.invite_status not null default 'pending',
  invited_by uuid not null references public.profiles (id) on delete cascade,
  accepted_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '14 days'
);
comment on table public.organization_invites is 'Ekip davetleri. token yalnızca daveti gönderen yöneticilere ve davet bildirimine yazılır.';
create unique index organization_invites_pending_idx on public.organization_invites (organization_id, email) where status = 'pending';
create index organization_invites_invited_by_idx on public.organization_invites (invited_by);
create index organization_invites_accepted_by_idx on public.organization_invites (accepted_by) where accepted_by is not null;

create table public.import_jobs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  organization_id uuid references public.organizations (id) on delete set null,
  file_name text not null check (char_length(file_name) between 1 and 200),
  total_rows integer not null check (total_rows between 1 and 1000),
  imported_count integer not null default 0,
  failed_count integer not null default 0,
  errors jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.import_jobs is 'Toplu ilan yükleme geçmişi. Satırlar taslak ilan olur; hatalı satırlar errors içindedir.';
create index import_jobs_user_idx on public.import_jobs (user_id, created_at desc);
create index import_jobs_organization_idx on public.import_jobs (organization_id, created_at desc) where organization_id is not null;
create trigger import_jobs_set_updated_at before update on public.import_jobs for each row execute function private.set_updated_at();

select private.lock_tables('public.organization_invites', 'public.import_jobs');

-- ── Yetki ──────────────────────────────────────────────────────────────────
create or replace function private.require_org(p_manage boolean default false)
returns public.organizations
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.organizations;
begin
  select org.* into o from public.profiles p join public.organizations org on org.id = p.organization_id
  where p.id = private.require_active_user() and org.deleted_at is null;
  if not found then
    perform private.raise_error('no_organization', 'Önce kurumsal hesabını oluşturmalısın.', 'PT404');
  end if;
  if p_manage and private.org_role(o.id) not in ('owner', 'admin') then
    perform private.raise_error('forbidden', 'Bu işlem için yönetici yetkisi gerekir.', '42501');
  end if;
  return o;
end
$$;

create or replace function private.import_job_json(j public.import_jobs)
returns jsonb
language sql
stable
as $$
  select to_jsonb(j) - 'user_id' - 'organization_id' - 'updated_at'
    || jsonb_build_object('done', j.imported_count + j.failed_count >= j.total_rows, 'ok', j.failed_count = 0)
$$;

-- Yayındaki ilan sayısının 30 gün önceki hâli (kurumsal panelde değişim yüzdesi)
create or replace function private.org_live_count(p_org uuid, p_at timestamptz)
returns integer
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select count(*)::integer from public.listings l
  where l.organization_id = p_org and l.published_at <= p_at and (l.closed_at is null or l.closed_at > p_at)
    and (l.closed_at is not null or l.status in ('active', 'reserved'))
$$;

create or replace function public.my_organization()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  o public.organizations;
  v_role public.org_member_role;
  v_month timestamptz := date_trunc('month', now() at time zone 'Europe/Istanbul') at time zone 'Europe/Istanbul';
  v_live integer;
  v_sales numeric;
  v_sales_prev numeric;
begin
  select org.* into o from public.profiles p join public.organizations org on org.id = p.organization_id
  where p.id = v_uid and org.deleted_at is null;
  if not found then
    return null;
  end if;
  v_role := private.org_role(o.id);
  v_live := private.org_live_count(o.id, now());
  select coalesce(sum(l.sold_price) filter (where l.sold_at >= v_month), 0),
         coalesce(sum(l.sold_price) filter (where l.sold_at < v_month and l.sold_at < v_month - interval '1 month' + (now() - v_month)), 0)
  into v_sales, v_sales_prev
  from public.listings l where l.organization_id = o.id and l.sold_at >= v_month - interval '1 month';

  return jsonb_build_object(
    'id', o.id, 'name', o.name, 'slug', o.slug, 'type', o.type, 'logo_path', o.logo_path, 'description', o.description,
    'place', private.place_json(o.province_id, o.district_id), 'verified', o.verified, 'my_role', v_role, 'created_at', o.created_at,
    'stats', jsonb_build_object(
      'live_listings', v_live,
      'live_delta_pct', private.delta_pct(v_live, private.org_live_count(o.id, now() - interval '30 days')),
      'monthly_sales', v_sales,
      'sales_delta_pct', private.delta_pct(v_sales, v_sales_prev),
      'pending_offers', (select count(*) from public.offers f join public.listings l on l.id = f.listing_id
                         where l.organization_id = o.id and f.status = 'pending' and f.recipient_id = l.owner_id),
      'member_count', (select count(*) from public.organization_members m where m.organization_id = o.id),
      'views_30d', private.owner_views(null, o.id, private.today() - 29, private.today())),
    'members', (select coalesce(jsonb_agg(jsonb_build_object('user', private.profile_card_json(m.user_id), 'role', m.role,
                   'joined_at', m.created_at, 'is_me', m.user_id = v_uid) order by m.role, m.created_at), '[]'::jsonb)
                from public.organization_members m where m.organization_id = o.id),
    'invites', case when v_role in ('owner', 'admin') then (
        select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'token', i.token, 'email', i.email, 'name', i.name, 'role', i.role,
                 'created_at', i.created_at, 'expires_at', i.expires_at, 'expired', i.expires_at < now()) order by i.created_at desc), '[]'::jsonb)
        from public.organization_invites i where i.organization_id = o.id and i.status = 'pending') else '[]'::jsonb end,
    'imports', (select coalesce(jsonb_agg(private.import_job_json(j) order by j.created_at desc), '[]'::jsonb)
                from (select * from public.import_jobs x where x.organization_id = o.id order by x.created_at desc limit 10) j));
end
$$;

-- {name, type, description?, logo_path?, province_id?, district_id?} — kurum yoksa açar, varsa günceller.
create or replace function public.save_organization(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.organizations;
  v_province integer := private.arg_int(p, 'province_id', 'İl', 1, 81);
  v_district integer := private.arg_int(p, 'district_id', 'İlçe', 1, 9999999);
begin
  perform private.check_place(v_province, v_district);
  if not exists (select 1 from public.profiles pr where pr.id = v_uid and pr.organization_id is not null) then
    insert into public.organizations (name, slug, type, description, logo_path, province_id, district_id, owner_id)
    values (private.arg_text(p, 'name', 'Kurum adı', 120, true, 2), '', private.arg_enum(p, 'type', 'Kurum türü', 'public.organization_type', true)::public.organization_type,
            private.arg_text(p, 'description', 'Açıklama', 2000), private.check_own_path(p ->> 'logo_path', v_uid), v_province, v_district, v_uid)
    returning * into o;
    -- Bundan sonra verilecek ilanlar gibi mevcut ilanlar da kuruma bağlanır.
    update public.listings set organization_id = o.id where owner_id = v_uid and organization_id is null and deleted_at is null;
  else
    o := private.require_org(true);
    update public.organizations x set
      name = coalesce(private.arg_text(p, 'name', 'Kurum adı', 120, false, 2), x.name),
      type = coalesce(private.arg_enum(p, 'type', 'Kurum türü', 'public.organization_type')::public.organization_type, x.type),
      description = case when p ? 'description' then private.arg_text(p, 'description', 'Açıklama', 2000) else x.description end,
      logo_path = case when p ? 'logo_path' then private.check_own_path(p ->> 'logo_path', v_uid) else x.logo_path end,
      province_id = case when p ? 'province_id' then v_province else x.province_id end,
      district_id = case when p ? 'province_id' then v_district else x.district_id end
    where x.id = o.id;
  end if;
  return public.my_organization();
end
$$;

-- ── Davetler ───────────────────────────────────────────────────────────────
-- {email, name?, role: admin | editor | viewer}. Bağlantı yanıttaki token ile paylaşılır.
create or replace function public.invite_member(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.organizations := private.require_org(true);
  v_email text := lower(private.arg_text(p, 'email', 'E-posta', 160, true, 5));
  v_role public.org_member_role := coalesce(private.arg_enum(p, 'role', 'Yetki', 'public.org_member_role'), 'viewer');
  v_user uuid;
  i public.organization_invites;
begin
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    perform private.raise_error('invalid_email', 'Geçerli bir e-posta yaz.');
  end if;
  if v_role = 'owner' then
    perform private.raise_error('invalid_role', 'Sahiplik davetle verilemez.');
  end if;
  if exists (select 1 from public.organization_members m join public.profile_private a on a.user_id = m.user_id
             where m.organization_id = o.id and lower(a.email) = v_email) then
    perform private.raise_error('already_member', 'Bu kişi zaten ekibinde.');
  end if;
  perform private.enforce_rate_limit('org_invite', 'org_invite_daily_limit', 30, interval '1 day');
  insert into public.organization_invites (organization_id, email, name, role, invited_by)
  values (o.id, v_email, private.arg_text(p, 'name', 'Ad soyad', 120), v_role, v_uid)
  on conflict (organization_id, email) where status = 'pending'
  do update set role = excluded.role, name = coalesce(excluded.name, organization_invites.name), expires_at = excluded.expires_at
  returning * into i;
  -- Üye zaten kayıtlıysa bildirim de gider.
  select a.user_id into v_user from public.profile_private a join auth.users u on u.id = a.user_id
  where lower(a.email) = v_email and u.email_confirmed_at is not null limit 1;
  if v_user is not null then
    perform private.notify(v_user, 'system', 'org.invite', o.name || ' seni ekibine davet etti', 'Daveti görmek için dokun.',
      jsonb_build_object('route', '/kurumsal?davet=' || i.token), v_uid, 'org.invite:' || i.id || ':' || i.expires_at::date);
  end if;
  return jsonb_build_object('id', i.id, 'token', i.token, 'email', i.email, 'role', i.role, 'expires_at', i.expires_at, 'notified', v_user is not null);
end
$$;

create or replace function public.get_invite(p_token uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v jsonb;
begin
  select jsonb_build_object('organization_name', o.name, 'organization_type', o.type, 'role', i.role,
           'inviter', (select p.display_name from public.profiles p where p.id = i.invited_by), 'expires_at', i.expires_at) into v
  from public.organization_invites i join public.organizations o on o.id = i.organization_id and o.deleted_at is null
  where i.token = p_token and i.status = 'pending' and i.expires_at > now();
  if not found then
    perform private.raise_error('invite_invalid', 'Bu davet kullanılmış, iptal edilmiş ya da süresi dolmuş.', 'PT404');
  end if;
  return v;
end
$$;

create or replace function public.respond_invite(p_token uuid, p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  i public.organization_invites;
begin
  select * into i from public.organization_invites x where x.token = p_token and x.status = 'pending' and x.expires_at > now() for update;
  if not found then
    perform private.raise_error('invite_invalid', 'Bu davet kullanılmış, iptal edilmiş ya da süresi dolmuş.', 'PT404');
  end if;
  if p_accept and exists (select 1 from public.profiles p where p.id = v_uid and p.organization_id is not null) then
    perform private.raise_error('already_member', 'Zaten bir kuruma bağlısın. Önce o kurumdan ayrılmalısın.');
  end if;
  update public.organization_invites set status = case when p_accept then 'accepted' else 'declined' end::public.invite_status,
    accepted_by = case when p_accept then v_uid end where id = i.id;
  if p_accept then
    insert into public.organization_members (organization_id, user_id, role) values (i.organization_id, v_uid, i.role)
    on conflict (organization_id, user_id) do update set role = excluded.role;
    update public.profiles set organization_id = i.organization_id where id = v_uid;
    perform private.notify(i.invited_by, 'system', 'org.joined', (select p.display_name from public.profiles p where p.id = v_uid) || ' ekibine katıldı',
      null, '{"route": "/kurumsal"}', v_uid, 'org.joined:' || i.id);
    return public.my_organization();
  end if;
  return null;
end
$$;

create or replace function public.cancel_invite(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.organizations := private.require_org(true);
begin
  update public.organization_invites set status = 'cancelled' where id = p_id and organization_id = o.id and status = 'pending';
end
$$;

create or replace function public.set_member_role(p_user_id uuid, p_role public.org_member_role)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.organizations := private.require_org(true);
begin
  if p_user_id = o.owner_id or p_role = 'owner' then
    perform private.raise_error('invalid_role', 'Kurum sahibinin yetkisi değiştirilemez.');
  end if;
  update public.organization_members set role = p_role where organization_id = o.id and user_id = p_user_id;
  if not found then
    perform private.raise_error('not_found', 'Ekip üyesi bulunamadı.', 'PT404');
  end if;
end
$$;

-- Yönetici bir üyeyi çıkarır; üye kendini çıkararak ayrılır. Sahip ayrılamaz.
create or replace function public.remove_member(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.organizations := private.require_org(p_user_id <> v_uid);
begin
  if p_user_id = o.owner_id then
    perform private.raise_error('invalid_role', 'Kurum sahibi ekipten çıkarılamaz.');
  end if;
  delete from public.organization_members where organization_id = o.id and user_id = p_user_id;
  if not found then
    perform private.raise_error('not_found', 'Ekip üyesi bulunamadı.', 'PT404');
  end if;
  update public.profiles set organization_id = null where id = p_user_id and organization_id = o.id;
end
$$;

-- ── Toplu ilan yükleme ─────────────────────────────────────────────────────
-- Tabloda hayvan türü sütunu yoksa başlıktan tahmin edilir (taslak; kullanıcı yayınlamadan görür).
create or replace function private.guess_species(p_title text)
returns text
language sql
immutable
as $$
  select case
    when t ~ '\m(koyun|kuzu|koc|toklu|sisek|marya|merinos|akkaraman|ivesi)' then 'sheep'
    when t ~ '\m(keci|oglak|teke|saanen)' then 'goat'
    when t ~ '\m(manda|malak)' then 'buffalo'
    else 'cattle' end
  from (select private.search_normalize(p_title) as t) x
$$;

-- {job_id?, file_name, total_rows, kind (varsayılan tür),
--  rows: [{row, title, price?, province, district?, kind?, price_unit?, description?, details?}]}
-- En çok 100 satır; büyük dosya aynı job_id ile parça parça gönderilir. Her satır TASLAK ilan olur.
create or replace function public.import_listings(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.organizations := private.require_org();
  v_job uuid := private.arg_uuid(p, 'job_id', 'Yükleme');
  v_rows jsonb := p -> 'rows';
  j public.import_jobs;
  r jsonb;
  v_province integer;
  v_district integer;
  v_errors jsonb := '[]'::jsonb;
  v_ok integer := 0;
  v_kind text;
  v_message text;
  v_code text;
begin
  if private.org_role(o.id) not in ('owner', 'admin', 'editor') then
    perform private.raise_error('forbidden', 'İlan yüklemek için editör yetkisi gerekir.', '42501');
  end if;
  if jsonb_typeof(v_rows) is distinct from 'array' or jsonb_array_length(v_rows) not between 1 and 100 then
    perform private.raise_error('invalid_payload', 'Bir seferde 1 ile 100 arası satır gönderilebilir.');
  end if;
  if v_job is null then
    if (select coalesce(sum(x.total_rows), 0) from public.import_jobs x where x.organization_id = o.id and x.created_at > now() - interval '24 hours')
         + private.arg_int(p, 'total_rows', 'Satır sayısı', 1, 1000, true) > private.setting_int('import_daily_rows', 1000) then
      perform private.raise_error('rate_limited', 'Günlük toplu yükleme sınırına ulaştın.');
    end if;
    insert into public.import_jobs (user_id, organization_id, file_name, total_rows)
    values (v_uid, o.id, private.arg_text(p, 'file_name', 'Dosya adı', 200, true), private.arg_int(p, 'total_rows', 'Satır sayısı', 1, 1000, true))
    returning * into j;
  else
    select * into j from public.import_jobs x where x.id = v_job and x.user_id = v_uid for update;
    if not found or j.imported_count + j.failed_count + jsonb_array_length(v_rows) > j.total_rows then
      perform private.raise_error('not_found', 'Yükleme bulunamadı ya da tamamlanmış.', 'PT404');
    end if;
  end if;

  perform set_config('th.bulk_import', 'on', true);
  for r in select x from jsonb_array_elements(v_rows) x loop
    begin
      select pr.id into v_province from public.provinces pr
      where private.search_normalize(pr.name) = private.search_normalize(r ->> 'province') or pr.id::text = btrim(r ->> 'province');
      if v_province is null then
        perform private.raise_error('invalid_place', 'İl bulunamadı.');
      end if;
      v_district := null;
      if nullif(btrim(r ->> 'district'), '') is not null then
        select d.id into v_district from public.districts d
        where d.province_id = v_province and private.search_normalize(d.name) = private.search_normalize(r ->> 'district');
        if v_district is null then
          perform private.raise_error('invalid_place', 'İlçe bulunamadı.');
        end if;
      end if;
      v_kind := coalesce(nullif(r ->> 'kind', ''), p ->> 'kind', 'animal');
      if v_kind = 'animal' and r #>> '{details,species}' is null then
        r := r || jsonb_build_object('details', coalesce(nullif(r -> 'details', 'null'), '{}') || jsonb_build_object('species', private.guess_species(r ->> 'title')));
      end if;
      perform private.insert_listing(
        (r - 'row' - 'province' - 'district' - 'client_id' - 'photos') || jsonb_build_object(
          'kind', v_kind, 'as_draft', true, 'province_id', v_province, 'district_id', v_district), v_uid);
      v_ok := v_ok + 1;
    exception when others then
      get stacked diagnostics v_code = message_text, v_message = pg_exception_detail;
      v_errors := v_errors || jsonb_build_object('row', r -> 'row', 'title', left(r ->> 'title', 80),
        'message', coalesce(nullif(v_message, ''), 'Satır okunamadı.'));
    end;
  end loop;
  perform set_config('th.bulk_import', '', true);

  update public.import_jobs set imported_count = imported_count + v_ok, failed_count = failed_count + jsonb_array_length(v_errors),
    errors = (select coalesce(jsonb_agg(e), '[]'::jsonb) from (select e from jsonb_array_elements(errors || v_errors) e limit 100) t)
  where id = j.id returning * into j;
  return private.import_job_json(j);
end
$$;

comment on function public.my_organization() is 'Kurumsal panel: bilgiler, istatistikler, ekip, bekleyen davetler, son yüklemeler. Kurumu yoksa null.';
comment on function public.save_organization(jsonb) is 'Kurum açar ya da (sahip / yönetici) bilgilerini günceller.';
comment on function public.invite_member(jsonb) is 'Ekip daveti; dönen token ile /kurumsal?davet=<token> bağlantısı paylaşılır. Hatalar: already_member, invalid_email.';
comment on function public.respond_invite(uuid, boolean) is 'Daveti kabul / ret. Hatalar: invite_invalid, already_member.';
comment on function public.remove_member(uuid) is 'Üyeyi çıkarır; kendi kimliğiyle çağrılırsa kurumdan ayrılır.';
comment on function public.import_listings(jsonb) is 'Tablo satırlarını taslak ilan yapar (çağrı başına ≤ 100 satır). İl / ilçe adla eşleşir; hatalı satırlar errors içinde döner.';

insert into private.app_settings (key, value, description) values
  ('import_daily_rows', '1000', 'Bir kurumun günde toplu yükleyebileceği satır sayısı'),
  ('org_invite_daily_limit', '30', 'Bir yöneticinin günlük davet sınırı')
on conflict (key) do nothing;

select private.expose_rpc(array[
  'public.my_organization()', 'public.save_organization(jsonb)', 'public.invite_member(jsonb)', 'public.respond_invite(uuid, boolean)',
  'public.cancel_invite(uuid)', 'public.set_member_role(uuid, public.org_member_role)', 'public.remove_member(uuid)', 'public.import_listings(jsonb)'
]);
select private.expose_rpc(array['public.get_invite(uuid)'], p_to_anon => true);
