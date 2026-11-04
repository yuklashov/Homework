"""Локальные проверки YAML темы Kubernetes (без кластера)."""
import sys
from pathlib import Path

import yaml

SRC = Path(sys.argv[1]) / "src"
ok = True


def check(name, cond, detail=""):
    global ok
    ok &= bool(cond)
    print(f"[{'OK' if cond else 'FAIL'}] {name}{(' — ' + detail) if detail else ''}")


def load(name):
    return {d["kind"]: d for d in yaml.safe_load_all((SRC / name).read_text()) if d}


for name, image in [("redis.yaml", "redis:6.0.13"), ("redis-bitnami.yaml", "bitnamilegacy/redis:6.0.13")]:
    docs = load(name)
    dep, svc = docs["Deployment"], docs["Service"]
    c = dep["spec"]["template"]["spec"]["containers"][0]
    envs = {e["name"]: e.get("value") for e in c.get("env", [])}
    check(f"{name}: образ {image}", c["image"] == image)
    check(f"{name}: нет REDIS_PASSWORD", "REDIS_PASSWORD" not in envs)
    if "bitnami" in image:
        check(f"{name}: ALLOW_EMPTY_PASSWORD=yes", envs.get("ALLOW_EMPTY_PASSWORD") == "yes")
    check(f"{name}: селекторы Deployment/Service совпадают с метками пода",
          dep["spec"]["selector"]["matchLabels"] == dep["spec"]["template"]["metadata"]["labels"] == svc["spec"]["selector"])
    check(f"{name}: Service 6379 → containerPort", svc["spec"]["ports"][0]["targetPort"] == c["ports"][0]["containerPort"] == 6379)

docs = load("nginx.yaml")
cm, dep, svc, ing = docs["ConfigMap"], docs["Deployment"], docs["Service"], docs["Ingress"]
conf = cm["data"]["default.conf"]
check("nginx.yaml: конфиг из условия", "add_header Content-Type text/plain;" in conf and "return 200 'Hello from k8s';" in conf and "location /" in conf)
pod = dep["spec"]["template"]["spec"]
vol = pod["volumes"][0]
mnt = pod["containers"][0]["volumeMounts"][0]
check("nginx.yaml: Deployment подключает ConfigMap", vol["configMap"]["name"] == cm["metadata"]["name"] and mnt["name"] == vol["name"])
check("nginx.yaml: subPath default.conf в conf.d", mnt["subPath"] in cm["data"] and mnt["mountPath"] == "/etc/nginx/conf.d/default.conf")
check("nginx.yaml: Service выбирает поды nginx", svc["spec"]["selector"] == dep["spec"]["template"]["metadata"]["labels"])
p = ing["spec"]["rules"][0]["http"]["paths"][0]
check("nginx.yaml: Ingress /test Prefix → nginx-service:80",
      p["path"] == "/test" and p["pathType"] == "Prefix" and p["backend"]["service"]["name"] == svc["metadata"]["name"]
      and p["backend"]["service"]["port"]["number"] == svc["spec"]["ports"][0]["port"])
check("nginx.yaml: имена как на снимке", [dep["metadata"]["name"], svc["metadata"]["name"], ing["metadata"]["name"]] == ["nginx-deployment", "nginx-service", "nginx-ingress"])

print("ИТОГ:", "все проверки пройдены" if ok else "есть ошибки")
sys.exit(0 if ok else 1)
