-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 09 — Sürü yönetimi
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  veli uuid := test.make_user('producer', 'Veli Can');
  bugun date := private.today();
  anne uuid; boga uuid; inek uuid; v jsonb; g uuid;
begin
  perform test.login(ali);
  v := public.herd_overview();
  perform test.eq((v ->> 'animal_count')::int, 0, 'boş sürü');
  perform test.eq(jsonb_array_length(v #> '{finance,months}'), 12, '12 ay');

  -- Hayvan ekleme
  v := public.save_herd_animal('{"ear_tag": "tr25 0001 4610", "name": "Nazlı", "breed": "Simental", "gender": "female", "group": "milking", "daily_milk_liters": 24, "mother_name": "Pamuk"}');
  anne := (v ->> 'id')::uuid;
  perform test.eq(v ->> 'ear_tag', 'TR2500014610', 'küpe düzeltilir');
  perform test.raises($q$select public.save_herd_animal('{"ear_tag": "TR2500014610", "gender": "female"}')$q$, 'already_exists', 'aynı küpe');
  perform test.raises($q$select public.save_herd_animal('{"ear_tag": "12", "gender": "female"}')$q$, 'invalid_ear_tag', 'bozuk küpe');
  perform test.raises($q$select public.save_herd_animal('{"ear_tag": "TR2500014611", "gender": "male", "daily_milk_liters": 5}')$q$, 'invalid_gender', 'erkekte süt olmaz');
  v := public.save_herd_animal('{"ear_tag": "TR2500014699", "name": "Boğa 214", "breed": "Simental", "gender": "male", "group": "fattening"}');
  boga := (v ->> 'id')::uuid;
  v := public.save_herd_animal(jsonb_build_object('ear_tag', 'TR250001461299', 'name', 'Sarıkız', 'breed', 'Holstein', 'gender', 'female',
    'group', 'milking', 'status', 'pregnant', 'expected_birth', bugun + 7, 'mother_id', anne, 'father_id', boga,
    'birth_date', bugun - 800, 'last_vaccine', jsonb_build_object('title', 'Şap', 'date', bugun - 40)));
  inek := (v ->> 'id')::uuid;
  perform test.eq(v #>> '{last_vaccine,title}', 'Şap', 'son aşı');
  perform test.raises(format($q$select public.save_herd_animal('{"id": "%s", "mother_id": "%s"}')$q$, inek, boga), 'invalid_parent', 'anne dişi olmalı');
  v := public.save_herd_animal(jsonb_build_object('id', inek, 'weight_kg', 610));
  perform test.eq(v ->> 'name', 'Sarıkız', 'gelmeyen alan korunur');

  -- Liste ve ayrıntı
  perform test.eq((public.list_herd_animals('sarikiz') ->> 'total')::int, 1, 'ad araması');
  perform test.eq((public.list_herd_animals('0001 46') ->> 'total')::int, 3, 'küpe araması');
  perform test.eq((public.list_herd_animals(null, 'milking') ->> 'total')::int, 2, 'grup');
  v := public.get_herd_animal(inek);
  perform test.eq(v #>> '{pedigree,mother,name}', 'Nazlı', 'anne');
  perform test.eq(v #>> '{pedigree,maternal_grandmother,name}', 'Pamuk', 'anneanne');

  -- Süt
  perform public.record_herd_milk(jsonb_build_object('animal_id', inek, 'liters', 20, 'day', bugun - 1));
  perform public.record_herd_milk(jsonb_build_object('animal_id', inek, 'liters', 30));
  perform test.eq((public.get_herd_animal(inek) ->> 'daily_milk_liters')::numeric, 25.0, 'ortalama süt');
  perform test.eq((public.herd_overview() #>> '{milk,today}')::numeric, 30.0, 'bugünkü süt = hayvan toplamı');
  perform public.record_herd_milk('{"liters": 712}');
  perform test.eq((public.herd_overview() #>> '{milk,today}')::numeric, 712.0, 'sürü toplamı önceliklidir');
  perform test.eq((public.herd_overview() #>> '{milk,delta_pct}')::numeric, 3460.0, 'değişim');
  perform test.raises(format($q$select public.record_herd_milk('{"animal_id": "%s", "liters": 5}')$q$, boga), 'not_found', 'boğaya süt girilmez');

  -- Görev: aşı → geçmişe yazılır, tekrar açılır
  v := public.save_herd_task(jsonb_build_object('type', 'vaccination', 'title', 'Şap aşısı', 'due_date', bugun + 2, 'group', 'milking', 'repeat_days', 180));
  g := (v ->> 'id')::uuid;
  perform test.eq((v ->> 'target_count')::int, 2, 'hedef 2 baş');
  perform test.eq((v ->> 'days_left')::int, 2, '2 gün var');
  perform test.logout();
  perform test.eq((private.send_herd_reminders() ->> 'sent')::int, 2, 'aşı ve doğum hatırlatması');
  perform test.eq((private.send_herd_reminders() ->> 'sent')::int, 0, 'tekrar gönderilmez');
  perform test.login(ali);
  perform test.eq(public.list_notifications() #>> '{items,0,title}', 'Sarıkız bir hafta içinde doğurabilir', 'doğum bildirimi');
  v := public.complete_herd_task(g);
  perform test.eq((v #>> '{next,due_date}')::date, bugun + 180, 'sonraki aşı');
  perform test.eq(public.get_herd_animal(anne) #>> '{last_vaccine,title}', 'Şap aşısı', 'geçmişe yazıldı');
  perform test.raises(format('select public.complete_herd_task(%L)', g), 'not_found', 'iki kez tamamlanmaz');
  v := public.herd_calendar(bugun, bugun + 30);
  perform test.eq(jsonb_array_length(v -> 'tasks'), 1, 'takvim');
  perform test.eq(jsonb_array_length(v -> 'births'), 1, 'beklenen doğum');

  -- Olaylar durumu değiştirir
  perform public.save_herd_event(jsonb_build_object('animal_id', inek, 'type', 'birth', 'title', 'Doğum yaptı'));
  perform test.eq(public.get_herd_animal(inek) ->> 'status', 'healthy', 'doğum sonrası');
  perform public.save_herd_event(jsonb_build_object('animal_id', anne, 'type', 'illness', 'title', 'Mastitis'));
  perform test.eq((public.herd_overview() ->> 'treatment_count')::int, 1, 'tedavide');

  -- Gelir gider
  perform public.save_herd_finance('{"category": "feed", "amount": 198000}');
  perform public.save_herd_finance('{"category": "milk_sale", "amount": 300000}');
  v := public.herd_overview() -> 'finance';
  perform test.eq((v ->> 'net')::numeric, 102000.00, 'net kâr');
  perform test.eq((v #>> '{expense_by_category,feed}')::numeric, 198000.00, 'gider dağılımı');
  perform test.eq((v #>> '{months,11,income}')::numeric, 300000.00, 'son ay');

  -- Satış: sürüden çıkar, gelir yazılır, küpe yeniden kullanılabilir
  perform public.exit_herd_animal(boga, 'sold', null, 95000);
  perform test.eq((public.herd_overview() ->> 'animal_count')::int, 2, 'sürüden çıktı');
  perform test.eq((public.list_herd_animals(null, null, null, true) ->> 'total')::int, 1, 'çıkanlar listesi');
  perform test.eq((public.list_herd_finance(bugun) ->> 'total')::int, 3, 'satış geliri');
  perform test.eq(jsonb_array_length(public.export_herd_animals()), 2, 'rapor');

  -- Başkası göremez / değiştiremez
  perform test.login(veli);
  perform test.raises(format('select public.get_herd_animal(%L)', inek), 'not_found', 'yabancı göremez');
  perform test.raises(format($q$select public.save_herd_animal('{"id": "%s", "name": "x"}')$q$, inek), 'not_found', 'yabancı değiştiremez');
  perform public.delete_herd_task(g);
  perform test.login(ali);
  perform test.eq(jsonb_array_length(public.herd_calendar(bugun, bugun + 200) -> 'tasks'), 2, 'yabancı görev silemez');

  -- Sürü kaydına bağlı ilan
  perform test.logout();
  g := test.make_listing(ali, jsonb_build_object('details', jsonb_build_object('species', 'cattle', 'breed', 'Holstein', 'herd_animal_id', inek)));
  perform test.eq((select herd_animal_id from public.listing_animals where listing_id = g), inek, 'kendi hayvanı bağlanır');
  g := test.make_listing(veli, jsonb_build_object('details', jsonb_build_object('species', 'cattle', 'herd_animal_id', inek)));
  perform test.ok((select herd_animal_id from public.listing_animals where listing_id = g) is null, 'başkasının hayvanı bağlanamaz');
end $$;
rollback;

-- ── 104: gebelik, eski kayıt, toplu iş, süt toplamı, genel bakış, yazma sınırı ──
begin;
do $$
declare
  asli uuid; cenk uuid; ayla uuid;
  bugun date;
  a uuid; b uuid; c uuid; g uuid; v jsonb; n bigint;
begin
  perform test.logout();
  bugun := private.today();
  asli := test.make_user('producer', 'Aslı Koç');
  cenk := test.make_user('producer', 'Cenk Koç');
  perform test.login(asli);
  a := (public.save_herd_animal(jsonb_build_object('ear_tag', 'TR2500090001', 'name', 'Papatya', 'gender', 'female', 'group', 'milking', 'status', 'pregnant', 'expected_birth', bugun + 60)) ->> 'id')::uuid;
  b := (public.save_herd_animal('{"ear_tag": "TR2500090002", "gender": "female", "group": "milking"}') ->> 'id')::uuid;
  c := (public.save_herd_animal('{"ear_tag": "TR2500090003", "gender": "female", "group": "milking"}') ->> 'id')::uuid;

  -- 30 günden eski kayıt yalnızca geçmişe yazılır
  perform public.save_herd_event(jsonb_build_object('animal_id', a, 'type', 'birth', 'title', 'Geçen yılki doğum', 'event_date', bugun - 400));
  v := public.get_herd_animal(a);
  perform test.eq(v ->> 'status', 'pregnant', 'eski doğum bugünkü gebeliği bozmaz');
  perform test.eq((v ->> 'expected_birth')::date, bugun + 60, 'beklenen doğum durur');
  -- Kuruya ayrılan gebe ineğin beklenen doğumu silinmez, gebe sayılır
  v := public.save_herd_animal(jsonb_build_object('id', a, 'status', 'dry', 'group', 'dry'));
  perform test.eq((v ->> 'expected_birth')::date, bugun + 60, 'kuruda beklenen doğum durur');
  perform test.eq((public.herd_overview() ->> 'pregnant_count')::int, 1, 'kurudaki gebe sayılır');
  -- Boş çıkan gebelik kontrolü gebeliği kapatır; sonucu yazılmayan kontrol bir şey değiştirmez
  perform public.save_herd_animal(jsonb_build_object('id', a, 'status', 'pregnant', 'group', 'milking'));
  perform public.save_herd_event(jsonb_build_object('animal_id', a, 'type', 'pregnancy_check', 'title', 'Kontrol'));
  perform public.save_herd_event(jsonb_build_object('animal_id', a, 'type', 'pregnancy_check', 'title', 'Kontrol', 'positive', null));
  perform test.eq(public.get_herd_animal(a) ->> 'status', 'pregnant', 'sonuçsuz kontrol');
  perform public.save_herd_event(jsonb_build_object('animal_id', a, 'type', 'pregnancy_check', 'title', 'Kontrol', 'positive', false));
  v := public.get_herd_animal(a);
  perform test.eq(v ->> 'status', 'healthy', 'boş çıktı');
  perform test.ok(v ->> 'expected_birth' is null, 'beklenen doğum kalktı');
  -- Bir aydan geç işlenen doğum, süren gebeliği yine de kapatır
  perform test.logout();
  ayla := test.make_user('producer', 'Ayla Koç');
  perform test.login(ayla);
  g := (public.save_herd_animal('{"ear_tag": "TR2500090011", "gender": "female"}') ->> 'id')::uuid;
  perform test.logout();
  update public.herd_animals set status = 'pregnant', expected_birth = bugun - 40 where id = g;
  perform test.login(ayla);
  perform public.save_herd_event(jsonb_build_object('animal_id', g, 'type', 'birth', 'title', 'Geç yazılan doğum', 'event_date', bugun - 41));
  v := public.get_herd_animal(g);
  perform test.eq(v ->> 'status', 'healthy', 'geç yazılan doğum gebeliği kapatır');
  perform test.ok(v ->> 'expected_birth' is null, 'geç yazılan doğumla tarih kalkar');
  perform test.login(asli);

  -- Doğum gibi tek hayvana özgü iş gruba toptan yazılmaz; tek hayvana planlanan yazılır
  g := (public.save_herd_task(jsonb_build_object('type', 'birth', 'title', 'Doğumlar başlıyor', 'due_date', bugun, 'group', 'milking')) ->> 'id')::uuid;
  perform public.complete_herd_task(g);
  v := public.save_herd_task(jsonb_build_object('type', 'insemination', 'title', 'Tohumlama', 'due_date', bugun, 'animal_ids', array[a]));
  perform test.eq(v ->> 'animal_name', 'Papatya', 'işte hayvanın adı');
  perform public.complete_herd_task((v ->> 'id')::uuid);
  perform test.logout();
  perform test.eq((select string_agg(type::text, ',') from public.herd_events where owner_id = asli and task_id is not null), 'insemination', 'yalnızca tek hayvanın işi geçmişe yazılır');

  -- Takvimdeki iş işlem formundan tamamlanır; yeniden gönderilen istek ikinci kez yazmaz
  perform test.login(asli);
  g := (public.save_herd_task(jsonb_build_object('type', 'pregnancy_check', 'title', 'Gebelik kontrolü', 'due_date', bugun, 'animal_ids', array[b], 'repeat_days', 30)) ->> 'id')::uuid;
  v := jsonb_build_object('animal_id', b, 'type', 'pregnancy_check', 'title', 'Gebelik kontrolü', 'positive', true, 'expected_birth', bugun + 200,
                          'task_id', g, 'client_id', gen_random_uuid());
  perform public.save_herd_event(v);
  perform test.no_raise(format('select public.save_herd_event(%L)', v), 'yeniden gönderilen istek hata vermez');
  perform test.raises(format('select public.save_herd_event(%L)', v - 'client_id'), 'not_found', 'biten iş ikinci kez tamamlanmaz');
  perform test.raises(format('select public.save_herd_event(%L)', v || jsonb_build_object('animal_id', c, 'client_id', gen_random_uuid())), 'not_found', 'iş başka hayvanla tamamlanmaz');
  perform test.eq((select count(*)::int from jsonb_array_elements(public.herd_overview() -> 'tasks') x where x ->> 'title' = 'Gebelik kontrolü'), 1, 'tekrarlı işin sonrakisi açılır');
  -- "Gebe" süzgeci, genel bakıştaki sayıyla aynı hayvanları gösterir (kurudaki gebe dahil)
  perform public.save_herd_animal(jsonb_build_object('id', b, 'status', 'dry'));
  perform test.eq((public.list_herd_animals(null, null, 'pregnant') ->> 'total')::int, (public.herd_overview() ->> 'pregnant_count')::int, 'gebe süzgeci sayıyla tutarlı');
  perform test.eq((public.list_herd_animals(null, null, 'pregnant') ->> 'total')::int, 1, 'kurudaki gebe listede');
  perform public.save_herd_animal(jsonb_build_object('id', b, 'status', 'healthy'));

  -- Süt: olmayan sürü toplamı silinemez; tek ineğin sütü bütün sürünün sayılmaz
  perform public.record_herd_milk(jsonb_build_object('animal_id', a, 'liters', 20));
  perform test.raises($q$select public.record_herd_milk('{"liters": null}')$q$, 'not_found', 'yazılmamış sürü toplamı');
  perform test.ok(public.herd_overview() #>> '{milk,today}' is null, 'üç inekten biri sürü toplamı değildir');
  perform public.record_herd_milk(jsonb_build_object('animal_id', b, 'liters', 22));
  perform test.eq((public.herd_overview() #>> '{milk,today}')::numeric, 42.0, 'çoğunluk girilince toplam');
  perform test.eq(public.herd_overview() #>> '{milk,days,-1,herd_total}', 'false', 'yalnızca hayvan kayıtlarının toplamı');
  perform public.record_herd_milk('{"liters": 50}');
  perform test.eq(public.herd_overview() #>> '{milk,days,-1,herd_total}', 'true', 'sürü toplamı yazılmış gün');
  perform public.record_herd_milk('{"liters": null}');
  -- Laktasyon doğumdan sayılır: doğum yoksa boş, uzun laktasyonda en yeni aylar kesilmez
  perform test.eq(public.get_herd_animal(b) -> 'lactation', '[]'::jsonb, 'doğum kaydı yoksa eğri yok');
  perform public.save_herd_event(jsonb_build_object('animal_id', c, 'type', 'birth', 'title', 'Doğum', 'event_date', bugun - 455));
  perform test.logout();
  insert into public.herd_milk (owner_id, animal_id, day, liters) select asli, c, d::date, 20 from generate_series(bugun - 455, bugun, interval '15 days') d;
  perform test.login(asli);
  v := public.get_herd_animal(c) -> 'lactation';
  perform test.eq((v #>> '{-1,month}')::int, 16, 'en yeni ay');
  perform test.eq((v #>> '{0,month}')::int, 1, 'ilk ay da duruyor');

  -- Gecikmiş işler bugünün aşısını gizlemez: bir haftadan eskiler sona gider
  for i in 1..9 loop
    perform public.save_herd_task(jsonb_build_object('type', 'other', 'title', 'Eski iş ' || i, 'due_date', bugun - 20 - i));
  end loop;
  perform public.save_herd_task(jsonb_build_object('type', 'vaccination', 'title', 'Bugünün aşısı', 'due_date', bugun));
  perform public.save_herd_task(jsonb_build_object('type', 'exam', 'title', 'Üç gün gecikti', 'due_date', bugun - 3));
  v := public.herd_overview() -> 'tasks';
  perform test.eq((v #>> '{0,title}') || ', ' || (v #>> '{1,title}'), 'Üç gün gecikti, Bugünün aşısı', 'yakın işler başta');
  perform test.eq(v #>> '{-1,title}', 'Eski iş 1', 'eskiler sonda, hepsi listede');

  -- Süren ay, geçen ayın aynı gününe kadar olan bölümüyle karşılaştırılır
  perform public.save_herd_finance('{"category": "milk_sale", "amount": 2000}');
  perform public.save_herd_finance(jsonb_build_object('category', 'milk_sale', 'amount', 1000, 'entry_date', (bugun - interval '1 month')::date));
  if (bugun - interval '1 month')::date + 1 < date_trunc('month', bugun)::date then
    perform public.save_herd_finance(jsonb_build_object('category', 'milk_sale', 'amount', 9000, 'entry_date', (bugun - interval '1 month')::date + 1));
  end if;
  perform test.eq((public.herd_overview() #>> '{finance,net_delta_pct}')::numeric, 100.0, 'eşit gün karşılaştırması');
  -- Yanıtı kaybolan kayıt düzeltilip yeniden gönderilirse son yazılan geçerlidir
  v := jsonb_build_object('category', 'feed', 'amount', 198000, 'client_id', gen_random_uuid());
  perform public.save_herd_finance(v);
  v := public.save_herd_finance(v || '{"category": "labor", "amount": 19800}');
  perform test.eq((v ->> 'amount')::numeric, 19800.00, 'düzeltilen tutar');
  perform test.eq(v ->> 'category', 'labor', 'düzeltilen kategori');

  -- Sınır: toplu işin yazdığı satırlar da sayılır
  perform test.logout();
  n := (select count(*) from public.herd_events where owner_id = asli);
  update private.app_settings set value = to_jsonb(n + 1) where key = 'herd_events_daily_limit';
  perform test.login(asli);
  perform public.save_herd_event(jsonb_build_object('animal_id', b, 'type', 'exam', 'title', 'Muayene'));
  g := (public.save_herd_task(jsonb_build_object('type', 'vaccination', 'title', 'Şap aşısı', 'due_date', bugun, 'group', 'milking')) ->> 'id')::uuid;
  perform test.raises(format('select public.complete_herd_task(%L)', g), 'rate_limited', 'günlük satır sınırı');
  perform test.logout();
  update private.app_settings set value = '1' where key = 'herd_write_hourly_limit';
  perform test.login(cenk);
  perform public.save_herd_finance('{"category": "feed", "amount": 10}');
  perform test.raises($q$select public.save_herd_animal('{"ear_tag": "TR2500090009", "gender": "female"}')$q$, 'rate_limited', 'saatlik yazma sınırı');
end $$;
rollback;
