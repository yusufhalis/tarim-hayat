#!/usr/bin/env bash
# ════════════════════════════════════════════════════════════════════════════
#  Migration'ları düz bir PostgreSQL üzerinde baştan sona çalıştırıp doğrular.
#
#  Kullanım:
#    supabase/tests/run_local.sh [veritabani_adi] [seçenekler]
#
#  Seçenekler:
#    --keep                 Bitince veritabanını silme (PostgREST / Dart bütünleşme testleri için)
#    --no-seed              Tohum verileri (supabase/seed/NN_*.sql) uygulama
#    --no-tests             SQL testlerini (supabase/tests/NN_*.test.sql) çalıştırma
#    --modules="01 02 05"   Yalnızca bu numaralı modüllerin migration + tohum + testlerini çalıştır
#                           (numara = migration dosya adının son iki hanesi). Verilmezse hepsi.
#    --tests="08"           Test dosyalarını ayrıca daralt (yalnızca bu numaralar). Verilmezse
#                           --modules ile seçilen modüllerin testleri.
#    --quiet                Yalnızca hataları ve özeti yaz
#    --legacy-grants        Supabase'in eski projelerindeki gibi başla (her tablo API rollerine açık)
#
#  Ortam:
#    PG_BIN   psql'in bulunduğu klasör (varsayılan: <depo>/.devtools/pgsql/bin varsa o)
#    PGPORT   sunucu portu (varsayılan: .devtools varsa 54329, yoksa 5432)
#    Yerel sunucu yoksa: supabase/tests/setup_local_tools.sh && supabase/tests/local_pg.sh start
#
#  Ne yapar:
#    1. <veritabani_adi> veritabanını silip yeniden oluşturur (varsayılan: th_test)
#    2. Taklit katmanını kurar (tests/shim/*.sql — Supabase + PostGIS taklidi, test yardımcıları)
#    3. supabase/migrations/*.sql dosyalarını ada göre sırayla uygular
#    4. supabase/seed/NN_*.sql dosyalarını uygular (NN = bağlı olduğu migration numarası)
#    5. supabase/tests/NN_*.test.sql dosyalarını çalıştırır
#
#  Yalnızca teste özel iki metin dönüşümü yapılır (gerçek dosyalar değişmez):
#    • `create extension ... postgis` / `pg_cron` / `pg_net` satırları atlanır (taklit katmanı sağlar)
#    • `geography(Point, 4326)` → `geography` (taklit tür tip-değiştirici desteklemez)
#  Geri kalan her satır Supabase'e gidecek olanla birebir aynıdır.
# ════════════════════════════════════════════════════════════════════════════
set -euo pipefail

DB="th_test"
KEEP=0
SEED=1
TESTS=1
QUIET=0
LEGACY=0
MODULES=""
TEST_FILTER=""
for arg in "$@"; do
  case "$arg" in
    --keep) KEEP=1 ;;
    --no-seed) SEED=0 ;;
    --no-tests) TESTS=0 ;;
    --quiet) QUIET=1 ;;
    --legacy-grants) LEGACY=1 ;;
    --modules=*) MODULES="${arg#--modules=}" ;;
    --tests=*) TEST_FILTER="${arg#--tests=}" ;;
    -*) echo "Bilinmeyen seçenek: $arg" >&2; exit 2 ;;
    *) DB="$arg" ;;
  esac
done
MODULES="${MODULES//,/ }"
TEST_FILTER="${TEST_FILTER//,/ }"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
PG_BIN="${PG_BIN:-}"
if [ -z "$PG_BIN" ] && [ -x "$REPO/.devtools/pgsql/bin/psql.exe" -o -x "$REPO/.devtools/pgsql/bin/psql" ]; then
  PG_BIN="$REPO/.devtools/pgsql/bin"
  export PGPORT="${PGPORT:-54329}"
fi
export PGHOST="${PGHOST:-127.0.0.1}"
export PGPORT="${PGPORT:-5432}"
export PGUSER="${PGUSER:-postgres}"
export PGCLIENTENCODING=UTF8

bin() { if [ -n "$PG_BIN" ]; then echo "$PG_BIN/$1"; else echo "$1"; fi; }
PSQL="$(bin psql)"

say() { if [ "$QUIET" = 0 ]; then echo "$@"; fi; }

# "20260101000007_engagement.sql" → "07" ; "07_engagement.test.sql" → "07"
module_of() {
  local base
  base="$(basename "$1")"
  if [[ "$base" =~ ^[0-9]{12}([0-9]{2})_ ]]; then echo "${BASH_REMATCH[1]}"
  elif [[ "$base" =~ ^([0-9]{2})_ ]]; then echo "${BASH_REMATCH[1]}"
  else echo ""; fi
}

selected() {
  local list="$1" mod="$2" m
  [ -z "$list" ] && return 0
  for m in $list; do
    if [ "$m" = "$mod" ]; then return 0; fi
  done
  return 1
}

transform() {
  sed -E \
    -e 's/^[[:space:]]*create[[:space:]]+extension[[:space:]]+(if[[:space:]]+not[[:space:]]+exists[[:space:]]+)?"?(postgis|pg_cron|pg_net)"?[^;]*;/-- [yerel test] taklit katmanı sağlıyor: \2/I' \
    -e 's/geography[[:space:]]*\([[:space:]]*point[[:space:]]*,[[:space:]]*4326[[:space:]]*\)/geography/Ig' \
    "$1"
}

apply() {
  local file="$1" label="$2"
  local out
  if out="$(transform "$file" | "$PSQL" -X -q -v ON_ERROR_STOP=1 -v legacy_grants="$LEGACY" -d "$DB" -f - 2>&1)"; then
    if [ "$QUIET" = 0 ]; then printf '  %-58s%s\n' "$label" "ok"; fi
    # NOTICE dışındaki uyarıları göster (yerel sunucuya özgü wal_level uyarısı hariç)
    echo "$out" | grep -E '^(psql:.*)?(WARNING|UYARI)' | grep -v 'wal_level' || true
  else
    printf '  %-58s%s\n' "$label" "HATA"
    echo "$out" | sed 's/^/      /' | tail -30
    exit 1
  fi
}

say "▶ Veritabanı: $DB  (sunucu $PGHOST:$PGPORT)"
"$PSQL" -X -q -d postgres -c "drop database if exists \"$DB\" with (force);" >/dev/null 2>&1
"$PSQL" -X -q -d postgres -c "create database \"$DB\" encoding 'UTF8' template template0;" >/dev/null

say "▶ Taklit katmanı"
shopt -s nullglob
for f in "$HERE"/shim/*.sql; do
  apply "$f" "shim/$(basename "$f")"
done

say "▶ Migration'lar"
for f in "$ROOT"/migrations/*.sql; do
  if selected "$MODULES" "$(module_of "$f")"; then
    apply "$f" "migrations/$(basename "$f")"
  fi
done

if [ "$SEED" = 1 ]; then
  say "▶ Tohum veriler"
  for f in "$ROOT"/seed/*.sql; do
    if selected "$MODULES" "$(module_of "$f")"; then
      apply "$f" "seed/$(basename "$f")"
    fi
  done
fi

if [ "$TESTS" = 1 ]; then
  say "▶ Testler"
  files=()
  for f in "$HERE"/*.test.sql; do
    mod="$(module_of "$f")"
    if selected "$MODULES" "$mod" && selected "$TEST_FILTER" "$mod"; then files+=("$f"); fi
  done
  # Dosyalar birbirini beklemesin: her işçi veritabanının kendi kopyasında çalışır.
  workers=$((${#files[@]} < 4 ? ${#files[@]} : 4))
  out_dir="$(mktemp -d)"
  pids=()
  for ((w = 0; w < workers; w++)); do
    "$PSQL" -X -q -d postgres -c "drop database if exists \"${DB}_$w\" with (force);" >/dev/null 2>&1
    "$PSQL" -X -q -d postgres -c "create database \"${DB}_$w\" template \"$DB\";" >/dev/null
    (
      DB="${DB}_$w"
      for ((i = w; i < ${#files[@]}; i += workers)); do apply "${files[i]}" "tests/$(basename "${files[i]}")"; done
    ) >"$out_dir/$w" 2>&1 &
    pids+=($!)
  done
  failed=0
  for ((w = 0; w < workers; w++)); do
    wait "${pids[w]}" || failed=1
    cat "$out_dir/$w"
    "$PSQL" -X -q -d postgres -c "drop database if exists \"${DB}_$w\" with (force);" >/dev/null 2>&1
  done
  rm -rf "$out_dir"
  if [ "$failed" = 1 ]; then exit 1; fi
fi

say "▶ Özet"
"$PSQL" -X -At -d "$DB" <<'SQL'
select '  tablo: ' || count(*) from pg_tables where schemaname = 'public';
select '  RLS açık tablo: ' || count(*) from pg_tables where schemaname = 'public' and rowsecurity;
select '  RLS KAPALI tablo: ' || coalesce(string_agg(tablename, ', '), '(yok)')
  from pg_tables t where schemaname = 'public' and not rowsecurity
   and not exists (select 1 from pg_inherits i join pg_class c on c.oid = i.inhrelid
                    where c.relname = t.tablename);
select '  politika: ' || count(*) from pg_policies where schemaname in ('public', 'storage', 'realtime');
select '  dizin: ' || count(*) from pg_indexes where schemaname = 'public';
select '  işlev: ' || count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private');
SQL

if [ "$KEEP" = 0 ]; then
  "$PSQL" -X -q -d postgres -c "drop database if exists \"$DB\" with (force);" >/dev/null
  echo "✔ Tamamlandı (veritabanı silindi; saklamak için --keep)"
else
  echo "✔ Tamamlandı (veritabanı saklandı: $DB)"
fi
