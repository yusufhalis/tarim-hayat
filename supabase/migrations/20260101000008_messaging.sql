-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 08 — Mesajlaşma ve teklifler
--
--  • conversations / conversation_members / messages : bire bir sohbet
--  • offers : sohbet içinde kart olarak görünen HER talebin ortak tablosu —
--             fiyat teklifi, kira talebi, toplu sipariş, randevu, iş başvurusu, taşıma teklifi.
--             Türe özel kurallar 10_services dosyasındadır.
--  • Anlık olaylar (kullanıcının özel kanalı): message.new, conversation.read, offer.updated
--
--  Teklif durumları:
--    pending → accepted | rejected | withdrawn | countered | expired
--    accepted → completed | cancelled
-- ════════════════════════════════════════════════════════════════════════════

create type public.message_type as enum ('text', 'image', 'file', 'offer', 'system');
create type public.offer_kind as enum ('price', 'rental', 'bulk_order', 'appointment', 'application', 'transport');
comment on type public.offer_kind is
  'price (Fiyat teklifi), rental (Kira talebi), bulk_order (Toplu sipariş), appointment (Veteriner randevusu), application (İş başvurusu / iş teklifi), transport (Taşıma talebi).';
create type public.offer_status as enum (
  'pending', 'accepted', 'rejected', 'withdrawn', 'countered', 'expired', 'cancelled', 'completed'
);
comment on type public.offer_status is
  'pending (yanıt bekliyor), accepted, rejected, withdrawn (gönderen geri çekti), countered (karşı teklif verildi), expired (süresi doldu), cancelled (kabulden sonra iptal), completed (tamamlandı).';

-- ── Sohbetler ──────────────────────────────────────────────────────────────
create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid references public.listings (id) on delete set null,
  starter_id uuid not null references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  last_message_id bigint,
  last_message_preview text,
  last_message_at timestamptz,
  last_sender_id uuid,
  first_message_at timestamptz,
  first_reply_at timestamptz,
  created_at timestamptz not null default now(),
  check (starter_id <> recipient_id)
);
comment on table public.conversations is 'Bire bir sohbet. İlan üzerinden başlayanlarda recipient_id ilan sahibidir.';
comment on column public.conversations.first_reply_at is 'Karşı tarafın ilk yanıtı (yanıt süresi / oranı istatistiği).';
create unique index conversations_listing_pair_idx on public.conversations (listing_id, starter_id) where listing_id is not null;
create unique index conversations_direct_pair_idx
  on public.conversations (least(starter_id, recipient_id), greatest(starter_id, recipient_id)) where listing_id is null;
create index conversations_recipient_idx on public.conversations (recipient_id, first_message_at);
create index conversations_starter_idx on public.conversations (starter_id);

create table public.conversation_members (
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  other_id uuid not null references public.profiles (id) on delete cascade,
  unread_count integer not null default 0 check (unread_count >= 0),
  last_read_message_id bigint,
  last_message_at timestamptz,
  archived_at timestamptz,
  primary key (conversation_id, user_id)
);
comment on table public.conversation_members is 'Üyenin sohbetteki durumu: okunmamış sayısı, son okunan mesaj, arşiv.';
create index conversation_members_inbox_idx on public.conversation_members (user_id, last_message_at desc) where last_message_at is not null;
create index conversation_members_unread_idx on public.conversation_members (user_id) where unread_count > 0;
create index conversation_members_other_idx on public.conversation_members (other_id);

create table public.messages (
  id bigint generated always as identity primary key,
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  type public.message_type not null default 'text',
  body text check (body is null or char_length(body) <= 4000),
  attachment_path text,
  attachment_name text check (attachment_name is null or char_length(attachment_name) <= 200),
  offer_id uuid,
  client_id uuid,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);
comment on table public.messages is 'Sohbet mesajları (yeniden eskiye imleçli okunur). client_id: aynı mesajın iki kez gönderilmesini önler.';
create index messages_conversation_idx on public.messages (conversation_id, id desc);
create unique index messages_client_idx on public.messages (sender_id, client_id) where client_id is not null;
create index messages_attachment_idx on public.messages (attachment_path) where attachment_path is not null;

-- ── Teklifler ──────────────────────────────────────────────────────────────
create table public.offers (
  id uuid primary key default gen_random_uuid(),
  kind public.offer_kind not null,
  status public.offer_status not null default 'pending',
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  listing_id uuid references public.listings (id) on delete set null,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  amount numeric(14, 2) check (amount >= 0),
  quantity numeric(12, 2) check (quantity > 0),
  quantity_unit text check (quantity_unit is null or char_length(quantity_unit) <= 20),
  start_date date,
  end_date date,
  scheduled_at timestamptz,
  details jsonb not null default '{}'::jsonb check (pg_column_size(details) <= 8192),
  note text check (note is null or char_length(note) <= 1000),
  response_note text check (response_note is null or char_length(response_note) <= 1000),
  client_id uuid,
  expires_at timestamptz,
  responded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (sender_id <> recipient_id),
  check (start_date is null or end_date is null or start_date <= end_date)
);
comment on table public.offers is 'Sohbette kart olarak görünen talepler (bütün türler). Yazma yalnızca RPC ile.';
comment on column public.offers.amount is 'Toplam tutar (TRY). Randevu ve başvuruda boş olabilir.';
comment on column public.offers.details is 'Türe özel küçük bilgiler (ör. randevu nedeni, güzergâh).';
create unique index offers_client_idx on public.offers (sender_id, client_id) where client_id is not null;
create index offers_recipient_idx on public.offers (recipient_id, status, created_at desc);
create index offers_sender_idx on public.offers (sender_id, status, created_at desc);
create index offers_conversation_idx on public.offers (conversation_id, created_at desc);
create index offers_listing_idx on public.offers (listing_id, kind, status);
create index offers_expiry_idx on public.offers (expires_at) where status = 'pending';
create trigger offers_set_updated_at before update on public.offers
  for each row execute function private.set_updated_at();
alter table public.messages add constraint messages_offer_id_fkey foreign key (offer_id) references public.offers (id) on delete set null;
create index messages_offer_idx on public.messages (offer_id) where offer_id is not null;

create or replace function private.offers_guard_status()
returns trigger
language plpgsql
as $$
begin
  if (new.kind, new.sender_id, new.recipient_id, new.conversation_id) is distinct from
     (old.kind, old.sender_id, old.recipient_id, old.conversation_id) then
    perform private.raise_error('immutable_column', 'Teklifin tarafları değiştirilemez.');
  end if;
  if new.status is distinct from old.status and not (
       (old.status = 'pending' and new.status in ('accepted', 'rejected', 'withdrawn', 'countered', 'expired'))
    or (old.status = 'accepted' and new.status in ('completed', 'cancelled'))) then
    perform private.raise_error('invalid_status_transition', 'Bu teklif zaten sonuçlanmış.');
  end if;
  return new;
end
$$;
create trigger offers_guard_status before update on public.offers
  for each row execute function private.offers_guard_status();

-- ── Yardımcılar ────────────────────────────────────────────────────────────
create or replace function private.is_conversation_member(p_conversation_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select exists (select 1 from public.conversation_members m
                 where m.conversation_id = p_conversation_id and m.user_id = (select auth.uid()))
$$;

-- Sohbet dosyasını sohbetin iki üyesi de okuyabilir (depolama politikası).
create or replace function private.can_read_chat_file(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select exists (
    select 1 from public.messages m
    join public.conversation_members cm on cm.conversation_id = m.conversation_id
    where m.attachment_path = p_name and m.deleted_at is null and cm.user_id = (select auth.uid()))
$$;
create policy th_chat_media_members_select on storage.objects
  for select to authenticated
  using (bucket_id = 'chat-media' and (select private.can_read_chat_file(name)));

-- İki üye daha önce gerçekten görüşmüş mü? (değerlendirme koşulu)
create or replace function private.had_interaction(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select exists (
    select 1 from public.conversations c
    where c.first_reply_at is not null
      and ((c.starter_id = p_a and c.recipient_id = p_b) or (c.starter_id = p_b and c.recipient_id = p_a)))
  or exists (
    select 1 from public.offers o
    where o.status in ('accepted', 'completed')
      and ((o.sender_id = p_a and o.recipient_id = p_b) or (o.sender_id = p_b and o.recipient_id = p_a)))
$$;

create or replace function private.check_can_contact(p_from uuid, p_to uuid)
returns void
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if not exists (select 1 from public.profiles p where p.id = p_to and p.deleted_at is null) then
    perform private.raise_error('user_unavailable', 'Bu üye artık TarımHayat''ta değil.');
  end if;
  if private.is_blocked_between(p_from, p_to) then
    perform private.raise_error('blocked', 'Bu üyeyle mesajlaşamazsın.');
  end if;
end
$$;

-- Sohbeti bulur ya da açar.
create or replace function private.open_conversation(p_from uuid, p_to uuid, p_listing_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_id uuid;
  v_starter uuid := p_from;
  v_recipient uuid := p_to;
begin
  if p_from = p_to then
    perform private.raise_error('invalid_user', 'Kendinle sohbet başlatamazsın.');
  end if;
  if p_listing_id is not null then
    -- İlan sohbetinde alıcı taraf her zaman ilan sahibidir.
    if exists (select 1 from public.listings l where l.id = p_listing_id and l.owner_id = p_from) then
      v_starter := p_to;
      v_recipient := p_from;
    end if;
    select c.id into v_id from public.conversations c where c.listing_id = p_listing_id and c.starter_id = v_starter;
  else
    select c.id into v_id from public.conversations c
    where c.listing_id is null and least(c.starter_id, c.recipient_id) = least(p_from, p_to)
      and greatest(c.starter_id, c.recipient_id) = greatest(p_from, p_to);
  end if;
  if v_id is not null then
    return v_id;
  end if;

  perform private.check_can_contact(p_from, p_to);
  if not private.hit_rate_limit(p_from, 'conversation', private.setting_int('conversation_daily_limit', 40), interval '1 day') then
    perform private.raise_error('rate_limited', 'Bugün çok fazla yeni sohbet başlattın. Yarın tekrar dene.');
  end if;
  insert into public.conversations (listing_id, starter_id, recipient_id)
  values (p_listing_id, v_starter, v_recipient)
  on conflict do nothing
  returning id into v_id;
  if v_id is null then -- aynı anda açılmış
    return private.open_conversation(p_from, p_to, p_listing_id);
  end if;
  insert into public.conversation_members (conversation_id, user_id, other_id)
  values (v_id, v_starter, v_recipient), (v_id, v_recipient, v_starter);
  return v_id;
end
$$;

-- Mesajı yazar; sohbet özetini, okunmamış sayılarını günceller, anlık olay ve bildirim gönderir.
create or replace function private.post_message(
  p_conversation_id uuid, p_sender_id uuid, p_type public.message_type, p_body text,
  p_attachment_path text default null, p_attachment_name text default null,
  p_offer_id uuid default null, p_client_id uuid default null, p_preview text default null,
  p_notify boolean default true
)
returns public.messages
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  c public.conversations;
  m public.messages;
  v_other uuid;
  v_preview text;
  v_read bigint;
begin
  select * into c from public.conversations where id = p_conversation_id for update;
  v_other := case when c.starter_id = p_sender_id then c.recipient_id else c.starter_id end;

  insert into public.messages (conversation_id, sender_id, type, body, attachment_path, attachment_name, offer_id, client_id)
  values (p_conversation_id, p_sender_id, p_type, p_body, p_attachment_path, p_attachment_name, p_offer_id, p_client_id)
  returning * into m;

  v_preview := left(coalesce(p_preview, nullif(regexp_replace(p_body, '\s+', ' ', 'g'), ''),
    case p_type when 'image' then 'Fotoğraf' when 'file' then 'Dosya' else 'Mesaj' end), 160);

  update public.conversations set
    last_message_id = m.id, last_message_preview = v_preview, last_message_at = m.created_at, last_sender_id = p_sender_id,
    first_message_at = coalesce(first_message_at, m.created_at),
    first_reply_at = case when first_reply_at is null and first_message_at is not null and p_sender_id = recipient_id
                          then m.created_at else first_reply_at end
  where id = c.id;

  update public.conversation_members set last_message_at = m.created_at, archived_at = null, last_read_message_id = m.id
  where conversation_id = c.id and user_id = p_sender_id;
  update public.conversation_members set last_message_at = m.created_at, archived_at = null, unread_count = unread_count + 1
  where conversation_id = c.id and user_id = v_other
  returning last_read_message_id into v_read;

  perform private.broadcast_to_user(u, 'message.new',
    jsonb_build_object('conversation_id', c.id, 'message_id', m.id, 'sender_id', p_sender_id))
  from unnest(array[c.starter_id, c.recipient_id]) u;

  if p_notify then
    -- Okunana kadar sohbet başına tek bildirim
    perform private.notify(v_other, 'messages', 'message.new',
      (select p.display_name from public.profiles p where p.id = p_sender_id), v_preview,
      jsonb_build_object('route', '/mesajlar?sohbet=' || c.id, 'conversation_id', c.id), p_sender_id,
      format('message:%s:%s', c.id, coalesce(v_read, 0)));
  end if;
  return m;
end
$$;

comment on function private.open_conversation(uuid, uuid, uuid) is 'Sohbeti bulur ya da açar (engel, kapalı hesap ve günlük yeni sohbet sınırı denetlenir).';
comment on function private.post_message(uuid, uuid, public.message_type, text, text, text, uuid, uuid, text, boolean) is
  'Mesaj yazmanın tek yolu: sohbet özeti, okunmamış sayacı, message.new olayı ve bildirim burada üretilir.';

-- ── JSON biçimleri ─────────────────────────────────────────────────────────
create or replace function private.offer_summary(o public.offers)
returns text
language sql
stable
as $$
  select case o.kind
    when 'price' then 'Fiyat teklifi: ' || private.fmt_tl(o.amount)
    when 'rental' then format('Kira talebi: %s – %s', private.fmt_date(o.start_date), private.fmt_date(o.end_date))
    when 'bulk_order' then format('Toplu sipariş: %s %s', trim_scale(o.quantity), coalesce(o.quantity_unit, ''))
    when 'appointment' then 'Randevu talebi: ' || private.fmt_datetime(o.scheduled_at)
    when 'application' then case when o.details ->> 'direction' = 'invite' then 'İş teklifi' else 'İş başvurusu' end
      || coalesce(': ' || private.fmt_tl(o.amount), '')
    when 'transport' then concat_ws(' • ', 'Taşıma talebi', (o.details #>> '{from,province_name}') || ' → ' || (o.details #>> '{to,province_name}'),
      private.fmt_date(o.start_date), private.fmt_tl(o.amount))
  end
$$;

create or replace function private.offer_json(o public.offers)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', o.id, 'kind', o.kind, 'status', o.status, 'conversation_id', o.conversation_id, 'listing_id', o.listing_id,
    'sender_id', o.sender_id, 'recipient_id', o.recipient_id,
    'amount', o.amount, 'quantity', o.quantity, 'quantity_unit', o.quantity_unit,
    'start_date', o.start_date, 'end_date', o.end_date, 'scheduled_at', o.scheduled_at, 'details', o.details,
    'note', o.note, 'response_note', o.response_note, 'summary', private.offer_summary(o),
    'expires_at', o.expires_at, 'responded_at', o.responded_at, 'created_at', o.created_at,
    'is_mine', o.sender_id = (select auth.uid()),
    'can_respond', o.status = 'pending' and o.recipient_id = (select auth.uid()),
    'can_withdraw', o.status = 'pending' and o.sender_id = (select auth.uid()),
    'can_cancel', o.status = 'accepted' and (select auth.uid()) in (o.sender_id, o.recipient_id))
$$;

create or replace function private.message_json(m public.messages)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', m.id, 'conversation_id', m.conversation_id, 'sender_id', m.sender_id,
    'is_mine', m.sender_id = (select auth.uid()), 'type', m.type,
    'body', case when m.deleted_at is null then m.body end,
    'attachment_path', case when m.deleted_at is null then m.attachment_path end,
    'attachment_name', case when m.deleted_at is null then m.attachment_name end,
    'offer', (select private.offer_json(o) from public.offers o where o.id = m.offer_id),
    'client_id', m.client_id, 'created_at', m.created_at, 'deleted', m.deleted_at is not null)
$$;

create or replace function private.conversation_json(p_conversation_id uuid, p_user_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', c.id, 'created_at', c.created_at,
    'other', private.profile_card_json(m.other_id),
    'listing', private.listing_card_json(c.listing_id),
    'last_message', c.last_message_preview, 'last_message_at', c.last_message_at,
    'last_message_mine', c.last_sender_id = p_user_id,
    'unread_count', m.unread_count, 'archived', m.archived_at is not null,
    'other_last_read_id', (select o.last_read_message_id from public.conversation_members o
                           where o.conversation_id = c.id and o.user_id = m.other_id),
    'is_listing_owner', c.listing_id is not null and c.recipient_id = p_user_id,
    'blocked', private.is_blocked_between(p_user_id, m.other_id))
  from public.conversations c
  join public.conversation_members m on m.conversation_id = c.id and m.user_id = p_user_id
  where c.id = p_conversation_id
$$;

-- ── RPC: sohbet ────────────────────────────────────────────────────────────
create or replace function private.require_conversation(p_id uuid)
returns public.conversations
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  c public.conversations;
begin
  select * into c from public.conversations where id = p_id and auth.uid() in (starter_id, recipient_id);
  if not found then
    perform private.raise_error('not_found', 'Sohbet bulunamadı.', 'PT404');
  end if;
  return c;
end
$$;

-- İlan üzerinden (p_listing_id) ya da doğrudan üyeyle (p_user_id) sohbet açar.
create or replace function public.start_conversation(p_listing_id uuid default null, p_user_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_to uuid := p_user_id;
  v_id uuid;
begin
  if p_listing_id is not null then
    select l.owner_id into v_to from public.listings l
    where l.id = p_listing_id and l.deleted_at is null and l.status in ('active', 'reserved', 'sold');
    if not found then
      perform private.raise_error('not_found', 'Bu ilan yayında değil.', 'PT404');
    end if;
    if v_to = v_uid then
      perform private.raise_error('own_listing', 'Bu ilan sana ait.');
    end if;
  end if;
  if v_to is null then
    perform private.raise_error('missing_field', 'Kime yazacağını seçmelisin.');
  end if;
  v_id := private.open_conversation(v_uid, v_to, p_listing_id);
  -- Ayrı deyim: okuyan işlev, yeni açılan satırı ancak bir sonraki deyimde görür.
  return private.conversation_json(v_id, v_uid);
end
$$;

create or replace function public.list_conversations(
  p_query text default null, p_archived boolean default false, p_before timestamptz default null, p_limit integer default 30
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_limit integer := least(greatest(coalesce(p_limit, 30), 1), 50);
  v_q text := nullif(private.search_normalize(p_query), '');
  v_items jsonb;
  v_next timestamptz;
begin
  select coalesce(jsonb_agg(private.conversation_json(x.conversation_id, v_uid) order by x.last_message_at desc), '[]'::jsonb),
         case when count(*) = v_limit then min(x.last_message_at) end
  into v_items, v_next
  from (
    select m.conversation_id, m.last_message_at
    from public.conversation_members m
    where m.user_id = v_uid and m.last_message_at is not null
      and (m.archived_at is not null) = coalesce(p_archived, false)
      and (p_before is null or m.last_message_at < p_before)
      and (v_q is null or exists (
        select 1 from public.conversations c
        join public.profiles p on p.id = m.other_id
        left join public.listings l on l.id = c.listing_id
        where c.id = m.conversation_id
          and private.search_normalize(concat_ws(' ', p.display_name, l.title, c.last_message_preview)) like '%' || v_q || '%'))
    order by m.last_message_at desc
    limit v_limit
  ) x;
  return jsonb_build_object('items', v_items, 'next_cursor', v_next);
end
$$;

create or replace function public.get_conversation(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  return private.conversation_json((private.require_conversation(p_id)).id, private.require_user());
end
$$;

create or replace function public.list_messages(p_conversation_id uuid, p_before bigint default null, p_limit integer default 40)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  c public.conversations := private.require_conversation(p_conversation_id);
  v_limit integer := least(greatest(coalesce(p_limit, 40), 1), 50);
  v_items jsonb;
  v_next bigint;
begin
  select coalesce(jsonb_agg(private.message_json(m) order by m.id desc), '[]'::jsonb),
         case when count(*) = v_limit then min(m.id) end
  into v_items, v_next
  from (select * from public.messages x
        where x.conversation_id = c.id and (p_before is null or x.id < p_before)
        order by x.id desc limit v_limit) m;
  return jsonb_build_object('items', v_items, 'next_cursor', v_next,
    'other_last_read_id', (select o.last_read_message_id from public.conversation_members o
                           where o.conversation_id = c.id and o.user_id <> auth.uid()));
end
$$;

-- Gövde: {conversation_id | listing_id | user_id, body, attachment_path?, attachment_name?, client_id}
create or replace function public.send_message(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_conversation uuid := private.arg_uuid(p, 'conversation_id', 'Sohbet');
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_body text := private.arg_text(p, 'body', 'Mesaj', 4000);
  v_path text := private.check_own_path(p ->> 'attachment_path', v_uid);
  c public.conversations;
  m public.messages;
begin
  if v_client is not null then
    select * into m from public.messages x where x.sender_id = v_uid and x.client_id = v_client;
    if found then
      return private.message_json(m);
    end if;
  end if;
  if v_body is null and v_path is null then
    perform private.raise_error('missing_field', 'Boş mesaj gönderilemez.');
  end if;
  if not private.hit_rate_limit(v_uid, 'message', private.setting_int('message_minute_limit', 30), interval '1 minute') then
    perform private.raise_error('rate_limited', 'Çok hızlı mesaj gönderiyorsun. Birkaç saniye bekle.');
  end if;
  if v_conversation is null then
    v_conversation := (public.start_conversation(private.arg_uuid(p, 'listing_id', 'İlan'),
                                                 private.arg_uuid(p, 'user_id', 'Üye')) ->> 'id')::uuid;
  end if;
  c := private.require_conversation(v_conversation);
  perform private.check_can_contact(v_uid, case when c.starter_id = v_uid then c.recipient_id else c.starter_id end);

  m := private.post_message(c.id, v_uid,
    case when v_path is null then 'text' when v_path ~* '\.(jpe?g|png|webp)$' then 'image' else 'file' end::public.message_type,
    v_body, v_path, private.arg_text(p, 'attachment_name', 'Dosya adı', 200), null, v_client);
  return private.message_json(m);
end
$$;

create or replace function public.mark_conversation_read(p_conversation_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  c public.conversations := private.require_conversation(p_conversation_id);
begin
  update public.conversation_members set unread_count = 0, last_read_message_id = c.last_message_id
  where conversation_id = c.id and user_id = v_uid
    and (unread_count > 0 or last_read_message_id is distinct from c.last_message_id);
  if not found then
    return;
  end if;
  update public.notifications n set read_at = now()
  where n.user_id = v_uid and n.read_at is null and n.data ->> 'conversation_id' = c.id::text;
  perform private.broadcast_to_user(case when c.starter_id = v_uid then c.recipient_id else c.starter_id end,
    'conversation.read', jsonb_build_object('conversation_id', c.id, 'last_read_id', c.last_message_id));
end
$$;

create or replace function public.archive_conversation(p_conversation_id uuid, p_archived boolean default true)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$
  update public.conversation_members m set archived_at = case when p_archived then now() end
  where m.conversation_id = p_conversation_id and m.user_id = (select auth.uid())
$$;

create or replace function public.delete_message(p_id bigint)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  m public.messages;
begin
  update public.messages set deleted_at = now()
  where id = p_id and sender_id = private.require_user() and deleted_at is null
    and type in ('text', 'image', 'file') and created_at > now() - interval '1 hour'
  returning * into m;
  if not found then
    perform private.raise_error('message_not_deletable', 'Yalnızca son bir saatte gönderdiğin mesajı silebilirsin.');
  end if;
  update public.conversations set last_message_preview = 'Mesaj silindi' where id = m.conversation_id and last_message_id = m.id;
  perform private.broadcast_to_user(u, 'message.new', jsonb_build_object('conversation_id', m.conversation_id, 'message_id', m.id))
  from public.conversations c, unnest(array[c.starter_id, c.recipient_id]) u where c.id = m.conversation_id;
end
$$;

create or replace function public.reveal_contact_phone(p_conversation_id uuid)
returns text
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  c public.conversations := private.require_conversation(p_conversation_id);
begin
  return private.reveal_phone(case when c.starter_id = auth.uid() then c.recipient_id else c.starter_id end, c.listing_id);
end
$$;

comment on function public.start_conversation(uuid, uuid) is 'İlan sahibiyle (p_listing_id) ya da bir üyeyle (p_user_id) sohbeti bulur / açar; sohbet belgesini döndürür. Hatalar: own_listing, blocked, rate_limited.';
comment on function public.list_conversations(text, boolean, timestamptz, integer) is 'Sohbetlerim (son mesaja göre, imleçli). p_query: üye adı, ilan başlığı veya son mesajda arar.';
comment on function public.list_messages(uuid, bigint, integer) is 'Mesajlar (yeniden eskiye, imleçli); teklif mesajlarında offer belgesi gömülüdür.';
comment on function public.send_message(jsonb) is 'Mesaj gönderir: {conversation_id | listing_id | user_id, body, attachment_path?, attachment_name?, client_id}. Aynı client_id ikinci kez yazılmaz.';
comment on function public.mark_conversation_read(uuid) is 'Sohbeti okundu yapar (sayaç, bildirim ve karşı tarafa conversation.read olayı).';
comment on function public.delete_message(bigint) is 'Kendi mesajımı siler (ilk bir saat içinde; teklif kartları silinmez).';
comment on function public.reveal_contact_phone(uuid) is 'Sohbet ettiğim üyenin telefonu (izin verdiyse; kayıt ve sınır reveal_seller_phone ile aynıdır).';

-- ── RPC: teklifler ─────────────────────────────────────────────────────────
-- Bütün teklif türlerinin ortak oluşturucusu (10_services da bunu kullanır).
create or replace function private.create_offer(
  p_kind public.offer_kind, p_sender uuid, p_recipient uuid, p_listing_id uuid, p jsonb,
  p_amount numeric default null, p_details jsonb default '{}'::jsonb, p_expires_at timestamptz default null
)
returns public.offers
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_conversation uuid;
  o public.offers;
begin
  if v_client is not null then
    select * into o from public.offers x where x.sender_id = p_sender and x.client_id = v_client;
    if found then
      return o;
    end if;
  end if;
  if not private.hit_rate_limit(p_sender, 'offer', private.setting_int('offer_hourly_limit', 20), interval '1 hour') then
    perform private.raise_error('rate_limited', 'Kısa sürede çok fazla teklif gönderdin. Biraz sonra tekrar dene.');
  end if;
  perform private.check_can_contact(p_sender, p_recipient);
  v_conversation := private.open_conversation(p_sender, p_recipient, p_listing_id);

  insert into public.offers (kind, conversation_id, listing_id, sender_id, recipient_id, amount, quantity, quantity_unit,
                             start_date, end_date, scheduled_at, details, note, client_id, expires_at)
  values (p_kind, v_conversation, p_listing_id, p_sender, p_recipient, p_amount,
          private.arg_num(p, 'quantity', 'Miktar', 0.01, 9999999), private.arg_text(p, 'quantity_unit', 'Birim', 20),
          private.arg_date(p, 'start_date', 'Başlangıç'), private.arg_date(p, 'end_date', 'Bitiş'),
          (nullif(p ->> 'scheduled_at', ''))::timestamptz, coalesce(p_details, '{}'::jsonb),
          private.arg_text(p, 'note', 'Not', 1000), v_client,
          coalesce(p_expires_at, now() + make_interval(hours => private.setting_int('offer_lifetime_hours', 48))))
  returning * into o;

  perform private.post_message(v_conversation, p_sender, 'offer', o.note, null, null, o.id, null, private.offer_summary(o), false);
  perform private.notify(p_recipient,
    (case when p_kind = 'appointment' then 'appointments' else 'offers' end)::public.notification_category,
    'offer.received', case p_kind when 'price' then 'Yeni fiyat teklifi' when 'rental' then 'Yeni kira talebi'
      when 'bulk_order' then 'Yeni toplu sipariş talebi' when 'appointment' then 'Yeni randevu talebi'
      when 'application' then case when p_details ->> 'direction' = 'invite' then 'Yeni iş teklifi' else 'Yeni iş başvurusu' end
      else 'Yeni taşıma talebi' end,
    concat_ws(' • ', (select l.title from public.listings l where l.id = p_listing_id), private.offer_summary(o)),
    jsonb_build_object('route', '/mesajlar?sohbet=' || v_conversation, 'offer_id', o.id, 'conversation_id', v_conversation),
    p_sender, 'offer:' || o.id);
  return o;
end
$$;

-- Fiyat teklifi / karşı teklif: {listing_id | conversation_id, amount, note?, client_id}
create or replace function public.make_offer(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_listing uuid := private.arg_uuid(p, 'listing_id', 'İlan');
  v_conversation uuid := private.arg_uuid(p, 'conversation_id', 'Sohbet');
  v_amount numeric := private.arg_num(p, 'amount', 'Teklif tutarı', 1, 999999999, true);
  v_recipient uuid;
  v_min integer;
  l public.listings;
  c public.conversations;
  o public.offers;
begin
  if v_conversation is not null then
    c := private.require_conversation(v_conversation);
    v_listing := c.listing_id;
    v_recipient := case when c.starter_id = v_uid then c.recipient_id else c.starter_id end;
  end if;
  select * into l from public.listings where id = v_listing and deleted_at is null;
  if not found or l.status <> 'active' then
    perform private.raise_error('listing_not_active', 'Bu ilan artık teklife açık değil.');
  end if;
  if v_recipient is null then
    if l.owner_id = v_uid then
      perform private.raise_error('own_listing', 'Kendi ilanına teklif veremezsin.');
    end if;
    v_recipient := l.owner_id;
  end if;
  v_min := private.setting_int('offer_min_ratio_pct', 50);
  if l.price > 0 and v_amount < l.price * v_min / 100 then
    perform private.raise_error('offer_too_low', format('Teklif, ilan fiyatının en az %%%s''i olmalıdır.', v_min));
  end if;

  o := private.create_offer('price', v_uid, v_recipient, v_listing, p, v_amount, jsonb_build_object('listing_price', l.price));
  -- Aynı sohbette bekleyen eski fiyat teklifleri kapanır.
  update public.offers x
  set status = case when x.sender_id = v_uid then 'withdrawn' else 'countered' end::public.offer_status
  where x.conversation_id = o.conversation_id and x.kind = 'price' and x.status = 'pending' and x.id <> o.id;
  return private.offer_json(o);
end
$$;

create or replace function private.offer_changed(o public.offers, p_actor uuid, p_message text, p_type text, p_title text)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_other uuid := case when p_actor = o.sender_id then o.recipient_id else o.sender_id end;
begin
  if p_message is not null then
    perform private.post_message(o.conversation_id, p_actor, 'system', p_message, null, null, null, null, p_message, false);
  end if;
  perform private.broadcast_to_user(u, 'offer.updated',
    jsonb_build_object('offer_id', o.id, 'conversation_id', o.conversation_id, 'status', o.status))
  from unnest(array[o.sender_id, o.recipient_id]) u;
  if p_title is not null then
    perform private.notify(v_other,
      (case when o.kind = 'appointment' then 'appointments' else 'offers' end)::public.notification_category, p_type, p_title,
      concat_ws(' • ', (select l.title from public.listings l where l.id = o.listing_id), private.offer_summary(o), o.response_note),
      jsonb_build_object('route', '/mesajlar?sohbet=' || o.conversation_id, 'offer_id', o.id, 'conversation_id', o.conversation_id),
      p_actor, p_type || ':' || o.id);
  end if;
end
$$;

create or replace function public.respond_offer(p_offer_id uuid, p_accept boolean, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.offers;
  v_label text;
begin
  select * into o from public.offers where id = p_offer_id and recipient_id = v_uid for update;
  if not found then
    perform private.raise_error('not_found', 'Teklif bulunamadı.', 'PT404');
  end if;
  if o.status = 'pending' and o.expires_at < now() then
    perform private.raise_error('offer_expired', 'Bu teklifin süresi dolmuş.');
  end if;
  if o.status <> 'pending' then
    perform private.raise_error('invalid_status_transition', 'Bu teklif zaten sonuçlanmış.');
  end if;
  -- Kabulde türe özel kurallar (çakışan tarih, dolu saat …) 10_services tetikleyicisindedir.
  update public.offers
  set status = case when p_accept then 'accepted' else 'rejected' end::public.offer_status,
      responded_at = now(), response_note = nullif(left(btrim(p_note), 1000), '')
  where id = o.id returning * into o;

  v_label := case o.kind when 'price' then 'Teklif' when 'rental' then 'Kira talebi' when 'bulk_order' then 'Sipariş talebi'
    when 'appointment' then 'Randevu' when 'application' then case when o.details ->> 'direction' = 'invite' then 'İş teklifi' else 'Başvuru' end
    else 'Taşıma talebi' end;
  perform private.offer_changed(o, v_uid,
    v_label || case when p_accept then ' kabul edildi.' else ' reddedildi.' end || coalesce(' ' || o.response_note, ''),
    case when p_accept then 'offer.accepted' else 'offer.rejected' end,
    v_label || case when p_accept then ' kabul edildi' else ' reddedildi' end);
  return private.offer_json(o);
end
$$;

create or replace function public.withdraw_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  o public.offers;
begin
  update public.offers set status = 'withdrawn', responded_at = now()
  where id = p_offer_id and sender_id = v_uid and status = 'pending' returning * into o;
  if not found then
    perform private.raise_error('not_found', 'Geri çekilebilecek bir teklif bulunamadı.', 'PT404');
  end if;
  perform private.offer_changed(o, v_uid, 'Teklif geri çekildi.', 'offer.withdrawn', null);
  return private.offer_json(o);
end
$$;

-- Kabul edilmiş randevu / kira / sipariş vb. iki tarafça iptal edilebilir ya da tamamlandı yapılabilir.
create or replace function public.close_offer(p_offer_id uuid, p_completed boolean, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.offers;
begin
  select * into o from public.offers where id = p_offer_id and v_uid in (sender_id, recipient_id) for update;
  if not found then
    perform private.raise_error('not_found', 'Kayıt bulunamadı.', 'PT404');
  end if;
  if o.status <> 'accepted' then
    perform private.raise_error('invalid_status_transition', 'Yalnızca kabul edilmiş bir kayıt kapatılabilir.');
  end if;
  update public.offers
  set status = case when p_completed then 'completed' else 'cancelled' end::public.offer_status,
      response_note = coalesce(nullif(left(btrim(p_note), 1000), ''), response_note)
  where id = o.id returning * into o;
  perform private.offer_changed(o, v_uid,
    case when p_completed then 'Tamamlandı olarak işaretlendi.' else 'İptal edildi.' end || coalesce(' ' || nullif(btrim(p_note), ''), ''),
    case when p_completed then 'offer.completed' else 'offer.cancelled' end,
    case when p_completed then 'İşlem tamamlandı' else 'İşlem iptal edildi' end);
  return private.offer_json(o);
end
$$;

create or replace function public.my_offers(
  p_box text default 'received', p_status public.offer_status default null, p_kind public.offer_kind default null,
  p_page integer default 1, p_page_size integer default 20
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_size integer := least(greatest(coalesce(p_page_size, 20), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_total integer;
  v_items jsonb;
begin
  select count(*) into v_total from public.offers o
  where case when p_box = 'sent' then o.sender_id = v_uid else o.recipient_id = v_uid end
    and (p_status is null or o.status = p_status) and (p_kind is null or o.kind = p_kind);
  select coalesce(jsonb_agg(private.offer_json(o) || jsonb_build_object(
           'listing', private.listing_card_json(o.listing_id),
           'other', private.profile_card_json(case when o.sender_id = v_uid then o.recipient_id else o.sender_id end))
           order by o.created_at desc), '[]'::jsonb) into v_items
  from (select * from public.offers x
        where case when p_box = 'sent' then x.sender_id = v_uid else x.recipient_id = v_uid end
          and (p_status is null or x.status = p_status) and (p_kind is null or x.kind = p_kind)
        order by x.created_at desc limit v_size offset (v_page - 1) * v_size) o;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false, 'page', v_page, 'page_size', v_size);
end
$$;

-- Üst bardaki sayaçlar tek çağrıda.
create or replace function public.my_badges()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'unread_messages', (select coalesce(sum(m.unread_count), 0) from public.conversation_members m
                        where m.user_id = (select auth.uid()) and m.unread_count > 0),
    'unread_notifications', public.unread_notification_count(),
    'pending_offers', (select count(*) from public.offers o where o.recipient_id = (select auth.uid()) and o.status = 'pending'))
$$;

comment on function public.make_offer(jsonb) is 'Fiyat teklifi: {listing_id | conversation_id, amount, note?, client_id}. İlan sahibi sohbet içinden karşı teklif verebilir. Aynı sohbetteki eski bekleyen teklif kapanır. Hatalar: own_listing, listing_not_active, offer_too_low, blocked.';
comment on function public.respond_offer(uuid, boolean, text) is 'Gelen teklifi (her tür) kabul / ret eder. Hatalar: offer_expired, invalid_status_transition ve türe özel çakışmalar (slot_taken, dates_taken).';
comment on function public.close_offer(uuid, boolean, text) is 'Kabul edilmiş kaydı tamamlandı (true) ya da iptal (false) yapar; iki taraf da çağırabilir.';
comment on function public.my_offers(text, public.offer_status, public.offer_kind, integer, integer) is 'Teklif kutum. p_box: received (gelen) | sent (gönderdiğim).';
comment on function public.my_badges() is 'Üst bar sayaçları: {unread_messages, unread_notifications, pending_offers}.';

-- ── Zamanlanmış işler ──────────────────────────────────────────────────────
create or replace function private.expire_offers()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.offers;
  v_count integer := 0;
begin
  for o in
    update public.offers set status = 'expired'
    where id in (select x.id from public.offers x where x.status = 'pending' and x.expires_at < now()
                 order by x.expires_at limit 1000 for update skip locked)
    returning *
  loop
    v_count := v_count + 1;
    perform private.broadcast_to_user(u, 'offer.updated',
      jsonb_build_object('offer_id', o.id, 'conversation_id', o.conversation_id, 'status', o.status))
    from unnest(array[o.sender_id, o.recipient_id]) u;
    perform private.notify(o.sender_id, 'offers', 'offer.expired', 'Teklifinin süresi doldu',
      concat_ws(' • ', (select l.title from public.listings l where l.id = o.listing_id), private.offer_summary(o)),
      jsonb_build_object('route', '/mesajlar?sohbet=' || o.conversation_id, 'offer_id', o.id), null, 'offer.expired:' || o.id);
  end loop;
  return jsonb_build_object('expired', v_count);
end
$$;

-- Satıcı kartındaki "yanıt oranı / süresi": son 90 günde kendisine yazılan sohbetler.
create or replace function private.refresh_response_stats()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_count integer;
begin
  with s as (
    select c.recipient_id,
           round(count(c.first_reply_at) * 100.0 / count(*), 2) as rate,
           (percentile_cont(0.5) within group (order by extract(epoch from c.first_reply_at - c.first_message_at) / 60)
              filter (where c.first_reply_at is not null))::integer as minutes
    from public.conversations c
    where c.first_message_at between now() - interval '90 days' and now() - interval '12 hours'
    group by c.recipient_id having count(*) >= 3
  )
  update public.profiles p set response_rate = s.rate, response_time_minutes = s.minutes
  from s where p.id = s.recipient_id
    and (p.response_rate, p.response_time_minutes) is distinct from (s.rate, s.minutes);
  get diagnostics v_count = row_count;
  return jsonb_build_object('updated', v_count);
end
$$;

insert into private.app_settings (key, value, description) values
  ('offer_min_ratio_pct', '50', 'Fiyat teklifi ilan fiyatının en az yüzde kaçı olabilir')
on conflict (key) do nothing;

-- ── Yetkiler ve zamanlama ──────────────────────────────────────────────────
select private.lock_tables('public.conversations', 'public.conversation_members', 'public.messages', 'public.offers');
select private.expose_rpc(array[
  'public.start_conversation(uuid, uuid)', 'public.list_conversations(text, boolean, timestamptz, integer)',
  'public.get_conversation(uuid)', 'public.list_messages(uuid, bigint, integer)', 'public.send_message(jsonb)',
  'public.mark_conversation_read(uuid)', 'public.archive_conversation(uuid, boolean)', 'public.delete_message(bigint)',
  'public.reveal_contact_phone(uuid)', 'public.make_offer(jsonb)', 'public.respond_offer(uuid, boolean, text)',
  'public.withdraw_offer(uuid)', 'public.close_offer(uuid, boolean, text)',
  'public.my_offers(text, public.offer_status, public.offer_kind, integer, integer)', 'public.my_badges()'
]);

select private.schedule_job('th_messaging_expire_offers', '*/10 * * * *', $$select private.run_job('expire_offers')$$);
select private.schedule_job('th_messaging_response_stats', '10 2 * * *', $$select private.run_job('refresh_response_stats')$$);
