#!/usr/bin/env bash
# Проверка веб-сервера для vrrp_script Keepalived.
# Код 0 — порт отвечает и index.html есть; любой другой код — сбой,
# Keepalived переводит узел в FAULT и отдаёт виртуальный IP соседу.
#
# Параметры через окружение (значения по умолчанию — nginx в Ubuntu):
#   CHECK_HOST=127.0.0.1  CHECK_PORT=80  WEB_ROOT=/var/www/html
set -u

HOST="${CHECK_HOST:-127.0.0.1}"
PORT="${CHECK_PORT:-80}"
ROOT="${WEB_ROOT:-/var/www/html}"
INDEX="$ROOT/index.html"

# 1. Порт: TCP-подключение через /dev/tcp с ограничением 2 с.
#    На Linux есть timeout из coreutils; на macOS (локальный тест) — gtimeout или без него.
if command -v timeout >/dev/null 2>&1; then
  TO="timeout 2"
elif command -v gtimeout >/dev/null 2>&1; then
  TO="gtimeout 2"
else
  TO=""
fi

if ! $TO bash -c "exec 3<>/dev/tcp/$HOST/$PORT" 2>/dev/null; then
  echo "check_web: порт $HOST:$PORT недоступен" >&2
  exit 1
fi

# 2. Файл: index.html существует, это обычный файл и он не пустой.
if [ ! -s "$INDEX" ]; then
  echo "check_web: нет файла $INDEX" >&2
  exit 2
fi

exit 0
