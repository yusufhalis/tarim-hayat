-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 12 — Finans
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  veli uuid := test.make_user('producer', 'Veli Can');
  ekip uuid := test.make_staff('moderator');
  istek uuid := gen_random_uuid();
  v jsonb;
begin
  perform test.login(ali);
  v := public.save_calculation(jsonb_build_object('kind', 'loan', 'client_id', istek,
    'input', '{"amount": 1000000, "months": 36, "monthly_rate": 2}'::jsonb, 'result', '{"installment": 39232.85}'::jsonb));
  perform public.save_calculation(jsonb_build_object('kind', 'loan', 'client_id', istek, 'input', '{}'::jsonb, 'result', '{}'::jsonb));
  perform test.eq(jsonb_array_length(public.my_calculations('loan')), 1, 'aynı istek iki kez yazılmaz');
  perform test.eq((public.my_calculations() #>> '{0,input,months}')::int, 36, 'girdi saklandı');
  perform test.raises($q$select public.save_calculation('{"kind": "loan"}')$q$, 'invalid_payload', 'eksik hesap');
  perform test.login(veli);
  perform public.delete_calculation((v ->> 'id')::uuid);
  perform test.login(ali);
  perform test.eq(jsonb_array_length(public.my_calculations()), 1, 'yabancı silemez');
  perform public.delete_calculation((v ->> 'id')::uuid);
  perform test.eq(jsonb_array_length(public.my_calculations()), 0, 'silindi');

  -- Yeni eklenen tür aynı işlemde kullanılamaz (yukle.sh --deneme); yalnızca varlığına bakılır.
  perform test.ok(exists (select 1 from pg_enum e where e.enumtypid = 'public.calculation_kind'::regtype and e.enumlabel = 'ration'), 'rasyon hesabı türü');

  -- Kartlar: herkes okur, yalnızca personel yazar
  perform test.login_anon();
  v := public.finance_content();
  perform test.eq(jsonb_array_length(v -> 'grants'), 4, 'hibe kartları');
  perform test.eq(jsonb_array_length(v -> 'insurance'), 3, 'sigorta kartları');
  perform test.login(ali);
  perform test.raises($q$insert into public.info_cards (section, title) values ('grant', 'Sahte')$q$, '*', 'üye kart ekleyemez');
  perform test.login(ekip);
  perform test.no_raise($q$insert into public.info_cards (section, title, body) values ('grant', 'Yeni kart', 'Deneme')$q$, 'personel ekler');
  perform test.login_anon();
  perform test.eq(jsonb_array_length(public.finance_content() -> 'grants'), 5, 'yeni kart görünür');
end $$;
rollback;
