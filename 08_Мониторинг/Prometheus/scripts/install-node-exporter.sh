#!/usr/bin/env bash
# Задание 2: установка Node Exporter по схеме лекции 9.4 (после install-prometheus.sh).
set -euo pipefail

VER="1.4.0"
SHA256="e77ff1b0a824a4e13f82a35d98595fe526849c09e3480d0789a56b72242d2abc"
SRC_DIR="$(cd "$(dirname "$0")/../src" && pwd)"
PKG="node_exporter-${VER}.linux-amd64"

cd /tmp
wget -q "https://github.com/prometheus/node_exporter/releases/download/v${VER}/${PKG}.tar.gz"
echo "${SHA256}  ${PKG}.tar.gz" | sha256sum -c -
tar xzf "${PKG}.tar.gz"

install -d /etc/prometheus/node-exporter
install -m 0755 "${PKG}/node_exporter" /etc/prometheus/node-exporter/
chown -R prometheus:prometheus /etc/prometheus/node-exporter

install -m 0644 "${SRC_DIR}/node-exporter.service" /etc/systemd/system/node-exporter.service
systemctl daemon-reload
systemctl enable --now node-exporter

systemctl stop node-exporter
systemctl start node-exporter
systemctl restart node-exporter
systemctl status node-exporter --no-pager

curl -s localhost:9100/metrics | grep -m3 '^node_'
