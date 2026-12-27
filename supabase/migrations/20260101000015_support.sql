-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 15 — Destek: sık sorulan sorular ve destek talepleri
--
--  Üye olmayan ziyaretçi de talep açabilir (iletişim bilgisi zorunlu, IP başına sınırlı).
-- ════════════════════════════════════════════════════════════════════════════

create table public.faqs (
  id uuid primary key default gen_random_uuid(),
  question text not null check (char_length(question) between 5 and 200),
  answer text not null check (char_length(answer) between 5 and 3000),
  sort_order smallint not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.faqs is 'Yardım Merkezi soruları (PERSONEL düzenler).';
create index faqs_list_idx on public.faqs (sort_order) where is_published;
select private.setup_content_table('public.faqs');

create or replace function public.list_faqs()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'question', f.question, 'answer', f.answer) order by f.sort_order, f.created_at), '[]'::jsonb)
  from public.faqs f where f.is_published
$$;

create type public.ticket_topic as enum ('listing', 'payment', 'account', 'herd', 'other');
comment on type public.ticket_topic is 'listing (İlan verme), payment (Ödeme ve emanet), account (Hesap ve giriş), herd (Sürü yönetimi), other (Diğer).';
create type public.ticket_status as enum ('open', 'answered', 'closed');
comment on type public.ticket_status is 'open (yanıt bekliyor), answered (yanıtlandı), closed (kapandı).';

create table public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  public_no bigint generated always as identity (start with 1000) unique,
  user_id uuid references public.profiles (id) on delete cascade,
  contact_name text check (contact_name is null or char_length(contact_name) <= 120),
  contact text check (contact is null or char_length(contact) <= 160),
  topic public.ticket_topic not null default 'other',
  is_live boolean not null default false,
  status public.ticket_status not null default 'open',
  assigned_to uuid references auth.users (id) on delete set null,
  last_message_at timestamptz not null default now(),
  client_id uuid,
  created_at timestamptz not null default now(),
  check (user_id is not null or contact is not null)
);
comment on table public.support_tickets is 'Destek talepleri. user_id boşsa ziyaretçi talebidir; yanıt contact adresine verilir.';
comment on column public.support_tickets.is_live is 'Canlı Destek düğmesinden açıldı (kuyrukta öne alınır).';
create index support_tickets_user_idx on public.support_tickets (user_id, last_message_at desc) where user_id is not null;
create index support_tickets_queue_idx on public.support_tickets (status, is_live desc, last_message_at);
create index support_tickets_assigned_idx on public.support_tickets (assigned_to) where assigned_to is not null;
create unique index support_tickets_client_idx on public.support_tickets (client_id) where client_id is not null;

create table public.support_messages (
  id bigint generated always as identity primary key,
  ticket_id uuid not null references public.support_tickets (id) on delete cascade,
  author_id uuid references public.profiles (id) on delete set null,
  is_staff boolean not null default false,
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now()
);
create index support_messages_ticket_idx on public.support_messages (ticket_id, id);
create index support_messages_author_idx on public.support_messages (author_id) where author_id is not null;

create or replace function private.ticket_json(t public.support_tickets, p_full boolean default false)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object('id', t.id, 'public_no', t.public_no, 'topic', t.topic, 'is_live', t.is_live, 'status', t.status,
    'created_at', t.created_at, 'last_message_at', t.last_message_at,
    'preview', (select left(m.body, 160) from public.support_messages m where m.ticket_id = t.id order by m.id desc limit 1))
  || case when private.is_staff() then jsonb_build_object(
       'contact_name', coalesce(t.contact_name, (select p.display_name from public.profiles p where p.id = t.user_id)),
       'contact', coalesce(t.contact, (select coalesce(a.email, a.phone) from public.profile_private a where a.user_id = t.user_id)),
       'user', private.profile_card_json(t.user_id)) else '{}'::jsonb end
  || case when p_full then jsonb_build_object('messages', (
       select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'body', m.body, 'is_staff', m.is_staff, 'created_at', m.created_at) order by m.id), '[]'::jsonb)
       from public.support_messages m where m.ticket_id = t.id)) else '{}'::jsonb end
$$;

-- {topic, body, is_live?, contact_name?, contact? (üye değilse zorunlu), client_id}
create or replace function public.create_ticket(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_contact text := private.arg_text(p, 'contact', 'E-posta veya telefon', 160, v_uid is null, 5);
  v_body text := private.arg_text(p, 'body', 'Mesaj', 4000, true, 5);
  t public.support_tickets;
begin
  if v_client is not null then
    select * into t from public.support_tickets x where x.client_id = v_client and x.user_id is not distinct from v_uid;
    if found then
      return private.ticket_json(t);
    end if;
  end if;
  if v_uid is null and v_contact !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' and private.normalize_phone(v_contact) is null then
    perform private.raise_error('invalid_contact', 'Sana dönebilmemiz için geçerli bir e-posta ya da telefon yaz.');
  end if;
  perform private.enforce_rate_limit('ticket', 'ticket_daily_limit', 10, interval '1 day');
  insert into public.support_tickets (user_id, contact_name, contact, topic, is_live, client_id)
  values (v_uid, private.arg_text(p, 'contact_name', 'Ad soyad', 120), v_contact,
          coalesce(private.arg_enum(p, 'topic', 'Konu', 'public.ticket_topic'), 'other')::public.ticket_topic, private.arg_bool(p, 'is_live'), v_client)
  returning * into t;
  insert into public.support_messages (ticket_id, author_id, body) values (t.id, v_uid, v_body);
  return private.ticket_json(t);
end
$$;

create or replace function private.require_ticket(p_id uuid)
returns public.support_tickets
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  t public.support_tickets;
begin
  select * into t from public.support_tickets x where x.id = p_id and (x.user_id = private.require_user() or private.is_staff());
  if not found then
    perform private.raise_error('not_found', 'Destek talebi bulunamadı.', 'PT404');
  end if;
  return t;
end
$$;

create or replace function public.my_tickets()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.ticket_json(t) order by t.last_message_at desc), '[]'::jsonb)
  from (select * from public.support_tickets x where x.user_id = (select auth.uid()) order by x.last_message_at desc limit 50) t
$$;

create or replace function public.get_ticket(p_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$ select private.ticket_json(private.require_ticket(p_id), true) $$;

create or replace function public.reply_ticket(p_id uuid, p_body text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  t public.support_tickets := private.require_ticket(p_id);
  v_staff boolean := t.user_id is distinct from v_uid;
begin
  perform private.enforce_rate_limit('ticket_reply', 'ticket_reply_hourly_limit', 30, interval '1 hour');
  insert into public.support_messages (ticket_id, author_id, is_staff, body)
  values (t.id, v_uid, v_staff, private.arg_text(jsonb_build_object('body', p_body), 'body', 'Mesaj', 4000, true));
  update public.support_tickets set last_message_at = now(), status = case when v_staff then 'answered' else 'open' end::public.ticket_status,
    assigned_to = case when v_staff then v_uid else assigned_to end
  where id = t.id returning * into t;
  if v_staff and t.user_id is not null then
    perform private.notify(t.user_id, 'system', 'ticket.answered', format('Destek talebin #%s yanıtlandı', t.public_no), left(p_body, 200),
      jsonb_build_object('route', '/yardim?talep=' || t.id, 'ticket_id', t.id), null);
  end if;
  return private.ticket_json(t, true);
end
$$;

create or replace function public.close_ticket(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  t public.support_tickets := private.require_ticket(p_id);
begin
  update public.support_tickets set status = 'closed' where id = t.id returning * into t;
  return private.ticket_json(t, true);
end
$$;

create or replace function public.list_tickets(p_status public.ticket_status default 'open', p_page integer default 1, p_page_size integer default 20)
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
  select count(*) into v_total from (select 1 from public.support_tickets t where t.status = p_status limit 10001) x;
  select coalesce(jsonb_agg(private.ticket_json(t) order by t.is_live desc, t.last_message_at), '[]'::jsonb) into v_items
  from (select * from public.support_tickets x where x.status = p_status order by x.is_live desc, x.last_message_at
        limit v_size offset (v_page - 1) * v_size) t;
  return jsonb_build_object('items', v_items, 'total', least(v_total, 10000), 'total_capped', v_total > 10000, 'page', v_page, 'page_size', v_size);
end
$$;

comment on function public.create_ticket(jsonb) is 'Destek talebi açar; üye olmayan için contact zorunludur. Hatalar: missing_field, invalid_contact, rate_limited.';
comment on function public.reply_ticket(uuid, text) is 'Talebe mesaj ekler; ekip yanıtlayınca üyeye bildirim gider.';
comment on function public.list_tickets(public.ticket_status, integer, integer) is 'PERSONEL: talep kuyruğu (canlı destek önce, en eski önce).';

select private.lock_tables('public.support_tickets', 'public.support_messages');
select private.expose_rpc(array['public.list_faqs()', 'public.create_ticket(jsonb)'], p_to_anon => true);
select private.expose_rpc(array[
  'public.my_tickets()', 'public.get_ticket(uuid)', 'public.reply_ticket(uuid, text)', 'public.close_ticket(uuid)',
  'public.list_tickets(public.ticket_status, integer, integer)'
]);
