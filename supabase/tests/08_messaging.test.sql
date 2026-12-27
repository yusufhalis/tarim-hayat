-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 08 — Mesajlaşma ve teklifler
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya', null, '905321112233');
  veli uuid := test.make_user('buyer', 'Veli Can');
  can uuid := test.make_user('buyer', 'Can Er');
  ilan uuid; k uuid; v jsonb; t uuid; istek uuid := gen_random_uuid();
begin
  ilan := test.make_listing(ali);

  -- Sohbet başlatma
  perform test.login(ali);
  perform test.raises(format('select public.start_conversation(%L)', ilan), 'own_listing', 'kendi ilanı');
  perform test.login(veli);
  v := public.send_message(jsonb_build_object('listing_id', ilan, 'body', '  Merhaba, satılık mı?  ', 'client_id', istek));
  k := (v ->> 'conversation_id')::uuid;
  perform test.eq(v ->> 'body', 'Merhaba, satılık mı?', 'metin kırpılır');
  perform test.eq((public.send_message(jsonb_build_object('conversation_id', k, 'body', 'tekrar', 'client_id', istek)) ->> 'id'), v ->> 'id', 'aynı istek tek mesaj');
  perform test.eq((public.start_conversation(ilan) ->> 'id'), k::text, 'aynı sohbet bulunur');
  perform test.raises(format($q$select public.send_message('{"conversation_id": "%s", "body": "  "}')$q$, k), 'missing_field', 'boş mesaj');

  -- Alıcı tarafı
  perform test.login(ali);
  perform test.eq((public.my_badges() ->> 'unread_messages')::int, 1, 'okunmamış rozeti');
  v := public.list_conversations();
  perform test.eq(jsonb_array_length(v -> 'items'), 1, 'gelen kutusu');
  perform test.eq(v #>> '{items,0,other,display_name}', 'Veli C.', 'karşı taraf');
  perform test.eq(v #>> '{items,0,listing,title}', 'Satılık Simental Düve', 'ilan');
  perform test.eq((v #>> '{items,0,unread_count}')::int, 1, 'okunmamış');
  perform test.eq(jsonb_array_length(public.list_conversations('veli') -> 'items'), 1, 'sohbet arama');
  perform test.eq(jsonb_array_length(public.list_conversations('zeynep') -> 'items'), 0, 'eşleşmeyen arama');
  perform public.mark_conversation_read(k);
  perform test.eq((public.my_badges() ->> 'unread_messages')::int, 0, 'okundu');
  perform test.eq((public.my_badges() ->> 'unread_notifications')::int, 1, 'mesaj bildirimi de okundu (ilan bildirimi kaldı)');
  perform public.send_message(jsonb_build_object('conversation_id', k, 'body', 'Evet satılık'));

  -- Üçüncü kişi giremez
  perform test.login(can);
  perform test.raises(format('select public.list_messages(%L)', k), 'not_found', 'yabancı okuyamaz');
  perform test.raises(format($q$select public.send_message('{"conversation_id": "%s", "body": "x"}')$q$, k), 'not_found', 'yabancı yazamaz');

  -- Dosya
  perform test.login(veli);
  perform test.eq((public.list_messages(k) ->> 'other_last_read_id') is not null, true, 'okundu bilgisi');
  v := public.send_message(jsonb_build_object('conversation_id', k, 'attachment_path', veli || '/foto.jpg', 'attachment_name', 'foto.jpg'));
  perform test.eq(v ->> 'type', 'image', 'fotoğraf');
  insert into storage.objects (bucket_id, name, owner) values ('chat-media', veli || '/foto.jpg', veli);
  perform test.login(ali);
  perform test.row_count('select 1 from storage.objects', 1, 'karşı taraf fotoğrafı görür');
  perform test.login(can);
  perform test.row_count('select 1 from storage.objects', 0, 'yabancı göremez');

  -- Fiyat teklifi, karşı teklif, kabul
  perform test.login(veli);
  perform test.raises(format($q$select public.make_offer('{"listing_id": "%s", "amount": 1000}')$q$, ilan), 'offer_too_low', 'çok düşük teklif');
  v := public.make_offer(jsonb_build_object('listing_id', ilan, 'amount', 80000, 'note', 'Yarın gelirim'));
  t := (v ->> 'id')::uuid;
  perform test.eq(v ->> 'summary', 'Fiyat teklifi: 80.000 TL', 'özet');
  perform test.raises(format('select public.respond_offer(%L, true)', t), 'not_found', 'gönderen kabul edemez');
  perform test.login(ali);
  perform test.eq((public.my_badges() ->> 'pending_offers')::int, 1, 'bekleyen teklif rozeti');
  v := public.make_offer(jsonb_build_object('conversation_id', k, 'amount', 83000));
  perform test.eq(v ->> 'recipient_id', veli::text, 'karşı teklif alıcıya gider');
  perform test.eq((public.my_offers('received') #>> '{items,0,status}'), 'countered', 'eski teklif kapanır');
  perform test.login(veli);
  v := public.respond_offer((v ->> 'id')::uuid, true, 'Anlaştık');
  perform test.eq(v ->> 'status', 'accepted', 'kabul');
  perform test.raises(format('select public.respond_offer(%L, false)', v ->> 'id'), 'invalid_status_transition', 'iki kez yanıtlanamaz');
  v := public.list_messages(k);
  perform test.eq(v #>> '{items,0,type}', 'system', 'sistem mesajı');
  perform test.eq(v #>> '{items,0,body}', 'Teklif kabul edildi. Anlaştık', 'sistem metni');
  perform test.eq(v #>> '{items,1,offer,status}', 'accepted', 'kart durumu');

  -- Süre dolumu
  v := public.make_offer(jsonb_build_object('listing_id', ilan, 'amount', 84000));
  perform test.logout();
  update public.offers set expires_at = now() - interval '1 minute' where status = 'pending';
  perform test.eq((private.expire_offers() ->> 'expired')::int, 1, 'süresi dolan teklif');
  perform test.login(ali);
  perform test.raises(format('select public.respond_offer(%L, true)', v ->> 'id'), 'invalid_status_transition', 'süresi dolmuş teklif kabul edilemez');

  -- Telefon
  perform test.login(veli);
  perform test.raises(format('select public.reveal_contact_phone(%L)', k), 'phone_hidden', 'izin yok');
  perform test.login(ali);
  perform public.update_my_settings('{"show_phone_on_listings": true}');
  perform test.login(veli);
  perform test.eq(public.reveal_contact_phone(k), '+905321112233', 'izin var');

  -- Mesaj silme
  v := public.send_message(jsonb_build_object('conversation_id', k, 'body', 'yanlış mesaj'));
  perform public.delete_message((v ->> 'id')::bigint);
  perform test.eq((public.list_messages(k) #>> '{items,0,deleted}')::boolean, true, 'silindi');
  perform test.ok(public.list_messages(k) #>> '{items,0,body}' is null, 'metin gizlendi');

  -- Engelleme
  perform test.login(ali);
  perform public.block_user(veli);
  perform test.login(veli);
  perform test.raises(format($q$select public.send_message('{"conversation_id": "%s", "body": "x"}')$q$, k), 'blocked', 'engelli yazamaz');
  perform test.raises(format($q$select public.make_offer('{"listing_id": "%s", "amount": 80000}')$q$, ilan), 'blocked', 'engelli teklif veremez');

  -- Arşiv
  perform public.archive_conversation(k);
  perform test.eq(jsonb_array_length(public.list_conversations() -> 'items'), 0, 'arşivlendi');
  perform test.eq(jsonb_array_length(public.list_conversations(null, true) -> 'items'), 1, 'arşivde');

  -- Yanıt istatistiği
  perform test.logout();
  update public.conversations set first_message_at = now() - interval '2 days', first_reply_at = now() - interval '2 days' + interval '30 minutes';
  insert into public.conversations (starter_id, recipient_id, first_message_at) values (veli, ali, now() - interval '3 days'), (can, ali, now() - interval '3 days');
  perform private.refresh_response_stats();
  perform test.eq((select response_rate from public.profiles where id = ali), 33.33, 'yanıt oranı');
  perform test.eq((select response_time_minutes from public.profiles where id = ali), 30, 'yanıt süresi');
end $$;
rollback;

-- ── 103: zil, okundu yayını, silinen mesaj, engelli ve satılmış ilanda teklif ──
begin;
do $$
declare
  sena uuid; arda uuid; umut uuid; ekip uuid;
  ilan uuid; ikinci uuid; k uuid; v jsonb; t1 uuid; t2 uuid; t3 uuid;
  yayin bigint := (select case when c.relkind = 'r' or exists (select 1 from pg_inherits i where i.inhparent = c.oid) then 1 else 0 end
                   from pg_class c where c.oid = 'realtime.messages'::regclass);
begin
  perform test.logout();
  sena := test.make_user('producer', 'Sena Kurt');
  arda := test.make_user('buyer', 'Arda Tok');
  umut := test.make_user('buyer', 'Umut Er');
  ekip := test.make_staff();
  ilan := test.make_listing(sena);
  ikinci := test.make_listing(sena, '{"title": "Satılık Holstein inek"}');

  -- Zil: görülmüş ama sohbeti açılmamış bildirimin ardından gelen mesajda yeniden yanar
  perform test.login(arda);
  k := (public.send_message(jsonb_build_object('listing_id', ilan, 'body', 'Merhaba')) ->> 'conversation_id')::uuid;
  perform test.login(sena);
  perform public.mark_notifications_read();
  perform test.login(arda);
  perform public.send_message(jsonb_build_object('conversation_id', k, 'body', 'Orada mısın?'));
  perform public.send_message(jsonb_build_object('conversation_id', k, 'body', 'Yarın gelebilirim'));
  perform test.login(sena);
  perform test.eq(public.my_badges() - 'pending_offers', '{"unread_messages": 3, "unread_notifications": 1}'::jsonb, 'zil yeniden yandı; okunana dek tek bildirim');
  perform test.eq(public.list_notifications() #>> '{items,0,body}', 'Orada mısın?', 'bildirim yeni mesajı gösterir');

  -- Okundu bilgisi iki tarafa da (okuyanın öbür cihazına da) yayınlanır
  perform public.mark_conversation_read(k);
  perform test.logout();
  perform test.eq((select count(*) from realtime.messages where topic = 'user:' || sena and event = 'notification.new' and payload ->> 'type' = 'message.new'),
                  2 * yayin, 'yeni bildirim yeniden yayınlandı');
  perform test.eq((select count(*) from realtime.messages where topic = 'user:' || sena and event = 'conversation.read'), yayin, 'okundu yayını okuyana');
  perform test.eq((select count(*) from realtime.messages where topic = 'user:' || arda and event = 'conversation.read'), yayin, 'okundu yayını karşı tarafa');

  -- Silinen mesajın metni zilde ve sohbet listesinde kalmaz: üye silince
  perform test.login(arda);
  v := public.send_message(jsonb_build_object('conversation_id', k, 'body', 'IBAN TR00 1234 yanlış kişiye yazdım'));
  perform test.login(sena);
  perform test.eq(public.list_notifications() #>> '{items,0,body}', 'IBAN TR00 1234 yanlış kişiye yazdım', 'silinmeden önce zilde');
  perform test.login(arda);
  perform public.delete_message((v ->> 'id')::bigint);
  perform test.login(sena);
  perform test.eq(public.list_notifications() #>> '{items,0,body}', 'Mesaj silindi', 'silinen mesaj zilde kalmaz');
  -- … ekip kaldırınca
  perform public.mark_conversation_read(k);
  perform test.login(arda);
  v := public.send_message(jsonb_build_object('conversation_id', k, 'body', 'Çok ayıp bir söz'));
  perform test.login(sena);
  perform public.submit_report(jsonb_build_object('target_type', 'message', 'target_id', v ->> 'id', 'reason', 'abuse'));
  perform test.logout();
  t1 := (select r.id from public.reports r where r.reporter_id = sena and r.target_type = 'message');
  perform test.login(ekip);
  perform public.resolve_report(t1, 'remove');
  perform test.login(sena);
  perform test.eq(public.list_conversations() #>> '{items,0,last_message}', 'Mesaj silindi', 'ekibin kaldırdığı mesaj sohbet listesinde kalmaz');
  perform test.ok(public.list_notifications()::text not like '%ayıp%', 'ekibin kaldırdığı mesaj zilde kalmaz');

  -- Satılmış ilanda bekleyen karşı teklif kabul edilemez; ilan sahibi kendi ilanında edebilir
  perform test.login(arda);
  v := public.make_offer(jsonb_build_object('listing_id', ikinci, 'amount', 80000));
  perform test.login(umut);
  t3 := (public.make_offer(jsonb_build_object('listing_id', ikinci, 'amount', 84000)) ->> 'id')::uuid;
  perform test.login(sena);
  t2 := (public.make_offer(jsonb_build_object('conversation_id', v ->> 'conversation_id', 'amount', 83000)) ->> 'id')::uuid;
  perform public.set_listing_status(ikinci, 'sold');
  perform test.login(arda);
  perform test.raises(format('select public.respond_offer(%L, true)', t2), 'listing_not_active', 'satılmış ilanda alıcı kabul edemez');
  perform test.eq(public.respond_offer(t2, false) ->> 'status', 'rejected', 'reddedebilir');
  perform test.login(sena);
  perform test.eq(public.respond_offer(t3, true) ->> 'status', 'accepted', 'sahibi satıldı dedikten sonra da teklifi onaylar');

  -- Engel teklif yanıtında da geçerli: kabul yok, not iletilmez
  perform test.login(arda);
  t1 := (public.make_offer(jsonb_build_object('listing_id', ilan, 'amount', 80000)) ->> 'id')::uuid;
  perform test.login(sena);
  perform public.respond_offer(t1, true, 'Anlaştık');
  t2 := (public.make_offer(jsonb_build_object('conversation_id', k, 'amount', 83000)) ->> 'id')::uuid;
  perform public.block_user(arda);
  perform test.login(arda);
  perform test.raises(format('select public.respond_offer(%L, true)', t2), 'blocked', 'engelliyken kabul edilemez');
  v := public.respond_offer(t2, false, 'ENGELLENEN METİN');
  perform test.eq(v ->> 'status', 'rejected', 'engelliyken ret çalışır');
  perform test.ok(v ->> 'response_note' is null, 'ret notu düşer');
  perform test.eq(public.close_offer(t1, false, 'ENGELLENEN METİN') ->> 'status', 'cancelled', 'engelliyken iptal çalışır');
  perform test.eq(public.list_messages(k) #>> '{items,0,body}', 'İptal edildi.', 'iptal notu sohbete düşmez');
  perform test.logout();
  perform test.eq((select count(*) from public.messages m where m.conversation_id = k and m.body like '%ENGELLENEN%')
                  + (select count(*) from public.notifications n where n.user_id = sena and n.body like '%ENGELLENEN%'), 0::bigint,
                  'engelli üyenin notu ne sohbete ne zile ulaşır');
end $$;
rollback;
