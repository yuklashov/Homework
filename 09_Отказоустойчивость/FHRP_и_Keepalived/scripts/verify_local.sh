#!/usr/bin/env bash
# Локальная проверка check_web.sh на Mac/Linux без VM и без Keepalived:
# поднимает python3 http.server во временном каталоге и проверяет три случая.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
CHECK="$HERE/../src/keepalived/check_web.sh"
PY="$(command -v python3)"
TMP="$(mktemp -d)"
PORT=18080
OUT="${1:-/dev/stdout}"

cleanup() { if [ -n "${SRV:-}" ]; then kill "$SRV" 2>/dev/null; fi; rm -rf "$TMP"; return 0; }
trap cleanup EXIT

echo "<h1>node test</h1>" > "$TMP/index.html"
"$PY" -m http.server "$PORT" --bind 127.0.0.1 --directory "$TMP" >/dev/null 2>&1 &
SRV=$!
for _ in $(seq 1 30); do
  bash -c "exec 3<>/dev/tcp/127.0.0.1/$PORT" 2>/dev/null && break
  sleep 0.2
done

run() { # имя, ожидаемый код
  CHECK_PORT=$PORT WEB_ROOT="$TMP" bash "$CHECK" 2>/tmp/check_web.err.$$
  local rc=$? msg; msg="$(cat /tmp/check_web.err.$$)"; rm -f /tmp/check_web.err.$$
  local res=FAIL; [ "$rc" = "$2" ] && res=OK
  printf '%-40s ожидался %s, получен %s  %s  %s\n' "$1" "$2" "$rc" "$res" "$msg"
  [ "$res" = OK ]
}

{
  echo "Проверка check_web.sh — $(date '+%Y-%m-%d %H:%M %Z'), $(uname -s) $(uname -m), bash ${BASH_VERSION}"
  ok=0; total=0
  total=$((total+1)); run "1. порт открыт, index.html есть" 0 && ok=$((ok+1))
  mv "$TMP/index.html" "$TMP/index.html.bak"
  total=$((total+1)); run "2. порт открыт, index.html удалён" 2 && ok=$((ok+1))
  mv "$TMP/index.html.bak" "$TMP/index.html"
  kill "$SRV"; wait "$SRV" 2>/dev/null || true; SRV=""
  total=$((total+1)); run "3. веб-сервер остановлен" 1 && ok=$((ok+1))
  echo "Итог: $ok из $total"
} | tee "$OUT"
