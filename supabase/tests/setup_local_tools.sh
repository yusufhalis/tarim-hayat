#!/usr/bin/env bash
# ════════════════════════════════════════════════════════════════════════════
#  Yerel test araçlarını <depo>/.devtools altına indirir (Windows x64):
#    • taşınabilir PostgreSQL (EnterpriseDB "binaries" zip — kurulum yapmaz)
#    • PostgREST (tek .exe)
#
#  Docker / Supabase CLI gerektirmez. Bir kez çalıştırmak yeterlidir:
#    supabase/tests/setup_local_tools.sh
#    supabase/tests/local_pg.sh start
#    supabase/tests/run_local.sh
#
#  Sürümleri değiştirmek için PG_VERSION / POSTGREST_VERSION ortam değişkenleri.
# ════════════════════════════════════════════════════════════════════════════
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TOOLS="${TH_DEVTOOLS:-$REPO/.devtools}"
PG_VERSION="${PG_VERSION:-17.7-1}"
POSTGREST_VERSION="${POSTGREST_VERSION:-v14.18}"

mkdir -p "$TOOLS/dl"

if [ ! -x "$TOOLS/pgsql/bin/psql.exe" ]; then
  echo "▶ PostgreSQL $PG_VERSION indiriliyor (~330 MB)…"
  curl -L --fail --silent --show-error -o "$TOOLS/dl/pg.zip" \
    "https://get.enterprisedb.com/postgresql/postgresql-$PG_VERSION-windows-x64-binaries.zip"
  unzip -q -o "$TOOLS/dl/pg.zip" -d "$TOOLS" -x "pgsql/pgAdmin 4/*" "pgsql/doc/*" "pgsql/StackBuilder/*" "pgsql/include/*"
  rm -f "$TOOLS/dl/pg.zip"
fi
"$TOOLS/pgsql/bin/postgres.exe" --version

if [ ! -x "$TOOLS/postgrest/postgrest.exe" ]; then
  echo "▶ PostgREST $POSTGREST_VERSION indiriliyor…"
  curl -L --fail --silent --show-error -o "$TOOLS/dl/postgrest.zip" \
    "https://github.com/PostgREST/postgrest/releases/download/$POSTGREST_VERSION/postgrest-$POSTGREST_VERSION-windows-x86-64.zip"
  mkdir -p "$TOOLS/postgrest"
  unzip -q -o "$TOOLS/dl/postgrest.zip" -d "$TOOLS/postgrest"
  rm -f "$TOOLS/dl/postgrest.zip"
fi
# PostgREST, libpq.dll dosyasını PostgreSQL bin klasöründe arar.
PATH="$TOOLS/pgsql/bin:$PATH" "$TOOLS/postgrest/postgrest.exe" --version

rmdir "$TOOLS/dl" 2>/dev/null || true
echo "✔ Araçlar hazır: $TOOLS"
