-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 09 — Sürü yönetimi
--
--  • herd_animals  : hayvan defteri (küpe, ırk, grup, durum, soy)
--  • herd_events   : sağlık ve üreme geçmişi (aşı, hastalık, tedavi, tohumlama, doğum …)
--  • herd_tasks    : aşı takvimi ve yapılacak işler (tekrarlanabilir, hatırlatmalı)
--  • herd_milk     : günlük süt (sürü toplamı ya da hayvan başına)
--  • herd_finance  : gelir ve gider kayıtları
--
--  Bütün kayıtlar yalnızca sahibine aittir; başka hiçbir üye göremez.
-- ════════════════════════════════════════════════════════════════════════════

create type public.herd_group as enum ('milking', 'dry', 'heifer', 'fattening', 'calf', 'other');
comment on type public.herd_group is 'milking (Sağmal), dry (Kuru), heifer (Düve), fattening (Besi), calf (Buzağı), other (Diğer).';
create type public.herd_status as enum ('healthy', 'pregnant', 'dry', 'treatment');
comment on type public.herd_status is 'healthy (Sağlıklı), pregnant (Gebe), dry (Kuruda), treatment (Tedavide).';
create type public.herd_exit as enum ('sold', 'slaughtered', 'died', 'transferred');
create type public.herd_event_type as enum (
  'vaccination', 'deworming', 'illness', 'treatment', 'exam', 'insemination', 'pregnancy_check', 'birth',
  'weighing', 'hoof_care', 'shearing', 'other'
);
comment on type public.herd_event_type is
  'vaccination (Aşı), deworming (Parazit ilacı), illness (Hastalık), treatment (Tedavi), exam (Muayene), insemination (Tohumlama), pregnancy_check (Gebelik kontrolü), birth (Doğum), weighing (Tartım), hoof_care (Tırnak bakımı), shearing (Kırkım), other.';
create type public.finance_kind as enum ('income', 'expense');
create type public.finance_category as enum (
  'feed', 'labor', 'vet', 'energy', 'other_expense', 'milk_sale', 'animal_sale', 'subsidy', 'other_income'
);
comment on type public.finance_category is
  'Gider: feed (Yem), labor (İşçilik), vet (Veteriner ve ilaç), energy (Enerji), other_expense (Diğer). Gelir: milk_sale (Süt satışı), animal_sale (Hayvan satışı), subsidy (Destekleme), other_income (Diğer).';

-- ── Hayvanlar ──────────────────────────────────────────────────────────────
create table public.herd_animals (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  ear_tag text not null check (ear_tag ~ '^TR\d{10,12}$'),
  name text check (name is null or char_length(name) <= 60),
  species public.animal_species not null default 'cattle',
  breed text check (breed is null or char_length(breed) <= 80),
  gender public.gender not null,
  birth_date date,
  birth_approximate boolean not null default false,
  herd_group public.herd_group not null default 'other',
  status public.herd_status not null default 'healthy',
  weight_kg numeric(7, 1) check (weight_kg > 0 and weight_kg < 5000),
  daily_milk_liters numeric(5, 1) not null default 0 check (daily_milk_liters between 0 and 200),
  expected_birth date,
  mother_id uuid references public.herd_animals (id) on delete set null,
  father_id uuid references public.herd_animals (id) on delete set null,
  mother_name text check (mother_name is null or char_length(mother_name) <= 60),
  father_name text check (father_name is null or char_length(father_name) <= 60),
  notes text check (notes is null or char_length(notes) <= 1000),
  photo_path text,
  exit_type public.herd_exit,
  exit_date date,
  client_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((exit_type is null) = (exit_date is null))
);
comment on table public.herd_animals is 'Sürü defteri. Sürüden çıkan (satış, ölüm …) hayvan silinmez; exit_type / exit_date dolar.';
comment on column public.herd_animals.mother_name is 'Anne sürüde kayıtlı değilse adı / küpesi (serbest metin).';
comment on column public.herd_animals.daily_milk_liters is 'Günlük süt verimi: elle girilir ya da son 7 hayvan kaydının ortalamasından güncellenir.';
create unique index herd_animals_tag_idx on public.herd_animals (owner_id, ear_tag) where exit_type is null;
create unique index herd_animals_client_idx on public.herd_animals (owner_id, client_id) where client_id is not null;
create index herd_animals_owner_idx on public.herd_animals (owner_id, created_at desc) where exit_type is null;
create index herd_animals_mother_idx on public.herd_animals (mother_id) where mother_id is not null;
create index herd_animals_father_idx on public.herd_animals (father_id) where father_id is not null;
create trigger herd_animals_set_updated_at before update on public.herd_animals
  for each row execute function private.set_updated_at();

-- İlandaki hayvan ↔ sürü kaydı
alter table public.listing_animals
  add constraint listing_animals_herd_animal_id_fkey
  foreign key (herd_animal_id) references public.herd_animals (id) on delete set null;

create or replace function private.listing_animals_check_herd()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if new.herd_animal_id is not null and not exists (
    select 1 from public.herd_animals h join public.listings l on l.owner_id = h.owner_id
    where h.id = new.herd_animal_id and l.id = new.listing_id) then
    new.herd_animal_id := null;
  end if;
  return new;
end
$$;
create trigger listing_animals_check_herd before insert or update of herd_animal_id on public.listing_animals
  for each row execute function private.listing_animals_check_herd();

-- ── Görevler ve olaylar ────────────────────────────────────────────────────
create table public.herd_tasks (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  type public.herd_event_type not null default 'other',
  title text not null check (char_length(title) between 2 and 120),
  note text check (note is null or char_length(note) <= 1000),
  due_date date not null,
  herd_group public.herd_group,
  animal_ids uuid[] not null default '{}',
  repeat_days integer check (repeat_days between 1 and 1095),
  done_at timestamptz,
  client_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.herd_tasks is 'Aşı takvimi ve yapılacak işler. Hedef: animal_ids doluysa o hayvanlar, herd_group doluysa grup, ikisi de boşsa bütün sürü.';
comment on column public.herd_tasks.repeat_days is 'Tamamlanınca bu kadar gün sonrasına yeni görev açılır (ör. şap aşısı 180).';
create index herd_tasks_owner_due_idx on public.herd_tasks (owner_id, due_date);
create index herd_tasks_reminder_idx on public.herd_tasks (due_date) where done_at is null;
create unique index herd_tasks_client_idx on public.herd_tasks (owner_id, client_id) where client_id is not null;
create trigger herd_tasks_set_updated_at before update on public.herd_tasks
  for each row execute function private.set_updated_at();

create table public.herd_events (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  animal_id uuid not null references public.herd_animals (id) on delete cascade,
  type public.herd_event_type not null,
  title text not null check (char_length(title) between 2 and 120),
  note text check (note is null or char_length(note) <= 1000),
  event_date date not null,
  attachment_path text,
  task_id uuid references public.herd_tasks (id) on delete set null,
  created_at timestamptz not null default now()
);
comment on table public.herd_events is 'Hayvanın sağlık ve üreme geçmişi. Son aşı bilgisi buradan okunur.';
create index herd_events_animal_idx on public.herd_events (animal_id, event_date desc);
create index herd_events_owner_idx on public.herd_events (owner_id, event_date desc);
create index herd_events_task_idx on public.herd_events (task_id) where task_id is not null;

-- ── Süt ────────────────────────────────────────────────────────────────────
create table public.herd_milk (
  id bigint generated always as identity primary key,
  owner_id uuid not null references public.profiles (id) on delete cascade,
  animal_id uuid references public.herd_animals (id) on delete cascade,
  day date not null,
  liters numeric(8, 1) not null check (liters between 0 and 99999),
  created_at timestamptz not null default now()
);
comment on table public.herd_milk is 'Günlük süt. animal_id boşsa sürünün o günkü toplamıdır ve hayvan kayıtlarının toplamına göre önceliklidir.';
create unique index herd_milk_total_idx on public.herd_milk (owner_id, day) where animal_id is null;
create unique index herd_milk_animal_idx on public.herd_milk (animal_id, day) where animal_id is not null;
create index herd_milk_owner_day_idx on public.herd_milk (owner_id, day);

-- ── Gelir ve gider ─────────────────────────────────────────────────────────
create table public.herd_finance (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  kind public.finance_kind not null,
  category public.finance_category not null,
  amount numeric(14, 2) not null check (amount > 0),
  entry_date date not null,
  note text check (note is null or char_length(note) <= 300),
  animal_id uuid references public.herd_animals (id) on delete set null,
  client_id uuid,
  created_at timestamptz not null default now(),
  check ((kind = 'expense') = (category in ('feed', 'labor', 'vet', 'energy', 'other_expense')))
);
comment on table public.herd_finance is 'Çiftlik gelir ve gider kayıtları.';
create index herd_finance_owner_idx on public.herd_finance (owner_id, entry_date desc);
create index herd_finance_animal_idx on public.herd_finance (animal_id) where animal_id is not null;
create unique index herd_finance_client_idx on public.herd_finance (owner_id, client_id) where client_id is not null;

select private.lock_tables('public.herd_animals', 'public.herd_tasks', 'public.herd_events', 'public.herd_milk', 'public.herd_finance');

-- ── JSON biçimleri ─────────────────────────────────────────────────────────
create or replace function private.herd_animal_json(a public.herd_animals)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select to_jsonb(a) - 'owner_id' - 'client_id' || jsonb_build_object(
    'last_vaccine', (select jsonb_build_object('title', e.title, 'date', e.event_date)
                     from public.herd_events e where e.animal_id = a.id and e.type = 'vaccination'
                     order by e.event_date desc, e.created_at desc limit 1))
$$;

-- Görevin hedefindeki (sürüde olan) hayvanlar
create or replace function private.herd_task_animals(t public.herd_tasks)
returns setof uuid
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select a.id from public.herd_animals a
  where a.owner_id = t.owner_id and a.exit_type is null
    and (cardinality(t.animal_ids) = 0 or a.id = any (t.animal_ids))
    and (cardinality(t.animal_ids) > 0 or t.herd_group is null or a.herd_group = t.herd_group)
$$;

create or replace function private.herd_task_json(t public.herd_tasks)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select to_jsonb(t) - 'owner_id' - 'client_id' - 'updated_at' || jsonb_build_object(
    'target_count', (select count(*) from private.herd_task_animals(t)),
    'days_left', t.due_date - private.today())
$$;

create or replace function private.herd_ear_tag(p_text text)
returns text
language plpgsql
immutable
as $$
declare
  v text := upper(regexp_replace(coalesce(p_text, ''), '[\s.-]+', '', 'g'));
begin
  if v !~ '^TR\d{10,12}$' then
    perform private.raise_error('invalid_ear_tag', 'Küpe numarası TR ve ardından 10-12 rakam olmalıdır (ör. TR25 0001 4610).');
  end if;
  return v;
end
$$;

-- ── RPC: hayvanlar ─────────────────────────────────────────────────────────
-- Gövde: {id?, ear_tag, name, species, breed, gender, birth_date, birth_approximate, group, status, weight_kg,
--         daily_milk_liters, expected_birth, mother_id | mother_name, father_id | father_name, notes, photo_path,
--         last_vaccine: {title, date}, client_id}
create or replace function public.save_herd_animal(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_id uuid := private.arg_uuid(p, 'id', 'Hayvan');
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  a public.herd_animals;
  v_vaccine jsonb := nullif(p -> 'last_vaccine', 'null'::jsonb);
begin
  if v_id is null and v_client is not null then
    select * into a from public.herd_animals where owner_id = v_uid and client_id = v_client;
    if found then
      return private.herd_animal_json(a);
    end if;
  end if;
  if v_id is not null then
    select * into a from public.herd_animals where id = v_id and owner_id = v_uid for update;
    if not found then
      perform private.raise_error('not_found', 'Hayvan kaydı bulunamadı.', 'PT404');
    end if;
  else
    if (select count(*) from public.herd_animals h where h.owner_id = v_uid and h.exit_type is null)
         >= private.setting_int('herd_max_animals', 5000) then
      perform private.raise_error('herd_limit', 'Sürü defterindeki en fazla hayvan sayısına ulaştın.');
    end if;
    a.id := gen_random_uuid();
    a.owner_id := v_uid;
    a.client_id := v_client;
    a.created_at := now();
    a.species := 'cattle';
    a.herd_group := 'other';
    a.status := 'healthy';
    a.birth_approximate := false;
    a.daily_milk_liters := 0;
  end if;

  if v_id is null or p ? 'ear_tag' then a.ear_tag := private.herd_ear_tag(p ->> 'ear_tag'); end if;
  if p ? 'name' then a.name := private.arg_text(p, 'name', 'İsim', 60); end if;
  if p ? 'species' then a.species := private.arg_enum(p, 'species', 'Tür', 'public.animal_species', true); end if;
  if p ? 'breed' then a.breed := private.arg_text(p, 'breed', 'Irk', 80); end if;
  if v_id is null or p ? 'gender' then a.gender := private.arg_enum(p, 'gender', 'Cinsiyet', 'public.gender', true); end if;
  if p ? 'birth_date' then a.birth_date := private.arg_date(p, 'birth_date', 'Doğum tarihi'); end if;
  a.birth_approximate := private.arg_bool(p, 'birth_approximate', a.birth_approximate);
  if p ? 'group' then a.herd_group := private.arg_enum(p, 'group', 'Grup', 'public.herd_group', true); end if;
  if p ? 'status' then a.status := private.arg_enum(p, 'status', 'Durum', 'public.herd_status', true); end if;
  if p ? 'weight_kg' then a.weight_kg := private.arg_num(p, 'weight_kg', 'Ağırlık', 1, 4999); end if;
  if p ? 'daily_milk_liters' then a.daily_milk_liters := coalesce(private.arg_num(p, 'daily_milk_liters', 'Günlük süt', 0, 200), 0); end if;
  if p ? 'expected_birth' then a.expected_birth := private.arg_date(p, 'expected_birth', 'Beklenen doğum'); end if;
  if p ? 'notes' then a.notes := private.arg_text(p, 'notes', 'Not', 1000); end if;
  if p ? 'photo_path' then a.photo_path := private.check_own_path(p ->> 'photo_path', v_uid); end if;
  if p ? 'mother_name' then a.mother_name := private.arg_text(p, 'mother_name', 'Anne', 60); end if;
  if p ? 'father_name' then a.father_name := private.arg_text(p, 'father_name', 'Baba', 60); end if;
  if p ? 'mother_id' then a.mother_id := private.arg_uuid(p, 'mother_id', 'Anne'); end if;
  if p ? 'father_id' then a.father_id := private.arg_uuid(p, 'father_id', 'Baba'); end if;

  if a.birth_date > private.today() then
    perform private.raise_error('invalid_birth_date', 'Doğum tarihi ileri bir tarih olamaz.');
  end if;
  if a.gender = 'male' and (a.status = 'pregnant' or a.expected_birth is not null or a.daily_milk_liters > 0) then
    perform private.raise_error('invalid_gender', 'Erkek hayvan için gebelik veya süt bilgisi girilemez.');
  end if;
  if (a.mother_id is not null and not exists (select 1 from public.herd_animals m where m.id = a.mother_id and m.owner_id = v_uid and m.gender = 'female' and m.id <> a.id))
     or (a.father_id is not null and not exists (select 1 from public.herd_animals m where m.id = a.father_id and m.owner_id = v_uid and m.gender = 'male' and m.id <> a.id)) then
    perform private.raise_error('invalid_parent', 'Anne sürüdeki dişi, baba sürüdeki erkek bir hayvan olmalıdır.');
  end if;
  if a.status <> 'pregnant' then
    a.expected_birth := null;
  end if;
  if a.exit_type is null and exists (
    select 1 from public.herd_animals h where h.owner_id = v_uid and h.ear_tag = a.ear_tag and h.exit_type is null and h.id <> a.id) then
    perform private.raise_error('already_exists', 'Bu küpe numarası sürünüzde zaten kayıtlı.');
  end if;
  a.updated_at := now();

  if v_id is null then
    insert into public.herd_animals select a.*;
  else
    update public.herd_animals h set
      ear_tag = a.ear_tag, name = a.name, species = a.species, breed = a.breed, gender = a.gender,
      birth_date = a.birth_date, birth_approximate = a.birth_approximate, herd_group = a.herd_group, status = a.status,
      weight_kg = a.weight_kg, daily_milk_liters = a.daily_milk_liters, expected_birth = a.expected_birth,
      mother_id = a.mother_id, father_id = a.father_id, mother_name = a.mother_name, father_name = a.father_name,
      notes = a.notes, photo_path = a.photo_path
    where h.id = a.id;
  end if;

  if v_vaccine is not null and nullif(btrim(v_vaccine ->> 'title'), '') is not null then
    insert into public.herd_events (owner_id, animal_id, type, title, event_date)
    values (v_uid, a.id, 'vaccination', private.arg_text(v_vaccine, 'title', 'Aşı', 120, true, 2),
            coalesce(private.arg_date(v_vaccine, 'date', 'Aşı tarihi'), private.today()));
  end if;
  return private.herd_animal_json(a);
end
$$;

create or replace function public.list_herd_animals(
  p_query text default null, p_group public.herd_group default null, p_status public.herd_status default null,
  p_exited boolean default false, p_page integer default 1, p_page_size integer default 50
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_size integer := least(greatest(coalesce(p_page_size, 50), 1), 50);
  v_page integer := greatest(coalesce(p_page, 1), 1);
  v_q text := nullif(private.tr_normalize(p_query), '');
  v_tag text := nullif(regexp_replace(upper(coalesce(p_query, '')), '[^A-Z0-9]', '', 'g'), '');
  v_total integer;
  v_items jsonb;
begin
  with hits as (
    select a.* from public.herd_animals a
    where a.owner_id = v_uid and (a.exit_type is not null) = coalesce(p_exited, false)
      and (p_group is null or a.herd_group = p_group) and (p_status is null or a.status = p_status)
      and (v_q is null or private.tr_normalize(concat_ws(' ', a.name, a.breed)) like '%' || v_q || '%'
           or (v_tag ~ '\d' and a.ear_tag like '%' || v_tag || '%'))
  )
  select (select count(*) from hits),
         (select coalesce(jsonb_agg(private.herd_animal_json(h) order by h.created_at desc, h.id), '[]'::jsonb)
          from (select * from hits order by created_at desc, id limit v_size offset (v_page - 1) * v_size) h)
  into v_total, v_items;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false, 'page', v_page, 'page_size', v_size);
end
$$;

-- PDF / Excel raporu: sürünün tamamı tek çağrıda.
create or replace function public.export_herd_animals()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.herd_animal_json(a) order by a.herd_group, a.ear_tag), '[]'::jsonb)
  from (select * from public.herd_animals x where x.owner_id = (select auth.uid()) and x.exit_type is null
        order by x.herd_group, x.ear_tag limit 5000) a
$$;

create or replace function private.herd_parent_json(p_id uuid, p_name text)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select case when p_id is not null
    then (select jsonb_build_object('id', h.id, 'name', coalesce(h.name, h.ear_tag), 'ear_tag', h.ear_tag)
          from public.herd_animals h where h.id = p_id)
    when p_name is not null then jsonb_build_object('name', p_name) end
$$;

create or replace function public.get_herd_animal(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  a public.herd_animals;
  m public.herd_animals;
  f public.herd_animals;
  v_calving date;
begin
  select * into a from public.herd_animals where id = p_id and owner_id = private.require_user();
  if not found then
    perform private.raise_error('not_found', 'Hayvan kaydı bulunamadı.', 'PT404');
  end if;
  select * into m from public.herd_animals where id = a.mother_id;
  select * into f from public.herd_animals where id = a.father_id;
  -- Laktasyon son doğumla başlar; doğum kaydı yoksa son 10 ay alınır.
  select max(e.event_date) into v_calving from public.herd_events e where e.animal_id = a.id and e.type = 'birth';
  v_calving := greatest(coalesce(v_calving, private.today() - 304), private.today() - 457);

  return private.herd_animal_json(a) || jsonb_build_object(
    'pedigree', jsonb_build_object(
      'mother', private.herd_parent_json(a.mother_id, a.mother_name),
      'father', private.herd_parent_json(a.father_id, a.father_name),
      'maternal_grandmother', private.herd_parent_json(m.mother_id, m.mother_name),
      'maternal_grandfather', private.herd_parent_json(m.father_id, m.father_name),
      'paternal_grandmother', private.herd_parent_json(f.mother_id, f.mother_name),
      'paternal_grandfather', private.herd_parent_json(f.father_id, f.father_name)),
    'offspring_count', (select count(*) from public.herd_animals c where c.mother_id = a.id or c.father_id = a.id),
    'lactation', (select coalesce(jsonb_agg(jsonb_build_object('month', t.month, 'liters', t.avg) order by t.month), '[]'::jsonb)
                  from (select (r.day - v_calving) / 30 + 1 as month, round(avg(r.liters), 1) as avg
                        from public.herd_milk r where r.animal_id = a.id and r.day >= v_calving
                        group by 1 order by 1 limit 15) t),
    'events', (select coalesce(jsonb_agg(to_jsonb(e) - 'owner_id' - 'animal_id' order by e.event_date desc, e.created_at desc), '[]'::jsonb)
               from (select * from public.herd_events x where x.animal_id = a.id
                     order by x.event_date desc, x.created_at desc limit 50) e));
end
$$;

-- Sürüden çıkış (satış / kesim / ölüm / devir). Satış tutarı girilirse gelir kaydı açılır.
create or replace function public.exit_herd_animal(p_id uuid, p_type public.herd_exit, p_date date default null, p_amount numeric default null)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  a public.herd_animals;
  v_date date := least(coalesce(p_date, private.today()), private.today());
begin
  update public.herd_animals set exit_type = p_type, exit_date = v_date
  where id = p_id and owner_id = v_uid and exit_type is null returning * into a;
  if not found then
    perform private.raise_error('not_found', 'Hayvan kaydı bulunamadı.', 'PT404');
  end if;
  if p_amount > 0 and p_type in ('sold', 'slaughtered') then
    insert into public.herd_finance (owner_id, kind, category, amount, entry_date, note, animal_id)
    values (v_uid, 'income', 'animal_sale', p_amount, v_date, concat_ws(' • ', a.name, a.ear_tag), a.id);
  end if;
end
$$;

-- Yanlış girilen kaydı tümüyle siler.
create or replace function public.delete_herd_animal(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  delete from public.herd_animals where id = p_id and owner_id = private.require_user();
  if not found then
    perform private.raise_error('not_found', 'Hayvan kaydı bulunamadı.', 'PT404');
  end if;
end
$$;

-- ── RPC: sağlık olayı ──────────────────────────────────────────────────────
create or replace function public.save_herd_event(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_animal uuid := private.arg_uuid(p, 'animal_id', 'Hayvan', true);
  v_type public.herd_event_type := private.arg_enum(p, 'type', 'Kayıt türü', 'public.herd_event_type', true);
  v_date date := coalesce(private.arg_date(p, 'event_date', 'Tarih'), private.today());
  e public.herd_events;
begin
  if not exists (select 1 from public.herd_animals a where a.id = v_animal and a.owner_id = v_uid) then
    perform private.raise_error('not_found', 'Hayvan kaydı bulunamadı.', 'PT404');
  end if;
  if v_date > private.today() then
    perform private.raise_error('invalid_event_date', 'İleri tarihli iş için takvime görev ekleyin.');
  end if;
  insert into public.herd_events (owner_id, animal_id, type, title, note, event_date, attachment_path)
  values (v_uid, v_animal, v_type, private.arg_text(p, 'title', 'Başlık', 120, true, 2), private.arg_text(p, 'note', 'Not', 1000),
          v_date, private.check_own_path(p ->> 'attachment_path', v_uid))
  returning * into e;
  -- Olay, hayvanın güncel durumuna yansır.
  update public.herd_animals a set
    status = case
      when v_type = 'illness' then 'treatment'
      when v_type = 'birth' then 'healthy'
      when v_type = 'pregnancy_check' and private.arg_bool(p, 'positive') then 'pregnant'
      else a.status end,
    expected_birth = case
      when v_type = 'birth' then null
      when v_type = 'pregnancy_check' and private.arg_bool(p, 'positive')
        then coalesce(private.arg_date(p, 'expected_birth', 'Beklenen doğum'), a.expected_birth)
      else a.expected_birth end,
    herd_group = case when v_type = 'birth' and a.species in ('cattle', 'buffalo') then 'milking' else a.herd_group end,
    weight_kg = case when v_type = 'weighing' then coalesce(private.arg_num(p, 'weight_kg', 'Ağırlık', 1, 4999), a.weight_kg) else a.weight_kg end
  where a.id = v_animal and a.exit_type is null;
  return to_jsonb(e) - 'owner_id';
end
$$;

create or replace function public.delete_herd_event(p_id uuid)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$ delete from public.herd_events e where e.id = p_id and e.owner_id = (select auth.uid()) $$;

-- ── RPC: görevler (aşı takvimi) ────────────────────────────────────────────
create or replace function public.save_herd_task(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_id uuid := private.arg_uuid(p, 'id', 'Görev');
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_animals uuid[];
  t public.herd_tasks;
begin
  if v_id is null and v_client is not null then
    select * into t from public.herd_tasks where owner_id = v_uid and client_id = v_client;
    if found then
      return private.herd_task_json(t);
    end if;
  end if;
  if p ? 'animal_ids' then
    select coalesce(array_agg(a.id), '{}') into v_animals from public.herd_animals a
    where a.owner_id = v_uid and a.id::text = any (coalesce(private.jsonb_text_array(p -> 'animal_ids'), '{}'));
  end if;
  if v_id is null then
    if (select count(*) from public.herd_tasks x where x.owner_id = v_uid and x.done_at is null) >= 500 then
      perform private.raise_error('task_limit', 'Takvimde en fazla 500 bekleyen iş olabilir.');
    end if;
    insert into public.herd_tasks (owner_id, type, title, note, due_date, herd_group, animal_ids, repeat_days, client_id)
    values (v_uid, coalesce(private.arg_enum(p, 'type', 'Tür', 'public.herd_event_type'), 'other')::public.herd_event_type,
            private.arg_text(p, 'title', 'Başlık', 120, true, 2), private.arg_text(p, 'note', 'Not', 1000),
            private.arg_date(p, 'due_date', 'Tarih', true), private.arg_enum(p, 'group', 'Grup', 'public.herd_group')::public.herd_group,
            coalesce(v_animals, '{}'), private.arg_int(p, 'repeat_days', 'Tekrar', 1, 1095), v_client)
    returning * into t;
  else
    update public.herd_tasks x set
      type = coalesce(private.arg_enum(p, 'type', 'Tür', 'public.herd_event_type')::public.herd_event_type, x.type),
      title = coalesce(private.arg_text(p, 'title', 'Başlık', 120, false, 2), x.title),
      note = case when p ? 'note' then private.arg_text(p, 'note', 'Not', 1000) else x.note end,
      due_date = coalesce(private.arg_date(p, 'due_date', 'Tarih'), x.due_date),
      herd_group = case when p ? 'group' then private.arg_enum(p, 'group', 'Grup', 'public.herd_group')::public.herd_group else x.herd_group end,
      animal_ids = coalesce(v_animals, x.animal_ids),
      repeat_days = case when p ? 'repeat_days' then private.arg_int(p, 'repeat_days', 'Tekrar', 1, 1095) else x.repeat_days end
    where x.id = v_id and x.owner_id = v_uid returning * into t;
    if not found then
      perform private.raise_error('not_found', 'Görev bulunamadı.', 'PT404');
    end if;
  end if;
  return private.herd_task_json(t);
end
$$;

-- Görevi tamamlar: aşı / ilaç / bakım ise hedefteki her hayvanın geçmişine yazılır,
-- tekrarlı ise bir sonraki görev açılır.
create or replace function public.complete_herd_task(p_id uuid, p_date date default null)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_date date := least(coalesce(p_date, private.today()), private.today());
  t public.herd_tasks;
  v_next public.herd_tasks;
begin
  update public.herd_tasks set done_at = now()
  where id = p_id and owner_id = v_uid and done_at is null returning * into t;
  if not found then
    perform private.raise_error('not_found', 'Bekleyen görev bulunamadı.', 'PT404');
  end if;
  if t.type <> 'other' then
    insert into public.herd_events (owner_id, animal_id, type, title, note, event_date, task_id)
    select v_uid, x, t.type, t.title, t.note, v_date, t.id from private.herd_task_animals(t) x;
  end if;
  if t.repeat_days is not null then
    insert into public.herd_tasks (owner_id, type, title, note, due_date, herd_group, animal_ids, repeat_days)
    values (v_uid, t.type, t.title, t.note, v_date + t.repeat_days, t.herd_group, t.animal_ids, t.repeat_days)
    returning * into v_next;
  end if;
  return private.herd_task_json(t) || jsonb_build_object(
    'next', case when v_next.id is not null then private.herd_task_json(v_next) end);
end
$$;

create or replace function public.delete_herd_task(p_id uuid)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$ delete from public.herd_tasks t where t.id = p_id and t.owner_id = (select auth.uid()) $$;

-- Takvim ayı: verilen aralıktaki görevler (bekleyen + tamamlanan) ve beklenen doğumlar.
create or replace function public.herd_calendar(p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  if p_to < p_from or p_to - p_from > 366 then
    perform private.raise_error('invalid_range', 'En çok bir yıllık aralık istenebilir.');
  end if;
  return jsonb_build_object(
    'tasks', (select coalesce(jsonb_agg(private.herd_task_json(t) order by t.due_date, t.created_at), '[]'::jsonb)
              from (select * from public.herd_tasks x where x.owner_id = v_uid and x.due_date between p_from and p_to
                    order by x.due_date limit 500) t),
    'births', (select coalesce(jsonb_agg(jsonb_build_object('animal_id', a.id, 'name', coalesce(a.name, a.ear_tag), 'date', a.expected_birth)
                 order by a.expected_birth), '[]'::jsonb)
               from public.herd_animals a
               where a.owner_id = v_uid and a.exit_type is null and a.expected_birth between p_from and p_to));
end
$$;

-- ── RPC: süt ───────────────────────────────────────────────────────────────
-- {day, liters, animal_id?}. Aynı günün kaydı güncellenir; liters boşsa kayıt silinir.
create or replace function public.record_herd_milk(p jsonb)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_animal uuid := private.arg_uuid(p, 'animal_id', 'Hayvan');
  v_day date := coalesce(private.arg_date(p, 'day', 'Tarih'), private.today());
  v_liters numeric := private.arg_num(p, 'liters', 'Süt miktarı', 0, case when v_animal is null then 99999 else 200 end);
begin
  if v_day > private.today() or v_day < private.today() - 730 then
    perform private.raise_error('invalid_day', 'Süt kaydı bugün ya da geçmiş (en çok 2 yıl) bir gün için girilebilir.');
  end if;
  if v_animal is not null and not exists (
    select 1 from public.herd_animals a where a.id = v_animal and a.owner_id = v_uid and a.gender = 'female') then
    perform private.raise_error('not_found', 'Süt kaydı yalnızca sürüdeki dişi bir hayvana girilebilir.', 'PT404');
  end if;
  if v_liters is null then
    delete from public.herd_milk m where m.owner_id = v_uid and m.day = v_day and m.animal_id is not distinct from v_animal;
  elsif v_animal is null then
    insert into public.herd_milk (owner_id, day, liters) values (v_uid, v_day, v_liters)
    on conflict (owner_id, day) where animal_id is null do update set liters = excluded.liters;
  else
    insert into public.herd_milk (owner_id, animal_id, day, liters) values (v_uid, v_animal, v_day, v_liters)
    on conflict (animal_id, day) where animal_id is not null do update set liters = excluded.liters;
  end if;
  if v_animal is not null then
    update public.herd_animals a set daily_milk_liters = coalesce((
      select round(avg(x.liters), 1) from (select m.liters from public.herd_milk m where m.animal_id = v_animal
                                           order by m.day desc limit 7) x), a.daily_milk_liters)
    where a.id = v_animal;
  end if;
end
$$;

-- Sürünün gün gün toplam sütü (sürü toplamı girilmişse o, yoksa hayvan kayıtlarının toplamı)
create or replace function private.herd_milk_days(p_owner uuid, p_from date, p_to date)
returns table (day date, liters numeric)
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select m.day, coalesce(max(m.liters) filter (where m.animal_id is null), sum(m.liters) filter (where m.animal_id is not null))
  from public.herd_milk m
  where m.owner_id = p_owner and m.day between p_from and p_to
  group by m.day
$$;

-- ── RPC: gelir ve gider ────────────────────────────────────────────────────
create or replace function public.save_herd_finance(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_id uuid := private.arg_uuid(p, 'id', 'Kayıt');
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_category public.finance_category := private.arg_enum(p, 'category', 'Kategori', 'public.finance_category', true);
  v_kind public.finance_kind := case when v_category in ('feed', 'labor', 'vet', 'energy', 'other_expense') then 'expense' else 'income' end;
  v_amount numeric := private.arg_num(p, 'amount', 'Tutar', 0.01, 999999999, true);
  v_date date := coalesce(private.arg_date(p, 'entry_date', 'Tarih'), private.today());
  f public.herd_finance;
begin
  if v_date > private.today() + 1 or v_date < private.today() - 3650 then
    perform private.raise_error('invalid_entry_date', 'Tarih bugün ya da geçmiş bir gün olmalıdır.');
  end if;
  if v_id is not null then
    update public.herd_finance x set kind = v_kind, category = v_category, amount = v_amount, entry_date = v_date,
      note = private.arg_text(p, 'note', 'Not', 300)
    where x.id = v_id and x.owner_id = v_uid returning * into f;
    if not found then
      perform private.raise_error('not_found', 'Kayıt bulunamadı.', 'PT404');
    end if;
  else
    insert into public.herd_finance (owner_id, kind, category, amount, entry_date, note, client_id)
    values (v_uid, v_kind, v_category, v_amount, v_date, private.arg_text(p, 'note', 'Not', 300), v_client)
    on conflict (owner_id, client_id) where client_id is not null do update set note = excluded.note
    returning * into f;
  end if;
  return to_jsonb(f) - 'owner_id' - 'client_id';
end
$$;

create or replace function public.delete_herd_finance(p_id uuid)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$ delete from public.herd_finance f where f.id = p_id and f.owner_id = (select auth.uid()) $$;

create or replace function public.list_herd_finance(p_month date default null, p_page integer default 1, p_page_size integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_size integer := least(greatest(coalesce(p_page_size, 30), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_from date := date_trunc('month', p_month)::date;
  v_total integer;
  v_items jsonb;
begin
  select count(*) into v_total from public.herd_finance f
  where f.owner_id = v_uid and (v_from is null or f.entry_date >= v_from and f.entry_date < v_from + interval '1 month');
  select coalesce(jsonb_agg(to_jsonb(f) - 'owner_id' - 'client_id' order by f.entry_date desc, f.created_at desc), '[]'::jsonb) into v_items
  from (select * from public.herd_finance x
        where x.owner_id = v_uid and (v_from is null or x.entry_date >= v_from and x.entry_date < v_from + interval '1 month')
        order by x.entry_date desc, x.created_at desc limit v_size offset (v_page - 1) * v_size) f;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false, 'page', v_page, 'page_size', v_size);
end
$$;

-- ── RPC: genel bakış ───────────────────────────────────────────────────────
create or replace function public.herd_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_today date := private.today();
  v_month date := date_trunc('month', private.today())::date;
  v_total integer;
  v_before integer;
  v_estimate numeric;
  v_milk_today numeric;
  v_milk_prev numeric;
  v_last record;
  v_income numeric;
  v_expense numeric;
  v_net_prev numeric;
begin
  select count(*) filter (where a.exit_type is null),
         count(*) filter (where a.created_at < now() - interval '30 days' and (a.exit_date is null or a.exit_date > v_today - 30)),
         sum(a.daily_milk_liters) filter (where a.exit_type is null)
  into v_total, v_before, v_estimate
  from public.herd_animals a where a.owner_id = v_uid;

  select d.liters into v_milk_today from private.herd_milk_days(v_uid, v_today, v_today) d;
  select d.day, d.liters into v_last from private.herd_milk_days(v_uid, v_today - 30, v_today) d order by d.day desc limit 1;
  select avg(d.liters) into v_milk_prev from private.herd_milk_days(v_uid, coalesce(v_last.day, v_today) - 7, coalesce(v_last.day, v_today) - 1) d;

  select coalesce(sum(f.amount) filter (where f.kind = 'income' and f.entry_date >= v_month), 0),
         coalesce(sum(f.amount) filter (where f.kind = 'expense' and f.entry_date >= v_month), 0),
         coalesce(sum(case f.kind when 'income' then f.amount else -f.amount end) filter (where f.entry_date < v_month), 0)
  into v_income, v_expense, v_net_prev
  from public.herd_finance f where f.owner_id = v_uid and f.entry_date >= v_month - interval '1 month';

  return jsonb_build_object(
    'animal_count', v_total,
    'animal_delta_pct', private.delta_pct(v_total, v_before),
    'milk', jsonb_build_object(
      'today', v_milk_today, 'last_day', v_last.day, 'last_liters', v_last.liters,
      'estimated', coalesce(v_estimate, 0),
      'delta_pct', private.delta_pct(v_last.liters, v_milk_prev),
      'days', (select coalesce(jsonb_agg(jsonb_build_object('day', d.day, 'liters', d.liters) order by d.day), '[]'::jsonb)
               from private.herd_milk_days(v_uid, v_today - 29, v_today) d)),
    'group_counts', (select coalesce(jsonb_object_agg(g.herd_group, g.n), '{}'::jsonb) from (
        select a.herd_group, count(*) as n from public.herd_animals a
        where a.owner_id = v_uid and a.exit_type is null group by a.herd_group) g),
    'pregnant_count', (select count(*) from public.herd_animals a where a.owner_id = v_uid and a.exit_type is null and a.status = 'pregnant'),
    'near_birth_count', (select count(*) from public.herd_animals a where a.owner_id = v_uid and a.exit_type is null
                          and a.expected_birth between v_today - 7 and v_today + 30),
    'treatment_count', (select count(*) from public.herd_animals a where a.owner_id = v_uid and a.exit_type is null and a.status = 'treatment'),
    'pedigree_count', (select count(*) from public.herd_animals a where a.owner_id = v_uid and a.exit_type is null
                        and (a.mother_id is not null or a.father_id is not null or a.mother_name is not null or a.father_name is not null)),
    'upcoming_vaccine_count', (select count(*) from public.herd_tasks t where t.owner_id = v_uid and t.done_at is null
                                and t.type = 'vaccination' and t.due_date <= v_today + 30),
    'tasks', (select coalesce(jsonb_agg(private.herd_task_json(t) order by t.due_date, t.created_at), '[]'::jsonb)
              from (select * from public.herd_tasks x where x.owner_id = v_uid and x.done_at is null
                    order by x.due_date, x.created_at limit 8) t),
    'finance', jsonb_build_object(
      'income', v_income, 'expense', v_expense, 'net', v_income - v_expense,
      'net_delta_pct', private.delta_pct(v_income - v_expense, v_net_prev),
      'months', (select jsonb_agg(jsonb_build_object('month', to_char(m.d, 'YYYY-MM'),
                          'income', coalesce(s.income, 0), 'expense', coalesce(s.expense, 0)) order by m.d)
                 from generate_series(v_month - interval '11 months', v_month, interval '1 month') m(d)
                 left join lateral (
                   select sum(f.amount) filter (where f.kind = 'income') as income, sum(f.amount) filter (where f.kind = 'expense') as expense
                   from public.herd_finance f
                   where f.owner_id = v_uid and f.entry_date >= m.d::date and f.entry_date < (m.d + interval '1 month')::date) s on true),
      'expense_by_category', (select coalesce(jsonb_object_agg(c.category, c.total), '{}'::jsonb) from (
          select f.category, sum(f.amount) as total from public.herd_finance f
          where f.owner_id = v_uid and f.kind = 'expense' and f.entry_date >= v_month group by f.category) c)));
end
$$;

comment on function public.save_herd_animal(jsonb) is 'Hayvan ekler (id yoksa) / kısmi günceller. Hatalar: invalid_ear_tag, already_exists (küpe zaten kayıtlı), invalid_parent, invalid_gender.';
comment on function public.list_herd_animals(text, public.herd_group, public.herd_status, boolean, integer, integer) is 'Sürü listesi: ad / ırk / küpe araması, grup ve durum süzgeci. p_exited = true: sürüden çıkanlar.';
comment on function public.export_herd_animals() is 'Rapor için sürünün tamamı (en çok 5.000).';
comment on function public.get_herd_animal(uuid) is 'Hayvan ayrıntısı: soy ağacı (3 kuşak), laktasyon eğrisi (ay ay ortalama), sağlık geçmişi.';
comment on function public.exit_herd_animal(uuid, public.herd_exit, date, numeric) is 'Hayvanı sürüden çıkarır (satış / kesim / ölüm / devir); satış tutarı girilirse gelir yazar.';
comment on function public.save_herd_event(jsonb) is 'Sağlık / üreme olayı: {animal_id, type, title, note?, event_date?, attachment_path?, positive? + expected_birth? (gebelik kontrolü), weight_kg? (tartım)}. Hayvanın durumunu günceller.';
comment on function public.save_herd_task(jsonb) is 'Takvime iş ekler / günceller: {id?, type, title, note?, due_date, group? | animal_ids?, repeat_days?, client_id}.';
comment on function public.complete_herd_task(uuid, date) is 'Görevi tamamlar; aşı / bakım türlerini hedef hayvanların geçmişine yazar, tekrarlıysa sonrakini açar (next).';
comment on function public.herd_calendar(date, date) is 'Takvim: aralıktaki görevler ve beklenen doğumlar.';
comment on function public.record_herd_milk(jsonb) is 'Günlük süt: {day?, liters, animal_id?}. liters null ise kaydı siler.';
comment on function public.herd_overview() is 'Sürü yönetimi genel bakışı ve gelir-gider sekmesi için bütün özet (tek çağrı).';

-- ── Hatırlatma işi ─────────────────────────────────────────────────────────
create or replace function private.send_herd_reminders()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_today date := private.today();
  v_ahead integer := private.setting_int('herd_reminder_days', 2);
  t public.herd_tasks;
  a record;
  v_sent integer := 0;
begin
  for t in
    select * from public.herd_tasks x
    where x.done_at is null and x.due_date in (v_today, v_today + v_ahead) order by x.due_date limit 20000
  loop
    if private.notify(t.owner_id, 'reminders', 'herd.task_due',
         t.title || case when t.due_date = v_today then ' bugün' else format(' %s gün sonra', v_ahead) end,
         format('%s • %s baş', private.fmt_date(t.due_date), (select count(*) from private.herd_task_animals(t))),
         jsonb_build_object('route', '/suru-yonetimi?sekme=takvim', 'task_id', t.id), null,
         format('herd_task:%s:%s', t.id, t.due_date - v_today)) is not null then
      v_sent := v_sent + 1;
    end if;
  end loop;
  for a in
    select h.id, h.owner_id, coalesce(h.name, h.ear_tag) as name, h.expected_birth from public.herd_animals h
    where h.exit_type is null and h.expected_birth = v_today + 7 limit 20000
  loop
    if private.notify(a.owner_id, 'reminders', 'herd.birth_near', a.name || ' bir hafta içinde doğurabilir',
         'Beklenen doğum: ' || private.fmt_date(a.expected_birth),
         jsonb_build_object('route', '/suru-yonetimi?sekme=takvim', 'animal_id', a.id), null,
         format('herd_birth:%s:%s', a.id, a.expected_birth)) is not null then
      v_sent := v_sent + 1;
    end if;
  end loop;
  return jsonb_build_object('sent', v_sent);
end
$$;

insert into private.app_settings (key, value, description) values
  ('herd_max_animals', '5000', 'Bir üyenin sürü defterindeki en fazla hayvan sayısı'),
  ('herd_reminder_days', '2', 'Aşı / görev hatırlatması kaç gün önce gönderilsin (ayrıca aynı gün)')
on conflict (key) do nothing;

select private.expose_rpc(array[
  'public.save_herd_animal(jsonb)', 'public.list_herd_animals(text, public.herd_group, public.herd_status, boolean, integer, integer)',
  'public.export_herd_animals()', 'public.get_herd_animal(uuid)', 'public.exit_herd_animal(uuid, public.herd_exit, date, numeric)',
  'public.delete_herd_animal(uuid)', 'public.save_herd_event(jsonb)', 'public.delete_herd_event(uuid)',
  'public.save_herd_task(jsonb)', 'public.complete_herd_task(uuid, date)', 'public.delete_herd_task(uuid)',
  'public.herd_calendar(date, date)', 'public.record_herd_milk(jsonb)', 'public.save_herd_finance(jsonb)',
  'public.delete_herd_finance(uuid)', 'public.list_herd_finance(date, integer, integer)', 'public.herd_overview()'
]);

-- Her sabah 07.00 (Türkiye) = 04.00 UTC
select private.schedule_job('th_herd_reminders', '0 4 * * *', $$select private.run_job('send_herd_reminders')$$);
