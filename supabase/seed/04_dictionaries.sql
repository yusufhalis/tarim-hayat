-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · Tohum 04 — Irk ve makine markası sözlükleri
--
--  Süzgeç ve otomatik tamamlama içindir; ilanlarda ırk ve marka serbest metindir.
--  Yeniden çalıştırılabilir. Yeni kayıt personel tarafından da eklenebilir.
-- ════════════════════════════════════════════════════════════════════════════

insert into public.breeds (species, name, slug, sort_order)
select v.species::public.animal_species, v.name, private.slugify(v.name), v.sort_order
from (values
  -- Sığır
  ('cattle', 'Simental', 10),
  ('cattle', 'Holstein', 20),
  ('cattle', 'Montofon', 30),
  ('cattle', 'Angus', 40),
  ('cattle', 'Limuzin', 50),
  ('cattle', 'Şarole', 60),
  ('cattle', 'Hereford', 70),
  ('cattle', 'Jersey', 80),
  ('cattle', 'Yerli Kara', 90),
  ('cattle', 'Doğu Anadolu Kırmızısı', 100),
  ('cattle', 'Güneydoğu Anadolu Kırmızısı', 110),
  ('cattle', 'Boz Irk', 120),
  ('cattle', 'Zavot', 130),
  ('cattle', 'Belçika Mavisi', 140),
  ('cattle', 'Melez Sığır', 190),
  -- Manda
  ('buffalo', 'Anadolu Mandası', 10),
  ('buffalo', 'Murrah', 20),
  -- Koyun
  ('sheep', 'Akkaraman', 10),
  ('sheep', 'Merinos', 20),
  ('sheep', 'Morkaraman', 30),
  ('sheep', 'İvesi', 40),
  ('sheep', 'Kıvırcık', 50),
  ('sheep', 'Dağlıç', 60),
  ('sheep', 'Sakız', 70),
  ('sheep', 'Karayaka', 80),
  ('sheep', 'Hemşin', 90),
  ('sheep', 'Tuj', 100),
  ('sheep', 'Kangal Akkaraman', 110),
  ('sheep', 'Romanov', 120),
  ('sheep', 'Suffolk', 130),
  ('sheep', 'Ile de France', 140),
  ('sheep', 'Dorper', 150),
  ('sheep', 'Assaf', 160),
  -- Keçi
  ('goat', 'Saanen', 10),
  ('goat', 'Kıl Keçisi', 20),
  ('goat', 'Halep Keçisi', 30),
  ('goat', 'Ankara Keçisi', 40),
  ('goat', 'Honamlı', 50),
  ('goat', 'Kilis Keçisi', 60),
  ('goat', 'Maltız', 70),
  ('goat', 'Boer', 80),
  ('goat', 'Alpin', 90)
) as v(species, name, sort_order)
on conflict (slug) do update
  set species = excluded.species, name = excluded.name, sort_order = excluded.sort_order;

insert into public.machinery_brands (name, slug, sort_order)
select v.name, private.slugify(v.name), v.sort_order
from (values
  ('New Holland', 10), ('Massey Ferguson', 20), ('John Deere', 30), ('Case IH', 40),
  ('Türk Traktör', 50), ('Tümosan', 60), ('Başak', 70), ('Erkunt', 80), ('Hattat', 90),
  ('Claas', 100), ('Deutz-Fahr', 110), ('Fendt', 120), ('Valtra', 130), ('Kubota', 140),
  ('Same', 150), ('Landini', 160), ('McCormick', 170), ('Fiat', 180), ('Ford', 190),
  ('Solis', 200), ('Yanmar', 210), ('Zetor', 220), ('Belarus', 230), ('Laverda', 240),
  ('Krone', 250), ('Welger', 260), ('Pöttinger', 270), ('Lemken', 280), ('Amazone', 290),
  ('Horsch', 300), ('Vicon', 310), ('Paksan', 320), ('Çelikel', 330), ('Alpler', 340),
  ('Özdöken', 350), ('Ünlü', 360), ('Taral', 370), ('Hisarlar', 380), ('Fimaks', 390),
  ('DeLaval', 400), ('GEA', 410), ('Kurtsan', 420), ('Sezer', 430), ('Önder', 440)
) as v(name, sort_order)
on conflict (slug) do update set name = excluded.name, sort_order = excluded.sort_order;
