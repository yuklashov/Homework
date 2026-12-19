# Домашнее задание к занятию «Очереди RabbitMQ» — Юклашов Александр

---

## Архитектура стенда и состав решения

Стенд развернут на двух виртуальных машинах Ubuntu 24.04 LTS (`rmq01` в зоне `ru-central1-a` и `rmq02` в зоне `ru-central1-d`, `2 vCPU`, `2 ГБ RAM`, RabbitMQ `3.12.1` / Erlang `25.3.2.8`). Исходные файлы решения вынесены в [`src/`](src/):

- [`src/scripts/producer.py`](src/scripts/producer.py) и [`src/scripts/consumer.py`](src/scripts/consumer.py) — скрипты отправки и получения сообщений на Python 3 с `pika 1.x` (адаптированы под актуальный API `on_message_callback`, `auto_ack=True`, удаленный `--host` и передачу учетных данных через переменные окружения `RMQ_USER`/`RMQ_PASS`).
- [`src/ansible/rabbitmq-cluster.yml`](src/ansible/rabbitmq-cluster.yml) и [`src/ansible/inventory.ini.example`](src/ansible/inventory.ini.example) — Ansible playbook (задание `4*`) для автоматической установки RabbitMQ на любое количество нод, настройки `/etc/hosts`, синхронизации `.erlang.cookie`, объединения в кластер и создания политики `ha-all`.
- [`src/infra/`](src/infra/) — Terraform-конфигурация временных VM в Yandex Cloud (без секретов, с `terraform.tfvars.example`).
- [`evidence/rmq-checks.txt`](evidence/rmq-checks.txt) — полные текстовые выводы прогона Ansible, `ping`, `rabbitmqctl cluster_status`, `rabbitmqadmin` и проверки отказоустойчивости.

---

## Задание 1. Установка RabbitMQ

### Выполнение

1. На виртуальной машине `rmq01` установлен пакет `rabbitmq-server` (`3.12.1`), включен плагин управления `rabbitmq_management`, создан административный пользователь `rmqadmin` с полными правами на vhost `/` (учетная запись `guest` в RabbitMQ разрешена только с `localhost`).
2. Выполнен вход в веб-интерфейс управления `http://<ip-rmq01>:15672/`.

### Результат (скриншот)

![Веб-интерфейс RabbitMQ Management (rmq01)](evidence/01-rabbitmq-ui-overview.png)

---

## Задание 2. Отправка и получение сообщений

### Выполнение

1. В изолированном виртуальном окружении Python 3 установлена библиотека `pika`. В скриптах [`producer.py`](src/scripts/producer.py) и [`consumer.py`](src/scripts/consumer.py) адрес `localhost` заменен на внешний IP ноды `rmq01` (`89.169.140.84`).
2. Выполнен запуск `producer.py --host 89.169.140.84 --queue hello --message 'Hello Netology!'` — в веб-интерфейсе на вкладке `Queues and Streams` появилась очередь `hello` с `1` готовым сообщением (`Ready: 1`).
3. Выполнен запуск `consumer.py --host 89.169.140.84 --queue hello --max-messages 1` — сообщение `b'Hello Netology!'` успешно получено и обработано.

### Результаты (скриншоты)

Очередь `hello` в веб-интерфейсе RabbitMQ после запуска `producer.py`:

![Очередь hello в веб-интерфейсе RabbitMQ](evidence/02-rabbitmq-queue-hello.png)

Вывод скриптов `producer.py` и `consumer.py`:

![Вывод consumer.py при получении сообщения](evidence/03-consumer-output.png)

---

## Задание 3. Подготовка HA кластера

### Выполнение

1. Создана вторая виртуальная машина `rmq02` (`10.130.0.23`), на обеих машинах в `/etc/hosts` добавлены записи `10.128.0.31 rmq01` и `10.130.0.23 rmq02`. Проверена сетевая доступность по имени (`ping -c 2 rmq02` — `0% packet loss`, `5.04 ms`).
2. На `rmq01` и `rmq02` синхронизирован общий файл `/var/lib/rabbitmq/.erlang.cookie` (`0400 rabbitmq:rabbitmq`), нода `rmq02` присоединена к кластеру `rabbit@rmq01` (`rabbitmqctl stop_app && rabbitmqctl reset && rabbitmqctl join_cluster rabbit@rmq01 && rabbitmqctl start_app`), после чего создана политика `ha-all` на все очереди (`rabbitmqctl set_policy ha-all "" '{"ha-mode":"all","ha-sync-mode":"automatic"}' --apply-to queues`). Развертывание выполнено плейбуком [`src/ansible/rabbitmq-cluster.yml`](src/ansible/rabbitmq-cluster.yml) (`rmq01: ok=15 failed=0`, `rmq02: ok=13 failed=0`).

### 1. Веб-интерфейс: ноды кластера и политика `ha-all`

Обе ноды (`rabbit@rmq01` и `rabbit@rmq02`) активны в кластере:

![Ноды кластера RabbitMQ в веб-интерфейсе](evidence/04-cluster-nodes.png)

Политика `ha-all` (`ha-mode: all`, `ha-sync-mode: automatic`) применена ко всем очередям:

![Политика ha-all в разделе Admin -> Policies](evidence/05-cluster-policy-ha-all.png)

### 2. Вывод `rabbitmqctl cluster_status` с двух нод

Ключевые секции вывода на обеих нодах (полный вывод сохранен в [`evidence/rmq-checks.txt`](evidence/rmq-checks.txt)):

```text
=== rmq01: sudo rabbitmqctl cluster_status ===
Cluster name: rabbit@rmq01
Disk Nodes:    rabbit@rmq01, rabbit@rmq02
Running Nodes: rabbit@rmq01, rabbit@rmq02
Versions:      RabbitMQ 3.12.1 on Erlang 25.3.2.8 (обе ноды)
Alarms:        (none)
Network Partitions: (none)

=== rmq02: sudo rabbitmqctl cluster_status ===
Cluster name: rabbit@rmq02
Disk Nodes:    rabbit@rmq01, rabbit@rmq02
Running Nodes: rabbit@rmq01, rabbit@rmq02
Versions:      RabbitMQ 3.12.1 on Erlang 25.3.2.8 (обе ноды)
Alarms:        (none)
Network Partitions: (none)
```

![Вывод /etc/hosts, ping и rabbitmqctl cluster_status на rmq01 и rmq02](evidence/06-cluster-status-both-nodes.png)

### 3. Проверка репликации через `rabbitmqadmin get queue='hello'` на обеих нодах

Повторно запущен `producer.py` на ноду `rmq01` (отправлено 3 сообщения `Hello HA Cluster! #1..#3`), после чего на обеих нодах выполнена команда `rabbitmqadmin get queue='hello'` — обе ноды отдают реплицированное сообщение из очереди `hello`:

![Вывод rabbitmqadmin get queue='hello' на rmq01 и rmq02](evidence/07-rabbitmqadmin-both-nodes.png)

### 4. Проверка отказоустойчивости (остановка `rmq01` и чтение с `rmq02`)

1. На ноде `rmq01` (к которой подключался `producer.py`) остановлен сервис RabbitMQ (`sudo systemctl stop rabbitmq-server` -> `inactive`).
2. Проверка `sudo rabbitmqctl list_queues name messages policy` на оставшейся ноде `rmq02` подтвердила сохранность всех 3 сообщений (`hello 3 ha-all`).
3. Скрипт `consumer.py` перенаправлен на `rmq02` (`81.26.186.23`) и успешно получил реплицированное сообщение `b'Hello HA Cluster! #1'`:

![Получение сообщения с rmq02 после остановки rmq01](evidence/08-failover-consumer-rmq02.png)

---

## Задание 4*. Ansible playbook (дополнительное)

Подготовлен и проверен реальным прогоном универсальный идемпотентный плейбук [`src/ansible/rabbitmq-cluster.yml`](src/ansible/rabbitmq-cluster.yml) (пример инвентаря — [`src/ansible/inventory.ini.example`](src/ansible/inventory.ini.example)).

Плейбук работает с произвольным количеством нод в группе `[rabbitmq_cluster]` (первая нода автоматически выбирается как primary `rmq_primary_host = groups['rabbitmq_cluster'][0]`, остальные присоединяются к ней):

1. Настраивает hostname и автоматически прописывает все узлы кластера в `/etc/hosts` на каждой ноде.
2. Устанавливает `rabbitmq-server`, `curl`, `python3`.
3. Синхронизирует единый `/var/lib/rabbitmq/.erlang.cookie` (`0400 rabbitmq:rabbitmq`, с остановкой сервиса при смене cookie).
4. Включает `rabbitmq_management`, дожидается порта `15672` и устанавливает утилиту `rabbitmqadmin`.
5. Для всех нод, кроме primary, проверяет `rabbitmqctl cluster_status` и при необходимости выполняет `stop_app -> reset -> join_cluster -> start_app`.
6. На primary-ноде создает административного пользователя (логин/пароль передаются через переменные окружения `RMQ_USER`/`RMQ_PASS`, `no_log: true`) и политику `ha-all` (`{"ha-mode":"all","ha-sync-mode":"automatic"}`) для всех очередей.

Результат реального запуска плейбука на `rmq01` и `rmq02` (полный лог в [`evidence/rmq-checks.txt`](evidence/rmq-checks.txt)):

```text
PLAY RECAP *********************************************************************
rmq01                      : ok=15   changed=5    unreachable=0    failed=0    skipped=3
rmq02                      : ok=13   changed=8    unreachable=0    failed=0    skipped=0
```
