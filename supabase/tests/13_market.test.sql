-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 13 — Piyasa endeksi
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ekip uuid := test.make_staff('moderator');
  uye uuid;
  bugun date := private.today();
  v jsonb;
begin
  perform test.login_anon();
  v := public.market_overview();
  perform test.eq(jsonb_array_length(v -> 'products'), 8, '8 ürün');
  perform test.ok(v #>> '{products,0,price}' is null, 'veri yoksa fiyat uydurulmaz');
  perform test.eq(jsonb_array_length(v #> '{products,0,series}'), 12, '12 aylık seri');
  perform test.raises($q$select public.save_market_prices('{"source": "x", "prices": []}')$q$, '*', 'ziyaretçi yazamaz');

  perform test.login(ekip);
  perform public.save_market_prices(jsonb_build_object('source', 'Deneme bülteni', 'day', bugun - 35, 'prices', '[{"slug": "dana-karkas", "price": 500}]'::jsonb));
  v := public.save_market_prices(jsonb_build_object('source', 'Deneme bülteni', 'prices', '[{"slug": "dana-karkas", "price": 510}]'::jsonb,
    'regions', '[{"region": "ege", "beef": 521, "lamb": 556}]'::jsonb));
  perform test.eq((v #>> '{products,0,price}')::numeric, 510.00, 'güncel fiyat');
  perform test.eq((v #>> '{products,0,change_pct}')::numeric, 2.0, 'dört haftalık değişim');
  perform test.eq(v #>> '{products,0,source}', 'Deneme bülteni', 'kaynak gösterilir');
  perform test.eq(v #>> '{regions,0,region}', 'ege', 'bölge');
  perform test.raises($q$select public.save_market_prices('{"source": "x1", "prices": [{"slug": "yok", "price": 5}]}')$q$, 'invalid_product', 'bilinmeyen ürün');
  perform test.raises(format('select public.save_market_prices(%L)', jsonb_build_object('source', 'x1', 'day', bugun + 1)), 'invalid_day', 'ileri tarih');
  perform test.raises($q$select public.save_market_prices('{"source": "x1", "regions": [{"region": "Mars", "beef": 5}]}')$q$, 'invalid_region', 'bilinmeyen bölge');
  insert into public.market_bulletins (title, body) values ('Yonca talebi arttı', 'Kış stokları nedeniyle talep yüksek.');

  -- İlanlardan türetilen fiyat: en az 5 ilan ve 3 satıcı
  for i in 1..5 loop
    perform test.logout();
    uye := test.make_user('producer', 'Üye ' || i);
    perform test.make_listing(uye, jsonb_build_object('kind', 'feed', 'title', 'Satılık arpa ' || i, 'price', 9000 + i * 100, 'price_unit', 'per_ton',
      'details', '{"feed_type": "barley", "unit": "ton"}'::jsonb));
    if i = 4 then
      perform test.eq((private.record_listing_prices() ->> 'recorded')::int, 0, 'az ilan → fiyat yok');
    end if;
  end loop;
  perform test.eq((private.record_listing_prices() ->> 'recorded')::int, 1, 'arpa hesaplandı');
  perform test.login_anon();
  v := public.market_overview();
  perform test.eq((v #>> '{products,3,price}')::numeric, 9300.00, 'ortanca');
  perform test.eq(v #>> '{products,3,origin}', 'listings', 'kaynağı ilanlar');
  perform test.eq(jsonb_array_length(v -> 'bulletins'), 1, 'bülten');
  -- Personel girişi ilan ortalamasının üzerine yazılmaz
  perform test.login(ekip);
  perform public.save_market_prices('{"source": "Borsa bülteni", "prices": [{"slug": "arpa", "price": 9480}]}');
  perform test.logout();
  perform private.record_listing_prices();
  perform test.eq((select price from public.market_prices where product_id = 4 and day = bugun), 9480.00, 'personel öncelikli');
end $$;
rollback;

-- ── 104: ekip fiyatı 10 gün geçerli, değişim aynı kaynağın içinde, bölge fiyatı kaybolmaz ──
begin;
do $$
declare
  ekip uuid; bugun date; v jsonb;
  -- mısır: önceki blokta kullanılmayan ürün
  misir constant text := 'select x from jsonb_array_elements(public.market_overview() -> ''products'') x where x ->> ''slug'' = ''misir''';
begin
  perform test.logout();
  bugun := private.today();
  ekip := test.make_staff();
  insert into public.market_prices (product_id, day, price, origin, source) values
    (5, bugun - 45, 8000, 'staff', 'Borsa'), (5, bugun - 30, 4000, 'listings', 'İlanlar'), (5, bugun - 5, 8800, 'staff', 'Borsa'), (5, bugun, 5000, 'listings', 'İlanlar');
  execute misir into v;
  perform test.eq((v ->> 'price')::numeric, 8800.00, 'yeni ilan ortalaması ekip fiyatını gölgelemez');
  perform test.eq((v ->> 'change_pct')::numeric, 10.0, 'değişim yalnızca borsa fiyatları arasında');
  perform test.ok(v ->> 'series' not like '%4000%' and v ->> 'series' not like '%5000%', 'grafikte tek kaynak');
  update public.market_prices set day = bugun - 12 where product_id = 5 and day = bugun - 5;
  execute misir into v;
  perform test.eq((v ->> 'price')::numeric, 5000.00, '10 günden eski ekip fiyatının yerini ilanlar alır');
  perform test.eq((v ->> 'change_pct')::numeric, 25.0, 'değişim yalnızca ilanlar arasında');

  perform test.login(ekip);
  perform public.save_market_prices(jsonb_build_object('source', 'Bölge bülteni', 'day', bugun - 7, 'regions', '[{"region": "marmara", "beef": 500, "lamb": 550}]'::jsonb));
  perform public.save_market_prices('{"source": "Bölge bülteni", "regions": [{"region": "marmara", "beef": 510}]}');
  v := (select x from jsonb_array_elements(public.market_overview() -> 'regions') x where x ->> 'region' = 'marmara');
  perform test.eq((v ->> 'beef')::numeric || ' / ' || (v ->> 'lamb')::numeric, '510.00 / 550.00', 'yalnızca dana girilince kuzu fiyatı durur');
end $$;
rollback;
