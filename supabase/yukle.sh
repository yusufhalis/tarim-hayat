#!/usr/bin/env bash
# ════════════════════════════════════════════════════════════════════════════
#  Veritabanını Supabase projesine yükler.
#
#    bash supabase/yukle.sh --deneme   Yüklenmemiş dosyaları gerçek sunucuda tek işlem
#                                      içinde çalıştırır, sonunda geri alır. Projede henüz
#                                      üye yoksa SQL testlerini de aynı işlemde koşar.
#    bash supabase/yukle.sh            Yüklenmemiş migration ve tohum dosyalarını yükler.
#
#  • Yüklenenler Supabase CLI ile aynı yerde tutulur (supabase_migrations.*); betik
#    yeniden çalıştırılabilir, daha önce yüklenen dosya atlanır.
#  • Yüklenmiş bir migration dosyası sonradan DEĞİŞTİRİLMEZ; değişiklik yeni dosyayla gelir.
#    Değişmişse betik uyarır ve durur.
#  • Bağlantı bilgileri: .env.supabase (bkz. supabase/uzak.sh)
# ════════════════════════════════════════════════════════════════════════════
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
uzak() { bash "$root/uzak.sh" "$@"; }
PGHOST="$(uzak --sunucu)"; export PGHOST
yol() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else echo "$1"; fi; }
ozet() { tr -d '\r' <"$1" | sha256sum | cut -c1-64; }
gizle() { sed -E 's/postgres\.[a-z]{20}/postgres.<proje>/g'; }
# Dosyanın tamamını tek istekte çalıştırır (satır satır göndermek uzak sunucuda dakikalar sürer).
tek() { printf 'do $th_dosya$ begin execute $th_ic$\n'; cat "$1"; printf '\n$th_ic$; end $th_dosya$;\n'; }

gecici="$(mktemp -d)"
trap 'rm -rf "$gecici"' EXIT
shopt -s nullglob

# ── Neler yüklü? ─────────────────────────────────────────────────────────────
yuklu=""
tohum=""
if [[ "$(uzak -At -c "select to_regclass('supabase_migrations.seed_files') is not null")" == t ]]; then
  # Migration özeti "statements" alanının ilk öğesinde durur (dosya sonradan değiştiyse anlaşılsın).
  yuklu="$(uzak -At -F ' ' -c "select version, coalesce(statements[1], '') from supabase_migrations.schema_migrations" | tr -d '\r')"
  tohum="$(uzak -At -F ' ' -c "select path, hash from supabase_migrations.seed_files" | tr -d '\r')"
fi

yeni_migration=()
for f in "$root"/migrations/*.sql; do
  ad="$(basename "$f" .sql)"
  if satir="$(grep -E "^${ad%%_*} " <<<"$yuklu")"; then
    if [[ "${satir#* }" != "sha256:$(ozet "$f")" ]]; then
      echo "DURDU: $ad yüklendikten sonra değişmiş. Değişikliği yeni bir migration dosyasına taşı." >&2
      exit 1
    fi
  else
    yeni_migration+=("$f")
  fi
done

yeni_tohum=()
for f in "$root"/seed/*.sql; do
  grep -qxF "supabase/seed/$(basename "$f") $(ozet "$f")" <<<"$tohum" || yeni_tohum+=("$f")
done

# ── Deneme: hepsi tek işlemde, sonunda geri alınır ───────────────────────────
if [[ "${1:-}" == "--deneme" ]]; then
  uye="$(uzak -At -c "select count(*) from auth.users" | tr -d '\r')"
  betik="$gecici/deneme.sql"
  {
    echo "\\set QUIET on"
    echo "set client_min_messages = warning;"
    echo "begin;"
    echo "set local lock_timeout = '20s';"
    for f in "${yeni_migration[@]}" "${yeni_tohum[@]}"; do
      echo "\\echo '  $(basename "$f")'"
      tek "$f"
    done
    # Testler deneme üyeleri açar ve sayım yapar: gerçek üyelerin bulunduğu projede koşulmaz.
    if [[ "$uye" == 0 ]]; then
      tek "$root/tests/shim/01_test_helpers.sql"
      # Zamanlanmış işler canlıda az önce çalışmış olabilir; testler yeni kurulmuş veritabanı varsayar.
      echo "delete from private.job_state;"
      for f in "$root"/tests/*.test.sql; do
        ad="$(basename "$f")"
        # Test dosyası kendi işlemini açıp kapatır; burada kayıt noktasıyla sarılır.
        sed -E '/^(begin|rollback);/d' "$f" >"$gecici/$ad"
        echo "\\echo '  sınama: $ad'"
        echo "savepoint sinama;"
        tek "$gecici/$ad"
        echo "rollback to savepoint sinama;"
      done
    else
      echo "\\echo '  (projede $uye üye var: SQL testleri atlandı, yalnızca yeni dosyalar denendi)'"
    fi
    echo "rollback;"
    echo "\\echo '✔ Deneme başarılı; her şey geri alındı.'"
  } >"$betik"
  echo "Yüklenmemiş dosya: ${#yeni_migration[@]} migration, ${#yeni_tohum[@]} tohum"
  uzak -q -f "$(yol "$betik")" 2>&1 | gizle
  exit "${PIPESTATUS[0]}"
fi

# ── Yükleme: her dosya kendi işleminde, kaydıyla birlikte ────────────────────
uzak -q -c "
  create schema if not exists supabase_migrations;
  create table if not exists supabase_migrations.schema_migrations (version text not null primary key);
  alter table supabase_migrations.schema_migrations add column if not exists statements text[];
  alter table supabase_migrations.schema_migrations add column if not exists name text;
  create table if not exists supabase_migrations.seed_files (path text not null primary key, hash text not null);" 2>&1 | { grep -v NOTICE || true; } | gizle

for f in "${yeni_migration[@]}"; do
  ad="$(basename "$f" .sql)"
  echo "  $ad"
  tek "$f" >"$gecici/yukle.sql"
  uzak -q -1 -c "set local lock_timeout = '20s'" -c "set local client_min_messages = warning" -f "$(yol "$gecici/yukle.sql")" \
    -c "insert into supabase_migrations.schema_migrations (version, name, statements) values ('${ad%%_*}', '${ad#*_}', array['sha256:$(ozet "$f")'])" 2>&1 | gizle
  [[ "${PIPESTATUS[0]}" == 0 ]] || { echo "HATA: $ad yüklenemedi, geri alındı." >&2; exit 1; }
done

for f in "${yeni_tohum[@]}"; do
  ad="supabase/seed/$(basename "$f")"
  echo "  $ad"
  tek "$f" >"$gecici/yukle.sql"
  uzak -q -1 -c "set local client_min_messages = warning" -f "$(yol "$gecici/yukle.sql")" \
    -c "insert into supabase_migrations.seed_files values ('$ad', '$(ozet "$f")') on conflict (path) do update set hash = excluded.hash" 2>&1 | gizle
  [[ "${PIPESTATUS[0]}" == 0 ]] || { echo "HATA: $ad yüklenemedi, geri alındı." >&2; exit 1; }
done

# API, yeni işlev ve tabloları görsün.
uzak -q -c "notify pgrst, 'reload schema'" 2>&1 | gizle
echo "✔ Tamam: $((${#yeni_migration[@]} + ${#yeni_tohum[@]})) dosya yüklendi."
