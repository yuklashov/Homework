#!/usr/bin/env bash
# Задание 1: правило InstanceDown, подключение к Prometheus и проверка статуса Pending.
# Требует стенд из части 1 (prometheus + node-exporter как systemd-сервисы).
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")/../src" && pwd)"

cp /etc/prometheus/prometheus.yml "/etc/prometheus/prometheus.yml.bak.$(date +%s)"
install -m 0644 -o prometheus -g prometheus "${SRC_DIR}/netology-test.yml" /etc/prometheus/netology-test.yml
install -m 0644 -o prometheus -g prometheus "${SRC_DIR}/prometheus-task1-2.yml" /etc/prometheus/prometheus.yml
promtool check rules /etc/prometheus/netology-test.yml
promtool check config /etc/prometheus/prometheus.yml
systemctl restart prometheus

# Гасим node exporter: up{instance="localhost:9100"} = 0, через 15–30 с правило Pending,
# через for: 1m — Firing. Снимок Alerts для задания 1 делать в первую минуту.
systemctl stop node-exporter
sleep 30
curl -s localhost:9090/api/v1/alerts | python3 -c '
import json, sys
for a in json.load(sys.stdin)["data"]["alerts"]:
    print(a["labels"]["alertname"], a["labels"]["instance"], a["state"])'
