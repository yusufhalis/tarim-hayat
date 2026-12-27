-- ════════════════════════════════════════════════════════════════════════════
--  YALNIZCA YEREL TEST İÇİN — SQL test yardımcıları (test şeması)
--
--  Kullanım:
--    begin;
--    do $$
--    declare ali uuid := test.make_user('producer', 'Ali Kaya');
--    begin
--      perform test.login(ali);
--      perform test.eq((public.my_account() -> 'profile' ->> 'display_name'), 'Ali K.', 'ad');
--      perform test.raises($q$select public.admin_overview()$q$, 'forbidden', 'üye giremez');
--      perform test.logout();
--    end $$;
--    rollback;
--
--  Başarısız sınama `raise exception` verir ve betiği durdurur; başarı sessizdir.
-- ════════════════════════════════════════════════════════════════════════════

create schema if not exists test;
grant usage on schema test to anon, authenticated, service_role;

create or replace function test.make_user(
  p_role text default 'producer',
  p_full_name text default null,
  p_email text default null,
  p_phone text default null,
  p_meta jsonb default '{}'::jsonb
)
returns uuid
language plpgsql
as $$
declare
  v_id uuid := gen_random_uuid();
begin
  insert into auth.users (id, email, phone, email_confirmed_at, phone_confirmed_at, raw_user_meta_data)
  values (
    v_id,
    coalesce(p_email, 'u' || left(replace(v_id::text, '-', ''), 12) || '@ornek.test'),
    p_phone,
    now(),
    case when p_phone is not null then now() end,
    jsonb_build_object('role', p_role, 'full_name', coalesce(p_full_name, 'Deneme Üye'), 'kvkk_consent', true,
                       'province_id', '25') || p_meta);
  return v_id;
end
$$;

create or replace function test.make_staff(p_role text default 'moderator')
returns uuid
language plpgsql
as $$
declare
  v_id uuid := test.make_user('producer', 'Ekip Üyesi');
begin
  insert into private.staff (user_id, role) values (v_id, p_role);
  return v_id;
end
$$;

create or replace function test.login(p_user_id uuid)
returns void
language plpgsql
as $$
begin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', p_user_id, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end
$$;

create or replace function test.login_anon()
returns void
language plpgsql
as $$
begin
  perform set_config('request.jwt.claims', '{"role": "anon"}', true);
  perform set_config('role', 'anon', true);
end
$$;

create or replace function test.logout()
returns void
language plpgsql
as $$
begin
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claims', '', true);
end
$$;

create or replace function test.ok(p_condition boolean, p_label text)
returns void
language plpgsql
as $$
begin
  if p_condition is not true then
    raise exception 'TEST BAŞARISIZ: %', p_label;
  end if;
end
$$;

create or replace function test.eq(p_actual anyelement, p_expected anyelement, p_label text)
returns void
language plpgsql
as $$
begin
  if p_actual is distinct from p_expected then
    raise exception 'TEST BAŞARISIZ: % (beklenen: %, gelen: %)', p_label, p_expected, p_actual;
  end if;
end
$$;

-- p_sql çalışınca MESSAGE = p_code hatası beklenir ('*' = herhangi bir hata).
create or replace function test.raises(p_sql text, p_code text, p_label text)
returns void
language plpgsql
as $$
declare
  v_message text;
  v_detail text;
begin
  begin
    execute p_sql;
  exception when others then
    get stacked diagnostics v_message = message_text, v_detail = pg_exception_detail;
    if p_code = '*' or v_message = p_code or v_message like p_code then
      return;
    end if;
    raise exception 'TEST BAŞARISIZ: % (beklenen hata: %, gelen: % — %)', p_label, p_code, v_message, v_detail;
  end;
  raise exception 'TEST BAŞARISIZ: % (beklenen hata oluşmadı: %)', p_label, p_code;
end
$$;

create or replace function test.no_raise(p_sql text, p_label text)
returns void
language plpgsql
as $$
begin
  execute p_sql;
exception when others then
  raise exception 'TEST BAŞARISIZ: % (beklenmeyen hata: %)', p_label, sqlerrm;
end
$$;

create or replace function test.row_count(p_sql text, p_expected bigint, p_label text)
returns void
language plpgsql
as $$
declare
  v_count bigint;
begin
  execute format('select count(*) from (%s) t', p_sql) into v_count;
  if v_count is distinct from p_expected then
    raise exception 'TEST BAŞARISIZ: % (beklenen satır: %, gelen: %)', p_label, p_expected, v_count;
  end if;
end
$$;

-- Gerçek RPC ile yayında bir ilan açar ve kimliğini döndürür (oturumu kapatır).
-- Varsayılan: Erzurum / Oltu'da 85.000 TL'lik Simental düve; p ile alanlar değişir.
create or replace function test.make_listing(p_owner uuid, p jsonb default '{}'::jsonb)
returns uuid
language plpgsql
as $$
declare
  v jsonb;
begin
  perform test.logout();
  update private.app_settings set value = '100' where key = 'auto_approve_max_risk';
  update private.app_settings set value = '1000' where key like 'listing_daily_limit%';
  perform test.login(p_owner);
  v := public.create_listing(jsonb_build_object(
    'kind', 'animal', 'title', 'Satılık Simental Düve', 'description', 'Aşıları tam, küpeli, sakin düve.',
    'price', 85000, 'price_unit', 'per_head', 'province_id', 25, 'district_id', 1550,
    'details', '{"species": "cattle", "breed": "Simental", "gender": "female", "age_months": 24, "weight_kg": 450, "purposes": ["breeding"], "vaccinated": true}'::jsonb) || p);
  perform test.logout();
  update private.app_settings set value = '20' where key = 'auto_approve_max_risk';
  if v ->> 'status' <> 'active' and not coalesce((p ->> 'as_draft')::boolean, false) then
    raise exception 'test.make_listing: ilan yayına girmedi (%)', v ->> 'status';
  end if;
  return (v ->> 'id')::uuid;
end
$$;

grant execute on all functions in schema test to anon, authenticated, service_role;
