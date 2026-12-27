-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 04 — İlanlar
--
--  • listings            : tüm ilan türlerinin ortak sütunları
--  • listing_animals / listing_machinery / listing_feed / listing_jobs /
--    listing_vet / listing_transport : türe özel 1:1 ayrıntı tabloları
--  • listing_photos      : sıralı fotoğraflar
--  • breeds, machinery_brands : süzgeç / otomatik tamamlama sözlükleri
--
--  Yazma yolu: istemciler bu tablolara DOĞRUDAN yazamaz (INSERT/UPDATE/DELETE
--  yetkisi yok). Tüm yazma create_listing / update_listing / set_listing_status /
--  delete_listing RPC'leri üzerinden yapılır; durum geçişlerini ayrıca tetikleyici
--  denetler (çift güvence).
-- ════════════════════════════════════════════════════════════════════════════

-- ── Enum türleri ───────────────────────────────────────────────────────────
create type public.listing_kind as enum (
  'animal', 'job', 'machinery', 'rental', 'feed', 'vet', 'transport', 'other'
);
comment on type public.listing_kind is
  'İlan türü: animal (Hayvan Alım-Satım), job (Çoban İlanı), machinery (Tarım Makinesi), rental (Kiralama), feed (Yem ve Ürün), vet (Veteriner), transport (Nakliye), other (Diğer).';

create type public.listing_status as enum (
  'draft', 'pending', 'active', 'reserved', 'sold', 'expired', 'rejected', 'archived'
);
comment on type public.listing_status is
  'İlan durumu: draft (taslak), pending (moderasyon bekliyor), active (yayında), reserved (kapora alındı / ayrıldı), sold (satıldı), expired (süresi doldu), rejected (reddedildi), archived (yayından kaldırıldı).';

create type public.price_unit as enum (
  'total', 'per_head', 'per_kg', 'per_ton', 'per_bag', 'per_bale',
  'per_day', 'per_week', 'per_month', 'per_season', 'per_hour', 'per_km', 'per_visit',
  'per_decare', 'per_liter', 'per_service'
);
comment on type public.price_unit is
  'Fiyat birimi: total (toplam), per_head (baş), per_kg, per_ton, per_bag (çuval), per_bale (balya), per_day (gün), per_week (hafta), per_month (ay), per_season (sezon), per_hour (saat), per_km, per_visit (muayene), per_decare (dekar), per_liter (litre), per_service (uygulama).';

create type public.animal_class as enum ('large_ruminant', 'small_ruminant', 'other');
comment on type public.animal_class is 'large_ruminant (Büyükbaş), small_ruminant (Küçükbaş), other.';
create type public.animal_species as enum ('cattle', 'buffalo', 'sheep', 'goat', 'other');
comment on type public.animal_species is 'cattle (Sığır), buffalo (Manda), sheep (Koyun), goat (Keçi), other.';
create type public.animal_purpose as enum ('breeding', 'sacrificial', 'dairy', 'fattening', 'general');
comment on type public.animal_purpose is 'breeding (Damızlık), sacrificial (Kurbanlık), dairy (Süt Hayvanı), fattening (Besilik), general.';
create type public.gender as enum ('female', 'male');

create type public.machinery_category as enum (
  'tractor', 'combine', 'trailer', 'baler', 'seeder', 'plough', 'sprayer', 'irrigation', 'milking', 'other'
);
comment on type public.machinery_category is
  'tractor (Traktör), combine (Biçerdöver), trailer (Römork), baler (Balya Makinesi), seeder (Ekim Makinesi), plough (Pulluk), sprayer (İlaçlama), irrigation (Sulama), milking (Sağım), other.';
create type public.machine_condition as enum ('brand_new', 'used');
create type public.drive_type as enum ('2wd', '4wd');
create type public.rental_period as enum ('daily', 'weekly', 'monthly', 'seasonal');

create type public.feed_group as enum ('feed', 'crop', 'other');
comment on type public.feed_group is 'feed (Yem), crop (Tarımsal Ürün), other (Diğer).';
create type public.feed_type as enum (
  'dairy_feed', 'fattening_feed', 'calf_feed', 'barley', 'wheat', 'corn', 'corn_silage',
  'alfalfa', 'straw', 'hay', 'seed', 'fertilizer', 'other'
);
comment on type public.feed_type is
  'dairy_feed (Süt Yemi), fattening_feed (Besi Yemi), calf_feed (Buzağı Yemi), barley (Arpa), wheat (Buğday), corn (Mısır), corn_silage (Mısır Silajı), alfalfa (Yonca), straw (Saman), hay (Kuru Ot), seed (Tohum), fertilizer (Gübre), other.';
create type public.feed_unit as enum ('bag', 'ton', 'bale', 'kg');

create type public.job_side as enum ('employer', 'seeker');
comment on type public.job_side is 'employer ("Çoban Aranıyor" — rozet "İşveren"), seeker ("Çoban İş Arıyorum" — rozet "Çoban").';
create type public.job_position as enum (
  'shepherd', 'farm_worker', 'milker', 'tractor_operator', 'herd_manager', 'seasonal_worker', 'other'
);
create type public.salary_period as enum ('monthly', 'daily', 'seasonal');

create type public.vet_provider_type as enum ('vet', 'clinic');
create type public.vet_listing_type as enum ('provider', 'service');
comment on type public.vet_listing_type is 'provider (hekim / klinik tanıtımı — "Veterinerler" sekmesi), service (belirli bir hizmet — "Hizmetler" sekmesi).';
create type public.vet_service as enum (
  'examination', 'vaccination', 'treatment', 'mass_vaccination', 'emergency_birth',
  'ultrasound', 'insemination', 'surgery', 'hoof_care', 'lab_test'
);
comment on type public.vet_service is
  'examination (Muayene), vaccination (Aşı), treatment (Tedavi), mass_vaccination (Toplu Aşılama), emergency_birth (7/24 Acil Doğum), ultrasound (Ultrason / Gebelik), insemination (Suni Tohumlama), surgery (Operasyon), hoof_care (Tırnak Bakımı), lab_test (Laboratuvar).';

create type public.transport_type as enum ('livestock', 'produce');
create type public.vehicle_type as enum ('pickup', 'truck', 'semi', 'double_deck');
comment on type public.vehicle_type is 'pickup (Kamyonet), truck (Kamyon), semi (Tır), double_deck (Çift Katlı Tır).';

-- ── Sözlük tabloları ───────────────────────────────────────────────────────
create table public.breeds (
  id smallint generated by default as identity primary key,
  species public.animal_species not null,
  name text not null,
  slug text not null unique,
  sort_order smallint not null default 100,
  is_active boolean not null default true,
  name_normalized text generated always as (private.tr_normalize(name)) stored
);

comment on table public.breeds is 'Hayvan ırkları sözlüğü (süzgeç ve otomatik tamamlama). İlanlarda ırk serbest metindir; eşleşme breed_slug üzerinden yapılır.';
comment on column public.breeds.sort_order is 'Küçük olan önce listelenir (yaygın ırklar başta).';

create index breeds_species_idx on public.breeds (species, sort_order, name);
create index breeds_name_prefix_idx on public.breeds (name_normalized text_pattern_ops);

create table public.machinery_brands (
  id smallint generated by default as identity primary key,
  name text not null,
  slug text not null unique,
  sort_order smallint not null default 100,
  is_active boolean not null default true,
  name_normalized text generated always as (private.tr_normalize(name)) stored
);

comment on table public.machinery_brands is 'Tarım makinesi markaları sözlüğü (süzgeç ve otomatik tamamlama).';
create index machinery_brands_name_prefix_idx on public.machinery_brands (name_normalized text_pattern_ops);

-- ── İlanlar ────────────────────────────────────────────────────────────────
create sequence private.listing_public_no_seq start with 10001;

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  public_no bigint not null unique default nextval('private.listing_public_no_seq'),
  slug text not null unique,
  kind public.listing_kind not null,
  status public.listing_status not null default 'pending',
  owner_id uuid not null constraint listings_owner_id_fkey references public.profiles (id) on delete cascade,
  organization_id uuid references public.organizations (id) on delete set null,
  title text not null check (char_length(title) between 5 and 120),
  description text not null default '' check (char_length(description) <= 5000),
  price numeric(14, 2) check (price >= 0),
  price_unit public.price_unit not null default 'total',
  negotiable boolean not null default false,
  province_id smallint not null references public.provinces (id),
  district_id integer references public.districts (id),
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  location_approximate boolean not null default false,
  address_text text check (address_text is null or char_length(address_text) <= 300),
  geog extensions.geography(Point, 4326) generated always as (
    extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography
  ) stored,
  cover_path text,
  photo_count smallint not null default 0,
  is_featured boolean not null default false,
  featured_until timestamptz,
  is_urgent boolean not null default false,
  view_count integer not null default 0 check (view_count >= 0),
  favorite_count integer not null default 0 check (favorite_count >= 0),
  search_text text not null default '',
  risk_score smallint not null default 0 check (risk_score between 0 and 100),
  risk_reasons text[] not null default '{}',
  reject_reason text,
  moderated_by uuid references auth.users (id) on delete set null,
  moderated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz,
  expires_at timestamptz,
  sold_at timestamptz,
  sold_price numeric(14, 2),
  closed_at timestamptz,
  client_id uuid,
  deleted_at timestamptz
);

comment on table public.listings is
  'Tüm ilan türlerinin ortak sütunları. Türe özel alanlar listing_<tür> tablolarında (1:1). Yazma yalnızca RPC ile.';
comment on column public.listings.public_no is 'İnsan dostu "İlan No" (10001''den başlar).';
comment on column public.listings.slug is 'SEO slug: <başlık>-<il>-<ilçe>-<ilan no>. Başlık / konum değişince yeniden üretilir; kalıcı anahtar sondaki ilan numarasıdır.';
comment on column public.listings.status is 'Yeni ilan pending doğar; pending → active / rejected yalnızca personel. Geçişleri tetikleyici denetler.';
comment on column public.listings.organization_id is 'İlan sahibinin (varsa) kurumu; oluşturulurken profilden kopyalanır.';
comment on column public.listings.price is 'Fiyat (TRY). NULL = "fiyat sorunuz" / görüşülür.';
comment on column public.listings.price_unit is 'Fiyatın birimi (toplam, baş başına, kg, ton, günlük …).';
comment on column public.listings.negotiable is 'Pazarlık payı var.';
comment on column public.listings.lat is 'Enlem. Kullanıcı nokta seçmediyse ilçe / il merkezinden doldurulur (location_approximate = true).';
comment on column public.listings.location_approximate is 'true: koordinat kullanıcıdan değil ilçe / il merkezinden geldi.';
comment on column public.listings.geog is 'lat/lng değerinden üretilen nokta; "X km içinde" sorguları için GiST dizinli.';
comment on column public.listings.cover_path is 'İlk fotoğrafın listing-photos kovasındaki yolu (kart görseli). listing_photos ile birlikte RPC günceller.';
comment on column public.listings.risk_score is 'Sahte / spam riski (0..100); private.score_listing_risk() hesaplar. Ayardaki eşiğin altındaki ilan kendiliğinden yayına girer, üstündeki moderasyon kuyruğunda bekler.';
comment on column public.listings.risk_reasons is 'Risk puanını yükselten nedenler (moderatöre gösterilir).';
comment on column public.listings.client_id is 'İstemcinin ürettiği istek kimliği: aynı form iki kez gönderilirse ikinci ilan açılmaz.';
comment on column public.listings.sold_price is 'Satıldı işaretlendiği andaki fiyat (kurumsal satış istatistiği).';
comment on column public.listings.closed_at is 'Yayından çıktığı an (satış, süre dolumu, kaldırma); yeniden yayınlanınca silinir. Geçmişe dönük yayın sayısı için.';
comment on column public.listings.is_featured is 'Vitrin ilanı. Yalnızca personel / ödeme modülü ayarlar; featured_until geçince iş kapatır.';
comment on column public.listings.is_urgent is '"Acil" etiketi.';
comment on column public.listings.view_count is 'Görüntülenme sayısı. listing_view_events tablosundan zamanlanmış işle toplanır (anlık değildir).';
comment on column public.listings.favorite_count is 'Favoriye eklenme sayısı; favorites tetikleyicisi günceller.';
comment on column public.listings.search_text is 'Arama metni: search_normalize(başlık + ırk / marka / model + il + ilçe). Tetikleyici üretir; GIN trigram dizinli.';
comment on column public.listings.reject_reason is 'Moderatörün ret gerekçesi (yalnızca sahibine gösterilir). İlan yeniden onaylanana kadar silinmez: reddedilmiş ilan otomatik onaya giremez.';
comment on column public.listings.published_at is 'Yayına alındığı an (30 günden eskiyse yeniden yayında tazelenir). Liste sırası buna göredir.';
comment on column public.listings.expires_at is 'Yayın bitişi; geçince zamanlanmış iş expired yapar.';
comment on column public.listings.deleted_at is 'Yumuşak silme.';

-- Sıcak yollar: yayındaki ilanlar (kısmi dizinler)
create index listings_active_kind_province_idx
  on public.listings (kind, province_id, published_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_kind_idx
  on public.listings (kind, is_featured desc, published_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_newest_idx
  on public.listings (kind, published_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_kind_price_idx
  on public.listings (kind, price)
  where status = 'active' and deleted_at is null and price is not null;
create index listings_active_kind_views_idx
  on public.listings (kind, view_count desc)
  where status = 'active' and deleted_at is null;
create index listings_active_all_idx
  on public.listings (published_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_featured_idx
  on public.listings (published_at desc)
  where status = 'active' and deleted_at is null and is_featured;
create index listings_active_district_idx
  on public.listings (district_id, published_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_geog_idx
  on public.listings using gist (geog)
  where status = 'active' and deleted_at is null;
create index listings_active_search_trgm_idx
  on public.listings using gin (search_text extensions.gin_trgm_ops)
  where status = 'active' and deleted_at is null;
-- Sahip paneli, moderasyon kuyruğu, süre dolumu, FK'ler
create index listings_owner_idx on public.listings (owner_id, status, created_at desc);
create index listings_pending_queue_idx on public.listings (created_at) where status = 'pending';
create index listings_expiry_idx on public.listings (expires_at) where status = 'active';
create index listings_featured_until_idx on public.listings (featured_until) where is_featured;
create index listings_organization_idx on public.listings (organization_id) where organization_id is not null;
create index listings_province_idx on public.listings (province_id);
create index listings_district_idx on public.listings (district_id);
create unique index listings_client_id_idx on public.listings (owner_id, client_id) where client_id is not null;

-- ── Türe özel ayrıntı tabloları ────────────────────────────────────────────
create table public.listing_animals (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  animal_class public.animal_class not null,
  species public.animal_species not null,
  purposes public.animal_purpose[] not null default '{}',
  breed text check (breed is null or char_length(breed) <= 80),
  breed_slug text generated always as (private.slugify(breed)) stored,
  gender public.gender,
  age_months smallint check (age_months between 0 and 600),
  weight_kg numeric(7, 1) check (weight_kg > 0 and weight_kg < 5000),
  quantity integer not null default 1 check (quantity between 1 and 100000),
  ear_tag_no text check (ear_tag_no is null or char_length(ear_tag_no) <= 30),
  ear_tag_verified boolean not null default false,
  vaccinated boolean not null default false,
  health_report boolean not null default false,
  pregnant boolean,
  pregnancy_months smallint check (pregnancy_months between 0 and 11),
  with_offspring boolean not null default false,
  pedigree_registered boolean not null default false,
  daily_milk_liters numeric(5, 1) check (daily_milk_liters between 0 and 200),
  lactation_no smallint check (lactation_no between 0 and 30),
  herd_animal_id uuid
);

comment on table public.listing_animals is 'Hayvan ilanı ayrıntıları (kind = animal).';
comment on column public.listing_animals.animal_class is 'Büyükbaş / küçükbaş. Verilmezse türden türetilir.';
comment on column public.listing_animals.purposes is 'Kullanım amaçları (birden çok olabilir): Damızlık, Kurbanlık, Süt Hayvanı, Besilik.';
comment on column public.listing_animals.with_offspring is 'Yavrulu (kuzulu / buzağılı).';
comment on column public.listing_animals.pedigree_registered is 'Soy kütüğü kayıtlı.';
comment on column public.listing_animals.breed is 'Irk (serbest metin, ör. "Simental").';
comment on column public.listing_animals.breed_slug is 'slugify(breed): süzgeç ve sayım anahtarı (breeds.slug ile eşleşir).';
comment on column public.listing_animals.age_months is 'Yaş (ay).';
comment on column public.listing_animals.weight_kg is 'Canlı ağırlık (kg).';
comment on column public.listing_animals.quantity is 'Baş sayısı.';
comment on column public.listing_animals.ear_tag_no is 'Küpe numarası.';
comment on column public.listing_animals.ear_tag_verified is 'Küpe numarası doğrulandı (sürü modülü / personel işler; istemci yazamaz).';
comment on column public.listing_animals.health_report is 'Veteriner sağlık raporu var.';
comment on column public.listing_animals.pregnant is 'Gebe (bilinmiyorsa NULL).';
comment on column public.listing_animals.daily_milk_liters is 'Günlük süt verimi (litre).';
comment on column public.listing_animals.lactation_no is 'Laktasyon sayısı.';
comment on column public.listing_animals.herd_animal_id is 'Sürü yönetimi modülündeki hayvan kaydı (FK''yi o modül ekler).';

create index listing_animals_class_idx on public.listing_animals (animal_class);
create index listing_animals_purposes_idx on public.listing_animals using gin (purposes);
create index listing_animals_species_breed_idx on public.listing_animals (species, breed_slug);
create index listing_animals_breed_idx on public.listing_animals (breed_slug);
create index listing_animals_age_idx on public.listing_animals (age_months);
create index listing_animals_weight_idx on public.listing_animals (weight_kg);
create index listing_animals_herd_animal_idx on public.listing_animals (herd_animal_id) where herd_animal_id is not null;

create table public.listing_machinery (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  category public.machinery_category not null default 'other',
  brand text check (brand is null or char_length(brand) <= 60),
  brand_slug text generated always as (private.slugify(brand)) stored,
  model text check (model is null or char_length(model) <= 80),
  model_year smallint check (model_year between 1950 and 2100),
  working_hours integer check (working_hours >= 0),
  horsepower smallint check (horsepower between 1 and 2000),
  capacity_label text check (capacity_label is null or char_length(capacity_label) <= 40),
  condition public.machine_condition not null default 'used',
  has_cabin boolean,
  drive_type public.drive_type,
  rental_period public.rental_period,
  with_operator boolean not null default false,
  min_days smallint check (min_days between 1 and 365),
  deposit_amount numeric(14, 2) check (deposit_amount >= 0),
  fuel_included boolean,
  equipment_note text check (equipment_note is null or char_length(equipment_note) <= 120)
);

comment on table public.listing_machinery is 'Makine ilanı ayrıntıları (kind = machinery VE rental). rental_* sütunları yalnızca kiralamada doludur.';
comment on column public.listing_machinery.brand_slug is 'slugify(brand): süzgeç ve sayım anahtarı (machinery_brands.slug ile eşleşir).';
comment on column public.listing_machinery.working_hours is 'Çalışma saati.';
comment on column public.listing_machinery.capacity_label is 'Kapasite etiketi (serbest metin, ör. "10 ton").';
comment on column public.listing_machinery.rental_period is 'Kiralama dönemi (kind = rental).';
comment on column public.listing_machinery.with_operator is 'Operatörlü kiralama.';
comment on column public.listing_machinery.min_days is 'En az kiralama süresi (gün).';
comment on column public.listing_machinery.deposit_amount is 'Depozito (TRY).';
comment on column public.listing_machinery.fuel_included is 'Kiralamada yakıt dahil (belirtilmediyse NULL).';
comment on column public.listing_machinery.equipment_note is 'Birlikte verilen ekipman (ör. "Pulluk, diskaro").';

create index listing_machinery_category_brand_idx on public.listing_machinery (category, brand_slug);
create index listing_machinery_brand_idx on public.listing_machinery (brand_slug);
create index listing_machinery_year_idx on public.listing_machinery (model_year);
create index listing_machinery_hours_idx on public.listing_machinery (working_hours);
create index listing_machinery_rental_idx on public.listing_machinery (rental_period) where rental_period is not null;

create table public.listing_feed (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  feed_groups public.feed_group[] not null default '{feed}' check (cardinality(feed_groups) > 0),
  feed_type public.feed_type not null default 'other',
  unit public.feed_unit not null default 'ton',
  package_weight_kg numeric(7, 2) check (package_weight_kg > 0),
  protein_pct numeric(4, 1) check (protein_pct between 0 and 100),
  stock_quantity numeric(12, 2) check (stock_quantity >= 0),
  min_order_quantity numeric(12, 2) check (min_order_quantity >= 0),
  wholesale boolean not null default false,
  delivery_included boolean not null default false,
  organic boolean not null default false,
  certified boolean not null default false,
  harvest_year smallint check (harvest_year between 2000 and 2100)
);

comment on table public.listing_feed is 'Yem ve tarımsal ürün ilanı ayrıntıları (kind = feed).';
comment on column public.listing_feed.feed_groups is 'Listelendiği sekmeler (Yem / Tarımsal Ürün / Diğer); verilmezse türden türetilir (ör. arpa → ikisi de).';
comment on column public.listing_feed.unit is 'Satış birimi: bag (çuval), ton, bale (balya), kg.';
comment on column public.listing_feed.package_weight_kg is 'Bir çuval / balyanın ağırlığı (kg).';
comment on column public.listing_feed.protein_pct is 'Ham protein oranı (%).';
comment on column public.listing_feed.stock_quantity is 'Stok (unit cinsinden).';
comment on column public.listing_feed.wholesale is 'Toptan satış.';
comment on column public.listing_feed.delivery_included is 'Nakliye fiyata dahil.';

create index listing_feed_groups_idx on public.listing_feed using gin (feed_groups);
create index listing_feed_type_idx on public.listing_feed (feed_type);

create table public.listing_jobs (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  side public.job_side not null,
  "position" public.job_position not null default 'shepherd',
  cattle_count integer check (cattle_count >= 0),
  sheep_count integer check (sheep_count >= 0),
  experience_years smallint check (experience_years between 0 and 80),
  salary_min numeric(14, 2) check (salary_min >= 0),
  salary_max numeric(14, 2) check (salary_max >= 0),
  salary_period public.salary_period not null default 'monthly',
  insurance boolean not null default false,
  accommodation boolean not null default false,
  family_housing boolean not null default false,
  meals boolean not null default false,
  seasonal boolean not null default false,
  worker_count smallint check (worker_count between 1 and 1000),
  start_date date,
  verified_reference_count smallint not null default 0 check (verified_reference_count >= 0),
  animal_count integer generated always as (coalesce(cattle_count, 0) + coalesce(sheep_count, 0)) stored,
  check (salary_min is null or salary_max is null or salary_min <= salary_max)
);

comment on table public.listing_jobs is 'Çoban / tarım işçisi ilanı ayrıntıları (kind = job).';
comment on column public.listing_jobs.side is 'employer = işveren çoban arıyor; seeker = çoban iş arıyor.';
comment on column public.listing_jobs.cattle_count is 'Bakılacak / bakabildiği büyükbaş sayısı.';
comment on column public.listing_jobs.sheep_count is 'Bakılacak / bakabildiği küçükbaş sayısı.';
comment on column public.listing_jobs.insurance is 'SSK / sigorta yapılır.';
comment on column public.listing_jobs.accommodation is 'Konaklama sağlanır.';
comment on column public.listing_jobs.family_housing is 'Aile ile konaklama uygundur.';
comment on column public.listing_jobs.meals is 'Yemek sağlanır.';
comment on column public.listing_jobs.verified_reference_count is 'Doğrulanmış referans sayısı (personel işler; istemci yazamaz).';
comment on column public.listing_jobs.animal_count is 'cattle_count + sheep_count (süzgeç için üretilmiş sütun).';

create index listing_jobs_side_position_idx on public.listing_jobs (side, "position");
create index listing_jobs_salary_idx on public.listing_jobs (salary_max);
create index listing_jobs_animal_count_idx on public.listing_jobs (animal_count);

create table public.listing_vet (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  listing_type public.vet_listing_type not null default 'provider',
  provider_type public.vet_provider_type not null default 'vet',
  clinic_name text check (clinic_name is null or char_length(clinic_name) <= 120),
  services public.vet_service[] not null default '{}',
  emergency_247 boolean not null default false,
  license_verified boolean not null default false,
  service_radius_km smallint not null default 50 check (service_radius_km between 1 and 1000),
  consultation_fee numeric(14, 2) check (consultation_fee >= 0),
  experience_years smallint check (experience_years between 0 and 80)
);

comment on table public.listing_vet is 'Veteriner hizmeti ilanı ayrıntıları (kind = vet).';
comment on column public.listing_vet.services is 'Verilen hizmetler (vet_service dizisi, GIN dizinli).';
comment on column public.listing_vet.emergency_247 is '7/24 acil hizmet.';
comment on column public.listing_vet.license_verified is 'Diploma / oda kaydı doğrulandı (ilan sahibinin vet_verified rozetinden gelir; istemci yazamaz).';
comment on column public.listing_vet.service_radius_km is 'Hizmet yarıçapı (km).';
comment on column public.listing_vet.consultation_fee is 'Muayene ücreti (TRY).';

create index listing_vet_services_idx on public.listing_vet using gin (services);
create index listing_vet_type_idx on public.listing_vet (listing_type, provider_type);
create index listing_vet_emergency_idx on public.listing_vet (listing_id) where emergency_247;

create table public.listing_transport (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  transport_type public.transport_type not null default 'livestock',
  vehicle_type public.vehicle_type not null default 'truck',
  capacity_large_animals smallint check (capacity_large_animals >= 0),
  capacity_small_animals smallint check (capacity_small_animals >= 0),
  capacity_tons numeric(6, 2) check (capacity_tons >= 0),
  has_ramp boolean not null default false,
  has_ventilation boolean not null default false,
  has_permit boolean not null default false,
  origin_province_id smallint constraint listing_transport_origin_province_id_fkey references public.provinces (id),
  destination_province_id smallint constraint listing_transport_destination_province_id_fkey references public.provinces (id),
  is_return_trip boolean not null default false,
  available_from date,
  price_per_km numeric(10, 2) check (price_per_km >= 0)
);

comment on table public.listing_transport is 'Nakliye ilanı ayrıntıları (kind = transport).';
comment on column public.listing_transport.capacity_large_animals is 'Büyükbaş kapasitesi (baş).';
comment on column public.listing_transport.capacity_small_animals is 'Küçükbaş kapasitesi (baş).';
comment on column public.listing_transport.has_permit is 'Hayvan nakil yetki belgesi var (beyan).';
comment on column public.listing_transport.is_return_trip is 'Boş dönüş ilanı (indirimli).';
comment on column public.listing_transport.available_from is 'Müsait olduğu tarih.';

create index listing_transport_type_vehicle_idx on public.listing_transport (transport_type, vehicle_type);
create index listing_transport_route_idx on public.listing_transport (origin_province_id, destination_province_id);
create index listing_transport_destination_idx on public.listing_transport (destination_province_id);
create index listing_transport_return_idx on public.listing_transport (listing_id) where is_return_trip;

-- ── Fotoğraflar ────────────────────────────────────────────────────────────
create table public.listing_photos (
  id bigint generated always as identity primary key,
  listing_id uuid not null references public.listings (id) on delete cascade,
  path text not null check (char_length(path) <= 300),
  width integer check (width > 0),
  height integer check (height > 0),
  "position" smallint not null default 0 check ("position" >= 0),
  created_at timestamptz not null default now(),
  unique (listing_id, "position")
);

comment on table public.listing_photos is 'İlan fotoğrafları (position sırasıyla; 0 = kapak). RPC, listings.cover_path ve photo_count ile birlikte günceller.';
comment on column public.listing_photos.path is 'listing-photos kovasındaki yol: <uid>/<dosya>.jpg. Aynı adın "_k" ekli küçük hâli liste kartlarında kullanılır (<dosya>_k.jpg).';
create index listing_photos_path_idx on public.listing_photos (path);

create index listing_photos_listing_idx on public.listing_photos (listing_id, "position");

-- RLS: tablolar API rollerine kapalıdır (05_platform → lock_tables). Yalnızca
-- sözlükler (breeds, machinery_brands) herkese açık okunur.
alter table public.breeds enable row level security;
alter table public.machinery_brands enable row level security;
alter table public.listings enable row level security;
alter table public.listing_animals enable row level security;
alter table public.listing_machinery enable row level security;
alter table public.listing_feed enable row level security;
alter table public.listing_jobs enable row level security;
alter table public.listing_vet enable row level security;
alter table public.listing_transport enable row level security;
alter table public.listing_photos enable row level security;

create policy breeds_select_all on public.breeds
  for select to anon, authenticated using (true);
create policy machinery_brands_select_all on public.machinery_brands
  for select to anon, authenticated using (true);
revoke all on public.breeds, public.machinery_brands from anon, authenticated;

-- ════════════════════════════════════════════════════════════════════════════
--  Türetilmiş metinler
-- ════════════════════════════════════════════════════════════════════════════
-- Yem türünden varsayılan sekmeler.
create or replace function private.feed_groups_of(p_type public.feed_type)
returns public.feed_group[]
language sql
immutable
as $$
  select case p_type
    when 'dairy_feed' then '{feed}'
    when 'fattening_feed' then '{feed}'
    when 'calf_feed' then '{feed}'
    when 'barley' then '{feed,crop}'
    when 'wheat' then '{crop}'
    when 'corn' then '{feed,crop}'
    when 'corn_silage' then '{feed,crop}'
    when 'alfalfa' then '{feed}'
    when 'straw' then '{feed}'
    when 'hay' then '{feed}'
    when 'seed' then '{crop}'
    when 'fertilizer' then '{other,crop}'
    else '{other}'
  end::public.feed_group[]
$$;

-- İlanın ayrıntı alanlarından aranabilir Türkçe sözcükler ("büyükbaş damızlık simental dişi").
create or replace function private.listing_detail_words(p_listing_id uuid, p_kind public.listing_kind)
returns text
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v text;
begin
  case p_kind
    when 'animal' then
      select concat_ws(' ', a.breed,
        case a.animal_class when 'large_ruminant' then 'büyükbaş' when 'small_ruminant' then 'küçükbaş' end,
        case a.species when 'cattle' then 'sığır inek' when 'buffalo' then 'manda'
                       when 'sheep' then 'koyun' when 'goat' then 'keçi' end,
        case when 'breeding' = any (a.purposes) then 'damızlık' end,
        case when 'sacrificial' = any (a.purposes) then 'kurbanlık' end,
        case when 'dairy' = any (a.purposes) then 'süt hayvanı' end,
        case when 'fattening' = any (a.purposes) then 'besilik' end,
        case when a.pregnant then 'gebe' end)
      into v from public.listing_animals a where a.listing_id = p_listing_id;
    when 'machinery', 'rental' then
      select concat_ws(' ', m.brand, m.model, m.model_year,
        case m.category when 'tractor' then 'traktör' when 'combine' then 'biçerdöver'
          when 'trailer' then 'römork' when 'baler' then 'balya makinesi' when 'seeder' then 'ekim makinesi'
          when 'plough' then 'pulluk' when 'sprayer' then 'ilaçlama makinesi' when 'irrigation' then 'sulama'
          when 'milking' then 'süt sağım makinesi' else 'ekipman' end,
        case when p_kind = 'rental' then 'kiralık' else 'satılık' end)
      into v from public.listing_machinery m where m.listing_id = p_listing_id;
    when 'feed' then
      select case f.feed_type when 'dairy_feed' then 'süt yemi' when 'fattening_feed' then 'besi yemi'
          when 'calf_feed' then 'buzağı yemi' when 'barley' then 'arpa' when 'wheat' then 'buğday'
          when 'corn' then 'mısır' when 'corn_silage' then 'mısır silajı' when 'alfalfa' then 'yonca balyası'
          when 'straw' then 'saman' when 'hay' then 'kuru ot' when 'seed' then 'tohum'
          when 'fertilizer' then 'gübre' else 'ürün' end
      into v from public.listing_feed f where f.listing_id = p_listing_id;
    when 'job' then
      select concat_ws(' ',
        case j."position" when 'shepherd' then 'çoban' when 'farm_worker' then 'tarım işçisi'
          when 'milker' then 'sağımcı' when 'tractor_operator' then 'traktör şoförü operatör'
          when 'herd_manager' then 'sürü yöneticisi' when 'seasonal_worker' then 'mevsimlik işçi' end,
        case j.side when 'employer' then 'iş veren aranıyor' else 'iş arayan' end)
      into v from public.listing_jobs j where j.listing_id = p_listing_id;
    when 'vet' then
      select concat_ws(' ', t.clinic_name, 'veteriner',
        case when t.provider_type = 'clinic' then 'klinik' else 'hekim' end,
        case when t.emergency_247 then 'acil' end,
        (select string_agg(case s when 'examination' then 'muayene' when 'vaccination' then 'aşı'
            when 'treatment' then 'tedavi' when 'mass_vaccination' then 'toplu aşılama'
            when 'emergency_birth' then 'acil doğum' when 'ultrasound' then 'ultrason gebelik'
            when 'insemination' then 'suni tohumlama' when 'surgery' then 'operasyon'
            when 'hoof_care' then 'tırnak bakımı' else 'laboratuvar' end, ' ')
         from unnest(t.services) s))
      into v from public.listing_vet t where t.listing_id = p_listing_id;
    when 'transport' then
      select concat_ws(' ', 'nakliye',
        case t.transport_type when 'livestock' then 'hayvan nakli' else 'ürün nakli' end,
        case t.vehicle_type when 'pickup' then 'kamyonet' when 'truck' then 'kamyon' else 'tır' end,
        case when t.is_return_trip then 'boş dönüş' end,
        (select p.name from public.provinces p where p.id = t.origin_province_id),
        (select p.name from public.provinces p where p.id = t.destination_province_id))
      into v from public.listing_transport t where t.listing_id = p_listing_id;
    else
      v := null;
  end case;
  return v;
end
$$;

-- Baştaki boşluk bilinçlidir: "% sözcük%" kalıbı sözcük başından eşleşir.
create or replace function private.listing_search_text(
  p_listing_id uuid,
  p_kind public.listing_kind,
  p_title text,
  p_province_id integer,
  p_district_id integer
)
returns text
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select ' ' || coalesce(private.search_normalize(concat_ws(' ',
    p_title,
    private.listing_detail_words(p_listing_id, p_kind),
    (select p.name from public.provinces p where p.id = p_province_id),
    (select d.name from public.districts d where d.id = p_district_id)
  )), '')
$$;

comment on function private.listing_search_text(uuid, public.listing_kind, text, integer, integer) is
  'listings.search_text değerini üretir: başlık + türe özel Türkçe sözcükler + il + ilçe (normalleştirilmiş, başında boşluk).';

create or replace function private.listing_slug(
  p_title text, p_province_id integer, p_district_id integer, p_public_no bigint
)
returns text
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select concat_ws('-',
    nullif(btrim(left(private.slugify(p_title), 80), '-'), ''),
    (select p.slug from public.provinces p where p.id = p_province_id),
    (select d.slug from public.districts d where d.id = p_district_id),
    p_public_no::text)
$$;

comment on function private.listing_slug(text, integer, integer, bigint) is
  'İlan slug''ı: <başlık>-<il>-<ilçe>-<ilan no> (ör. satilik-simental-duve-erzurum-oltu-10482).';

-- ════════════════════════════════════════════════════════════════════════════
--  Durum makinesi ve tetikleyiciler
-- ════════════════════════════════════════════════════════════════════════════
-- Sahip / personel / sistem için izinli durum geçişleri.
create or replace function private.listing_transition_allowed(
  p_old public.listing_status,
  p_new public.listing_status,
  p_actor text
)
returns boolean
language sql
immutable
as $$
  select case p_actor
    when 'system' then true
    when 'staff' then
      p_new = 'archived'
      or (p_old, p_new) in (
        ('pending', 'active'), ('pending', 'rejected'),
        ('active', 'rejected'), ('active', 'expired'), ('active', 'pending'),
        ('reserved', 'rejected'),
        ('rejected', 'pending'), ('rejected', 'active'),
        ('expired', 'active'))
    when 'owner' then
      (p_old, p_new) in (
        ('draft', 'pending'), ('draft', 'archived'),
        ('pending', 'draft'), ('pending', 'archived'),
        ('active', 'reserved'), ('active', 'sold'), ('active', 'archived'),
        ('reserved', 'active'), ('reserved', 'sold'), ('reserved', 'archived'),
        ('rejected', 'pending'), ('rejected', 'draft'), ('rejected', 'archived'),
        ('expired', 'pending'), ('expired', 'archived'),
        ('sold', 'archived'),
        ('archived', 'pending'))
    else false
  end
$$;

comment on function private.listing_transition_allowed(public.listing_status, public.listing_status, text) is
  'Durum geçiş tablosu. Sahip: draft↔pending, active↔reserved, active/reserved→sold, rejected/expired/archived→pending, her şey→archived. Personel: pending→active/rejected, active→rejected/pending, rejected/expired→active, her şey→archived. Sistem: serbest.';

-- İşlemi kim yapıyor? th.system_action yalnızca bu dosyadaki işlevler tarafından
-- işlem içinde açılır (otomatik onay, yeniden moderasyon); istemci ayarlayamaz.
create or replace function private.listing_actor(p_owner_id uuid)
returns text
language sql
stable
set search_path = ''
as $$
  select case
    when private.is_system() or coalesce(current_setting('th.system_action', true), '') = 'on' then 'system'
    when private.is_staff() then 'staff'
    when p_owner_id = auth.uid() then 'owner'
    when coalesce(current_setting('th.org_editor', true), '') = auth.uid()::text then 'owner'
    else 'none' end
$$;

-- İlanı kim düzenleyebilir? Sahibi, personel ve ilan bir kuruma aitse kurumun
-- sahip / yönetici / editör rolündeki üyeleri. Kurum üyesi, sahip haklarıyla işlem yapar.
create or replace function private.can_edit_listing(l public.listings)
returns boolean
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if l.owner_id = auth.uid() or private.is_staff() then
    return true;
  end if;
  if l.organization_id is not null and private.org_role(l.organization_id) in ('owner', 'admin', 'editor') then
    perform set_config('th.org_editor', auth.uid()::text, true);
    return true;
  end if;
  return false;
end
$$;

create or replace function private.listings_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_owner public.profiles;
  v_limit integer;
  v_recent integer;
  v_pt record;
begin
  if not private.is_system() then
    select * into v_owner from public.profiles where id = new.owner_id;
    if new.owner_id is distinct from auth.uid() and not private.is_staff() then
      perform private.raise_error('forbidden', 'Yalnızca kendi adınıza ilan verebilirsiniz.', '42501');
    end if;
    if not private.is_staff() then
      if v_owner.is_suspended or v_owner.deleted_at is not null then
        perform private.raise_error('account_suspended', 'Hesabınız askıya alındığı için ilan veremezsiniz.', '42501');
      end if;

      -- Günlük ilan sınırı (spam freni)
      v_limit := case
        when v_owner.role in ('enterprise', 'dealer') or v_owner.organization_id is not null
          then private.setting_int('listing_daily_limit_enterprise', 50)
        else private.setting_int('listing_daily_limit', 10)
      end;
      select count(*) into v_recent
      from public.listings l
      where l.owner_id = new.owner_id and l.created_at > now() - interval '24 hours';
      -- Kurumsal toplu yükleme (16) taslak açar ve kendi sınırını uygular.
      if v_recent >= v_limit and coalesce(current_setting('th.bulk_import', true), '') <> 'on' then
        perform private.raise_error('listing_daily_limit',
          format('Günlük ilan sınırına ulaştınız (24 saatte en fazla %s ilan).', v_limit));
      end if;
    end if;
    -- Yeni ilan daima taslak ya da moderasyon bekler; yayına private.moderate_listing alır.
    if new.status not in ('draft', 'pending') then
      new.status := 'pending';
    end if;
    new.is_featured := false;
    new.featured_until := null;
    new.published_at := null;
    new.expires_at := null;
    new.moderated_by := null;
    new.moderated_at := null;
    new.reject_reason := null;
    new.view_count := 0;
    new.favorite_count := 0;
    new.organization_id := coalesce(new.organization_id, v_owner.organization_id);
  end if;

  perform private.check_place(new.province_id, new.district_id);

  -- Nokta seçilmediyse ilçe / il merkezi
  if new.lat is null or new.lng is null then
    select * into v_pt from private.place_point(new.province_id, new.district_id);
    new.lat := v_pt.lat;
    new.lng := v_pt.lng;
    new.location_approximate := true;
  end if;

  if new.status = 'active' then
    new.published_at := coalesce(new.published_at, now());
    new.expires_at := coalesce(new.expires_at,
      now() + make_interval(days => private.setting_int('listing_lifetime_days', 60)));
  end if;

  new.title := btrim(regexp_replace(new.title, '\s+', ' ', 'g'));
  new.slug := private.listing_slug(new.title, new.province_id, new.district_id, new.public_no);
  new.search_text := private.listing_search_text(new.id, new.kind, new.title, new.province_id, new.district_id);
  return new;
end
$$;

create or replace function private.listings_before_update()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_actor text;
  v_pt record;
begin
  if (new.id, new.public_no, new.kind, new.owner_id) is distinct from (old.id, old.public_no, old.kind, old.owner_id)
     and not private.is_system() then
    perform private.raise_error('immutable_column', 'İlanın kimliği, numarası, türü ve sahibi değiştirilemez.');
  end if;

  -- Durum geçişi
  if new.status is distinct from old.status then
    v_actor := private.listing_actor(old.owner_id);
    if not private.listing_transition_allowed(old.status, new.status, v_actor)
       -- personel kendi ilanında sahip haklarını da kullanabilir
       and not (v_actor = 'staff' and old.owner_id = auth.uid()
                and private.listing_transition_allowed(old.status, new.status, 'owner')) then
      perform private.raise_error('invalid_status_transition', 'İlan bu duruma geçirilemez.');
    end if;

    if v_actor = 'staff' and (old.status = 'pending' or new.status in ('active', 'rejected')) then
      new.moderated_by := auth.uid();
      new.moderated_at := now();
    end if;
    if new.status in ('active', 'reserved') then
      new.closed_at := null;
    elsif old.status in ('active', 'reserved') then
      new.closed_at := now();
    end if;
    if new.status = 'active' then
      new.reject_reason := null;
      -- Uzun süre sonra yeniden yayınlanan ilan listede yeniden öne gelir; sık sık
      -- kaldırıp yayınlamak ise sırayı değiştirmez.
      if old.published_at is null or old.published_at < now() - interval '30 days' then
        new.published_at := now();
      end if;
      if old.status in ('pending', 'rejected', 'expired') and (old.expires_at is null or old.expires_at < now() + interval '1 day') then
        new.expires_at := now() + make_interval(days => private.setting_int('listing_lifetime_days', 60));
      end if;
    end if;
    if new.status = 'sold' then
      new.sold_at := now();
      new.sold_price := new.price;
    end if;
    if new.status in ('sold', 'archived', 'rejected', 'expired') then
      new.is_featured := false;
      new.featured_until := null;
    end if;
  end if;

  -- Konum
  if (new.province_id, new.district_id) is distinct from (old.province_id, old.district_id) then
    perform private.check_place(new.province_id, new.district_id);
    -- Kullanıcı yeni nokta vermediyse ve eski nokta yaklaşıksa merkezi yenile
    if old.location_approximate and new.lat = old.lat and new.lng = old.lng then
      new.lat := null;
    end if;
  end if;
  if new.lat is null or new.lng is null then
    select * into v_pt from private.place_point(new.province_id, new.district_id);
    new.lat := v_pt.lat;
    new.lng := v_pt.lng;
    new.location_approximate := true;
  elsif new.lat is distinct from old.lat or new.lng is distinct from old.lng then
    new.location_approximate := false;
  end if;

  -- Slug + arama metni
  if (new.title, new.province_id, new.district_id) is distinct from (old.title, old.province_id, old.district_id) then
    new.title := btrim(regexp_replace(new.title, '\s+', ' ', 'g'));
    new.slug := private.listing_slug(new.title, new.province_id, new.district_id, new.public_no);
    new.search_text := private.listing_search_text(new.id, new.kind, new.title, new.province_id, new.district_id);
  end if;

  -- Sayaç güncellemeleri (favori / görüntülenme) updated_at'i oynatmaz
  if (new.view_count, new.favorite_count) is not distinct from (old.view_count, old.favorite_count) then
    new.updated_at := now();
  end if;
  return new;
end
$$;

-- profiles.listing_count + sahibine durum bildirimi
create or replace function private.listings_after_change()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_old boolean := tg_op <> 'INSERT' and old.status in ('active', 'reserved') and old.deleted_at is null;
  v_new boolean := tg_op <> 'DELETE' and new.status in ('active', 'reserved') and new.deleted_at is null;
  v_route jsonb;
begin
  if v_old and not v_new then
    update public.profiles set listing_count = greatest(listing_count - 1, 0) where id = old.owner_id;
  elsif v_new and not v_old then
    update public.profiles set listing_count = listing_count + 1 where id = new.owner_id;
  end if;

  if tg_op = 'UPDATE' and new.status is distinct from old.status and new.deleted_at is null then
    v_route := jsonb_build_object('route', '/ilan/' || new.slug, 'listing_id', new.id);
    if new.status = 'active' and old.status = 'pending' then
      perform private.notify(new.owner_id, 'listing_updates', 'listing.approved',
        'İlanın yayında', new.title, v_route);
    elsif new.status = 'rejected' then
      perform private.notify(new.owner_id, 'listing_updates', 'listing.rejected',
        'İlanın yayınlanmadı', coalesce(new.reject_reason, new.title),
        jsonb_build_object('route', '/profil', 'listing_id', new.id));
    elsif new.status = 'expired' then
      perform private.notify(new.owner_id, 'listing_updates', 'listing.expired',
        'İlanının süresi doldu', format('"%s" yayından kalktı. Tek dokunuşla yeniden yayınlayabilirsin.', new.title),
        jsonb_build_object('route', '/profil', 'listing_id', new.id));
    end if;
  end if;
  return null;
end
$$;

create trigger listings_before_insert
  before insert on public.listings
  for each row execute function private.listings_before_insert();
create trigger listings_before_update
  before update on public.listings
  for each row execute function private.listings_before_update();
create trigger listings_after_change
  after insert or delete or update of status, deleted_at on public.listings
  for each row execute function private.listings_after_change();

-- Ayrıntı satırı değişince arama metnini tazele.
create or replace function private.listing_detail_after_change()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  update public.listings l
  set search_text = private.listing_search_text(l.id, l.kind, l.title, l.province_id, l.district_id)
  where l.id = new.listing_id;
  return null;
end
$$;

create trigger listing_animals_refresh_search after insert or update on public.listing_animals
  for each row execute function private.listing_detail_after_change();
create trigger listing_machinery_refresh_search after insert or update on public.listing_machinery
  for each row execute function private.listing_detail_after_change();
create trigger listing_feed_refresh_search after insert or update on public.listing_feed
  for each row execute function private.listing_detail_after_change();
create trigger listing_jobs_refresh_search after insert or update on public.listing_jobs
  for each row execute function private.listing_detail_after_change();
create trigger listing_vet_refresh_search after insert or update on public.listing_vet
  for each row execute function private.listing_detail_after_change();
create trigger listing_transport_refresh_search after insert or update on public.listing_transport
  for each row execute function private.listing_detail_after_change();

-- ════════════════════════════════════════════════════════════════════════════
--  JSON biçimleri
-- ════════════════════════════════════════════════════════════════════════════
create or replace function private.listing_details_json(p_listing_id uuid, p_kind public.listing_kind)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v jsonb;
begin
  case p_kind
    when 'animal' then
      select to_jsonb(t) - 'listing_id' - 'herd_animal_id' into v from public.listing_animals t where t.listing_id = p_listing_id;
    when 'machinery', 'rental' then
      select to_jsonb(t) - 'listing_id' into v from public.listing_machinery t where t.listing_id = p_listing_id;
    when 'feed' then
      select to_jsonb(t) - 'listing_id' into v from public.listing_feed t where t.listing_id = p_listing_id;
    when 'job' then
      select to_jsonb(t) - 'listing_id' into v from public.listing_jobs t where t.listing_id = p_listing_id;
    when 'vet' then
      select to_jsonb(t) - 'listing_id' into v from public.listing_vet t where t.listing_id = p_listing_id;
    when 'transport' then
      select to_jsonb(t) - 'listing_id' || jsonb_build_object(
               'origin_province_name', (select p.name from public.provinces p where p.id = t.origin_province_id),
               'destination_province_name', (select p.name from public.provinces p where p.id = t.destination_province_id))
      into v from public.listing_transport t where t.listing_id = p_listing_id;
    else
      v := null;
  end case;
  return coalesce(v, '{}'::jsonb);
end
$$;

-- İlan kartı. Görünürlük denetimi ÇAĞIRANA aittir. Konum ~1 km'ye yuvarlanır:
-- satıcının tam yeri ilanda gösterilmez.
create or replace function private.listing_card_json(p_listing_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', l.id, 'public_no', l.public_no, 'slug', l.slug, 'kind', l.kind, 'status', l.status,
    'title', l.title, 'price', l.price, 'price_unit', l.price_unit, 'negotiable', l.negotiable,
    'place', private.place_json(l.province_id, l.district_id),
    'lat', round(l.lat::numeric, 2), 'lng', round(l.lng::numeric, 2),
    'location_approximate', l.location_approximate,
    'cover_path', l.cover_path, 'photo_count', l.photo_count,
    'is_featured', l.is_featured, 'is_urgent', l.is_urgent,
    'view_count', l.view_count, 'favorite_count', l.favorite_count,
    'published_at', l.published_at, 'created_at', l.created_at,
    'details', private.listing_details_json(l.id, l.kind),
    'seller', private.profile_card_json(l.owner_id))
  from public.listings l
  where l.id = p_listing_id
$$;

create or replace function private.listing_cards_json(p_ids uuid[])
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.listing_card_json(x.id) order by x.ord), '[]'::jsonb)
  from unnest(p_ids) with ordinality as x(id, ord)
$$;

create or replace function private.listing_detail_json(p_listing_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select private.listing_card_json(l.id) || jsonb_build_object(
      'description', l.description,
      'expires_at', l.expires_at,
      'photos', coalesce((select jsonb_agg(jsonb_build_object('path', ph.path, 'width', ph.width, 'height', ph.height)
                                           order by ph."position")
                          from public.listing_photos ph where ph.listing_id = l.id), '[]'::jsonb),
      'is_owner', l.owner_id = (select auth.uid()),
      'can_edit', l.owner_id = (select auth.uid())
        or coalesce(private.org_role(l.organization_id) in ('owner', 'admin', 'editor'), false))
    -- yalnızca sahibi (ve personel): tam konum, adres, ret gerekçesi
    || case when l.owner_id = (select auth.uid()) or (select private.is_staff())
              or private.org_role(l.organization_id) in ('owner', 'admin', 'editor')
         then jsonb_build_object('lat', l.lat, 'lng', l.lng, 'address_text', l.address_text,
                                 'reject_reason', l.reject_reason)
         else '{}'::jsonb end
  from public.listings l
  where l.id = p_listing_id
$$;

comment on function private.listing_card_json(uuid) is 'İlan kartı belgesi (Dart: ListingCard). Konum yaklaşıktır; görünürlük denetimi çağırana aittir.';
comment on function private.listing_cards_json(uuid[]) is 'Verilen sırayla ilan kartları dizisi.';
comment on function private.listing_detail_json(uuid) is 'İlan ayrıntısı: kart + açıklama + fotoğraflar; adres, tam konum ve ret gerekçesi yalnızca sahibine / personele.';

-- ════════════════════════════════════════════════════════════════════════════
--  Yazma yardımcıları
-- ════════════════════════════════════════════════════════════════════════════
-- Türe özel ayrıntıyı ekler / günceller. Güncellemede yalnızca p_details içinde
-- GELEN anahtarlar değişir (jsonb_populate_record mevcut satırı taban alır).
-- İstemcinin yazamayacağı alanlar (ear_tag_verified, license_verified,
-- verified_reference_count) burada hiç okunmaz.
create or replace function private.save_listing_details(
  p_listing_id uuid,
  p_kind public.listing_kind,
  p_details jsonb,
  p_owner_id uuid
)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  d jsonb := coalesce(nullif(p_details, 'null'::jsonb), '{}'::jsonb);
  a public.listing_animals;
  m public.listing_machinery;
  f public.listing_feed;
  j public.listing_jobs;
  v public.listing_vet;
  t public.listing_transport;
begin
  if jsonb_typeof(d) <> 'object' then
    perform private.raise_error('invalid_payload', 'İlan ayrıntıları okunamadı.');
  end if;

  case
    when p_kind = 'animal' then
      select * into a from public.listing_animals where listing_id = p_listing_id;
      a := jsonb_populate_record(a, d);
      if a.species is null then
        perform private.raise_error('missing_field', 'Hayvan türü zorunludur.');
      end if;
      if a.animal_class is null or d ? 'species' and not d ? 'animal_class' then
        a.animal_class := case
          when a.species in ('cattle', 'buffalo') then 'large_ruminant'
          when a.species in ('sheep', 'goat') then 'small_ruminant'
          else 'other' end::public.animal_class;
      end if;
      insert into public.listing_animals as x (
        listing_id, animal_class, species, purposes, breed, gender, age_months, weight_kg, quantity,
        ear_tag_no, vaccinated, health_report, pregnant, pregnancy_months, with_offspring,
        pedigree_registered, daily_milk_liters, lactation_no, herd_animal_id)
      values (
        p_listing_id, a.animal_class, a.species,
        coalesce((select array_agg(distinct s order by s) from unnest(a.purposes) s), '{}'),
        nullif(btrim(a.breed), ''), a.gender, a.age_months, a.weight_kg, coalesce(a.quantity, 1),
        nullif(btrim(a.ear_tag_no), ''), coalesce(a.vaccinated, false), coalesce(a.health_report, false),
        a.pregnant, a.pregnancy_months, coalesce(a.with_offspring, false),
        coalesce(a.pedigree_registered, false), a.daily_milk_liters, a.lactation_no, a.herd_animal_id)
      on conflict (listing_id) do update set
        animal_class = excluded.animal_class, species = excluded.species, purposes = excluded.purposes,
        breed = excluded.breed, gender = excluded.gender, age_months = excluded.age_months,
        weight_kg = excluded.weight_kg, quantity = excluded.quantity,
        ear_tag_no = excluded.ear_tag_no,
        -- küpe numarası değişirse doğrulama düşer
        ear_tag_verified = x.ear_tag_verified and x.ear_tag_no is not distinct from excluded.ear_tag_no,
        vaccinated = excluded.vaccinated, health_report = excluded.health_report,
        pregnant = excluded.pregnant, pregnancy_months = excluded.pregnancy_months,
        with_offspring = excluded.with_offspring, pedigree_registered = excluded.pedigree_registered,
        daily_milk_liters = excluded.daily_milk_liters,
        lactation_no = excluded.lactation_no, herd_animal_id = excluded.herd_animal_id;

    when p_kind in ('machinery', 'rental') then
      select * into m from public.listing_machinery where listing_id = p_listing_id;
      m := jsonb_populate_record(m, d);
      if p_kind = 'rental' and m.rental_period is null then
        m.rental_period := 'daily';
      end if;
      insert into public.listing_machinery (
        listing_id, category, brand, model, model_year, working_hours, horsepower, capacity_label,
        condition, has_cabin, drive_type, rental_period, with_operator, min_days, deposit_amount,
        fuel_included, equipment_note)
      values (
        p_listing_id, coalesce(m.category, 'other'), nullif(btrim(m.brand), ''), nullif(btrim(m.model), ''),
        m.model_year, m.working_hours, m.horsepower, nullif(btrim(m.capacity_label), ''),
        coalesce(m.condition, 'used'), m.has_cabin, m.drive_type,
        case when p_kind = 'rental' then m.rental_period end,
        coalesce(m.with_operator, false) and p_kind = 'rental',
        case when p_kind = 'rental' then m.min_days end,
        case when p_kind = 'rental' then m.deposit_amount end,
        case when p_kind = 'rental' then m.fuel_included end,
        nullif(btrim(m.equipment_note), ''))
      on conflict (listing_id) do update set
        category = excluded.category, brand = excluded.brand, model = excluded.model,
        model_year = excluded.model_year, working_hours = excluded.working_hours,
        horsepower = excluded.horsepower, capacity_label = excluded.capacity_label,
        condition = excluded.condition, has_cabin = excluded.has_cabin, drive_type = excluded.drive_type,
        rental_period = excluded.rental_period, with_operator = excluded.with_operator,
        min_days = excluded.min_days, deposit_amount = excluded.deposit_amount,
        fuel_included = excluded.fuel_included, equipment_note = excluded.equipment_note;

    when p_kind = 'feed' then
      select * into f from public.listing_feed where listing_id = p_listing_id;
      f := jsonb_populate_record(f, d);
      f.feed_type := coalesce(f.feed_type, 'other');
      if f.feed_groups is null or cardinality(f.feed_groups) = 0
         or (d ? 'feed_type' and not d ? 'feed_groups') then
        f.feed_groups := private.feed_groups_of(f.feed_type);
      end if;
      insert into public.listing_feed (
        listing_id, feed_groups, feed_type, unit, package_weight_kg, protein_pct, stock_quantity,
        min_order_quantity, wholesale, delivery_included, organic, certified, harvest_year)
      values (
        p_listing_id, f.feed_groups, f.feed_type, coalesce(f.unit, 'ton'),
        f.package_weight_kg, f.protein_pct, f.stock_quantity, f.min_order_quantity,
        coalesce(f.wholesale, false), coalesce(f.delivery_included, false),
        coalesce(f.organic, false), coalesce(f.certified, false), f.harvest_year)
      on conflict (listing_id) do update set
        feed_groups = excluded.feed_groups, feed_type = excluded.feed_type, unit = excluded.unit,
        package_weight_kg = excluded.package_weight_kg, protein_pct = excluded.protein_pct,
        stock_quantity = excluded.stock_quantity, min_order_quantity = excluded.min_order_quantity,
        wholesale = excluded.wholesale, delivery_included = excluded.delivery_included,
        organic = excluded.organic, certified = excluded.certified, harvest_year = excluded.harvest_year;

    when p_kind = 'job' then
      select * into j from public.listing_jobs where listing_id = p_listing_id;
      j := jsonb_populate_record(j, d);
      insert into public.listing_jobs (
        listing_id, side, "position", cattle_count, sheep_count, experience_years,
        salary_min, salary_max, salary_period, insurance, accommodation, family_housing,
        meals, seasonal, worker_count, start_date)
      values (
        p_listing_id, coalesce(j.side, 'employer'), coalesce(j."position", 'shepherd'), j.cattle_count, j.sheep_count,
        j.experience_years, j.salary_min, j.salary_max, coalesce(j.salary_period, 'monthly'),
        coalesce(j.insurance, false), coalesce(j.accommodation, false), coalesce(j.family_housing, false),
        coalesce(j.meals, false), coalesce(j.seasonal, false), j.worker_count, j.start_date)
      on conflict (listing_id) do update set
        side = excluded.side, "position" = excluded."position",
        cattle_count = excluded.cattle_count, sheep_count = excluded.sheep_count,
        experience_years = excluded.experience_years,
        salary_min = excluded.salary_min, salary_max = excluded.salary_max,
        salary_period = excluded.salary_period, insurance = excluded.insurance,
        accommodation = excluded.accommodation, family_housing = excluded.family_housing,
        meals = excluded.meals, seasonal = excluded.seasonal, worker_count = excluded.worker_count,
        start_date = excluded.start_date;

    when p_kind = 'vet' then
      select * into v from public.listing_vet where listing_id = p_listing_id;
      v := jsonb_populate_record(v, d);
      insert into public.listing_vet (
        listing_id, listing_type, provider_type, clinic_name, services, emergency_247, license_verified,
        service_radius_km, consultation_fee, experience_years)
      values (
        p_listing_id, coalesce(v.listing_type, 'provider'), coalesce(v.provider_type, 'vet'),
        nullif(btrim(v.clinic_name), ''),
        coalesce((select array_agg(distinct s order by s) from unnest(v.services) s), '{}'),
        coalesce(v.emergency_247, false),
        coalesce((select p.vet_verified from public.profiles p where p.id = p_owner_id), false),
        coalesce(v.service_radius_km, 50), v.consultation_fee, v.experience_years)
      on conflict (listing_id) do update set
        listing_type = excluded.listing_type, provider_type = excluded.provider_type,
        clinic_name = excluded.clinic_name, services = excluded.services,
        emergency_247 = excluded.emergency_247, license_verified = excluded.license_verified,
        service_radius_km = excluded.service_radius_km,
        consultation_fee = excluded.consultation_fee, experience_years = excluded.experience_years;

    when p_kind = 'transport' then
      select * into t from public.listing_transport where listing_id = p_listing_id;
      t := jsonb_populate_record(t, d);
      insert into public.listing_transport (
        listing_id, transport_type, vehicle_type, capacity_large_animals, capacity_small_animals,
        capacity_tons, has_ramp, has_ventilation, has_permit, origin_province_id,
        destination_province_id, is_return_trip, available_from, price_per_km)
      values (
        p_listing_id, coalesce(t.transport_type, 'livestock'), coalesce(t.vehicle_type, 'truck'),
        t.capacity_large_animals, t.capacity_small_animals, t.capacity_tons,
        coalesce(t.has_ramp, false), coalesce(t.has_ventilation, false), coalesce(t.has_permit, false),
        t.origin_province_id, t.destination_province_id, coalesce(t.is_return_trip, false),
        t.available_from, t.price_per_km)
      on conflict (listing_id) do update set
        transport_type = excluded.transport_type, vehicle_type = excluded.vehicle_type,
        capacity_large_animals = excluded.capacity_large_animals,
        capacity_small_animals = excluded.capacity_small_animals,
        capacity_tons = excluded.capacity_tons, has_ramp = excluded.has_ramp,
        has_ventilation = excluded.has_ventilation, has_permit = excluded.has_permit,
        origin_province_id = excluded.origin_province_id,
        destination_province_id = excluded.destination_province_id,
        is_return_trip = excluded.is_return_trip, available_from = excluded.available_from,
        price_per_km = excluded.price_per_km;

    else
      null; -- kind = other: ayrıntı tablosu yok
  end case;
end
$$;

comment on function private.save_listing_details(uuid, public.listing_kind, jsonb, uuid) is
  'İlanın türe özel ayrıntı satırını ekler / kısmi günceller. Anahtarlar ilgili listing_<tür> tablosunun sütun adlarıdır.';

-- Fotoğrafları tümüyle değiştirir: [{path, width?, height?}, …]
create or replace function private.save_listing_photos(
  p_listing_id uuid,
  p_photos jsonb,
  p_owner_id uuid
)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_photos jsonb := coalesce(nullif(p_photos, 'null'::jsonb), '[]'::jsonb);
  v_max integer := private.setting_int('listing_max_photos', 12);
begin
  if jsonb_typeof(v_photos) <> 'array' then
    perform private.raise_error('invalid_payload', 'Fotoğraf listesi okunamadı.');
  end if;
  if jsonb_array_length(v_photos) > v_max then
    perform private.raise_error('too_many_photos', format('Bir ilana en fazla %s fotoğraf eklenebilir.', v_max));
  end if;
  if exists (select 1 from jsonb_array_elements(v_photos) e where nullif(btrim(e ->> 'path'), '') is null) then
    perform private.raise_error('invalid_file_path', 'Fotoğraf yolu eksik.');
  end if;

  delete from public.listing_photos where listing_id = p_listing_id;
  insert into public.listing_photos (listing_id, path, width, height, "position")
  select p_listing_id,
         -- yalnızca ilan sahibinin (ya da düzenleyen kurum üyesinin) klasöründeki dosyalar bağlanabilir
         private.check_own_path(e.value ->> 'path',
           case when split_part(e.value ->> 'path', '/', 1) = auth.uid()::text then auth.uid() else p_owner_id end),
         private.arg_int(e.value, 'width', 'Fotoğraf genişliği', 1, 20000),
         private.arg_int(e.value, 'height', 'Fotoğraf yüksekliği', 1, 20000),
         (e.ordinality - 1)::smallint
  from jsonb_array_elements(v_photos) with ordinality as e(value, ordinality);

  update public.listings l
  set cover_path = (select ph.path from public.listing_photos ph
                    where ph.listing_id = p_listing_id order by ph."position" limit 1),
      photo_count = jsonb_array_length(v_photos)
  where l.id = p_listing_id;
end
$$;

comment on function private.save_listing_photos(uuid, jsonb, uuid) is
  'İlanın fotoğraflarını verilen sıralı diziyle değiştirir; cover_path ve photo_count alanlarını günceller.';

-- ── Risk puanı ve moderasyon ───────────────────────────────────────────────
-- Kural tabanlı, açıklanabilir puan: her neden moderatöre Türkçe gösterilir.
create or replace function private.score_listing_risk(p_listing_id uuid, out score integer, out reasons text[])
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  l public.listings;
  p public.profiles;
  v_text text;
  v_median numeric;
  v_samples integer;
begin
  score := 0;
  reasons := '{}';
  select * into l from public.listings where id = p_listing_id;
  select * into p from public.profiles where id = l.owner_id;
  v_text := private.tr_normalize(l.title || ' ' || l.description);

  if not (p.phone_verified or p.identity_verified or p.cks_verified or p.professional_verified) then
    score := score + 20; reasons := reasons || 'Üyenin hiçbir doğrulaması yok'::text;
  end if;
  if p.created_at > now() - interval '3 days' then
    score := score + 15; reasons := reasons || 'Hesap 3 günden yeni'::text;
  end if;
  if l.photo_count = 0 and l.kind in ('animal', 'machinery', 'rental', 'feed') then
    score := score + 15; reasons := reasons || 'Fotoğraf yok'::text;
  end if;
  if char_length(btrim(l.description)) < 20 then
    score := score + 8; reasons := reasons || 'Açıklama çok kısa'::text;
  end if;
  if v_text ~ '(\+?90|0)?[ .-]?5\d{2}[ .-]?\d{3}[ .-]?\d{2}[ .-]?\d{2}' or v_text ~ '(https?://|www\.|wa\.me|t\.me)' then
    score := score + 25; reasons := reasons || 'Metinde telefon veya bağlantı var'::text;
  end if;
  if v_text ~ '(kapora gonder|on odeme|pesin havale|western union|kripto|iban)' then
    score := score + 30; reasons := reasons || 'Ön ödeme / kapora isteği'::text;
  end if;
  if exists (
    select 1 from public.listings o
    where o.owner_id = l.owner_id and o.id <> l.id and o.deleted_at is null
      and o.status in ('active', 'pending') and o.kind = l.kind
      and private.tr_normalize(o.title) = private.tr_normalize(l.title)
      and o.price is not distinct from l.price
  ) then
    score := score + 15; reasons := reasons || 'Aynı ilan zaten var'::text;
  end if;
  if (select count(*) from public.listings o where o.owner_id = l.owner_id and o.status = 'rejected'
        and o.moderated_at > now() - interval '90 days' and o.id <> l.id) >= 2 then
    score := score + 20; reasons := reasons || 'Son 90 günde birden çok reddedilmiş ilan'::text;
  end if;

  -- Fiyat, benzer yayındaki ilanların ortancasından çok mu sapıyor? (en az 5 örnek)
  if l.price is not null and l.kind in ('animal', 'machinery', 'feed') then
    select percentile_cont(0.5) within group (order by s.price), count(*)
    into v_median, v_samples
    from (
      select o.price from public.listings o
      where o.status = 'active' and o.deleted_at is null and o.kind = l.kind and o.id <> l.id
        and o.price is not null and o.price_unit = l.price_unit
        and case l.kind
          when 'animal' then exists (
            select 1 from public.listing_animals x, public.listing_animals y
            where x.listing_id = o.id and y.listing_id = l.id and x.species = y.species
              and x.breed_slug is not distinct from y.breed_slug)
          when 'machinery' then exists (
            select 1 from public.listing_machinery x, public.listing_machinery y
            where x.listing_id = o.id and y.listing_id = l.id and x.category = y.category)
          else exists (
            select 1 from public.listing_feed x, public.listing_feed y
            where x.listing_id = o.id and y.listing_id = l.id and x.feed_type = y.feed_type)
          end
      order by o.created_at desc limit 200
    ) s;
    if v_samples >= 5 and (l.price < v_median * 0.4 or l.price > v_median * 3) then
      score := score + 30;
      reasons := reasons || (case when l.price < v_median then 'Fiyat benzer ilanlardan çok düşük' else 'Fiyat benzer ilanlardan çok yüksek' end);
    end if;
  end if;
  score := least(score, 100);
end
$$;

comment on function private.score_listing_risk(uuid) is
  'Sahte / spam riski (0..100) ve Türkçe nedenleri: doğrulama yokluğu, yeni hesap, fotoğrafsızlık, metinde telefon / bağlantı, kapora isteği, kopya ilan, geçmiş retler, fiyat sapması.';

-- Puanı yazar; risk eşiğin altındaysa ilanı yayına alır, üstündeyse kuyrukta bırakır.
create or replace function private.moderate_listing(p_listing_id uuid)
returns public.listing_status
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_status public.listing_status;
  r record;
begin
  select status into v_status from public.listings where id = p_listing_id for update;
  if v_status not in ('pending', 'active', 'reserved') then
    return v_status;
  end if;
  select * into r from private.score_listing_risk(p_listing_id);
  perform set_config('th.system_action', 'on', true);
  update public.listings
  set risk_score = r.score,
      risk_reasons = r.reasons,
      status = case
        when r.score <= private.setting_int('auto_approve_max_risk', 20) and reject_reason is null
          then case when status = 'pending' then 'active'::public.listing_status else status end
        -- Yayındaki ilan ancak riski ARTTIYSA yeniden incelemeye düşer (yalnızca
        -- fiyatı değişen onaylı ilan kuyruğa dönmez).
        when status in ('active', 'reserved') and r.score <= risk_score then status
        else 'pending'::public.listing_status end
  where id = p_listing_id
  returning status into v_status;
  perform set_config('th.system_action', '', true);
  return v_status;
end
$$;

comment on function private.moderate_listing(uuid) is
  'Risk puanını hesaplar. auto_approve_max_risk ayarına eşit veya altındaysa ilan yayına girer; üstündeyse moderasyon kuyruğunda (pending) bekler.';

insert into private.app_settings (key, value, description) values
  ('auto_approve_max_risk', '20', 'Risk puanı (0-100) bu değere kadar olan ilan kendiliğinden yayına girer. -1 yazılırsa her ilan elle onay bekler, 100 yazılırsa hepsi anında yayınlanır')
on conflict (key) do nothing;

-- ════════════════════════════════════════════════════════════════════════════
--  RPC
-- ════════════════════════════════════════════════════════════════════════════
-- Ortak alanların doğrulanması (oluşturma ve güncelleme).
create or replace function private.check_listing_payload(p jsonb, p_create boolean)
returns void
language plpgsql
stable
as $$
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    perform private.raise_error('invalid_payload', 'İlan bilgisi okunamadı.');
  end if;
  if p_create or p ? 'title' then
    perform private.arg_text(p, 'title', 'İlan başlığı', 120, true, 5);
  end if;
  perform private.arg_text(p, 'description', 'Açıklama', 5000);
  perform private.arg_num(p, 'price', 'Fiyat', 0, 999999999);
  perform private.arg_enum(p, 'price_unit', 'Fiyat birimi', 'public.price_unit');
  perform private.arg_int(p, 'province_id', 'İl', 1, 81, p_create or p ? 'province_id');
  perform private.arg_int(p, 'district_id', 'İlçe', 1, 9999999);
  -- Türkiye sınırları (kabaca)
  perform private.arg_num(p, 'lat', 'Enlem', 35.5, 42.5);
  perform private.arg_num(p, 'lng', 'Boylam', 25.5, 45);
  perform private.arg_text(p, 'address_text', 'Adres tarifi', 300);
end
$$;

-- İlan oluşturur (gövde aşağıda); yeni ilanın kimliğini döndürür.
create or replace function private.insert_listing(p jsonb, p_user_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_kind public.listing_kind;
  v_client uuid := private.arg_uuid(p, 'client_id', 'İstek kimliği');
  v_id uuid;
begin
  if v_client is not null then
    select l.id into v_id from public.listings l where l.owner_id = p_user_id and l.client_id = v_client;
    if found then
      return v_id;
    end if;
  end if;
  perform private.check_listing_payload(p, true);
  v_kind := private.arg_enum(p, 'kind', 'İlan türü', 'public.listing_kind', true)::public.listing_kind;

  insert into public.listings (
    kind, status, owner_id, title, description, price, price_unit, negotiable,
    province_id, district_id, lat, lng, address_text, is_urgent, client_id)
  values (
    v_kind,
    case when private.arg_bool(p, 'as_draft') then 'draft' else 'pending' end::public.listing_status,
    p_user_id,
    p ->> 'title',
    coalesce(btrim(p ->> 'description'), ''),
    (p ->> 'price')::numeric,
    coalesce((p ->> 'price_unit')::public.price_unit, 'total'),
    private.arg_bool(p, 'negotiable'),
    (p ->> 'province_id')::smallint,
    (p ->> 'district_id')::integer,
    (p ->> 'lat')::double precision,
    (p ->> 'lng')::double precision,
    nullif(btrim(p ->> 'address_text'), ''),
    private.arg_bool(p, 'is_urgent'),
    v_client)
  returning id into v_id;

  perform private.save_listing_details(v_id, v_kind, p -> 'details', p_user_id);
  if p ? 'photos' then
    perform private.save_listing_photos(v_id, p -> 'photos', p_user_id);
  end if;
  perform private.moderate_listing(v_id);
  return v_id;
end
$$;

-- Gövde:
--   { "kind": "animal", "title": "...", "description": "...", "price": 85000,
--     "price_unit": "per_head", "negotiable": true, "province_id": 25, "district_id": 1550,
--     "lat": 40.55, "lng": 41.99, "address_text": "...", "is_urgent": false, "as_draft": false,
--     "client_id": "<uuid>",
--     "details": { ...listing_<tür> sütunları... },
--     "photos": [ {"path": "<uid>/<dosya>.jpg", "width": 1600, "height": 1200} ] }
create or replace function public.create_listing(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_id uuid;
begin
  v_id := private.insert_listing(p, private.require_active_user());
  return private.listing_detail_json(v_id);
end
$$;

comment on function public.create_listing(jsonb) is
  'İlan oluşturur ve ayrıntı belgesini döndürür. Düşük riskli ilan hemen yayına girer (status = active), diğerleri moderasyon bekler (pending); as_draft = true ise taslak kalır. Günlük sınır uygulanır.';

-- İlanı kısmi günceller: yalnızca gövdede GELEN anahtarlar değişir. Yayındaki ilanın
-- başlığı / açıklaması / fiyatı / fotoğrafları değişirse risk yeniden hesaplanır.
create or replace function public.update_listing(p_id uuid, p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_staff boolean := private.is_staff();
  v_old public.listings;
begin
  perform private.check_listing_payload(p, false);
  perform private.enforce_rate_limit('listing_update', 'listing_update_hourly_limit', 120, interval '1 hour');

  select * into v_old from public.listings where id = p_id and deleted_at is null for update;
  if not found or not private.can_edit_listing(v_old) then
    perform private.raise_error('not_found', 'İlan bulunamadı veya bu ilanı düzenleme yetkiniz yok.', 'PT404');
  end if;
  if v_old.status in ('sold', 'archived') and not v_staff then
    perform private.raise_error('listing_not_editable', 'Satılmış veya yayından kaldırılmış ilan düzenlenemez.');
  end if;

  update public.listings set
    title = case when p ? 'title' then p ->> 'title' else title end,
    description = case when p ? 'description' then coalesce(btrim(p ->> 'description'), '') else description end,
    price = case when p ? 'price' then (p ->> 'price')::numeric else price end,
    price_unit = coalesce((p ->> 'price_unit')::public.price_unit, price_unit),
    negotiable = private.arg_bool(p, 'negotiable', negotiable),
    province_id = coalesce((p ->> 'province_id')::smallint, province_id),
    district_id = case when p ? 'district_id' then (p ->> 'district_id')::integer
                       when p ? 'province_id' and (p ->> 'province_id')::smallint <> province_id then null
                       else district_id end,
    lat = case when p ? 'lat' then (p ->> 'lat')::double precision else lat end,
    lng = case when p ? 'lng' then (p ->> 'lng')::double precision else lng end,
    address_text = case when p ? 'address_text' then nullif(btrim(p ->> 'address_text'), '') else address_text end,
    is_urgent = private.arg_bool(p, 'is_urgent', is_urgent)
  where id = p_id;

  if p ? 'details' then
    perform private.save_listing_details(p_id, v_old.kind, p -> 'details', v_old.owner_id);
  end if;
  if p ? 'photos' then
    perform private.save_listing_photos(p_id, p -> 'photos', v_old.owner_id);
  end if;

  if not v_staff then
    if v_old.status = 'rejected' then
      update public.listings set status = 'pending' where id = p_id;
      -- Reddedilmiş ilan düzeltildikten sonra daima elle incelenir.
    elsif v_old.status in ('pending', 'active', 'reserved') and (p ?| array['title', 'description', 'price', 'photos']) then
      perform private.moderate_listing(p_id);
    end if;
  end if;
  return private.listing_detail_json(p_id);
end
$$;

comment on function public.update_listing(uuid, jsonb) is
  'İlanı kısmi günceller (details ve photos dahil). Sahibi veya personel. Metin / fiyat / fotoğraf değişince risk yeniden hesaplanır; reddedilmiş ilan düzenlenince yeniden moderasyona gider.';

-- Durum değiştirir (sahip veya personel). Geçiş kurallarını tetikleyici uygular.
create or replace function public.set_listing_status(
  p_id uuid,
  p_status public.listing_status,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_staff boolean := private.is_staff();
  v_old public.listings;
begin
  select * into v_old from public.listings where id = p_id and deleted_at is null for update;
  if not found or not private.can_edit_listing(v_old) then
    perform private.raise_error('not_found', 'İlan bulunamadı veya bu ilan üzerinde yetkiniz yok.', 'PT404');
  end if;
  if v_old.status = p_status then
    return private.listing_detail_json(p_id);
  end if;
  if p_status = 'rejected' and nullif(btrim(p_reason), '') is null then
    perform private.raise_error('missing_field', 'Ret gerekçesi zorunludur.');
  end if;

  update public.listings
  set status = p_status,
      reject_reason = case when p_status = 'rejected' then left(btrim(p_reason), 500) else reject_reason end
  where id = p_id;

  if p_status = 'pending' and v_old.status in ('draft', 'expired', 'archived') then
    perform private.moderate_listing(p_id);
  end if;
  if v_staff and p_status = 'active' then
    -- Onay anındaki puan yazılır; sonraki düzenlemeler bununla karşılaştırılır.
    update public.listings l set risk_score = r.score, risk_reasons = r.reasons
    from private.score_listing_risk(p_id) r where l.id = p_id;
  end if;
  if v_staff and v_old.owner_id <> v_uid then
    perform private.audit('listing_status', 'listings', p_id::text,
      jsonb_build_object('from', v_old.status, 'to', p_status, 'reason', left(p_reason, 500)));
  end if;
  return private.listing_detail_json(p_id);
end
$$;

comment on function public.set_listing_status(uuid, public.listing_status, text) is
  'İlan durumunu değiştirir. Sahip: yayından kaldır (archived) / rezerve / satıldı / yeniden yayınla (pending). Personel: onayla (active) / reddet (rejected, p_reason zorunlu). İzinsiz geçiş invalid_status_transition hatası verir.';

-- Yumuşak silme (sahip veya personel).
create or replace function public.delete_listing(p_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_row public.listings;
begin
  select * into v_row from public.listings where id = p_id and deleted_at is null for update;
  if not found or not private.can_edit_listing(v_row) then
    perform private.raise_error('not_found', 'İlan bulunamadı veya bu ilan üzerinde yetkiniz yok.', 'PT404');
  end if;
  update public.listings set status = 'archived', deleted_at = now() where id = p_id;
end
$$;

comment on function public.delete_listing(uuid) is 'İlanı yumuşak siler (archived + deleted_at). Sahip veya personel.';

-- Personel: vitrin (öne çıkarma).
create or replace function public.set_listing_featured(
  p_id uuid,
  p_featured boolean,
  p_until timestamptz default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  perform private.require_staff();
  update public.listings
  set is_featured = p_featured,
      featured_until = case when p_featured then coalesce(p_until, now() + interval '7 days') end
  where id = p_id and deleted_at is null and status in ('active', 'reserved');
  if not found then
    perform private.raise_error('not_found', 'Yayında olan böyle bir ilan bulunamadı.', 'PT404');
  end if;
  perform private.audit('listing_featured', 'listings', p_id::text, jsonb_build_object('featured', p_featured, 'until', p_until));
  return private.listing_detail_json(p_id);
end
$$;

comment on function public.set_listing_featured(uuid, boolean, timestamptz) is
  'PERSONEL: ilanı vitrine alır / çıkarır (süre verilmezse 7 gün; süre dolunca zamanlanmış iş kapatır).';

-- KVKK: üyenin telefonunu izin, engel, hız sınırı ve erişim kaydıyla gösterir.
create or replace function private.reveal_phone(p_owner_id uuid, p_listing_id uuid)
returns text
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_phone text;
  v_allowed boolean;
begin
  select pp.phone, pp.show_phone_on_listings into v_phone, v_allowed
  from public.profile_private pp where pp.user_id = p_owner_id;
  if p_owner_id = v_uid then
    return v_phone;
  end if;
  if not coalesce(v_allowed, false) or v_phone is null or private.is_blocked_between(v_uid, p_owner_id) then
    perform private.raise_error('phone_hidden',
      'Bu üye telefon numarasını paylaşmıyor. Mesaj göndererek iletişime geçebilirsin.');
  end if;
  if not private.hit_rate_limit(v_uid, 'phone_reveal_hour',
       private.setting_int('phone_reveal_hourly_limit', 20), interval '1 hour')
     or not private.hit_rate_limit(v_uid, 'phone_reveal_day',
       private.setting_int('phone_reveal_daily_limit', 60), interval '1 day') then
    perform private.raise_error('rate_limited',
      'Çok fazla telefon numarası görüntüledin. Lütfen daha sonra tekrar dene.');
  end if;
  insert into private.phone_reveals (viewer_id, target_id, listing_id) values (v_uid, p_owner_id, p_listing_id);
  return v_phone;
end
$$;

create or replace function public.reveal_seller_phone(p_listing_id uuid)
returns text
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_owner uuid;
begin
  select l.owner_id into v_owner
  from public.listings l
  where l.id = p_listing_id and l.deleted_at is null
    and (l.status in ('active', 'reserved') or l.owner_id = v_uid);
  if not found then
    perform private.raise_error('not_found', 'İlan bulunamadı.', 'PT404');
  end if;
  return private.reveal_phone(v_owner, p_listing_id);
end
$$;

comment on function public.reveal_seller_phone(uuid) is
  'KVKK: ilan sahibinin telefonunu döndürür — yalnızca giriş yapmış kullanıcıya, satıcı izin verdiyse; erişim kayda geçer, saatlik / günlük sınır vardır. Hatalar: phone_hidden, rate_limited.';

-- Sahibin ilanları (profil sayfası, kurumsal panel).
create or replace function public.my_listings(
  p_status text default 'all',
  p_page integer default 1,
  p_page_size integer default 24
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_size integer := least(greatest(coalesce(p_page_size, 24), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_statuses public.listing_status[] := case coalesce(p_status, 'all')
    when 'all' then enum_range(null::public.listing_status)
    when 'live' then '{active,reserved}'
    when 'waiting' then '{pending,rejected,draft}'
    when 'closed' then '{sold,expired,archived}'
    else null end::public.listing_status[];
  v_total integer;
  v_items jsonb;
begin
  if v_statuses is null then
    perform private.raise_error('invalid_status', 'Geçersiz ilan durumu.');
  end if;
  select count(*) into v_total from public.listings l
  where l.owner_id = v_uid and l.deleted_at is null and l.status = any (v_statuses);
  select coalesce(jsonb_agg(private.listing_card_json(x.id)
           || jsonb_build_object('reject_reason', x.reject_reason, 'expires_at', x.expires_at)
           order by x.created_at desc), '[]'::jsonb)
  into v_items
  from (select l.id, l.reject_reason, l.expires_at, l.created_at from public.listings l
        where l.owner_id = v_uid and l.deleted_at is null and l.status = any (v_statuses)
        order by l.created_at desc limit v_size offset (v_page - 1) * v_size) x;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false,
    'page', v_page, 'page_size', v_size,
    'counts', (select jsonb_object_agg(s.status, s.n) from (
       select l.status, count(*) as n from public.listings l
       where l.owner_id = v_uid and l.deleted_at is null group by l.status) s));
end
$$;

comment on function public.my_listings(text, integer, integer) is
  'İlanlarım. p_status: all, live (yayında), waiting (onay bekleyen / reddedilen / taslak), closed (satılan / süresi dolan / kaldırılan). counts = duruma göre sayılar.';

-- ── Zamanlanmış iş ─────────────────────────────────────────────────────────
create or replace function private.expire_listings()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_expired integer;
  v_unfeatured integer;
  v_warned integer := 0;
  r record;
begin
  update public.listings set status = 'expired'
  where id in (select l.id from public.listings l
               where l.status = 'active' and l.expires_at < now() order by l.expires_at limit 5000);
  get diagnostics v_expired = row_count;

  update public.listings set is_featured = false, featured_until = null
  where is_featured and featured_until is not null and featured_until < now();
  get diagnostics v_unfeatured = row_count;

  -- Bitişe 3 gün kala tek bir hatırlatma
  for r in
    select l.id, l.owner_id, l.title, l.expires_at::date as day from public.listings l
    where l.status = 'active' and l.deleted_at is null
      and l.expires_at between now() and now() + interval '3 days'
    order by l.expires_at limit 5000
  loop
    if private.notify(r.owner_id, 'listing_updates', 'listing.expiring', 'İlanının süresi doluyor',
         format('"%s" 3 gün içinde yayından kalkacak.', r.title),
         jsonb_build_object('route', '/profil', 'listing_id', r.id), null,
         format('listing.expiring:%s:%s', r.id, r.day)) is not null then
      v_warned := v_warned + 1;
    end if;
  end loop;
  return jsonb_build_object('expired', v_expired, 'unfeatured', v_unfeatured, 'warned', v_warned);
end
$$;

comment on function private.expire_listings() is
  'Zamanlanmış iş: süresi dolan ilanları expired yapar, biten vitrinleri kapatır, bitişe 3 gün kalanlara hatırlatma gönderir.';

revoke execute on function
  public.create_listing(jsonb), public.update_listing(uuid, jsonb),
  public.set_listing_status(uuid, public.listing_status, text), public.delete_listing(uuid),
  public.set_listing_featured(uuid, boolean, timestamptz), public.reveal_seller_phone(uuid),
  public.my_listings(text, integer, integer)
from public, anon;
grant execute on function
  public.create_listing(jsonb), public.update_listing(uuid, jsonb),
  public.set_listing_status(uuid, public.listing_status, text), public.delete_listing(uuid),
  public.set_listing_featured(uuid, boolean, timestamptz), public.reveal_seller_phone(uuid),
  public.my_listings(text, integer, integer)
to authenticated, service_role;
