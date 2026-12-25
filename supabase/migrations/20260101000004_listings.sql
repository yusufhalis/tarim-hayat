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
  'per_day', 'per_week', 'per_month', 'per_season', 'per_hour', 'per_km', 'per_visit'
);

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
  cover_url text,
  photo_count smallint not null default 0,
  is_featured boolean not null default false,
  featured_until timestamptz,
  is_urgent boolean not null default false,
  view_count integer not null default 0 check (view_count >= 0),
  favorite_count integer not null default 0 check (favorite_count >= 0),
  search_text text not null default '',
  reject_reason text,
  moderated_by uuid references auth.users (id) on delete set null,
  moderated_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz,
  expires_at timestamptz,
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
comment on column public.listings.cover_url is 'İlk fotoğrafın adresi (kart görseli). listing_photos ile birlikte RPC günceller.';
comment on column public.listings.is_featured is 'Vitrin ilanı. Yalnızca personel / ödeme modülü ayarlar; featured_until geçince iş kapatır.';
comment on column public.listings.is_urgent is '"Acil" etiketi.';
comment on column public.listings.view_count is 'Görüntülenme sayısı. listing_view_events tablosundan zamanlanmış işle toplanır (anlık değildir).';
comment on column public.listings.favorite_count is 'Favoriye eklenme sayısı; favorites tetikleyicisi günceller.';
comment on column public.listings.search_text is 'Arama metni: search_normalize(başlık + ırk / marka / model + il + ilçe). Tetikleyici üretir; GIN trigram dizinli.';
comment on column public.listings.reject_reason is 'Moderatörün ret gerekçesi (yalnızca sahibine gösterilir).';
comment on column public.listings.published_at is 'İlk kez yayına alındığı an.';
comment on column public.listings.expires_at is 'Yayın bitişi; geçince zamanlanmış iş expired yapar.';
comment on column public.listings.deleted_at is 'Yumuşak silme.';

-- Sıcak yollar: yayındaki ilanlar (kısmi dizinler)
create index listings_active_kind_province_created_idx
  on public.listings (kind, province_id, created_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_kind_created_idx
  on public.listings (kind, created_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_created_idx
  on public.listings (created_at desc)
  where status = 'active' and deleted_at is null;
create index listings_active_kind_price_idx
  on public.listings (kind, price)
  where status = 'active' and deleted_at is null and price is not null;
create index listings_active_kind_views_idx
  on public.listings (kind, view_count desc)
  where status = 'active' and deleted_at is null;
create index listings_active_featured_idx
  on public.listings (kind, created_at desc)
  where status = 'active' and deleted_at is null and is_featured;
create index listings_active_district_idx
  on public.listings (district_id, created_at desc)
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

-- ── Türe özel ayrıntı tabloları ────────────────────────────────────────────
create table public.listing_animals (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  animal_class public.animal_class not null,
  species public.animal_species not null,
  purpose public.animal_purpose not null default 'general',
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
  daily_milk_liters numeric(5, 1) check (daily_milk_liters between 0 and 200),
  lactation_no smallint check (lactation_no between 0 and 30),
  herd_animal_id uuid
);

comment on table public.listing_animals is 'Hayvan ilanı ayrıntıları (kind = animal).';
comment on column public.listing_animals.animal_class is 'Büyükbaş / küçükbaş. Verilmezse türden türetilir.';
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

create index listing_animals_class_purpose_idx on public.listing_animals (animal_class, purpose);
create index listing_animals_purpose_idx on public.listing_animals (purpose);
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
  deposit_amount numeric(14, 2) check (deposit_amount >= 0)
);

comment on table public.listing_machinery is 'Makine ilanı ayrıntıları (kind = machinery VE rental). rental_* sütunları yalnızca kiralamada doludur.';
comment on column public.listing_machinery.brand_slug is 'slugify(brand): süzgeç ve sayım anahtarı (machinery_brands.slug ile eşleşir).';
comment on column public.listing_machinery.working_hours is 'Çalışma saati.';
comment on column public.listing_machinery.capacity_label is 'Kapasite etiketi (serbest metin, ör. "10 ton").';
comment on column public.listing_machinery.rental_period is 'Kiralama dönemi (kind = rental).';
comment on column public.listing_machinery.with_operator is 'Operatörlü kiralama.';
comment on column public.listing_machinery.min_days is 'En az kiralama süresi (gün).';
comment on column public.listing_machinery.deposit_amount is 'Depozito (TRY).';

create index listing_machinery_category_brand_idx on public.listing_machinery (category, brand_slug);
create index listing_machinery_brand_idx on public.listing_machinery (brand_slug);
create index listing_machinery_year_idx on public.listing_machinery (model_year);
create index listing_machinery_hours_idx on public.listing_machinery (working_hours);
create index listing_machinery_rental_idx on public.listing_machinery (rental_period) where rental_period is not null;

create table public.listing_feed (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  feed_group public.feed_group not null default 'feed',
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
comment on column public.listing_feed.unit is 'Satış birimi: bag (çuval), ton, bale (balya), kg.';
comment on column public.listing_feed.package_weight_kg is 'Bir çuval / balyanın ağırlığı (kg).';
comment on column public.listing_feed.protein_pct is 'Ham protein oranı (%).';
comment on column public.listing_feed.stock_quantity is 'Stok (unit cinsinden).';
comment on column public.listing_feed.wholesale is 'Toptan satış.';
comment on column public.listing_feed.delivery_included is 'Nakliye fiyata dahil.';

create index listing_feed_group_type_idx on public.listing_feed (feed_group, feed_type);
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
comment on column public.listing_vet.license_verified is 'Diploma / oda kaydı doğrulandı (ilan sahibinin professional_verified rozetinden gelir; istemci yazamaz).';
comment on column public.listing_vet.service_radius_km is 'Hizmet yarıçapı (km).';
comment on column public.listing_vet.consultation_fee is 'Muayene ücreti (TRY).';

create index listing_vet_services_idx on public.listing_vet using gin (services);
create index listing_vet_provider_idx on public.listing_vet (provider_type);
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
  url text not null check (char_length(url) <= 1000),
  storage_path text check (storage_path is null or char_length(storage_path) <= 500),
  width integer check (width > 0),
  height integer check (height > 0),
  "position" smallint not null default 0 check ("position" >= 0),
  created_at timestamptz not null default now(),
  unique (listing_id, "position")
);

comment on table public.listing_photos is 'İlan fotoğrafları (position sırasıyla; 0 = kapak). RPC, listings.cover_url ve photo_count ile birlikte günceller.';
comment on column public.listing_photos.url is 'Herkese açık adres (listing-photos kovası).';
comment on column public.listing_photos.storage_path is 'Kova içindeki yol: <uid>/<dosya>. Silme / dönüştürme için.';

-- ════════════════════════════════════════════════════════════════════════════
--  Tetikleyiciler
-- ════════════════════════════════════════════════════════════════════════════
-- Arama metni: başlık + ırk / marka / model + il + ilçe
create or replace function private.listing_search_text(
  p_listing_id uuid,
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
  select coalesce(private.search_normalize(concat_ws(' ',
    p_title,
    (select a.breed from public.listing_animals a where a.listing_id = p_listing_id),
    (select concat_ws(' ', m.brand, m.model) from public.listing_machinery m where m.listing_id = p_listing_id),
    (select v.clinic_name from public.listing_vet v where v.listing_id = p_listing_id),
    (select p.name from public.provinces p where p.id = p_province_id),
    (select d.name from public.districts d where d.id = p_district_id)
  )), '')
$$;

comment on function private.listing_search_text(uuid, text, integer, integer) is
  'listings.search_text değerini üretir (başlık + ırk / marka / model / klinik adı + il + ilçe, normalleştirilmiş).';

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
    nullif(left(private.slugify(p_title), 80), ''),
    (select p.slug from public.provinces p where p.id = p_province_id),
    (select d.slug from public.districts d where d.id = p_district_id),
    p_public_no::text)
$$;

comment on function private.listing_slug(text, integer, integer, bigint) is
  'İlan slug''ı: <başlık>-<il>-<ilçe>-<ilan no> (ör. satilik-simental-duve-erzurum-oltu-10482).';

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
        ('active', 'rejected'), ('active', 'expired'),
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
  'Durum geçiş tablosu. Sahip: draft↔pending, active↔reserved, active/reserved→sold, rejected/expired/archived→pending, her şey→archived. Personel: pending→active/rejected, active/reserved→rejected, rejected/expired→active, her şey→archived. Sistem: serbest.';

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
    if not private.is_staff() then
      if new.owner_id is distinct from auth.uid() then
        perform private.raise_error('forbidden', 'Yalnızca kendi adınıza ilan verebilirsiniz.', '42501');
      end if;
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
      if v_recent >= v_limit then
        perform private.raise_error('listing_daily_limit',
          format('Günlük ilan sınırına ulaştınız (24 saatte en fazla %s ilan).', v_limit));
      end if;

      -- İstemci yalnızca taslak veya moderasyon bekleyen ilan açabilir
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
    end if;
    new.view_count := 0;
    new.favorite_count := 0;
    new.organization_id := coalesce(new.organization_id, v_owner.organization_id);
  end if;

  if new.district_id is not null and not exists (
    select 1 from public.districts d where d.id = new.district_id and d.province_id = new.province_id
  ) then
    perform private.raise_error('invalid_place', 'Seçilen ilçe bu ile ait değil.');
  end if;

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
  new.search_text := private.listing_search_text(new.id, new.title, new.province_id, new.district_id);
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
  if new.id is distinct from old.id or new.public_no is distinct from old.public_no
     or new.kind is distinct from old.kind or new.owner_id is distinct from old.owner_id then
    if not private.is_system() then
      perform private.raise_error('immutable_column', 'İlanın kimliği, numarası, türü ve sahibi değiştirilemez.');
    end if;
  end if;

  -- Durum geçişi
  if new.status is distinct from old.status then
    v_actor := case
      when private.is_system() then 'system'
      when private.is_staff() then 'staff'
      when old.owner_id = auth.uid() then 'owner'
      else 'none'
    end;
    if not private.listing_transition_allowed(old.status, new.status, v_actor)
       -- personel kendi ilanında sahip haklarını da kullanabilir
       and not (v_actor = 'staff' and old.owner_id = auth.uid()
                and private.listing_transition_allowed(old.status, new.status, 'owner')) then
      perform private.raise_error('invalid_status_transition',
        format('Bu ilan "%s" durumundan "%s" durumuna geçirilemez.', old.status, new.status));
    end if;

    if v_actor = 'staff' and (old.status = 'pending' or new.status in ('active', 'rejected')) then
      new.moderated_by := auth.uid();
      new.moderated_at := now();
    end if;
    if new.status = 'active' then
      new.published_at := coalesce(old.published_at, now());
      if old.status in ('pending', 'rejected', 'expired') then
        new.expires_at := now() + make_interval(days => private.setting_int('listing_lifetime_days', 60));
      end if;
      new.reject_reason := null;
    elsif new.status <> 'rejected' then
      new.reject_reason := null;
    end if;
  end if;

  -- Konum
  if new.province_id is distinct from old.province_id or new.district_id is distinct from old.district_id then
    if new.district_id is not null and not exists (
      select 1 from public.districts d where d.id = new.district_id and d.province_id = new.province_id
    ) then
      perform private.raise_error('invalid_place', 'Seçilen ilçe bu ile ait değil.');
    end if;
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
  if new.title is distinct from old.title
     or new.province_id is distinct from old.province_id
     or new.district_id is distinct from old.district_id then
    new.title := btrim(regexp_replace(new.title, '\s+', ' ', 'g'));
    new.slug := private.listing_slug(new.title, new.province_id, new.district_id, new.public_no);
    new.search_text := private.listing_search_text(new.id, new.title, new.province_id, new.district_id);
  end if;

  -- Sayaç güncellemeleri (favori / görüntülenme) updated_at'i oynatmaz
  if (new.view_count, new.favorite_count) is not distinct from (old.view_count, old.favorite_count) then
    new.updated_at := now();
  end if;
  return new;
end
$$;

-- profiles.listing_count = yayındaki ilan sayısı
create or replace function private.listings_after_change()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_old boolean := tg_op <> 'INSERT' and old.status = 'active' and old.deleted_at is null;
  v_new boolean := tg_op <> 'DELETE' and new.status = 'active' and new.deleted_at is null;
begin
  if v_old and not v_new then
    update public.profiles set listing_count = greatest(listing_count - 1, 0) where id = old.owner_id;
  elsif v_new and not v_old then
    update public.profiles set listing_count = listing_count + 1 where id = new.owner_id;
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

-- Ayrıntı satırı değişince arama metnini tazele (ırk / marka / model / klinik adı).
create or replace function private.listing_detail_after_change()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  update public.listings l
  set search_text = private.listing_search_text(l.id, l.title, l.province_id, l.district_id)
  where l.id = new.listing_id;
  return null;
end
$$;

create trigger listing_animals_refresh_search
  after insert or update of breed on public.listing_animals
  for each row execute function private.listing_detail_after_change();
create trigger listing_machinery_refresh_search
  after insert or update of brand, model on public.listing_machinery
  for each row execute function private.listing_detail_after_change();
create trigger listing_vet_refresh_search
  after insert or update of clinic_name on public.listing_vet
  for each row execute function private.listing_detail_after_change();

revoke execute on function
  private.listings_before_insert(), private.listings_before_update(),
  private.listings_after_change(), private.listing_detail_after_change(),
  private.listing_search_text(uuid, text, integer, integer),
  private.listing_slug(text, integer, integer, bigint)
from public;

-- ════════════════════════════════════════════════════════════════════════════
--  RLS
-- ════════════════════════════════════════════════════════════════════════════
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

-- Ziyaretçi: yalnızca yayındaki ilanlar
create policy listings_select_anon on public.listings
  for select to anon
  using (status = 'active' and deleted_at is null);

-- Üye: yayındakiler + kendi ilanları (silinmemiş) ; personel: hepsi
create policy listings_select_authenticated on public.listings
  for select to authenticated
  using (
    (status = 'active' and deleted_at is null)
    or (owner_id = (select auth.uid()) and deleted_at is null)
    or (select private.is_staff())
  );

-- Ayrıntı / fotoğraf: bağlı ilanı görebilen görür (listings RLS'i geçerlidir)
create policy listing_animals_select on public.listing_animals
  for select to anon, authenticated
  using (exists (select 1 from public.listings l where l.id = listing_id));
create policy listing_machinery_select on public.listing_machinery
  for select to anon, authenticated
  using (exists (select 1 from public.listings l where l.id = listing_id));
create policy listing_feed_select on public.listing_feed
  for select to anon, authenticated
  using (exists (select 1 from public.listings l where l.id = listing_id));
create policy listing_jobs_select on public.listing_jobs
  for select to anon, authenticated
  using (exists (select 1 from public.listings l where l.id = listing_id));
create policy listing_vet_select on public.listing_vet
  for select to anon, authenticated
  using (exists (select 1 from public.listings l where l.id = listing_id));
create policy listing_transport_select on public.listing_transport
  for select to anon, authenticated
  using (exists (select 1 from public.listings l where l.id = listing_id));
create policy listing_photos_select on public.listing_photos
  for select to anon, authenticated
  using (exists (select 1 from public.listings l where l.id = listing_id));

-- Yazma yetkisi yok: her şey RPC üzerinden.
revoke insert, update, delete, truncate, references, trigger on
  public.breeds, public.machinery_brands, public.listings,
  public.listing_animals, public.listing_machinery, public.listing_feed,
  public.listing_jobs, public.listing_vet, public.listing_transport, public.listing_photos
from anon, authenticated;

create index listing_photos_listing_idx on public.listing_photos (listing_id, "position");

-- ════════════════════════════════════════════════════════════════════════════
--  Yazma yardımcıları (private)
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
  d jsonb := coalesce(p_details, '{}'::jsonb);
  a public.listing_animals;
  m public.listing_machinery;
  f public.listing_feed;
  j public.listing_jobs;
  v public.listing_vet;
  t public.listing_transport;
begin
  if jsonb_typeof(d) <> 'object' then
    perform private.raise_error('invalid_payload', '"details" bir nesne olmalıdır.');
  end if;

  case
    when p_kind = 'animal' then
      select * into a from public.listing_animals where listing_id = p_listing_id;
      a := jsonb_populate_record(a, d);
      if a.species is null then
        perform private.raise_error('missing_field', 'Hayvan türü (species) zorunludur.');
      end if;
      a.animal_class := coalesce(a.animal_class, case
        when a.species in ('cattle', 'buffalo') then 'large_ruminant'
        when a.species in ('sheep', 'goat') then 'small_ruminant'
        else 'other' end::public.animal_class);
      insert into public.listing_animals as x (
        listing_id, animal_class, species, purpose, breed, gender, age_months, weight_kg, quantity,
        ear_tag_no, vaccinated, health_report, pregnant, daily_milk_liters, lactation_no, herd_animal_id)
      values (
        p_listing_id, a.animal_class, a.species, coalesce(a.purpose, 'general'),
        nullif(btrim(a.breed), ''), a.gender, a.age_months, a.weight_kg, coalesce(a.quantity, 1),
        nullif(btrim(a.ear_tag_no), ''), coalesce(a.vaccinated, false), coalesce(a.health_report, false),
        a.pregnant, a.daily_milk_liters, a.lactation_no, a.herd_animal_id)
      on conflict (listing_id) do update set
        animal_class = excluded.animal_class, species = excluded.species, purpose = excluded.purpose,
        breed = excluded.breed, gender = excluded.gender, age_months = excluded.age_months,
        weight_kg = excluded.weight_kg, quantity = excluded.quantity,
        ear_tag_no = excluded.ear_tag_no,
        -- küpe numarası değişirse doğrulama düşer
        ear_tag_verified = x.ear_tag_verified and x.ear_tag_no is not distinct from excluded.ear_tag_no,
        vaccinated = excluded.vaccinated, health_report = excluded.health_report,
        pregnant = excluded.pregnant, daily_milk_liters = excluded.daily_milk_liters,
        lactation_no = excluded.lactation_no, herd_animal_id = excluded.herd_animal_id;

    when p_kind in ('machinery', 'rental') then
      select * into m from public.listing_machinery where listing_id = p_listing_id;
      m := jsonb_populate_record(m, d);
      if p_kind = 'rental' and m.rental_period is null then
        m.rental_period := 'daily';
      end if;
      insert into public.listing_machinery (
        listing_id, category, brand, model, model_year, working_hours, horsepower, capacity_label,
        condition, has_cabin, drive_type, rental_period, with_operator, min_days, deposit_amount)
      values (
        p_listing_id, coalesce(m.category, 'other'), nullif(btrim(m.brand), ''), nullif(btrim(m.model), ''),
        m.model_year, m.working_hours, m.horsepower, nullif(btrim(m.capacity_label), ''),
        coalesce(m.condition, 'used'), m.has_cabin, m.drive_type,
        case when p_kind = 'rental' then m.rental_period end,
        coalesce(m.with_operator, false) and p_kind = 'rental',
        case when p_kind = 'rental' then m.min_days end,
        case when p_kind = 'rental' then m.deposit_amount end)
      on conflict (listing_id) do update set
        category = excluded.category, brand = excluded.brand, model = excluded.model,
        model_year = excluded.model_year, working_hours = excluded.working_hours,
        horsepower = excluded.horsepower, capacity_label = excluded.capacity_label,
        condition = excluded.condition, has_cabin = excluded.has_cabin, drive_type = excluded.drive_type,
        rental_period = excluded.rental_period, with_operator = excluded.with_operator,
        min_days = excluded.min_days, deposit_amount = excluded.deposit_amount;

    when p_kind = 'feed' then
      select * into f from public.listing_feed where listing_id = p_listing_id;
      f := jsonb_populate_record(f, d);
      insert into public.listing_feed (
        listing_id, feed_group, feed_type, unit, package_weight_kg, protein_pct, stock_quantity,
        min_order_quantity, wholesale, delivery_included, organic, certified, harvest_year)
      values (
        p_listing_id, coalesce(f.feed_group, 'feed'), coalesce(f.feed_type, 'other'), coalesce(f.unit, 'ton'),
        f.package_weight_kg, f.protein_pct, f.stock_quantity, f.min_order_quantity,
        coalesce(f.wholesale, false), coalesce(f.delivery_included, false),
        coalesce(f.organic, false), coalesce(f.certified, false), f.harvest_year)
      on conflict (listing_id) do update set
        feed_group = excluded.feed_group, feed_type = excluded.feed_type, unit = excluded.unit,
        package_weight_kg = excluded.package_weight_kg, protein_pct = excluded.protein_pct,
        stock_quantity = excluded.stock_quantity, min_order_quantity = excluded.min_order_quantity,
        wholesale = excluded.wholesale, delivery_included = excluded.delivery_included,
        organic = excluded.organic, certified = excluded.certified, harvest_year = excluded.harvest_year;

    when p_kind = 'job' then
      select * into j from public.listing_jobs where listing_id = p_listing_id;
      j := jsonb_populate_record(j, d);
      if j.side is null then
        perform private.raise_error('missing_field', 'İlan yönü (side: employer / seeker) zorunludur.');
      end if;
      insert into public.listing_jobs (
        listing_id, side, "position", cattle_count, sheep_count, experience_years,
        salary_min, salary_max, salary_period, insurance, accommodation, family_housing,
        meals, seasonal, start_date)
      values (
        p_listing_id, j.side, coalesce(j."position", 'shepherd'), j.cattle_count, j.sheep_count,
        j.experience_years, j.salary_min, j.salary_max, coalesce(j.salary_period, 'monthly'),
        coalesce(j.insurance, false), coalesce(j.accommodation, false), coalesce(j.family_housing, false),
        coalesce(j.meals, false), coalesce(j.seasonal, false), j.start_date)
      on conflict (listing_id) do update set
        side = excluded.side, "position" = excluded."position",
        cattle_count = excluded.cattle_count, sheep_count = excluded.sheep_count,
        experience_years = excluded.experience_years,
        salary_min = excluded.salary_min, salary_max = excluded.salary_max,
        salary_period = excluded.salary_period, insurance = excluded.insurance,
        accommodation = excluded.accommodation, family_housing = excluded.family_housing,
        meals = excluded.meals, seasonal = excluded.seasonal, start_date = excluded.start_date;

    when p_kind = 'vet' then
      select * into v from public.listing_vet where listing_id = p_listing_id;
      v := jsonb_populate_record(v, d);
      insert into public.listing_vet (
        listing_id, provider_type, clinic_name, services, emergency_247, license_verified,
        service_radius_km, consultation_fee, experience_years)
      values (
        p_listing_id, coalesce(v.provider_type, 'vet'), nullif(btrim(v.clinic_name), ''),
        coalesce((select array_agg(distinct s order by s) from unnest(v.services) s), '{}'),
        coalesce(v.emergency_247, false),
        coalesce((select p.professional_verified and p.role = 'vet'
                  from public.profiles p where p.id = p_owner_id), false),
        coalesce(v.service_radius_km, 50), v.consultation_fee, v.experience_years)
      on conflict (listing_id) do update set
        provider_type = excluded.provider_type, clinic_name = excluded.clinic_name,
        services = excluded.services, emergency_247 = excluded.emergency_247,
        license_verified = excluded.license_verified,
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

-- Fotoğrafları tümüyle değiştirir: [{url, storage_path?, width?, height?}, …]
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
  v_photos jsonb := coalesce(p_photos, '[]'::jsonb);
  v_max integer := private.setting_int('listing_max_photos', 12);
  v_strict boolean := not private.is_system() and not private.is_staff();
begin
  if jsonb_typeof(v_photos) <> 'array' then
    perform private.raise_error('invalid_payload', '"photos" bir dizi olmalıdır.');
  end if;
  if jsonb_array_length(v_photos) > v_max then
    perform private.raise_error('too_many_photos', format('Bir ilana en fazla %s fotoğraf eklenebilir.', v_max));
  end if;
  -- Üyeler yalnızca kendi klasörlerine yükledikleri görselleri bağlayabilir
  if v_strict and exists (
    select 1 from jsonb_array_elements(v_photos) e
    where coalesce(e ->> 'url', '') !~ ('^https://[^/]+/storage/v1/(object|render/image)/public/listing-photos/'
                                        || p_owner_id::text || '/')
  ) then
    perform private.raise_error('invalid_photo_url',
      'Fotoğraflar listing-photos kovasında kendi klasörünüze yüklenmiş olmalıdır.');
  end if;

  delete from public.listing_photos where listing_id = p_listing_id;
  insert into public.listing_photos (listing_id, url, storage_path, width, height, "position")
  select p_listing_id,
         e.value ->> 'url',
         nullif(e.value ->> 'storage_path', ''),
         nullif(e.value ->> 'width', '')::integer,
         nullif(e.value ->> 'height', '')::integer,
         (e.ordinality - 1)::smallint
  from jsonb_array_elements(v_photos) with ordinality as e(value, ordinality);

  update public.listings l
  set cover_url = (select ph.url from public.listing_photos ph
                   where ph.listing_id = p_listing_id order by ph."position" limit 1),
      photo_count = jsonb_array_length(v_photos)
  where l.id = p_listing_id;
end
$$;

comment on function private.save_listing_photos(uuid, jsonb, uuid) is
  'İlanın fotoğraflarını verilen sıralı diziyle değiştirir; cover_url ve photo_count alanlarını günceller.';

revoke execute on function
  private.save_listing_details(uuid, public.listing_kind, jsonb, uuid),
  private.save_listing_photos(uuid, jsonb, uuid)
from public;

-- ════════════════════════════════════════════════════════════════════════════
--  RPC
-- ════════════════════════════════════════════════════════════════════════════
-- İlan oluşturur. Gövde:
--   { "kind": "animal", "title": "...", "description": "...", "price": 85000,
--     "price_unit": "per_head", "negotiable": true, "province_id": 25, "district_id": 1550,
--     "lat": 40.55, "lng": 41.99, "address_text": "...", "is_urgent": false, "as_draft": false,
--     "details": { ...listing_<tür> sütunları... },
--     "photos": [ {"url": "...", "storage_path": "...", "width": 1600, "height": 1200} ] }
create or replace function public.create_listing(p jsonb)
returns public.listings
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_kind public.listing_kind;
  v_row public.listings;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    perform private.raise_error('invalid_payload', 'İlan verisi bir JSON nesnesi olmalıdır.');
  end if;
  if not ((p ->> 'kind') = any (enum_range(null::public.listing_kind)::text[])) or (p ->> 'kind') is null then
    perform private.raise_error('invalid_kind', 'Geçerli bir ilan türü (kind) seçmelisiniz.');
  end if;
  v_kind := (p ->> 'kind')::public.listing_kind;
  if nullif(btrim(p ->> 'title'), '') is null then
    perform private.raise_error('missing_field', 'İlan başlığı zorunludur.');
  end if;
  if (p ->> 'province_id') is null then
    perform private.raise_error('missing_field', 'İl seçimi zorunludur.');
  end if;

  insert into public.listings (
    kind, status, owner_id, title, description, price, price_unit, negotiable,
    province_id, district_id, lat, lng, address_text, is_urgent)
  values (
    v_kind,
    case when coalesce((p ->> 'as_draft')::boolean, false) then 'draft' else 'pending' end::public.listing_status,
    v_uid,
    p ->> 'title',
    coalesce(p ->> 'description', ''),
    (p ->> 'price')::numeric,
    coalesce((p ->> 'price_unit')::public.price_unit, 'total'),
    coalesce((p ->> 'negotiable')::boolean, false),
    (p ->> 'province_id')::smallint,
    (p ->> 'district_id')::integer,
    (p ->> 'lat')::double precision,
    (p ->> 'lng')::double precision,
    nullif(btrim(p ->> 'address_text'), ''),
    coalesce((p ->> 'is_urgent')::boolean, false))
  returning * into v_row;

  perform private.save_listing_details(v_row.id, v_kind, p -> 'details', v_uid);
  if p ? 'photos' then
    perform private.save_listing_photos(v_row.id, p -> 'photos', v_uid);
  end if;

  select * into v_row from public.listings where id = v_row.id;
  return v_row;
end
$$;

comment on function public.create_listing(jsonb) is
  'İlan oluşturur (pending; as_draft=true ise draft). Gövde: kind, title, description, price, price_unit, negotiable, province_id, district_id, lat, lng, address_text, is_urgent, as_draft, details{…}, photos[…]. Günlük sınır uygulanır.';

-- İlanı kısmi günceller: yalnızca gövdede GELEN anahtarlar değişir.
-- Yayındaki ilanın başlığı / açıklaması / fotoğrafları değişirse ilan yeniden
-- moderasyona (pending) düşer; reddedilmiş ilan her düzenlemede pending olur.
create or replace function public.update_listing(p_id uuid, p jsonb)
returns public.listings
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_staff boolean := private.is_staff();
  v_old public.listings;
  v_row public.listings;
  v_remoderate boolean := false;
begin
  if p is null or jsonb_typeof(p) <> 'object' then
    perform private.raise_error('invalid_payload', 'İlan verisi bir JSON nesnesi olmalıdır.');
  end if;

  select * into v_old from public.listings where id = p_id and deleted_at is null for update;
  if not found or (v_old.owner_id <> v_uid and not v_staff) then
    perform private.raise_error('not_found', 'İlan bulunamadı veya bu ilanı düzenleme yetkiniz yok.', 'P0002');
  end if;
  if v_old.status in ('sold', 'archived') and not v_staff then
    perform private.raise_error('listing_not_editable', 'Satılmış veya yayından kaldırılmış ilan düzenlenemez.');
  end if;

  update public.listings set
    title = case when p ? 'title' then p ->> 'title' else title end,
    description = case when p ? 'description' then coalesce(p ->> 'description', '') else description end,
    price = case when p ? 'price' then (p ->> 'price')::numeric else price end,
    price_unit = case when p ? 'price_unit' then coalesce((p ->> 'price_unit')::public.price_unit, price_unit) else price_unit end,
    negotiable = case when p ? 'negotiable' then coalesce((p ->> 'negotiable')::boolean, false) else negotiable end,
    province_id = case when p ? 'province_id' then coalesce((p ->> 'province_id')::smallint, province_id) else province_id end,
    district_id = case when p ? 'district_id' then (p ->> 'district_id')::integer
                       when p ? 'province_id' and (p ->> 'province_id')::smallint <> province_id then null
                       else district_id end,
    lat = case when p ? 'lat' then (p ->> 'lat')::double precision else lat end,
    lng = case when p ? 'lng' then (p ->> 'lng')::double precision else lng end,
    address_text = case when p ? 'address_text' then nullif(btrim(p ->> 'address_text'), '') else address_text end,
    is_urgent = case when p ? 'is_urgent' then coalesce((p ->> 'is_urgent')::boolean, false) else is_urgent end
  where id = p_id
  returning * into v_row;

  if p ? 'details' then
    perform private.save_listing_details(p_id, v_old.kind, p -> 'details', v_old.owner_id);
  end if;
  if p ? 'photos' then
    perform private.save_listing_photos(p_id, p -> 'photos', v_old.owner_id);
  end if;

  if not v_staff then
    v_remoderate := v_old.status = 'rejected'
      or (v_old.status in ('active', 'reserved')
          and (v_row.title is distinct from v_old.title
               or v_row.description is distinct from v_old.description
               or p ? 'photos'));
    if v_remoderate then
      -- Sistem bağlamında değil, sahibin haklarıyla geçiş: rejected → pending
      -- sahibe açık; active/reserved → pending yalnızca burada yapılır.
      update public.listings set status = 'pending', reject_reason = null where id = p_id
        and status = 'rejected';
      if not found then
        perform set_config('th.remoderate', p_id::text, true);
        update public.listings set status = 'archived' where id = p_id;
        update public.listings set status = 'pending' where id = p_id;
        perform set_config('th.remoderate', '', true);
      end if;
    end if;
  end if;

  select * into v_row from public.listings where id = p_id;
  return v_row;
end
$$;

comment on function public.update_listing(uuid, jsonb) is
  'İlanı kısmi günceller (yalnızca gelen anahtarlar; details ve photos dahil). Sahibi veya personel. Yayındaki ilanda başlık / açıklama / fotoğraf değişirse ilan yeniden pending olur; reddedilmiş ilan her düzenlemede pending olur.';

-- Durum değiştirir (sahip veya personel). Geçiş kurallarını tetikleyici uygular.
create or replace function public.set_listing_status(
  p_id uuid,
  p_status public.listing_status,
  p_reason text default null
)
returns public.listings
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_staff boolean := private.is_staff();
  v_row public.listings;
begin
  select * into v_row from public.listings where id = p_id and deleted_at is null for update;
  if not found or (v_row.owner_id <> v_uid and not v_staff) then
    perform private.raise_error('not_found', 'İlan bulunamadı veya bu ilan üzerinde yetkiniz yok.', 'P0002');
  end if;
  if v_row.status = p_status then
    return v_row;
  end if;
  if p_status = 'rejected' and nullif(btrim(p_reason), '') is null then
    perform private.raise_error('missing_field', 'Ret gerekçesi zorunludur.');
  end if;

  update public.listings
  set status = p_status,
      reject_reason = case when p_status = 'rejected' then left(btrim(p_reason), 500) else reject_reason end
  where id = p_id
  returning * into v_row;
  return v_row;
end
$$;

comment on function public.set_listing_status(uuid, public.listing_status, text) is
  'İlan durumunu değiştirir. Sahip: yayından kaldır / rezerve / satıldı / yeniden gönder. Personel: onayla (active) / reddet (rejected, p_reason zorunlu). İzinsiz geçiş invalid_status_transition hatası verir.';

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
  if not found or (v_row.owner_id <> v_uid and not private.is_staff()) then
    perform private.raise_error('not_found', 'İlan bulunamadı veya bu ilan üzerinde yetkiniz yok.', 'P0002');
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
returns public.listings
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_row public.listings;
begin
  perform private.require_user();
  if not private.is_staff() then
    perform private.raise_error('forbidden', 'Bu işlem yalnızca personel tarafından yapılabilir.', '42501');
  end if;
  update public.listings
  set is_featured = p_featured,
      featured_until = case when p_featured then p_until end
  where id = p_id
  returning * into v_row;
  if not found then
    perform private.raise_error('not_found', 'İlan bulunamadı.', 'P0002');
  end if;
  return v_row;
end
$$;

comment on function public.set_listing_featured(uuid, boolean, timestamptz) is
  'PERSONEL: ilanı vitrine alır / çıkarır (p_until geçince zamanlanmış iş kapatır).';

-- Satıcının telefonunu gösterir (KVKK): satıcı izin verdiyse, giriş yapmış
-- kullanıcıya, erişim kaydı tutarak ve hız sınırıyla.
create or replace function public.reveal_seller_phone(p_listing_id uuid)
returns text
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
  v_owner uuid;
  v_phone text;
  v_allowed boolean;
begin
  select l.owner_id into v_owner
  from public.listings l
  where l.id = p_listing_id and l.deleted_at is null
    and (l.status in ('active', 'reserved') or l.owner_id = v_uid);
  if not found then
    perform private.raise_error('not_found', 'İlan bulunamadı.', 'P0002');
  end if;

  select pp.phone, pp.show_phone_on_listings into v_phone, v_allowed
  from public.profile_private pp where pp.user_id = v_owner;

  if v_owner = v_uid then
    return v_phone;
  end if;
  if not coalesce(v_allowed, false) or v_phone is null then
    perform private.raise_error('phone_hidden',
      'Satıcı telefon numarasını paylaşmıyor. Mesaj göndererek iletişime geçebilirsiniz.');
  end if;
  if private.is_blocked_between(v_uid, v_owner) then
    perform private.raise_error('phone_hidden',
      'Satıcı telefon numarasını paylaşmıyor. Mesaj göndererek iletişime geçebilirsiniz.');
  end if;

  if not private.hit_rate_limit(v_uid, 'phone_reveal_hour',
       private.setting_int('phone_reveal_hourly_limit', 20), interval '1 hour')
     or not private.hit_rate_limit(v_uid, 'phone_reveal_day',
       private.setting_int('phone_reveal_daily_limit', 60), interval '1 day') then
    perform private.raise_error('rate_limited',
      'Çok fazla telefon numarası görüntülediniz. Lütfen daha sonra tekrar deneyin.');
  end if;

  insert into private.phone_reveals (viewer_id, target_id, listing_id)
  values (v_uid, v_owner, p_listing_id);
  return v_phone;
end
$$;

comment on function public.reveal_seller_phone(uuid) is
  'KVKK: ilan sahibinin telefonunu döndürür — yalnızca giriş yapmış kullanıcıya, satıcı show_phone_on_listings açtıysa; erişim private.phone_reveals tablosuna yazılır; saatlik / günlük sınır vardır. Hatalar: phone_hidden, rate_limited.';

-- Zamanlanmış iş: süresi dolan ilanlar ve biten vitrinler.
create or replace function private.expire_listings()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_expired integer;
  v_unfeatured integer;
begin
  update public.listings set status = 'expired'
  where status = 'active' and expires_at is not null and expires_at < now();
  get diagnostics v_expired = row_count;

  update public.listings set is_featured = false, featured_until = null
  where is_featured and featured_until is not null and featured_until < now();
  get diagnostics v_unfeatured = row_count;

  return jsonb_build_object('expired', v_expired, 'unfeatured', v_unfeatured);
end
$$;

comment on function private.expire_listings() is
  'Zamanlanmış iş: expires_at geçmiş ilanları expired yapar, featured_until geçmiş vitrinleri kapatır.';
revoke execute on function private.expire_listings() from public;

revoke execute on function
  public.create_listing(jsonb),
  public.update_listing(uuid, jsonb),
  public.set_listing_status(uuid, public.listing_status, text),
  public.delete_listing(uuid),
  public.set_listing_featured(uuid, boolean, timestamptz),
  public.reveal_seller_phone(uuid)
from public, anon;
grant execute on function
  public.create_listing(jsonb),
  public.update_listing(uuid, jsonb),
  public.set_listing_status(uuid, public.listing_status, text),
  public.delete_listing(uuid),
  public.set_listing_featured(uuid, boolean, timestamptz),
  public.reveal_seller_phone(uuid)
to authenticated, service_role;
