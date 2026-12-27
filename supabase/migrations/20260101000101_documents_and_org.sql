-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 101 — Belge silme, kurum devri ve dil birliği
--
--  • Üye, yüklediği doğrulama belgesini silebilir (KVKK: işi biten belge
--    saklanmaz). Süren bir uyuşmazlığa eklenen belge, kayıt kapanana kadar silinmez.
--  • Kurum sahibi kurumu bir ekip üyesine devredebilir ya da kapatabilir.
--    Ekipten ayrılanın ilanları kendisinde kalır, kurumun yönetiminden çıkar.
--  • Sunucu iletileri de arayüz gibi "sen" diliyle konuşur.
-- ════════════════════════════════════════════════════════════════════════════

-- ── Belgeler ───────────────────────────────────────────────────────────────
create or replace function private.can_delete_dispute_file(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select not exists (select 1 from public.disputes d
                     where p_name = any (d.attachment_paths) and d.status in ('open', 'in_review'))
$$;
revoke execute on function private.can_delete_dispute_file(text) from public, anon;
grant execute on function private.can_delete_dispute_file(text) to authenticated, service_role;

drop policy th_storage_delete_own on storage.objects;
create policy th_storage_delete_own on storage.objects
  for delete to authenticated
  using (
    ((storage.foldername(name))[1] = (select auth.uid())::text
      and bucket_id <> 'content-media'
      and (bucket_id <> 'escrow-docs' or private.can_delete_dispute_file(name)))
    or (bucket_id = 'content-media' and (select private.is_staff()))
  );

create or replace function public.my_verifications()
returns jsonb
language sql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'type', t.type,
      'status', case
        when t.type = 'phone' then case when p.phone_verified then 'approved' else 'none' end
        else coalesce(r.status::text, 'none') end,
      'reject_reason', r.reject_reason,
      -- incelemesi biten belge; üye isterse siler
      'document_path', case when r.status <> 'pending' then r.document_path end,
      'updated_at', r.updated_at) order by t.ord), '[]'::jsonb)
  from unnest(enum_range(null::public.verification_type)) with ordinality as t(type, ord)
  join public.profiles p on p.id = (select auth.uid())
  left join lateral (
    select v.status, v.reject_reason, v.document_path, v.updated_at
    from public.verification_requests v
    where v.user_id = p.id and v.type = t.type
    order by (v.status = 'approved') desc, v.created_at desc
    limit 1
  ) r on true
$$;
comment on function public.my_verifications() is
  'Her doğrulama türünün durumu: [{type, status (none / pending / approved / rejected), reject_reason, document_path (incelemesi bitmişse), updated_at}].';

-- Dosyayı istemci siler (depolama API''si), ardından kaydın dosyayla bağı kalkar.
create or replace function public.forget_verification_document(p_type public.verification_type)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  update public.verification_requests set document_path = null
  where user_id = private.require_user() and type = p_type and status <> 'pending';
end
$$;
comment on function public.forget_verification_document(public.verification_type) is
  'Üyenin incelemesi biten belgesinin yolunu kayıttan siler; rozeti değişmez. Dosyanın kendisini istemci siler.';

-- ── Kurum: ayrılma, devir ve kapatma ───────────────────────────────────────
-- İlan, sahibi olan kişinindir: mesajlar da ona gider. Kurumdan ayrılınca kurumun
-- yöneticileri o ilanı artık düzenleyemez.
create or replace function private.leave_organization(p_organization_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  delete from public.organization_members where organization_id = p_organization_id and user_id = p_user_id;
  update public.profiles set organization_id = null where id = p_user_id and organization_id = p_organization_id;
  update public.listings set organization_id = null where owner_id = p_user_id and organization_id = p_organization_id;
end
$$;
revoke execute on function private.leave_organization(uuid, uuid) from public, anon, authenticated;
grant execute on function private.leave_organization(uuid, uuid) to service_role;

create or replace function public.remove_member(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_uid uuid := private.require_active_user();
  o public.organizations := private.require_org(p_user_id <> v_uid);
begin
  if p_user_id = o.owner_id then
    perform private.raise_error('invalid_role', 'Kurum sahibi ekipten çıkarılamaz. Önce kurumu devret ya da kapat.');
  end if;
  if not exists (select 1 from public.organization_members m where m.organization_id = o.id and m.user_id = p_user_id) then
    perform private.raise_error('not_found', 'Ekip üyesi bulunamadı.', 'PT404');
  end if;
  perform private.leave_organization(o.id, p_user_id);
end
$$;

create or replace function private.require_org_owner()
returns public.organizations
language plpgsql
stable
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.organizations := private.require_org(true);
begin
  if o.owner_id <> private.require_user() then
    perform private.raise_error('forbidden', 'Bunu yalnızca kurumun sahibi yapabilir.', '42501');
  end if;
  return o;
end
$$;
revoke execute on function private.require_org_owner() from public, anon, authenticated;
grant execute on function private.require_org_owner() to service_role;

create or replace function public.transfer_organization(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.organizations := private.require_org_owner();
begin
  if p_user_id = o.owner_id then
    perform private.raise_error('invalid_role', 'Kurumun sahibi zaten sensin.');
  end if;
  if not exists (
    select 1 from public.organization_members m join public.profiles p on p.id = m.user_id
    where m.organization_id = o.id and m.user_id = p_user_id and p.deleted_at is null and not p.is_suspended
  ) then
    perform private.raise_error('not_found', 'Ekip üyesi bulunamadı.', 'PT404');
  end if;
  update public.organizations set owner_id = p_user_id where id = o.id;
  update public.organization_members
  set role = case when user_id = p_user_id then 'owner' else 'admin' end::public.org_member_role
  where organization_id = o.id and user_id in (p_user_id, o.owner_id);
  perform private.notify(p_user_id, 'system', 'org.transferred', o.name || ' artık senin',
    'Kurum hesabı sana devredildi. Ekibi ve bilgileri artık sen yönetirsin.', '{"route": "/kurumsal"}', o.owner_id);
  return public.my_organization();
end
$$;

create or replace function public.close_organization()
returns void
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  o public.organizations := private.require_org_owner();
begin
  perform private.notify(m.user_id, 'system', 'org.closed', o.name || ' kapatıldı',
    'İlanların hesabında duruyor; istersen kendi kurumunu açabilirsin.', '{"route": "/kurumsal"}', o.owner_id)
  from public.organization_members m where m.organization_id = o.id and m.user_id <> o.owner_id;
  update public.organization_invites set status = 'cancelled' where organization_id = o.id and status = 'pending';
  update public.listings set organization_id = null where organization_id = o.id;
  update public.profiles set organization_id = null where organization_id = o.id;
  delete from public.organization_members where organization_id = o.id;
  update public.organizations set logo_path = null, description = null, verified = false, deleted_at = now() where id = o.id;
end
$$;

comment on function public.remove_member(uuid) is 'Üyeyi çıkarır; kendi kimliğiyle çağrılırsa kurumdan ayrılır. İlanları kendisinde kalır. Hatalar: invalid_role (sahip), not_found.';
comment on function public.transfer_organization(uuid) is 'SAHİP: kurumu bir ekip üyesine devreder; eski sahip yönetici olarak kalır. Hatalar: forbidden, not_found, invalid_role.';
comment on function public.close_organization() is 'SAHİP: kurumu kapatır; üyeler ayrılır, ilanlar sahiplerinde kalır.';

select private.expose_rpc(array[
  'public.my_verifications()', 'public.forget_verification_document(public.verification_type)',
  'public.remove_member(uuid)', 'public.transfer_organization(uuid)', 'public.close_organization()'
]);

-- ── Dil ────────────────────────────────────────────────────────────────────
update private.app_settings set description = 'Emanet ödeme açık mı? Lisanslı bir ödeme kuruluşu bağlanmadan açma.' where key = 'escrow_enabled';

-- Uygulanmış dosyalar değiştirilemediği için iletiler, işlevlerin içinde yerinde düzeltilir.
do $$
declare
  v_pairs constant text[] := array[
    'Bu işlem için giriş yapmalısınız.', 'Bu işlem için giriş yapmalısın.',
    'Geçerli bir il seçmelisiniz.', 'Geçerli bir il seçmelisin.',
    'Belge yüklemelisiniz.', 'Belge yüklemelisin.',
    'Bu belge için başvurunuz zaten inceleniyor.', 'Bu belge için başvurun zaten inceleniyor.',
    'Onaylamak için "Hesabımı sil" yazmalısınız.', 'Onaylamak için "Hesabımı sil" yazmalısın.',
    'Kurumunuzda başka üyeler var. Önce üyeleri çıkarmalı veya kurumu devretmelisiniz.', 'Kurumunda başka üyeler var. Önce kurumu bir üyeye devret ya da kapat.',
    'Yalnızca kendi adınıza ilan verebilirsiniz.', 'Yalnızca kendi adına ilan verebilirsin.',
    'Hesabınız askıya alındığı için ilan veremezsiniz.', 'Hesabın askıya alındığı için ilan veremezsin.',
    'Günlük ilan sınırına ulaştınız (', 'Günlük ilan sınırına ulaştın (',
    'bu ilanı düzenleme yetkiniz yok.', 'bu ilanı düzenleme yetkin yok.',
    'bu ilan üzerinde yetkiniz yok.', 'bu ilan üzerinde yetkin yok.',
    'Bu hesap kapatılmış. Yeniden giriş yapmalısınız.', 'Bu hesap kapatılmış. Yeniden giriş yapmalısın.',
    'Hesabınız askıya alındığı için bu işlemi yapamazsınız. Yardım sayfasından bize ulaşabilirsiniz.', 'Hesabın askıya alındığı için bu işlemi yapamazsın. Yardım sayfasından bize ulaşabilirsin.',
    'Kısa sürede çok fazla işlem yaptınız. Lütfen biraz sonra tekrar deneyin.', 'Kısa sürede çok fazla işlem yaptın. Biraz sonra yeniden dene.',
    'Bu içerik türü buradan kaldırılamaz; ilgili ekrandan işlem yapın.', 'Bu içerik türü buradan kaldırılamaz; ilgili ekrandan işlem yap.',
    'İleri tarihli iş için takvime görev ekleyin.', 'İleri tarihli iş için takvime görev ekle.'
  ];
  r record;
  v_new text;
  v_done integer := 0;
begin
  for r in
    select p.oid, p.prosrc from pg_catalog.pg_proc p join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private') and p.prokind = 'f'
  loop
    v_new := null;
    for i in 1 .. cardinality(v_pairs) / 2 loop
      if position(v_pairs[2 * i - 1] in r.prosrc) > 0 then
        v_new := replace(coalesce(v_new, pg_catalog.pg_get_functiondef(r.oid)), v_pairs[2 * i - 1], v_pairs[2 * i]);
        v_done := v_done + 1;
      end if;
    end loop;
    if v_new is not null then
      execute v_new; -- "create or replace": sahibi ve yetkileri değişmez
    end if;
  end loop;
  raise notice '% ileti "sen" diline çevrildi', v_done;
end
$$;
