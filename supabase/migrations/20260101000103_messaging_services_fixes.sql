-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 103 — Mesaj, teklif ve hizmet düzeltmeleri
--
--  • Acil çağrı (telefon + tam konum) yalnızca diploması onaylı hekime gider; çağrının
--    her durum değişikliği iki tarafa ulaşır.
--  • Engel ve satılmış ilan, teklif yanıtında da denetlenir.
--  • Zil, sohbet açılmadan görülen bildirimin ardından gelen yeni mesajda yeniden yanar.
--  • Silinen mesajın metni sohbet listesinde ve bildirimde kalmaz.
--  • Toplu sipariş tutarı kuruşu kuruşuna; günü geçen talep beklemede kalmaz.
-- ════════════════════════════════════════════════════════════════════════════

-- ── Acil hekim çağrısı ─────────────────────────────────────────────────────
select private.patch_function('private.emergency_vets(double precision, double precision, boolean, integer, uuid)',
$old$and l.owner_id is distinct from p_exclude$old$,
$new$and l.owner_id is distinct from p_exclude
      and (not p_in_range or exists (select 1 from public.profiles p where p.id = l.owner_id and p.vet_verified))$new$);

-- Çağrı açıkken engellenen, askıya alınan ya da onayı geri alınan hekim telefonu ve konumu göremez.
create function private.can_take_emergency(p_vet uuid, p_requester uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.profiles p where p.id = p_vet and p.vet_verified and not p.is_suspended and p.deleted_at is null)
     and not private.is_blocked_between(p_vet, p_requester)
$$;
revoke execute on function private.can_take_emergency(uuid, uuid) from public, anon, authenticated;
select private.patch_function('public.my_emergencies()',
$old$(e.status = 'open' or (e.status = 'accepted'$old$,
$new$((e.status = 'open' and private.can_take_emergency(k.vet_id, e.requester_id)) or (e.status = 'accepted'$new$);
select private.patch_function('public.accept_emergency(uuid)',
$old$  if e.status = 'accepted' and e.vet_id = v_uid then$old$,
$new$  if e.vet_id is distinct from v_uid and not private.can_take_emergency(v_uid, e.requester_id) then
    perform private.raise_error('not_found', 'Acil çağrı bulunamadı.', 'PT404');
  end if;
  if e.status = 'accepted' and e.vet_id = v_uid then$new$);

-- "Randevu" bildirimlerini kapatan hekim ve üye de acil haberi alır.
select private.patch_function('public.call_emergency_vet(jsonb)',
$old$private.notify(c.vet_id, 'appointments', 'emergency.new',$old$, $new$private.notify(c.vet_id, 'system', 'emergency.new',$new$);
select private.patch_function('public.accept_emergency(uuid)',
$old$private.notify(e.requester_id, 'appointments', 'emergency.accepted',$old$, $new$private.notify(e.requester_id, 'system', 'emergency.accepted',$new$);

-- Hekim vazgeçerse ya da kimse üstlenmezse çağıran bildirim alır; açık ekranlar kendini yeniler.
create function private.vet_emergencies_after_update()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  perform private.broadcast_to_user(x.u, 'emergency.updated', jsonb_build_object('emergency_id', new.id, 'status', new.status))
  from (select new.requester_id as u union select k.vet_id from public.vet_emergency_calls k where k.emergency_id = new.id) x;
  if new.status = 'expired' then
    perform private.notify(new.requester_id, 'system', 'emergency.expired', 'Acil çağrını üstlenen olmadı',
      'Hâlâ hekime ihtiyacın varsa yeniden çağrı aç ya da en yakın kliniği ara.',
      '{"route": "/veteriner-hizmetleri"}', null, 'emergency.expired:' || new.id);
  elsif new.status = 'closed' and auth.uid() = new.vet_id then
    perform private.notify(new.requester_id, 'system', 'emergency.closed',
      (select p.display_name from public.profiles p where p.id = new.vet_id) || ' acil çağrını kapattı',
      'Hâlâ hekime ihtiyacın varsa yeniden çağrı açabilirsin.',
      '{"route": "/veteriner-hizmetleri"}', new.vet_id, 'emergency.closed:' || new.id);
  elsif new.status in ('closed', 'cancelled') and new.vet_id is not null and auth.uid() = new.requester_id then
    perform private.notify(new.vet_id, 'system', 'emergency.closed',
      (select p.display_name from public.profiles p where p.id = new.requester_id) || ' acil çağrısını kapattı',
      'Yola çıktıysan önce sohbetten sor.',
      '{"route": "/veteriner-hizmetleri"}', new.requester_id, 'emergency.closed:' || new.id);
  end if;
  return null;
end
$$;
create trigger vet_emergencies_after_update after update of status on public.vet_emergencies
  for each row when (old.status is distinct from new.status) execute function private.vet_emergencies_after_update();

-- ── Mesajlar ───────────────────────────────────────────────────────────────
select private.patch_function('private.post_message(uuid, uuid, public.message_type, text, text, text, uuid, uuid, text, boolean)',
$old$    perform private.notify(v_other, 'messages', 'message.new',$old$,
$new$    -- Zilde görülmüş ama sohbeti açılmamış bildirimin yerini yenisi alır.
    delete from public.notifications n
    where n.user_id = v_other and n.read_at is not null
      and n.dedupe_key = format('message:%s:%s', c.id, coalesce(v_read, 0));
    perform private.notify(v_other, 'messages', 'message.new',$new$);

-- Okundu bilgisi, okuyanın öbür sekmesine ve cihazına da gider.
select private.patch_function('public.mark_conversation_read(uuid)',
$old$  perform private.broadcast_to_user(case when c.starter_id = v_uid then c.recipient_id else c.starter_id end,
    'conversation.read', jsonb_build_object('conversation_id', c.id, 'last_read_id', c.last_message_id));$old$,
$new$  perform private.broadcast_to_user(u, 'conversation.read', jsonb_build_object('conversation_id', c.id, 'last_read_id', c.last_message_id))
  from unnest(array[c.starter_id, c.recipient_id]) u;$new$);

-- Üye ya da ekip silsin, metin sohbet listesinde ve karşı tarafın zilinde de kalmaz.
create function private.messages_after_update()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
begin
  update public.conversations set last_message_preview = 'Mesaj silindi' where id = new.conversation_id and last_message_id = new.id;
  update public.notifications n set body = 'Mesaj silindi'
  from public.conversations c
  where c.id = new.conversation_id
    and n.user_id = case when c.starter_id = new.sender_id then c.recipient_id else c.starter_id end
    and n.type = 'message.new' and n.data ->> 'conversation_id' = c.id::text
    and n.body = left(regexp_replace(new.body, '\s+', ' ', 'g'), 160);
  return null;
end
$$;
create trigger messages_after_update after update of deleted_at on public.messages
  for each row when (old.deleted_at is null and new.deleted_at is not null) execute function private.messages_after_update();

-- ── Teklifler ──────────────────────────────────────────────────────────────
select private.patch_function('public.respond_offer(uuid, boolean, text)',
$old$  -- Kabulde türe özel kurallar$old$,
$new$  if private.is_blocked_between(v_uid, o.sender_id) then
    if p_accept then
      perform private.raise_error('blocked', 'Engellenmiş bir üyeyle anlaşma yapılamaz.');
    end if;
    p_note := null; -- engelli üyeye not iletilmez
  end if;
  if p_accept and o.kind = 'price' and not exists (
    select 1 from public.listings l where l.id = o.listing_id
      and (l.owner_id = v_uid or (l.deleted_at is null and l.status in ('active', 'reserved')))) then
    perform private.raise_error('listing_not_active', 'Bu ilan artık satışta değil.');
  end if;
  -- Kabulde türe özel kurallar$new$);
select private.patch_function('public.close_offer(uuid, boolean, text)',
$old$  update public.offers
  set status = case when p_completed$old$,
$new$  if private.is_blocked_between(o.sender_id, o.recipient_id) then
    p_note := null; -- engelli üyeye not iletilmez
  end if;
  update public.offers
  set status = case when p_completed$new$);

-- ── Hizmet talepleri ───────────────────────────────────────────────────────
-- Kilogram fiyatı yuvarlanmadan çarpılır.
select private.patch_function('public.request_bulk_order(jsonb)',
$old$    round(private.feed_price_per_kg(l.price, l.price_unit, f.package_weight_kg) * v_kg, 2),$old$,
$new$    nullif(round(case l.price_unit
      when 'per_kg' then l.price * v_kg
      when 'per_ton' then l.price * v_kg / 1000
      when 'per_bag' then l.price * case when v_unit = 'bag' then v_quantity else v_kg / f.package_weight_kg end
      when 'per_bale' then l.price * case when v_unit = 'bale' then v_quantity else v_kg / f.package_weight_kg end end, 2), 0),$new$);

-- Kira ve taşıma talebi en geç işin yapılacağı günün sonuna kadar yanıt bekler.
select private.patch_function('public.request_rental(jsonb)',
$old$    q - 'available' - 'min_days_ok' - 'min_days'));$old$,
$new$    q - 'available' - 'min_days_ok' - 'min_days',
    least(now() + make_interval(hours => private.setting_int('offer_lifetime_hours', 48)), (v_start + 1)::timestamp at time zone 'Europe/Istanbul')));$new$);
select private.patch_function('public.request_transport(jsonb)',
$old$(public.transport_estimate(v_from, v_to) ->> 'distance_km')::integer)));$old$,
$new$(public.transport_estimate(v_from, v_to) ->> 'distance_km')::integer),
    least(now() + make_interval(hours => private.setting_int('offer_lifetime_hours', 48)),
          (private.arg_date(p, 'start_date', 'Taşıma tarihi', true) + 1)::timestamp at time zone 'Europe/Istanbul')));$new$);

-- 14 gün boyunca boş saat yoksa dönen gün ile saatler aynı güne ait olur.
select private.patch_function('public.vet_slots(uuid, date)',
$old$exit when p_date is not null or jsonb_path_exists($old$,
$new$exit when p_date is not null or i = 13 or jsonb_path_exists($new$);

revoke execute on function private.messages_after_update(), private.vet_emergencies_after_update() from public, anon, authenticated;
