#!/usr/bin/env bash
# Задание 3*. Пишет в track_file поправку приоритета по Load average за 1 минуту.
# Keepalived читает файл при каждом изменении: priority = 150 + значение * weight(1).
# Формула: -20 за каждую единицу LA1, не ниже -100 (LA 0 -> 150, 1 -> 130, 2.5 -> 100).
# Запуск из cron каждую минуту: * * * * * root /usr/local/bin/la_priority.sh
set -eu
FILE="${TRACK_FILE:-/etc/keepalived/load_prio}"
LA1=$(cut -d' ' -f1 /proc/loadavg)
VAL=$(awk -v l="$LA1" 'BEGIN { v = -int(l * 20); if (v < -100) v = -100; print v }')
# Атомарная запись: keepalived не прочитает полупустой файл.
echo "$VAL" > "$FILE.tmp" && mv "$FILE.tmp" "$FILE"
logger -t la_priority "LA1=$LA1 -> $VAL"
