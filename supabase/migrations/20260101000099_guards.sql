-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 99 — Kapanış: private işlevlerin kilitlenmesi ve güvenlik denetimi
--
--  PostgreSQL yeni işlevleri herkese (PUBLIC) çalıştırılabilir açar. Bu dosya bütün
--  modüllerden sonra çalışır, private şemasını topluca kapatır ve güvenlik
--  kurallarını denetler. Bir kural bozulmuşsa migration HATA verir ve kurulum durur.
--  Yeni bir modül eklendiğinde bu dosyanın içeriği yeniden çalıştırılmalıdır.
-- ════════════════════════════════════════════════════════════════════════════

do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as fn
    from pg_catalog.pg_proc p
    join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'private'
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', r.fn);
    execute format('grant execute on function %s to service_role', r.fn);
  end loop;
end
$$;

-- RLS politikalarının ve üretilmiş sütunların, işlemi yapan rolün yetkisiyle
-- çağırdığı yardımcılar (yan etkisizdir, veri sızdırmaz).
grant execute on function
  private.is_staff(), private.is_admin(),
  private.tr_normalize(text), private.search_normalize(text), private.slugify(text),
  private.jsonb_text_array(jsonb)
to anon, authenticated;

do $$
declare
  v text;
  r record;
begin
  -- Özel dosya politikaları (sohbet, uyuşmazlık …) bu işlevleri çağıranın yetkisiyle çalıştırır.
  for r in select p.oid::regprocedure as fn from pg_catalog.pg_proc p
           join pg_catalog.pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'private' and p.proname like 'can\_read\_%\_file'
  loop
    execute format('grant execute on function %s to authenticated', r.fn);
  end loop;

  -- 1) public şemasındaki her tabloda RLS açık olmalı
  select string_agg(c.relname, ', ') into v
  from pg_catalog.pg_class c join pg_catalog.pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind in ('r', 'p') and not c.relrowsecurity;
  if v is not null then
    raise exception 'GÜVENLİK: RLS kapalı tablo var: %', v;
  end if;

  -- 2) SECURITY DEFINER işlevlerde arama yolu sabit olmalı
  select string_agg(p.oid::regprocedure::text, ', ') into v
  from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private') and p.prosecdef
    and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%');
  if v is not null then
    raise exception 'GÜVENLİK: arama yolu sabitlenmemiş SECURITY DEFINER işlev: %', v;
  end if;

  -- 3) public işlevler PUBLIC'e açık kalmamalı (her RPC expose_rpc ile açılır)
  select string_agg(p.oid::regprocedure::text, ', ') into v
  from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public'
    and exists (select 1 from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
                where a.grantee = 0 and a.privilege_type = 'EXECUTE');
  if v is not null then
    raise exception 'GÜVENLİK: PUBLIC tarafından çalıştırılabilen RPC: %', v;
  end if;

  -- 4) Aynı adlı iki RPC olmamalı (PostgREST hangisini çağıracağını seçemez)
  select string_agg(t.proname, ', ') into v
  from (select p.proname from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'public' group by p.proname having count(*) > 1) t;
  if v is not null then
    raise exception 'GÜVENLİK: aynı adlı birden çok RPC: %', v;
  end if;

  -- 5) API rollerinin tablo yetkileri: yalnızca sözlükler (okuma) ve personelin
  --    düzenlediği içerik tabloları
  select string_agg(distinct format('%s → %s (%s)', g.grantee, g.table_name, g.privilege_type), ', ') into v
  from information_schema.role_table_grants g
  where g.table_schema = 'public' and g.grantee in ('anon', 'authenticated')
    and not (g.privilege_type = 'SELECT'
             and g.table_name in ('provinces', 'districts', 'breeds', 'machinery_brands'))
    and not (g.grantee = 'authenticated'
             and g.privilege_type in ('SELECT', 'INSERT', 'UPDATE', 'DELETE')
             and exists (select 1 from pg_catalog.pg_policies pp
                         where pp.schemaname = 'public' and pp.tablename = g.table_name
                           and pp.policyname = g.table_name || '_staff_all'));
  if v is not null then
    raise exception 'GÜVENLİK: API rollerinde beklenmeyen tablo yetkisi: %', v;
  end if;

  -- 6) private şemasındaki tablolar API rollerine tümüyle kapalı olmalı
  select string_agg(distinct format('%s → %s', g.grantee, g.table_name), ', ') into v
  from information_schema.role_table_grants g
  where g.table_schema = 'private' and g.grantee in ('anon', 'authenticated');
  if v is not null then
    raise exception 'GÜVENLİK: private tabloda API rolü yetkisi: %', v;
  end if;
end
$$;
