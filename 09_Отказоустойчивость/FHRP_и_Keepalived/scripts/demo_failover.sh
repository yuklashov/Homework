#!/usr/bin/env bash
# Демонстрация переезда VIP на локальном стенде Lima (sflt-node1/2/3).
# Запуск с Mac: bash demo_failover.sh port | file
# port — остановить nginx на node1; file — убрать index.html на node1.
set -u
VIP=192.168.104.250
MODE="${1:-port}"

on() { local n=$1; shift; limactl shell "sflt-$n" -- "$@" 2>/dev/null; }
show() {
  for n in node1 node2; do
    printf '%s$ ip -br -4 a show eth0\n' "$n"
    on "$n" ip -br -4 a show eth0
  done
  printf 'node3$ curl -s http://%s/\n' "$VIP"
  on node3 curl -s -m 3 "http://$VIP/" || echo "(нет ответа)"
}

echo "=== $(date '+%d.%m.%Y %H:%M:%S') исходное состояние ==="
show

if [ "$MODE" = port ]; then
  echo; echo "node1$ sudo systemctl stop nginx"
  on node1 sudo systemctl stop nginx
else
  echo; echo "node1$ sudo mv /var/www/html/index.html /root/"
  on node1 sudo mv /var/www/html/index.html /root/
fi
sleep 8
echo "=== $(date '+%H:%M:%S') через 8 с ==="
show
echo "node1$ journalctl -u keepalived -n 3 -o cat"
on node1 sudo journalctl -u keepalived -n 3 -o cat --no-pager
echo "node2$ journalctl -u keepalived -n 2 -o cat"
on node2 sudo journalctl -u keepalived -n 2 -o cat --no-pager

if [ "$MODE" = port ]; then
  echo; echo "node1$ sudo systemctl start nginx"
  on node1 sudo systemctl start nginx
else
  echo; echo "node1$ sudo mv /root/index.html /var/www/html/"
  on node1 sudo mv /root/index.html /var/www/html/
fi
sleep 8
echo "=== $(date '+%H:%M:%S') после восстановления ==="
show
