-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 10 — Kiralama, toplu sipariş, iş başvurusu, nakliye, veteriner
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya', null, '905321110001');
  veli uuid := test.make_user('producer', 'Veli Can');
  usta uuid := test.make_user('machinery_dealer', 'Usta Makine');
  ayse uuid := test.make_user('veterinarian', 'Ayşe Demir', null, '905321110002');
  mert uuid := test.make_user('veterinarian', 'Mert Ak', null, '905321110003');
  bugun date := private.today();
  sali date := private.today() + ((9 - extract(isodow from private.today()))::int % 7) + 7; -- önümüzdeki haftadan bir salı
  mak uuid; yem uuid; is_ilani uuid; nak uuid; vet1 uuid; vet2 uuid; v jsonb; t1 uuid; t2 uuid; e uuid;
begin
  mak := test.make_listing(usta, '{"kind": "rental", "title": "Kiralık Traktör 105 HP", "price": 5000, "price_unit": "per_day", "details": {"category": "tractor", "brand": "New Holland", "rental_period": "daily", "with_operator": true, "min_days": 2, "deposit_amount": 10000}}');
  yem := test.make_listing(usta, '{"kind": "feed", "title": "Süt Yemi 21 Protein", "price": 650, "price_unit": "per_bag", "details": {"feed_type": "dairy_feed", "unit": "bag", "package_weight_kg": 50, "min_order_quantity": 20, "stock_quantity": 400}}');
  is_ilani := test.make_listing(veli, '{"kind": "job", "title": "Çoban aranıyor", "price": 32000, "price_unit": "per_month", "details": {"side": "employer", "insurance": true}}');
  nak := test.make_listing(usta, '{"kind": "transport", "title": "Canlı hayvan nakliyesi", "price": 40, "price_unit": "per_km", "details": {"transport_type": "livestock", "vehicle_type": "truck"}}');
  vet1 := test.make_listing(ayse, '{"kind": "vet", "title": "Veteriner Hekim Ayşe Demir", "price": 1500, "price_unit": "per_visit", "details": {"provider_type": "vet", "services": ["examination"], "emergency_247": true, "service_radius_km": 60}}');
  vet2 := test.make_listing(mert, '{"kind": "vet", "title": "Veteriner Hekim Mert Ak", "price": 1200, "price_unit": "per_visit", "province_id": 42, "district_id": null, "details": {"provider_type": "vet", "services": ["examination"], "emergency_247": true, "service_radius_km": 80}}');

  -- Kiralama: hesap, talep, çakışma, takvim
  perform test.login_anon();
  v := public.rental_quote(mak, bugun + 3, bugun + 5);
  perform test.eq((v ->> 'total')::numeric, 15000.00, '3 gün × 5.000');
  perform test.ok((v ->> 'available')::boolean, 'boş');
  perform test.login(ali);
  perform test.raises(format('select public.request_rental(%L)', jsonb_build_object('listing_id', mak, 'start_date', bugun + 3, 'end_date', bugun + 3)), 'min_days', 'en az 2 gün');
  v := public.request_rental(jsonb_build_object('listing_id', mak, 'start_date', bugun + 3, 'end_date', bugun + 5, 'client_id', gen_random_uuid()));
  t1 := (v ->> 'id')::uuid;
  perform test.eq((v ->> 'amount')::numeric, 15000.00, 'tutar sunucuda');
  perform test.eq((v #>> '{details,deposit_amount}')::numeric, 10000.00, 'depozito');
  perform test.login(veli);
  t2 := (public.request_rental(jsonb_build_object('listing_id', mak, 'start_date', bugun + 5, 'end_date', bugun + 6)) ->> 'id')::uuid;
  perform test.login(usta);
  perform public.respond_offer(t1, true);
  perform test.raises(format('select public.respond_offer(%L, true)', t2), 'dates_taken', 'çakışan kira kabul edilemez');
  perform public.set_rental_blocked(mak, bugun + 10, bugun + 20, true);
  v := public.set_rental_blocked(mak, bugun + 13, bugun + 14, false);
  perform test.eq(jsonb_array_length(v), 3, 'aradan gün açılınca blok bölünür');
  perform test.raises(format('select public.set_rental_blocked(%L, %L, %L, true)', mak, bugun + 4, bugun + 8), 'dates_taken', 'kabul edilmiş kira kapatılamaz');
  perform test.login_anon();
  perform test.eq(jsonb_array_length(public.rental_availability(mak) -> 'busy'), 3, 'takvim');
  perform test.eq((public.rental_quote(mak, bugun + 5, bugun + 6) ->> 'available')::boolean, false, 'dolu gün');
  perform test.login(ali);
  perform public.close_offer(t1, false);
  perform test.eq((public.rental_quote(mak, bugun + 3, bugun + 5) ->> 'available')::boolean, true, 'iptalde takvim açılır');

  -- Toplu sipariş
  perform test.raises(format('select public.request_bulk_order(%L)', jsonb_build_object('listing_id', yem, 'quantity', 0.5)), 'min_order', 'en az sipariş');
  perform test.raises(format('select public.request_bulk_order(%L)', jsonb_build_object('listing_id', yem, 'quantity', 30)), 'out_of_stock', 'stok');
  v := public.request_bulk_order(jsonb_build_object('listing_id', yem, 'quantity', 5));
  perform test.eq((v ->> 'amount')::numeric, 65000.00, '5 ton = 100 çuval × 650');
  perform test.eq(v ->> 'summary', 'Toplu sipariş: 5 ton', 'özet');

  -- İş başvurusu
  v := public.apply_to_job(jsonb_build_object('listing_id', is_ilani, 'experience_years', 8, 'note', '8 yıldır çobanım'));
  perform test.eq(v ->> 'summary', 'İş başvurusu', 'başvuru');
  perform test.raises(format('select public.apply_to_job(%L)', jsonb_build_object('listing_id', is_ilani)), 'already_exists', 'ikinci başvuru');

  -- Nakliye
  v := public.transport_estimate(25, 42);
  perform test.ok((v ->> 'distance_km')::int between 850 and 1250, 'Erzurum–Konya yaklaşık yol');
  perform test.ok(v ->> 'price_min' is null, 'yeterli ilan yokken ücret uydurulmaz');
  perform test.logout();
  update private.app_settings set value = '1' where key = 'transport_min_samples';
  perform test.login(ali);
  v := public.transport_estimate(25, 42);
  perform test.eq((v ->> 'price_min')::numeric, round((v ->> 'distance_km')::numeric * 40 / 100) * 100, 'ücret ilanlardan');
  v := public.request_transport(jsonb_build_object('listing_id', nak, 'from_province_id', 25, 'to_province_id', 42, 'start_date', bugun + 2, 'quantity', 18, 'quantity_unit', 'baş'));
  perform test.ok(v ->> 'summary' like 'Taşıma talebi • Erzurum → Konya%', 'taşıma özeti: ' || (v ->> 'summary'));

  -- Randevu saatleri
  perform test.login_anon();
  v := public.vet_slots(vet1, sali);
  perform test.eq(jsonb_array_length(v -> 'slots'), 5, 'varsayılan 5 saat');
  perform test.ok((public.vet_slots(vet1) #>> '{slots,0,time}') is not null, 'ilk boş gün bulunur');
  perform test.login(ayse);
  v := public.save_vet_hours('[{"weekday": 2, "slots": ["10:00", "09:00"]}]');
  perform test.eq(v #>> '{1,slots,0}', '09:00', 'saatler sıralı');
  perform test.raises($q$select public.save_vet_hours('[{"weekday": 2, "slots": ["yarın"]}]')$q$, 'invalid_hours', 'bozuk saat');
  perform test.login(ali);
  v := public.vet_slots(vet1, sali);
  perform test.eq(jsonb_array_length(v -> 'slots'), 2, 'hekimin kendi saatleri');
  perform test.raises(format('select public.request_appointment(%L)', jsonb_build_object('listing_id', vet1, 'scheduled_at', (sali + time '11:11') at time zone 'Europe/Istanbul')), 'invalid_slot', 'listede olmayan saat');
  t1 := (public.request_appointment(jsonb_build_object('listing_id', vet1, 'scheduled_at', v #>> '{slots,0,scheduled_at}', 'service', 'examination', 'animal_count', 3)) ->> 'id')::uuid;
  perform test.login(veli);
  t2 := (public.request_appointment(jsonb_build_object('listing_id', vet1, 'scheduled_at', v #>> '{slots,0,scheduled_at}')) ->> 'id')::uuid;
  perform test.login(ayse);
  perform test.eq((public.my_offers('received', 'pending', 'appointment') ->> 'total')::int, 2, 'hekimin talepleri');
  perform public.respond_offer(t1, true);
  perform test.raises(format('select public.respond_offer(%L, true)', t2), 'slot_taken', 'aynı saate ikinci randevu');
  perform test.login_anon();
  perform test.eq((public.vet_slots(vet1, sali) #>> '{slots,0,available}')::boolean, false, 'saat doldu');

  -- Hatırlatma (randevuyu yarına çekerek)
  perform test.logout();
  alter table public.offers disable trigger offers_guard_status;
  update public.offers set scheduled_at = now() + interval '20 hours' where id = t1;
  alter table public.offers enable trigger offers_guard_status;
  perform test.eq((private.service_housekeeping() ->> 'reminders')::int, 2, 'iki tarafa hatırlatma');
  perform test.eq((private.service_housekeeping() ->> 'reminders')::int, 0, 'tekrarlanmaz');

  -- Acil çağrı: yalnızca menzildeki, diploması onaylı hekime gider; ilk kabul eden alır
  update public.profiles set vet_verified = true where id in (ayse, mert);
  perform test.login(ali);
  v := public.call_emergency_vet('{"description": "Güç doğum, inek yerde", "province_id": 25, "district_id": 1550}');
  e := (v ->> 'id')::uuid;
  perform test.eq((v ->> 'called_count')::int, 1, 'yalnızca Erzurum''daki hekim');
  perform test.eq(v ->> 'phone', '+905321110001', 'hesaptaki telefon');
  perform test.raises($q$select public.call_emergency_vet('{"description": "ikinci çağrı"}')$q$, 'already_exists', 'tek açık çağrı');
  perform test.login(mert);
  perform test.raises(format('select public.accept_emergency(%L)', e), 'not_found', 'çağrılmayan hekim göremez');
  perform test.login(ayse);
  perform test.eq(jsonb_array_length(public.my_emergencies() -> 'incoming'), 1, 'gelen çağrı');
  v := public.accept_emergency(e);
  perform test.eq(v ->> 'phone', '+905321110001', 'hekim telefonu görür');
  perform test.ok(v ->> 'conversation_id' is not null, 'sohbet açıldı');
  perform test.login(ali);
  perform test.eq(public.my_emergencies() #>> '{mine,0,vet,display_name}', 'Ayşe D.', 'kabul eden hekim');
  perform test.eq(public.close_emergency(e) ->> 'status', 'closed', 'kapandı');
  v := public.call_emergency_vet('{"description": "Zehirlenme şüphesi", "province_id": 35}');
  perform test.eq((v ->> 'called_count')::int, 0, 'menzilde hekim yok');
  perform test.eq(jsonb_array_length(v -> 'nearest'), 2, 'en yakınlar önerilir');
  perform test.eq(v ->> 'status', 'cancelled', 'kimseye ulaşmayan çağrı açık kalmaz');
  perform test.eq(jsonb_array_length(public.my_emergencies() -> 'mine'), 0, 'açık çağrım yok');
  perform test.login(veli);
  perform test.raises($q$select public.call_emergency_vet('{"description": "Acil durum var"}')$q$, 'missing_field', 'telefonsuz çağrı olmaz');
end $$;
rollback;

-- ── 103: acil çağrının sonucu, toplu sipariş tutarı, günü geçen talep, dolu takvim ──
begin;
do $$
declare
  arif uuid; hale uuid; sahte uuid; selim uuid;
  bugun date; gun_sonu timestamptz;
  yem uuid; mak uuid; nak uuid; klinik uuid; v jsonb; e uuid;
begin
  perform test.logout();
  bugun := private.today();
  gun_sonu := (bugun + 1)::timestamp at time zone 'Europe/Istanbul';
  arif := test.make_user('producer', 'Arif Gür', null, '905321110011');
  hale := test.make_user('veterinarian', 'Hale Ak');
  sahte := test.make_user('veterinarian', 'Sahte Hekim');
  selim := test.make_user('machinery_dealer', 'Selim Taş');
  update public.profiles set vet_verified = true where id = hale;
  yem := test.make_listing(selim, '{"kind": "feed", "title": "Dökme arpa", "price": 8455, "price_unit": "per_ton", "details": {"feed_type": "barley", "unit": "ton"}}');
  mak := test.make_listing(selim, '{"kind": "rental", "title": "Kiralık pulluk", "price": 1000, "price_unit": "per_day", "details": {"category": "tractor", "rental_period": "daily"}}');
  nak := test.make_listing(selim, '{"kind": "transport", "title": "Hayvan nakliyesi", "price": 40, "price_unit": "per_km", "details": {"transport_type": "livestock", "vehicle_type": "truck"}}');
  -- Edirne: birinci bloktaki hekimler menzil dışında kalır
  klinik := test.make_listing(hale, '{"kind": "vet", "title": "Veteriner Hale Ak", "price": 1500, "price_unit": "per_visit", "province_id": 22, "district_id": null, "details": {"services": ["examination"], "emergency_247": true, "service_radius_km": 60}}');
  perform test.make_listing(sahte, '{"kind": "vet", "title": "Belgesiz hekim ilanı", "price": 900, "price_unit": "per_visit", "province_id": 22, "district_id": null, "details": {"services": ["examination"], "emergency_247": true, "service_radius_km": 60}}');

  -- Acil çağrı diploması onaylanmamış hekime gitmez; hekim kapatırsa çağıran haber alır ("randevu" bildirimleri kapalıyken de)
  perform test.login(arif);
  perform public.update_my_settings('{"notify_appointments": false}');
  v := public.call_emergency_vet('{"description": "Doğumda zorluk var", "province_id": 22}');
  e := (v ->> 'id')::uuid;
  perform test.eq((v ->> 'called_count')::int, 1, 'yalnızca diploması onaylı hekim');
  perform test.login(hale);
  perform public.accept_emergency(e);
  perform public.close_emergency(e);
  perform test.login(arif);
  v := public.list_notifications() -> 'items';
  perform test.eq((v #>> '{0,type}') || ',' || (v #>> '{1,type}'), 'emergency.closed,emergency.accepted', 'kabul ve kapanış bildirimi');
  -- Üstlenen hekim, çağıran vazgeçince haber alır (yola çıkmış olabilir)
  e := (public.call_emergency_vet('{"description": "Vazgeçilen acil durum", "province_id": 22}') ->> 'id')::uuid;
  perform test.login(hale);
  perform public.accept_emergency(e);
  perform test.login(arif);
  perform public.close_emergency(e);
  perform test.login(hale);
  perform test.eq(public.list_notifications() #>> '{items,0,type}', 'emergency.closed', 'hekim vazgeçişi öğrenir');
  perform test.login(arif);
  -- Kimse üstlenmezse çağıran bunu öğrenir; kendi kapattığında bildirim gitmez
  perform public.close_emergency((public.call_emergency_vet('{"description": "İkinci acil durum", "province_id": 22}') ->> 'id')::uuid);
  perform test.eq(public.list_notifications() #>> '{items,0,type}', 'emergency.accepted', 'kendi vazgeçişine bildirim yok');
  e := (public.call_emergency_vet('{"description": "Üçüncü acil durum", "province_id": 22}') ->> 'id')::uuid;
  perform test.logout();
  update public.vet_emergencies set created_at = now() - interval '7 hours' where id = e;
  perform private.service_housekeeping();
  perform test.login(arif);
  perform test.eq(public.list_notifications() #>> '{items,0,type}', 'emergency.expired', 'üstlenen olmadı bildirimi');
  -- Çağrı açıkken engellenen ya da onayı geri alınan hekim telefonu ve konumu göremez, çağrıyı üstlenemez
  e := (public.call_emergency_vet('{"description": "Dördüncü acil durum", "province_id": 22}') ->> 'id')::uuid;
  perform test.login(hale);
  perform test.eq(jsonb_array_length(public.my_emergencies() -> 'incoming'), 1, 'çağrılan hekim görür');
  perform test.login(arif);
  perform public.block_user(hale);
  perform test.login(hale);
  perform test.eq(jsonb_array_length(public.my_emergencies() -> 'incoming'), 0, 'engellenen hekim göremez');
  perform test.raises(format('select public.accept_emergency(%L)', e), 'not_found', 'engellenen hekim üstlenemez');
  perform test.login(arif);
  perform public.block_user(hale, false);
  perform test.logout();
  update public.profiles set vet_verified = false where id = hale;
  perform test.login(hale);
  perform test.eq(jsonb_array_length(public.my_emergencies() -> 'incoming'), 0, 'onayı geri alınan hekim göremez');
  perform test.raises(format('select public.accept_emergency(%L)', e), 'not_found', 'onayı geri alınan hekim üstlenemez');
  perform test.logout();
  update public.profiles set vet_verified = true where id = hale;
  perform test.login(arif);

  -- Toplu sipariş tutarı kuruşu kuruşuna
  perform test.eq((public.request_bulk_order(jsonb_build_object('listing_id', yem, 'quantity', 50)) ->> 'amount')::numeric, 422750.00, '50 ton × 8.455 TL');

  -- Kira ve taşıma talebi işin gününün sonunda düşer
  v := public.request_rental(jsonb_build_object('listing_id', mak, 'start_date', bugun, 'end_date', bugun));
  perform test.eq((v ->> 'expires_at')::timestamptz, gun_sonu, 'kira talebi gün sonunda düşer');
  v := public.request_transport(jsonb_build_object('listing_id', nak, 'from_province_id', 25, 'to_province_id', 42, 'start_date', bugun));
  perform test.eq((v ->> 'expires_at')::timestamptz, gun_sonu, 'taşıma talebi gün sonunda düşer');
  v := public.request_transport(jsonb_build_object('listing_id', nak, 'from_province_id', 25, 'to_province_id', 6, 'start_date', bugun + 10));
  perform test.ok((v ->> 'expires_at')::timestamptz between now() + interval '47 hours' and now() + interval '49 hours', 'uzak tarihli talep 48 saat bekler');

  -- 14 gün doluysa dönen gün ile saatler aynı günündür
  perform test.login(hale);
  perform public.save_vet_hours((select jsonb_agg(jsonb_build_object('weekday', d, 'slots', array['10:00'])) from generate_series(1, 7) d));
  perform test.logout();
  insert into public.offers (kind, status, conversation_id, listing_id, sender_id, recipient_id, scheduled_at)
  select 'appointment', 'accepted', private.open_conversation(arif, hale, klinik), klinik, arif, hale, (bugun + d + time '10:00') at time zone 'Europe/Istanbul'
  from generate_series(0, 14) d;
  perform test.login_anon();
  v := public.vet_slots(klinik);
  perform test.eq((v #>> '{slots,0,available}')::boolean, false, 'hepsi dolu');
  perform test.eq(((v #>> '{slots,0,scheduled_at}')::timestamptz at time zone 'Europe/Istanbul')::date, (v ->> 'date')::date, 'gün ile saat tutarlı');
end $$;
rollback;
