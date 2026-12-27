-- ════════════════════════════════════════════════════════════════════════════
--  Testler · 15 — Destek
-- ════════════════════════════════════════════════════════════════════════════
begin;
do $$
declare
  ali uuid := test.make_user('producer', 'Ali Kaya');
  veli uuid := test.make_user('producer', 'Veli Can');
  ekip uuid := test.make_staff('moderator');
  v jsonb; t uuid;
begin
  perform test.login_anon();
  perform test.eq(jsonb_array_length(public.list_faqs()), 5, 'sorular');
  perform test.eq(public.app_config() ->> 'support_hours', '', 'verilmemiş destek saati sözü yok');
  perform test.raises($q$select public.create_ticket('{"topic": "account", "body": "Giriş yapamıyorum"}')$q$, 'missing_field', 'ziyaretçiden iletişim istenir');
  perform test.raises($q$select public.create_ticket('{"topic": "account", "body": "Giriş yapamıyorum", "contact": "abcdef"}')$q$, 'invalid_contact', 'geçersiz iletişim');
  v := public.create_ticket('{"topic": "account", "body": "Giriş yapamıyorum", "contact": "biri@ornek.test"}');
  perform test.ok(not v ? 'contact', 'iletişim bilgisi geri dönmez');
  perform test.login(ali);
  t := (public.create_ticket('{"topic": "herd", "body": "Küpe numarası eklenmiyor", "is_live": true}') ->> 'id')::uuid;
  perform test.login(veli);
  perform test.raises(format('select public.get_ticket(%L)', t), 'not_found', 'başkasının talebi');
  perform test.raises('select public.list_tickets()', 'forbidden', 'kuyruk personele');
  perform test.login(ekip);
  v := public.list_tickets();
  perform test.eq((v ->> 'total')::int, 2, 'iki açık talep');
  perform test.eq((v #>> '{items,0,id}')::uuid, t, 'canlı destek önce');
  perform test.eq(v #>> '{items,1,contact}', 'biri@ornek.test', 'ekip iletişimi görür');
  perform public.reply_ticket(t, 'Numarayı TR ile birlikte yazar mısın?');
  perform test.login(ali);
  v := public.get_ticket(t);
  perform test.eq(v ->> 'status', 'answered', 'yanıtlandı');
  perform test.eq((v #>> '{messages,1,is_staff}')::boolean, true, 'ekip mesajı');
  perform test.eq(public.list_notifications() #>> '{items,0,type}', 'ticket.answered', 'bildirim');
  perform test.eq(public.reply_ticket(t, 'Oldu, teşekkürler') ->> 'status', 'open', 'üye yazınca yeniden açılır');
  perform test.eq(public.close_ticket(t) ->> 'status', 'closed', 'kapandı');
end $$;
rollback;
