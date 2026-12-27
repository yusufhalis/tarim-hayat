-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 05 — Platform
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  veli uuid := test.make_user('producer', 'Veli Can');
  v jsonb; i int;
  -- Gerçek sunucuda bu tablonun günlük bölümleri, Realtime'a ilk bağlantıda açılır;
  -- o zamana kadar yayın uyarı verip atlanır (dinleyen de yoktur).
  yayin bigint := (select case when c.relkind = 'r' or exists (select 1 from pg_inherits i where i.inhparent = c.oid) then 1 else 0 end
                   from pg_class c where c.oid = 'realtime.messages'::regclass);
begin
  -- Girdi okuyucular
  perform test.eq(private.arg_text('{"a": "  x "}', 'a', 'A', 5), 'x', 'arg_text kırpar');
  perform test.raises($q$select private.arg_text('{}', 'a', 'Ad', 5, true)$q$, 'missing_field', 'zorunlu alan');
  perform test.raises($q$select private.arg_num('{"a": "1e9"}', 'a', 'Sayı', 0, 5)$q$, 'invalid_a', 'bozuk sayı');
  perform test.raises($q$select private.arg_num('{"a": 9}', 'a', 'Sayı', 0, 5)$q$, 'invalid_a', 'aralık dışı');
  perform test.raises($q$select private.arg_date('{"a": "2026-13-45"}', 'a', 'Tarih')$q$, 'invalid_a', 'bozuk tarih');
  perform test.eq(private.arg_date('{"a": "2026-12-25T10:00:00Z"}', 'a', 'Tarih'), '2026-12-25'::date, 'tarih');
  perform test.raises($q$select private.arg_enum('{"a": "yok"}', 'a', 'Tür', 'public.gender')$q$, 'invalid_a', 'geçersiz enum');
  perform test.eq(private.arg_enums('{"a": ["female", "male"]}', 'a', 'Tür', 'public.gender'), array['female', 'male'], 'enum dizisi');
  perform test.raises(format($q$select private.check_own_path('%s/../x.jpg', %L)$q$, ali, ali), 'invalid_file_path', 'üst klasöre çıkamaz');

  -- Bildirim: tercih, tekillik, okundu
  perform test.ok(private.notify(ali, 'offers', 't', 'Yeni teklif', 'metin', '{"route": "/mesajlar"}', null, 'k1') is not null, 'bildirim');
  perform test.ok(private.notify(ali, 'offers', 't', 'Yeni teklif', null, '{}', null, 'k1') is null, 'aynı anahtar tekrar etmez');
  update public.profile_private set notify_offers = false where user_id = ali;
  perform test.ok(private.notify(ali, 'offers', 't', 'x') is null, 'kapalı konu');
  perform test.eq((select count(*) from realtime.messages where topic = 'user:' || ali), yayin, 'anlık yayın');
  perform test.login(ali);
  v := public.list_notifications();
  perform test.eq(jsonb_array_length(v -> 'items'), 1, 'listede');
  perform test.eq(v #>> '{items,0,route}', '/mesajlar', 'yol');
  perform test.eq(public.unread_notification_count(), 1, 'okunmamış');
  perform test.eq(public.mark_notifications_read(), 1, 'okundu');
  perform test.eq(public.unread_notification_count(), 0, 'okunmamış kalmadı');

  -- Gerçek zaman: yalnızca kendi kanalı
  perform set_config('realtime.topic', 'user:' || ali, true);
  perform test.row_count(format('select 1 from realtime.messages where topic = %L', 'user:' || ali), yayin, 'kendi kanalı');
  perform set_config('realtime.topic', 'user:' || veli, true);
  perform test.row_count('select 1 from realtime.messages', 0, 'başkasının kanalı');

  -- Tercihler
  perform public.set_my_pref('guven_listesi', '[0, 2]');
  perform test.eq(public.get_my_prefs() -> 'guven_listesi', '[0, 2]'::jsonb, 'tercih');
  perform public.set_my_pref('guven_listesi', null);
  perform test.eq(public.get_my_prefs(), '{}'::jsonb, 'tercih silindi');
  perform test.raises($q$select public.set_my_pref('Boş Anahtar', '1')$q$, 'invalid_payload', 'geçersiz anahtar');

  -- Depolama politikaları
  insert into storage.objects (bucket_id, name, owner) values ('listing-photos', ali || '/a.jpg', ali);
  perform test.raises(format($q$insert into storage.objects (bucket_id, name) values ('listing-photos', '%s/b.jpg')$q$, veli), '*', 'başkasının klasörüne yazamaz');
  perform test.raises($q$insert into storage.objects (bucket_id, name) values ('content-media', 'x.jpg')$q$, '*', 'içerik kovası personelin');
  perform test.login(veli);
  perform test.row_count('select 1 from storage.objects', 0, 'başkasının dosyasını listeleyemez');
  perform test.logout();

  -- İş çalıştırıcı
  perform private.run_job('maintain_partitions');
  perform test.ok((select last_error is null and duration_ms is not null from private.job_state where job = 'maintain_partitions'), 'iş kaydı');
  perform private.run_job('olmayan_is');
  perform test.ok((select last_error is not null from private.job_state where job = 'olmayan_is'), 'iş hatası kaydedilir');
  v := private.run_job('cleanup_platform');
  perform test.ok(v ? 'rate_limits', 'temizlik');

  -- Hız sınırı
  perform test.login(ali);
  perform test.logout();
  for i in 1..3 loop
    perform test.eq(private.hit_rate_limit(ali, 'dene', 3, interval '1 hour'), true, 'sınır içinde');
  end loop;
  perform test.eq(private.hit_rate_limit(ali, 'dene', 3, interval '1 hour'), false, 'sınır aşıldı');
end $$;
rollback;

-- ── 102: uzun ondalık ve günlük dosya sınırı ──
begin;
do $$
declare
  nil uuid; ela uuid; n integer;
  ekle constant text := 'insert into storage.objects (bucket_id, name, metadata) values (''listing-photos'', %L, ''{"size": %s}'')';
begin
  perform test.logout();
  nil := test.make_user('producer', 'Nil Su');
  ela := test.make_user('producer', 'Ela Ay');
  perform test.eq(private.arg_num('{"a": 41.987654321098765}', 'a', 'Boylam', -180, 180), 41.987654321098765, '15 ondalık hane');

  -- Sayı sınırı üye başınadır; bir günden eski dosya sayılmaz
  update private.app_settings set value = '2' where key = 'upload_daily_limit';
  update private.app_settings set value = '3' where key = 'upload_daily_mb';
  insert into storage.objects (bucket_id, name, created_at) values ('listing-photos', nil || '/eski.jpg', now() - interval '2 days');
  perform test.login(nil);
  execute format(ekle, nil || '/1.jpg', 1000);
  execute format(ekle, nil || '/2.jpg', 1000);
  perform test.raises(format(ekle, nil || '/3.jpg', 1000), '*', 'günlük dosya sayısı');
  perform test.login(ela);
  execute format(ekle, ela || '/1.jpg', 1000);
  -- Boyut sınırı
  perform test.logout();
  update private.app_settings set value = '600' where key = 'upload_daily_limit';
  perform test.login(ela);
  execute format(ekle, ela || '/2.jpg', 4000000);
  perform test.raises(format(ekle, ela || '/3.jpg', 1000), '*', 'günlük toplam boyut');
  -- Yüklenen dosya yerinde değiştirilemez, başka kovaya taşınamaz
  update storage.objects set metadata = '{"size": 5}' where name = ela || '/1.jpg';
  get diagnostics n = row_count;
  perform test.eq(n, 0, 'dosya sonradan değişmez');
  update storage.objects set bucket_id = 'verification-docs' where name = ela || '/1.jpg';
  get diagnostics n = row_count;
  perform test.eq(n, 0, 'dosya kova değiştirmez');
  -- İlandaki fotoğraf silinip aynı yola başkası yüklenemez (küçük kopyası da)
  perform test.logout();
  perform test.make_listing(ela, jsonb_build_object('photos', jsonb_build_array(jsonb_build_object('path', ela || '/ilan.jpg'))));
  update private.app_settings set value = '100' where key = 'upload_daily_mb';
  perform test.login(ela);
  perform test.raises(format(ekle, ela || '/ilan.jpg', 1000), '*', 'ilandaki fotoğrafın yerine yükleme');
  perform test.raises(format(ekle, ela || '/ilan_k.jpg', 1000), '*', 'küçük kopyanın yerine yükleme');
  perform test.no_raise(format(ekle, ela || '/yeni.jpg', 1000), 'yeni fotoğraf yüklenir');
  -- Başvuruya eklenen belge silinip aynı yola başkası yüklenemez
  perform public.submit_verification(jsonb_build_object('type', 'identity', 'document_path', ela || '/kimlik.jpg'));
  perform test.raises(replace(format(ekle, ela || '/kimlik.jpg', 1000), 'listing-photos', 'verification-docs'), '*', 'başvurudaki belgenin yerine yükleme');
  perform test.no_raise(replace(format(ekle, ela || '/kimlik2.jpg', 1000), 'listing-photos', 'verification-docs'), 'yeni belge yüklenir');
  perform test.logout();
  update private.app_settings set value = '3' where key = 'upload_daily_mb';
  perform test.login(ela);
  -- Askıdaki üye yükleyemez
  perform test.login(nil);
  execute format(ekle, nil || '/4.jpg', 1000);
  perform test.logout();
  update public.profiles set is_suspended = true where id = nil;
  perform test.login(nil);
  perform test.raises(format(ekle, nil || '/5.jpg', 1000), '*', 'askıdaki üye yükleyemez');
end $$;
rollback;
