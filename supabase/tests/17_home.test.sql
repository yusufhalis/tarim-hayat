-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 17 — Ana sayfa, pano, site haritası
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  veli uuid := test.make_user('producer', 'Veli Can');
  bugun date := private.today();
  a uuid; b uuid; c uuid; v jsonb;
begin
  perform test.login_anon();
  perform test.eq(jsonb_array_length(public.home_feed() -> 'featured'), 0, 'ilan yokken boş');
  a := test.make_listing(ali);
  b := test.make_listing(ali, '{"title": "İkinci düve ilanı"}');
  c := test.make_listing(ali, '{"kind": "machinery", "title": "Satılık traktör", "price": 900000, "price_unit": "total", "details": {"category": "tractor"}}');
  update public.listings set is_featured = true where id = a;
  perform test.login_anon();
  v := public.home_feed(3) -> 'featured';
  perform test.eq((v #>> '{0,id}')::uuid, a, 'öne çıkan başta');
  perform test.eq(jsonb_array_length(v), 3, 'sınır');
  perform test.eq((public.seller_listings(ali) ->> 'total')::int, 3, 'satıcının ilanları');
  v := public.sitemap_listings(0, 2);
  perform test.eq(jsonb_array_length(v -> 'items'), 2, 'site haritası sayfası');
  perform test.eq(jsonb_array_length(public.sitemap_listings((v ->> 'next_after')::bigint, 2) -> 'items'), 1, 'devamı');

  perform test.login(veli);
  perform public.make_offer(jsonb_build_object('listing_id', a, 'amount', 80000));
  perform public.set_favorite(b, true);
  perform test.eq((public.my_profile_stats() ->> 'favorite_count')::int, 1, 'favori');
  perform test.login(ali);
  perform public.save_herd_task(jsonb_build_object('type', 'vaccination', 'title', 'Şap aşısı', 'due_date', bugun + 3));
  v := public.my_dashboard();
  perform test.eq((v ->> 'offers_today')::int, 1, 'bugünkü teklif');
  perform test.eq((v ->> 'vaccines_soon')::int, 1, 'yaklaşan aşı');
  perform test.eq(jsonb_array_length(v -> 'conversations'), 1, 'son mesajlar');
  v := public.my_profile_stats();
  perform test.eq((v ->> 'live_listings')::int, 3, 'yayındaki ilan');
  perform test.eq((v ->> 'pending_offers')::int, 1, 'bekleyen teklif');

  -- Vitrin: aynı türde fotoğraflı ilan önce gelir, 90 günden eski ilan vitrine girmez
  perform test.logout();
  update public.listings set is_featured = false where id = a;
  update public.listings set cover_path = ali || '/b.jpg', published_at = now() - interval '2 days' where id = b;
  perform test.login_anon();
  v := public.home_feed(2) -> 'featured';
  perform test.ok(v @> jsonb_build_array(jsonb_build_object('id', b), jsonb_build_object('id', c)), 'her türden bir ilan, fotoğraflı olan önce');
  perform test.logout();
  update public.listings set published_at = now() - interval '91 days' where id = b;
  perform test.login_anon();
  v := public.home_feed() -> 'featured';
  perform test.eq(jsonb_array_length(v), 2, 'eski ilan vitrinde değil');
end $$;
rollback;
