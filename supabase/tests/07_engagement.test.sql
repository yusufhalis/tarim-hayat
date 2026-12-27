-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 07 — Favoriler, fiyat düşüşü, kayıtlı arama, değerlendirme, şikâyet
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  veli uuid := test.make_user('buyer', 'Veli Can');
  ekip uuid := test.make_staff();
  ilan uuid; diger uuid; k uuid; v jsonb; r uuid; i int;
begin
  ilan := test.make_listing(ali);
  diger := test.make_listing(ali, '{"title": "Holstein sağmal inek", "details": {"species": "cattle", "breed": "Holstein"}}');

  -- Favoriler
  perform test.login(veli);
  perform test.eq(public.set_favorite(ilan), true, 'favoriye ekle');
  perform test.eq(public.set_favorite(ilan), true, 'tekrar eklemek sorun değil');
  perform test.eq(public.my_favorite_ids(), array[ilan], 'favori kimlikleri');
  perform test.eq(cardinality(public.merge_favorites(array[ilan, diger, gen_random_uuid()])), 2, 'ziyaretçi favorileri birleşir');
  perform test.eq((public.my_favorites() ->> 'total')::int, 2, 'favorilerim');
  perform test.eq((public.get_listing(ilan::text) ->> 'favorite_count')::int, 1, 'favori sayacı');
  perform test.eq(public.set_favorite(diger, false), false, 'favoriden çıkar');
  perform test.raises(format('select public.set_favorite(%L)', gen_random_uuid()), 'not_found', 'olmayan ilan');

  -- Fiyat düşüşü
  perform test.login(ali);
  perform public.update_listing(ilan, '{"price": 90000}');
  perform public.update_listing(ilan, '{"price": 80000}');
  perform test.logout();
  update private.app_settings set value = '100' where key = 'auto_approve_max_risk';
  perform test.eq((private.notify_price_drops() ->> 'sent')::int, 1, 'yalnızca düşüş bildirilir');
  perform test.login(veli);
  v := public.list_notifications();
  perform test.eq(v #>> '{items,0,body}', 'Satılık Simental Düve: 85.000 TL → 80.000 TL', 'eski fiyat, favoriye eklerken görülenden yüksek gösterilmez');

  -- Kayıtlı arama
  v := public.save_search('{"name": "Erzurum Simental", "params": {"kind": "animal", "breeds": ["Simental"], "page": 3}, "route": "/ilanlar/hayvan?q=simental"}');
  perform test.ok(not (v -> 'params') ? 'page', 'sayfa bilgisi saklanmaz');
  perform test.raises($q$select public.save_search('{"name": "x arama", "params": {"kind": "yok"}}')$q$, 'invalid_kind', 'geçersiz ölçüt');
  perform test.eq(jsonb_array_length(public.my_saved_searches()), 1, 'kayıtlı aramalarım');
  perform test.logout();
  update public.saved_searches set last_checked_at = now() - interval '1 hour';
  update public.listings set published_at = now() - interval '2 hours' where id = diger;
  perform test.eq((private.notify_saved_searches() ->> 'sent')::int, 1, 'yeni ilan bildirimi');
  perform test.eq((private.notify_saved_searches() ->> 'checked')::int, 0, 'hemen tekrar bakmaz');
  perform test.login(veli);
  perform public.delete_saved_search((v ->> 'id')::uuid);
  perform test.eq(jsonb_array_length(public.my_saved_searches()), 0, 'silindi');

  -- Değerlendirme: iletişim şart
  perform test.raises(format($q$select public.submit_review('{"user_id": "%s", "rating": 5}')$q$, ali), 'review_not_allowed', 'iletişim yoksa yazılamaz');
  v := public.send_message(jsonb_build_object('listing_id', ilan, 'body', 'Merhaba'));
  k := (v ->> 'conversation_id')::uuid;
  perform test.raises(format($q$select public.submit_review('{"user_id": "%s", "rating": 5}')$q$, ali), 'review_not_allowed', 'yanıt gelmeden yazılamaz');
  perform test.login(ali);
  perform public.send_message(jsonb_build_object('conversation_id', k, 'body', 'Buyurun'));
  perform test.login(veli);
  v := public.submit_review(jsonb_build_object('user_id', ali, 'listing_id', ilan, 'rating', 5, 'comment', 'Çok ilgiliydi'));
  r := (v ->> 'id')::uuid;
  v := public.submit_review(jsonb_build_object('user_id', ali, 'listing_id', ilan, 'rating', 4, 'comment', 'İlgiliydi'));
  perform test.eq(v ->> 'id', r::text, 'ikinci gönderim günceller');
  perform test.raises(format($q$select public.submit_review('{"user_id": "%s", "rating": 6}')$q$, ali), 'invalid_rating', 'puan aralığı');
  perform test.login_anon();
  v := public.list_reviews(ali);
  perform test.eq((v ->> 'total')::int, 1, 'yorum listesi');
  perform test.eq((v #>> '{distribution,4}')::int, 1, 'dağılım');
  perform test.eq((public.get_public_profile(ali) ->> 'rating_avg')::numeric, 4.00, 'ortalama');
  perform test.login(ali);
  v := public.reply_review(r, 'Teşekkürler');
  perform test.eq(v ->> 'reply', 'Teşekkürler', 'yanıt');

  -- Şikâyet
  perform test.raises(format($q$select public.submit_report('{"target_type": "listing", "target_id": "%s", "reason": "fraud"}')$q$, ilan), 'not_found', 'kendi ilanını bildiremez');
  for i in 1..5 loop
    perform test.logout();
    perform test.login(test.make_user('buyer', 'Şikâyetçi Üye'));
    perform public.submit_report(jsonb_build_object('target_type', 'listing', 'target_id', diger, 'reason', 'fraud'));
  end loop;
  perform test.raises($q$select public.list_reports()$q$, 'forbidden', 'kuyruk personelin');
  perform test.logout();
  perform test.eq((select status::text from public.listings where id = diger), 'pending', '5 şikâyette incelemeye alınır');
  perform test.login(ekip);
  v := public.list_reports();
  perform test.eq((v ->> 'total')::int, 5, 'kuyruk');
  perform test.eq((v #>> '{items,0,open_count}')::int, 5, 'aynı ilana açık şikâyet');
  perform public.resolve_report((v #>> '{items,0,id}')::uuid, 'remove', 'Sahte ilan');
  perform test.eq((public.list_reports() ->> 'total')::int, 0, 'hepsi birlikte kapanır');
  perform test.logout();
  perform test.eq((select status::text from public.listings where id = diger), 'rejected', 'ilan kaldırıldı');
end $$;
rollback;

-- ── 105: fiyat düşüşü kuralları ──
begin;
do $$
declare
  sude uuid; tan uuid; a uuid; b uuid;
begin
  perform test.logout();
  sude := test.make_user('producer', 'Sude Ok');
  tan := test.make_user('buyer', 'Tan Ok');
  a := test.make_listing(sude, '{"title": "Favori düve"}');
  b := test.make_listing(sude, '{"title": "İkinci favori düve"}');
  perform test.login(tan);
  perform public.set_favorite(a);
  perform public.set_favorite(b);

  -- Birim değişikliği düşüş değildir; favoriye eklerken görülenden pahalıysa haber gitmez
  perform test.login(sude);
  perform public.update_listing(a, '{"price": 350, "price_unit": "per_kg"}');
  perform public.update_listing(a, '{"price": 85000, "price_unit": "per_head"}');
  perform public.update_listing(b, '{"price": 99000}');
  perform public.update_listing(b, '{"price": 88000}');
  perform test.logout();
  perform test.eq((private.notify_price_drops() ->> 'sent')::int, 0, 'birim değişikliği ve sahte indirim bildirilmez');

  -- Gerçek düşüşte tek bildirim; aynı gün ikinci düşüş yeniden bildirilmez, yazılan fiyat ilanın o anki fiyatıdır
  perform test.login(sude);
  perform public.update_listing(b, '{"price": 84000}');
  perform public.update_listing(b, '{"price": 82000}');
  perform test.logout();
  perform test.eq((private.notify_price_drops() ->> 'sent')::int, 1, 'iki düşüş, tek bildirim');
  perform test.login(sude);
  perform public.update_listing(b, '{"price": 80000}');
  perform test.logout();
  perform test.eq((private.notify_price_drops() ->> 'sent')::int, 0, 'günde bir bildirim');
  perform test.login(tan);
  perform test.eq((select string_agg(x ->> 'body', '|') from jsonb_array_elements(public.list_notifications() -> 'items') x where x ->> 'type' = 'listing.price_drop'),
                  'İkinci favori düve: 85.000 TL → 82.000 TL', 'eski fiyat favoriye eklerken görülen, yeni fiyat şu anki');
end $$;
rollback;
