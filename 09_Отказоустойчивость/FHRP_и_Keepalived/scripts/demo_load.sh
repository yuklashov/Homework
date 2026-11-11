#!/usr/bin/env bash
# Задание 3*: нагрузка на MASTER и переезд VIP 192.168.104.251 к наименее нагруженному.
# Фаза 1: нагрузить текущего MASTER; фаза 2: нагрузить нового MASTER.
# Запуск с Mac: bash demo_load.sh > evidence/load.txt
set -u
VIP=192.168.104.251
NODES="node1 node2 node3"
on() { local n=$1; shift; limactl shell "sflt-$n" -- "$@" 2>/dev/null; }

table() {
  printf '%s\n' "--- $(date '+%H:%M:%S')"
  for n in $NODES; do
    on "$n" sudo bash -c "printf '%-6s LA1=%-5s file=%-5s prio=%-4s %s\n' $n \
      \$(cut -d' ' -f1 /proc/loadavg) \$(cat /etc/keepalived/load_prio) \
      \$((150 + \$(cat /etc/keepalived/load_prio))) \
      \"\$(ip -br -4 a show eth0 | grep -q $VIP && echo 'VIP <== MASTER' || echo '')\""
  done
}
master() { for n in $NODES; do on "$n" ip -br -4 a show eth0 | grep -q "$VIP" && echo "$n"; done | head -1; }

echo "=== $(date '+%d.%m.%Y') Задание 3*: vrrp_track_file, приоритет = 150 - 20*LA1 ==="
table
for phase in 1 2; do
  M=$(master)
  echo; echo "=== Фаза $phase: нагрузка на $M (stress-ng --cpu 2, 150 с) ==="
  on "$M" sudo systemd-run --quiet --collect stress-ng --cpu 2 --timeout 150s
  for i in 1 2 3 4 5 6 7 8 9; do sleep 20; table; done
  echo "$M: journalctl -u keepalived (последние 3)"
  on "$M" sudo journalctl -u keepalived -n 3 -o cat --no-pager
done
