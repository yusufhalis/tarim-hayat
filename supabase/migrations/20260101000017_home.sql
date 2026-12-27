-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 17 — Ana sayfa, pano, profil özetleri ve site haritası
--
--  Bu dosyada tablo yoktur; sayfaların tek çağrıda ihtiyaç duyduğu özetleri toplar.
-- ════════════════════════════════════════════════════════════════════════════

-- Vitrin: önce öne çıkarılanlar, sonra türler karışık olacak şekilde en yeniler
-- (fotoğraflı ilan önceliklidir).
create or replace function public.home_feed(p_limit integer default 8)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  with recent as (
    select l.id, l.is_featured, l.published_at, l.cover_path,
           row_number() over (partition by l.kind order by (l.cover_path is not null) desc, l.published_at desc) as rn
    from public.listings l
    where l.status = 'active' and l.deleted_at is null and l.published_at > now() - interval '90 days'
  )
  select jsonb_build_object('featured', coalesce(jsonb_agg(private.listing_card_json(x.id) order by x.ord), '[]'::jsonb))
  from (select r.id, row_number() over (order by r.is_featured desc, r.rn, r.published_at desc) as ord
        from recent r order by ord limit least(greatest(coalesce(p_limit, 8), 1), 24)) x
$$;

-- Pano: bugünkü teklifler, yaklaşan işler, süt ve son mesajlar.
create or replace function public.my_dashboard()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_today date := private.today();
begin
  return jsonb_build_object(
    'offers_today', (select count(*) from public.offers o where o.recipient_id = v_uid and o.status = 'pending'
                       and o.created_at >= v_today::timestamp at time zone 'Europe/Istanbul'),
    'pending_offers', (select count(*) from public.offers o where o.recipient_id = v_uid and o.status = 'pending'),
    'tasks_soon', (select count(*) from public.herd_tasks t where t.owner_id = v_uid and t.done_at is null and t.due_date <= v_today + 7),
    'vaccines_soon', (select count(*) from public.herd_tasks t where t.owner_id = v_uid and t.done_at is null
                        and t.type = 'vaccination' and t.due_date <= v_today + 7),
    'herd', public.herd_overview() - 'finance',
    'conversations', public.list_conversations(null, false, null, 3) -> 'items');
end
$$;

create or replace function public.my_profile_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_today date := private.today();
  v_views integer := private.owner_views(v_uid, null, v_today - 29, v_today);
begin
  return jsonb_build_object(
    'live_listings', (select p.listing_count from public.profiles p where p.id = v_uid),
    'views_30d', v_views,
    'views_delta_pct', private.delta_pct(v_views, private.owner_views(v_uid, null, v_today - 59, v_today - 30)),
    'pending_offers', (select count(*) from public.offers o where o.recipient_id = v_uid and o.status = 'pending'),
    'favorite_count', (select count(*) from public.favorites f where f.user_id = v_uid));
end
$$;

-- Bir üyenin yayındaki ilanları (satıcı sayfası).
create or replace function public.seller_listings(p_user_id uuid, p_page integer default 1, p_page_size integer default 24)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_size integer := least(greatest(coalesce(p_page_size, 24), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_total integer;
  v_items jsonb;
begin
  select count(*) into v_total from public.listings l
  where l.owner_id = p_user_id and l.status in ('active', 'reserved') and l.deleted_at is null;
  select coalesce(jsonb_agg(private.listing_card_json(x.id) order by x.published_at desc), '[]'::jsonb) into v_items
  from (select l.id, l.published_at from public.listings l
        where l.owner_id = p_user_id and l.status in ('active', 'reserved') and l.deleted_at is null
        order by l.published_at desc limit v_size offset (v_page - 1) * v_size) x;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false, 'page', v_page, 'page_size', v_size);
end
$$;

-- Site haritası (seo_gateway): ilan numarasına göre imleçli, en çok 5.000 kayıt.
create or replace function public.sitemap_listings(p_after bigint default 0, p_limit integer default 5000)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'items', coalesce(jsonb_agg(jsonb_build_object('slug', x.slug, 'updated_at', x.updated_at) order by x.public_no), '[]'::jsonb),
    'next_after', case when count(*) = least(greatest(coalesce(p_limit, 5000), 1), 5000) then max(x.public_no) end)
  from (select l.slug, l.updated_at, l.public_no from public.listings l
        where l.status = 'active' and l.deleted_at is null and l.public_no > coalesce(p_after, 0)
        order by l.public_no limit least(greatest(coalesce(p_limit, 5000), 1), 5000)) x
$$;

comment on function public.home_feed(integer) is 'Karşılama sayfası ve pano vitrini: {featured: [ilan kartları]}.';
comment on function public.my_dashboard() is 'Pano özeti: {offers_today, pending_offers, tasks_soon, vaccines_soon, herd (süt + işler), conversations (son 3)}.';
comment on function public.my_profile_stats() is 'Profil kutuları: yayındaki ilan, 30 günlük görüntülenme ve değişimi, bekleyen teklif, favori sayısı.';
comment on function public.sitemap_listings(bigint, integer) is 'Site haritası için yayındaki ilanların adresleri; next_after doluysa devamı vardır.';

select private.expose_rpc(array['public.home_feed(integer)', 'public.seller_listings(uuid, integer, integer)', 'public.sitemap_listings(bigint, integer)'], p_to_anon => true);
select private.expose_rpc(array['public.my_dashboard()', 'public.my_profile_stats()']);
