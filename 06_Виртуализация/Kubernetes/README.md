# Kubernetes — Юклашов Александр Михайлович

Выполнено самостоятельно. Решение переиспользовано: кластер k3s v1.31.1 на Ubuntu, все четыре задания реально выполнены 27 февраля 2026 — [исходный DOCX](Самостоятельное%20задание%20к%20занятию%20«Kubernetes».docx), [Google Doc](https://docs.google.com/document/d/1TfGf7RRvolAKb3p0_BKftbau7BbM-Rp2kZnvLzIoWXU/edit). 3 ноября 2026 сверено с актуальным условием ([Задание.md](Задание.md)). Снимки ниже — **исторические**, нового запуска не было. Самих YAML в старом документе не было — они восстановлены по выводу команд на снимках и проверены локально.

## Задание 1. Локальный Kubernetes (k3s)

```bash
curl -sfL https://get.k3s.io | sh -
sudo k3s kubectl get nodes
mkdir -p ~/.kube && sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config && sudo chown $USER ~/.kube/config
kubectl get pods -n kube-system     # coredns, local-path-provisioner, metrics-server, traefik — Running/Completed
```

![Узел Ready](evidence/2026-02-27_01.png)

Пробел старого решения: на снимке есть только `get nodes` (Ready, control-plane). Состояние системных подов `kube-system` не снято. Для полноты нужна команда выше, нового снимка нет.

## Задание 2. Redis без пароля, 6.0.13, Service

[src/redis.yaml](src/redis.yaml) — изменения относительно исходного файла:
- удалён `REDIS_PASSWORD`;
- версия зафиксирована на `6.0.13`;
- добавлен Service `redis-service` на порт 6379 по селектору `app: redis`.

В прогоне использовался официальный `redis:6.0.13`: журнал показывает `Redis version=6.0.13`, а `kubectl exec` открывает `/data` от root, как в официальном образе. Официальный образ по умолчанию работает без пароля.

Вариант ближе к исходному файлу — [src/redis-bitnami.yaml](src/redis-bitnami.yaml): Bitnami без пароля стартует только с `ALLOW_EMPTY_PASSWORD=yes`. На 3 ноября 2026 `bitnami/redis:6.0.13` на Docker Hub уже нет (404), тег есть только в `bitnamilegacy/redis`.

```bash
kubectl apply -f redis.yaml
kubectl get pods
kubectl exec -it <pod> -- redis-cli ping     # PONG без AUTH — пароля нет
```

![Deployment Running, PONG без пароля](evidence/2026-02-27_02.png)

## Задание 3. Команды kubectl

| Действие | Команда |
|---|---|
| `ps aux` внутри контейнера | `kubectl exec <pod> -- ps aux` |
| Логи за последние 5 минут | `kubectl logs <pod> --since=5m` |
| Удаление контейнера | `kubectl delete pod <pod>` (Deployment сразу создаст новый под) |
| Проброс порта для отладки | `kubectl port-forward <pod> 6379:6379` |

В образе `redis:6.0.13` нет пакета procps, поэтому `ps aux` в прогоне заменён на `ls /proc`: номера каталогов — это PID процессов. Для `ps` нужен образ с procps или временный `kubectl debug -it <pod> --image=busybox --target=master`.

![ls /proc вместо ps](evidence/2026-02-27_03.png)

![Логи контейнера](evidence/2026-02-27_04.png)

![Логи за 5 минут и проброс порта](evidence/2026-02-27_05.png)

![Удаление пода](evidence/2026-02-27_06.png)

## Задание 4. nginx: ConfigMap, Deployment, Ingress

[src/nginx.yaml](src/nginx.yaml):
- ConfigMap `nginx-config` с конфигом из условия, смонтированный в `/etc/nginx/conf.d/default.conf` через `subPath`;
- Deployment `nginx-deployment`;
- Service `nginx-service`;
- Ingress `nginx-ingress` — префикс `/test` (`pathType: Prefix`) на `nginx-service:80`.

В k3s Ingress обслуживает встроенный Traefik на 80 порту узла.

```bash
kubectl apply -f nginx.yaml
kubectl get pods,ingress
curl http://<адрес узла>/test         # Hello from k8s — через Ingress (Traefik)
```

![Объекты nginx и Ingress](evidence/2026-02-27_07.png)

![Hello from k8s](evidence/2026-02-27_08.png)

Ограничение старого снимка: страница открыта через `kubectl port-forward svc/nginx-service`, то есть мимо Ingress. Сам Ingress создан и получил адрес 10.0.2.15, но запрос через него нужно проверять командой `curl` выше. Нового снимка нет.

## Проверка

Локально (без кластера) разобраны все YAML. Проверены:
- зафиксированная версия и отсутствие пароля;
- совпадение селекторов Service и меток подов;
- монтирование ConfigMap;
- путь и бэкенд Ingress;
- текст ответа nginx.

Результат — [evidence/local-checks.txt](evidence/local-checks.txt). Наличие тегов образов проверено на Docker Hub.
