-- ════════════════════════════════════════════════════════════════════════════
--  Test 99 — Dışa açık yüzey: üye olmayanların çağırabildiği işlevler sabittir.
--  Listeye bilerek eklenmeyen bir işlev anon'a açılırsa bu test kırılır.
-- ════════════════════════════════════════════════════════════════════════════

begin;
do $$
declare
  izinli text[] := array[
    'app_config', 'create_ticket', 'feed_price_comparison', 'finance_content', 'get_course', 'get_invite',
    'get_listing', 'get_listings', 'get_public_profile', 'get_question', 'home_feed', 'list_courses',
    'list_faqs', 'list_questions', 'list_reviews', 'list_webinars', 'listing_facets', 'map_listings',
    'market_overview', 'nearest_place', 'rental_availability', 'rental_quote', 'search_listings',
    'seller_listings', 'similar_listings', 'sitemap_listings', 'track_listing_view', 'transport_estimate',
    'vet_slots'];
  acik text[];
  uye uuid;
  t record;
  -- "siz" dili: fiil ekleri + iyelik ekleri (sürünüzde, klasörünüze, hesabınız). "Biz" diliyle yazılan
  -- "Üzgünüz" ve arayüzün "Fiyat sorunuz" etiketi dışarıda kalır; yeni bir istisna buraya eklenir.
  siz constant text := '(malısınız|melisiniz|bilirsiniz|amazsınız|emezsiniz|ptınız|aştınız|unuz |nızda|niz '
    || '|ınız|iniz|(?<!Fiyat sor)unuz|(?<![üÜ]zg)ünüz)';
begin
  -- 1) anon'un çağırabildiği işlevler (eklentilerin kendi işlevleri ve tetikleyiciler hariç)
  select array_agg(p.proname::text order by p.proname) into acik
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prorettype <> 'trigger'::regtype
    and has_function_privilege('anon', p.oid, 'execute')
    and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e');
  perform test.eq((select string_agg(x, ', ') from unnest(acik) x where x <> all (izinli)), null,
                  'anon için beklenmeyen açık işlev yok');
  perform test.eq((select string_agg(x, ', ') from unnest(izinli) x where x <> all (acik)), null,
                  'anon için beklenen işlevlerin hepsi açık');

  -- private işlevlerden yalnızca RLS politikalarının ve sütunların kullandıkları açıktır
  perform test.eq((
    select string_agg(p.proname, ', ' order by p.proname) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'private' and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'))
      and p.proname <> all (array['is_staff', 'is_admin', 'tr_normalize', 'search_normalize', 'slugify', 'jsonb_text_array',
                                  'can_read_chat_file', 'can_read_dispute_file', 'can_delete_dispute_file', 'can_upload', 'listing_photo_in_use',
                                  'document_in_use'])), null,
    'private şemasında beklenmeyen açık işlev yok');

  -- Eklentilere ait olmayan her plpgsql işlevinin arama yolu sabittir
  perform test.eq((
    select string_agg(p.oid::regprocedure::text, ', ' order by p.oid::regprocedure::text)
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace join pg_language l on l.oid = p.prolang
    where n.nspname in ('public', 'private') and l.lanname = 'plpgsql'
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')), null,
    'arama yolu sabit olmayan plpgsql işlevi yok');

  -- İletiler arayüz gibi "sen" diliyle konuşur
  perform test.eq((select count(*)::int from unnest(array['sürünüzde kayıtlı', 'kendi klasörünüze', 'hesabınız', 'İşleminiz', 'telefonunuzu',
                                                         'yapmalısınız', 'başvurunuz var']) x where x ~ siz), 7, '"siz" ekleri yakalanır');
  perform test.eq((select string_agg(x, ', ') from unnest(array['Yalnızca kendi klasörüne', 'organization_id', 'Denizli', 'günlük sınırını',
                                                               'Üzgünüz, olmadı', '"Fiyat sorunuz" yazar']) x where x ~ siz), null, 'olağan sözcükler takılmaz');
  perform test.eq((
    select string_agg(distinct p.proname, ', ') from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private') and p.prosrc ~ siz), null,
    '"siz" dilinde ileti yok');

  -- 2) Ödeme bildirimi yalnızca sunucu anahtarıyla işlenir
  perform test.ok(not has_function_privilege('authenticated', p.oid, 'execute'), 'ödeme bildirimi üyelere kapalı')
  from pg_proc p where p.proname = 'escrow_payment_received';

  -- 3) Üye, sözlükler ve personel içerik tabloları dışında hiçbir tabloyu okuyamaz;
  --    içerik tabloları da personel olmayana boş görünür.
  uye := test.make_user('producer', 'Meraklı Üye');
  perform test.make_listing(uye, '{}'::jsonb);
  for t in select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
           where n.nspname = 'public' and c.relkind = 'r'
             and c.relname not in ('provinces', 'districts', 'breeds', 'machinery_brands')
  loop
    if has_table_privilege('authenticated', format('public.%I', t.relname), 'select') then
      perform test.login(uye);
      perform test.row_count(format('select 1 from public.%I', t.relname), 0, t.relname || ' personel olmayana boş görünür');
      perform test.logout();
    end if;
    perform test.ok(not has_table_privilege('anon', format('public.%I', t.relname), 'select, insert, update, delete'),
                    t.relname || ' anon''a kapalı');
  end loop;
end
$$;
rollback;
