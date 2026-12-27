-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 18 — Yönetim paneli
--
--  moderator : ilan / doğrulama / şikâyet / uyuşmazlık / destek kuyrukları, piyasa fiyatı, içerik
--  admin     : + üyeleri askıya alma, ekip, ayarlar, denetim kaydı
--  İlk yönetici SQL Editor'den atanır:  select private.make_admin('eposta@adresin.com');
-- ════════════════════════════════════════════════════════════════════════════

create or replace function private.make_admin(p_email text, p_role text default 'admin')
returns text
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_id uuid;
begin
  select u.id into v_id from auth.users u where lower(u.email) = lower(btrim(p_email)) and u.deleted_at is null;
  if not found then
    return 'Bu e-postayla kayıtlı üye yok. Önce siteden kayıt ol, sonra tekrar çalıştır.';
  end if;
  insert into private.staff (user_id, role) values (v_id, p_role) on conflict (user_id) do update set role = excluded.role;
  return p_email || ' artık ' || case p_role when 'admin' then 'yönetici.' else 'moderatör.' end;
end
$$;
comment on function private.make_admin(text, text) is 'Yalnızca SQL Editor / service_role: üyeyi ekip üyesi yapar.';

-- ── Genel bakış ────────────────────────────────────────────────────────────
create or replace function public.admin_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_day timestamptz := private.today()::timestamp at time zone 'Europe/Istanbul';
  v_so_far interval := now() - (private.today()::timestamp at time zone 'Europe/Istanbul');
  v_listings integer;
  v_listings_prev integer;
  v_members integer;
  v_members_prev integer;
begin
  perform private.require_staff();
  -- Dünün aynı saatine kadarki sayıyla karşılaştırılır.
  select count(*) filter (where l.created_at >= v_day), count(*) filter (where l.created_at < v_day - interval '1 day' + v_so_far)
  into v_listings, v_listings_prev from public.listings l where l.created_at >= v_day - interval '1 day' and l.status <> 'draft';
  select count(*) filter (where p.created_at >= v_day), count(*) filter (where p.created_at < v_day - interval '1 day' + v_so_far)
  into v_members, v_members_prev from public.profiles p where p.created_at >= v_day - interval '1 day';
  return jsonb_build_object(
    'listings_today', v_listings, 'listings_delta_pct', private.delta_pct(v_listings, v_listings_prev),
    'members_today', v_members, 'members_delta_pct', private.delta_pct(v_members, v_members_prev),
    'member_count', (select count(*) from public.profiles p where p.deleted_at is null),
    'live_listings', (select count(*) from public.listings l where l.status = 'active' and l.deleted_at is null),
    'escrow_total', (select coalesce(sum(e.amount), 0) from public.escrows e where e.status in ('funded', 'delivered', 'disputed')),
    'open_disputes', (select count(*) from public.disputes d where d.status in ('open', 'in_review')),
    'pending_listings', (select count(*) from public.listings l where l.status = 'pending' and l.deleted_at is null),
    'pending_verifications', (select count(*) from public.verification_requests v where v.status = 'pending'),
    'open_reports', (select count(*) from public.reports r where r.status = 'open'),
    'open_tickets', (select count(*) from public.support_tickets t where t.status = 'open'),
    'daily_listings', (select jsonb_agg(jsonb_build_object('day', d.day::date, 'count', coalesce(c.n, 0)) order by d.day)
                       from generate_series(private.today() - 13, private.today(), interval '1 day') d(day)
                       left join (select (l.created_at at time zone 'Europe/Istanbul')::date as day, count(*) as n
                                  from public.listings l where l.created_at >= v_day - interval '13 days' and l.status <> 'draft' group by 1) c on c.day = d.day::date),
    'is_admin', private.is_admin());
end
$$;

-- İlan onay kuyruğu (en eski önce).
create or replace function public.admin_listing_queue(p_page integer default 1, p_page_size integer default 20)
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
  select count(*) into v_total from (select 1 from public.listings l where l.status = 'pending' and l.deleted_at is null limit 10001) t;
  select coalesce(jsonb_agg(private.listing_detail_json(x.id) || jsonb_build_object('risk_score', x.risk_score, 'risk_reasons', to_jsonb(x.risk_reasons))
           order by x.created_at), '[]'::jsonb) into v_items
  from (select l.id, l.created_at, l.risk_score, l.risk_reasons from public.listings l
        where l.status = 'pending' and l.deleted_at is null order by l.created_at limit v_size offset (v_page - 1) * v_size) x;
  return jsonb_build_object('items', v_items, 'total', least(v_total, 10000), 'total_capped', v_total > 10000, 'page', v_page, 'page_size', v_size);
end
$$;

-- Sistem sağlığı. Okunamayan ölçü null döner (arayüz göstermez).
create or replace function public.admin_health()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_cache numeric;
  v_conn integer;
  v_max integer;
  v_size bigint;
  v_avg numeric;
begin
  perform private.require_staff();
  begin
    select round(sum(s.blks_hit) * 100.0 / nullif(sum(s.blks_hit) + sum(s.blks_read), 0), 1), sum(s.numbackends) filter (where s.datname = current_database())
    into v_cache, v_conn from pg_catalog.pg_stat_database s where s.datname = current_database();
    v_max := current_setting('max_connections')::integer;
    v_size := pg_catalog.pg_database_size(current_database());
  exception when others then null;
  end;
  begin
    execute 'select round((sum(total_exec_time) / nullif(sum(calls), 0))::numeric, 1) from extensions.pg_stat_statements where query ilike ''%pgrst_%''' into v_avg;
  exception when others then v_avg := null;
  end;
  return jsonb_build_object(
    'avg_api_ms', v_avg, 'cache_hit_pct', v_cache, 'connections', v_conn, 'max_connections', v_max, 'database_mb', round(v_size / 1048576.0, 1),
    'database_limit_mb', private.setting_int('database_limit_mb', 500),
    'jobs', (select coalesce(jsonb_agg(jsonb_build_object('job', j.job, 'last_run_at', j.last_run_at, 'duration_ms', j.duration_ms, 'error', j.last_error) order by j.job), '[]'::jsonb)
             from private.job_state j where j.last_run_at is not null));
end
$$;

-- ── Üyeler ─────────────────────────────────────────────────────────────────
create or replace function public.admin_users(p_query text default null, p_page integer default 1, p_page_size integer default 20)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_size integer := least(greatest(coalesce(p_page_size, 20), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_q text := nullif(btrim(p_query), '');
  v_norm text := private.tr_normalize(p_query);
  v_digits text := nullif(regexp_replace(coalesce(p_query, ''), '\D', '', 'g'), '');
  v_total integer;
  v_items jsonb;
begin
  perform private.require_staff();
  with hits as (
    select p.id, p.created_at from public.profiles p join public.profile_private a on a.user_id = p.id
    where p.deleted_at is null and (v_q is null
      or private.tr_normalize(concat_ws(' ', p.display_name, a.full_name)) like '%' || v_norm || '%'
      or a.email ilike '%' || replace(replace(v_q, '%', ''), '_', '\_') || '%'
      or (length(v_digits) >= 4 and a.phone like '%' || right(v_digits, 10) || '%'))
  )
  select (select count(*) from hits),
         (select coalesce(jsonb_agg(private.profile_card_json(h.id) || (
             select jsonb_build_object('full_name', a.full_name, 'email', a.email, 'phone', a.phone, 'is_suspended', p.is_suspended,
                      'staff_role', (select s.role from private.staff s where s.user_id = h.id), 'created_at', p.created_at)
             from public.profiles p join public.profile_private a on a.user_id = p.id where p.id = h.id) order by h.created_at desc), '[]'::jsonb)
          from (select * from hits order by created_at desc limit v_size offset (v_page - 1) * v_size) h)
  into v_total, v_items;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false, 'page', v_page, 'page_size', v_size);
end
$$;

-- Askıya alınan üyenin yayındaki ilanları kaldırılır; üye ilan, teklif ve mesaj gönderemez.
create or replace function public.admin_set_suspended(p_user_id uuid, p_suspended boolean, p_reason text default null)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_admin();
begin
  if exists (select 1 from private.staff s where s.user_id = p_user_id) then
    perform private.raise_error('forbidden', 'Ekip üyesi askıya alınamaz; önce ekipten çıkarın.', '42501');
  end if;
  if p_suspended and nullif(btrim(p_reason), '') is null then
    perform private.raise_error('missing_field', 'Askıya alma gerekçesi zorunludur.');
  end if;
  update public.profiles set is_suspended = p_suspended where id = p_user_id and deleted_at is null and is_suspended is distinct from p_suspended;
  if not found then
    return;
  end if;
  if p_suspended then
    perform set_config('th.system_action', 'on', true);
    update public.listings set status = 'archived' where owner_id = p_user_id and status in ('active', 'reserved', 'pending') and deleted_at is null;
    perform set_config('th.system_action', '', true);
  end if;
  perform private.audit(case when p_suspended then 'user_suspended' else 'user_restored' end, 'profiles', p_user_id::text,
    jsonb_build_object('reason', left(p_reason, 500)));
  perform private.notify(p_user_id, 'system', 'account.suspension',
    case when p_suspended then 'Hesabın askıya alındı' else 'Hesabın yeniden açıldı' end,
    case when p_suspended then left(p_reason, 500) || ' İtiraz için Yardım Merkezi''nden yazabilirsin.' else 'İlanlarını profilinden yeniden yayınlayabilirsin.' end,
    '{"route": "/yardim"}', v_uid);
end
$$;

-- p_role: admin | moderator | null (ekipten çıkar)
create or replace function public.admin_set_staff(p_user_id uuid, p_role text default null)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_admin();
begin
  if p_role is not null and p_role not in ('admin', 'moderator') then
    perform private.raise_error('invalid_role', 'Geçersiz ekip yetkisi.');
  end if;
  if p_user_id = v_uid then
    perform private.raise_error('forbidden', 'Kendi yetkini değiştiremezsin.', '42501');
  end if;
  if p_role is null then
    delete from private.staff where user_id = p_user_id;
  else
    insert into private.staff (user_id, role) select p.id, p_role from public.profiles p where p.id = p_user_id and p.deleted_at is null
    on conflict (user_id) do update set role = excluded.role;
  end if;
  perform private.audit('staff_changed', 'staff', p_user_id::text, jsonb_build_object('role', p_role));
end
$$;

-- ── Ayarlar ve denetim kaydı ───────────────────────────────────────────────
create or replace function public.admin_settings()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  perform private.require_admin();
  return (select jsonb_agg(jsonb_build_object('key', s.key, 'value', s.value, 'description', s.description, 'is_public', s.is_public) order by s.key)
          from private.app_settings s where s.key <> 'visitor_salt');
end
$$;

create or replace function public.admin_set_setting(p_key text, p_value jsonb)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_old jsonb;
begin
  perform private.require_admin();
  select s.value into v_old from private.app_settings s where s.key = p_key and s.key <> 'visitor_salt' for update;
  if not found then
    perform private.raise_error('not_found', 'Ayar bulunamadı.', 'PT404');
  end if;
  if jsonb_typeof(p_value) is distinct from jsonb_typeof(v_old) then
    perform private.raise_error('invalid_value', 'Ayarın türü değiştirilemez (sayı / metin / açık-kapalı).');
  end if;
  update private.app_settings set value = p_value, updated_at = now() where key = p_key;
  perform private.audit('setting_changed', 'app_settings', p_key, jsonb_build_object('from', v_old, 'to', p_value));
end
$$;

create or replace function public.admin_audit(p_before bigint default null, p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_items jsonb;
  v_limit integer := least(greatest(coalesce(p_limit, 50), 1), 100);
begin
  perform private.require_admin();
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'action', a.action, 'entity', a.entity, 'entity_id', a.entity_id, 'data', a.data, 'created_at', a.created_at,
           'actor', (select p.display_name from public.profiles p where p.id = a.actor_id)) order by a.id desc), '[]'::jsonb) into v_items
  from (select * from private.audit_log x where (p_before is null or x.id < p_before) and x.created_at > now() - interval '24 months'
        order by x.id desc limit v_limit) a;
  return jsonb_build_object('items', v_items, 'next_cursor', case when jsonb_array_length(v_items) = v_limit then v_items #> '{-1,id}' end);
end
$$;

-- ── KVKK: hesap kapanınca kişisel kayıtlar (03 → private.close_account çağırır) ──
create or replace function private.purge_user_data(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  update public.offers set status = case when sender_id = p_user_id then 'withdrawn' else 'rejected' end::public.offer_status, responded_at = now()
  where status = 'pending' and p_user_id in (sender_id, recipient_id);
  update public.offers set status = 'cancelled' where status = 'accepted' and p_user_id in (sender_id, recipient_id);
  delete from public.herd_tasks where owner_id = p_user_id;
  delete from public.herd_finance where owner_id = p_user_id;
  delete from public.herd_animals where owner_id = p_user_id;
  delete from public.herd_milk where owner_id = p_user_id;
  delete from public.favorites where user_id = p_user_id;
  delete from public.saved_searches where user_id = p_user_id;
  delete from public.saved_calculations where user_id = p_user_id;
  delete from public.user_prefs where user_id = p_user_id;
  delete from public.notifications where user_id = p_user_id;
  delete from public.vet_hours where owner_id = p_user_id;
  delete from public.vet_emergencies where requester_id = p_user_id;
  delete from public.course_enrollments where user_id = p_user_id;
  delete from public.webinar_registrations where user_id = p_user_id;
  delete from public.support_tickets where user_id = p_user_id and status <> 'open';
  delete from public.organization_invites where invited_by = p_user_id;
  update public.support_tickets set contact = null, contact_name = null where user_id = p_user_id;
end
$$;

comment on function public.admin_overview() is 'PERSONEL: panel kutuları, kuyruk sayıları ve 14 günlük ilan hacmi.';
comment on function public.admin_listing_queue(integer, integer) is 'PERSONEL: onay bekleyen ilanlar (risk puanı ve nedenleriyle). Onay / ret: set_listing_status.';
comment on function public.admin_health() is 'PERSONEL: önbellek isabeti, bağlantı, veritabanı boyutu, ortalama API sorgu süresi ve zamanlanmış işlerin durumu.';
comment on function public.admin_users(text, integer, integer) is 'PERSONEL: üye arama (ad, e-posta, telefon).';
comment on function public.admin_set_suspended(uuid, boolean, text) is 'YÖNETİCİ: üyeyi askıya alır (ilanları yayından kalkar) / açar.';
comment on function public.admin_set_staff(uuid, text) is 'YÖNETİCİ: ekip yetkisi verir / kaldırır.';
comment on function public.admin_set_setting(text, jsonb) is 'YÖNETİCİ: ayar değiştirir (türü değişemez).';

insert into private.app_settings (key, value, description) values
  ('database_limit_mb', '500', 'Supabase planının veritabanı boyutu sınırı (ücretsiz plan 500 MB)')
on conflict (key) do nothing;

select private.expose_rpc(array[
  'public.admin_overview()', 'public.admin_listing_queue(integer, integer)', 'public.admin_health()', 'public.admin_users(text, integer, integer)',
  'public.admin_set_suspended(uuid, boolean, text)', 'public.admin_set_staff(uuid, text)', 'public.admin_settings()',
  'public.admin_set_setting(text, jsonb)', 'public.admin_audit(bigint, integer)'
]);
