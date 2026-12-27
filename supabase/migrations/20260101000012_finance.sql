-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 12 — Finans
--
--  • saved_calculations : üyenin kaydettiği kredi / besi hesapları (hesap istemcide yapılır)
--  • info_cards         : hibe ve sigorta kartları (personel düzenler). Tutar ve tarih YAZILMAZ;
--                         kart resmî kaynağa yönlendirir.
-- ════════════════════════════════════════════════════════════════════════════

create type public.calculation_kind as enum ('loan', 'fattening');

create table public.saved_calculations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  kind public.calculation_kind not null,
  title text check (title is null or char_length(title) <= 120),
  input jsonb not null check (jsonb_typeof(input) = 'object' and pg_column_size(input) <= 4096),
  result jsonb not null check (jsonb_typeof(result) = 'object' and pg_column_size(result) <= 4096),
  client_id uuid,
  created_at timestamptz not null default now()
);
comment on table public.saved_calculations is 'Kayıtlı hesaplamalar. loan: input {amount, months, monthly_rate}, result {installment, total}.';
create index saved_calculations_user_idx on public.saved_calculations (user_id, kind, created_at desc);
create unique index saved_calculations_client_idx on public.saved_calculations (user_id, client_id) where client_id is not null;
select private.lock_tables('public.saved_calculations');

create or replace function public.my_calculations(p_kind public.calculation_kind default null)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(to_jsonb(s) - 'user_id' - 'client_id' order by s.created_at desc), '[]'::jsonb)
  from (select * from public.saved_calculations x
        where x.user_id = (select auth.uid()) and (p_kind is null or x.kind = p_kind)
        order by x.created_at desc limit 100) s
$$;

-- {kind, title?, input, result, client_id}
create or replace function public.save_calculation(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  s public.saved_calculations;
begin
  if jsonb_typeof(p -> 'input') is distinct from 'object' or jsonb_typeof(p -> 'result') is distinct from 'object' then
    perform private.raise_error('invalid_payload', 'Hesaplama bilgisi eksik.');
  end if;
  if (select count(*) from public.saved_calculations x where x.user_id = v_uid) >= 100 then
    perform private.raise_error('calculation_limit', 'En fazla 100 hesaplama saklanabilir. Eskilerden birini sil.');
  end if;
  insert into public.saved_calculations (user_id, kind, title, input, result, client_id)
  values (v_uid, private.arg_enum(p, 'kind', 'Hesap türü', 'public.calculation_kind', true)::public.calculation_kind,
          private.arg_text(p, 'title', 'Başlık', 120), p -> 'input', p -> 'result', private.arg_uuid(p, 'client_id', 'İstek kimliği'))
  on conflict (user_id, client_id) where client_id is not null do update set title = excluded.title
  returning * into s;
  return to_jsonb(s) - 'user_id' - 'client_id';
end
$$;

create or replace function public.delete_calculation(p_id uuid)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$ delete from public.saved_calculations s where s.id = p_id and s.user_id = (select auth.uid()) $$;

-- ── Bilgi kartları ─────────────────────────────────────────────────────────
create type public.info_card_section as enum ('grant', 'insurance');

create table public.info_cards (
  id uuid primary key default gen_random_uuid(),
  section public.info_card_section not null,
  title text not null check (char_length(title) between 2 and 120),
  body text check (body is null or char_length(body) <= 1000),
  items text[] not null default '{}',
  tag text check (tag is null or char_length(tag) <= 40),
  icon text check (icon is null or char_length(icon) <= 40),
  url text check (url is null or url ~ '^https://'),
  sort_order smallint not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.info_cards is 'Hibe / destek ve sigorta bilgi kartları (PERSONEL düzenler).';
create index info_cards_section_idx on public.info_cards (section, sort_order) where is_published;
select private.setup_content_table('public.info_cards');

create or replace function public.finance_content()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'grants', coalesce(jsonb_agg(c.j order by c.sort_order, c.title) filter (where c.section = 'grant'), '[]'::jsonb),
    'insurance', coalesce(jsonb_agg(c.j order by c.sort_order, c.title) filter (where c.section = 'insurance'), '[]'::jsonb))
  from (select i.section, i.sort_order, i.title, to_jsonb(i) - 'section' - 'sort_order' - 'is_published' - 'created_at' as j
        from public.info_cards i where i.is_published) c
$$;

comment on function public.save_calculation(jsonb) is 'Hesaplama kaydeder: {kind: loan | fattening, title?, input, result, client_id}.';
comment on function public.finance_content() is 'Hibe ve sigorta kartları: {grants: [...], insurance: [...]}.';

select private.expose_rpc(array['public.my_calculations(public.calculation_kind)', 'public.save_calculation(jsonb)', 'public.delete_calculation(uuid)']);
select private.expose_rpc(array['public.finance_content()'], p_to_anon => true);
