#!/usr/bin/env bash
# Prepares the VM and installs ispmanager lite without prompts; Let's Encrypt stays available for the public domain.
# Runs once from cloud-init bootcmd; output goes to /root/netology-bootstrap.log and ttyS0.
# The completion marker is written only after the panel is verified, so a failed run is retried on the next boot.
set -u
set -o pipefail
echo "=== NETOLOGY-BOOTSTRAP start $(date -u +%FT%TZ) ==="

fail() {
  echo "=== NETOLOGY-BOOTSTRAP FAILED: $* $(date -u +%FT%TZ) ==="
  exit 1
}

# A detached bootcmd child can retain cloud-init's environment; never let the wait
# prevent all installation output indefinitely. The final stage normally ends in seconds.
timeout 90 cloud-init status --wait || true
export DEBIAN_FRONTEND=noninteractive
dpkg --configure -a || true
printf 'Acquire::ForceIPv4 "true";\nAcquire::Retries "3";\nAcquire::http::Timeout "20";\nAcquire::https::Timeout "20";\n' > /etc/apt/apt.conf.d/99-netology-network

apt_retry() {
  for i in 1 2 3 4 5; do
    timeout 900 apt-get -o Acquire::Retries=3 -o Acquire::http::Timeout=30 "$@" && return 0
    echo "apt-get $* failed, retry $i"
    rm -rf /var/lib/apt/lists/partial/*
    sleep 15
  done
  return 1
}

apt_retry update || fail "apt-get update"
apt_retry install -y wget curl dnsutils tcpdump swaks || fail "base packages"

# cloud-init keeps the hostname (preserve_hostname), so this survives reboots.
fqdn="${server_fqdn}"
[ -n "$fqdn" ] || fqdn="netology-portal"
hostnamectl set-hostname "$fqdn" || fail "hostname"
sed -i "/netology-portal/d" /etc/hosts
if [ "$fqdn" != "$${fqdn%%.*}" ]; then
  echo "127.0.1.1 $fqdn $${fqdn%%.*}" >> /etc/hosts
else
  echo "127.0.1.1 $fqdn" >> /etc/hosts
fi

# A completed package installation needs no second installer after a reboot.
installed=0
if dpkg -s ispmanager-lite-common 2>/dev/null | grep -q '^Status: install ok installed$' && [ -s /usr/local/mgr5/lib/ispmgr.so ]; then
  installed=1
fi

# The panel installer may hang on the first connection to the repository; retry it.
if [ "$installed" = 0 ]; then
cd /root
downloaded=0
for i in 1 2 3; do
  if wget -q --timeout=60 https://download.ispmanager.com/install.sh -O install.sh && [ -s install.sh ]; then
    downloaded=1
    break
  fi
  echo "download install.sh failed, retry $i"; sleep 20
done
[ "$downloaded" = 1 ] || fail "download install.sh"
# HTTP to the official repository timed out from this VM; HTTPS is reachable.
# Keep the upstream installer and its lifetime flock, changing only APT source transport.
sed -i 's|echo "deb http://|echo "deb https://|g' install.sh
sed -i '/grep -q install.sh/s|http://|https://|' install.sh

for i in 1 2; do
  # The first attempt installs coremanager; override its obsolete license endpoint before retry.
  if [ -d /usr/local/mgr5/etc ]; then
    if grep -q '^License ' /usr/local/mgr5/etc/billing.settings 2>/dev/null; then
      sed -i 's/^License .*$/License license.ispmanager.com/' /usr/local/mgr5/etc/billing.settings
    else
      printf '\nLicense license.ispmanager.com\n' >> /usr/local/mgr5/etc/billing.settings
    fi
  fi
  if sh install.sh --silent --ignore-hostname --release stable ispmanager-lite; then
    installed=1
    break
  fi
  echo "ispmanager install failed, retry $i"; sleep 30
done
[ "$installed" = 1 ] || fail "ispmanager install"
fi

echo "--- panel status ---"
ss -lntp | grep -E ':(22|25|80|443|1500|993|587)\b' || true
systemctl is-active exim4 dovecot 2>/dev/null || true
panel_up=0
panel_ip=$(hostname -I | awk '{print $1}')
for i in $(seq 1 30); do
  if [ -s /usr/local/mgr5/lib/ispmgr.so ] && /usr/local/mgr5/bin/core ispmgr -V >/dev/null 2>&1 && curl -fsk --noproxy '*' -o /dev/null --max-time 5 "https://$panel_ip:1500/ispmgr"; then
    panel_up=1
    break
  fi
  sleep 10
done
[ "$panel_up" = 1 ] || fail "panel does not answer on 1500"

touch /root/netology-bootstrap.complete
echo "=== NETOLOGY-BOOTSTRAP end $(date -u +%FT%TZ) ==="
