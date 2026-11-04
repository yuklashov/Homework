# Система мониторинга Prometheus — Юклашов Александр

Выполнено самостоятельно 2 ноября 2026: три основных задания оформлены локально. Prometheus и Node Exporter на Linux/VM не запускались: конфигурация, unit-файлы и скрипты установки подготовлены и проверены, а снимки ниже — **нарисованные учебные примеры**, не скриншоты реального запуска.

Версии — как в лекции: Prometheus 2.40.1, Node Exporter 1.4.0 (linux-amd64). Скрипты сверяют архивы с SHA256 из официальных `sha256sums.txt` релизов.

## Задание 1. Prometheus

1. Пользователь без входа: `useradd --no-create-home --shell /bin/false prometheus`.
2. Бинарники `prometheus` и `promtool` — в `/usr/local/bin`, `consoles`/`console_libraries` и `prometheus.yml` — в `/etc/prometheus`, данные — `/var/lib/prometheus`; владелец каталогов — `prometheus`.
3. Сервис — [src/prometheus.service](src/prometheus.service): `Description=Prometheus Service Netology Lesson 9.4 — Юклашов Александр`, запуск от `prometheus`, `ExecReload` через HUP, `Restart=on-failure`.
4. `systemctl daemon-reload`, `enable --now`, затем проверка `stop` / `start` / `restart` / `status`.

Скрипт целиком — [scripts/install-prometheus.sh](scripts/install-prometheus.sh). На этом шаге ставится стандартный конфиг из архива с одним таргетом `localhost:9090`.

![Учебный пример: systemctl status prometheus](examples/01-systemctl-status-prometheus.svg)

## Задание 2. Node Exporter

Бинарник `node_exporter` по схеме лекции кладётся в `/etc/prometheus/node-exporter/` (владелец `prometheus`). Сервис — [src/node-exporter.service](src/node-exporter.service) с `Description=Node Exporter Netology Lesson 9.4 — Юклашов Александр`. Та же проверка stop/start/restart/status; после запуска `curl localhost:9100/metrics` должен отдавать метрики `node_*`. Скрипт — [scripts/install-node-exporter.sh](scripts/install-node-exporter.sh).

![Учебный пример: systemctl status node-exporter](examples/02-systemctl-status-node-exporter.svg)

## Задание 3. Подключение Node Exporter к Prometheus

В массив таргетов задания `prometheus` добавлен `localhost:9100` — [src/prometheus.yml](src/prometheus.yml):

```yaml
scrape_configs:
  - job_name: "prometheus"
    static_configs:
      - targets: ["localhost:9090", "localhost:9100"]
```

Перед перезапуском — резервная копия старого файла и `promtool check config`, затем `systemctl restart prometheus` и проверка через API, что оба таргета `up`: [scripts/connect-node-exporter.sh](scripts/connect-node-exporter.sh). Порт 9090 наружу не открывать — смотреть интерфейс через SSH-туннель ([команды](scripts/Команды.md)).

Status → Configuration (Prometheus показывает конфиг с подставленными значениями по умолчанию):

![Учебный пример: Status > Configuration](examples/03-status-configuration.svg)

Status → Targets, два эндпоинта:

![Учебный пример: Status > Targets](examples/04-status-targets.svg)

## Задания 4*–5* (необязательные)

Скриншот Grafana не делался. Подготовлены команды установки из репозитория Grafana и provisioning-файл источника данных [src/grafana-datasource.yml](src/grafana-datasource.yml) (Prometheus `http://localhost:9090`, по умолчанию) — см. [Команды.md](scripts/Команды.md).

## Проверка и ограничения

Локально проверены синтаксис трёх скриптов (`bash -n`), разбор YAML, обязательные поля unit-файлов и точные Description, совпадение картинок с конфигурацией и контрольные суммы: [evidence/local-checks.txt](evidence/local-checks.txt), проверка — [scripts/local_checks.py](scripts/local_checks.py). Картинки генерирует [scripts/make_examples.py](scripts/make_examples.py).

Не заявляется: реальная установка, работа systemd, состояние таргетов, `promtool check config` на сервере. Старого решения не нашлось (локально, в GitHub и на учебном Google Диске). [Актуальное условие](Задание.md), [история](Мануал.md).
