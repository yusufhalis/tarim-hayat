-- ════════════════════════════════════════════════════════════════════════════
--  Tohum · 13 — İzlenen ürünler (yalnızca ad ve birim; FİYAT YAZILMAZ)
-- ════════════════════════════════════════════════════════════════════════════
insert into public.market_products (id, slug, name, unit, listing_metric, sort_order) values
  (1, 'dana-karkas',    'Dana Karkas',    'TL/kg',    null,             1),
  (2, 'kuzu-karkas',    'Kuzu Karkas',    'TL/kg',    null,             2),
  (3, 'cig-sut',        'Çiğ Süt',        'TL/lt',    null,             3),
  (4, 'arpa',           'Arpa',           'TL/ton',   'barley_ton',     4),
  (5, 'misir',          'Mısır',          'TL/ton',   'corn_ton',       5),
  (6, 'yonca-balyasi',  'Yonca Balyası',  'TL/balya', 'alfalfa_bale',   6),
  (7, 'sut-yemi',       'Süt Yemi',       'TL/çuval', 'dairy_feed_bag', 7),
  (8, 'canli-buyukbas', 'Canlı Büyükbaş', 'TL/kg',    'live_cattle_kg', 8)
on conflict (id) do nothing;
