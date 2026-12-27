#!/usr/bin/env bash
# ════════════════════════════════════════════════════════════════════════════
#  Supabase projesinin veritabanında psql çalıştırır.
#
#    bash supabase/uzak.sh -c "select version()"
#    bash supabase/uzak.sh -f dosya.sql
#
#  Bilgiler depo kökündeki .env.supabase dosyasından okunur (git'e girmez).
#  Şifre yalnızca PGPASSWORD ile verilir; ekrana ya da komut satırına yazılmaz.
# ════════════════════════════════════════════════════════════════════════════
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
env_file="$root/.env.supabase"
[[ -f "$env_file" ]] || { echo "Bulunamadı: .env.supabase" >&2; exit 1; }

# Satır sonu, baştaki/sondaki boşluk ve olası tırnaklar atılır.
deger() { sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$env_file" | tail -n1 | sed -e 's/[[:space:]]*$//' -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'\$/\1/"; }

adres="$(deger PROJE_ADRESI)"
ref="$(sed -nE 's#.*/project/([a-z]{20}).*#\1#p; s#^https?://([a-z]{20})\.supabase\.(co|com).*#\1#p' <<<"$adres" | head -n1)"
[[ -n "$ref" ]] || { echo "PROJE_ADRESI içinde proje kimliği bulunamadı." >&2; exit 1; }
# API adresi ve herkese açık anahtar (uygulama ayarı ve canlı kontrol için)
if [[ "${1:-}" == "--api" ]]; then echo "https://$ref.supabase.co $(deger PUBLISHABLE_KEY)"; exit 0; fi
export PGPASSWORD="$(deger VERITABANI_SIFRESI)"
[[ -n "$PGPASSWORD" ]] || { echo "VERITABANI_SIFRESI boş." >&2; exit 1; }

export PATH="$root/.devtools/pgsql/bin:$PATH"
export PGUSER="postgres.$ref" PGDATABASE=postgres PGPORT=5432 PGSSLMODE=require PGCONNECT_TIMEOUT=12
export PGCLIENTENCODING=UTF8 PGAPPNAME=tarimhayat-kurulum

# Oturum havuzunun sunucusu projeye göre aws-0 ya da aws-1 olur; ilk çalışan kullanılır.
if [[ -z "${PGHOST:-}" ]]; then
  bolge="${SUPABASE_BOLGE:-eu-central-1}"
  for n in 0 1; do
    if hata="$(PGHOST="aws-$n-$bolge.pooler.supabase.com" psql -XAtqc 'select 1' 2>&1 >/dev/null)"; then
      export PGHOST="aws-$n-$bolge.pooler.supabase.com"
      break
    fi
    son_hata="$hata"
  done
  [[ -n "${PGHOST:-}" ]] || { echo "Veritabanına bağlanılamadı: ${son_hata//$ref/<proje>}" >&2; exit 2; }
fi

# Art arda çok çağrı yapan betikler sunucuyu bir kez öğrenip PGHOST ile verir.
if [[ "${1:-}" == "--sunucu" ]]; then echo "$PGHOST"; exit 0; fi

exec psql -X -v ON_ERROR_STOP=1 "$@"
