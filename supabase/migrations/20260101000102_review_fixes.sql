-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 102 — Platform, üyelik ve güven düzeltmeleri
--
--  • Haritadan gelen koordinat (14-15 ondalık hane) kabul edilir; haritada nokta
--    seçmemiş üyenin konumu ilçesinin merkezidir.
--  • Ekip adı taklit edilemez; onaylı kimliğin adı değişmez; yönetici rozeti geri alır;
--    moderatör kendi başvurusunu ve kendi uyuşmazlığını sonuçlandıramaz.
--  • Askıdaki ya da uyuşmazlığı süren hesap, inceleme bitmeden silinemez.
--  • Üye başına günlük dosya sınırı; yüklenmiş dosya sonradan değiştirilemez; uyuşmazlık
--    aramasında gizlilik.
--  • Kurum onayı belgedeki kurum içindir: ad değişince ya da yeni kurum açılınca yeniden bakılır.
--  • Site, sahibinin vermediği sözü vermez: destek saatleri boş başlar, emanet ödeme sorusu
--    hizmetin henüz açılmadığını söyler.
-- ════════════════════════════════════════════════════════════════════════════

-- Yüklenmiş dosyalar değiştirilemediği için küçük düzeltmeler işlevin içinde, yerinde
-- yapılır. Aranan parça tam bir kez geçmiyorsa migration durur (sessizce atlanmaz).
create function private.patch_function(p_function regprocedure, p_old text, p_new text)
returns void
language plpgsql
set search_path = pg_catalog, pg_temp
as $$
declare
  v_def text := replace(pg_get_functiondef(p_function), E'\r', '');
  v_old text := replace(p_old, E'\r', '');
begin
  if length(v_def) - length(replace(v_def, v_old, '')) <> length(v_old) then
    raise exception '% içinde tam bir kez geçmesi gereken parça bulunamadı: %', p_function, left(v_old, 90);
  end if;
  execute replace(v_def, v_old, replace(p_new, E'\r', '')); -- "create or replace": sahibi ve yetkileri değişmez
end
$$;
revoke execute on function private.patch_function(regprocedure, text, text) from public, anon, authenticated;
comment on function private.patch_function(regprocedure, text, text) is
  'Yalnızca migration''lar için: işlevin gövdesindeki parçayı değiştirir; parça tam bir kez geçmiyorsa hata verir.';

-- ── Sayılar ve konum ───────────────────────────────────────────────────────
select private.patch_function('private.arg_num(jsonb, text, text, numeric, numeric, boolean)',
$old$(\.\d{1,10})?$$old$, $new$(\.\d{1,30})?$$new$);

select private.patch_function('private.account_json(uuid)',
$old$  join public.profile_private pp on pp.user_id = p.id
$old$,
$new$  join public.profile_private pp on pp.user_id = p.id
  left join public.districts d on d.id = p.district_id
$new$);
select private.patch_function('private.account_json(uuid)',
$old$'lat', p.lat, 'lng', p.lng,$old$, $new$'lat', coalesce(p.lat, d.lat), 'lng', coalesce(p.lng, d.lng),$new$);

-- Günlük sınıra takılan üyeye "biraz sonra" denmez.
select private.patch_function('private.enforce_rate_limit(text, text, integer, interval)',
$old$      'Kısa sürede çok fazla işlem yaptın. Biraz sonra yeniden dene.');$old$,
$new$      case when p_window >= interval '1 day' then 'Bu işlemin günlük sınırına ulaştın. Yarın yeniden deneyebilirsin.'
        else 'Kısa sürede çok fazla işlem yaptın. Biraz sonra yeniden dene.' end);$new$);

-- ── Ad ─────────────────────────────────────────────────────────────────────
-- Görünmez harfler, vurgular ve noktalama ayıklanır; Latin harfine benzeyen harf ve rakamlar
-- (Tar1mHayat) Latin karşılığına çevrilip bakılır. Tek sözcükte iki alfabe de (taklit yolu) kapalıdır.
create function private.reserved_name(p_name text)
returns boolean
language sql
immutable
as $$
  select x.s ~ '(tar[il1]+(m+|rn)|^tarm)ha+y+a+t' or x.s ~ 't[a4]r[il1]mh[a4]y[a4]t'
      or x.s ~ '^(resmi|canli|teknik|site|super|genel|musteri|uye|kullanici|odeme|emanet)?(destek|destegi|yonetici|yonetim|yonetimi|moderator|adm[il1]n|admini|administrator|yardim|guvenlik|denetim|musterihizmetleri|musteritemsilcisi)(ekibi|merkezi|hatti|birimi|servisi|temsilcisi|uzmani|gorevlisi|sorumlusu)?[0-9]*$'
      or x.n ~ '[a-z][\u0370-\u03FF\u0400-\u052F]|[\u0370-\u03FF\u0400-\u052F][a-z]'
  from (
    -- s: vurguları atılmış, benzer harfleri Latin'e çevrilmiş, yalnızca harf ve rakam
    select b.n, regexp_replace(lower(translate(regexp_replace(normalize(b.n, NFD), '[\u0300-\u036F\u1AB0-\u1AFF\u1DC0-\u1DFF\u20D0-\u20FF]', '', 'g'),
             'ɑɐəɪᴀʀᴛʏʜᴍаеікмнорстухһαικμνορτυηАЕІКМНОРСТУХΑΕΗΙΚΜΝΟΡΤΥΧ',
             'aaeiartyhmaeikmhopctyxhaikmvoptuhaeikmhopctyxaehikmnoptyx')), '[^a-z0-9]', '', 'g') as s
    from (select private.tr_normalize(regexp_replace(regexp_replace(normalize(left(p_name, 300), NFKC),
      '[\u0001-\u001F\u007F-\u009F\u00AD\u034F\u061C\u115F\u1160\u17B4\u17B5\u180B-\u180E\u200B-\u200F\u202A-\u202E\u2060-\u206F\u3164\uFE00-\uFE0F\uFEFF\uFFA0]', '', 'g'),
      '[\u00A0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000]', ' ', 'g')) as n) b) x
$$;
revoke execute on function private.reserved_name(text) from public, anon, authenticated;
comment on function private.reserved_name(text) is 'Üyenin TarımHayat ekibi gibi görünmesini sağlayacak ad mı?';

select private.patch_function('public.update_my_profile(jsonb)',
$old$  if p ? 'province_id' then
    v_province :=$old$,
$new$  if private.reserved_name(p ->> 'display_name') and not private.is_staff()
     and btrim(p ->> 'display_name') is distinct from (select pr.display_name from public.profiles pr where pr.id = v_uid) then
    perform private.raise_error('invalid_display_name', 'Bu ad kullanılamaz: ekip adına benzeyen ya da farklı alfabeleri karıştıran adlar kapalıdır. Başka bir görünen ad seç.');
  end if;
  if p ? 'province_id' then
    v_province :=$new$);
-- Ekip belgedeki adı onayladı; ad sonradan değişirse rozet yanlış kişiyi doğrular.
select private.patch_function('public.update_my_profile(jsonb)',
$old$  if p ? 'full_name' then$old$,
$new$  if p ? 'full_name' and exists (
    select 1 from public.profiles pr join public.profile_private pp on pp.user_id = pr.id
    where pr.id = v_uid and pr.identity_verified and pp.full_name is not null
      and private.tr_normalize(p ->> 'full_name') is distinct from private.tr_normalize(pp.full_name)) then
    perform private.raise_error('name_locked', 'Kimliğin onaylı olduğu için ad soyadın buradan değişmez. Değişiklik için Yardım Merkezi''nden yaz.');
  end if;
  if p ? 'full_name' then$new$);
-- Rozetin yanında herkesin gördüğü ad görünen addır: onaylanan adın bir sözcüğünü taşır.
select private.patch_function('public.update_my_profile(jsonb)',
$old$  if p ? 'province_id' then
    v_province :=$old$,
$new$  if btrim(p ->> 'display_name') <> '' and exists (
    select 1 from public.profiles pr join public.profile_private pp on pp.user_id = pr.id
    where pr.id = v_uid and pr.identity_verified and pp.full_name is not null
      and btrim(p ->> 'display_name') is distinct from pr.display_name
      and not exists (
        select 1 from regexp_split_to_table(private.tr_normalize(left(p ->> 'display_name', 100)), '[[:space:][:punct:]]+') w
        where char_length(w) > 1 and w = any (regexp_split_to_array(private.tr_normalize(pp.full_name), '[[:space:][:punct:]]+')))) then
    perform private.raise_error('name_locked', 'Kimliğin onaylı olduğu için görünen adında adın ya da soyadın geçmeli. Örnek: Kaya Çiftliği.');
  end if;
  if p ? 'province_id' then
    v_province :=$new$);
-- Uzun adla kayıt da açılır (görünen ad en çok 60 harf).
select private.patch_function('private.handle_new_user()',
$old$  v_display := coalesce(v_display, private.short_display_name(v_full_name), 'TarımHayat Üyesi');
  if char_length(v_display) < 2 then$old$,
$new$  v_display := btrim(left(coalesce(v_display, private.short_display_name(v_full_name), 'TarımHayat Üyesi'), 60));
  if char_length(v_display) < 2 or private.reserved_name(v_display) then$new$);

select private.patch_function('public.get_public_profile(uuid)', $old$'bio', p.bio,$old$, $new$'bio', p.bio, 'is_suspended', p.is_suspended,$new$);

-- ── Hesap kapatma ──────────────────────────────────────────────────────────
create function private.require_closable_account(p_user_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  if exists (select 1 from public.organizations o
             join public.organization_members m on m.organization_id = o.id and m.user_id <> p_user_id
             where o.owner_id = p_user_id and o.deleted_at is null) then
    perform private.raise_error('organization_has_members', 'Kurumunda başka üyeler var. Önce kurumu bir üyeye devret ya da kapat.');
  end if;
  if exists (select 1 from public.profiles p where p.id = p_user_id and p.is_suspended) then
    perform private.raise_error('account_under_review', 'Askıdaki hesap, inceleme bitmeden kapatılamaz. Yardım Merkezi''nden bize yaz.');
  end if;
  if exists (select 1 from public.disputes d where p_user_id in (d.opener_id, d.other_id) and d.status in ('open', 'in_review'))
     or exists (select 1 from public.escrows e where p_user_id in (e.buyer_id, e.seller_id)
                and e.status in ('awaiting_payment', 'funded', 'delivered', 'disputed')) then
    perform private.raise_error('open_dispute', 'Süren bir uyuşmazlık ya da emanet işlemin var. Sonuçlanınca hesabını kapatabilirsin; acelesi varsa Yardım Merkezi''nden yaz.');
  end if;
end
$$;
revoke execute on function private.require_closable_account(uuid) from public, anon, authenticated;

-- İstemci, dosyaları silmeden ÖNCE bunu çağırır.
create function public.check_account_closing()
returns void
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  perform private.require_closable_account(private.require_user());
end
$$;
comment on function public.check_account_closing() is
  'Hesap şimdi kapatılabilir mi? Kapatılamazsa nedenini söyleyen hata verir: organization_has_members, account_under_review, open_dispute.';

create or replace function public.delete_my_account(p_confirm text)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_user();
begin
  if private.tr_normalize(coalesce(p_confirm, '')) <> 'hesabimi sil' then
    perform private.raise_error('invalid_confirm', 'Onaylamak için "Hesabımı sil" yazmalısın.');
  end if;
  perform private.require_closable_account(v_uid);
  perform private.close_account(v_uid);
end
$$;

-- Kabul edilmiş davetteki ad / e-posta, ilanlardaki açık adres ve tam konum, profildeki il / ilçe de silinir.
select private.patch_function('private.purge_user_data(uuid)',
$old$  delete from public.organization_invites where invited_by = p_user_id;$old$,
$new$  delete from public.organization_invites i where p_user_id in (i.invited_by, i.accepted_by)
     or i.email = (select lower(a.email::text) from public.profile_private a where a.user_id = p_user_id);
  update public.listings set address_text = null, lat = round(lat::numeric, 2), lng = round(lng::numeric, 2) where owner_id = p_user_id;$new$);
select private.patch_function('private.close_account(uuid)',
$old$      lat = null, lng = null, organization_id = null,$old$,
$new$      province_id = null, district_id = null, lat = null, lng = null, organization_id = null,$new$);

-- ── Doğrulamalar ───────────────────────────────────────────────────────────
-- "Belgemi sil" daha önce reddedilen dosyaları da siler.
select private.patch_function('public.my_verifications()',
$old$'document_path', case when r.status <> 'pending' then r.document_path end,$old$,
$new$'document_path', case when r.status <> 'pending' then r.document_path end,
      'document_paths', (select coalesce(jsonb_agg(d.document_path order by d.created_at), '[]'::jsonb) from public.verification_requests d
                         where d.user_id = p.id and d.type = t.type and d.status <> 'pending' and d.document_path is not null),$new$);

create function public.revoke_verification(p_user_id uuid, p_type public.verification_type, p_reason text)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_admin();
begin
  if nullif(btrim(p_reason), '') is null then
    perform private.raise_error('missing_field', 'Gerekçe zorunludur.');
  end if;
  update public.verification_requests
  set status = 'rejected', reject_reason = left(btrim(p_reason), 500), reviewed_by = v_uid, reviewed_at = now()
  where user_id = p_user_id and type = p_type and status = 'approved';
  if not found then
    perform private.raise_error('not_found', 'Onaylı bir doğrulama bulunamadı.', 'PT404');
  end if;
  update public.profiles p set
    identity_verified = p.identity_verified and p_type <> 'identity',
    cks_verified = p.cks_verified and p_type <> 'cks',
    vet_verified = p.vet_verified and p_type <> 'vet_diploma',
    professional_verified = exists (select 1 from public.verification_requests r
      where r.user_id = p.id and r.status = 'approved' and r.type in ('vet_diploma', 'company', 'vehicle_permit'))
  where p.id = p_user_id;
  if p_type = 'vet_diploma' then
    update public.listing_vet lv set license_verified = false from public.listings l where l.id = lv.listing_id and l.owner_id = p_user_id;
    update public.answers set is_expert = false where author_id = p_user_id and is_expert;
  elsif p_type = 'company' then
    update public.organizations set verified = false where owner_id = p_user_id;
  end if;
  perform private.audit('verification_revoke', 'profiles', p_user_id::text, jsonb_build_object('type', p_type, 'reason', left(p_reason, 500)));
  perform private.notify(p_user_id, 'system', 'verification.rejected', 'Bir doğrulaman geri alındı', left(btrim(p_reason), 500), '{"route": "/guven-sistemi"}'::jsonb);
end
$$;
comment on function public.revoke_verification(uuid, public.verification_type, text) is
  'YÖNETİCİ: onaylı doğrulamayı gerekçesiyle geri alır; rozetler yeniden hesaplanır. Hatalar: not_found, missing_field.';

select private.patch_function('public.review_verification(uuid, boolean, text)',
$old$  if v_req.status <> 'pending' then$old$,
$new$  if v_req.user_id = v_uid and not private.is_admin() then
    perform private.raise_error('forbidden', 'Kendi başvurunu sonuçlandıramazsın; başka bir ekip üyesi incelemeli.', '42501');
  end if;
  if v_req.status <> 'pending' then$new$);
select private.patch_function('public.admin_set_suspended(uuid, boolean, text)', 'önce ekipten çıkarın.', 'önce ekipten çıkar.');
-- Yönetici, geri alabileceği onaylı belgeleri üye listesinde görür.
select private.patch_function('public.admin_users(text, integer, integer)',
$old$ 'created_at', p.created_at)$old$,
$new$ 'created_at', p.created_at,
                      'verified_types', (select coalesce(jsonb_agg(distinct r.type), '[]'::jsonb) from public.verification_requests r
                                         where r.user_id = h.id and r.status = 'approved'))$new$);

select private.expose_rpc(array[
  'public.check_account_closing()', 'public.revoke_verification(uuid, public.verification_type, text)'
]);

-- ── Kurum ──────────────────────────────────────────────────────────────────
-- İşletme belgesi bir kurum adına onaylanır. Ad değişince ya da başka bir kurum açılınca onay düşer:
-- belge duruyorsa başvuru yeniden incelemeye döner, silinmişse üye belgesini yeniden gönderir.
create function private.recheck_company(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  update public.verification_requests r
  set id = gen_random_uuid(), -- ekip, eski adı gördüğü ekrandan onay veremesin
      status = case when r.document_path is null then 'rejected' else 'pending' end::public.verification_status,
      reject_reason = case when r.document_path is null then 'Kurumun değişti. Adını belgeyle karşılaştırabilmemiz için işletme belgeni yeniden gönder.' end,
      reviewed_by = null, reviewed_at = null
  where r.user_id = p_user_id and r.type = 'company' and r.status in ('approved', 'pending');
  update public.profiles p set professional_verified = exists (select 1 from public.verification_requests r
    where r.user_id = p.id and r.status = 'approved' and r.type in ('vet_diploma', 'company', 'vehicle_permit'))
  where p.id = p_user_id and p.professional_verified;
end
$$;
revoke execute on function private.recheck_company(uuid) from public, anon, authenticated;
comment on function private.recheck_company(uuid) is
  'İşletme onayını yeni kurum adı için yeniden incelemeye döndürür; rozeti yeniden hesaplar.';
select private.patch_function('public.save_organization(jsonb)',
$old$  perform private.check_place(v_province, v_district);$old$,
$new$  perform private.check_place(v_province, v_district);
  if private.reserved_name(p ->> 'name') and not private.is_staff() then
    perform private.raise_error('invalid_name', 'Bu ad kullanılamaz: ekip adına benzeyen ya da farklı alfabeleri karıştıran adlar kapalıdır. Başka bir kurum adı yaz.');
  end if;$new$);
select private.patch_function('public.save_organization(jsonb)',
$old$      name = coalesce(private.arg_text(p, 'name', 'Kurum adı', 120, false, 2), x.name),$old$,
$new$      verified = x.verified and private.tr_normalize(coalesce(nullif(btrim(p ->> 'name'), ''), x.name)) = private.tr_normalize(x.name),
      name = coalesce(private.arg_text(p, 'name', 'Kurum adı', 120, false, 2), x.name),$new$);
select private.patch_function('public.save_organization(jsonb)',
$old$    where x.id = o.id;
$old$,
$new$    where x.id = o.id;
    if private.tr_normalize(coalesce(nullif(btrim(p ->> 'name'), ''), o.name)) <> private.tr_normalize(o.name) then
      perform private.recheck_company(o.owner_id);
    end if;
$new$);
select private.patch_function('public.save_organization(jsonb)',
$old$    returning * into o;$old$,
$new$    returning * into o;
    perform private.recheck_company(v_uid);$new$);
select private.patch_function('public.transfer_organization(uuid)',
$old$  update public.organizations set owner_id = p_user_id where id = o.id;$old$,
$new$  update public.organizations set owner_id = p_user_id, verified = false where id = o.id; -- onay, belgeyi veren sahibindir
  perform private.recheck_company(p_user_id);$new$);
-- Yöneticiyi yalnızca sahip düşürür ya da çıkarır.
select private.patch_function('public.set_member_role(uuid, public.org_member_role)',
$old$  update public.organization_members set role = p_role$old$,
$new$  if o.owner_id <> private.require_user() and exists (
    select 1 from public.organization_members m where m.organization_id = o.id and m.user_id = p_user_id and m.role = 'admin') then
    perform private.raise_error('forbidden', 'Yöneticinin yetkisini yalnızca kurumun sahibi değiştirebilir.', '42501');
  end if;
  update public.organization_members set role = p_role$new$);
select private.patch_function('public.remove_member(uuid)',
$old$  if not exists (select 1 from public.organization_members m$old$,
$new$  if p_user_id <> v_uid and o.owner_id <> v_uid and exists (
    select 1 from public.organization_members m where m.organization_id = o.id and m.user_id = p_user_id and m.role = 'admin') then
    perform private.raise_error('forbidden', 'Yöneticiyi yalnızca kurumun sahibi çıkarabilir.', '42501');
  end if;
  if not exists (select 1 from public.organization_members m$new$);

-- ── Uyuşmazlık ─────────────────────────────────────────────────────────────
-- Dizinli arama; hiç yayınlanmamış ilan yabancıya görünmez.
select private.patch_function('public.open_dispute(jsonb)',
$old$    select * into l from public.listings x
    where x.public_no::text = regexp_replace(private.arg_text(p, 'listing_ref', 'İlan numarası', 60, true), '^\D+', '')
       or x.id::text = p ->> 'listing_ref' limit 1;
    if not found then$old$,
$new$    if p ->> 'listing_ref' ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then
      select * into l from public.listings x where x.id = (p ->> 'listing_ref')::uuid;
    else
      select * into l from public.listings x
      where x.public_no = (regexp_match(private.arg_text(p, 'listing_ref', 'İlan numarası', 60, true), '^\D*(\d{1,12})$'))[1]::bigint;
    end if;
    if not found or (l.owner_id <> v_uid and l.published_at is null) then$new$);
select private.patch_function('public.open_dispute(jsonb)',
$old$x.listing_id = l.id and x.status in ('open', 'in_review'))$old$,
$new$x.listing_id = l.id and x.status in ('open', 'in_review') and (v_escrow is null or x.escrow_id is not null))$new$);
select private.patch_function('public.close_dispute(uuid, text)',
$old$private.is_staff() and v_uid <> d.opener_id;$old$,
$new$private.is_staff() and v_uid <> d.opener_id and (private.is_admin() or v_uid is distinct from d.other_id);$new$);
select private.patch_function('public.close_dispute(uuid, text)',
$old$  if v_staff and nullif(btrim(p_resolution), '') is null then$old$,
$new$  if exists (select 1 from public.escrows e where e.id = d.escrow_id and e.status = 'disputed') then
    perform private.raise_error('escrow_pending', 'Bu kayda bağlı emanetin sonucu belirlenmeden kayıt kapatılamaz.');
  end if;
  if v_staff and nullif(btrim(p_resolution), '') is null then$new$);
select private.patch_function('private.dispute_json(public.disputes, boolean)',
$old$    'escrow_id', d.escrow_id,$old$,
$new$    'escrow_id', d.escrow_id, 'escrow_status', (select e.status from public.escrows e where e.id = d.escrow_id),$new$);
-- Engellenen üyenin yanıtı kayıtta görünür ama engelleyene bildirim olarak gitmez; art arda
-- yazılan yanıtlar okunana dek tek bildirimde toplanır.
select private.patch_function('public.reply_dispute(uuid, text)',
$old$    if u is not null and u <> v_uid then$old$,
$new$    if u is not null and u <> v_uid and (v_staff or not private.is_blocked_between(u, v_uid)) then
      delete from public.notifications n
      where n.user_id = u and n.read_at is not null and n.dedupe_key = format('dispute.reply:%s:%s', d.id, v_uid);$new$);
select private.patch_function('public.reply_dispute(uuid, text)',
$old$'dispute_id', d.id), v_uid);$old$,
$new$'dispute_id', d.id), v_uid, format('dispute.reply:%s:%s', d.id, v_uid));$new$);

-- ── Dosyalar ───────────────────────────────────────────────────────────────
insert into private.app_settings (key, value, description) values
  ('upload_daily_limit', '600', 'Bir üyenin 24 saatte yükleyebileceği dosya sayısı (her fotoğraf iki dosyadır)'),
  ('upload_daily_mb', '150', 'Bir üyenin 24 saatte yükleyebileceği toplam boyut (MB)')
on conflict (key) do nothing;

-- Depolama API'si yetkiyi geri alınan bir işlemde sınar; bu yüzden sayaç yazılmaz, var olan satırlar sayılır.
create function private.can_upload()
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_prefix text := v_uid::text || '/%';
  v_files bigint;
  v_bytes numeric;
begin
  if not exists (select 1 from public.profiles p where p.id = v_uid and p.deleted_at is null and not p.is_suspended) then
    return false;
  end if;
  select count(*), coalesce(sum((o.metadata ->> 'size')::numeric), 0) into v_files, v_bytes
  from storage.objects o
  where o.bucket_id = any (array['listing-photos', 'avatars', 'org-media', 'verification-docs', 'chat-media', 'herd-docs', 'support-files', 'escrow-docs'])
    and o.name like v_prefix and o.created_at > now() - interval '1 day';
  return v_files < private.setting_int('upload_daily_limit', 600)
     and v_bytes < private.setting_int('upload_daily_mb', 150)::numeric * 1024 * 1024;
end
$$;
revoke execute on function private.can_upload() from public, anon;
grant execute on function private.can_upload() to authenticated, service_role;

create function private.listing_photo_in_use(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.listing_photos ph
                 where ph.path in (p_name, regexp_replace(p_name, '_k(\.[^./]+)?$', '\1')))
$$;
revoke execute on function private.listing_photo_in_use(text) from public, anon;
grant execute on function private.listing_photo_in_use(text) to authenticated, service_role;
comment on function private.listing_photo_in_use(text) is
  'Bu yol (ya da "_k" ekli küçük kopyası) bir ilanın fotoğrafı mı? Fotoğraf silinip aynı yola başkası yüklenerek onay atlatılamaz.';

create function private.document_in_use(p_bucket text, p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case p_bucket
    when 'verification-docs' then exists (select 1 from public.verification_requests r where r.user_id = auth.uid() and r.document_path = p_name)
    when 'escrow-docs' then exists (select 1 from public.disputes d where auth.uid() in (d.opener_id, d.other_id) and p_name = any (d.attachment_paths))
    else false end
$$;
revoke execute on function private.document_in_use(text, text) from public, anon;
grant execute on function private.document_in_use(text, text) to authenticated, service_role;
comment on function private.document_in_use(text, text) is
  'Bu dosya bir başvuruya ya da uyuşmazlığa eklenmiş mi? Silinip aynı yola başkası yüklenerek belge değiştirilemez.';

drop policy th_storage_insert_own on storage.objects;
create policy th_storage_insert_own on storage.objects
  for insert to authenticated
  with check (
    (bucket_id in ('listing-photos', 'avatars', 'org-media', 'verification-docs', 'chat-media',
                   'herd-docs', 'support-files', 'escrow-docs')
      and (storage.foldername(name))[1] = (select auth.uid())::text
      and (bucket_id <> 'listing-photos' or not private.listing_photo_in_use(name))
      and not private.document_in_use(bucket_id, name)
      and private.can_upload())
    or (bucket_id = 'content-media' and (select private.is_staff()))
  );
-- Yüklenen dosya yerinde değiştirilemez: onaylı ilanın fotoğrafı ya da belge sonradan başka
-- bir şeyle değişmesin (uygulama her dosyaya yeni ad verir).
drop policy th_storage_update_own on storage.objects;
create policy th_storage_update_staff on storage.objects
  for update to authenticated
  using (bucket_id = 'content-media' and (select private.is_staff()))
  with check (bucket_id = 'content-media' and (select private.is_staff()));
select private.patch_function('private.check_own_path(text, uuid)',
  'Dosya kendi klasörünüze yüklenmiş olmalıdır.', 'Dosya kendi klasörüne yüklenmiş olmalıdır.');

-- ── İlan sınırı ────────────────────────────────────────────────────────────
-- Toplu yükleme kendi sınırına bağlıdır; yüklediği taslaklar günlük ilan sınırına sayılmaz.
select private.patch_function('private.listings_before_insert()',
$old$      select count(*) into v_recent
      from public.listings l
      where l.owner_id = new.owner_id and l.created_at > now() - interval '24 hours';
      -- Kurumsal toplu yükleme (16) taslak açar ve kendi sınırını uygular.
      if v_recent >= v_limit and coalesce(current_setting('th.bulk_import', true), '') <> 'on' then$old$,
$new$      if coalesce(current_setting('th.bulk_import', true), '') <> 'on' then
        v_recent := (select count(*) from public.listings l where l.owner_id = new.owner_id and l.created_at > now() - interval '24 hours')
          - (select coalesce(sum(j.imported_count), 0) from public.import_jobs j where j.user_id = new.owner_id and j.created_at > now() - interval '24 hours');
      end if;
      if v_recent >= v_limit then$new$);

-- ── Yardım ─────────────────────────────────────────────────────────────────
-- Saatleri site sahibi yazınca destek kutusu görünür; elle değiştirilmiş değere dokunulmaz.
update private.app_settings set value = '""', description = 'Ekibin yanıt verdiği saatler (boşsa gösterilmez)'
where key = 'support_hours' and value = '"Hafta içi 09:00 – 18:00"';

-- Tohumdaki yanıt hizmet açıkmış gibi anlatıyordu. Boş projede tohum bundan sonra yüklenir;
-- oradaki metin de aynıdır.
update public.faqs set answer = 'Alıcının parasının, teslimat onaylanana kadar lisanslı bir ödeme kuruluşunda bekletilmesidir. Bu hizmet henüz açık değil; açılınca Güven Sistemi sayfasında duyurulur. O güne kadar görmeden kapora ya da ön ödeme gönderme.'
where id = '15000000-0000-4000-8000-000000000003' and answer like 'Alıcının ödemesi, teslimat onaylanana kadar%';

-- ── Eksik dizinler ─────────────────────────────────────────────────────────
create index listings_moderated_by_idx on public.listings (moderated_by) where moderated_by is not null;
create index disputes_handled_by_idx on public.disputes (handled_by) where handled_by is not null;
create index reports_handled_by_idx on public.reports (handled_by) where handled_by is not null;
create index verification_requests_reviewed_by_idx on public.verification_requests (reviewed_by) where reviewed_by is not null;
create index price_drops_listing_idx on private.price_drops (listing_id);
