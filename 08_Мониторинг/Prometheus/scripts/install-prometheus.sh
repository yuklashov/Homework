#!/usr/bin/env bash
# Задание 1: установка Prometheus по схеме лекции 9.4 (Ubuntu/Debian, amd64, root).
set -euo pipefail

VER="2.40.1"
SHA256="6435bb6449cb43d89de01fe167280941f2cede1891ba505eed7acc6d7442c337"
SRC_DIR="$(cd "$(dirname "$0")/../src" && pwd)"
PKG="prometheus-${VER}.linux-amd64"

id prometheus >/dev/null 2>&1 || useradd --no-create-home --shell /bin/false prometheus

cd /tmp
wget -q "https://github.com/prometheus/prometheus/releases/download/v${VER}/${PKG}.tar.gz"
echo "${SHA256}  ${PKG}.tar.gz" | sha256sum -c -
tar xzf "${PKG}.tar.gz"

install -d -o prometheus -g prometheus /etc/prometheus /var/lib/prometheus
install -m 0755 "${PKG}/prometheus" "${PKG}/promtool" /usr/local/bin/
cp -r "${PKG}/consoles" "${PKG}/console_libraries" /etc/prometheus/
# Стандартный конфиг из архива: пока один таргет localhost:9090 (Node Exporter — задание 3)
install -m 0644 "${PKG}/prometheus.yml" /etc/prometheus/prometheus.yml
chown -R prometheus:prometheus /etc/prometheus /var/lib/prometheus

promtool check config /etc/prometheus/prometheus.yml

install -m 0644 "${SRC_DIR}/prometheus.service" /etc/systemd/system/prometheus.service
systemctl daemon-reload
systemctl enable --now prometheus

# Проверка управления сервисом из пункта 5
systemctl stop prometheus
systemctl start prometheus
systemctl restart prometheus
systemctl status prometheus --no-pager
