# Домашнее задание к занятию «ELK» — Юклашов Александр

---

## Архитектура стенда и состав решения

Стенд развернут на виртуальной машине Ubuntu 24.04 LTS (`2 vCPU`, `8 ГБ RAM`, `vm.max_map_count=262144`) с использованием Docker Compose и образов Elastic Stack `7.17.28` из Docker Hub. Все исходные файлы и конфигурации вынесены в [`src/`](src/):

- [`src/docker-compose.yml`](src/docker-compose.yml) — сервисы `elasticsearch:7.17.28`, `kibana:7.17.28`, `nginx:1.27-alpine`, `logstash:7.17.28`, `filebeat-nginx` (`elastic/filebeat:7.17.28`), а также `redis:7-alpine` и `filebeat-redis` для задания `5*`.
- [`src/nginx/nginx.conf`](src/nginx/nginx.conf) — запись access-лога Nginx в файл `/var/log/nginx-files/access.log` на общей файловой системе.
- [`src/logstash/config/logstash.yml`](src/logstash/config/logstash.yml) и пайплайны [`src/logstash/pipeline/nginx.conf`](src/logstash/pipeline/nginx.conf) (задание 3), [`src/logstash/pipeline/redis-beats.conf`](src/logstash/pipeline/redis-beats.conf) (задание `5*`).
- [`src/filebeat/filebeat-nginx.yml`](src/filebeat/filebeat-nginx.yml) (задание 4) и [`src/filebeat/filebeat-redis.yml`](src/filebeat/filebeat-redis.yml) (задание `5*`).
- [`src/redis/redis.conf`](src/redis/redis.conf) — запись логов Redis на файловую систему `/var/log/redis-files/redis.log`.
- [`src/scripts/verify-elk.sh`](src/scripts/verify-elk.sh) — скрипт поэтапного запуска и проверки всех пяти заданий.
- [`src/infra/`](src/infra/) — Terraform-конфигурация временной ВМ в Yandex Cloud (без секретов, с `terraform.tfvars.example`).
- [`evidence/elk-checks.txt`](evidence/elk-checks.txt) — полные текстовые выводы проверок кластера, индексов и примеров документов.

---

## Задание 1. Elasticsearch

### Выполнение

1. На сервере увеличен лимит виртуальной памяти ядра (`sysctl -w vm.max_map_count=262144`, сохранено в `/etc/sysctl.d/99-elk.conf`).
2. Запущен контейнер `elk-elasticsearch` (`elasticsearch:7.17.28`) в режиме single-node с нестандартным именем кластера `cluster.name=sys62-elk-yuklashov-7491` и лимитом JVM `-Xms1g -Xmx1g`:

```yaml
  elasticsearch:
    image: elasticsearch:7.17.28
    container_name: elk-elasticsearch
    environment:
      - node.name=es-node-1
      - cluster.name=sys62-elk-yuklashov-7491
      - discovery.type=single-node
      - xpack.security.enabled=false
      - bootstrap.memory_lock=true
      - ES_JAVA_OPTS=-Xms1g -Xmx1g
    ports:
      - "127.0.0.1:9200:9200"
```

3. На сервере с Elasticsearch выполнена команда `curl -X GET 'localhost:9200/_cluster/health?pretty'`. Кластер ответил статусом `green` и нестандартным `cluster_name: "sys62-elk-yuklashov-7491"`.

### Результат (скриншот)

![Elasticsearch cluster health на сервере](evidence/01-elasticsearch-health.png)

---

## Задание 2. Kibana

### Выполнение

1. Запущен контейнер `elk-kibana` (`kibana:7.17.28`) с подключением к `ELASTICSEARCH_HOSTS=http://elasticsearch:9200` и публикацией порта `5601`.
2. Открыта страница `http://<ip-сервера>:5601/app/dev_tools#/console` и выполнен запрос `GET /_cluster/health?pretty`.
3. Получен ответ `200 - OK` с `cluster_name: "sys62-elk-yuklashov-7491"` и `status: "green"`.

### Результат (скриншот)

![Kibana Dev Tools Console GET /_cluster/health?pretty](evidence/02-kibana-devtools-health.png)

---

## Задание 3. Logstash

### Выполнение

1. Запущен контейнер `elk-nginx` (`nginx:1.27-alpine`) с записью `access_log /var/log/nginx-files/access.log main;` на примонтированную файловую систему (в обход стандартного симлинка на `/dev/stdout`).
2. Запущен контейнер `elk-logstash` (`logstash:7.17.28`) с пайплайном [`src/logstash/pipeline/nginx.conf`](src/logstash/pipeline/nginx.conf), который читает `access.log`, парсит строки через `grok` (`%{COMBINEDAPACHELOG}`), преобразует `response` и `bytes` в числа, добавляет поля `delivery_method: "logstash"`, `service_name: "nginx"`, тег `nginx-logstash` и отправляет события в индекс `nginx-logstash-%{+YYYY.MM.dd}`:

```ruby
input {
  file {
    path => "/var/log/nginx-files/access.log"
    start_position => "beginning"
    sincedb_path => "/dev/null"
    tags => ["nginx-logstash"]
  }
}

filter {
  grok {
    match => { "message" => "%{COMBINEDAPACHELOG}" }
  }
  date {
    match => [ "timestamp", "dd/MMM/yyyy:HH:mm:ss Z" ]
    target => "@timestamp"
  }
  mutate {
    convert => { "response" => "integer" "bytes" => "integer" }
    add_field => { "delivery_method" => "logstash" "service_name" => "nginx" }
  }
}

output {
  elasticsearch {
    hosts => ["http://elasticsearch:9200"]
    index => "nginx-logstash-%{+YYYY.MM.dd}"
  }
}
```

3. Сгенерированы HTTP-запросы к Nginx (`/`, `/status`, `/api/health`, `/not-found-logstash`, `/api/v1/missing` с кодами `200` и `404`). В индексе `nginx-logstash-2026.12.19` проиндексированы 6 документов, создан index pattern `nginx-logstash-*` в Kibana.

### Результат (скриншот)

![Логи Nginx в Kibana Discover через Logstash](evidence/03-kibana-nginx-logstash.png)

---

## Задание 4. Filebeat

### Выполнение

1. Пайплайн чтения Nginx удален из активной конфигурации Logstash (`rm -f logstash/pipeline-active/nginx.conf`), контейнер `elk-logstash` остановлен.
2. Запущен контейнер `elk-filebeat-nginx` (`elastic/filebeat:7.17.28`) с конфигурацией [`src/filebeat/filebeat-nginx.yml`](src/filebeat/filebeat-nginx.yml), читающей `/var/log/nginx-files/access.log` и отправляющей события напрямую в Elasticsearch в индекс `nginx-filebeat-%{+yyyy.MM.dd}`:

```yaml
filebeat.inputs:
  - type: log
    enabled: true
    paths:
      - /var/log/nginx-files/access.log
    tags: ["nginx-filebeat"]
    fields:
      delivery_method: "filebeat"
      service_name: "nginx"
    fields_under_root: true

setup.ilm.enabled: false
setup.template.name: "nginx-filebeat"
setup.template.pattern: "nginx-filebeat-*"

output.elasticsearch:
  hosts: ["http://elasticsearch:9200"]
  index: "nginx-filebeat-%{+yyyy.MM.dd}"
```

3. Отправлены новые запросы к Nginx (`/via-filebeat`, `/filebeat-check`, `/api/health`, `/missing-filebeat-404`). Проверка счетчиков подтвердила переключение поставки:
   - `nginx-logstash-*`: осталось ровно **6** документов (новые запросы в Logstash не поступают);
   - `nginx-filebeat-*`: **11** документов, включая все свежие запросы с `agent.type: filebeat`, `tags: nginx-filebeat`, `log.file.path: /var/log/nginx-files/access.log`.

### Результат (скриншот)

![Логи Nginx в Kibana Discover через Filebeat](evidence/04-kibana-nginx-filebeat.png)

---

## Задание 5*. Доставка данных (дополнительное)

### Сервис и схема доставки

Выбран сервис **Redis** (`redis:7-alpine`), который пишет собственный текстовый журнал на файловую систему в `/var/log/redis-files/redis.log` ([`src/redis/redis.conf`](src/redis/redis.conf)).

Цепочка доставки: **Redis (`redis.log`) -> Filebeat (`elk-filebeat-redis`) -> Logstash (`beats :5044` + `grok`) -> Elasticsearch (`redis-fb-logstash-2026.12.19`) -> Kibana**.

1. [`src/filebeat/filebeat-redis.yml`](src/filebeat/filebeat-redis.yml) читает `/var/log/redis-files/redis.log` и отправляет строки в `logstash:5044`.
2. [`src/logstash/pipeline/redis-beats.conf`](src/logstash/pipeline/redis-beats.conf) принимает события по протоколу Beats и раскладывает каждую строку лога Redis через `grok` на отдельные поля:
   - `redis_pid` (целое число);
   - `redis_role` (`M` — master, `C` — child RDB/AOF);
   - `redis_timestamp` (исходная отметка времени Redis);
   - `redis_level_sym` (`*`, `#`, `-`, `.`) и нормализованный `redis_level` (`notice`, `warning`, `verbose`, `debug`);
   - `redis_message` (текст события);
   - `service_name: "redis"` и `delivery_method: "filebeat-logstash"`.
3. Через `redis-cli` выполнены команды `SET`, `BGSAVE`, `CONFIG SET loglevel notice`. В индекс `redis-fb-logstash-2026.12.19` доставлены **17** распарсенных документов (без ошибок `_grokparsefailure`).

### Результат (скриншот)

![Логи Redis в Kibana Discover через Filebeat и Logstash](evidence/05-kibana-redis-filebeat-logstash.png)
