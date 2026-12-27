-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 16 — Kurumsal panel
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  sahip uuid := test.make_user('enterprise', 'Mehmet Yılmaz', 'mehmet@ornek.test');
  zeynep uuid := test.make_user('producer', 'Zeynep Kara', 'zeynep@ornek.test');
  emre uuid := test.make_user('producer', 'Emre Doğan', 'emre@ornek.test');
  yabanci uuid := test.make_user('producer', 'Yabancı Kişi');
  v jsonb; ilan uuid; jeton uuid; jeton2 uuid; is_no uuid;
begin
  ilan := test.make_listing(sahip);
  perform test.login(sahip);
  perform test.ok(public.my_organization() is null, 'henüz kurum yok');
  perform test.raises($q$select public.invite_member('{"email": "a@b.co"}')$q$, 'no_organization', 'kurumsuz davet olmaz');
  v := public.save_organization('{"name": "Yılmaz Çiftliği", "type": "farm", "province_id": 25, "district_id": 1550}');
  perform test.eq(v ->> 'my_role', 'owner', 'sahip');
  perform test.eq((v #>> '{stats,live_listings}')::int, 1, 'mevcut ilan kuruma bağlandı');
  v := public.save_organization('{"description": "Süt sığırcılığı"}');
  perform test.eq(v ->> 'name', 'Yılmaz Çiftliği', 'gelmeyen alan korunur');

  -- Davet
  perform test.raises($q$select public.invite_member('{"email": "bozuk"}')$q$, 'invalid_email', 'e-posta denetimi');
  v := public.invite_member('{"email": "Zeynep@ornek.test", "name": "Zeynep", "role": "editor"}');
  jeton := (v ->> 'token')::uuid;
  perform test.eq((v ->> 'notified')::boolean, true, 'kayıtlı üyeye bildirim');
  jeton2 := (public.invite_member('{"email": "emre@ornek.test", "role": "viewer"}') ->> 'token')::uuid;
  perform test.eq(jsonb_array_length(public.my_organization() -> 'invites'), 2, 'bekleyen davetler');
  perform test.login_anon();
  perform test.eq(public.get_invite(jeton) ->> 'organization_name', 'Yılmaz Çiftliği', 'davet sayfası');
  perform test.login(zeynep);
  perform test.raises(format($q$select public.update_listing(%L, '{"price": 1}')$q$, ilan), 'not_found', 'üye olmadan düzenleyemez');
  v := public.respond_invite(jeton, true);
  perform test.eq(v ->> 'my_role', 'editor', 'katıldı');
  perform test.eq(jsonb_array_length(v -> 'invites'), 0, 'editör davetleri göremez');
  perform test.raises(format('select public.respond_invite(%L, true)', jeton), 'invite_invalid', 'davet tek kullanımlık');
  perform test.raises($q$select public.invite_member('{"email": "x@y.co"}')$q$, 'forbidden', 'editör davet edemez');

  -- Editör kurumun ilanını düzenler, izleyici düzenleyemez
  v := public.update_listing(ilan, '{"price": 84000}');
  perform test.eq((v ->> 'price')::numeric, 84000.00, 'editör düzenledi');
  perform test.eq((v ->> 'is_owner')::boolean, false, 'sahibi değil');
  perform test.eq((v ->> 'can_edit')::boolean, true, 'düzenleyebilir');
  perform test.login(emre);
  perform public.respond_invite(jeton2, true);
  perform test.raises(format($q$select public.update_listing(%L, '{"price": 1}')$q$, ilan), 'not_found', 'izleyici düzenleyemez');
  perform test.raises($q$select public.import_listings('{"file_name": "a.csv", "total_rows": 1, "rows": [{}]}')$q$, 'forbidden', 'izleyici yükleyemez');

  -- Toplu yükleme
  perform test.login(zeynep);
  v := public.import_listings('{"file_name": "stok.xlsx", "total_rows": 4, "kind": "animal", "rows": [
    {"row": 2, "title": "Satılık Simental düve", "price": "85000", "province": "ERZURUM", "district": "Oltu", "price_unit": "per_head"},
    {"row": 3, "title": "Yonca balyası", "price": "180", "province": "Konya", "kind": "feed", "price_unit": "per_bale"},
    {"row": 4, "title": "Kısa", "price": "10", "province": "Mars"}]}');
  is_no := (v ->> 'id')::uuid;
  perform test.eq((v ->> 'imported_count')::int, 2, 'iki satır alındı: ' || (v ->> 'errors'));
  perform test.eq(v #>> '{errors,0,message}', 'İl bulunamadı.', 'hata satırı');
  perform test.eq((v ->> 'done')::boolean, false, 'dosya bitmedi');
  v := public.import_listings(jsonb_build_object('job_id', is_no, 'rows', '[{"row": 5, "title": "abc", "province": "Ankara"}]'::jsonb));
  perform test.eq((v ->> 'done')::boolean, true, 'dosya tamam');
  perform test.eq((v ->> 'failed_count')::int, 2, 'iki hatalı');
  perform test.raises(format('select public.import_listings(%L)', jsonb_build_object('job_id', is_no, 'rows', '[{"title": "fazla satır"}]'::jsonb)), 'not_found', 'fazla satır olmaz');
  v := public.my_listings('waiting');
  perform test.eq((v ->> 'total')::int, 2, 'taslaklar');
  perform test.eq(v #>> '{items,0,status}', 'draft', 'yayına girmez');

  -- Yetki değişimi ve ayrılma
  perform test.login(sahip);
  perform public.set_member_role(zeynep, 'admin');
  perform test.raises(format('select public.set_member_role(%L, %L)', sahip, 'viewer'), 'invalid_role', 'sahip değişmez');

  -- Devir: yalnızca sahip, yalnızca ekip üyesine
  perform test.raises(format('select public.transfer_organization(%L)', yabanci), 'not_found', 'yabancıya devredilmez');
  perform test.raises(format('select public.transfer_organization(%L)', sahip), 'invalid_role', 'kendine devredilmez');
  v := public.transfer_organization(zeynep);
  perform test.eq(v ->> 'my_role', 'admin', 'eski sahip yönetici');
  perform test.raises('select public.close_organization()', 'forbidden', 'eski sahip kapatamaz');
  perform test.raises(format('select public.transfer_organization(%L)', emre), 'forbidden', 'eski sahip devredemez');
  perform test.login(zeynep);
  perform test.eq(public.my_organization() ->> 'my_role', 'owner', 'yeni sahip');
  perform test.eq(public.list_notifications() #>> '{items,0,type}', 'org.transferred', 'devir bildirimi');
  perform test.raises(format('select public.remove_member(%L)', zeynep), 'invalid_role', 'yeni sahip ayrılamaz');
  perform public.transfer_organization(sahip);

  perform public.remove_member(emre);
  perform test.eq((public.my_organization() #>> '{stats,member_count}')::int, 2, 'emre çıkarıldı');
  perform test.logout();
  perform test.eq((select count(*)::int from public.listings where owner_id = zeynep and organization_id is not null), 2, 'zeynep''in taslakları kurumda');
  perform test.login(zeynep);
  perform public.remove_member(zeynep);
  perform test.ok(public.my_organization() is null, 'ayrıldı');
  perform test.eq((public.my_listings('waiting') ->> 'total')::int, 2, 'ilanları kendisinde kaldı');
  perform test.logout();
  perform test.eq((select count(*)::int from public.listings where owner_id = zeynep and organization_id is not null), 0, 'kurumun yönetiminden çıktı');
  perform test.login(sahip);
  perform test.raises(format('select public.remove_member(%L)', sahip), 'invalid_role', 'sahip ayrılamaz');
  -- Satış istatistiği
  perform public.set_listing_status(ilan, 'sold');
  perform test.eq((public.my_organization() #>> '{stats,monthly_sales}')::numeric, 84000.00, 'aylık satış');
  perform test.eq((public.my_organization() #>> '{stats,live_listings}')::int, 0, 'yayından çıktı');
  perform test.login(yabanci);
  perform test.ok(public.my_organization() is null, 'yabancı');
  perform test.raises('select public.close_organization()', 'no_organization', 'kurumu olmayan kapatamaz');

  -- Kapatma: ekip ayrılır, davetler düşer, ilanlar sahiplerinde kalır; yeni kurum açılabilir
  perform test.login(sahip);
  jeton := (public.invite_member('{"email": "yabanci@ornek.test", "role": "viewer"}') ->> 'token')::uuid;
  jeton2 := (public.invite_member('{"email": "emre@ornek.test", "role": "viewer"}') ->> 'token')::uuid;
  perform test.login(emre);
  perform public.respond_invite(jeton2, true);
  perform test.login(sahip);
  perform public.close_organization();
  perform test.ok(public.my_organization() is null, 'kapandı');
  perform test.eq((public.my_listings('closed') ->> 'total')::int, 1, 'ilanı duruyor');
  perform test.login(emre);
  perform test.ok(public.my_organization() is null, 'üye de ayrıldı');
  perform test.eq(public.list_notifications() #>> '{items,0,type}', 'org.closed', 'kapanış bildirimi');
  perform test.login(yabanci);
  perform test.raises(format('select public.respond_invite(%L, true)', jeton), 'invite_invalid', 'kapanan kurumun daveti geçmez');
  perform test.login(sahip);
  perform test.eq(public.save_organization('{"name": "Yeni Çiftlik", "type": "farm"}') ->> 'my_role', 'owner', 'yeniden açabilir');
end $$;
rollback;

-- ── 102, 104, 105: yönetici yetkisi, kurum adı ve onayı, ekipçe düzenleme, yükleme sınırı ──
begin;
do $$
declare
  sahip uuid; yon1 uuid; yon2 uuid; ed uuid; ekip uuid;
  ilan uuid; v jsonb; x uuid; r text;
begin
  perform test.logout();
  sahip := test.make_user('enterprise', 'Hakan Öz', 'hakan16@ornek.test');
  yon1 := test.make_user('producer', 'Yonca Öz', 'yonca16@ornek.test');
  yon2 := test.make_user('producer', 'Yaman Öz', 'yaman16@ornek.test');
  ed := test.make_user('producer', 'Eda Öz', 'eda16@ornek.test');
  ekip := test.make_staff();

  -- Kurum adı ekibi taklit edemez
  perform test.login(sahip);
  perform test.raises($q$select public.save_organization('{"name": "TarımHayat Resmî", "type": "farm"}')$q$, 'invalid_name', 'ekip adı');
  perform test.raises($q$select public.save_organization('{"name": "Tar\u0131m\u200b Hayat", "type": "farm"}')$q$, 'invalid_name', 'görünmez harfli ekip adı');
  -- İşletme onayı belgedeki kurum içindir: kurum açılınca ve adı değişince başvuru yeniden incelemeye döner
  x := (public.submit_verification(jsonb_build_object('type', 'company', 'document_path', sahip || '/belge.pdf')) ->> 'id')::uuid;
  perform test.login(ekip);
  perform public.review_verification(x, true);
  perform test.login(sahip);
  perform test.eq((public.save_organization('{"name": "Öz Tarım", "type": "farm"}') ->> 'verified')::boolean, false, 'kurum onaysız açılır');
  perform test.login(ekip);
  perform test.raises(format('select public.review_verification(%L, true)', x), 'not_found', 'eski ekrandan onay verilmez');
  v := public.list_verification_requests() #> '{items,0}';
  perform test.eq(v #>> '{user,organization_name}', 'Öz Tarım', 'ekip kurumun adını görür');
  perform test.eq((v #>> '{user,professional_verified}')::boolean, false, 'rozet incelemede görünmez');
  perform public.review_verification((v ->> 'id')::uuid, true);
  perform test.login(sahip);
  perform test.eq((public.save_organization('{"name": "ÖZ TARIM", "description": "Süt"}') ->> 'verified')::boolean, true, 'aynı ad onayı düşürmez');
  perform test.eq((public.save_organization('{"name": ""}') ->> 'verified')::boolean, true, 'boş ad onayı düşürmez');
  perform test.eq((public.save_organization('{"name": "Bambaşka Holding"}') ->> 'verified')::boolean, false, 'ad değişince onay düşer');
  perform test.eq((select y ->> 'status' from jsonb_array_elements(public.my_verifications()) y where y ->> 'type' = 'company'), 'pending', 'belge yeniden incelenir');
  -- Kapatıp başka adla açmak onayı taşımaz; belgesini silen üye yeniden gönderir
  perform test.login(ekip);
  perform public.review_verification((public.list_verification_requests() #>> '{items,0,id}')::uuid, true);
  perform test.login(sahip);
  perform public.forget_verification_document('company');
  perform public.close_organization();
  perform test.eq((public.save_organization('{"name": "Yepyeni Banka", "type": "farm"}') ->> 'verified')::boolean, false, 'yeni kurum onaysız açılır');
  perform test.eq((select y ->> 'status' from jsonb_array_elements(public.my_verifications()) y where y ->> 'type' = 'company'), 'rejected', 'belge yeniden istenir');
  perform test.no_raise(format('select public.submit_verification(%L)', jsonb_build_object('type', 'company', 'document_path', sahip || '/yeni.pdf')), 'belge yeniden gönderilir');

  foreach x in array array[yon1, yon2, ed] loop
    perform test.login(sahip);
    v := public.invite_member(jsonb_build_object('email', (select case x when yon1 then 'yonca16' when yon2 then 'yaman16' else 'eda16' end) || '@ornek.test',
                                                 'role', case when x = ed then 'editor' else 'admin' end));
    perform test.login(x);
    perform public.respond_invite((v ->> 'token')::uuid, true);
  end loop;

  -- Yönetici başka yöneticiyi düşüremez, çıkaramaz; öbür üyeleri yönetir. Sahip hepsini yapar.
  perform test.login(yon1);
  perform test.raises(format($q$select public.set_member_role(%L, 'viewer')$q$, yon2), 'forbidden', 'yönetici yöneticiyi düşüremez');
  perform test.raises(format('select public.remove_member(%L)', yon2), 'forbidden', 'yönetici yöneticiyi çıkaramaz');
  perform test.no_raise(format($q$select public.set_member_role(%L, 'viewer')$q$, ed), 'yönetici izleyici yapabilir');
  perform test.no_raise(format($q$select public.set_member_role(%L, 'editor')$q$, ed), 'yönetici editör yapabilir');
  perform test.login(sahip);
  perform public.set_member_role(yon2, 'viewer');
  perform public.remove_member(yon2);

  -- Editörün eklediği fotoğraf, sahibinin kaydetmesini engellemez; editör arşivdeki ilanı görür
  ilan := test.make_listing(sahip, jsonb_build_object('photos', jsonb_build_array(jsonb_build_object('path', sahip || '/1.jpg'))));
  perform test.login(ed);
  perform public.update_listing(ilan, jsonb_build_object('photos', jsonb_build_array(jsonb_build_object('path', sahip || '/1.jpg'), jsonb_build_object('path', ed || '/2.jpg'))));
  perform test.login(sahip);
  v := public.update_listing(ilan, jsonb_build_object('photos', jsonb_build_array(jsonb_build_object('path', ed || '/2.jpg'), jsonb_build_object('path', sahip || '/1.jpg'))));
  perform test.eq(v ->> 'cover_path', ed || '/2.jpg', 'ekip arkadaşının fotoğrafı korunur');
  perform test.raises(format('select public.update_listing(%L, %L)', ilan, jsonb_build_object('photos', jsonb_build_array(jsonb_build_object('path', ed || '/yabanci.jpg')))),
                      'invalid_file_path', 'ilanda olmayan yabancı dosya eklenemez');
  perform public.set_listing_status(ilan, 'archived');
  perform test.login(ed);
  perform test.eq(public.get_listing(ilan::text) ->> 'status', 'archived', 'editör arşivdeki ilanı görür');
  perform test.login(yon2);
  perform test.raises(format('select public.get_listing(%L)', ilan), 'not_found', 'ekipten çıkan göremez');

  -- Askıdaki üyenin ilanını ekip arkadaşı da yayınlayamaz
  perform test.logout();
  update public.profiles set is_suspended = true where id = sahip;
  perform test.login(ed);
  perform test.raises(format($q$select public.set_listing_status(%L, 'pending')$q$, ilan), 'account_suspended', 'askıdakinin ilanı yayınlanmaz');
  perform test.logout();
  update public.profiles set is_suspended = false where id = sahip;

  -- Toplu yükleme sınırı bildirilen değil işlenen satırı sayar; kurum değiştirmek sınırı sıfırlamaz
  r := '{"title": "Satılık Simental düve", "price": "85000", "province": "Erzurum"}';
  update private.app_settings set value = '3' where key = 'import_daily_rows';
  update private.app_settings set value = '2' where key = 'listing_daily_limit_enterprise';
  perform test.login(ed);
  perform test.eq((public.import_listings(format('{"file_name": "a.csv", "total_rows": 900, "rows": [%s, %s]}', r, r)::jsonb) ->> 'imported_count')::int, 2, 'yarım kalan büyük dosya');
  perform test.raises(format('select public.import_listings(%L)', format('{"file_name": "b.csv", "total_rows": 2, "rows": [%s, %s]}', r, r)), 'rate_limited', 'işlenen satır sınırı');
  perform test.eq((public.import_listings(format('{"file_name": "b.csv", "total_rows": 1, "rows": [%s]}', r)::jsonb) ->> 'imported_count')::int, 1, 'sınıra kadar yüklenir');
  perform test.no_raise($q$select public.create_listing('{"kind": "other", "title": "Tek tek girilen ilan", "province_id": 25}')$q$, 'yüklenen taslaklar günlük ilan sınırına sayılmaz');
  perform test.no_raise($q$select public.create_listing('{"kind": "other", "title": "İkinci tek ilan", "province_id": 25}')$q$, 'sınıra kadar');
  perform test.raises($q$select public.create_listing('{"kind": "other", "title": "Üçüncü tek ilan", "province_id": 25}')$q$, 'listing_daily_limit', 'yarım kalan yükleme elle girilen ilanın sınırını kaldırmaz');
  perform public.remove_member(ed);
  perform public.save_organization('{"name": "Eda Çiftliği", "type": "farm"}');
  perform test.raises(format('select public.import_listings(%L)', format('{"file_name": "c.csv", "total_rows": 1, "rows": [%s]}', r)), 'rate_limited', 'yeni kurum sınırı sıfırlamaz');
  perform test.logout();
  update public.import_jobs set created_at = now() - interval '25 hours' where user_id = ed;
  perform test.login(ed);
  perform test.raises(format('select public.import_listings(%L)', format('{"file_name": "c.csv", "total_rows": 1, "rows": [%s]}', r)), 'rate_limited', 'dün açılan yüklemeye bugün işlenen satırlar da sayılır');

  -- Devredilen kurumun onayı düşer: onay, belgeyi veren sahibindir
  perform test.login(ekip);
  perform public.review_verification((select (y ->> 'id')::uuid from jsonb_array_elements(public.list_verification_requests() -> 'items') y where y #>> '{user,id}' = sahip::text), true);
  perform test.login(sahip);
  perform test.eq((public.my_organization() ->> 'verified')::boolean, true, 'belge onaylandı');
  perform test.eq((public.transfer_organization(yon1) ->> 'verified')::boolean, false, 'devredilen kurumun onayı düşer');
end $$;
rollback;
