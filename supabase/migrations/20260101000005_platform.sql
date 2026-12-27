-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 05 — Platform: herkesin dayandığı ortak altyapı
--
--  • Erişim kurma      : lock_tables(), expose_rpc(), setup_content_table()
--  • Yetki kısayolları : require_active_user / require_staff / require_admin,
--                        enforce_rate_limit, visitor_key
--  • Girdi okuma       : arg_text / arg_num / arg_int / arg_bool / arg_date / arg_uuid / arg_enum
--  • Zamanlanmış işler : schedule_job, run_job, record_job_run
--  • Aylık bölümleme   : register_partitioned_table, maintain_partitions
--  • Denetim kaydı     : audit, audit_row_change
--  • Gerçek zaman      : broadcast_to_user (Supabase Realtime · özel kanal)
--  • Bildirimler       : notifications, notify() ve okuma RPC'leri
--  • Kullanıcı tercihleri (kontrol listesi vb.) : get_my_prefs / set_my_pref
--  • Depolama kovaları ve politikaları
--
--  ERİŞİM KURALI: public şemasındaki tablolara API rolleri (anon, authenticated)
--  doğrudan erişemez; her okuma ve yazma RPC üzerinden yapılır. Tek istisna,
--  personelin düzenlediği içerik tablolarıdır (setup_content_table).
--  Supabase'in yeni projelerinde tablolar API'ye kendiliğinden açılmaz, eskilerinde
--  açılır; bu dosya iki durumda da aynı sonucu verecek şekilde yetkileri açıkça yazar.
-- ════════════════════════════════════════════════════════════════════════════

-- ── Erişim kurma yardımcıları (yalnızca migration'lar kullanır) ────────────
-- Tabloyu API rollerine tümüyle kapatır ve RLS'i açar.
create or replace function private.lock_tables(variadic p_tables text[])
returns void
language plpgsql
as $$
declare
  v_table text;
begin
  foreach v_table in array p_tables loop
    execute format('alter table %s enable row level security', v_table::regclass);
    execute format('revoke all on table %s from anon, authenticated', v_table::regclass);
    execute format('grant all on table %s to service_role', v_table::regclass);
  end loop;
end
$$;

comment on function private.lock_tables(text[]) is
  'Migration yardımcısı: tablolarda RLS''i açar, API rollerinin bütün yetkilerini kaldırır (erişim yalnızca RPC ile).';

-- RPC'yi açar: PUBLIC ve anon kapatılır, authenticated (istenirse anon) açılır.
create or replace function private.expose_rpc(p_functions text[], p_to_anon boolean default false)
returns void
language plpgsql
as $$
declare
  v_fn text;
begin
  foreach v_fn in array p_functions loop
    execute format('revoke execute on function %s from public, anon', v_fn::regprocedure);
    execute format('grant execute on function %s to authenticated, service_role', v_fn::regprocedure);
    if p_to_anon then
      execute format('grant execute on function %s to anon', v_fn::regprocedure);
    end if;
  end loop;
end
$$;

comment on function private.expose_rpc(text[], boolean) is
  'Migration yardımcısı: RPC''yi yalnızca giriş yapmış kullanıcılara (p_to_anon ise ziyaretçilere de) açar.';

-- ── Yetki kısayolları ──────────────────────────────────────────────────────
create or replace function private.require_active_user()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_suspended boolean;
  v_deleted timestamptz;
begin
  select p.is_suspended, p.deleted_at into v_suspended, v_deleted
  from public.profiles p where p.id = v_uid;
  if not found or v_deleted is not null then
    perform private.raise_error('auth_required', 'Bu hesap kapatılmış. Yeniden giriş yapmalısınız.', '42501');
  end if;
  if v_suspended then
    perform private.raise_error('account_suspended',
      'Hesabınız askıya alındığı için bu işlemi yapamazsınız. Yardım sayfasından bize ulaşabilirsiniz.', '42501');
  end if;
  return v_uid;
end
$$;

create or replace function private.require_staff()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  if not private.is_staff() then
    perform private.raise_error('forbidden', 'Bu işlem yalnızca yetkili ekip tarafından yapılabilir.', '42501');
  end if;
  return v_uid;
end
$$;

create or replace function private.require_admin()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  if not private.is_admin() then
    perform private.raise_error('forbidden', 'Bu işlem yalnızca yöneticiler tarafından yapılabilir.', '42501');
  end if;
  return v_uid;
end
$$;

comment on function private.require_active_user() is 'Oturum açmış, askıda ve kapatılmış olmayan kullanıcının kimliği; aksi durumda auth_required / account_suspended.';
comment on function private.require_staff() is 'Personel kimliği; personel değilse forbidden.';
comment on function private.require_admin() is 'Yönetici kimliği; yönetici değilse forbidden.';

-- Oturumsuz ziyaretçinin günlük anahtarı: IP + tarayıcı + gün + sunucu gizinin
-- özeti. IP'nin kendisi hiçbir yere yazılmaz ve özet ertesi gün değişir (KVKK).
insert into private.app_settings (key, value, description) values
  ('visitor_salt', to_jsonb(gen_random_uuid()::text), 'Ziyaretçi özeti için rastgele sunucu gizi (değiştirmeyin)')
on conflict (key) do nothing;

create or replace function private.visitor_key(p_with_agent boolean default true)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select md5(concat_ws('|',
    coalesce(h.j ->> 'cf-connecting-ip', nullif(split_part(h.j ->> 'x-forwarded-for', ',', 1), ''), 'yerel'),
    case when p_with_agent then h.j ->> 'user-agent' end,
    (now() at time zone 'Europe/Istanbul')::date::text,
    private.setting_text('visitor_salt', '')))::uuid
  from (select coalesce(nullif(current_setting('request.headers', true), ''), '{}')::jsonb as j) h
$$;

comment on function private.visitor_key(boolean) is
  'Ziyaretçinin günlük, geri döndürülemez anahtarı (hız sınırı ve tekil görüntülenme için). p_with_agent = false ise yalnızca IP''ye göre.';

create or replace function private.enforce_rate_limit(
  p_action text,
  p_setting_key text,
  p_default integer,
  p_window interval
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.hit_rate_limit(coalesce(auth.uid(), private.visitor_key(false)), p_action,
                                private.setting_int(p_setting_key, p_default), p_window) then
    perform private.raise_error('rate_limited',
      'Kısa sürede çok fazla işlem yaptınız. Lütfen biraz sonra tekrar deneyin.');
  end if;
end
$$;

comment on function private.enforce_rate_limit(text, text, integer, interval) is
  'Geçerli kullanıcı (oturumsuzsa IP özeti) için sayaç artırır; sınır (app_settings anahtarı, yoksa varsayılan) aşılırsa rate_limited hatası verir.';

-- İstemcinin bilmesi gereken açık ayarlar (is_public = true): { "<anahtar>": değer }.
create or replace function public.app_config()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_object_agg(s.key, s.value), '{}'::jsonb) from private.app_settings s where s.is_public
$$;
comment on function public.app_config() is 'Herkese açık uygulama ayarları (ör. escrow_enabled, support_email).';
select private.expose_rpc(array['public.app_config()'], p_to_anon => true);

insert into private.app_settings (key, value, description, is_public) values
  ('escrow_enabled', 'false', 'Emanet ödeme açık mı? Lisanslı ödeme kuruluşu bağlanmadan true yapılmamalıdır.', true),
  ('support_email', '""', 'Yardım sayfasında gösterilecek e-posta adresi', true),
  ('support_phone', '""', 'Yardım sayfasında gösterilecek telefon', true),
  ('support_hours', '"Hafta içi 09:00 – 18:00"', 'Destek çalışma saatleri', true)
on conflict (key) do nothing;

-- ── Girdi okuma (jsonb gövdeden doğrulanmış alan) ──────────────────────────
-- Hata iletileri kullanıcıya gösterilir; p_label alanın Türkçe adıdır.
create or replace function private.arg_text(
  p jsonb, p_key text, p_label text, p_max integer,
  p_required boolean default false, p_min integer default 0
)
returns text
language plpgsql
immutable
as $$
declare
  v text := nullif(btrim(p ->> p_key), '');
begin
  if v is null then
    if p_required then
      perform private.raise_error('missing_field', p_label || ' zorunludur.');
    end if;
    return null;
  end if;
  if char_length(v) > p_max then
    perform private.raise_error('invalid_' || p_key, format('%s en çok %s karakter olabilir.', p_label, p_max));
  end if;
  if char_length(v) < p_min then
    perform private.raise_error('invalid_' || p_key, format('%s en az %s karakter olmalıdır.', p_label, p_min));
  end if;
  return v;
end
$$;

create or replace function private.arg_num(
  p jsonb, p_key text, p_label text, p_min numeric, p_max numeric, p_required boolean default false
)
returns numeric
language plpgsql
immutable
as $$
declare
  v_text text := nullif(btrim(p ->> p_key), '');
  v numeric;
begin
  if v_text is null then
    if p_required then
      perform private.raise_error('missing_field', p_label || ' zorunludur.');
    end if;
    return null;
  end if;
  if v_text !~ '^-?\d{1,14}(\.\d{1,10})?$' then
    perform private.raise_error('invalid_' || p_key, p_label || ' geçerli bir sayı olmalıdır.');
  end if;
  v := v_text::numeric;
  if v < p_min or v > p_max then
    perform private.raise_error('invalid_' || p_key,
      format('%s %s ile %s arasında olmalıdır.', p_label, trim_scale(p_min), trim_scale(p_max)));
  end if;
  return v;
end
$$;

create or replace function private.arg_int(
  p jsonb, p_key text, p_label text, p_min integer, p_max integer, p_required boolean default false
)
returns integer
language plpgsql
immutable
as $$
begin
  return round(private.arg_num(p, p_key, p_label, p_min, p_max, p_required))::integer;
end
$$;

create or replace function private.arg_bool(p jsonb, p_key text, p_default boolean default false)
returns boolean
language sql
immutable
as $$
  select case lower(p ->> p_key)
    when 'true' then true when 'false' then false else p_default end
$$;

create or replace function private.arg_date(
  p jsonb, p_key text, p_label text, p_required boolean default false
)
returns date
language plpgsql
stable
as $$
declare
  v_text text := nullif(btrim(p ->> p_key), '');
begin
  if v_text is null then
    if p_required then
      perform private.raise_error('missing_field', p_label || ' zorunludur.');
    end if;
    return null;
  end if;
  return left(v_text, 10)::date;
exception when others then
  if sqlerrm = 'missing_field' then
    raise;
  end if;
  perform private.raise_error('invalid_' || p_key, p_label || ' geçerli bir tarih olmalıdır.');
end
$$;

create or replace function private.arg_uuid(
  p jsonb, p_key text, p_label text, p_required boolean default false
)
returns uuid
language plpgsql
immutable
as $$
declare
  v_text text := nullif(btrim(p ->> p_key), '');
begin
  if v_text is null then
    if p_required then
      perform private.raise_error('missing_field', p_label || ' zorunludur.');
    end if;
    return null;
  end if;
  if v_text !~* '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$' then
    perform private.raise_error('invalid_' || p_key, p_label || ' geçersiz.');
  end if;
  return v_text::uuid;
end
$$;

-- Değeri enum etiketleri arasında arar ve metin olarak döndürür (çağıran türe çevirir).
create or replace function private.arg_enum(
  p jsonb, p_key text, p_label text, p_type regtype, p_required boolean default false
)
returns text
language plpgsql
stable
as $$
declare
  v_text text := nullif(btrim(p ->> p_key), '');
begin
  if v_text is null then
    if p_required then
      perform private.raise_error('missing_field', p_label || ' zorunludur.');
    end if;
    return null;
  end if;
  if not exists (select 1 from pg_catalog.pg_enum e where e.enumtypid = p_type and e.enumlabel = v_text) then
    perform private.raise_error('invalid_' || p_key, p_label || ' için geçersiz bir değer seçildi.');
  end if;
  return v_text;
end
$$;

-- Tek değer ya da dizi; her öğe enum etiketi olmalıdır. Boşsa null.
create or replace function private.arg_enums(p jsonb, p_key text, p_label text, p_type regtype)
returns text[]
language plpgsql
stable
as $$
declare
  v text[] := private.jsonb_text_array(p -> p_key);
begin
  if v is null or cardinality(v) = 0 then
    return null;
  end if;
  if exists (select 1 from unnest(v) x
             where not exists (select 1 from pg_catalog.pg_enum e where e.enumtypid = p_type and e.enumlabel = x)) then
    perform private.raise_error('invalid_' || p_key, p_label || ' için geçersiz bir değer seçildi.');
  end if;
  return v;
end
$$;

comment on function private.arg_text(jsonb, text, text, integer, boolean, integer) is 'jsonb gövdeden kırpılmış, uzunluğu denetlenmiş metin okur.';
comment on function private.arg_num(jsonb, text, text, numeric, numeric, boolean) is 'jsonb gövdeden aralığı denetlenmiş sayı okur.';
comment on function private.arg_enum(jsonb, text, text, regtype, boolean) is 'jsonb gövdeden, verilen enum türünde geçerli bir etiket okur.';
comment on function private.arg_enums(jsonb, text, text, regtype) is 'jsonb gövdeden, verilen enum türünde geçerli etiketler dizisi okur (tek değer de kabul edilir).';

-- Yüklenen dosya yolu gerçekten bu kullanıcının klasöründe mi? ('<uid>/<dosya>')
create or replace function private.check_own_path(p_path text, p_user_id uuid)
returns text
language plpgsql
immutable
as $$
declare
  v text := nullif(btrim(p_path), '');
begin
  if v is null then
    return null;
  end if;
  if v !~ ('^' || p_user_id::text || '/[A-Za-z0-9][A-Za-z0-9._/-]{0,200}$') or v like '%..%' then
    perform private.raise_error('invalid_file_path', 'Dosya kendi klasörünüze yüklenmiş olmalıdır.');
  end if;
  return v;
end
$$;

comment on function private.check_own_path(text, uuid) is
  'Depolama yolunun ilk klasörünün kullanıcının kimliği olduğunu doğrular; değilse invalid_file_path.';

-- Bugün (Türkiye saati).
create or replace function private.today()
returns date
language sql
stable
as $$ select (now() at time zone 'Europe/Istanbul')::date $$;

comment on function private.today() is 'Türkiye saatine göre bugünün tarihi.';

-- ── Türkçe biçimleme (bildirim metinleri için) ─────────────────────────────
-- 85000 → "85.000 TL", 14.5 → "14,50 TL"
create or replace function private.fmt_tl(p_amount numeric)
returns text
language sql
immutable
as $$
  select case when p_amount is null then null
    else translate(to_char(p_amount, case when p_amount = trunc(p_amount) then 'FM999,999,999,990' else 'FM999,999,999,990.00' end),
                   ',.', '.,') || ' TL' end
$$;
comment on function private.fmt_tl(numeric) is 'Türkçe para biçimi: 85000 → "85.000 TL".';

-- 2026-12-26 → "26 Aralık 2026"
create or replace function private.fmt_date(p_date date)
returns text
language sql
immutable
as $$
  select extract(day from p_date)::text || ' '
    || (array['Ocak','Şubat','Mart','Nisan','Mayıs','Haziran','Temmuz','Ağustos','Eylül','Ekim','Kasım','Aralık'])[extract(month from p_date)::integer]
    || ' ' || extract(year from p_date)::text
$$;

-- "26 Aralık 2026 14:30" (Türkiye saati)
create or replace function private.fmt_datetime(p_at timestamptz)
returns text
language sql
stable
as $$
  select private.fmt_date((p_at at time zone 'Europe/Istanbul')::date) || ' '
    || to_char(p_at at time zone 'Europe/Istanbul', 'HH24:MI')
$$;

comment on function private.fmt_date(date) is 'Türkçe tarih: "26 Aralık 2026".';
comment on function private.fmt_datetime(timestamptz) is 'Türkçe tarih ve saat (Türkiye saati): "26 Aralık 2026 14:30".';

-- ── Zamanlanmış işler ──────────────────────────────────────────────────────
create or replace function private.schedule_job(p_name text, p_schedule text, p_command text)
returns void
language plpgsql
as $$
begin
  if to_regprocedure('cron.schedule(text, text, text)') is null then
    raise notice 'pg_cron yok: "%" işi zamanlanmadı.', p_name;
    return;
  end if;
  execute format('select cron.schedule(%L, %L, %L)', p_name, p_schedule, p_command);
end
$$;

comment on function private.schedule_job(text, text, text) is
  'pg_cron işini kurar (aynı ad varsa günceller); pg_cron yoksa uyarıyla geçer. Ad: th_<modül>_<iş>.';

create or replace function private.record_job_run(p_job text, p_result jsonb)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.job_state as j (job, last_run_at, last_result, last_error)
  values (p_job, clock_timestamp(), p_result, null)
  on conflict (job) do update
    set last_run_at = excluded.last_run_at, last_result = excluded.last_result, last_error = null
$$;

-- private.<p_name>() işlevini çalıştırır; süreyi, sonucu ve hatayı job_state'e yazar.
create or replace function private.run_job(p_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_start timestamptz := clock_timestamp();
  v_result jsonb;
  v_error text;
begin
  begin
    execute format('select to_jsonb(private.%I())', p_name) into v_result;
  exception when others then
    v_error := left(sqlerrm, 500);
  end;
  insert into private.job_state as j (job, last_run_at, last_result, last_error, duration_ms)
  values (p_name, clock_timestamp(), v_result, v_error,
          (extract(epoch from clock_timestamp() - v_start) * 1000)::integer)
  on conflict (job) do update
    set last_run_at = excluded.last_run_at,
        last_result = coalesce(excluded.last_result, j.last_result),
        last_error = excluded.last_error,
        duration_ms = excluded.duration_ms;
  return coalesce(v_result, jsonb_build_object('error', v_error));
end
$$;

comment on function private.run_job(text) is
  'Zamanlanmış iş sarmalayıcısı: private.<ad>() işlevini çalıştırır, sonucu / hatayı private.job_state tablosuna yazar.';

-- Özet tablosu bayatladıysa işi hemen çalıştırır (pg_cron durmuş olsa da sayfa güncel kalır).
create or replace function private.run_job_if_stale(p_name text, p_max_age interval)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_last timestamptz;
begin
  select j.last_run_at into v_last from private.job_state j where j.job = p_name;
  if v_last is not null and v_last > now() - p_max_age then
    return;
  end if;
  -- Aynı anda tek oturum tazelesin; diğerleri eski özeti kullansın.
  if pg_try_advisory_xact_lock(hashtext('th_job_' || p_name)) then
    perform private.run_job(p_name);
  end if;
end
$$;

comment on function private.run_job_if_stale(text, interval) is
  'İşin son çalışması p_max_age''den eskiyse (ya da hiç çalışmadıysa) hemen çalıştırır.';

-- ── Aylık bölümleme ────────────────────────────────────────────────────────
create table private.partitioned_tables (
  parent regclass primary key,
  keep_months integer not null check (keep_months between 1 and 120)
);
comment on table private.partitioned_tables is 'Aylık bölümlenen olay tabloları ve saklama süreleri (ay).';

create or replace function private.ensure_partitions(p_parent regclass, p_months_ahead integer default 2)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_schema text;
  v_name text;
  v_from date := date_trunc('month', now() at time zone 'UTC')::date;
  v_to date;
  v_part text;
  v_created integer := 0;
begin
  select n.nspname, c.relname into v_schema, v_name
  from pg_catalog.pg_class c join pg_catalog.pg_namespace n on n.oid = c.relnamespace
  where c.oid = p_parent;
  for i in 0..p_months_ahead loop
    v_to := (v_from + interval '1 month')::date;
    v_part := format('%s_y%sm%s', v_name, to_char(v_from, 'YYYY'), to_char(v_from, 'MM'));
    if to_regclass(format('%I.%I', v_schema, v_part)) is null then
      execute format('create table %I.%I partition of %I.%I for values from (%L) to (%L)',
        v_schema, v_part, v_schema, v_name, v_from::text || ' 00:00:00+00', v_to::text || ' 00:00:00+00');
      v_created := v_created + 1;
    end if;
    v_from := v_to;
  end loop;
  return v_created;
end
$$;

create or replace function private.register_partitioned_table(p_parent regclass, p_keep_months integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into private.partitioned_tables (parent, keep_months) values (p_parent, p_keep_months)
  on conflict (parent) do update set keep_months = excluded.keep_months;
  perform private.ensure_partitions(p_parent, 2);
end
$$;

comment on function private.register_partitioned_table(regclass, integer) is
  'Aylık bölümlemeye alır: içinde bulunulan ve sonraki 2 ayın bölümünü açar. Yenilerini maintain_partitions işi açar, eskilerini düşürür.';

create or replace function private.maintain_partitions()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  v_created integer := 0;
  v_dropped integer := 0;
  v_limit text;
begin
  for r in select pt.parent, pt.keep_months from private.partitioned_tables pt loop
    v_created := v_created + private.ensure_partitions(r.parent, 2);
    v_limit := to_char(date_trunc('month', now() at time zone 'UTC') - make_interval(months => r.keep_months), '"y"YYYY"m"MM');
    declare
      c record;
    begin
      for c in
        select i.inhrelid::regclass as part
        from pg_catalog.pg_inherits i join pg_catalog.pg_class k on k.oid = i.inhrelid
        where i.inhparent = r.parent
          and substring(k.relname from 'y\d{4}m\d{2}$') < v_limit
      loop
        execute format('drop table %s', c.part);
        v_dropped := v_dropped + 1;
      end loop;
    end;
  end loop;
  return jsonb_build_object('created', v_created, 'dropped', v_dropped);
end
$$;

-- ── Denetim kaydı ──────────────────────────────────────────────────────────
create table private.audit_log (
  id bigint generated always as identity,
  actor_id uuid,
  action text not null check (char_length(action) <= 80),
  entity text not null check (char_length(entity) <= 80),
  entity_id text,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  primary key (id, created_at)
) partition by range (created_at);

comment on table private.audit_log is
  'Personel işlemleri ve içerik değişiklikleri. Aylık bölümlü; 24 ay saklanır. Yalnızca private.audit() yazar.';
create index audit_log_entity_idx on private.audit_log (entity, entity_id, created_at desc);
create index audit_log_actor_idx on private.audit_log (actor_id, created_at desc);
select private.register_partitioned_table('private.audit_log', 24);

create or replace function private.audit(
  p_action text, p_entity text, p_entity_id text, p_data jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    insert into private.audit_log (actor_id, action, entity, entity_id, data)
    values (auth.uid(), p_action, p_entity, p_entity_id, coalesce(p_data, '{}'::jsonb));
  exception when check_violation then
    -- Ayın bölümü yoksa (uzun süre duraklatılmış proje) aç ve yeniden dene.
    perform private.ensure_partitions('private.audit_log', 2);
    insert into private.audit_log (actor_id, action, entity, entity_id, data)
    values (auth.uid(), p_action, p_entity, p_entity_id, coalesce(p_data, '{}'::jsonb));
  end;
end
$$;

comment on function private.audit(text, text, text, jsonb) is 'Denetim kaydı ekler (işlemi yapan auth.uid()).';

create or replace function private.audit_row_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row jsonb := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
begin
  perform private.audit(lower(tg_op), tg_table_name, v_row ->> 'id', v_row);
  return null;
end
$$;

comment on function private.audit_row_change() is 'İçerik tablolarındaki her değişikliği denetim kaydına yazan AFTER tetikleyicisi.';

-- İçerik (CMS) tablosu: herkes RPC ile okur, personel doğrudan tabloda düzenler.
create or replace function private.setup_content_table(p_table text)
returns void
language plpgsql
as $$
declare
  t regclass := p_table::regclass;
  v_name text := (select relname from pg_catalog.pg_class where oid = t);
begin
  perform private.lock_tables(p_table);
  execute format('grant select, insert, update, delete on table %s to authenticated', t);
  execute format('create policy %I on %s for all to authenticated using ((select private.is_staff())) with check ((select private.is_staff()))',
    v_name || '_staff_all', t);
  execute format('create trigger %I after insert or update or delete on %s for each row execute function private.audit_row_change()',
    v_name || '_audit', t);
  if exists (select 1 from pg_catalog.pg_attribute a where a.attrelid = t and a.attname = 'updated_at' and not a.attisdropped) then
    execute format('create trigger %I before update on %s for each row execute function private.set_updated_at()',
      v_name || '_set_updated_at', t);
  end if;
end
$$;

comment on function private.setup_content_table(text) is
  'Migration yardımcısı: içerik tablosunu kurar — RLS, yalnızca personele açık okuma/yazma politikası, denetim kaydı ve updated_at tetikleyicisi.';

-- ── Gerçek zaman (Broadcast) ───────────────────────────────────────────────
create or replace function private.broadcast_to_user(p_user_id uuid, p_event text, p_payload jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_user_id is null then
    return;
  end if;
  perform realtime.send(p_payload, p_event, 'user:' || p_user_id::text, true);
exception when others then
  -- Anlık yayın bir kolaylıktır; hatası asıl işlemi asla bozmaz.
  raise debug 'broadcast_to_user: %', sqlerrm;
end
$$;

comment on function private.broadcast_to_user(uuid, text, jsonb) is
  'Kullanıcının özel kanalına (user:<uid>) küçük bir olay yayınlar. Olay adı: <varlık>.<olay>.';

-- Kullanıcı yalnızca kendi kanalını dinleyebilir; istemciden yayın kapalıdır.
create policy th_user_topic_select on realtime.messages
  for select to authenticated
  using (
    realtime.messages.extension = 'broadcast'
    and (select realtime.topic()) = 'user:' || (select auth.uid())::text
  );

-- ── Bildirimler ────────────────────────────────────────────────────────────
create type public.notification_category as enum (
  'messages', 'offers', 'listing_updates', 'price_drops', 'reminders', 'appointments', 'campaigns', 'system'
);
comment on type public.notification_category is
  'Bildirim konusu: messages (Mesaj), offers (Teklif), listing_updates (İlan durumu), price_drops (Fiyat düşüşü), reminders (Aşı ve görev hatırlatması), appointments (Randevu), campaigns (Bülten ve kampanya), system (Hesap ve güvenlik).';

create table public.notifications (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  category public.notification_category not null,
  type text not null check (char_length(type) <= 60),
  title text not null check (char_length(title) <= 160),
  body text check (body is null or char_length(body) <= 600),
  data jsonb not null default '{}'::jsonb,
  actor_id uuid references public.profiles (id) on delete set null,
  dedupe_key text check (dedupe_key is null or char_length(dedupe_key) <= 160),
  read_at timestamptz,
  created_at timestamptz not null default now()
);

comment on table public.notifications is 'Uygulama içi bildirimler. Yalnızca private.notify() yazar; 180 gün saklanır.';
comment on column public.notifications.data is 'En az {"route": "/…"}: tıklanınca gidilecek sayfa.';
comment on column public.notifications.dedupe_key is 'Aynı olay için ikinci bildirimi engelleyen anahtar.';

create index notifications_user_idx on public.notifications (user_id, id desc);
create index notifications_unread_idx on public.notifications (user_id) where read_at is null;
create unique index notifications_dedupe_idx on public.notifications (user_id, dedupe_key) where dedupe_key is not null;
create index notifications_created_idx on public.notifications (created_at);
create index notifications_actor_idx on public.notifications (actor_id) where actor_id is not null;
select private.lock_tables('public.notifications');

create or replace function private.notify(
  p_user_id uuid,
  p_category public.notification_category,
  p_type text,
  p_title text,
  p_body text default null,
  p_data jsonb default '{}'::jsonb,
  p_actor_id uuid default null,
  p_dedupe_key text default null
)
returns bigint
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_id bigint;
  v_wanted boolean;
begin
  select case p_category
      when 'messages' then pp.notify_messages
      when 'offers' then pp.notify_offers
      when 'listing_updates' then pp.notify_listing_updates
      when 'price_drops' then pp.notify_price_drops
      when 'reminders' then pp.notify_reminders
      when 'appointments' then pp.notify_appointments
      when 'campaigns' then pp.notify_campaigns
      else true end
  into v_wanted
  from public.profile_private pp
  join public.profiles p on p.id = pp.user_id and p.deleted_at is null
  where pp.user_id = p_user_id;
  if not coalesce(v_wanted, false) then
    return null;
  end if;

  insert into public.notifications (user_id, category, type, title, body, data, actor_id, dedupe_key)
  values (p_user_id, p_category, p_type, left(p_title, 160), left(p_body, 600),
          coalesce(p_data, '{}'::jsonb), p_actor_id, p_dedupe_key)
  on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing
  returning id into v_id;

  if v_id is not null then
    perform private.broadcast_to_user(p_user_id, 'notification.new',
      jsonb_build_object('id', v_id, 'category', p_category, 'type', p_type));
  end if;
  return v_id;
end
$$;

comment on function private.notify(uuid, public.notification_category, text, text, text, jsonb, uuid, text) is
  'Bildirim açar: kullanıcı o konuyu kapattıysa ya da aynı dedupe_key varsa null döner. Kayıttan sonra notification.new yayınlar.';

create or replace function public.list_notifications(p_before bigint default null, p_limit integer default 20)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_limit integer := least(greatest(coalesce(p_limit, 20), 1), 50);
  v_items jsonb;
  v_next bigint;
begin
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', n.id, 'category', n.category, 'type', n.type, 'title', n.title, 'body', n.body,
           'route', n.data ->> 'route', 'data', n.data, 'read_at', n.read_at, 'created_at', n.created_at)
           order by n.id desc), '[]'::jsonb),
         case when count(*) = v_limit then min(n.id) end
  into v_items, v_next
  from (
    select * from public.notifications x
    where x.user_id = v_uid and (p_before is null or x.id < p_before)
    order by x.id desc limit v_limit
  ) n;
  return jsonb_build_object('items', v_items, 'next_cursor', v_next);
end
$$;

create or replace function public.mark_notifications_read(p_ids bigint[] default null)
returns integer
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_count integer;
begin
  update public.notifications set read_at = now()
  where user_id = v_uid and read_at is null and (p_ids is null or id = any (p_ids));
  get diagnostics v_count = row_count;
  return v_count;
end
$$;

create or replace function public.unread_notification_count()
returns integer
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select count(*)::integer from (
    select 1 from public.notifications n
    where n.user_id = (select auth.uid()) and n.read_at is null limit 100
  ) t
$$;

comment on function public.list_notifications(bigint, integer) is 'Bildirimlerim (yeniden eskiye, imleçli): {items, next_cursor}.';
comment on function public.mark_notifications_read(bigint[]) is 'Verilen (null ise bütün) bildirimleri okundu yapar; değişen satır sayısını döndürür.';
comment on function public.unread_notification_count() is 'Okunmamış bildirim sayısı (en çok 100''e kadar sayar).';

-- ── Kullanıcı tercihleri (anahtar → küçük jsonb) ───────────────────────────
create table public.user_prefs (
  user_id uuid not null references public.profiles (id) on delete cascade,
  key text not null check (key ~ '^[a-z][a-z0-9_]{1,40}$'),
  value jsonb not null check (pg_column_size(value) <= 8192),
  updated_at timestamptz not null default now(),
  primary key (user_id, key)
);
comment on table public.user_prefs is
  'Cihazlar arası taşınan küçük arayüz tercihleri (ör. güvenli ticaret kontrol listesi). Kişisel veri konmaz.';
select private.lock_tables('public.user_prefs');

create or replace function public.get_my_prefs()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_object_agg(up.key, up.value), '{}'::jsonb)
  from public.user_prefs up where up.user_id = (select auth.uid())
$$;

create or replace function public.set_my_pref(p_key text, p_value jsonb)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  if p_value is null or jsonb_typeof(p_value) = 'null' then
    delete from public.user_prefs where user_id = v_uid and key = p_key;
    return;
  end if;
  if coalesce(p_key, '') !~ '^[a-z][a-z0-9_]{1,40}$' or pg_column_size(p_value) > 8192 then
    perform private.raise_error('invalid_payload', 'Tercih kaydedilemedi.');
  end if;
  if (select count(*) from public.user_prefs up where up.user_id = v_uid and up.key <> p_key) >= 50 then
    perform private.raise_error('invalid_payload', 'Çok fazla tercih kaydı var.');
  end if;
  insert into public.user_prefs (user_id, key, value) values (v_uid, p_key, p_value)
  on conflict (user_id, key) do update set value = excluded.value, updated_at = now();
end
$$;

comment on function public.get_my_prefs() is 'Kullanıcının tercihleri: {anahtar: değer}.';
comment on function public.set_my_pref(text, jsonb) is 'Tek bir tercihi yazar; değer null ise siler.';

-- ── Temizlik işi ───────────────────────────────────────────────────────────
create or replace function private.cleanup_platform()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limits integer;
  v_notifications integer;
begin
  delete from private.rate_limits where window_start < now() - interval '2 days';
  get diagnostics v_limits = row_count;
  delete from public.notifications where created_at < now() - interval '180 days';
  get diagnostics v_notifications = row_count;
  if to_regclass('cron.job_run_details') is not null then
    begin
      execute 'delete from cron.job_run_details where end_time < now() - interval ''7 days''';
    exception when insufficient_privilege then
      null;
    end;
  end if;
  return jsonb_build_object('rate_limits', v_limits, 'notifications', v_notifications);
end
$$;

-- ── Depolama kovaları ──────────────────────────────────────────────────────
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('listing-photos',    'listing-photos',    true,  10485760, array['image/jpeg', 'image/png', 'image/webp']),
  ('avatars',           'avatars',           true,   5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('org-media',         'org-media',         true,   5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('content-media',     'content-media',     true,  20971520, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf']),
  ('verification-docs', 'verification-docs', false, 10485760, array['image/jpeg', 'image/png', 'application/pdf']),
  ('chat-media',        'chat-media',        false, 10485760, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf']),
  ('herd-docs',         'herd-docs',         false, 10485760, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf']),
  ('support-files',     'support-files',     false, 10485760, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf']),
  ('escrow-docs',       'escrow-docs',       false, 10485760, array['image/jpeg', 'image/png', 'application/pdf'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Yol kuralı: <kullanıcı uuid>/<dosya>. Herkes yalnızca kendi klasörüne yazar;
-- content-media yalnızca personeldedir. Özel kovaları sahibi ve personel okur
-- (chat-media için sohbet üyelerine ek politika: 08_messaging).
create policy th_storage_insert_own on storage.objects
  for insert to authenticated
  with check (
    (bucket_id in ('listing-photos', 'avatars', 'org-media', 'verification-docs', 'chat-media',
                   'herd-docs', 'support-files', 'escrow-docs')
      and (storage.foldername(name))[1] = (select auth.uid())::text)
    or (bucket_id = 'content-media' and (select private.is_staff()))
  );

create policy th_storage_select_own on storage.objects
  for select to authenticated
  using (
    (storage.foldername(name))[1] = (select auth.uid())::text
    -- personel yalnızca incelemesi gereken kovaları okur; sohbet ve sürü dosyaları kapalıdır (KVKK)
    or (bucket_id in ('verification-docs', 'support-files', 'escrow-docs', 'content-media') and (select private.is_staff()))
  );

create policy th_storage_update_own on storage.objects
  for update to authenticated
  using (
    ((storage.foldername(name))[1] = (select auth.uid())::text and bucket_id <> 'content-media'
      -- inceleme bekleyen belge sonradan değiştirilemez
      and bucket_id not in ('verification-docs', 'escrow-docs'))
    or (bucket_id = 'content-media' and (select private.is_staff()))
  )
  with check (
    ((storage.foldername(name))[1] = (select auth.uid())::text and bucket_id <> 'content-media')
    or (bucket_id = 'content-media' and (select private.is_staff()))
  );

create policy th_storage_delete_own on storage.objects
  for delete to authenticated
  using (
    ((storage.foldername(name))[1] = (select auth.uid())::text
      and bucket_id not in ('content-media', 'verification-docs', 'escrow-docs'))
    or (bucket_id = 'content-media' and (select private.is_staff()))
  );

-- ── Yetkiler ve zamanlama ──────────────────────────────────────────────────
select private.expose_rpc(array[
  'public.list_notifications(bigint, integer)',
  'public.mark_notifications_read(bigint[])',
  'public.unread_notification_count()',
  'public.get_my_prefs()',
  'public.set_my_pref(text, jsonb)'
]);

-- 02–04 numaralı dosyaların tabloları: başvuru sözlükleri herkese açık okunur,
-- diğerleri yalnızca RPC ile.
select private.lock_tables(
  'public.profiles', 'public.profile_private', 'public.organizations', 'public.organization_members',
  'public.verification_requests', 'public.user_blocks',
  'public.listings', 'public.listing_animals', 'public.listing_machinery', 'public.listing_feed',
  'public.listing_jobs', 'public.listing_vet', 'public.listing_transport', 'public.listing_photos');
grant select on public.provinces, public.districts, public.breeds, public.machinery_brands
  to anon, authenticated, service_role;

select private.schedule_job('th_platform_partitions', '15 1 * * *', $$select private.run_job('maintain_partitions')$$);
select private.schedule_job('th_platform_cleanup', '30 1 * * *', $$select private.run_job('cleanup_platform')$$);
