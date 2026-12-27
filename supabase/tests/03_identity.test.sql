-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 01-03 — Yardımcılar, konum, kimlik
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid; veli uuid; ekip uuid;
  v jsonb; v_id uuid;
begin
  -- Türkçe normalleştirme ve slug
  perform test.eq(private.tr_normalize('  İĞDIR  Çiçek ŞÖLENİ '), 'igdir cicek soleni', 'tr_normalize');
  perform test.eq(private.slugify('Satılık Simental Düve!'), 'satilik-simental-duve', 'slugify');
  perform test.eq((select count(*) from public.provinces), 81::bigint, '81 il');
  perform test.eq((select count(*) from public.districts), 973::bigint, '973 ilçe');
  perform test.eq(public.nearest_place(39.905, 41.27) ->> 'province_name', 'Erzurum', 'en yakın il');
  perform test.eq(public.nearest_place(40.55, 41.99) ->> 'district_name', 'Oltu', 'il merkezi uzak olsa da doğru ilçe bulunur');
  perform test.eq((select count(*) from public.districts where lat is null), 0::bigint, 'bütün ilçelerin koordinatı var');

  -- Kayıt: profil + özel kayıt açılır
  ali := test.make_user('producer', 'Ali Kaya', null, '905321112233');
  veli := test.make_user('vet', 'Veli Can');
  ekip := test.make_staff();
  perform test.eq((select display_name from public.profiles where id = ali), 'Ali K.', 'görünen ad kısaltılır');
  perform test.eq((select phone_verified from public.profiles where id = ali), true, 'telefon rozeti');
  perform test.ok((select kvkk_consent_at from public.profile_private where user_id = ali) is not null, 'KVKK onayı');

  -- Doğrudan tablo erişimi kapalı
  perform test.login(ali);
  perform test.raises('select * from public.profiles', 'permission denied%', 'profiles kapalı');
  perform test.raises('select * from public.profile_private', 'permission denied%', 'profile_private kapalı');
  perform test.raises('select * from private.staff', 'permission denied%', 'staff kapalı');
  perform test.raises('select private.close_account(auth.uid())', 'permission denied%', 'private işlev kapalı');

  -- Hesap
  v := public.my_account();
  perform test.eq(v #>> '{account,phone}', '+905321112233', 'telefonum');
  perform test.eq((v ->> 'is_staff')::boolean, false, 'personel değil');
  v := public.update_my_profile('{"display_name": "Kaya Çiftliği", "bio": "Simental yetiştiriyoruz", "province_id": 25, "district_id": 1550}');
  perform test.eq(v #>> '{profile,display_name}', 'Kaya Çiftliği', 'ad güncellendi');
  perform test.eq(v #>> '{profile,place,district_name}', 'Oltu', 'ilçe güncellendi');
  v := public.update_my_profile('{"bio": null}');
  perform test.eq(v #>> '{profile,display_name}', 'Kaya Çiftliği', 'gelmeyen alan değişmez');
  perform test.ok(v #>> '{profile,bio}' is null, 'bio silindi');
  perform test.raises($q$select public.update_my_profile('{"province_id": 25, "district_id": 1757}')$q$, 'invalid_place', 'ilçe başka ilden olamaz');
  perform test.raises(format($q$select public.update_my_profile('{"avatar_path": "%s/a.jpg"}')$q$, veli), 'invalid_file_path', 'başkasının klasörü');
  perform test.no_raise(format($q$select public.update_my_profile('{"avatar_path": "%s/a.jpg"}')$q$, ali), 'kendi klasörü');
  v := public.update_my_settings('{"notify_price_drops": false, "show_phone_on_listings": true}');
  perform test.eq((v #>> '{account,notify_price_drops}')::boolean, false, 'bildirim ayarı');

  -- Herkese açık profilde kişisel veri yok
  perform test.login_anon();
  v := public.get_public_profile(ali);
  perform test.ok(v::text not like '%5321112233%' and v::text not like '%@%', 'telefon / e-posta sızmaz');
  perform test.raises('select public.my_account()', 'permission denied%', 'ziyaretçi hesap göremez');

  -- Doğrulama
  perform test.login(veli);
  perform test.raises($q$select public.submit_verification('{"type": "vet_diploma"}')$q$, 'missing_field', 'belge zorunlu');
  v := public.submit_verification(jsonb_build_object('type', 'vet_diploma', 'document_path', veli || '/diploma.pdf'));
  v_id := (v ->> 'id')::uuid;
  perform test.raises(format($q$select public.submit_verification('{"type": "vet_diploma", "document_path": "%s/b.pdf"}')$q$, veli), 'already_pending', 'ikinci başvuru');
  perform test.raises(format('select public.review_verification(%L, true)', v_id), 'forbidden', 'üye onaylayamaz');
  perform test.login(ekip);
  perform test.eq((public.list_verification_requests() ->> 'total')::int, 1, 'kuyrukta 1 başvuru');
  perform test.raises(format('select public.review_verification(%L, false)', v_id), 'missing_field', 'ret gerekçesi zorunlu');
  v := public.review_verification(v_id, true);
  perform test.eq(v ->> 'status', 'approved', 'onaylandı');
  perform test.login(veli);
  perform test.eq((public.my_account() #>> '{profile,vet_verified}')::boolean, true, 'veteriner rozeti');
  perform test.eq((select x ->> 'status' from jsonb_array_elements(public.my_verifications()) x where x ->> 'type' = 'vet_diploma'), 'approved', 'durumum');
  perform test.eq(public.unread_notification_count(), 1, 'onay bildirimi');

  -- Belge silme (KVKK): dosya her zaman, kayıttaki yol inceleme bitince silinir
  perform test.logout();
  insert into storage.objects (bucket_id, name, owner) values ('verification-docs', veli || '/diploma.pdf', veli);
  perform test.login(ali);
  -- Depolama API'si silerken bu ayarı açar; gerçek sunucu onsuz silmeyi reddeder.
  perform set_config('storage.allow_delete_query', 'true', true);
  delete from storage.objects where bucket_id = 'verification-docs';
  perform test.login(veli);
  perform test.row_count('select 1 from storage.objects', 1, 'başkasının belgesini silemez');
  perform test.eq((select x ->> 'document_path' from jsonb_array_elements(public.my_verifications()) x where x ->> 'type' = 'vet_diploma'), veli || '/diploma.pdf', 'belge yolu');
  delete from storage.objects where bucket_id = 'verification-docs';
  perform test.row_count('select 1 from storage.objects', 0, 'kendi belgesini siler');
  perform public.forget_verification_document('vet_diploma');
  v := (select x from jsonb_array_elements(public.my_verifications()) x where x ->> 'type' = 'vet_diploma');
  perform test.ok(v ->> 'document_path' is null, 'belge unutuldu');
  perform test.eq(v ->> 'status', 'approved', 'rozeti duruyor');
  perform public.submit_verification(jsonb_build_object('type', 'identity', 'document_path', veli || '/k.jpg'));
  perform public.forget_verification_document('identity');
  perform test.logout();
  perform test.eq((select document_path from public.verification_requests where user_id = veli and type = 'identity'), veli || '/k.jpg', 'incelemedeki belgenin yolu silinmez');
  perform test.login(veli);

  -- Engelleme
  perform public.block_user(ali);
  perform test.eq(jsonb_array_length(public.my_blocked_users()), 1, 'engelledi');
  perform public.block_user(ali, false);
  perform test.eq(jsonb_array_length(public.my_blocked_users()), 0, 'engel kalktı');

  -- Hesap kapatma
  perform test.login(ali);
  perform test.raises($q$select public.delete_my_account('sil')$q$, 'invalid_confirm', 'onay metni');
  perform public.delete_my_account('Hesabımı sil');
  perform test.logout();
  perform test.eq((select display_name from public.profiles where id = ali), 'Ayrılmış üye', 'anonimleşti');
  perform test.ok((select phone from public.profile_private where user_id = ali) is null, 'telefon silindi');
  perform test.ok((select phone from auth.users where id = ali) is null, 'giriş bilgisi silindi');
  perform test.login(ali);
  perform test.raises($q$select public.update_my_profile('{"bio": "x"}')$q$, 'auth_required', 'kapalı hesap işlem yapamaz');
end $$;
rollback;

-- ── 102: konum, ekip adı taklidi, onaylı ad, belge yolları, doğrulamayı geri alma ──
begin;
do $$
declare
  yonetici uuid; ekip uuid; ada uuid; ece uuid; uye uuid; v jsonb; ad text;
begin
  perform test.logout();
  yonetici := test.make_staff('admin');
  ekip := test.make_staff();
  ada := test.make_user('producer', 'Ada Güneş', null, null, '{"district_id": "1550"}');
  ece := test.make_user('vet', 'Ece Tan');

  -- Konum: nokta seçilmediyse ilçe merkezi; haritadan gelen 14-15 ondalıklı nokta da kabul edilir
  perform test.login(ada);
  v := public.my_account() -> 'profile';
  perform test.eq((v ->> 'lat')::float8, (select d.lat::float8 from public.districts d where d.id = 1550), 'nokta yoksa ilçe merkezi');
  v := public.update_my_profile('{"lat": 40.544123456789012, "lng": 41.987654321098765}') -> 'profile';
  perform test.eq(round((v ->> 'lat')::numeric, 6), 40.544123, 'haritadan gelen uzun koordinat');

  -- Ekip adı taklit edilemez: görünmez harf, özel boşluk, karışık alfabe
  foreach ad in array array['TarımHayat Destek', 'TARIM-HAYAT', ' Destek Ekibi ', 'Yönetici', 'Tar1mHayat', 'Tarım·Hayat', 'T a r ı m H a y a t',
                            'TarımHayát', 'Tarırnhayat'] loop
    perform test.raises(format('select public.update_my_profile(%L)', jsonb_build_object('display_name', ad)), 'invalid_display_name', 'kapalı ad: ' || ad);
  end loop;
  foreach ad in array array['Tar\u0131m\u200bHayat', 'Tar\u0131m\u00a0Hayat', 'Des\u2060tek', 'T\u0430r\u0131mHayat', 'D\u03b5stek'] loop
    perform test.raises(format('select public.update_my_profile(%L)', format('{"display_name": "%s"}', ad)), 'invalid_display_name', 'taklit ad: ' || ad);
  end loop;
  perform test.logout();
  foreach ad in array array['✓ Destek Ekibi.', 'Müşteri Hizmetleri', 'Site Yönetimi', 'Admin1', 'Yardım Merkezi', U&'\FF34\FF41\FF52\0131\FF4D\FF28\FF41\FF59\FF41\FF54',
                            'TarımHayaat', 'TarimmHayat', 'Administrator', 'Müşteri Desteği', 'Üye Destek', 'Emanet Destek Uzmanı'] loop
    perform test.ok(private.reserved_name(ad), 'ekip adına benziyor: ' || ad);
  end loop;
  foreach ad in array array['Destekçi Tarım', 'Hayat Çiftliği', 'Иван Петров', 'Агро Trade Ltd', 'Ω Tarım', 'Tarım Güven', 'Yardımcı Ali',
                            'Tarım Hayvancılık', 'Tarım Haydar', 'Destek Çiftliği', 'Müşteri Çiftliği', 'Hayati Tarımcı'] loop
    perform test.ok(not private.reserved_name(ad), 'olağan ad açık: ' || ad);
  end loop;
  perform test.login(ekip);
  perform test.eq(public.update_my_profile('{"display_name": "TarımHayat Destek"}') #>> '{profile,display_name}', 'TarımHayat Destek', 'ekip üyesi kullanabilir');

  -- Kayıt: kapalı ad yerine olağan ad yazılır (üye onu değiştirmeden kaydedebilir); çok uzun ad kaydı engellemez
  perform test.logout();
  uye := test.make_user('producer', 'Can Ak', null, null, '{"display_name": "TarımHayat Destek"}');
  perform test.eq((select display_name from public.profiles where id = uye), 'TarımHayat Üyesi', 'kayıtta kapalı ad');
  perform test.login(uye);
  perform test.no_raise($q$select public.update_my_profile('{"display_name": "TarımHayat Üyesi", "bio": "x"}')$q$, 'değişmeyen ad kaydı engellemez');
  perform test.logout();
  uye := test.make_user('producer', repeat('a', 79));
  perform test.eq((select char_length(display_name) from public.profiles where id = uye), 60, '79 harfli adla kayıt');

  -- Reddedilen belge de "belgelerimi sil" listesindedir
  perform test.login(ada);
  uye := (public.submit_verification(jsonb_build_object('type', 'identity', 'document_path', ada || '/1.jpg')) ->> 'id')::uuid;
  perform test.login(ekip);
  perform public.review_verification(uye, false, 'Okunmuyor');
  perform test.login(ada);
  uye := (public.submit_verification(jsonb_build_object('type', 'identity', 'document_path', ada || '/2.jpg')) ->> 'id')::uuid;
  perform test.login(ekip);
  perform public.review_verification(uye, true);
  perform test.login(ada);
  v := (select x from jsonb_array_elements(public.my_verifications()) x where x ->> 'type' = 'identity');
  perform test.ok(v -> 'document_paths' @> jsonb_build_array(ada || '/1.jpg', ada || '/2.jpg'), 'reddedilen belgenin yolu da döner');

  -- Kimliği onaylı üyenin adı kilitlidir (harf büyüklüğü düzeltilebilir)
  perform test.raises($q$select public.update_my_profile('{"full_name": "Başka Biri"}')$q$, 'name_locked', 'onaylı ad değişmez');
  perform test.no_raise($q$select public.update_my_profile('{"full_name": "ADA GÜNEŞ"}')$q$, 'aynı ad');
  -- Rozetin yanında görünen ad da onaylanan adın bir sözcüğünü taşır
  perform test.raises($q$select public.update_my_profile('{"display_name": "Prof. Dr. Mehmet Öz"}')$q$, 'name_locked', 'görünen ad başkasının adı olamaz');
  perform test.no_raise($q$select public.update_my_profile('{"display_name": "Güneş Çiftliği"}')$q$, 'soyadı geçen görünen ad');

  -- Moderatör kendi başvurusunu onaylayamaz
  perform test.login(ekip);
  uye := (public.submit_verification(jsonb_build_object('type', 'cks', 'document_path', ekip || '/1.pdf')) ->> 'id')::uuid;
  perform test.raises(format('select public.review_verification(%L, true)', uye), 'forbidden', 'moderatör kendi başvurusunu onaylayamaz');
  perform test.login(yonetici);
  perform test.no_raise(format('select public.review_verification(%L, true)', uye), 'yönetici onaylar');

  -- Doğrulamayı yalnızca yönetici, gerekçesiyle geri alır
  perform test.login(ekip);
  perform test.raises(format($q$select public.revoke_verification(%L, 'identity', 'Sahte belge')$q$, ada), 'forbidden', 'moderatör geri alamaz');
  perform test.login(yonetici);
  perform test.raises(format($q$select public.revoke_verification(%L, 'identity', ' ')$q$, ada), 'missing_field', 'gerekçe zorunlu');
  perform public.revoke_verification(ada, 'identity', 'Belge sahte çıktı.');
  perform test.eq((public.get_public_profile(ada) ->> 'identity_verified')::boolean, false, 'rozet geri alındı');
  perform test.raises(format($q$select public.revoke_verification(%L, 'identity', 'Belge sahte')$q$, ada), 'not_found', 'ikinci kez geri alınmaz');
  perform test.login(ada);
  perform test.eq(public.list_notifications() #>> '{items,0,body}', 'Belge sahte çıktı.', 'üye nedenini öğrenir');
  -- Öbür mesleki belgesi duran üyenin "profesyonel" rozeti kalır
  perform test.logout();
  insert into public.verification_requests (user_id, type, status) values (ece, 'vet_diploma', 'approved'), (ece, 'company', 'approved');
  update public.profiles set vet_verified = true, professional_verified = true where id = ece;
  perform test.login(yonetici);
  perform public.revoke_verification(ece, 'vet_diploma', 'Diploma geçersiz');
  perform test.eq((select array[p.vet_verified, p.professional_verified] from (select (x ->> 'vet_verified')::boolean as vet_verified, (x ->> 'professional_verified')::boolean as professional_verified
                   from public.get_public_profile(ece) x) p), array[false, true], 'işletme belgesi duruyor');
  perform public.revoke_verification(ece, 'company', 'Belge geçersiz');
  perform test.eq((public.get_public_profile(ece) ->> 'professional_verified')::boolean, false, 'son belge de gidince rozet düşer');

  -- Askıdaki üyenin herkese açık profili bunu söyler
  perform test.eq((public.get_public_profile(ece) ->> 'is_suspended')::boolean, false, 'askıda değil');
  perform public.admin_set_suspended(ece, true, 'Deneme');
  perform test.login_anon();
  perform test.eq((public.get_public_profile(ece) ->> 'is_suspended')::boolean, true, 'askıda');
end $$;
rollback;
