# Домашнее задание к занятию «Disaster recovery и Keepalived» — Юклашов Александр

Выполнено 8 ноября 2026. Работа с самопроверкой, эксперт её не проверяет; отправлена в кабинет 11 ноября, «Задание принято». Задание 1 выполнено в Packet Tracer 9.0, задания 2 и 3* — на трёх локальных Ubuntu VM (Lima на Mac, без облака); все снимки — с реального выполнения. Модуль новый, старых решений нет.

## Задание 1. HSRP: отслеживание Gi0/0 для группы 1

Выполнено в Cisco Packet Tracer 9.0 на Mac. Итоговая схема — [hsrp_advanced_track.pkt](src/hsrp/hsrp_advanced_track.pkt), исходная из лекции — [hsrp_advanced.pkt](src/hsrp/hsrp_advanced.pkt), команды — [router-commands.txt](src/hsrp/router-commands.txt).

Исходное состояние по `show standby brief`. Группа 0 (Gi0/0, VIP 192.168.0.1): Router1 105 Active, Router2 100; оба отслеживают Gi0/1 с декрементом 10. Группа 1 (Gi0/1, VIP 192.168.1.1): Router2 100 Active с preempt, Router1 50 без preempt и без отслеживания. В CLI имена хостов не совпадают с подписями: у Router1 приглашение `Router0#`, у Router2 — `Router1#`.

Для группы 1 сделано так же, как в группе 0: активный маршрутизатор на 5 выше, оба отслеживают противоположный интерфейс Gi0/0 и имеют preempt.

```text
Router2(config)# interface GigabitEthernet0/1
Router2(config-if)# standby 1 priority 105
Router2(config-if)# standby 1 track GigabitEthernet0/0
Router1(config)# interface GigabitEthernet0/1
Router1(config-if)# standby 1 priority 100
Router1(config-if)# standby 1 preempt
Router1(config-if)# standby 1 track GigabitEthernet0/0
```

Приоритеты пришлось поменять: Packet Tracer не принимает явный декремент (`standby 1 track GigabitEthernet0/0 60` → `Invalid input`, справка `?` после интерфейса показывает только `<cr>`), а стандартное снижение на 10 при исходных 100/50 не передаёт роль. С 105/100 при обрыве Gi0/0 у Router2 приоритет падает до 95, и Router1 с preempt становится Active.

Настройка Router1, `show standby`: в группе 1 Priority 100, Preemption enabled, Track interface GigabitEthernet0/0 decrement 10.

![Настройка Router1](evidence/hsrp-router1-config.png)

Настройка Router2: группа 1 — Priority 105, Track GigabitEthernet0/0. На снимке видны и неудачные попытки с явным декрементом.

![Настройка Router2](evidence/hsrp-router2-config.png)

Проверка: удалён кабель Router2 Gi0/0 — Switch0. На Router1 `%HSRP-6-STATECHANGE: GigabitEthernet0/1 Grp 1 state Standby -> Active`, `show standby brief`: Router1 Active в обеих группах.

![Router1 Active в обеих группах после обрыва](evidence/hsrp-router1-after-failure.png)

Ping PC0 → Server0 (192.168.1.50): 3 из 4, первый запрос потерян на ARP; повтор — 4 из 4. Без отслеживания ответы Server0 уходили бы через Router2, у которого нет пути в сеть 192.168.0.0/24.

![Ping PC0 → Server0 после обрыва](evidence/hsrp-ping-pc0-server0.png)

Схема сохранена после проверки, без кабеля Router2 Gi0/0 — Switch0: [снимок топологии](evidence/hsrp-topology-cable-removed.png).

## Задание 2. Keepalived и проверка веб-сервера

Скрипт [check_web.sh](src/keepalived/check_web.sh): TCP-подключение к порту веб-сервера через `/dev/tcp` с таймаутом 2 с и проверка, что `index.html` в корне сайта существует и не пустой. Код 1 — порт недоступен, 2 — нет файла, 0 — всё в порядке. Порт и корень задаются переменными окружения, по умолчанию 80 и `/var/www/html` (nginx в Ubuntu).

```bash
if ! $TO bash -c "exec 3<>/dev/tcp/$HOST/$PORT" 2>/dev/null; then exit 1; fi
if [ ! -s "$INDEX" ]; then exit 2; fi
exit 0
```

Конфигурации на основе `keepalived-simple.conf` из лекции: [node1](src/keepalived/keepalived-node1.conf) (MASTER, priority 255) и [node2](src/keepalived/keepalived-node2.conf) (BACKUP, priority 200), VIP 192.168.104.250/24 на `eth0`.

Стенд: три локальные Ubuntu 24.04 VM на Mac (Lima, vz, сеть `user-v2` 192.168.104.0/24): node1 .1, node2 .3, node3 .4 — клиент для curl. Keepalived 2.2.8, nginx 1.24. Сеть Lima не пересылает мультикаст VRRP между VM (при мультикасте оба узла становились MASTER), поэтому в конфигах добавлены `unicast_src_ip` и `unicast_peer`. В лекции адреса 192.168.111.0/24 и `ens33` — отличается только сеть.

```text
vrrp_script check_web {
    script "/etc/keepalived/check_web.sh"
    interval 3
    timeout 2
    fall 1
    rise 1
}
vrrp_instance VI_1 {
    ...
    track_script {
        check_web
    }
}
```

`interval 3` — запуск каждые 3 секунды. У скрипта нет `weight`, поэтому любой ненулевой код переводит экземпляр в FAULT: узел перестаёт анонсировать VRRP, и BACKUP через ~3 интервала `advert_int` забирает VIP. `fall 1` реагирует на первый же сбой, `rise 1` возвращает узел после первого успеха; так как у node1 приоритет выше, VIP возвращается к нему. `enable_script_security` и `script_user root` убирают предупреждение Keepalived о запуске скриптов. `keepalived -t` на обоих узлах: конфигурация без ошибок.

### Проверка

Реальный запуск скрипта на Mac ([verify_local.sh](scripts/verify_local.sh), [результат](evidence/check_web-local.txt)): python3 http.server во временном каталоге, три случая.

```text
1. порт открыт, index.html есть      ожидался 0, получен 0  OK
2. порт открыт, index.html удалён    ожидался 2, получен 2  OK
3. веб-сервер остановлен             ожидался 1, получен 1  OK
Итог: 3 из 3
```

Переезд VIP на стенде ([demo_failover.sh](scripts/demo_failover.sh)): узлы опрашиваются с Mac через `limactl shell`, страница — запросом с node3. Остановка nginx на node1: через 8 с VIP на node2, curl отвечает `lima-sflt-node2`, в журнале node1 `check_web now returning 1` и `Entering FAULT STATE`; после запуска nginx VIP возвращается на node1. [Полный вывод](evidence/failover-port.txt).

![Переезд VIP при остановке nginx](evidence/failover-port.png)

Удаление index.html на node1: скрипт возвращает код 2, VIP так же уходит на node2 и возвращается после восстановления файла. [Полный вывод](evidence/failover-file.txt).

![Переезд VIP при отсутствии index.html](evidence/failover-file.png)

Снимки — реальный вывод команд, сохранённый в evidence/*.txt и оформленный как окно терминала скриптом [render_evidence.py](scripts/render_evidence.py) без изменения текста.

## Задание 3*. vrrp_track_file и Load average

Скрипт [la_priority.sh](src/keepalived-load/la_priority.sh) каждую минуту ([cron](src/keepalived-load/la_priority.cron)) пишет в `/etc/keepalived/load_prio` поправку `-20 × LA1`, не ниже -100. Запись атомарная (через временный файл и `mv`), чтобы Keepalived не прочитал полупустой файл.

```bash
LA1=$(cut -d' ' -f1 /proc/loadavg)
VAL=$(awk -v l="$LA1" 'BEGIN { v = -int(l * 20); if (v < -100) v = -100; print v }')
echo "$VAL" > "$FILE.tmp" && mv "$FILE.tmp" "$FILE"
```

[keepalived-load.conf](src/keepalived-load/keepalived-load.conf) одинаковый на трёх узлах (кроме unicast-адресов): все `state BACKUP`, базовый `priority 150`, `vrrp_track_file load_prio` с `weight 1`, VIP 192.168.104.251. По документации Keepalived значение из файла умножается на weight и прибавляется к приоритету; `preempt` включён по умолчанию, поэтому VIP всегда у узла с наибольшим итоговым приоритетом, то есть с наименьшей нагрузкой. Множитель 20 выбран так, чтобы LA 0,1 уже давал разницу (-2), а при LA ≥ 5 поправка упиралась в -100 и приоритет не опускался ниже 50.

Проверка на трёх VM ([demo_load.sh](scripts/demo_load.sh), [полный вывод](evidence/load.txt)): `stress-ng --cpu 2` на 150 с на текущем MASTER.

- Фаза 1: node1 под нагрузкой, LA1 0,81 → поправка -12, приоритет 138 → VIP переехал на node2 (150). В журнале node1: `Entering BACKUP STATE`, `Changing effective priority from 138 to 121`, затем `114`.
- Фаза 2: нагрузка на новый MASTER node2, приоритет 147 → 124 → 115; VIP переехал на node3 (150). node1 к этому времени остывает (131 → 148), но всё ещё ниже node3 — VIP остаётся у наименее нагруженного.

![Переезд VIP по нагрузке](evidence/load.png)

Ограничение: cron срабатывает раз в минуту, поэтому реакция занимает до минуты; LA1 сглажен ядром, это защищает от «дребезга» VIP при коротких всплесках.

---

[Условие](Задание.md) · [команды для реального стенда](scripts/Команды.md) · [история](Мануал.md) · [статус в кабинете](Статус_SYS-62.md)
