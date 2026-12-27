-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 11 — Uyuşmazlık ve emanet
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  veli uuid := test.make_user('producer', 'Veli Can');
  cem uuid := test.make_user('producer', 'Cem Ay');
  ekip uuid := test.make_staff('admin');
  ilan uuid; v jsonb; d uuid; o uuid; e uuid; no bigint;
begin
  ilan := test.make_listing(ali);
  no := (select public_no from public.listings where id = ilan);

  -- Uyuşmazlık: ilan numarasıyla açılır, taraflar ve ekip görür
  perform test.login(veli);
  perform test.raises($q$select public.open_dispute('{"listing_ref": "99999999", "reason": "other", "description": "Böyle bir ilan yok ki"}')$q$, 'listing_not_found', 'yanlış ilan no');
  v := public.open_dispute(jsonb_build_object('listing_ref', '#' || no, 'reason', 'not_as_described', 'description', 'Hayvan ilandaki kiloda değildi.'));
  d := (v ->> 'id')::uuid;
  perform test.eq(v ->> 'status', 'open', 'açık');
  perform test.eq(v #>> '{other,display_name}', 'Ali K.', 'karşı taraf');
  perform test.raises(format('select public.open_dispute(%L)', jsonb_build_object('listing_ref', no, 'reason', 'other', 'description', 'aynı ilana ikinci kayıt')), 'already_exists', 'tek açık kayıt');
  perform test.login(ali);
  perform test.eq(jsonb_array_length(public.my_disputes()), 1, 'karşı taraf da görür');
  perform test.eq(public.list_notifications() #>> '{items,0,type}', 'dispute.opened', 'bildirim');
  perform public.reply_dispute(d, 'Tartı fişini gönderebilirim.');
  perform test.raises(format('select public.close_dispute(%L)', d), 'forbidden', 'karşı taraf kapatamaz');
  perform test.login(cem);
  perform test.raises(format('select public.get_dispute(%L)', d), 'not_found', 'yabancı göremez');
  perform test.raises('select public.list_disputes()', 'forbidden', 'kuyruk personele');
  perform test.login(ekip);
  perform test.eq((public.list_disputes() ->> 'total')::int, 1, 'kuyruk');
  v := public.reply_dispute(d, 'İnceliyoruz.');
  perform test.eq(v ->> 'status', 'in_review', 'inceleniyor');
  perform test.eq(v #>> '{messages,1,author}', 'TarımHayat Destek', 'ekip adı gizli');
  perform test.raises(format('select public.close_dispute(%L)', d), 'missing_field', 'çözüm zorunlu');
  -- Kanıt belgesi kayıt kapanana kadar silinemez (silme izni: Depolama API'sinin açtığı ayar)
  perform set_config('storage.allow_delete_query', 'true', true);
  perform test.logout();
  update public.disputes set attachment_paths = array[veli || '/tarti.jpg'] where id = d;
  insert into storage.objects (bucket_id, name, owner) values ('escrow-docs', veli || '/tarti.jpg', veli);
  perform test.login(veli);
  delete from storage.objects where bucket_id = 'escrow-docs';
  perform test.row_count('select 1 from storage.objects', 1, 'süren kaydın belgesi silinemez');
  perform test.login(ekip);
  perform test.eq(public.close_dispute(d, 'Taraflar anlaştı.') ->> 'status', 'resolved', 'çözüldü');
  perform test.login(veli);
  delete from storage.objects where bucket_id = 'escrow-docs';
  perform test.row_count('select 1 from storage.objects', 0, 'kapanınca silinir');

  -- Emanet kapalıyken başlamaz
  perform test.login(veli);
  o := (public.make_offer(jsonb_build_object('listing_id', ilan, 'amount', 80000)) ->> 'id')::uuid;
  perform test.login(ali);
  perform public.respond_offer(o, true);
  perform test.login(veli);
  perform test.raises(format('select public.start_escrow(%L)', o), 'escrow_disabled', 'emanet kapalı');
  perform test.eq((public.app_config() ->> 'escrow_enabled')::boolean, false, 'açık ayar');

  -- Açılınca: ödeme yalnızca sunucudan, sıra bozulamaz
  perform test.logout();
  update private.app_settings set value = 'true' where key = 'escrow_enabled';
  perform test.login(ali);
  perform test.raises(format('select public.start_escrow(%L)', o), 'invalid_user', 'satıcı başlatamaz');
  perform test.login(veli);
  v := public.start_escrow(o);
  e := (v ->> 'id')::uuid;
  perform test.eq((public.start_escrow(o) ->> 'id')::uuid, e, 'ikinci kez aynı kayıt');
  perform test.raises(format($q$select public.escrow_payment_received(%L, 'x', 'y', 80000)$q$, e), '*', 'istemci ödeme bildiremez');
  perform test.raises(format($q$select public.update_escrow(%L, 'approve')$q$, e), 'invalid_action', 'ödeme yokken onay olmaz');
  perform test.logout();
  perform test.raises(format($q$select public.escrow_payment_received(%L, 'kurulus', 'r1', 100)$q$, e), 'amount_mismatch', 'tutar tutmalı');
  perform public.escrow_payment_received(e, 'kurulus', 'r1', 80000);
  perform public.escrow_payment_received(e, 'kurulus', 'r1', 80000);
  perform test.login(veli);
  perform test.raises(format($q$select public.update_escrow(%L, 'deliver')$q$, e), 'invalid_action', 'teslimatı satıcı bildirir');
  perform test.login(ali);
  perform public.update_escrow(e, 'deliver');
  perform test.login(veli);
  v := public.open_dispute(jsonb_build_object('escrow_id', e, 'reason', 'health_issue', 'description', 'Teslimatta hayvan hastaydı.'));
  perform test.eq(public.my_escrows() #>> '{0,status}', 'disputed', 'emanet durdu');
  perform test.raises(format($q$select public.update_escrow(%L, 'approve')$q$, e), 'invalid_action', 'uyuşmazlıkta onay olmaz');
  perform test.login(ekip);
  perform test.eq(public.settle_escrow(e, false, 'Veteriner raporu incelendi') ->> 'status', 'refunded', 'iade');
  perform test.raises(format('select public.settle_escrow(%L, true, %L)', e, 'x'), 'invalid_status_transition', 'kapanan emanet değişmez');

  -- Mesaj şikâyeti yalnızca kendi sohbetinden
  perform test.login(ali);
  v := public.list_messages((public.list_conversations() #>> '{items,0,id}')::uuid);
  perform test.no_raise(format('select public.submit_report(%L)', jsonb_build_object('target_type', 'message', 'target_id', v #>> '{items,-1,id}', 'reason', 'abuse')), 'mesaj bildirimi');
  perform test.login(cem);
  perform test.raises(format('select public.submit_report(%L)', jsonb_build_object('target_type', 'message', 'target_id', v #>> '{items,-1,id}', 'reason', 'abuse')), 'not_found', 'başkasının mesajı');
end $$;
rollback;

-- ── 102: taslak gizliliği, yanıt bildirimi, emanete bağlı kayıt ──
begin;
do $$
declare
  satici uuid; alici uuid; ekip uuid;
  ilan uuid; taslak uuid; no bigint; v jsonb; d uuid; e uuid;
begin
  perform test.logout();
  satici := test.make_user('producer', 'Gül Ar');
  alici := test.make_user('producer', 'Koray Ar');
  ekip := test.make_staff();
  ilan := test.make_listing(satici);
  taslak := test.make_listing(satici, '{"title": "Taslak düve ilanı", "as_draft": true}');
  no := (select public_no from public.listings where id = taslak);

  -- Hiç yayınlanmamış ilan yabancıya "yok" görünür: ne numarayla ne kimlikle
  perform test.login(alici);
  perform test.raises(format('select public.open_dispute(%L)', jsonb_build_object('listing_ref', no, 'reason', 'other', 'description', 'Taslağı arıyorum')), 'listing_not_found', 'taslak numarayla bulunmaz');
  perform test.raises(format('select public.open_dispute(%L)', jsonb_build_object('listing_ref', taslak, 'reason', 'other', 'description', 'Taslağı arıyorum')), 'listing_not_found', 'taslak kimlikle bulunmaz');
  d := (public.open_dispute(jsonb_build_object('listing_ref', 'İlan No: ' || (public.get_listing(ilan::text) ->> 'public_no'), 'reason', 'other', 'description', 'Kapora geri verilmedi')) ->> 'id')::uuid;

  -- Art arda yanıtlar okunana dek tek bildirimdir; okununca yenisi gelir
  perform public.reply_dispute(d, 'Birinci yanıt');
  perform public.reply_dispute(d, 'İkinci yanıt');
  perform test.login(satici);
  perform test.eq((select count(*)::int from jsonb_array_elements(public.list_notifications() -> 'items') x where x ->> 'type' = 'dispute.reply'), 1, 'art arda yanıt tek bildirim');
  perform public.mark_notifications_read();
  perform test.login(alici);
  perform public.reply_dispute(d, 'Üçüncü yanıt');
  perform test.login(satici);
  perform test.eq(public.unread_notification_count(), 1, 'okunduktan sonra yeniden haber verir');
  perform test.eq(public.list_notifications() #>> '{items,0,body}', 'Üçüncü yanıt', 'son yanıt');
  -- Engellenen üyenin yanıtı kayda girer ama bildirim olmaz; ekibin yanıtı yine gider
  perform public.mark_notifications_read();
  perform public.block_user(alici);
  perform test.login(alici);
  v := public.reply_dispute(d, 'Engellinin yanıtı');
  perform test.eq(v #>> '{messages,-1,body}', 'Engellinin yanıtı', 'kayıtta görünür');
  perform test.login(satici);
  perform test.eq(public.unread_notification_count(), 0, 'engellenenin yanıtı bildirim olmaz');
  perform test.login(ekip);
  perform public.reply_dispute(d, 'İnceliyoruz');
  perform test.login(satici);
  perform test.eq(public.unread_notification_count(), 1, 'ekibin yanıtı gider');
  perform public.block_user(alici, false);

  -- Moderatör, karşı tarafı olduğu kaydı ekip adına kapatamaz
  perform test.logout();
  e := test.make_listing(ekip);
  perform test.login(alici);
  e := (public.open_dispute(jsonb_build_object('listing_ref', e, 'reason', 'other', 'description', 'Ekip üyesinden şikâyetçiyim')) ->> 'id')::uuid;
  perform test.login(ekip);
  perform test.raises(format('select public.close_dispute(%L, %L)', e, 'Haklıyım'), 'forbidden', 'moderatör kendi kaydını sonuçlandıramaz');

  -- Emanete bağlı kayıt: ilan kaydı açıkken de açılır, emanet sonuçlanmadan kapatılamaz
  perform test.logout();
  update private.app_settings set value = 'true' where key = 'escrow_enabled';
  perform test.login(alici);
  e := (public.make_offer(jsonb_build_object('listing_id', ilan, 'amount', 80000)) ->> 'id')::uuid;
  perform test.login(satici);
  perform public.respond_offer(e, true);
  perform test.login(alici);
  e := (public.start_escrow(e) ->> 'id')::uuid;
  perform test.logout();
  perform public.escrow_payment_received(e, 'kurulus', 'gerileme-1', 80000);
  perform test.login(alici);
  d := (public.open_dispute(jsonb_build_object('escrow_id', e, 'reason', 'not_delivered', 'description', 'Hayvan teslim edilmedi')) ->> 'id')::uuid;
  perform test.eq(public.get_dispute(d) ->> 'escrow_status', 'disputed', 'emanetin durumu kayıtta görünür');
  perform test.raises(format('select public.close_dispute(%L)', d), 'escrow_pending', 'açan kapatamaz');
  perform test.login(ekip);
  perform test.raises(format('select public.close_dispute(%L, %L)', d, 'Anlaştılar'), 'escrow_pending', 'ekip de kapatamaz');
end $$;
rollback;
