#!/usr/bin/env bash
# Задание 3: включить экспортёр метрик Docker Engine и подключить его к Prometheus.
# Docker уже установлен (apt install docker.io или docker-ce).
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")/../src" && pwd)"

# Возвращаем node exporter после заданий 1–2, чтобы InstanceDown перешло в resolved
systemctl start node-exporter

# Сливаем metrics-addr/experimental с существующим daemon.json, не затирая другие настройки
install -d /etc/docker
[ -f /etc/docker/daemon.json ] && cp /etc/docker/daemon.json "/etc/docker/daemon.json.bak.$(date +%s)"
python3 - "${SRC_DIR}/daemon.json" <<'EOF'
import json, sys
from pathlib import Path
target = Path("/etc/docker/daemon.json")
cfg = json.loads(target.read_text()) if target.exists() and target.read_text().strip() else {}
cfg.update(json.loads(Path(sys.argv[1]).read_text()))
target.write_text(json.dumps(cfg, indent=2) + "\n")
EOF
systemctl restart docker
curl -s localhost:9323/metrics | grep -m5 '^engine_daemon'

cp /etc/prometheus/prometheus.yml "/etc/prometheus/prometheus.yml.bak.$(date +%s)"
install -m 0644 -o prometheus -g prometheus "${SRC_DIR}/prometheus.yml" /etc/prometheus/prometheus.yml
promtool check config /etc/prometheus/prometheus.yml
systemctl restart prometheus

sleep 20
curl -s 'localhost:9090/api/v1/targets?state=active' | python3 -c '
import json, sys
for t in json.load(sys.stdin)["data"]["activeTargets"]:
    print(t["labels"]["job"], t["scrapeUrl"], t["health"])'
