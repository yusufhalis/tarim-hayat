#!/usr/bin/env bash
# ════════════════════════════════════════════════════════════════════════════
#  Yerel test PostgREST/PostgreSQL sunucusunu yönetir (yalnızca geliştirme / test).
#
#  Kullanım:  supabase/tests/local_pg.sh start | stop | status
#
#  Araçlar <depo>/.devtools altında durur (git'e girmez):
#    .devtools/pgsql      taşınabilir PostgreSQL (setup_local_tools.sh indirir)
#    .devtools/postgrest  PostgREST (Dart bütünleşme testleri için)
#    .devtools/pgdata     veri klasörü (ilk start'ta oluşturulur)
#
#  Sunucu 127.0.0.1:54329 üzerinde, parolasız (trust) ve DAYANIKLILIK KAPALI
#  (fsync=off) çalışır: yalnızca test içindir, gerçek veri KONMAZ.
# ════════════════════════════════════════════════════════════════════════════
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TOOLS="${TH_DEVTOOLS:-$REPO/.devtools}"
PG_BIN="${PG_BIN:-$TOOLS/pgsql/bin}"
DATA="$TOOLS/pgdata"
PORT="${PGPORT:-54329}"

if [ ! -x "$PG_BIN/pg_ctl.exe" ] && [ ! -x "$PG_BIN/pg_ctl" ]; then
  echo "PostgreSQL bulunamadı: $PG_BIN  → önce supabase/tests/setup_local_tools.sh çalıştırın." >&2
  exit 1
fi

running() { "$PG_BIN/pg_isready" -q -h 127.0.0.1 -p "$PORT" >/dev/null 2>&1; }

case "${1:-status}" in
  start)
    if running; then echo "Zaten çalışıyor (127.0.0.1:$PORT)"; exit 0; fi
    if [ ! -f "$DATA/PG_VERSION" ]; then
      "$PG_BIN/initdb" -D "$DATA" -U postgres -E UTF8 --locale=C --auth=trust >/dev/null
      echo "Veri klasörü oluşturuldu: $DATA"
    fi
    # Çıktı yönlendirmesi şart: yoksa Git Bash altında pg_ctl kabuğu bırakmaz.
    "$PG_BIN/pg_ctl" -D "$DATA" -l "$TOOLS/pg.log" -w \
      -o "-p $PORT -c listen_addresses=127.0.0.1 -c fsync=off -c synchronous_commit=off -c full_page_writes=off -c max_connections=300" \
      start >/dev/null 2>&1 </dev/null || true
    if running; then echo "Başladı (127.0.0.1:$PORT)"; else echo "Başlatılamadı; günlük: $TOOLS/pg.log" >&2; exit 1; fi
    ;;
  stop)
    "$PG_BIN/pg_ctl" -D "$DATA" -m fast -w stop >/dev/null 2>&1 || true
    echo "Durduruldu"
    ;;
  status)
    if running; then echo "Çalışıyor (127.0.0.1:$PORT)"; else echo "Çalışmıyor"; exit 3; fi
    ;;
  *)
    echo "Kullanım: $0 start | stop | status" >&2
    exit 2
    ;;
esac
