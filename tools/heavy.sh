#!/usr/bin/env bash
# ════════════════════════════════════════════════════════════════════════════
#  Ağır komutları (dart analyze / dart test / dart pub get / flutter …) makine
#  genelinde sıraya sokar. Birçok ajan aynı anda çalışırken belleğin (16 GB)
#  tükenmemesi için aynı anda en fazla TH_HEAVY_SLOTS (varsayılan 2) komut koşar;
#  diğerleri sıra bekler.
#
#  Kullanım:
#    bash tools/heavy.sh dart analyze packages/core_data
#    bash tools/heavy.sh dart test --concurrency=1 test/integration/herd_it_test.dart
#    (cd packages/core_data && bash ../../tools/heavy.sh dart test --concurrency=1)
#
#  Komut, çağrıldığı klasörde çalışır; çıkış kodu aynen döner.
#  Kilitler <depo>/.devtools/locks altında klasör olarak tutulur. Sahibi ölen
#  kilit, kalp atışı durduğu için birkaç dakika içinde kendiliğinden düşer.
# ════════════════════════════════════════════════════════════════════════════
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
LOCKS="${TH_LOCK_DIR:-$REPO/.devtools/locks}"
SLOTS="${TH_HEAVY_SLOTS:-2}"
STALE_MIN=3

if [ $# -eq 0 ]; then
  echo "Kullanım: $0 <komut> [argümanlar…]" >&2
  exit 2
fi
mkdir -p "$LOCKS"

slot=""
waited=0
while [ -z "$slot" ]; do
  for i in $(seq 1 "$SLOTS"); do
    d="$LOCKS/slot$i"
    if mkdir "$d" 2>/dev/null; then
      slot="$d"
      break
    fi
    # Kalp atışı durmuş (sahibi ölmüş) kilidi düşür.
    if [ -n "$(find "$d" -maxdepth 0 -mmin +"$STALE_MIN" 2>/dev/null)" ]; then
      rm -rf "$d" 2>/dev/null || true
    fi
  done
  if [ -z "$slot" ]; then
    if [ "$waited" = 0 ]; then echo "[heavy] sıra bekleniyor…" >&2; waited=1; fi
    sleep 2
  fi
done

echo "$$ $*" > "$slot/owner" 2>/dev/null || true
( while kill -0 $$ 2>/dev/null; do touch "$slot" 2>/dev/null || exit 0; sleep 20; done ) >/dev/null 2>&1 &
hb=$!
cleanup() {
  kill "$hb" 2>/dev/null || true
  rm -rf "$slot" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

"$@"
exit $?
