-- ════════════════════════════════════════════════════════════════════════════
--  Tohum · 15 — Yardım Merkezi soruları
-- ════════════════════════════════════════════════════════════════════════════
insert into public.faqs (id, question, answer, sort_order) values
  ('15000000-0000-4000-8000-000000000001', 'Nasıl ilan verebilirim?',
   '"İlan Ver" düğmesine bas. Bilgileri gir, fotoğraflarını ekle, konumunu işaretle ve yayınla. Bazı ilanlar yayına girmeden önce kısa bir incelemeden geçer.', 1),
  ('15000000-0000-4000-8000-000000000002', 'Telefon numaram görünür mü?',
   'Hayır. Numaran gizlidir; yalnızca sen izin verirsen üye girişi yapan kişilere gösterilir.', 2),
  ('15000000-0000-4000-8000-000000000003', 'Emanet ödeme nedir?',
   'Alıcının parasının, teslimat onaylanana kadar lisanslı bir ödeme kuruluşunda bekletilmesidir. Bu hizmet henüz açık değil; açılınca Güven Sistemi sayfasında duyurulur. O güne kadar görmeden kapora ya da ön ödeme gönderme.', 3),
  ('15000000-0000-4000-8000-000000000004', 'ÇKS rozetini nasıl alırım?',
   'Güven Sistemi sayfasından ÇKS belgeni yükle. İncelendikten sonra profilinde rozet görünür.', 4),
  ('15000000-0000-4000-8000-000000000005', 'Sürü kayıtlarımı dışa aktarabilir miyim?',
   'Evet. Sürü Yönetimi sayfasından PDF ve Excel raporunu indirebilirsin.', 5)
on conflict (id) do nothing;
