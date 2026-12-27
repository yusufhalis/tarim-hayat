-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 10 — Hizmetler
--
--  Kiralama takvimi, toplu yem siparişi, iş başvurusu, veteriner randevusu,
--  acil hekim çağrısı ve nakliye. Bütün talepler 08'deki public.offers tablosunda
--  tutulur ve sohbette kart olarak görünür; bu dosya türe özel kuralları ekler:
--    • kabul edilen kira  → takvim dolar (çakışan ikinci kabul: dates_taken)
--    • kabul edilen randevu → saat dolar (slot_taken)
-- ════════════════════════════════════════════════════════════════════════════

-- ── Kiralama takvimi ───────────────────────────────────────────────────────
create table public.rental_bookings (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings (id) on delete cascade,
  period daterange not null check (not isempty(period) and not lower_inf(period) and not upper_inf(period)),
  offer_id uuid unique references public.offers (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint rental_bookings_no_overlap exclude using gist (listing_id with =, period with &&)
);
comment on table public.rental_bookings is 'Kiralık makinenin dolu günleri: kabul edilmiş kira talebi (offer_id) ya da sahibinin kapattığı günler.';

create or replace function private.rental_listing(p_listing_id uuid)
returns public.listings
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  l public.listings;
begin
  select * into l from public.listings x where x.id = p_listing_id and x.kind = 'rental' and x.deleted_at is null and x.status = 'active';
  if not found then
    perform private.raise_error('listing_not_active', 'Bu kiralık ilan artık yayında değil.', 'PT404');
  end if;
  return l;
end
$$;

-- Tutar sunucuda hesaplanır; saatlik / dekar fiyatta alan bilinmediği için boş kalır.
create or replace function public.rental_quote(p_listing_id uuid, p_start date, p_end date)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  l public.listings := private.rental_listing(p_listing_id);
  m public.listing_machinery;
  v_days integer := p_end - p_start + 1;
begin
  if p_start is null or p_end is null or v_days < 1 or v_days > 365 or p_start < private.today() then
    perform private.raise_error('invalid_range', 'Bugünden sonra, en çok 365 günlük bir aralık seçmelisin.');
  end if;
  select * into m from public.listing_machinery where listing_id = l.id;
  return jsonb_build_object(
    'days', v_days, 'price', l.price, 'price_unit', l.price_unit,
    'total', case l.price_unit
      when 'per_day' then l.price * v_days
      when 'per_week' then l.price * ceil(v_days / 7.0)
      when 'per_month' then l.price * ceil(v_days / 30.0)
      when 'per_season' then l.price
      when 'total' then l.price end,
    'deposit_amount', m.deposit_amount, 'with_operator', m.with_operator, 'fuel_included', m.fuel_included,
    'min_days', m.min_days, 'min_days_ok', v_days >= coalesce(m.min_days, 1),
    'available', not exists (select 1 from public.rental_bookings b
                             where b.listing_id = l.id and b.period && daterange(p_start, p_end, '[]')));
end
$$;

create or replace function public.rental_availability(p_listing_id uuid, p_from date default null, p_to date default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  l public.listings := private.rental_listing(p_listing_id);
  v_from date := coalesce(p_from, private.today());
  v_to date := least(coalesce(p_to, coalesce(p_from, private.today()) + 92), coalesce(p_from, private.today()) + 366);
begin
  return jsonb_build_object(
    'listing_id', l.id, 'from', v_from, 'to', v_to,
    'busy', (select coalesce(jsonb_agg(jsonb_build_object('from', lower(b.period), 'to', upper(b.period) - 1,
                                                          'manual', b.offer_id is null) order by b.period), '[]'::jsonb)
             from public.rental_bookings b where b.listing_id = l.id and b.period && daterange(v_from, v_to, '[]')));
end
$$;

-- Sahibi günleri elle kapatır / açar (bakım, kendi kullanımı).
create or replace function public.set_rental_blocked(p_listing_id uuid, p_start date, p_end date, p_blocked boolean)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_range daterange;
  b record;
begin
  if not exists (select 1 from public.listings l where l.id = p_listing_id and l.owner_id = v_uid and l.kind = 'rental' and l.deleted_at is null) then
    perform private.raise_error('not_found', 'Kiralık ilan bulunamadı.', 'PT404');
  end if;
  if p_end < p_start or p_end - p_start > 365 then
    perform private.raise_error('invalid_range', 'En çok 365 günlük bir aralık seçmelisin.');
  end if;
  v_range := daterange(p_start, p_end, '[]');
  if p_blocked and exists (select 1 from public.rental_bookings x where x.listing_id = p_listing_id and x.offer_id is not null and x.period && v_range) then
    perform private.raise_error('dates_taken', 'Bu günlerde kabul edilmiş bir kira talebi var.');
  end if;
  -- Aralığa değen elle kapatılmış günler kaldırılır; aralığın dışında kalan parçalar geri yazılır.
  for b in delete from public.rental_bookings x
           where x.listing_id = p_listing_id and x.offer_id is null and x.period && v_range returning x.period
  loop
    if lower(b.period) < p_start then
      insert into public.rental_bookings (listing_id, period) values (p_listing_id, daterange(lower(b.period), p_start, '[)'));
    end if;
    if upper(b.period) > p_end + 1 then
      insert into public.rental_bookings (listing_id, period) values (p_listing_id, daterange(p_end + 1, upper(b.period), '[)'));
    end if;
  end loop;
  if p_blocked then
    insert into public.rental_bookings (listing_id, period) values (p_listing_id, v_range);
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('from', lower(x.period), 'to', upper(x.period) - 1, 'manual', x.offer_id is null)
            order by x.period), '[]'::jsonb)
          from public.rental_bookings x where x.listing_id = p_listing_id and upper(x.period) > private.today());
end
$$;

-- Hizmet ve talep gönderilecek ilan: yayında, doğru türde ve başkasına ait olmalı.
create or replace function private.request_listing(p jsonb, p_kind public.listing_kind, p_user_id uuid)
returns public.listings
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  l public.listings;
begin
  select * into l from public.listings x
  where x.id = private.arg_uuid(p, 'listing_id', 'İlan', true) and x.kind = p_kind and x.deleted_at is null and x.status = 'active';
  if not found then
    perform private.raise_error('listing_not_active', 'Bu ilan artık yayında değil.', 'PT404');
  end if;
  if l.owner_id = p_user_id then
    perform private.raise_error('own_listing', 'Bu işlemi kendi ilanın için yapamazsın.');
  end if;
  return l;
end
$$;

-- {listing_id, start_date, end_date, note?, client_id}
create or replace function public.request_rental(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  l public.listings := private.request_listing(p, 'rental', v_uid);
  v_start date := private.arg_date(p, 'start_date', 'Başlangıç tarihi', true);
  v_end date := private.arg_date(p, 'end_date', 'Bitiş tarihi', true);
  q jsonb;
begin
  q := public.rental_quote(l.id, v_start, v_end);
  if not (q ->> 'min_days_ok')::boolean then
    perform private.raise_error('min_days', format('Bu makine en az %s gün kiralanabilir.', q ->> 'min_days'));
  end if;
  if not (q ->> 'available')::boolean then
    perform private.raise_error('dates_taken', 'Seçtiğin günlerin bir kısmı dolu. Takvimden boş bir aralık seç.');
  end if;
  return private.offer_json(private.create_offer('rental', v_uid, l.owner_id, l.id, p, (q ->> 'total')::numeric,
    q - 'available' - 'min_days_ok' - 'min_days'));
end
$$;

-- ── Toplu yem siparişi ─────────────────────────────────────────────────────
-- {listing_id, quantity, quantity_unit? ton|kg|bag|bale, note?, client_id}
create or replace function public.request_bulk_order(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  l public.listings := private.request_listing(p, 'feed', v_uid);
  f public.listing_feed;
  v_unit public.feed_unit := coalesce(private.arg_enum(p, 'quantity_unit', 'Birim', 'public.feed_unit'), 'ton');
  v_quantity numeric := private.arg_num(p, 'quantity', 'Miktar', 0.01, 100000, true);
  v_kg numeric;
  v_per_unit numeric;
begin
  select * into f from public.listing_feed where listing_id = l.id;
  v_kg := case v_unit when 'ton' then v_quantity * 1000 when 'kg' then v_quantity else v_quantity * f.package_weight_kg end;
  v_per_unit := case f.unit when 'ton' then 1000 when 'kg' then 1 else f.package_weight_kg end;
  if f.min_order_quantity is not null and v_kg < f.min_order_quantity * v_per_unit then
    perform private.raise_error('min_order', format('En az sipariş: %s %s.', trim_scale(f.min_order_quantity),
      case f.unit when 'ton' then 'ton' when 'kg' then 'kg' when 'bag' then 'çuval' else 'balya' end));
  end if;
  if f.stock_quantity is not null and v_kg > f.stock_quantity * v_per_unit then
    perform private.raise_error('out_of_stock', 'Satıcının stoğu bu miktar için yeterli değil.');
  end if;
  return private.offer_json(private.create_offer('bulk_order', v_uid, l.owner_id, l.id,
    p || jsonb_build_object('quantity_unit', case v_unit when 'ton' then 'ton' when 'kg' then 'kg' when 'bag' then 'çuval' else 'balya' end),
    round(private.feed_price_per_kg(l.price, l.price_unit, f.package_weight_kg) * v_kg, 2),
    jsonb_build_object('total_kg', v_kg, 'delivery_included', f.delivery_included)));
end
$$;

-- ── İş başvurusu ───────────────────────────────────────────────────────────
-- İşveren ilanına başvuru ya da iş arayan ilanına iş teklifi:
-- {listing_id, salary?, experience_years?, start_date?, note?, client_id}
create or replace function public.apply_to_job(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  l public.listings := private.request_listing(p, 'job', v_uid);
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_side public.job_side;
begin
  select j.side into v_side from public.listing_jobs j where j.listing_id = l.id;
  if exists (select 1 from public.offers o where o.sender_id = v_uid and o.listing_id = l.id and o.kind = 'application'
               and o.status in ('pending', 'accepted') and (v_client is null or o.client_id is distinct from v_client)) then
    perform private.raise_error('already_exists', case when v_side = 'employer'
      then 'Bu ilana zaten başvurdun.' else 'Bu kişiye zaten iş teklifi gönderdin.' end);
  end if;
  return private.offer_json(private.create_offer('application', v_uid, l.owner_id, l.id, p - 'quantity' - 'end_date',
    private.arg_num(p, 'salary', 'Ücret', 1, 9999999),
    jsonb_strip_nulls(jsonb_build_object(
      'direction', case when v_side = 'employer' then 'apply' else 'invite' end,
      'experience_years', private.arg_int(p, 'experience_years', 'Deneyim', 0, 80))),
    now() + interval '14 days'));
end
$$;

-- ── Nakliye ────────────────────────────────────────────────────────────────
-- Yaklaşık güzergâh bilgisi: kuş uçuşu uzaklık × yol katsayısı. Ücret aralığı yalnızca
-- yayındaki ilanların km ücretinden hesaplanır; yeterli ilan yoksa boş döner.
create or replace function public.transport_estimate(p_from integer, p_to integer, p_type public.transport_type default 'livestock')
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_km integer;
  v_low numeric;
  v_high numeric;
  v_samples integer;
begin
  perform private.check_place(p_from, null);
  perform private.check_place(p_to, null);
  select round(extensions.st_distance(a.geog, b.geog) / 1000 * private.setting_int('road_factor_pct', 130) / 100.0)::integer into v_km
  from public.provinces a, public.provinces b where a.id = p_from and b.id = p_to;
  select count(*), percentile_cont(0.25) within group (order by x.rate), percentile_cont(0.75) within group (order by x.rate)
  into v_samples, v_low, v_high
  from (select coalesce(t.price_per_km, case when l.price_unit = 'per_km' then l.price end) as rate
        from public.listing_transport t join public.listings l on l.id = t.listing_id
        where l.status = 'active' and l.deleted_at is null and t.transport_type = p_type) x
  where x.rate > 0;
  return jsonb_build_object(
    'from', private.place_json(p_from, null), 'to', private.place_json(p_to, null),
    'distance_km', v_km, 'duration_hours', ceil(v_km / 70.0), 'sample_count', v_samples,
    'price_min', case when v_km > 0 and v_samples >= private.setting_int('transport_min_samples', 3) then round(v_low * v_km / 100) * 100 end,
    'price_max', case when v_km > 0 and v_samples >= private.setting_int('transport_min_samples', 3) then round(v_high * v_km / 100) * 100 end);
end
$$;

-- {listing_id, from_province_id, from_district_id?, to_province_id, to_district_id?, start_date,
--  quantity?, quantity_unit?, amount?, note?, client_id}
create or replace function public.request_transport(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  l public.listings := private.request_listing(p, 'transport', v_uid);
  v_from integer := private.arg_int(p, 'from_province_id', 'Çıkış ili', 1, 81, true);
  v_from_d integer := private.arg_int(p, 'from_district_id', 'Çıkış ilçesi', 1, 999999);
  v_to integer := private.arg_int(p, 'to_province_id', 'Varış ili', 1, 81, true);
  v_to_d integer := private.arg_int(p, 'to_district_id', 'Varış ilçesi', 1, 999999);
begin
  perform private.check_place(v_from, v_from_d);
  perform private.check_place(v_to, v_to_d);
  if private.arg_date(p, 'start_date', 'Taşıma tarihi', true) < private.today() then
    perform private.raise_error('invalid_start_date', 'Taşıma tarihi geçmiş bir gün olamaz.');
  end if;
  return private.offer_json(private.create_offer('transport', v_uid, l.owner_id, l.id, p - 'end_date',
    private.arg_num(p, 'amount', 'Teklif tutarı', 1, 99999999),
    jsonb_build_object('from', private.place_json(v_from, v_from_d), 'to', private.place_json(v_to, v_to_d),
      'distance_km', (public.transport_estimate(v_from, v_to) ->> 'distance_km')::integer)));
end
$$;

-- ── Veteriner randevusu ────────────────────────────────────────────────────
create table public.vet_hours (
  owner_id uuid not null references public.profiles (id) on delete cascade,
  weekday smallint not null check (weekday between 1 and 7),
  slots time[] not null default '{}' check (cardinality(slots) <= 48),
  primary key (owner_id, weekday)
);
comment on table public.vet_hours is 'Hekimin haftalık randevu saatleri (1 = Pazartesi). Hiç kayıt yoksa vet_default_slots (Pazar hariç) geçerlidir.';

create or replace function private.vet_slots_of(p_owner uuid, p_day date)
returns time[]
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select case
    when exists (select 1 from public.vet_hours h where h.owner_id = p_owner)
      then coalesce((select h.slots from public.vet_hours h where h.owner_id = p_owner and h.weekday = extract(isodow from p_day)), '{}')
    when extract(isodow from p_day) = 7 then '{}'
    else string_to_array(private.setting_text('vet_default_slots', '09:00,10:30,13:00,14:30,16:00'), ',')::time[] end
$$;

-- Randevu saatleri: p_date boşsa boş saati olan ilk gün (14 gün içinde).
create or replace function public.vet_slots(p_listing_id uuid, p_date date default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_owner uuid;
  v_day date := greatest(coalesce(p_date, private.today()), private.today());
  v_slots jsonb;
begin
  select l.owner_id into v_owner from public.listings l
  where l.id = p_listing_id and l.kind = 'vet' and l.status = 'active' and l.deleted_at is null;
  if not found then
    perform private.raise_error('listing_not_active', 'Bu veteriner ilanı artık yayında değil.', 'PT404');
  end if;
  for i in 0..13 loop
    select jsonb_agg(jsonb_build_object('time', to_char(s, 'HH24:MI'), 'scheduled_at', x.at,
             'available', x.at > now() + interval '1 hour' and not exists (
               select 1 from public.offers o where o.kind = 'appointment' and o.status = 'accepted'
                 and o.recipient_id = v_owner and o.scheduled_at = x.at)) order by s)
    into v_slots
    from unnest(private.vet_slots_of(v_owner, v_day)) s
    cross join lateral (select (v_day + s) at time zone 'Europe/Istanbul' as at) x;
    exit when p_date is not null or jsonb_path_exists(coalesce(v_slots, '[]'), '$[*] ? (@.available == true)');
    v_day := v_day + 1;
  end loop;
  return jsonb_build_object('listing_id', p_listing_id, 'date', v_day, 'slots', coalesce(v_slots, '[]'::jsonb));
end
$$;

create or replace function public.my_vet_hours()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_agg(jsonb_build_object('weekday', d,
           'slots', (select coalesce(jsonb_agg(to_char(s, 'HH24:MI') order by s), '[]'::jsonb)
                     from unnest(private.vet_slots_of((select auth.uid()), date '2024-01-01' + d - 1)) s)) order by d)
  from generate_series(1, 7) d
$$;

-- [{weekday: 1–7, slots: ["09:00", …]}, …] — verilmeyen gün kapalı sayılır.
create or replace function public.save_vet_hours(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
begin
  if jsonb_typeof(p) is distinct from 'array' or jsonb_array_length(p) > 7 then
    perform private.raise_error('invalid_hours', 'Haftalık saatler gün gün verilmelidir.');
  end if;
  delete from public.vet_hours where owner_id = v_uid;
  begin
    insert into public.vet_hours (owner_id, weekday, slots)
    select v_uid, d, coalesce((select array_agg(distinct t::time order by t::time)
             from jsonb_array_elements(p) e, jsonb_array_elements_text(e -> 'slots') t where (e ->> 'weekday')::int = d), '{}')
    from generate_series(1, 7) d;
  exception when data_exception or check_violation then
    perform private.raise_error('invalid_hours', 'Saatler 09:00 biçiminde yazılmalıdır.');
  end;
  return public.my_vet_hours();
end
$$;

-- {listing_id, scheduled_at, service?, animal_count?, note?, client_id}
create or replace function public.request_appointment(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  l public.listings := private.request_listing(p, 'vet', v_uid);
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_at timestamptz;
  v_local timestamp;
begin
  begin
    v_at := (p ->> 'scheduled_at')::timestamptz;
  exception when others then
    v_at := null;
  end;
  v_local := v_at at time zone 'Europe/Istanbul';
  if v_at is null or v_at < now() or v_at > now() + interval '90 days'
     or not v_local::time = any (private.vet_slots_of(l.owner_id, v_local::date)) then
    perform private.raise_error('invalid_slot', 'Listeden uygun bir randevu saati seçmelisin.');
  end if;
  if exists (select 1 from public.offers o where o.kind = 'appointment' and o.status = 'accepted' and o.recipient_id = l.owner_id and o.scheduled_at = v_at) then
    perform private.raise_error('slot_taken', 'Bu saat az önce doldu. Başka bir saat seç.');
  end if;
  if exists (select 1 from public.offers o where o.kind = 'appointment' and o.status = 'pending' and o.sender_id = v_uid
               and o.recipient_id = l.owner_id and o.scheduled_at = v_at and (v_client is null or o.client_id is distinct from v_client)) then
    perform private.raise_error('already_exists', 'Bu saat için zaten bir randevu talebin var.');
  end if;
  return private.offer_json(private.create_offer('appointment', v_uid, l.owner_id, l.id, p - 'quantity' - 'start_date' - 'end_date', null,
    jsonb_strip_nulls(jsonb_build_object(
      'service', private.arg_enum(p, 'service', 'Hizmet', 'public.vet_service'),
      'animal_count', private.arg_int(p, 'animal_count', 'Hayvan sayısı', 1, 100000))),
    least(v_at, now() + interval '72 hours')));
end
$$;

-- ── Kabul kuralları (offers tetikleyicisi) ─────────────────────────────────
create unique index offers_vet_slot_idx on public.offers (recipient_id, scheduled_at) where kind = 'appointment' and status = 'accepted';
create index offers_schedule_idx on public.offers (scheduled_at) where status = 'accepted' and scheduled_at is not null;
create index offers_period_idx on public.offers (end_date) where status = 'accepted' and end_date is not null;

create or replace function private.offers_apply_rules()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if new.status = 'accepted' and old.status = 'pending' then
    if new.kind = 'rental' then
      if new.listing_id is null then
        perform private.raise_error('listing_not_active', 'Bu ilan artık yok.');
      end if;
      begin
        insert into public.rental_bookings (listing_id, period, offer_id)
        values (new.listing_id, daterange(new.start_date, new.end_date, '[]'), new.id);
      exception when exclusion_violation then
        perform private.raise_error('dates_taken', 'Bu günler dolu: aynı tarihte kabul edilmiş ya da kapatılmış bir kayıt var.');
      end;
    elsif new.kind = 'appointment' then
      if new.scheduled_at < now() then
        perform private.raise_error('offer_expired', 'Randevu saati geçmiş.');
      end if;
      if exists (select 1 from public.offers o where o.kind = 'appointment' and o.status = 'accepted' and o.id <> new.id
                   and o.recipient_id = new.recipient_id and o.scheduled_at = new.scheduled_at) then
        perform private.raise_error('slot_taken', 'Bu saatte kabul ettiğin başka bir randevu var.');
      end if;
    end if;
  elsif new.status = 'cancelled' and new.kind = 'rental' then
    delete from public.rental_bookings b where b.offer_id = new.id;
  end if;
  return new;
end
$$;
create trigger offers_apply_rules before update of status on public.offers
  for each row execute function private.offers_apply_rules();

-- ── Acil hekim çağrısı ─────────────────────────────────────────────────────
create type public.emergency_status as enum ('open', 'accepted', 'closed', 'cancelled', 'expired');

create table public.vet_emergencies (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles (id) on delete cascade,
  description text not null check (char_length(description) between 5 and 1000),
  phone text not null,
  province_id smallint not null references public.provinces (id),
  district_id integer references public.districts (id),
  lat double precision not null,
  lng double precision not null,
  status public.emergency_status not null default 'open',
  vet_id uuid references public.profiles (id) on delete set null,
  accepted_at timestamptz,
  closed_at timestamptz,
  client_id uuid,
  created_at timestamptz not null default now()
);
comment on table public.vet_emergencies is 'Acil hekim çağrıları. Telefon yalnızca çağrının gittiği hekimlere gösterilir.';
create unique index vet_emergencies_open_idx on public.vet_emergencies (requester_id) where status = 'open';
create index vet_emergencies_requester_idx on public.vet_emergencies (requester_id, created_at desc);
create index vet_emergencies_status_idx on public.vet_emergencies (created_at) where status in ('open', 'accepted');
create index vet_emergencies_vet_idx on public.vet_emergencies (vet_id) where vet_id is not null;

create table public.vet_emergency_calls (
  emergency_id uuid not null references public.vet_emergencies (id) on delete cascade,
  vet_id uuid not null references public.profiles (id) on delete cascade,
  listing_id uuid not null references public.listings (id) on delete cascade,
  distance_km numeric(6, 1) not null,
  primary key (emergency_id, vet_id)
);
comment on table public.vet_emergency_calls is 'Çağrının ulaştırıldığı nöbetçi hekimler.';
create index vet_emergency_calls_vet_idx on public.vet_emergency_calls (vet_id);
create index vet_emergency_calls_listing_idx on public.vet_emergency_calls (listing_id);

-- Noktaya göre 7/24 hizmet veren hekim ilanları (hekim başına en yakın ilan).
create or replace function private.emergency_vets(p_lat double precision, p_lng double precision, p_in_range boolean, p_limit integer, p_exclude uuid)
returns table (vet_id uuid, listing_id uuid, distance_km numeric)
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select x.owner_id, x.id, round((x.m / 1000)::numeric, 1)
  from (
    select distinct on (l.owner_id) l.owner_id, l.id, v.service_radius_km,
           extensions.st_distance(l.geog, extensions.st_setsrid(extensions.st_makepoint(p_lng, p_lat), 4326)::extensions.geography) as m
    from public.listing_vet v join public.listings l on l.id = v.listing_id
    where v.emergency_247 and l.status = 'active' and l.deleted_at is null and l.owner_id is distinct from p_exclude
    order by l.owner_id, m
  ) x
  where not p_in_range or x.m <= x.service_radius_km * 1000
  order by x.m limit p_limit
$$;

create or replace function private.emergency_json(e public.vet_emergencies)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', e.id, 'status', e.status, 'description', e.description, 'place', private.place_json(e.province_id, e.district_id),
    'lat', e.lat, 'lng', e.lng, 'created_at', e.created_at, 'accepted_at', e.accepted_at, 'closed_at', e.closed_at,
    'is_mine', e.requester_id = (select auth.uid()),
    'requester', private.profile_card_json(e.requester_id),
    -- telefon: çağıran kişi, çağrıyı kabul eden hekim, açık çağrıda çağrılan hekimler
    'phone', case when (select auth.uid()) in (e.requester_id, e.vet_id) or e.status = 'open' then e.phone end,
    'vet', private.profile_card_json(e.vet_id),
    'conversation_id', case when e.vet_id is not null then (select c.id from public.conversations c
        where c.listing_id is null and least(c.starter_id, c.recipient_id) = least(e.requester_id, e.vet_id)
          and greatest(c.starter_id, c.recipient_id) = greatest(e.requester_id, e.vet_id)) end,
    'called_count', (select count(*) from public.vet_emergency_calls k where k.emergency_id = e.id),
    'vets', case when e.requester_id = (select auth.uid()) then (
        select coalesce(jsonb_agg(private.listing_card_json(k.listing_id) || jsonb_build_object('distance_km', k.distance_km) order by k.distance_km), '[]'::jsonb)
        from public.vet_emergency_calls k where k.emergency_id = e.id) end)
$$;

-- {description, phone?, province_id?, district_id?, lat?, lng?, client_id}
-- Konum verilmezse profildeki konum kullanılır. Menzildeki hekim yoksa 'nearest' en yakınları listeler.
create or replace function public.call_emergency_vet(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_province integer := private.arg_int(p, 'province_id', 'İl', 1, 81);
  v_district integer := private.arg_int(p, 'district_id', 'İlçe', 1, 999999);
  v_lat double precision := private.arg_num(p, 'lat', 'Enlem', 34, 44);
  v_lng double precision := private.arg_num(p, 'lng', 'Boylam', 24, 47);
  v_phone text := private.arg_text(p, 'phone', 'Telefon', 20);
  v_place jsonb;
  e public.vet_emergencies;
  c record;
begin
  if v_client is not null then
    select * into e from public.vet_emergencies x where x.requester_id = v_uid and x.client_id = v_client;
    if found then
      return private.emergency_json(e);
    end if;
  end if;
  if exists (select 1 from public.vet_emergencies x where x.requester_id = v_uid and x.status = 'open') then
    perform private.raise_error('already_exists', 'Zaten açık bir acil çağrın var. Önce onu kapatmalısın.');
  end if;
  perform private.enforce_rate_limit('emergency', 'emergency_daily_limit', 5, interval '1 day');

  if v_province is null and v_lat is not null and v_lng is not null then
    v_place := public.nearest_place(v_lat, v_lng);
    v_province := (v_place ->> 'province_id')::integer;
    v_district := (v_place ->> 'district_id')::integer;
  elsif v_province is null then
    select pr.province_id, pr.district_id into v_province, v_district from public.profiles pr where pr.id = v_uid;
  end if;
  if v_province is null then
    perform private.raise_error('missing_field', 'Hekimlerin seni bulabilmesi için konum seçmelisin.');
  end if;
  perform private.check_place(v_province, v_district);
  if v_lat is null or v_lng is null then
    select pp.lat, pp.lng into v_lat, v_lng from private.place_point(v_province, v_district) pp;
  end if;
  v_phone := coalesce(private.normalize_phone(v_phone), (select a.phone from public.profile_private a where a.user_id = v_uid));
  if v_phone is null then
    perform private.raise_error('missing_field', 'Hekimin seni arayabilmesi için telefon numarası gereklidir.');
  end if;

  insert into public.vet_emergencies (requester_id, description, phone, province_id, district_id, lat, lng, client_id)
  values (v_uid, private.arg_text(p, 'description', 'Durum açıklaması', 1000, true, 5), v_phone, v_province, v_district, v_lat, v_lng, v_client)
  returning * into e;
  insert into public.vet_emergency_calls (emergency_id, vet_id, listing_id, distance_km)
  select e.id, x.vet_id, x.listing_id, x.distance_km
  from private.emergency_vets(v_lat, v_lng, true, private.setting_int('emergency_max_vets', 15), v_uid) x
  where not private.is_blocked_between(v_uid, x.vet_id);
  for c in select * from public.vet_emergency_calls k where k.emergency_id = e.id loop
    perform private.notify(c.vet_id, 'appointments', 'emergency.new',
      format('Acil çağrı • %s km', trim_scale(c.distance_km)), e.description,
      jsonb_build_object('route', '/veteriner-hizmetleri?acil=' || e.id, 'emergency_id', e.id), v_uid, 'emergency:' || e.id);
  end loop;
  return private.emergency_json(e) || case
    when exists (select 1 from public.vet_emergency_calls k where k.emergency_id = e.id) then '{}'::jsonb
    else jsonb_build_object('nearest', (
      select coalesce(jsonb_agg(private.listing_card_json(x.listing_id) || jsonb_build_object('distance_km', x.distance_km) order by x.distance_km), '[]'::jsonb)
      from private.emergency_vets(v_lat, v_lng, false, 5, v_uid) x)) end;
end
$$;

create or replace function private.require_emergency(p_id uuid)
returns public.vet_emergencies
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  e public.vet_emergencies;
begin
  select * into e from public.vet_emergencies x
  where x.id = p_id and (x.requester_id = auth.uid() or exists (
    select 1 from public.vet_emergency_calls k where k.emergency_id = x.id and k.vet_id = auth.uid()))
  for update;
  if not found then
    perform private.raise_error('not_found', 'Acil çağrı bulunamadı.', 'PT404');
  end if;
  return e;
end
$$;

create or replace function public.accept_emergency(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  e public.vet_emergencies := private.require_emergency(p_id);
  v_conversation uuid;
begin
  if e.requester_id = v_uid then
    perform private.raise_error('invalid_user', 'Kendi çağrını kabul edemezsin.');
  end if;
  if e.status = 'accepted' and e.vet_id = v_uid then
    return private.emergency_json(e);
  end if;
  if e.status <> 'open' then
    perform private.raise_error('already_taken', 'Bu çağrı başka bir hekim tarafından alındı ya da kapandı.');
  end if;
  update public.vet_emergencies set status = 'accepted', vet_id = v_uid, accepted_at = now() where id = e.id returning * into e;
  v_conversation := private.open_conversation(v_uid, e.requester_id, null);
  perform private.post_message(v_conversation, v_uid, 'system', 'Acil çağrı kabul edildi: ' || e.description, null, null, null, null,
    'Acil çağrı kabul edildi', false);
  perform private.notify(e.requester_id, 'appointments', 'emergency.accepted',
    (select p.display_name from public.profiles p where p.id = v_uid) || ' çağrını kabul etti', 'Hekim seninle iletişime geçecek.',
    jsonb_build_object('route', '/mesajlar?sohbet=' || v_conversation, 'emergency_id', e.id), v_uid, 'emergency.accepted:' || e.id);
  return private.emergency_json(e);
end
$$;

-- Çağıran kişi iptal eder / kapatır; kabul eden hekim kapatır.
create or replace function public.close_emergency(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  e public.vet_emergencies := private.require_emergency(p_id);
begin
  if v_uid not in (e.requester_id, coalesce(e.vet_id, e.requester_id)) or e.status not in ('open', 'accepted') then
    perform private.raise_error('not_found', 'Kapatılabilecek bir çağrı bulunamadı.', 'PT404');
  end if;
  update public.vet_emergencies
  set status = case when e.status = 'open' then 'cancelled' else 'closed' end::public.emergency_status, closed_at = now()
  where id = e.id returning * into e;
  return private.emergency_json(e);
end
$$;

-- Açık çağrım ve (hekimsem) bana gelen açık çağrılar.
create or replace function public.my_emergencies()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'mine', (select coalesce(jsonb_agg(private.emergency_json(e) order by e.created_at desc), '[]'::jsonb)
             from public.vet_emergencies e
             where e.requester_id = (select auth.uid()) and e.status in ('open', 'accepted') and e.created_at > now() - interval '2 days'),
    'incoming', (select coalesce(jsonb_agg(private.emergency_json(e) || jsonb_build_object('distance_km', k.distance_km) order by e.created_at desc), '[]'::jsonb)
                 from public.vet_emergency_calls k join public.vet_emergencies e on e.id = k.emergency_id
                 where k.vet_id = (select auth.uid()) and e.created_at > now() - interval '2 days'
                   and (e.status = 'open' or (e.status = 'accepted' and e.vet_id = (select auth.uid())))))
$$;

comment on function public.rental_quote(uuid, date, date) is 'Kira hesabı: {days, total, deposit_amount, with_operator, available, min_days_ok …}. Saatlik / dekar fiyatlarda total boştur.';
comment on function public.rental_availability(uuid, date, date) is 'Kiralık makinenin dolu gün aralıkları.';
comment on function public.set_rental_blocked(uuid, date, date, boolean) is 'İLAN SAHİBİ: günleri kapatır / açar. Hata: dates_taken.';
comment on function public.request_rental(jsonb) is 'Kira talebi. Hatalar: dates_taken, min_days, own_listing, listing_not_active.';
comment on function public.request_bulk_order(jsonb) is 'Yem / ürün için toplu sipariş talebi; tutar ilan fiyatından hesaplanır. Hatalar: min_order, out_of_stock.';
comment on function public.apply_to_job(jsonb) is 'İşveren ilanına başvuru ya da iş arayana iş teklifi (details.direction: apply | invite). Hata: already_exists.';
comment on function public.transport_estimate(integer, integer, public.transport_type) is 'İki il arası yaklaşık mesafe / süre; ücret aralığı yayındaki nakliye ilanlarından (yeterli ilan yoksa null).';
comment on function public.request_transport(jsonb) is 'Nakliyeciye taşıma talebi.';
comment on function public.vet_slots(uuid, date) is 'Hekimin randevu saatleri. p_date boşsa boş saati olan ilk gün.';
comment on function public.save_vet_hours(jsonb) is 'HEKİM: haftalık randevu saatleri.';
comment on function public.request_appointment(jsonb) is 'Randevu talebi. Hatalar: invalid_slot, slot_taken, already_exists.';
comment on function public.call_emergency_vet(jsonb) is 'Menzildeki 7/24 hekimlere aynı anda çağrı gönderir; dönen called_count kaç hekime ulaştığıdır (0 ise nearest dolar).';
comment on function public.accept_emergency(uuid) is 'HEKİM: çağrıyı üstlenir (ilk kabul eden alır). Hata: already_taken.';
comment on function public.my_emergencies() is '{mine, incoming}: açık çağrım ve bana gelen çağrılar.';

-- ── Zamanlanmış işler ──────────────────────────────────────────────────────
create or replace function private.service_housekeeping()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.offers;
  u uuid;
  v_done integer;
  v_expired integer;
  v_sent integer := 0;
begin
  update public.offers set status = 'completed'
  where status = 'accepted' and ((kind = 'appointment' and scheduled_at < now() - interval '1 day')
                              or (kind = 'rental' and end_date < private.today()));
  get diagnostics v_done = row_count;
  update public.vet_emergencies set status = case status when 'open' then 'expired' else 'closed' end::public.emergency_status, closed_at = now()
  where (status = 'open' and created_at < now() - interval '6 hours') or (status = 'accepted' and created_at < now() - interval '2 days');
  get diagnostics v_expired = row_count;

  -- Randevudan 24 saat ve 2 saat önce, kiradan bir gün önce iki tarafa hatırlatma
  for o in
    select * from public.offers x
    where x.status = 'accepted' and ((x.kind = 'appointment' and x.scheduled_at between now() and now() + interval '24 hours')
                                  or (x.kind = 'rental' and x.start_date = private.today() + 1))
    limit 5000
  loop
    foreach u in array array[o.sender_id, o.recipient_id] loop
      if private.notify(u, 'appointments', 'offer.reminder',
           case when o.kind = 'rental' then 'Kiralama yarın başlıyor'
                when o.scheduled_at < now() + interval '2 hours' then 'Randevun yaklaşıyor' else 'Randevu hatırlatması' end,
           concat_ws(' • ', (select l.title from public.listings l where l.id = o.listing_id),
             case when o.kind = 'rental' then private.fmt_date(o.start_date) else private.fmt_datetime(o.scheduled_at) end),
           jsonb_build_object('route', '/mesajlar?sohbet=' || o.conversation_id, 'offer_id', o.id), null,
           format('remind:%s:%s', o.id, case when o.scheduled_at < now() + interval '2 hours' then 2 else 24 end)) is not null then
        v_sent := v_sent + 1;
      end if;
    end loop;
  end loop;
  return jsonb_build_object('completed', v_done, 'emergencies_closed', v_expired, 'reminders', v_sent);
end
$$;

insert into private.app_settings (key, value, description) values
  ('vet_default_slots', '"09:00,10:30,13:00,14:30,16:00"', 'Saatlerini ayarlamamış hekimler için randevu saatleri (Pazar hariç)'),
  ('road_factor_pct', '130', 'Kuş uçuşu uzaklıktan yaklaşık yol uzunluğuna çevirme yüzdesi'),
  ('transport_min_samples', '3', 'Ücret aralığı göstermek için gereken en az nakliye ilanı'),
  ('emergency_daily_limit', '5', 'Bir üyenin günlük acil hekim çağrısı sınırı'),
  ('emergency_max_vets', '15', 'Bir acil çağrının gönderileceği en fazla hekim')
on conflict (key) do nothing;

-- ── Yetkiler ve zamanlama ──────────────────────────────────────────────────
select private.lock_tables('public.rental_bookings', 'public.vet_hours', 'public.vet_emergencies', 'public.vet_emergency_calls');
select private.expose_rpc(array[
  'public.rental_quote(uuid, date, date)', 'public.rental_availability(uuid, date, date)',
  'public.transport_estimate(integer, integer, public.transport_type)', 'public.vet_slots(uuid, date)'
], p_to_anon => true);
select private.expose_rpc(array[
  'public.set_rental_blocked(uuid, date, date, boolean)', 'public.request_rental(jsonb)', 'public.request_bulk_order(jsonb)',
  'public.apply_to_job(jsonb)', 'public.request_transport(jsonb)', 'public.my_vet_hours()', 'public.save_vet_hours(jsonb)',
  'public.request_appointment(jsonb)', 'public.call_emergency_vet(jsonb)', 'public.accept_emergency(uuid)',
  'public.close_emergency(uuid)', 'public.my_emergencies()'
]);
select private.schedule_job('th_services_housekeeping', '*/15 * * * *', $$select private.run_job('service_housekeeping')$$);
