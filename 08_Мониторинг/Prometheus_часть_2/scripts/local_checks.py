"""Локальные проверки темы «Prometheus. Часть 2» (без запуска сервисов)."""
import configparser
import json
import re
import subprocess
import sys
from pathlib import Path

import yaml

ROOT = Path(sys.argv[1])
SRC = ROOT / "src"
EX = ROOT / "examples"
ok = True


def check(name, cond, detail=""):
    global ok
    ok &= bool(cond)
    print(f"[{'OK' if cond else 'FAIL'}] {name}{(' — ' + detail) if detail else ''}")


for sh in sorted((ROOT / "scripts").glob("*.sh")):
    r = subprocess.run(["bash", "-n", str(sh)], capture_output=True, text=True)
    check(f"bash -n {sh.name}", r.returncode == 0, r.stderr.strip())

rules = yaml.safe_load((SRC / "netology-test.yml").read_text())
rule = rules["groups"][0]["rules"][0]
check("netology-test.yml: группа netology-test, InstanceDown, up == 0, for 1m",
      rules["groups"][0]["name"] == "netology-test" and rule["alert"] == "InstanceDown"
      and rule["expr"] == "up == 0" and rule["for"] == "1m")
check("netology-test.yml: severity critical и аннотации", rule["labels"]["severity"] == "critical"
      and {"summary", "description"} <= set(rule["annotations"]))


def targets(cfg, job):
    return [t for j in cfg["scrape_configs"] if j["job_name"] == job for sc in j["static_configs"] for t in sc["targets"]]


for name in ("prometheus-task1-2.yml", "prometheus.yml"):
    cfg = yaml.safe_load((SRC / name).read_text())
    check(f"{name}: rule_files = netology-test.yml", cfg["rule_files"] == ["netology-test.yml"])
    check(f"{name}: Alertmanager localhost:9093",
          cfg["alerting"]["alertmanagers"][0]["static_configs"][0]["targets"] == ["localhost:9093"])
    check(f"{name}: prometheus + node exporter", targets(cfg, "prometheus") == ["localhost:9090", "localhost:9100"])
final = yaml.safe_load((SRC / "prometheus.yml").read_text())
stage = yaml.safe_load((SRC / "prometheus-task1-2.yml").read_text())
check("prometheus.yml: задание docker → localhost:9323", targets(final, "docker") == ["localhost:9323"])
check("prometheus-task1-2.yml: без docker (иначе лишний InstanceDown в задании 1)", not targets(stage, "docker"))

am = yaml.safe_load((SRC / "alertmanager.yml").read_text())
names = {r["name"] for r in am["receivers"]}
check("alertmanager.yml: маршрут на существующий получатель", am["route"]["receiver"] in names)
check("alertmanager.yml: нет паролей/SMTP-секретов", not re.search(r"auth_password|smtp_auth", (SRC / "alertmanager.yml").read_text()))

daemon = json.loads((SRC / "daemon.json").read_text())
check("daemon.json: metrics-addr 127.0.0.1:9323", daemon.get("metrics-addr") == "127.0.0.1:9323")

cp = configparser.ConfigParser(interpolation=None, strict=False)
cp.optionxform = str
cp.read(SRC / "alertmanager.service", encoding="utf-8")
exec_start = cp["Service"]["ExecStart"]
check("alertmanager.service: User=prometheus, конфиг и storage из скрипта",
      cp["Service"]["User"] == "prometheus" and "/etc/prometheus/alertmanager.yml" in exec_start
      and "/var/lib/prometheus/alertmanager" in exec_start)
check("alertmanager.service: Description с ФИО", cp["Unit"]["Description"].endswith("Юклашов Александр"))

dash = json.loads((SRC / "grafana-dashboard-docker-node.json").read_text())
exprs = [t["expr"] for p in dash["panels"] for t in p["targets"]]
check("дашборд 4*: есть метрики Docker и сервера",
      any("engine_daemon" in e for e in exprs) and any("node_" in e for e in exprs), f"{len(dash['panels'])} панелей")
endpoint = (EX / "04-docker-metrics-endpoint.svg").read_text()
docker_metrics = sorted({m for e in exprs for m in re.findall(r"engine_daemon_[a-z_]+", e)})
check("дашборд 4*: метрики Docker есть на учебном эндпоинте", all(m in endpoint for m in docker_metrics), ", ".join(docker_metrics))

for svg in sorted(EX.glob("*.svg")):
    check(f"{svg.name}: есть подпись «Учебный пример»", "Учебный пример — не реальный запуск" in svg.read_text())
check("01: PENDING, Pending (1)", ">PENDING<" in (EX / "01-prometheus-alert-pending.svg").read_text()
      and "Pending (1)" in (EX / "01-prometheus-alert-pending.svg").read_text())
check("02: FIRING, Firing (1)", ">FIRING<" in (EX / "02-prometheus-alert-firing.svg").read_text()
      and "Firing (1)" in (EX / "02-prometheus-alert-firing.svg").read_text())
check("03: InstanceDown в Alertmanager", "InstanceDown" in (EX / "03-alertmanager-alert.svg").read_text())
tg = (EX / "05-prometheus-targets.svg").read_text()
check("05: три эндпоинта UP, включая 9323", tg.count(">UP<") == 3 and "localhost:9323" in tg)

check("install-alertmanager.sh: SHA256 из официального sha256sums.txt",
      "6fa982232ae7be5524f5b3cd4e90b7c6a75086368200c917644eaa3e806555dc" in (ROOT / "scripts/install-alertmanager.sh").read_text())

print("ИТОГ:", "все проверки пройдены" if ok else "есть ошибки")
sys.exit(0 if ok else 1)
