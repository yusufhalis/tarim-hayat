-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 11 — Güven: uyuşmazlık kayıtları ve emanet ödeme
--
--  • disputes : üyenin açtığı uyuşmazlık kaydı + taraflar ve ekip arasındaki yazışma
--  • escrows  : emanet ödeme durum makinesi
--      awaiting_payment → funded → delivered → released
--                    ↘ cancelled   ↘ disputed → released | refunded
--
--  ÖNEMLİ: Para hareketini TarımHayat yapmaz. Ödemeyi lisanslı ödeme kuruluşu alır;
--  "ödeme geldi" bilgisini yalnızca sunucu (service_role) yazabilir. Kuruluş bağlanana
--  kadar escrow_enabled = false kalır ve hiçbir emanet işlemi başlatılamaz.
-- ════════════════════════════════════════════════════════════════════════════

create type public.dispute_reason as enum ('not_as_described', 'not_delivered', 'health_issue', 'missing_document', 'other');
comment on type public.dispute_reason is
  'not_as_described (İlandaki gibi değil), not_delivered (Teslim edilmedi), health_issue (Sağlık sorunu var), missing_document (Eksik belge), other (Diğer).';
create type public.dispute_status as enum ('open', 'in_review', 'resolved', 'closed');
comment on type public.dispute_status is 'open (Açık), in_review (İnceleniyor), resolved (Çözüldü), closed (Kapatıldı).';
create type public.escrow_status as enum ('awaiting_payment', 'funded', 'delivered', 'disputed', 'released', 'refunded', 'cancelled');

-- ── Emanet ─────────────────────────────────────────────────────────────────
create table public.escrows (
  id uuid primary key default gen_random_uuid(),
  public_no bigint generated always as identity (start with 1000) unique,
  offer_id uuid not null references public.offers (id) on delete restrict,
  listing_id uuid references public.listings (id) on delete set null,
  buyer_id uuid not null references public.profiles (id) on delete restrict,
  seller_id uuid not null references public.profiles (id) on delete restrict,
  amount numeric(14, 2) not null check (amount > 0),
  status public.escrow_status not null default 'awaiting_payment',
  provider text,
  provider_ref text,
  funded_at timestamptz,
  delivered_at timestamptz,
  inspection_ends_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (buyer_id <> seller_id)
);
comment on table public.escrows is 'Emanet işlemleri. funded durumuna yalnızca ödeme kuruluşunun onayı (service_role) geçirir.';
create unique index escrows_offer_idx on public.escrows (offer_id) where status <> 'cancelled';
create unique index escrows_provider_ref_idx on public.escrows (provider, provider_ref) where provider_ref is not null;
create index escrows_buyer_idx on public.escrows (buyer_id, created_at desc);
create index escrows_seller_idx on public.escrows (seller_id, created_at desc);
create index escrows_listing_idx on public.escrows (listing_id) where listing_id is not null;
create index escrows_open_idx on public.escrows (status, inspection_ends_at) where status in ('awaiting_payment', 'funded', 'delivered', 'disputed');
create trigger escrows_set_updated_at before update on public.escrows for each row execute function private.set_updated_at();

create table public.escrow_events (
  id bigint generated always as identity primary key,
  escrow_id uuid not null references public.escrows (id) on delete cascade,
  status public.escrow_status not null,
  actor_id uuid references public.profiles (id) on delete set null,
  note text,
  created_at timestamptz not null default now()
);
comment on table public.escrow_events is 'Emanet işleminin adım adım geçmişi (silinmez, değiştirilmez).';
create index escrow_events_escrow_idx on public.escrow_events (escrow_id, id);
create index escrow_events_actor_idx on public.escrow_events (actor_id) where actor_id is not null;

create or replace function private.escrow_transition(p_id uuid, p_to public.escrow_status, p_actor uuid, p_note text default null)
returns public.escrows
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  e public.escrows;
  u uuid;
begin
  select * into e from public.escrows where id = p_id for update;
  if not found then
    perform private.raise_error('not_found', 'Emanet işlemi bulunamadı.', 'PT404');
  end if;
  if not ((e.status = 'awaiting_payment' and p_to in ('funded', 'cancelled'))
       or (e.status = 'funded' and p_to in ('delivered', 'disputed', 'refunded'))
       or (e.status = 'delivered' and p_to in ('released', 'disputed'))
       or (e.status = 'disputed' and p_to in ('released', 'refunded'))) then
    perform private.raise_error('invalid_status_transition', 'Emanet işlemi bu adıma geçirilemez.');
  end if;
  update public.escrows set
    status = p_to,
    funded_at = case when p_to = 'funded' then now() else funded_at end,
    delivered_at = case when p_to = 'delivered' then now() else delivered_at end,
    inspection_ends_at = case when p_to = 'delivered' then now() + make_interval(hours => private.setting_int('escrow_inspection_hours', 48)) else inspection_ends_at end,
    closed_at = case when p_to in ('released', 'refunded', 'cancelled') then now() end
  where id = e.id returning * into e;
  insert into public.escrow_events (escrow_id, status, actor_id, note) values (e.id, p_to, p_actor, left(p_note, 1000));
  foreach u in array array[e.buyer_id, e.seller_id] loop
    if u is distinct from p_actor then
      perform private.notify(u, 'system', 'escrow.' || p_to,
        'Emanet #' || e.public_no || case p_to
          when 'funded' then ': ödeme havuza alındı' when 'delivered' then ': teslim edildi olarak işaretlendi'
          when 'disputed' then ': uyuşmazlık açıldı' when 'released' then ': ödeme satıcıya aktarılıyor'
          when 'refunded' then ': ödeme alıcıya iade ediliyor' else ': iptal edildi' end,
        case when p_to = 'delivered' and u = e.buyer_id then 'Teslim aldığını kontrol edip onayla.' end,
        jsonb_build_object('route', '/guven-sistemi', 'escrow_id', e.id), p_actor, 'escrow:' || e.id || ':' || p_to);
    end if;
  end loop;
  return e;
end
$$;

create or replace function private.escrow_json(e public.escrows)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select to_jsonb(e) - 'buyer_id' - 'seller_id' - 'listing_id' - 'provider' - 'provider_ref' - 'updated_at' || jsonb_build_object(
    'buyer', private.profile_card_json(e.buyer_id), 'seller', private.profile_card_json(e.seller_id),
    'listing', private.listing_card_json(e.listing_id), 'is_buyer', e.buyer_id = (select auth.uid()),
    'events', (select jsonb_agg(jsonb_build_object('status', v.status, 'note', v.note, 'created_at', v.created_at) order by v.id)
               from public.escrow_events v where v.escrow_id = e.id))
$$;

-- Kabul edilmiş ve tutarı belli bir teklif için alıcı emanet başlatır.
create or replace function public.start_escrow(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.offers;
  v_seller uuid;
  e public.escrows;
begin
  if not private.setting_bool('escrow_enabled', false) then
    perform private.raise_error('escrow_disabled', 'Emanet ödeme, lisanslı ödeme kuruluşu bağlantısı tamamlanınca açılacak.');
  end if;
  select * into o from public.offers x where x.id = p_offer_id and v_uid in (x.sender_id, x.recipient_id);
  if not found or o.status <> 'accepted' or o.amount is null or o.amount <= 0 then
    perform private.raise_error('not_found', 'Emanet için kabul edilmiş ve tutarı belli bir teklif gerekir.', 'PT404');
  end if;
  select l.owner_id into v_seller from public.listings l where l.id = o.listing_id;
  if v_seller is null or v_seller = v_uid then
    perform private.raise_error('invalid_user', 'Emaneti alıcı başlatır.');
  end if;
  insert into public.escrows (offer_id, listing_id, buyer_id, seller_id, amount)
  values (o.id, o.listing_id, v_uid, v_seller, o.amount)
  on conflict (offer_id) where status <> 'cancelled' do nothing returning * into e;
  if not found then
    select * into e from public.escrows x where x.offer_id = o.id and x.status <> 'cancelled';
  else
    insert into public.escrow_events (escrow_id, status, actor_id) values (e.id, e.status, v_uid);
  end if;
  return private.escrow_json(e);
end
$$;

-- p_action: cancel (ödeme öncesi, iki taraf) | deliver (satıcı) | approve (alıcı)
create or replace function public.update_escrow(p_id uuid, p_action text, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  e public.escrows;
begin
  select * into e from public.escrows where id = p_id and v_uid in (buyer_id, seller_id);
  if not found then
    perform private.raise_error('not_found', 'Emanet işlemi bulunamadı.', 'PT404');
  end if;
  if (p_action = 'deliver' and v_uid <> e.seller_id) or (p_action = 'approve' and v_uid <> e.buyer_id)
     or coalesce(p_action, '') not in ('cancel', 'deliver', 'approve')
     or (p_action = 'cancel' and e.status <> 'awaiting_payment') or (p_action = 'approve' and e.status <> 'delivered') then
    perform private.raise_error('invalid_action', 'Bu adımda bu işlem yapılamaz.');
  end if;
  e := private.escrow_transition(e.id, case p_action when 'cancel' then 'cancelled' when 'deliver' then 'delivered' else 'released' end::public.escrow_status,
    v_uid, p_note);
  return private.escrow_json(e);
end
$$;

-- Ödeme kuruluşunun sunucu bildirimi (yalnızca service_role).
create or replace function public.escrow_payment_received(p_id uuid, p_provider text, p_provider_ref text, p_amount numeric)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  e public.escrows;
begin
  select * into e from public.escrows where id = p_id for update;
  if not found or e.amount <> p_amount then
    perform private.raise_error('amount_mismatch', 'Tutar emanet kaydıyla eşleşmiyor.');
  end if;
  if e.status = 'funded' and e.provider_ref = p_provider_ref then
    return; -- aynı bildirim ikinci kez geldi
  end if;
  update public.escrows set provider = p_provider, provider_ref = p_provider_ref where id = e.id;
  perform private.escrow_transition(e.id, 'funded', null, 'Ödeme kuruluşu onayı');
end
$$;

create or replace function public.settle_escrow(p_id uuid, p_release boolean, p_note text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_admin();
  e public.escrows;
begin
  e := private.escrow_transition(p_id, case when p_release then 'released' else 'refunded' end::public.escrow_status, v_uid, p_note);
  perform private.audit('escrow_settle', 'escrows', p_id::text, jsonb_build_object('release', p_release, 'note', p_note));
  return private.escrow_json(e);
end
$$;

create or replace function public.my_escrows()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.escrow_json(e) order by e.created_at desc), '[]'::jsonb)
  from (select * from public.escrows x where (select auth.uid()) in (x.buyer_id, x.seller_id) order by x.created_at desc limit 100) e
$$;

-- ── Uyuşmazlık ─────────────────────────────────────────────────────────────
create table public.disputes (
  id uuid primary key default gen_random_uuid(),
  public_no bigint generated always as identity (start with 1000) unique,
  opener_id uuid not null references public.profiles (id) on delete cascade,
  other_id uuid references public.profiles (id) on delete set null,
  listing_id uuid references public.listings (id) on delete set null,
  listing_no bigint,
  escrow_id uuid references public.escrows (id) on delete set null,
  reason public.dispute_reason not null,
  description text not null check (char_length(description) between 10 and 3000),
  attachment_paths text[] not null default '{}' check (cardinality(attachment_paths) <= 6),
  status public.dispute_status not null default 'open',
  resolution text check (resolution is null or char_length(resolution) <= 2000),
  handled_by uuid references auth.users (id) on delete set null,
  client_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  closed_at timestamptz
);
comment on table public.disputes is 'Uyuşmazlık kayıtları (yalnızca taraflar ve ekip görür).';
create index disputes_opener_idx on public.disputes (opener_id, created_at desc);
create index disputes_other_idx on public.disputes (other_id, created_at desc) where other_id is not null;
create index disputes_queue_idx on public.disputes (created_at) where status in ('open', 'in_review');
create index disputes_listing_idx on public.disputes (listing_id) where listing_id is not null;
create index disputes_escrow_idx on public.disputes (escrow_id) where escrow_id is not null;
create unique index disputes_client_idx on public.disputes (opener_id, client_id) where client_id is not null;
create trigger disputes_set_updated_at before update on public.disputes for each row execute function private.set_updated_at();

create table public.dispute_messages (
  id bigint generated always as identity primary key,
  dispute_id uuid not null references public.disputes (id) on delete cascade,
  author_id uuid not null references public.profiles (id) on delete cascade,
  is_staff boolean not null default false,
  body text not null check (char_length(body) between 1 and 3000),
  created_at timestamptz not null default now()
);
create index dispute_messages_dispute_idx on public.dispute_messages (dispute_id, id);
create index dispute_messages_author_idx on public.dispute_messages (author_id);

create or replace function private.dispute_json(d public.disputes, p_full boolean default false)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', d.id, 'public_no', d.public_no, 'listing_no', d.listing_no, 'reason', d.reason, 'description', d.description,
    'status', d.status, 'resolution', d.resolution, 'created_at', d.created_at, 'updated_at', d.updated_at, 'closed_at', d.closed_at,
    'escrow_id', d.escrow_id, 'is_mine', d.opener_id = (select auth.uid()),
    'opener', private.profile_card_json(d.opener_id), 'other', private.profile_card_json(d.other_id),
    'listing_title', (select l.title from public.listings l where l.id = d.listing_id))
  || case when p_full then jsonb_build_object(
    'attachment_paths', to_jsonb(d.attachment_paths), 'listing', private.listing_card_json(d.listing_id),
    'messages', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'body', m.body, 'created_at', m.created_at,
                    'is_staff', m.is_staff, 'is_mine', m.author_id = (select auth.uid()),
                    'author', case when m.is_staff then 'TarımHayat Destek' else (select p.display_name from public.profiles p where p.id = m.author_id) end)
                    order by m.id), '[]'::jsonb) from public.dispute_messages m where m.dispute_id = d.id)) else '{}'::jsonb end
$$;

-- {listing_ref (ilan no / kimlik), reason, description, escrow_id?, attachment_paths?, client_id}
create or replace function public.open_dispute(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_escrow uuid := private.arg_uuid(p, 'escrow_id', 'Emanet');
  v_paths text[];
  l public.listings;
  e public.escrows;
  d public.disputes;
  v_other uuid;
begin
  if v_client is not null then
    select * into d from public.disputes x where x.opener_id = v_uid and x.client_id = v_client;
    if found then
      return private.dispute_json(d);
    end if;
  end if;
  if v_escrow is not null then
    select * into e from public.escrows x where x.id = v_escrow and v_uid in (x.buyer_id, x.seller_id) and x.status in ('funded', 'delivered');
    if not found then
      perform private.raise_error('not_found', 'Uyuşmazlık açılabilecek bir emanet işlemi bulunamadı.', 'PT404');
    end if;
    select * into l from public.listings x where x.id = e.listing_id;
    v_other := case when v_uid = e.buyer_id then e.seller_id else e.buyer_id end;
  else
    -- Kaldırılmış ilan için de kayıt açılabilir.
    select * into l from public.listings x
    where x.public_no::text = regexp_replace(private.arg_text(p, 'listing_ref', 'İlan numarası', 60, true), '^\D+', '')
       or x.id::text = p ->> 'listing_ref' limit 1;
    if not found then
      perform private.raise_error('listing_not_found', 'Bu numarada bir ilan bulunamadı. İlan numarasını ilan sayfasında görebilirsin.', 'PT404');
    end if;
    if l.owner_id <> v_uid then
      v_other := l.owner_id;
    else -- satıcı açıyorsa karşı taraf, bu ilanda teklifi kabul edilen son üyedir
      select o.sender_id into v_other from public.offers o
      where o.listing_id = l.id and o.status in ('accepted', 'completed') and o.sender_id <> v_uid order by o.responded_at desc nulls last limit 1;
    end if;
  end if;
  if exists (select 1 from public.disputes x where x.opener_id = v_uid and x.listing_id = l.id and x.status in ('open', 'in_review')) then
    perform private.raise_error('already_exists', 'Bu ilan için zaten açık bir kaydın var.');
  end if;
  perform private.enforce_rate_limit('dispute', 'dispute_daily_limit', 5, interval '1 day');
  select coalesce(array_agg(private.check_own_path(x, v_uid)), '{}') into v_paths
  from unnest(coalesce(private.jsonb_text_array(p -> 'attachment_paths'), '{}')) x;

  insert into public.disputes (opener_id, other_id, listing_id, listing_no, escrow_id, reason, description, attachment_paths, client_id)
  values (v_uid, v_other, l.id, l.public_no, v_escrow, private.arg_enum(p, 'reason', 'Sorun', 'public.dispute_reason', true)::public.dispute_reason,
          private.arg_text(p, 'description', 'Açıklama', 3000, true, 10), v_paths, v_client)
  returning * into d;
  if v_escrow is not null then
    perform private.escrow_transition(v_escrow, 'disputed', v_uid, 'Uyuşmazlık #' || d.public_no);
  end if;
  if v_other is not null then
    perform private.notify(v_other, 'system', 'dispute.opened', 'Hakkında uyuşmazlık kaydı açıldı',
      concat_ws(' • ', l.title, 'Kayıt #' || d.public_no), jsonb_build_object('route', '/guven-sistemi?kayit=' || d.id, 'dispute_id', d.id),
      v_uid, 'dispute:' || d.id);
  end if;
  return private.dispute_json(d);
end
$$;

create or replace function public.my_disputes()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.dispute_json(d) order by d.created_at desc), '[]'::jsonb)
  from (select * from public.disputes x where (select auth.uid()) in (x.opener_id, x.other_id) order by x.created_at desc limit 100) d
$$;

create or replace function private.require_dispute(p_id uuid)
returns public.disputes
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  d public.disputes;
begin
  select * into d from public.disputes x where x.id = p_id and (auth.uid() in (x.opener_id, x.other_id) or private.is_staff());
  if not found then
    perform private.raise_error('not_found', 'Uyuşmazlık kaydı bulunamadı.', 'PT404');
  end if;
  return d;
end
$$;

create or replace function public.get_dispute(p_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$ select private.dispute_json(private.require_dispute(p_id), true) $$;

create or replace function public.reply_dispute(p_id uuid, p_body text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  d public.disputes := private.require_dispute(p_id);
  v_staff boolean := v_uid is distinct from d.opener_id and v_uid is distinct from d.other_id;
  u uuid;
begin
  if d.status in ('resolved', 'closed') then
    perform private.raise_error('dispute_closed', 'Bu kayıt kapanmış.');
  end if;
  perform private.enforce_rate_limit('dispute_reply', 'dispute_reply_hourly_limit', 30, interval '1 hour');
  insert into public.dispute_messages (dispute_id, author_id, is_staff, body)
  values (d.id, v_uid, v_staff, private.arg_text(jsonb_build_object('body', p_body), 'body', 'Mesaj', 3000, true));
  update public.disputes set status = case when v_staff then 'in_review' else status end, handled_by = case when v_staff then v_uid else handled_by end
  where id = d.id returning * into d;
  foreach u in array array[d.opener_id, d.other_id, case when not v_staff then d.handled_by end] loop
    if u is not null and u <> v_uid then
      perform private.notify(u, 'system', 'dispute.reply', format('Uyuşmazlık #%s: yeni yanıt', d.public_no), left(p_body, 200),
        jsonb_build_object('route', '/guven-sistemi?kayit=' || d.id, 'dispute_id', d.id), v_uid);
    end if;
  end loop;
  return private.dispute_json(d, true);
end
$$;

-- Açan kişi kaydını kapatır; personel sonuçlandırır (çözüm metni zorunlu).
create or replace function public.close_dispute(p_id uuid, p_resolution text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  d public.disputes := private.require_dispute(p_id);
  v_staff boolean := private.is_staff() and v_uid <> d.opener_id;
  u uuid;
begin
  if d.status in ('resolved', 'closed') then
    perform private.raise_error('dispute_closed', 'Bu kayıt zaten kapanmış.');
  end if;
  if not v_staff and v_uid <> d.opener_id then
    perform private.raise_error('forbidden', 'Kaydı yalnızca açan kişi veya destek ekibi kapatabilir.', '42501');
  end if;
  if v_staff and nullif(btrim(p_resolution), '') is null then
    perform private.raise_error('missing_field', 'Çözüm açıklaması zorunludur.');
  end if;
  update public.disputes set status = case when v_staff then 'resolved' else 'closed' end::public.dispute_status,
    resolution = nullif(left(btrim(p_resolution), 2000), ''), closed_at = now(), handled_by = case when v_staff then v_uid else handled_by end
  where id = d.id returning * into d;
  if v_staff then
    perform private.audit('dispute_resolved', 'disputes', d.id::text, jsonb_build_object('resolution', d.resolution));
    foreach u in array array[d.opener_id, d.other_id] loop
      if u is not null then
        perform private.notify(u, 'system', 'dispute.resolved', format('Uyuşmazlık #%s sonuçlandı', d.public_no), d.resolution,
          jsonb_build_object('route', '/guven-sistemi?kayit=' || d.id, 'dispute_id', d.id), v_uid, 'dispute.resolved:' || d.id);
      end if;
    end loop;
  end if;
  return private.dispute_json(d, true);
end
$$;

create or replace function public.list_disputes(p_open boolean default true, p_page integer default 1, p_page_size integer default 20)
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
  select count(*) into v_total from (select 1 from public.disputes d where (d.status in ('open', 'in_review')) = p_open limit 10001) t;
  select coalesce(jsonb_agg(private.dispute_json(d) order by d.created_at), '[]'::jsonb) into v_items
  from (select * from public.disputes x where (x.status in ('open', 'in_review')) = p_open
        order by case when p_open then x.created_at end, x.created_at desc limit v_size offset (v_page - 1) * v_size) d;
  return jsonb_build_object('items', v_items, 'total', least(v_total, 10000), 'total_capped', v_total > 10000, 'page', v_page, 'page_size', v_size);
end
$$;

comment on function public.start_escrow(uuid) is 'Alıcı, kabul edilmiş teklif için emanet başlatır. escrow_enabled kapalıyken escrow_disabled hatası verir.';
comment on function public.update_escrow(uuid, text, text) is 'cancel (ödeme öncesi) | deliver (satıcı) | approve (alıcı → ödeme satıcıya).';
comment on function public.escrow_payment_received(uuid, text, text, numeric) is 'SUNUCU: ödeme kuruluşunun onayı. İstemci çağıramaz.';
comment on function public.settle_escrow(uuid, boolean, text) is 'YÖNETİCİ: uyuşmazlıktaki emaneti satıcıya aktarır (true) ya da alıcıya iade eder (false).';
comment on function public.open_dispute(jsonb) is 'Uyuşmazlık açar: {listing_ref | escrow_id, reason, description, attachment_paths?, client_id}. Hatalar: listing_not_found, already_exists.';
comment on function public.get_dispute(uuid) is 'Kayıt ayrıntısı ve yazışma (taraflar ve ekip).';
comment on function public.reply_dispute(uuid, text) is 'Kayda mesaj ekler; ekip yazınca durum "İnceleniyor" olur.';
comment on function public.close_dispute(uuid, text) is 'Açan kişi kaydı kapatır ya da ekip çözüm yazarak sonuçlandırır.';
comment on function public.list_disputes(boolean, integer, integer) is 'PERSONEL: uyuşmazlık kuyruğu.';

-- Uyuşmazlık belgeleri: yükleyen, karşı taraf ve ekip okuyabilir (kova 05_platform'da).
create or replace function private.can_read_dispute_file(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select exists (select 1 from public.disputes d where p_name = any (d.attachment_paths)
                   and ((select auth.uid()) in (d.opener_id, d.other_id) or private.is_staff()))
$$;
create policy th_escrow_docs_parties_select on storage.objects
  for select to authenticated
  using (bucket_id = 'escrow-docs' and (select private.can_read_dispute_file(name)));

create or replace function private.escrow_housekeeping()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  r record;
  v_released integer := 0;
  v_cancelled integer := 0;
begin
  -- İnceleme süresi dolan ve itiraz edilmeyen teslimat onaylanmış sayılır.
  for r in select id from public.escrows where status = 'delivered' and inspection_ends_at < now() limit 500 loop
    perform private.escrow_transition(r.id, 'released', null, 'İnceleme süresi itirazsız doldu.');
    v_released := v_released + 1;
  end loop;
  for r in select id from public.escrows where status = 'awaiting_payment' and created_at < now() - interval '3 days' limit 500 loop
    perform private.escrow_transition(r.id, 'cancelled', null, 'Ödeme süresinde yapılmadı.');
    v_cancelled := v_cancelled + 1;
  end loop;
  return jsonb_build_object('released', v_released, 'cancelled', v_cancelled);
end
$$;

insert into private.app_settings (key, value, description) values
  ('escrow_inspection_hours', '48', 'Teslimattan sonra alıcının itiraz süresi (saat)'),
  ('dispute_daily_limit', '5', 'Bir üyenin günlük uyuşmazlık kaydı sınırı')
on conflict (key) do nothing;

select private.lock_tables('public.escrows', 'public.escrow_events', 'public.disputes', 'public.dispute_messages');
select private.expose_rpc(array[
  'public.start_escrow(uuid)', 'public.update_escrow(uuid, text, text)', 'public.settle_escrow(uuid, boolean, text)', 'public.my_escrows()',
  'public.open_dispute(jsonb)', 'public.my_disputes()', 'public.get_dispute(uuid)', 'public.reply_dispute(uuid, text)',
  'public.close_dispute(uuid, text)', 'public.list_disputes(boolean, integer, integer)'
]);
revoke execute on function public.escrow_payment_received(uuid, text, text, numeric) from public, anon, authenticated;
grant execute on function public.escrow_payment_received(uuid, text, text, numeric) to service_role;
select private.schedule_job('th_trust_escrow', '20 * * * *', $$select private.run_job('escrow_housekeeping')$$);
