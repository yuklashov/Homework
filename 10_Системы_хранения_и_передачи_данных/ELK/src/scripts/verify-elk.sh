#!/usr/bin/env bash
set -euo pipefail

# Поэтапная проверка стенда ELK (SYSDB-62, задания 1–5*).
# Запускается из каталога с docker-compose.yml (например, /srv/elk).

ES_URL="http://127.0.0.1:9200"
KB_URL="http://127.0.0.1:5601"
NGX_URL="http://127.0.0.1:8080"

wait_http() {
  local name="$1" url="$2" tries="${3:-60}"
  for i in $(seq 1 "$tries"); do
    if curl -fsS "$url" >/dev/null 2>&1; then
      echo "[OK] $name доступен ($url)"
      return 0
    fi
    sleep 3
  done
  echo "[FAIL] $name не ответил за $((tries * 3)) с ($url)" >&2
  return 1
}

create_index_pattern() {
  local id="$1" title="$2"
  curl -fsS -X POST "${KB_URL}/api/saved_objects/index-pattern/${id}?overwrite=true" \
    -H "kbn-xsrf: true" \
    -H "Content-Type: application/json" \
    -d "{\"attributes\":{\"title\":\"${title}\",\"timeFieldName\":\"@timestamp\"}}" >/dev/null
  echo "[OK] Kibana index pattern создан: ${title} (id=${id})"
}

case "${1:-help}" in
  stage1)
    echo "=== Этап 1: Elasticsearch + Kibana ==="
    sysctl vm.max_map_count
    mkdir -p logs/nginx logs/redis logstash/pipeline-active
    chmod 777 logs/nginx logs/redis
    docker compose up -d elasticsearch kibana
    wait_http "Elasticsearch" "${ES_URL}/_cluster/health" 60
    echo "--- curl -X GET 'localhost:9200/_cluster/health?pretty' ---"
    curl -s -X GET 'localhost:9200/_cluster/health?pretty'
    wait_http "Kibana" "${KB_URL}/api/status" 90
    curl -s "${KB_URL}/api/status" | jq '{overall: .status.overall.level, version: .version.number}'
    ;;

  stage3)
    echo "=== Этап 3: Nginx + Logstash -> Elasticsearch ==="
    rm -f logstash/pipeline-active/*.conf
    cp logstash/pipeline/nginx.conf logstash/pipeline-active/nginx.conf
    touch logs/nginx/access.log logs/nginx/error.log
    chmod 666 logs/nginx/access.log logs/nginx/error.log
    docker compose up -d nginx logstash
    sleep 15
    for path in "/" "/status" "/api/health" "/status" "/not-found-logstash"; do
      curl -s -A "Netology-ELK-Logstash-Test/1.0" -o /dev/null -w "%{http_code} ${path}\n" "${NGX_URL}${path}"
    done
    sleep 15
    curl -s "${ES_URL}/_cat/indices/nginx-logstash-*?v"
    curl -s "${ES_URL}/nginx-logstash-*/_search?size=2&pretty" | head -n 55
    create_index_pattern "nginx-logstash" "nginx-logstash-*"
    ;;

  stage4)
    echo "=== Этап 4: Переключение Nginx с Logstash на Filebeat ==="
    rm -f logstash/pipeline-active/nginx.conf
    docker compose stop logstash
    before_ls=$(curl -s "${ES_URL}/nginx-logstash-*/_count" | jq -r '.count // 0')
    echo "Документов в nginx-logstash-* до переключения: ${before_ls}"
    docker compose --profile filebeat up -d filebeat-nginx
    sleep 10
    for path in "/via-filebeat" "/filebeat-check" "/api/health" "/via-filebeat" "/missing-filebeat-404"; do
      curl -s -A "Netology-ELK-Filebeat-Test/1.0" -o /dev/null -w "%{http_code} ${path}\n" "${NGX_URL}${path}"
    done
    sleep 12
    after_ls=$(curl -s "${ES_URL}/nginx-logstash-*/_count" | jq -r '.count // 0')
    fb_cnt=$(curl -s "${ES_URL}/nginx-filebeat-*/_count" | jq -r '.count // 0')
    echo "Документов в nginx-logstash-* после: ${after_ls} (не должно расти)"
    echo "Документов в nginx-filebeat-*: ${fb_cnt}"
    curl -s "${ES_URL}/_cat/indices/nginx-filebeat-*?v"
    create_index_pattern "nginx-filebeat" "nginx-filebeat-*"
    ;;

  stage5)
    echo "=== Этап 5*: Redis -> Filebeat -> Logstash (grok) -> Elasticsearch ==="
    rm -f logstash/pipeline-active/*.conf
    cp logstash/pipeline/redis-beats.conf logstash/pipeline-active/redis-beats.conf
    touch logs/redis/redis.log
    chmod 666 logs/redis/redis.log
    docker compose --profile task5 up -d redis logstash filebeat-redis
    sleep 20
    docker exec elk-redis redis-cli SET sysdb62:elk "ok"
    docker exec elk-redis redis-cli BGSAVE
    sleep 3
    docker exec elk-redis redis-cli CONFIG SET loglevel notice
    docker exec elk-redis redis-cli BGSAVE
    sleep 12
    curl -s "${ES_URL}/_cat/indices/redis-fb-logstash-*?v"
    curl -s "${ES_URL}/redis-fb-logstash-*/_search?size=2&pretty" | head -n 65
    create_index_pattern "redis-fb-logstash" "redis-fb-logstash-*"
    ;;

  status)
    docker compose --profile filebeat --profile task5 ps
    curl -s "${ES_URL}/_cat/indices?v&s=index"
    ;;

  *)
    echo "Использование: $0 {stage1|stage3|stage4|stage5|status}"
    exit 1
    ;;
esac
