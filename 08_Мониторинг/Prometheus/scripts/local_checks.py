"""Локальные проверки темы Prometheus (без запуска сервисов)."""
import configparser
import re
import subprocess
import sys
from pathlib import Path

import yaml

ROOT = Path(sys.argv[1])
FIO = "Юклашов Александр"
ok = True


def check(name, cond, detail=""):
    global ok
    ok &= bool(cond)
    print(f"[{'OK' if cond else 'FAIL'}] {name}{(' — ' + detail) if detail else ''}")


for sh in sorted((ROOT / "scripts").glob("*.sh")):
    r = subprocess.run(["bash", "-n", str(sh)], capture_output=True, text=True)
    check(f"bash -n {sh.name}", r.returncode == 0, r.stderr.strip())

cfg = yaml.safe_load((ROOT / "src/prometheus.yml").read_text())
targets = [t for job in cfg["scrape_configs"] for sc in job["static_configs"] for t in sc["targets"]]
check("prometheus.yml: YAML разобран", isinstance(cfg, dict))
check("prometheus.yml: таргеты 9090 и 9100 в одном массиве", targets == ["localhost:9090", "localhost:9100"], str(targets))

ds = yaml.safe_load((ROOT / "src/grafana-datasource.yml").read_text())
check("grafana-datasource.yml: тип prometheus, url :9090",
      ds["datasources"][0]["type"] == "prometheus" and ds["datasources"][0]["url"].endswith(":9090"))

expected = {
    "prometheus.service": "Prometheus Service Netology Lesson 9.4 — " + FIO,
    "node-exporter.service": "Node Exporter Netology Lesson 9.4 — " + FIO,
}
for unit, desc in expected.items():
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    cp.optionxform = str
    cp.read(ROOT / "src" / unit, encoding="utf-8")
    check(f"{unit}: секции Unit/Service/Install", set(cp.sections()) == {"Unit", "Service", "Install"})
    check(f"{unit}: Description по условию", cp["Unit"]["Description"] == desc)
    check(f"{unit}: User=prometheus", cp["Service"]["User"] == "prometheus")
    svg = next((ROOT / "examples").glob(f"*{unit.split('.')[0]}.svg"))
    check(f"{svg.name}: Description совпадает с unit-файлом", desc in svg.read_text())

for svg in sorted((ROOT / "examples").glob("*.svg")):
    check(f"{svg.name}: есть подпись «Учебный пример»", "Учебный пример — не реальный запуск" in svg.read_text())

conf_svg = (ROOT / "examples/03-status-configuration.svg").read_text()
check("03: оба таргета на картинке конфигурации", all(t in conf_svg for t in targets))
tgt_svg = (ROOT / "examples/04-status-targets.svg").read_text()
check("04: два эндпоинта UP", len(re.findall(r">UP<", tgt_svg)) == 2)

sums = {"install-prometheus.sh": "6435bb6449cb43d89de01fe167280941f2cede1891ba505eed7acc6d7442c337",
        "install-node-exporter.sh": "e77ff1b0a824a4e13f82a35d98595fe526849c09e3480d0789a56b72242d2abc"}
for sh, s in sums.items():
    check(f"{sh}: SHA256 из официального sha256sums.txt", s in (ROOT / "scripts" / sh).read_text())

print("ИТОГ:", "все проверки пройдены" if ok else "есть ошибки")
sys.exit(0 if ok else 1)
