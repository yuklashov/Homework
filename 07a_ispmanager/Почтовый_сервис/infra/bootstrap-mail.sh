#!/usr/bin/env bash
# Prepares the VM and installs ispmanager lite without prompts.
# Runs once from cloud-init bootcmd; output goes to /root/netology-bootstrap.log and ttyS0.
set -u
echo "=== NETOLOGY-BOOTSTRAP start $(date -u +%FT%TZ) ==="

cloud-init status --wait || true
export DEBIAN_FRONTEND=noninteractive
dpkg --configure -a || true

apt_retry() {
  for i in 1 2 3 4 5; do
    timeout 900 apt-get -o Acquire::Retries=3 -o Acquire::http::Timeout=30 "$@" && return 0
    echo "apt-get $* failed, retry $i"
    rm -rf /var/lib/apt/lists/partial/*
    sleep 15
  done
  return 1
}

apt_retry update
apt_retry install -y wget curl dnsutils tcpdump swaks

fqdn="${mail_fqdn}"
if [ -n "$fqdn" ]; then
  hostnamectl set-hostname "$fqdn"
  sed -i "/netology-mail-lab/d" /etc/hosts
  echo "127.0.1.1 $fqdn $${fqdn%%.*}" >> /etc/hosts
fi

# The panel installer may hang on the first connection to the repository; retry it.
cd /root
for i in 1 2 3; do
  wget -q --timeout=60 https://download.ispmanager.com/install.sh -O install.sh && break
  echo "download install.sh failed, retry $i"; sleep 20
done
for i in 1 2; do
  sh install.sh --silent --ignore-hostname --no-letsencrypt --release stable ispmanager-lite && break
  echo "ispmanager install failed, retry $i"; sleep 30
done

echo "--- panel status ---"
ss -lntp | grep -E ':(25|80|443|1500|993|587)\b' || true
systemctl is-active exim4 dovecot 2>/dev/null || true
touch /root/netology-bootstrap.complete
echo "=== NETOLOGY-BOOTSTRAP end $(date -u +%FT%TZ) ==="
