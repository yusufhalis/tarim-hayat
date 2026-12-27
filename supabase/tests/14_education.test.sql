-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 14 — Eğitim
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  hekim uuid := test.make_user('veterinarian', 'Ayşe Demir');
  ekip uuid := test.make_staff('moderator');
  v jsonb; ders uuid; bolum uuid; s uuid; w uuid;
begin
  perform test.login_anon();
  v := public.list_courses();
  perform test.eq(jsonb_array_length(v), 6, '6 ders');
  perform test.eq((v #>> '{0,lesson_count}')::int, 4, 'bölüm sayısı');
  perform test.ok(v #> '{0,lessons,0}' ? 'title' and not v #> '{0,lessons,0}' ? 'body', 'listede metin yok');
  ders := (v #>> '{0,id}')::uuid;
  v := public.get_course('buzagi-kayiplarini-azaltma');
  perform test.ok(length(v #>> '{lessons,1,body}') > 200, 'ders metni');
  bolum := (v #>> '{lessons,0,id}')::uuid;
  perform test.raises(format('select public.set_lesson_done(%L, true)', bolum), '*', 'ziyaretçi ilerleme tutamaz');
  perform test.login(ali);
  perform public.set_lesson_done(bolum, true);
  perform public.set_lesson_done(bolum, true);
  v := public.list_courses();
  perform test.eq((v #>> '{0,enrolled}')::boolean, true, 'listeme eklendi');
  perform test.eq((v #>> '{0,done_count}')::int, 1, 'ilerleme');
  perform public.set_course_enrollment(ders, false);
  perform test.eq((public.list_courses() #>> '{0,enrolled}')::boolean, false, 'listeden çıktı');

  -- Seminer
  perform test.eq(jsonb_array_length(public.list_webinars()), 0, 'seminer uydurulmaz');
  perform test.login(ekip);
  insert into public.webinars (title, host, starts_at, join_url) values ('Kışın sürü sağlığı', 'Veteriner hekim', now() + interval '1 hour', 'https://ornek.test/canli') returning id into w;
  perform test.login(ali);
  perform test.ok(public.list_webinars() #>> '{0,join_url}' is null, 'kayıtsıza bağlantı verilmez');
  perform public.set_webinar_registration(w, true);
  perform test.eq(public.list_webinars() #>> '{0,join_url}', 'https://ornek.test/canli', 'kayıtlıya bağlantı');
  perform test.logout();
  perform test.eq((private.send_webinar_reminders() ->> 'sent')::int, 1, 'hatırlatma');
  perform test.eq((private.send_webinar_reminders() ->> 'sent')::int, 0, 'tek hatırlatma');

  -- Uzmana sor
  perform test.login(ali);
  perform test.raises($q$select public.ask_question('{"topic": "vet", "body": "kısa"}')$q$, 'invalid_body', 'kısa soru');
  s := (public.ask_question('{"topic": "vet", "body": "Gebe düveye hangi aşılar yapılır?"}') ->> 'id')::uuid;
  perform public.answer_question(s, 'Ben de merak ediyorum bunu');
  perform test.logout();
  update public.profiles set vet_verified = true where id = hekim;
  perform test.login(hekim);
  v := public.answer_question(s, 'Aşı programını bölgene göre hekiminle planlamalısın.');
  perform test.eq((v #>> '{answers,0,is_expert}')::boolean, true, 'uzman yanıtı üstte');
  perform test.eq((v ->> 'answer_count')::int, 2, 'yanıt sayısı');
  perform test.login(ali);
  perform test.eq(public.list_notifications() #>> '{items,0,title}', 'Soruna uzman yanıtı geldi', 'bildirim');
  -- Şikâyet → personel yanıtı gizler
  perform public.submit_report(jsonb_build_object('target_type', 'answer', 'target_id', v #>> '{answers,0,id}', 'reason', 'wrong_info'));
  perform test.login(ekip);
  perform public.resolve_report((public.list_reports() #>> '{items,0,id}')::uuid, 'remove');
  perform test.login_anon();
  perform test.eq(jsonb_array_length(public.get_question(s) -> 'answers'), 1, 'yanıt gizlendi');
  perform test.eq((public.list_questions('vet') #>> '{items,0,answer_count}')::int, 1, 'sayı güncellendi');
end $$;
rollback;

-- ── 104: engel ve "uzman" rozeti ──
begin;
do $$
declare
  soran uuid; bayi uuid; ekip uuid; yonetici uuid; s uuid; b uuid;
begin
  perform test.logout();
  soran := test.make_user('producer', 'Suna Er');
  bayi := test.make_user('machinery_dealer', 'Bayi Er');
  ekip := test.make_staff();
  update public.profiles set professional_verified = true, vet_verified = true where id = bayi;
  perform test.login(soran);
  b := (public.ask_question('{"topic": "agronomy", "body": "Yoncaya hangi gübre atılır?"}') ->> 'id')::uuid;
  s := (public.ask_question('{"topic": "vet", "body": "Buzağıda ishal neden olur?"}') ->> 'id')::uuid;
  perform test.login(bayi);
  perform test.eq((public.answer_question(b, 'Toprak analizi yaptır') #>> '{answers,0,is_expert}')::boolean, false, 'mesleki rozet bitki sorusunda uzman yapmaz');
  perform test.eq((public.answer_question(s, 'Hekimine göster') #>> '{answers,0,is_expert}')::boolean, true, 'onaylı hekim hayvan sorusunda uzman');
  perform test.login(ekip);
  perform test.eq((public.answer_question(b, 'Analiz sonucuna göre at') #>> '{answers,0,is_expert}')::boolean, true, 'ekip yanıtı uzman ve üstte');
  perform test.login(soran);
  perform public.block_user(bayi);
  perform test.login(bayi);
  perform test.raises(format('select public.answer_question(%L, %L)', b, 'Yeniden yazıyorum'), 'blocked', 'engellenen üye yanıt yazamaz');
  -- Diploması geri alınanın eski yanıtı da uzman görünmez
  perform test.logout();
  insert into public.verification_requests (user_id, type, status) values (bayi, 'vet_diploma', 'approved');
  yonetici := test.make_staff('admin');
  perform test.login(yonetici);
  perform public.revoke_verification(bayi, 'vet_diploma', 'Diploma sahte');
  perform test.eq((public.get_question(s) #>> '{answers,0,is_expert}')::boolean, false, 'uzman işareti kalkar');
end $$;
rollback;
