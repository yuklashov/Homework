#!/usr/bin/env bash
# Задание 2: установка Alertmanager по схеме лекции 9.5 и проверка Firing.
set -euo pipefail

VER="0.24.0"
SHA256="6fa982232ae7be5524f5b3cd4e90b7c6a75086368200c917644eaa3e806555dc"
SRC_DIR="$(cd "$(dirname "$0")/../src" && pwd)"
PKG="alertmanager-${VER}.linux-amd64"

cd /tmp
wget -q "https://github.com/prometheus/alertmanager/releases/download/v${VER}/${PKG}.tar.gz"
echo "${SHA256}  ${PKG}.tar.gz" | sha256sum -c -
tar xzf "${PKG}.tar.gz"

install -m 0755 "${PKG}/alertmanager" "${PKG}/amtool" /usr/local/bin/
install -d -o prometheus -g prometheus /var/lib/prometheus/alertmanager
install -m 0644 -o prometheus -g prometheus "${SRC_DIR}/alertmanager.yml" /etc/prometheus/alertmanager.yml
amtool check-config /etc/prometheus/alertmanager.yml

install -m 0644 "${SRC_DIR}/alertmanager.service" /etc/systemd/system/alertmanager.service
systemctl daemon-reload
systemctl enable --now alertmanager
systemctl status alertmanager --no-pager

# prometheus.yml из задания 1 уже указывает на localhost:9093; node exporter всё ещё остановлен
sleep 90
curl -s localhost:9090/api/v1/alertmanagers | python3 -c '
import json, sys
print("alertmanagers:", [a["url"] for a in json.load(sys.stdin)["data"]["activeAlertmanagers"]])'
curl -s localhost:9090/api/v1/alerts | python3 -c '
import json, sys
for a in json.load(sys.stdin)["data"]["alerts"]:
    print("prometheus:", a["labels"]["alertname"], a["labels"]["instance"], a["state"])'
amtool --alertmanager.url=http://localhost:9093 alert query
