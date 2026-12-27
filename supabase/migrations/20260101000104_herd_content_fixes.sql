-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 104 — Sürü, piyasa, eğitim ve toplu yükleme düzeltmeleri
--
--  • Sürü yazmaları hız sınırlı; toplu iş yalnızca toplu yapılan türleri geçmişe yazar.
--  • Gebelik: boş çıkan kontrol gebeliği kapatır, kuruya ayrılan ineğin beklenen doğumu
--    silinmez, 30 günden eski kayıt bugünkü durumu değiştirmez.
--  • Piyasa: borsa fiyatı ile ilan ortalaması birbirine karışmaz.
--  • "Uzman yanıtı" rozeti yalnızca diploması onaylı hekime ve ekibe verilir.
--  • Rasyon (yem karışımı) maliyeti hesabı da kaydedilebilir.
-- ════════════════════════════════════════════════════════════════════════════

insert into private.app_settings (key, value, description) values
  ('herd_write_hourly_limit', '1000', 'Bir üyenin saatte yapabileceği sürü kaydı (hayvan, olay, görev, süt, gelir-gider)'),
  ('herd_events_daily_limit', '20000', 'Bir üyenin 24 saatte sürü geçmişine yazabileceği satır (toplu iş her hayvana bir satır yazar)')
on conflict (key) do nothing;

-- ── Sürü: hız sınırı ───────────────────────────────────────────────────────
select private.patch_function('public.save_herd_animal(jsonb)',
$old$begin
  if v_id is null and v_client is not null then$old$,
$new$begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');
  if v_id is null and v_client is not null then$new$);
select private.patch_function('public.save_herd_task(jsonb)',
$old$begin
  if v_id is null and v_client is not null then$old$,
$new$begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');
  if v_id is null and v_client is not null then$new$);
select private.patch_function('public.save_herd_finance(jsonb)',
$old$begin
  if v_date > private.today() + 1$old$,
$new$begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');
  if v_date > private.today() + 1$new$);
select private.patch_function('public.record_herd_milk(jsonb)',
$old$begin
  if v_day > private.today()$old$,
$new$begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');
  if v_day > private.today()$new$);
select private.patch_function('public.save_herd_event(jsonb)',
$old$  e public.herd_events;
begin
  if not exists$old$,
$new$  v_positive boolean := case when lower(p ->> 'positive') in ('true', 'false') then private.arg_bool(p, 'positive') end;
  e public.herd_events;
begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');
  if not exists$new$);

-- Toplu iş tek istekte binlerce satır yazabildiği için satır sayısı da sınırlıdır.
create function private.herd_events_guard()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_limit integer := private.setting_int('herd_events_daily_limit', 20000);
begin
  if not private.is_system() and (select count(*) from (
       select 1 from public.herd_events e
       where e.owner_id = auth.uid() and e.created_at > now() - interval '24 hours' limit v_limit + 1) x) > v_limit then
    perform private.raise_error('rate_limited', 'Bugün çok fazla sağlık kaydı işledin. Yarın devam edebilirsin.');
  end if;
  return null;
end
$$;
revoke execute on function private.herd_events_guard() from public, anon, authenticated;
create index herd_events_owner_created_idx on public.herd_events (owner_id, created_at desc);
create trigger herd_events_guard after insert on public.herd_events
  for each statement execute function private.herd_events_guard();

-- ── Sürü: gebelik ve durum ─────────────────────────────────────────────────
select private.patch_function('public.save_herd_animal(jsonb)',
$old$  if a.status <> 'pregnant' then
    a.expected_birth := null;$old$,
$new$  -- Kuruya ayrılan ya da tedavideki gebe ineğin beklenen doğumu durur.
  if a.status = 'healthy' or a.gender = 'male' then
    a.expected_birth := null;$new$);
select private.patch_function('public.save_herd_animal(jsonb)', 'Bu küpe numarası sürünüzde zaten kayıtlı.', 'Bu küpe numarası süründe zaten kayıtlı.');
select private.patch_function('public.save_herd_event(jsonb)',
$old$      when v_type = 'pregnancy_check' and private.arg_bool(p, 'positive') then 'pregnant'$old$,
$new$      when v_type = 'pregnancy_check' and v_positive then 'pregnant'
      when v_type = 'pregnancy_check' and not v_positive and a.status = 'pregnant' then 'healthy'$new$);
select private.patch_function('public.save_herd_event(jsonb)',
$old$      when v_type = 'birth' then null
      when v_type = 'pregnancy_check' and private.arg_bool(p, 'positive')$old$,
$new$      when v_type = 'birth' or (v_type = 'pregnancy_check' and not v_positive) then null
      when v_type = 'pregnancy_check' and v_positive$new$);
select private.patch_function('public.save_herd_event(jsonb)',
$old$  where a.id = v_animal and a.exit_type is null;$old$,
$new$  where a.id = v_animal and a.exit_type is null
    -- Daha eski kayıt yalnızca geçmişe yazılır; geç işlenen doğum ise süren gebeliği yine kapatır.
    and (v_date >= private.today() - 30 or (v_type = 'birth' and v_date >= a.expected_birth - 45));$new$);

-- Takvimdeki işin sonucu işlem formundan girilir (doğum, gebelik kontrolü): işlem yazılırken iş de
-- tamamlanır. Yanıtı kaybolup yeniden gönderilen istek ikinci kez yazmaz.
alter table public.herd_events add column client_id uuid;
comment on column public.herd_events.client_id is 'İstemcinin istek kimliği; aynı istek ikinci kez kayıt açmaz.';
create unique index herd_events_client_idx on public.herd_events (owner_id, client_id) where client_id is not null;
select private.patch_function('public.save_herd_event(jsonb)',
$old$  e public.herd_events;
begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');$old$,
$new$  v_task uuid := private.arg_uuid(p, 'task_id', 'Görev');
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  t public.herd_tasks;
  e public.herd_events;
begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');
  select * into e from public.herd_events x where x.owner_id = v_uid and x.client_id = v_client;
  if found then
    return to_jsonb(e) - 'owner_id' - 'client_id';
  end if;$new$);
select private.patch_function('public.save_herd_event(jsonb)',
$old$  insert into public.herd_events (owner_id, animal_id, type, title, note, event_date, attachment_path)$old$,
$new$  if v_task is not null then
    update public.herd_tasks x set done_at = now()
    where x.id = v_task and x.owner_id = v_uid and x.done_at is null and x.animal_ids = array[v_animal] returning * into t;
    if not found then
      perform private.raise_error('not_found', 'Bekleyen görev bulunamadı.', 'PT404');
    end if;
    if t.repeat_days is not null then
      insert into public.herd_tasks (owner_id, type, title, note, due_date, animal_ids, repeat_days)
      values (v_uid, t.type, t.title, t.note, v_date + t.repeat_days, t.animal_ids, t.repeat_days);
    end if;
  end if;
  insert into public.herd_events (owner_id, animal_id, type, title, note, event_date, attachment_path, task_id, client_id)$new$);
select private.patch_function('public.save_herd_event(jsonb)',
$old$private.check_own_path(p ->> 'attachment_path', v_uid))
  returning * into e;$old$,
$new$private.check_own_path(p ->> 'attachment_path', v_uid), v_task, v_client)
  returning * into e;$new$);
select private.patch_function('public.save_herd_event(jsonb)',
$old$  return to_jsonb(e) - 'owner_id';$old$, $new$  return to_jsonb(e) - 'owner_id' - 'client_id';$new$);
-- "Gebe" süzgeci, genel bakıştaki gebe sayısıyla aynı hayvanları gösterir.
select private.patch_function('public.list_herd_animals(text, public.herd_group, public.herd_status, boolean, integer, integer)',
$old$(p_status is null or a.status = p_status)$old$,
$new$(p_status is null or a.status = p_status or (p_status = 'pregnant' and a.expected_birth is not null))$new$);
-- Yanıtı kaybolan kayıt düzeltilip yeniden gönderilirse son yazılan geçerlidir.
select private.patch_function('public.save_herd_finance(jsonb)',
$old$do update set note = excluded.note$old$,
$new$do update
      set kind = excluded.kind, category = excluded.category, amount = excluded.amount, entry_date = excluded.entry_date, note = excluded.note$new$);

-- ── Sürü: takvim işleri ────────────────────────────────────────────────────
-- Doğum, tohumlama, hastalık gibi tek hayvana özgü türler gruba toptan yazılmaz.
select private.patch_function('public.complete_herd_task(uuid, date)',
$old$begin
  update public.herd_tasks set done_at = now()$old$,
$new$begin
  perform private.enforce_rate_limit('herd_write', 'herd_write_hourly_limit', 1000, interval '1 hour');
  update public.herd_tasks set done_at = now()$new$);
select private.patch_function('public.complete_herd_task(uuid, date)',
$old$  if t.type <> 'other' then$old$,
$new$  if t.type in ('vaccination', 'deworming', 'exam', 'hoof_care', 'shearing') or (t.type <> 'other' and cardinality(t.animal_ids) > 0) then$new$);
select private.patch_function('public.complete_herd_task(uuid, date)',
$old$select v_uid, x, t.type, t.title, t.note, v_date, t.id$old$,
$new$select v_uid, x, t.type, t.title, case when cardinality(t.animal_ids) > 0 then t.note end, v_date, t.id$new$);
-- Tek hayvana planlanan işte hayvanın adı da döner.
select private.patch_function('private.herd_task_json(public.herd_tasks)',
$old$    'target_count',$old$,
$new$    'animal_name', case when cardinality(t.animal_ids) = 1 then (
      select coalesce(a.name, a.ear_tag) from public.herd_animals a where a.id = t.animal_ids[1]) end,
    'target_count',$new$);
comment on function public.complete_herd_task(uuid, date) is
  'Görevi tamamlar; toplu yapılan işleri (aşı, parazit, muayene, tırnak, kırkım) hedef hayvanların, tek hayvana özgü işleri seçilen hayvanın geçmişine yazar; tekrarlıysa sonrakini açar (next).';

-- ── Sürü: süt ──────────────────────────────────────────────────────────────
select private.patch_function('public.record_herd_milk(jsonb)',
$old$m.animal_id is not distinct from v_animal;
  elsif$old$,
$new$m.animal_id is not distinct from v_animal;
    if not found then
      perform private.raise_error('not_found', case when v_animal is null
        then 'Bu gün için yazılmış sürü toplamı yok; görünen miktar hayvan kayıtlarının toplamıdır.'
        else 'Bu hayvanın o güne ait süt kaydı yok.' end, 'PT404');
    end if;
  elsif$new$);
-- Sürü toplamı girilmemiş günde tek ineğin kaydı bütün sürünün sütü sayılmaz.
select private.patch_function('private.herd_milk_days(uuid, date, date)',
$old$  group by m.day$old$,
$new$  group by m.day
  having bool_or(m.animal_id is null) or count(m.animal_id) * 2 >= (
    select count(*) from public.herd_animals a where a.owner_id = p_owner and a.exit_type is null and a.herd_group = 'milking')$new$);
-- Laktasyon ayı gerçek doğumdan sayılır; doğum kaydı yoksa eğri çizilmez.
select private.patch_function('public.get_herd_animal(uuid)',
$old$  -- Laktasyon son doğumla başlar; doğum kaydı yoksa son 10 ay alınır.$old$,
$new$  -- Laktasyon son doğumla başlar; doğum kaydı yoksa eğri boştur.$new$);
select private.patch_function('public.get_herd_animal(uuid)',
$old$
  v_calving := greatest(coalesce(v_calving, private.today() - 304), private.today() - 457);$old$, '');
select private.patch_function('public.get_herd_animal(uuid)',
$old$r.animal_id = a.id and r.day >= v_calving$old$,
$new$r.animal_id = a.id and r.day >= greatest(v_calving, private.today() - 457) and v_calving is not null$new$);
-- Uzun laktasyonda en yeni aylar kesilmez (son 15 ay en çok 17 dilime düşer).
select private.patch_function('public.get_herd_animal(uuid)',
$old$group by 1 order by 1 limit 15) t),$old$, $new$group by 1 order by 1 desc limit 18) t),$new$);

-- ── Sürü: genel bakış ──────────────────────────────────────────────────────
-- Süren ay, geçen ayın aynı günlerine kadar olan bölümüyle karşılaştırılır.
select private.patch_function('public.herd_overview()',
$old$filter (where f.entry_date < v_month), 0)$old$,
$new$filter (where f.entry_date < v_month and f.entry_date <= (v_today - interval '1 month')::date), 0)$new$);
select private.patch_function('public.herd_overview()',
$old$and a.exit_type is null and a.status = 'pregnant')$old$,
$new$and a.exit_type is null and (a.status = 'pregnant' or a.expected_birth is not null))$new$);
-- Sürü toplamı yazılmamış gün işaretlenir ("Bu günün kaydını sil" yalnızca toplam varken görünür).
select private.patch_function('public.herd_overview()',
$old$jsonb_build_object('day', d.day, 'liters', d.liters) order by d.day)$old$,
$new$jsonb_build_object('day', d.day, 'liters', d.liters, 'herd_total', exists (
                 select 1 from public.herd_milk m where m.owner_id = v_uid and m.day = d.day and m.animal_id is null)) order by d.day)$new$);
-- Bir haftadan çok gecikmiş işler sona gider ki bugünün aşısını gizlemesin.
select private.patch_function('public.herd_overview()',
$old$order by x.due_date, x.created_at limit 8)$old$,
$new$order by (x.due_date < v_today - 7), x.due_date, x.created_at limit 50)$new$);
select private.patch_function('public.herd_overview()',
$old$jsonb_agg(private.herd_task_json(t) order by t.due_date, t.created_at)$old$,
$new$jsonb_agg(private.herd_task_json(t) order by (t.due_date < v_today - 7), t.due_date, t.created_at)$new$);

-- ── Piyasa ─────────────────────────────────────────────────────────────────
-- Ekibin girdiği fiyat 10 gün geçerlidir; değişim ve grafik aynı kaynağın kendi içindedir.
select private.patch_function('public.market_overview()',
$old$x.day > private.today() - 90 order by x.day desc limit 1) l on true$old$,
$new$x.day > private.today() - 90
                         order by (x.origin = 'staff' and x.day > private.today() - 10) desc, x.day desc limit 1) l on true$new$);
select private.patch_function('public.market_overview()',
$old$private.market_price_at(p.id, l.day - 28, 60)$old$,
$new$(select m.price from public.market_prices m where m.product_id = p.id and m.origin = l.origin
                                                     and m.day between l.day - 87 and l.day - 28 order by m.day desc limit 1)$new$);
select private.patch_function('public.market_overview()',
$old$where x.product_id = p.id and x.day >= m.d::date$old$,
$new$where x.product_id = p.id and x.origin = l.origin and x.day >= m.d::date$new$);
-- Bölgede yalnızca bir fiyat girildiyse öbürünün son değeri kalır.
select private.patch_function('public.market_overview()',
$old$from (select distinct on (x.region) x.* from public.regional_prices x where x.day > private.today() - 90 order by x.region, x.day desc) r)$old$,
$new$from (select x.region, max(x.day) as day, (array_agg(x.source order by x.day desc))[1] as source,
                   (array_agg(x.beef order by x.day desc) filter (where x.beef is not null))[1] as beef,
                   (array_agg(x.lamb order by x.day desc) filter (where x.lamb is not null))[1] as lamb
            from public.regional_prices x where x.day > private.today() - 90 group by x.region) r)$new$);

-- ── Eğitim ─────────────────────────────────────────────────────────────────
select private.patch_function('public.answer_question(uuid, text)',
$old$  perform private.enforce_rate_limit('answer',$old$,
$new$  if private.is_blocked_between(v_uid, q.author_id) then
    perform private.raise_error('blocked', 'Bu üyenin sorusuna yanıt yazamazsın.', '42501');
  end if;
  perform private.enforce_rate_limit('answer',$new$);
-- Ziraat mühendisi diploması türü henüz yok: bitki sorularında yalnızca ekip "uzman"dır.
select private.patch_function('public.answer_question(uuid, text)',
$old$case when q.topic = 'vet' then pr.vet_verified else pr.professional_verified end$old$,
$new$(q.topic = 'vet' and pr.vet_verified)$new$);

-- ── Finans ─────────────────────────────────────────────────────────────────
alter type public.calculation_kind add value 'ration';
comment on function public.save_calculation(jsonb) is
  'Hesaplama kaydeder: {kind: loan | fattening | ration, title?, input, result, client_id}.';

-- ── Toplu ilan yükleme ─────────────────────────────────────────────────────
-- Sınır, bildirilen satır sayısını değil gerçekten işlenen satırları sayar: yarım kalan
-- yükleme ve düzeltilmiş satırlar aynı gün yeniden gönderilebilir.
select private.patch_function('public.import_listings(jsonb)',
$old$  if v_job is null then
    if (select coalesce(sum(x.total_rows), 0) from public.import_jobs x where x.organization_id = o.id and x.created_at > now() - interval '24 hours')
         + private.arg_int(p, 'total_rows', 'Satır sayısı', 1, 1000, true) > private.setting_int('import_daily_rows', 1000) then
      perform private.raise_error('rate_limited', 'Günlük toplu yükleme sınırına ulaştın.');
    end if;$old$,
$new$  if (select coalesce(sum(x.imported_count + x.failed_count), 0) from public.import_jobs x
      where (x.organization_id = o.id or x.user_id = v_uid) and x.updated_at > now() - interval '24 hours')
       + jsonb_array_length(v_rows) > private.setting_int('import_daily_rows', 5000) then
    perform private.raise_error('rate_limited', 'Günlük toplu yükleme sınırına ulaştın.');
  end if;
  if v_job is null then$new$);
update private.app_settings set value = '5000' where key = 'import_daily_rows' and value = '1000';
