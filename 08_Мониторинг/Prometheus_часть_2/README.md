# Система мониторинга Prometheus. Часть 2 — Юклашов Александр

Выполнено самостоятельно 3 ноября 2026: три основных задания и необязательное 4* (JSON дашборда) оформлены локально. Стенд не запускался: правила, конфигурации и скрипты подготовлены и проверены, а снимки ниже — **нарисованные учебные примеры**, не скриншоты реального запуска.

Основа — стенд [части 1](../Prometheus/README.md): Prometheus 2.40.1 и Node Exporter как systemd-сервисы. Alertmanager — 0.24.0 из лекции, архив сверяется с официальной SHA256.

## Задание 1. Правило оповещения

Файл [src/netology-test.yml](src/netology-test.yml) — правило из лекции: `InstanceDown`, `expr: up == 0`, `for: 1m`, `severity: critical`, аннотации summary/description. В `prometheus.yml` добавлены `rule_files: ["netology-test.yml"]` и адрес Alertmanager `localhost:9093` — [src/prometheus-task1-2.yml](src/prometheus-task1-2.yml).

Скрипт [scripts/add-alert-rule.sh](scripts/add-alert-rule.sh) проверяет правило и конфиг через `promtool`, перезапускает Prometheus и останавливает `node-exporter`. Таргет `localhost:9100` получает `up = 0`, и правило первую минуту (`for: 1m`) находится в Pending.

![Учебный пример: оповещение Pending](examples/01-prometheus-alert-pending.svg)

## Задание 2. Alertmanager

[scripts/install-alertmanager.sh](scripts/install-alertmanager.sh): `alertmanager` и `amtool` — в `/usr/local/bin`, конфиг [src/alertmanager.yml](src/alertmanager.yml) — в `/etc/prometheus`, данные — `/var/lib/prometheus/alertmanager`, сервис [src/alertmanager.service](src/alertmanager.service) от пользователя `prometheus`. Конфиг проверяется `amtool check-config`.

Маршрут группирует по `alertname` и отправляет в получателя `netology-team`. Для самопроверки достаточно видеть оповещение в интерфейсе. Почтовый `email_configs` из лекции не включён, чтобы не хранить пароль SMTP в репозитории. Node exporter всё ещё остановлен, поэтому через минуту правило переходит в Firing, и Prometheus передаёт его в Alertmanager.

![Учебный пример: оповещение Firing в Prometheus](examples/02-prometheus-alert-firing.svg)

![Учебный пример: оповещение в Alertmanager](examples/03-alertmanager-alert.svg)

## Задание 3. Экспортёр метрик Docker

В `/etc/docker/daemon.json` добавляются `"metrics-addr": "127.0.0.1:9323"` и `"experimental": true` ([src/daemon.json](src/daemon.json)). Скрипт сливает их с существующими настройками, а не перезаписывает файл. Адрес 127.0.0.1 вместо 0.0.0.0 из лекции: Prometheus стоит на той же машине, и метрики Docker не нужно открывать в сеть. В итоговом [src/prometheus.yml](src/prometheus.yml) добавлено задание `docker` → `localhost:9323`. Скрипт — [scripts/enable-docker-metrics.sh](scripts/enable-docker-metrics.sh). В начале он запускает node exporter обратно, поэтому InstanceDown уходит в resolved.

Эндпоинт в браузере (через SSH-туннель, [команды](scripts/Команды.md)):

![Учебный пример: эндпоинт метрик Docker](examples/04-docker-metrics-endpoint.svg)

Список таргетов:

![Учебный пример: Status > Targets с Docker](examples/05-prometheus-targets.svg)

## Задание 4* (необязательное)

Дашборд [src/grafana-dashboard-docker-node.json](src/grafana-dashboard-docker-node.json) «Docker и сервер — Юклашов Александр», 7 панелей:
- Docker — контейнеры по состояниям, CPU и память хоста с точки зрения демона, частота действий с контейнерами;
- сервер — загрузка CPU, занятая память и заполнение `/` в процентах по Node Exporter;
- доступность всех целей (`up`).

Импортируется через Dashboards → Import. Снимка Grafana нет.

## Проверка и ограничения

Локально пройдено 30 проверок: [evidence/local-checks.txt](evidence/local-checks.txt), скрипт — [scripts/local_checks.py](scripts/local_checks.py).
- `bash -n` для трёх скриптов;
- разбор YAML/JSON, поля правила, rule_files, адрес Alertmanager, задания и таргеты на каждом этапе;
- отсутствие SMTP-паролей, unit-файл Alertmanager;
- метрики дашборда совпадают с эндпоинтом на картинке;
- подписи на снимках, контрольная сумма архива.

`promtool` и `amtool` на Mac нет — их проверки встроены в скрипты для стенда. Картинки генерирует [scripts/make_examples.py](scripts/make_examples.py).

Не заявляется: реальная установка, переходы Pending → Firing, доставка в Alertmanager, метрики Docker. Старого решения не нашлось. [Актуальное условие](Задание.md), [история](Мануал.md).
