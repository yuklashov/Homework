#!/usr/bin/env bash
# Задание 3: добавить Node Exporter в массив таргетов и перезапустить Prometheus.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")/../src" && pwd)"

cp /etc/prometheus/prometheus.yml "/etc/prometheus/prometheus.yml.bak.$(date +%s)"
install -m 0644 -o prometheus -g prometheus "${SRC_DIR}/prometheus.yml" /etc/prometheus/prometheus.yml
promtool check config /etc/prometheus/prometheus.yml

systemctl restart prometheus
systemctl is-active prometheus

# Оба таргета должны быть в состоянии up (то же видно в Status > Targets)
sleep 20
curl -s 'localhost:9090/api/v1/targets?state=active' | python3 -c '
import json, sys
for t in json.load(sys.stdin)["data"]["activeTargets"]:
    print(t["scrapeUrl"], t["health"])'
