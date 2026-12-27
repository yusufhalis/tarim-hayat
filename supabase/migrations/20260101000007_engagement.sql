-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 07 — Etkileşim
--
--  • Favoriler (+ ziyaretçi favorilerinin girişte hesaba taşınması)
--  • Fiyat düşüşü bildirimi : ilan fiyatı düşünce favorileyenlere (kuyruk + iş)
--  • Kayıtlı aramalar       : ölçütlere uyan yeni ilan çıkınca bildirim
--  • Son bakılan ilanlar
--  • Değerlendirmeler       : yalnızca gerçekten iletişim kurmuş üyeler yazabilir
--  • Şikâyetler             : ilan / üye / yorum / mesaj bildirimi ve personel kuyruğu
-- ════════════════════════════════════════════════════════════════════════════

-- ── Favoriler ──────────────────────────────────────────────────────────────
create table public.favorites (
  user_id uuid not null references public.profiles (id) on delete cascade,
  listing_id uuid not null references public.listings (id) on delete cascade,
  price_at numeric(14, 2),
  created_at timestamptz not null default now(),
  primary key (user_id, listing_id)
);
comment on table public.favorites is 'Favori ilanlar. price_at: eklendiği andaki fiyat.';
create index favorites_user_idx on public.favorites (user_id, created_at desc);
create index favorites_listing_idx on public.favorites (listing_id);

create or replace function private.favorites_count()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if tg_op = 'INSERT' then
    update public.listings set favorite_count = favorite_count + 1 where id = new.listing_id;
  else
    update public.listings set favorite_count = greatest(favorite_count - 1, 0) where id = old.listing_id;
  end if;
  return null;
end
$$;
create trigger favorites_count after insert or delete on public.favorites
  for each row execute function private.favorites_count();

create or replace function public.set_favorite(p_listing_id uuid, p_on boolean default true)
returns boolean
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  if not p_on then
    delete from public.favorites where user_id = v_uid and listing_id = p_listing_id;
    return false;
  end if;
  perform private.enforce_rate_limit('favorite', 'favorite_hourly_limit', 300, interval '1 hour');
  if (select count(*) from public.favorites f where f.user_id = v_uid) >= 1000 then
    perform private.raise_error('favorite_limit', 'En fazla 1.000 ilanı favorileyebilirsin.');
  end if;
  insert into public.favorites (user_id, listing_id, price_at)
  select v_uid, l.id, l.price from public.listings l
  where l.id = p_listing_id and l.deleted_at is null and l.status in ('active', 'reserved')
  on conflict do nothing;
  if not exists (select 1 from public.favorites f where f.user_id = v_uid and f.listing_id = p_listing_id) then
    perform private.raise_error('not_found', 'Bu ilan yayında değil.', 'PT404');
  end if;
  return true;
end
$$;

create or replace function public.my_favorite_ids()
returns uuid[]
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(array_agg(f.listing_id order by f.created_at desc), '{}')
  from (select * from public.favorites x where x.user_id = (select auth.uid()) order by x.created_at desc limit 1000) f
$$;

create or replace function public.my_favorites(p_page integer default 1, p_page_size integer default 24)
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
  v_total integer;
  v_items jsonb;
begin
  select count(*) into v_total
  from public.favorites f join public.listings l on l.id = f.listing_id
  where f.user_id = v_uid and l.deleted_at is null and l.status in ('active', 'reserved', 'sold', 'expired');
  select coalesce(jsonb_agg(private.listing_card_json(x.listing_id) || jsonb_build_object('price_at', x.price_at)
           order by x.created_at desc), '[]'::jsonb)
  into v_items
  from (
    select f.listing_id, f.price_at, f.created_at
    from public.favorites f join public.listings l on l.id = f.listing_id
    where f.user_id = v_uid and l.deleted_at is null and l.status in ('active', 'reserved', 'sold', 'expired')
    order by f.created_at desc limit v_size offset (v_page - 1) * v_size
  ) x;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false, 'page', v_page, 'page_size', v_size);
end
$$;

-- Ziyaretçiyken tarayıcıda biriken favoriler girişten sonra hesaba eklenir.
create or replace function public.merge_favorites(p_listing_ids uuid[])
returns uuid[]
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  insert into public.favorites (user_id, listing_id, price_at)
  select v_uid, l.id, l.price
  from public.listings l
  where l.id = any (p_listing_ids[1:200]) and l.deleted_at is null and l.status in ('active', 'reserved')
  on conflict do nothing;
  return public.my_favorite_ids();
end
$$;

comment on function public.set_favorite(uuid, boolean) is 'İlanı favoriye ekler / çıkarır; son durumu döndürür.';
comment on function public.my_favorite_ids() is 'Favori ilanlarımın kimlikleri (kalp simgelerini boyamak için; en çok 1.000).';
comment on function public.my_favorites(integer, integer) is 'Favorilerim (kart + eklendiği andaki fiyat price_at).';
comment on function public.merge_favorites(uuid[]) is 'Ziyaretçi favorilerini hesaba ekler; güncel kimlik listesini döndürür.';

-- ── Fiyat düşüşü ───────────────────────────────────────────────────────────
create table private.price_drops (
  id bigint generated always as identity primary key,
  listing_id uuid not null references public.listings (id) on delete cascade,
  old_price numeric(14, 2) not null,
  new_price numeric(14, 2) not null,
  created_at timestamptz not null default now()
);
comment on table private.price_drops is 'Fiyatı düşen ilanlar kuyruğu; notify_price_drops işi favorileyenlere bildirir ve satırı siler.';

create or replace function private.queue_price_drop()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if new.status = 'active' and new.favorite_count > 0 and new.price > 0 and new.price < old.price then
    insert into private.price_drops (listing_id, old_price, new_price) values (new.id, old.price, new.price);
  end if;
  return null;
end
$$;
create trigger listings_queue_price_drop after update of price on public.listings
  for each row when (new.price is distinct from old.price) execute function private.queue_price_drop();

create or replace function private.notify_price_drops()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  d record;
  f record;
  v_sent integer := 0;
begin
  for d in
    delete from private.price_drops q
    where q.id in (select x.id from private.price_drops x order by x.id limit 200 for update skip locked)
    returning q.listing_id, q.old_price, q.new_price
  loop
    for f in
      select fv.user_id, l.title, l.slug
      from public.favorites fv join public.listings l on l.id = fv.listing_id
      where fv.listing_id = d.listing_id and l.status = 'active' and fv.user_id <> l.owner_id
      limit 5000
    loop
      if private.notify(f.user_id, 'price_drops', 'listing.price_drop', 'Favori ilanının fiyatı düştü',
           format('%s: %s → %s', f.title, private.fmt_tl(d.old_price), private.fmt_tl(d.new_price)),
           jsonb_build_object('route', '/ilan/' || f.slug, 'listing_id', d.listing_id), null,
           format('price_drop:%s:%s', d.listing_id, d.new_price)) is not null then
        v_sent := v_sent + 1;
      end if;
    end loop;
  end loop;
  return jsonb_build_object('sent', v_sent);
end
$$;

-- ── Kayıtlı aramalar ───────────────────────────────────────────────────────
create table public.saved_searches (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  name text not null check (char_length(name) between 2 and 80),
  params jsonb not null check (jsonb_typeof(params) = 'object' and pg_column_size(params) <= 4096),
  route text not null check (route like '/%' and char_length(route) <= 500),
  notify boolean not null default true,
  last_checked_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
comment on table public.saved_searches is 'Kayıtlı aramalar. params: search_listings gövdesi; route: aramayı açan uygulama yolu.';
create index saved_searches_user_idx on public.saved_searches (user_id, created_at desc);
create index saved_searches_due_idx on public.saved_searches (last_checked_at) where notify;

create or replace function public.save_search(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_id uuid := private.arg_uuid(p, 'id', 'Kayıt');
  v_params jsonb := coalesce(p -> 'params', '{}'::jsonb) - 'page' - 'page_size' - 'sort';
  v public.saved_searches;
begin
  perform private.listing_filter_sql(v_params); -- geçersiz ölçüt varsa burada hata verir
  if v_id is null then
    if (select count(*) from public.saved_searches s where s.user_id = v_uid) >= 20 then
      perform private.raise_error('saved_search_limit', 'En fazla 20 arama kaydedebilirsin.');
    end if;
    insert into public.saved_searches (user_id, name, params, route, notify)
    values (v_uid, private.arg_text(p, 'name', 'Arama adı', 80, true, 2), v_params,
            coalesce(private.arg_text(p, 'route', 'Yol', 500), '/ilanlar/hayvan'), private.arg_bool(p, 'notify', true))
    returning * into v;
  else
    update public.saved_searches s set
      name = coalesce(private.arg_text(p, 'name', 'Arama adı', 80, false, 2), s.name),
      params = case when p ? 'params' then v_params else s.params end,
      route = coalesce(private.arg_text(p, 'route', 'Yol', 500), s.route),
      notify = private.arg_bool(p, 'notify', s.notify)
    where s.id = v_id and s.user_id = v_uid
    returning * into v;
    if not found then
      perform private.raise_error('not_found', 'Kayıtlı arama bulunamadı.', 'PT404');
    end if;
  end if;
  return to_jsonb(v) - 'user_id' - 'last_checked_at';
end
$$;

create or replace function public.my_saved_searches()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(to_jsonb(s) - 'user_id' - 'last_checked_at' order by s.created_at desc), '[]'::jsonb)
  from public.saved_searches s where s.user_id = (select auth.uid())
$$;

create or replace function public.delete_saved_search(p_id uuid)
returns void
language sql
security definer
set search_path = public, extensions, pg_temp
as $$ delete from public.saved_searches s where s.id = p_id and s.user_id = (select auth.uid()) $$;

create or replace function private.notify_saved_searches()
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  s record;
  f record;
  v_count integer;
  v_checked integer := 0;
  v_sent integer := 0;
begin
  for s in
    select * from public.saved_searches x
    where x.notify and x.last_checked_at < now() - interval '30 minutes'
    order by x.last_checked_at limit 500 for update skip locked
  loop
    v_checked := v_checked + 1;
    begin
      select * into f from private.listing_filter_sql(s.params);
      execute format('select count(*) from (select 1 from %s where %s and l.published_at > $1 and l.owner_id <> $2 limit 100) t',
        f.from_sql, f.where_sql) into v_count using s.last_checked_at, s.user_id;
      if v_count > 0 and private.notify(s.user_id, 'listing_updates', 'search.match',
           format('"%s" aramana uyan %s yeni ilan', s.name, case when v_count >= 100 then '100+' else v_count::text end),
           null, jsonb_build_object('route', s.route, 'saved_search_id', s.id)) is not null then
        v_sent := v_sent + 1;
      end if;
    exception when others then
      null; -- eskiyen ölçüt (ör. kaldırılmış tür) diğer aramaları durdurmaz
    end;
    update public.saved_searches set last_checked_at = now() where id = s.id;
  end loop;
  return jsonb_build_object('checked', v_checked, 'sent', v_sent);
end
$$;

comment on function public.save_search(jsonb) is 'Aramayı kaydeder ya da (id verilirse) günceller: {id?, name, params, route, notify}. En çok 20.';
comment on function public.my_saved_searches() is 'Kayıtlı aramalarım.';

-- ── Son bakılanlar ─────────────────────────────────────────────────────────
create index listing_views_viewer_idx on private.listing_views (viewer, created_at desc);

create or replace function public.my_recent_listings(p_limit integer default 8)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(private.listing_card_json(x.listing_id) order by x.seen desc), '[]'::jsonb)
  from (
    select v.listing_id, max(v.created_at) as seen
    from private.listing_views v join public.listings l on l.id = v.listing_id
    where v.viewer = (select auth.uid()) and l.status = 'active' and l.deleted_at is null
    group by v.listing_id order by seen desc
    limit least(greatest(coalesce(p_limit, 8), 1), 24)
  ) x
$$;
comment on function public.my_recent_listings(integer) is 'Son baktığım (hâlâ yayındaki) ilanlar.';

-- ── Değerlendirmeler ───────────────────────────────────────────────────────
create table public.reviews (
  id uuid primary key default gen_random_uuid(),
  reviewer_id uuid not null references public.profiles (id) on delete cascade,
  target_id uuid not null references public.profiles (id) on delete cascade,
  listing_id uuid references public.listings (id) on delete set null,
  rating smallint not null check (rating between 1 and 5),
  comment text check (comment is null or char_length(comment) <= 1000),
  reply text check (reply is null or char_length(reply) <= 1000),
  replied_at timestamptz,
  hidden_at timestamptz,
  hidden_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (reviewer_id <> target_id)
);
comment on table public.reviews is
  'Üye değerlendirmeleri. Bir üye, bir üyeyi aynı ilan için bir kez değerlendirir; önce mesajlaşmış ya da işlem yapmış olmaları gerekir.';
create unique index reviews_once_idx on public.reviews (reviewer_id, target_id, coalesce(listing_id, '00000000-0000-0000-0000-000000000000'));
create index reviews_target_idx on public.reviews (target_id, created_at desc) where hidden_at is null;
create index reviews_listing_idx on public.reviews (listing_id) where listing_id is not null;
create trigger reviews_set_updated_at before update on public.reviews
  for each row execute function private.set_updated_at();

create or replace function private.reviews_refresh_rating()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_target uuid := case when tg_op = 'DELETE' then old.target_id else new.target_id end;
begin
  update public.profiles p
  set rating_avg = s.avg, rating_count = s.n
  from (select coalesce(round(avg(r.rating), 2), 0) as avg, count(*)::integer as n
        from public.reviews r where r.target_id = v_target and r.hidden_at is null) s
  where p.id = v_target;
  return null;
end
$$;
create trigger reviews_refresh_rating after insert or delete or update of rating, hidden_at on public.reviews
  for each row execute function private.reviews_refresh_rating();

create or replace function private.review_json(r public.reviews)
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select jsonb_build_object(
    'id', r.id, 'rating', r.rating, 'comment', r.comment, 'reply', r.reply, 'replied_at', r.replied_at,
    'created_at', r.created_at, 'listing_id', r.listing_id,
    'listing_title', (select l.title from public.listings l where l.id = r.listing_id),
    'reviewer', private.profile_card_json(r.reviewer_id), 'target_id', r.target_id,
    'is_mine', r.reviewer_id = (select auth.uid()))
$$;

create or replace function public.submit_review(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_target uuid := private.arg_uuid(p, 'user_id', 'Üye', true);
  v_listing uuid := private.arg_uuid(p, 'listing_id', 'İlan');
  v_rating integer := private.arg_int(p, 'rating', 'Puan', 1, 5, true);
  v_comment text := private.arg_text(p, 'comment', 'Yorum', 1000);
  v public.reviews;
begin
  if v_target = v_uid then
    perform private.raise_error('invalid_user', 'Kendini değerlendiremezsin.');
  end if;
  -- 08_messaging: karşılıklı mesajlaşma ya da tamamlanan işlem
  if not private.had_interaction(v_uid, v_target) then
    perform private.raise_error('review_not_allowed',
      'Değerlendirme yazabilmek için bu üyeyle uygulama üzerinden iletişim kurmuş olmalısın.');
  end if;
  if v_listing is not null and not exists (
    select 1 from public.listings l where l.id = v_listing and l.owner_id in (v_uid, v_target)) then
    v_listing := null;
  end if;
  perform private.enforce_rate_limit('review', 'review_daily_limit', 20, interval '1 day');

  insert into public.reviews (reviewer_id, target_id, listing_id, rating, comment)
  values (v_uid, v_target, v_listing, v_rating, v_comment)
  on conflict (reviewer_id, target_id, coalesce(listing_id, '00000000-0000-0000-0000-000000000000'))
  do update set rating = excluded.rating, comment = excluded.comment
  returning * into v;

  perform private.notify(v_target, 'system', 'review.new', 'Yeni bir değerlendirme aldın',
    format('%s puan%s', v_rating, coalesce(': ' || left(v_comment, 200), '')),
    '{"route": "/profil"}'::jsonb, v_uid, 'review:' || v.id);
  return private.review_json(v);
end
$$;

create or replace function public.reply_review(p_id uuid, p_reply text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v public.reviews;
begin
  update public.reviews r
  set reply = nullif(left(btrim(p_reply), 1000), ''), replied_at = case when nullif(btrim(p_reply), '') is not null then now() end
  where r.id = p_id and r.target_id = v_uid and r.hidden_at is null
  returning * into v;
  if not found then
    perform private.raise_error('not_found', 'Değerlendirme bulunamadı.', 'PT404');
  end if;
  return private.review_json(v);
end
$$;

create or replace function public.list_reviews(p_user_id uuid, p_page integer default 1, p_page_size integer default 10)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_size integer := least(greatest(coalesce(p_page_size, 10), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_total integer;
  v_items jsonb;
begin
  select count(*) into v_total from public.reviews r where r.target_id = p_user_id and r.hidden_at is null;
  select coalesce(jsonb_agg(private.review_json(r) order by r.created_at desc), '[]'::jsonb) into v_items
  from (select * from public.reviews x where x.target_id = p_user_id and x.hidden_at is null
        order by x.created_at desc limit v_size offset (v_page - 1) * v_size) r;
  return jsonb_build_object('items', v_items, 'total', v_total, 'total_capped', false, 'page', v_page, 'page_size', v_size,
    'distribution', (select coalesce(jsonb_object_agg(t.rating, t.n), '{}'::jsonb) from (
       select r.rating, count(*) as n from public.reviews r
       where r.target_id = p_user_id and r.hidden_at is null group by r.rating) t));
end
$$;

comment on function public.submit_review(jsonb) is
  'Üyeyi değerlendirir: {user_id, listing_id?, rating 1..5, comment?}. İkinci kez gönderilirse günceller. Hata: review_not_allowed (hiç iletişim yok).';
comment on function public.reply_review(uuid, text) is 'Hakkımda yazılan değerlendirmeye yanıt (boş metin yanıtı siler).';
comment on function public.list_reviews(uuid, integer, integer) is 'Üyenin aldığı değerlendirmeler + puan dağılımı (herkese açık).';

-- ── Şikâyetler ─────────────────────────────────────────────────────────────
create type public.report_target as enum ('listing', 'user', 'review', 'message', 'question', 'answer');
create type public.report_reason as enum (
  'fraud', 'wrong_info', 'sold_already', 'duplicate', 'prohibited', 'abuse', 'personal_data', 'other'
);
comment on type public.report_reason is
  'fraud (Dolandırıcılık şüphesi), wrong_info (Yanlış bilgi), sold_already (Zaten satılmış), duplicate (Tekrarlanan ilan), prohibited (Yasak ürün), abuse (Hakaret / taciz), personal_data (Kişisel veri), other.';
create type public.report_status as enum ('open', 'resolved', 'dismissed');

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles (id) on delete cascade,
  target_type public.report_target not null,
  target_id text not null check (char_length(target_id) <= 60),
  reason public.report_reason not null,
  detail text check (detail is null or char_length(detail) <= 1000),
  status public.report_status not null default 'open',
  handled_by uuid references auth.users (id) on delete set null,
  handled_at timestamptz,
  resolution_note text,
  created_at timestamptz not null default now()
);
comment on table public.reports is 'Üye şikâyetleri. Aynı üye aynı içeriği bir kez bildirebilir (açıkken).';
create unique index reports_once_idx on public.reports (reporter_id, target_type, target_id) where status = 'open';
create index reports_queue_idx on public.reports (created_at) where status = 'open';
create index reports_target_idx on public.reports (target_type, target_id);

create or replace function public.submit_report(p jsonb)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  v_type public.report_target := private.arg_enum(p, 'target_type', 'Bildirim türü', 'public.report_target', true);
  v_target text := private.arg_text(p, 'target_id', 'İçerik', 60, true);
  v_reason public.report_reason := private.arg_enum(p, 'reason', 'Neden', 'public.report_reason', true);
  v_detail text := private.arg_text(p, 'detail', 'Açıklama', 1000);
  v_open integer;
  v_exists boolean;
begin
  perform private.enforce_rate_limit('report', 'report_daily_limit', 20, interval '1 day');
  if v_type = 'message' then
    -- Yalnızca kendi sohbetindeki, karşı tarafın yazdığı mesaj bildirilebilir.
    v_exists := v_target ~ '^\d{1,18}$' and exists (
      select 1 from public.messages m join public.conversations c on c.id = m.conversation_id
      where m.id = v_target::bigint and m.sender_id <> v_uid and v_uid in (c.starter_id, c.recipient_id));
  else
    v_target := private.arg_uuid(p, 'target_id', 'İçerik', true)::text;
    v_exists := case v_type
      when 'listing' then exists (select 1 from public.listings l where l.id = v_target::uuid and l.deleted_at is null and l.owner_id <> v_uid)
      when 'user' then exists (select 1 from public.profiles pr where pr.id = v_target::uuid and pr.id <> v_uid)
      when 'question' then exists (select 1 from public.questions q where q.id = v_target::uuid)
      when 'answer' then exists (select 1 from public.answers a where a.id = v_target::uuid)
      else exists (select 1 from public.reviews r where r.id = v_target::uuid) end;
  end if;
  if not v_exists then
    perform private.raise_error('not_found', 'Bildirilecek içerik bulunamadı.', 'PT404');
  end if;
  insert into public.reports (reporter_id, target_type, target_id, reason, detail)
  values (v_uid, v_type, v_target, v_reason, v_detail)
  on conflict (reporter_id, target_type, target_id) where status = 'open'
  do update set reason = excluded.reason, detail = coalesce(excluded.detail, reports.detail);

  -- Çok sayıda farklı üyenin bildirdiği ilan incelenene kadar yayından alınır.
  if v_type = 'listing' then
    select count(*) into v_open from public.reports r
    where r.target_type = 'listing' and r.target_id = v_target and r.status = 'open';
    if v_open >= private.setting_int('report_auto_hold_count', 5) then
      perform set_config('th.system_action', 'on', true);
      update public.listings l
      set status = 'pending', risk_score = greatest(l.risk_score, 90),
          risk_reasons = array_append(array_remove(l.risk_reasons, 'Çok sayıda şikâyet'), 'Çok sayıda şikâyet')
      where l.id = v_target::uuid and l.status = 'active';
      perform set_config('th.system_action', '', true);
    end if;
  end if;
end
$$;

create or replace function private.report_target_json(p_type public.report_target, p_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  return case p_type
    when 'listing' then private.listing_card_json(p_id::uuid)
    when 'user' then private.profile_card_json(p_id::uuid)
    when 'review' then (select private.review_json(r) from public.reviews r where r.id = p_id::uuid)
    when 'message' then (select jsonb_build_object('id', m.id, 'body', m.body, 'sender', private.profile_card_json(m.sender_id))
                         from public.messages m where m.id = p_id::bigint)
    when 'question' then (select jsonb_build_object('id', q.id, 'body', q.body, 'author', private.profile_card_json(q.author_id))
                          from public.questions q where q.id = p_id::uuid)
    else (select jsonb_build_object('id', a.id, 'body', a.body, 'author', private.profile_card_json(a.author_id))
          from public.answers a where a.id = p_id::uuid) end;
end
$$;

create or replace function public.list_reports(
  p_status public.report_status default 'open', p_page integer default 1, p_page_size integer default 20
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_size integer := least(greatest(coalesce(p_page_size, 20), 1), 50);
  v_page integer := least(greatest(coalesce(p_page, 1), 1), 2400 / v_size);
  v_total integer;
  v_items jsonb;
begin
  perform private.require_staff();
  select count(*) into v_total from (select 1 from public.reports r where r.status = p_status limit 10001) t;
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', r.id, 'target_type', r.target_type, 'target_id', r.target_id, 'reason', r.reason, 'detail', r.detail,
           'status', r.status, 'resolution_note', r.resolution_note, 'created_at', r.created_at, 'handled_at', r.handled_at,
           'reporter', private.profile_card_json(r.reporter_id),
           'open_count', (select count(*) from public.reports o where o.target_type = r.target_type and o.target_id = r.target_id and o.status = 'open'),
           'target', private.report_target_json(r.target_type, r.target_id)) order by r.created_at), '[]'::jsonb)
  into v_items
  from (select * from public.reports x where x.status = p_status order by x.created_at limit v_size offset (v_page - 1) * v_size) r;
  return jsonb_build_object('items', v_items, 'total', least(v_total, 10000), 'total_capped', v_total > 10000,
    'page', v_page, 'page_size', v_size);
end
$$;

-- p_action: dismiss (yersiz) | resolve (gereği yapıldı) | remove (içeriği kaldır)
create or replace function public.resolve_report(p_id uuid, p_action text, p_note text default null)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_staff();
  r public.reports;
  v_note text := nullif(left(btrim(p_note), 500), '');
begin
  select * into r from public.reports where id = p_id for update;
  if not found then
    perform private.raise_error('not_found', 'Şikâyet bulunamadı.', 'PT404');
  end if;
  if r.status <> 'open' then
    perform private.raise_error('already_reviewed', 'Bu şikâyet daha önce sonuçlandırılmış.');
  end if;
  if coalesce(p_action, '') not in ('dismiss', 'resolve', 'remove') then
    perform private.raise_error('invalid_action', 'Geçersiz işlem.');
  end if;
  if p_action = 'remove' then
    if r.target_type = 'listing' then
      perform public.set_listing_status(r.target_id::uuid, 'rejected', coalesce(v_note, 'Şikâyet üzerine incelendi ve kurallara aykırı bulundu.'));
    elsif r.target_type = 'review' then
      update public.reviews set hidden_at = now(), hidden_reason = v_note where id = r.target_id::uuid;
    elsif r.target_type = 'question' then
      update public.questions set hidden_at = now() where id = r.target_id::uuid;
    elsif r.target_type = 'answer' then
      update public.answers set hidden_at = now() where id = r.target_id::uuid;
    elsif r.target_type = 'message' then
      update public.messages set deleted_at = now() where id = r.target_id::bigint;
    else
      perform private.raise_error('invalid_action', 'Bu içerik türü buradan kaldırılamaz; ilgili ekrandan işlem yapın.');
    end if;
  end if;
  -- Aynı içerik hakkındaki bütün açık şikâyetler birlikte kapanır.
  update public.reports
  set status = case when p_action = 'dismiss' then 'dismissed' else 'resolved' end::public.report_status,
      handled_by = v_uid, handled_at = now(), resolution_note = v_note
  where target_type = r.target_type and target_id = r.target_id and status = 'open';
  perform private.audit('report_' || p_action, 'reports', p_id::text,
    jsonb_build_object('target_type', r.target_type, 'target_id', r.target_id, 'note', v_note));
  if p_action <> 'dismiss' then
    perform private.notify(r.reporter_id, 'system', 'report.resolved', 'Bildirimin için teşekkürler',
      'Bildirdiğin içeriği inceledik ve gereğini yaptık.', '{"route": "/yardim"}'::jsonb);
  end if;
end
$$;

comment on function public.submit_report(jsonb) is
  'Şikâyet gönderir: {target_type: listing | user | review | message | question | answer, target_id, reason, detail?}. Bir ilana report_auto_hold_count (5) farklı üyeden açık şikâyet gelirse ilan incelemeye alınır.';
comment on function public.list_reports(public.report_status, integer, integer) is 'PERSONEL: şikâyet kuyruğu (eskiden yeniye), hedef içeriğin özetiyle.';
comment on function public.resolve_report(uuid, text, text) is 'PERSONEL: dismiss (yersiz) | resolve (gereği yapıldı) | remove (ilanı reddet / yorumu gizle). Aynı içerikle ilgili bütün açık şikâyetleri kapatır.';

insert into private.app_settings (key, value, description) values
  ('report_auto_hold_count', '5', 'Bir ilan bu kadar farklı üye tarafından şikâyet edilirse incelenene kadar yayından alınır')
on conflict (key) do nothing;

-- ── Yetkiler ve zamanlama ──────────────────────────────────────────────────
select private.lock_tables('public.favorites', 'public.saved_searches', 'public.reviews', 'public.reports');
select private.expose_rpc(array[
  'public.set_favorite(uuid, boolean)', 'public.my_favorite_ids()', 'public.my_favorites(integer, integer)',
  'public.merge_favorites(uuid[])', 'public.save_search(jsonb)', 'public.my_saved_searches()',
  'public.delete_saved_search(uuid)', 'public.my_recent_listings(integer)',
  'public.submit_review(jsonb)', 'public.reply_review(uuid, text)',
  'public.submit_report(jsonb)', 'public.list_reports(public.report_status, integer, integer)',
  'public.resolve_report(uuid, text, text)'
]);
select private.expose_rpc(array['public.list_reviews(uuid, integer, integer)'], p_to_anon => true);

select private.schedule_job('th_engagement_price_drops', '*/5 * * * *', $$select private.run_job('notify_price_drops')$$);
select private.schedule_job('th_engagement_saved_searches', '*/15 * * * *', $$select private.run_job('notify_saved_searches')$$);
