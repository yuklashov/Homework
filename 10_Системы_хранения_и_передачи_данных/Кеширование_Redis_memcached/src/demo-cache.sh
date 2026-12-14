#!/usr/bin/env bash
# Воспроизводимый скрипт установки и проверки Memcached и Redis (Ubuntu/Debian)
set -euo pipefail

echo "=== Задание 2: Установка и запуск Memcached ==="
sudo apt-get update
sudo apt-get install -y memcached libmemcached-tools netcat-openbsd redis-server
sudo systemctl enable --now memcached
sudo systemctl status memcached --no-pager

echo "=== Задание 3: Запись ключей с TTL=5 в Memcached и проверка удаления ==="
printf "set key1 0 5 6\r\nvalue1\r\nset key2 0 5 6\r\nvalue2\r\nset key3 0 5 6\r\nvalue3\r\n" | nc -q 1 127.0.0.1 11211
echo "--- Сразу после записи ---"
printf "get key1 key2 key3\r\n" | nc -q 1 127.0.0.1 11211
echo "--- Ожидание 6 секунд (TTL=5) ---"
sleep 6
printf "get key1 key2 key3\r\n" | nc -q 1 127.0.0.1 11211

echo "=== Задание 4: Запись и чтение всех ключей в Redis ==="
sudo systemctl enable --now redis-server
redis-cli SET user:1 "Alexandr"
redis-cli SET course "SYS-62"
redis-cli SET module "SYSDB-62"
redis-cli KEYS '*'
redis-cli MGET user:1 course module

echo "=== Задание 5*: Работа с числами (key5: 5 -> 10) ==="
redis-cli SET key5 5
redis-cli OBJECT ENCODING key5
redis-cli INCRBY key5 5
redis-cli GET key5
