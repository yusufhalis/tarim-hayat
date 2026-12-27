-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 18 — Yönetim paneli ve hesap kapatma
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya', 'ali@ornek.test');
  patron uuid := test.make_user('producer', 'Patron Bey', 'patron@ornek.test');
  mod uuid := test.make_staff('moderator');
  ilan uuid; bekleyen uuid; v jsonb;
begin
  perform test.ok(private.make_admin('yok@ornek.test') like 'Bu e-postayla%', 'kayıtsız e-posta');
  perform private.make_admin('PATRON@ornek.test');
  ilan := test.make_listing(ali);
  perform test.login(ali);
  perform test.raises('select public.admin_overview()', 'forbidden', 'üye giremez');
  perform test.raises($q$select private.make_admin('ali@ornek.test')$q$, '*', 'üye kendini yönetici yapamaz');
  bekleyen := (public.create_listing('{"kind": "animal", "title": "ACİL kapora gönder ayırtayım", "description": "Kapora gönderene hemen ayırırım, IBAN atıyorum. whatsapp 05321112233", "price": 100, "price_unit": "per_head", "province_id": 25, "details": {"species": "cattle"}}') ->> 'id')::uuid;

  perform test.login(mod);
  v := public.admin_overview();
  perform test.eq((v ->> 'listings_today')::int, 2, 'bugünkü ilan');
  perform test.eq((v ->> 'pending_listings')::int, 1, 'onay bekleyen');
  perform test.eq(jsonb_array_length(v -> 'daily_listings'), 14, '14 gün');
  perform test.eq((v ->> 'is_admin')::boolean, false, 'moderatör');
  v := public.admin_listing_queue();
  perform test.eq((v #>> '{items,0,id}')::uuid, bekleyen, 'kuyruk');
  perform test.ok((v #>> '{items,0,risk_score}')::int > 20, 'risk puanı');
  perform public.set_listing_status(bekleyen, 'rejected', 'Kapora talebi yasak.');
  perform test.eq((public.admin_overview() ->> 'pending_listings')::int, 0, 'kuyruk boşaldı');
  perform test.ok((public.admin_health() ->> 'connections')::int >= 1, 'sistem sağlığı');
  perform test.eq((public.admin_users('ali@') ->> 'total')::int, 1, 'e-posta araması');
  perform test.eq((public.admin_users('kaya') ->> 'total')::int, 1, 'ad araması');
  perform test.raises(format('select public.admin_set_suspended(%L, true, %L)', ali, 'x'), 'forbidden', 'moderatör askıya alamaz');
  perform test.raises('select public.admin_settings()', 'forbidden', 'ayarlar yöneticiye');

  perform test.login(patron);
  perform test.raises(format('select public.admin_set_suspended(%L, true)', ali), 'missing_field', 'gerekçe zorunlu');
  perform public.admin_set_suspended(ali, true, 'Kapora dolandırıcılığı şüphesi.');
  perform test.login(ali);
  perform test.raises($q$select public.create_listing('{"kind": "animal", "title": "Yeni ilan", "province_id": 25}')$q$, 'account_suspended', 'askıdaki üye');
  perform test.login_anon();
  perform test.raises(format('select public.get_listing(%L)', ilan), 'not_found', 'askıdaki üyenin ilanı görünmez');
  perform test.login(patron);
  perform public.admin_set_suspended(ali, false);
  perform public.admin_set_setting('auto_approve_max_risk', '30');
  perform test.raises($q$select public.admin_set_setting('auto_approve_max_risk', '"çok"')$q$, 'invalid_value', 'tür korunur');
  perform test.raises($q$select public.admin_set_setting('visitor_salt', '"x"')$q$, 'not_found', 'gizli ayar');
  perform test.eq(public.admin_audit() #>> '{items,0,action}', 'setting_changed', 'denetim kaydı');
  perform public.admin_set_staff(ali, 'moderator');
  perform test.eq(public.admin_users('ali@') #>> '{items,0,staff_role}', 'moderator', 'ekip yetkisi');
  perform public.admin_set_staff(ali, null);
  perform test.raises(format('select public.admin_set_staff(%L, null)', patron), 'forbidden', 'kendini çıkaramaz');

  -- KVKK: hesap kapanınca sürü ve kişisel kayıtlar silinir
  perform test.login(ali);
  perform public.save_herd_animal('{"ear_tag": "TR2500014610", "gender": "female"}');
  perform public.save_calculation('{"kind": "loan", "input": {}, "result": {}}');
  perform public.delete_my_account('Hesabımı sil');
  perform test.logout();
  perform test.eq((select count(*) from public.herd_animals where owner_id = ali), 0::bigint, 'sürü silindi');
  perform test.eq((select count(*) from public.saved_calculations where user_id = ali), 0::bigint, 'hesaplamalar silindi');
end $$;
rollback;

-- ── 102: hesap kapatmanın engelleri ve silinen kişisel veriler ──
begin;
do $$
declare
  yonetici uuid; umay uuid; tuna uuid; lale uuid;
  ilan uuid; d uuid; v jsonb;
begin
  perform test.logout();
  yonetici := test.make_staff('admin');
  umay := test.make_user('producer', 'Umay Can', 'umay18@ornek.test');
  tuna := test.make_user('producer', 'Tuna Can', 'tuna18@ornek.test');
  lale := test.make_user('producer', 'Lale Can', 'lale18@ornek.test');
  ilan := test.make_listing(umay, '{"address_text": "Çayırlı köyü, caminin arkası", "lat": 40.123456, "lng": 41.654321}');

  -- Askıdaki üye hesabını kapatamaz; ekran bunu dosyaları silmeden önce öğrenir
  perform test.login(yonetici);
  perform public.admin_set_suspended(tuna, true, 'İnceleme sürüyor');
  perform test.login(tuna);
  perform test.raises('select public.check_account_closing()', 'account_under_review', 'askıda: önceden söyler');
  perform test.raises($q$select public.delete_my_account('Hesabımı sil')$q$, 'account_under_review', 'askıda: silinmez');
  perform test.login(yonetici);
  perform public.admin_set_suspended(tuna, false);

  -- Süren uyuşmazlık iki tarafı da tutar
  perform test.login(tuna);
  d := (public.open_dispute(jsonb_build_object('listing_ref', ilan, 'reason', 'not_delivered', 'description', 'Hayvan teslim edilmedi')) ->> 'id')::uuid;
  perform test.raises('select public.check_account_closing()', 'open_dispute', 'açan taraf');
  perform test.login(umay);
  perform test.raises($q$select public.delete_my_account('Hesabımı sil')$q$, 'open_dispute', 'karşı taraf');
  perform test.login(tuna);
  perform public.close_dispute(d);

  -- Kurumunda başka üye olan sahip de önce devretmelidir
  perform test.login(lale);
  perform public.save_organization('{"name": "Lale Çiftliği", "type": "farm"}');
  v := public.invite_member('{"email": "umay18@ornek.test", "name": "Umay Can", "role": "viewer"}');
  perform test.login(umay);
  perform public.respond_invite((v ->> 'token')::uuid, true);
  perform test.login(lale);
  perform test.raises('select public.check_account_closing()', 'organization_has_members', 'kurumunda üye var');

  -- Kapanınca kabul edilmiş davetteki ad / e-posta, ilandaki adres ve tam konum, profildeki yer silinir
  perform test.login(umay);
  perform test.no_raise('select public.check_account_closing()', 'engel kalmadı');
  perform public.delete_my_account('Hesabımı sil');
  perform test.logout();
  perform test.row_count($q$select 1 from public.organization_invites where email = 'umay18@ornek.test'$q$, 0, 'davetteki ad ve e-posta silindi');
  perform test.eq((select concat_ws('|', address_text, lat, lng) from public.listings where id = ilan), '40.12|41.65', 'açık adres ve tam konum silindi');
  perform test.ok((select province_id is null and district_id is null from public.profiles where id = umay), 'profildeki yer silindi');
end $$;
rollback;
