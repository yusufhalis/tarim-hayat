#!/usr/bin/env bash
# ════════════════════════════════════════════════════════════════════════════
#  Gerçek Supabase projesinde uçtan uca kontrol.
#
#    bash supabase/canli_kontrol.sh
#
#  İki geçici üye açar; giriş, fotoğraf, ilan, arama, anlık mesaj, teklif ve hesap
#  silmeyi gerçek istemciyle dener (packages/core_data/test/live). Sonunda yalnızca
#  kendi açtığı üyeleri ve onlara ait kayıtları siler.
# ════════════════════════════════════════════════════════════════════════════
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
uzak() { bash "$root/uzak.sh" "$@"; }
PGHOST="$(uzak --sunucu)"; export PGHOST
read -r url key < <(uzak --api)

iz="$(head -c 6 /dev/urandom | od -An -tx1 | tr -d ' \n')"
sifre="Kontrol-$(head -c 18 /dev/urandom | od -An -tx1 | tr -d ' \n')"
bir="kontrol-$iz-1@tarimhayat.invalid"
iki="kontrol-$iz-2@tarimhayat.invalid"

# Türkçe harfli SQL standart girdiden verilir: Windows komut satırı UTF-8'i bozar.
temizle() {
  uzak -q -At -f - <<SQL
delete from auth.users where raw_app_meta_data ->> 'kontrol' = '$iz';
select 'Geride kalan: ' || (select count(*) from auth.users where raw_app_meta_data ? 'kontrol') || ' geçici üye, '
  || (select count(*) from public.listings where title = 'Canlı kontrol düvesi') || ' ilan; projedeki toplam dosya: '
  || (select count(*) from storage.objects);
SQL
}
trap temizle EXIT

uzak -q -f - <<SQL
with yeni as (
  -- Satıcının telefonu doğrulanmış sayılır: doğrulamasız yeni üyenin ilanı onay bekler.
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, confirmation_token, recovery_token,
                          email_change_token_new, email_change, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, phone, phone_confirmed_at)
  select '00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated', 'authenticated', x.eposta,
         extensions.crypt('$sifre', extensions.gen_salt('bf')), now(), '', '', '', '',
         jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email'), 'kontrol', '$iz'),
         jsonb_build_object('full_name', x.ad, 'role', 'producer', 'province_id', 25, 'kvkk_consent', true), now(), now(),
         x.telefon, case when x.telefon is not null then now() end
  from (values ('$bir', 'Deneme Satıcı', '90500' || (1000000 + floor(random() * 8999999))::int), ('$iki', 'Deneme Alıcı', null)) x(eposta, ad, telefon)
  returning id, email)
insert into auth.identities (provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
select id::text, id, jsonb_build_object('sub', id::text, 'email', email, 'email_verified', true), 'email', now(), now(), now() from yeni;
SQL

cd "$root/../packages/core_data"
TH_LIVE_URL="$url" TH_LIVE_KEY="$key" TH_LIVE_USER1="$bir" TH_LIVE_USER2="$iki" TH_LIVE_PASSWORD="$sifre" \
  bash ../../tools/heavy.sh dart test --no-color --reporter=expanded test/live
