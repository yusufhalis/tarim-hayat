-- ════════════════════════════════════════════════════════════════════════════
--  Tohum · 12 — Hibe ve sigorta kartları (genel bilgi; tutar ve tarih yazılmaz)
-- ════════════════════════════════════════════════════════════════════════════
insert into public.info_cards (id, section, title, body, items, tag, icon, url, sort_order) values
  ('12000000-0000-4000-8000-000000000001', 'grant', 'TKDK / IPARD',
   'Süt, et ve yetiştiricilik tesisleri ile makine-ekipman yatırımlarına hibe desteği.', '{}', 'Yatırım hibesi', 'finance', 'https://www.tkdk.gov.tr', 1),
  ('12000000-0000-4000-8000-000000000002', 'grant', 'Hayvancılık destekleri',
   'Buzağı, küçükbaş, çiğ süt ve hastalıktan ari işletme destekleri.', '{}', 'Tarım Bakanlığı', 'cow', 'https://www.tarimorman.gov.tr', 2),
  ('12000000-0000-4000-8000-000000000003', 'grant', 'Bitkisel üretim destekleri',
   'Yem bitkisi, sertifikalı tohum, mazot ve gübre destekleri.', '{}', 'Tarım Bakanlığı', 'plant', 'https://www.tarimorman.gov.tr', 3),
  ('12000000-0000-4000-8000-000000000004', 'grant', 'Genç çiftçi ve kırsal kalkınma',
   'Kırsalda ekonomik yatırımlar ve genç üreticilere yönelik programlar.', '{}', 'KKYDP', 'users', 'https://www.tarimorman.gov.tr', 4),
  ('12000000-0000-4000-8000-000000000011', 'insurance', 'Büyükbaş hayat sigortası', null,
   array['Hastalık, kaza ve doğum riskleri', 'Yangın, sel, yıldırım, vahşi hayvan saldırısı', 'Primin bir bölümü devlet desteğiyle karşılanır'], null, 'cow', 'https://www.tarsim.gov.tr', 1),
  ('12000000-0000-4000-8000-000000000012', 'insurance', 'Küçükbaş hayat sigortası', null,
   array['Sürü bazında teminat', 'Merada ve ağılda geçerli', 'Kulak küpesi kaydı gerekir'], null, 'smallRuminant', 'https://www.tarsim.gov.tr', 2),
  ('12000000-0000-4000-8000-000000000013', 'insurance', 'Bitkisel ürün sigortası', null,
   array['Dolu, don, fırtına ve sel', 'Ürün bazında poliçe', 'ÇKS kaydı güncel olmalı'], null, 'plant', 'https://www.tarsim.gov.tr', 3)
on conflict (id) do nothing;
