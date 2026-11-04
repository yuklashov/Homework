"""Генерирует учебные SVG для темы Prometheus. Подпись «учебный пример» на каждом."""
import sys
from html import escape
from pathlib import Path

OUT = Path(sys.argv[1])
BANNER = "Учебный пример — не реальный запуск. Нарисовано по конфигурации из src/"
FONT = "Menlo, Consolas, 'DejaVu Sans Mono', monospace"


def frame(width, height, body, title):
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" role="img" aria-label="{escape(title)}">
<title>{escape(title)}</title>
{body}
<rect x="0" y="{height-34}" width="{width}" height="34" fill="#b00020"/>
<text x="{width/2}" y="{height-12}" fill="#fff" font-family="Arial, sans-serif" font-size="15" font-weight="bold" text-anchor="middle">{escape(BANNER)}</text>
</svg>
"""


def terminal(name, lines, title, width=1060):
    lh = 19
    height = 40 + lh * len(lines) + 24 + 34
    parts = [f'<rect width="{width}" height="{height}" fill="#1e1e1e"/>',
             f'<rect width="{width}" height="28" fill="#3a3a3a"/>',
             '<circle cx="16" cy="14" r="6" fill="#ff5f56"/><circle cx="36" cy="14" r="6" fill="#ffbd2e"/><circle cx="56" cy="14" r="6" fill="#27c93f"/>',
             f'<text x="{width/2}" y="19" fill="#ccc" font-family="Arial, sans-serif" font-size="13" text-anchor="middle">ubuntu@yuklashov-prom: ~</text>']
    y = 52
    for text, color in lines:
        parts.append(f'<text x="14" y="{y}" fill="{color}" font-family="{FONT}" font-size="14" xml:space="preserve">{escape(text)}</text>')
        y += lh
    (OUT / name).write_text(frame(width, height, "\n".join(parts), title), encoding="utf-8")


W, G, P, D = "#e0e0e0", "#4ec94e", "#8ab4f8", "#9e9e9e"


def status(unit, desc, pid, proc, exe, mem, tasks):
    return [
        (f"ubuntu@yuklashov-prom:~$ sudo systemctl status {unit} --no-pager", P),
        (f"● {unit}.service - {desc}", G),
        (f"     Loaded: loaded (/etc/systemd/system/{unit}.service; enabled; vendor preset: enabled)", W),
        ("     Active: active (running) since Mon 2026-11-02 14:05:31 MSK; 9s ago", G),
        (f"   Main PID: {pid} ({proc})", W),
        (f"      Tasks: {tasks} (limit: 2306)", W),
        (f"     Memory: {mem}", W),
        ("        CPU: 61ms", W),
        (f"     CGroup: /system.slice/{unit}.service", W),
        (f"             └─{pid} {exe}", D),
        ("", W),
        (f"Nov 02 14:05:31 yuklashov-prom systemd[1]: Started {desc}.", D),
    ]


terminal("01-systemctl-status-prometheus.svg",
         status("prometheus", "Prometheus Service Netology Lesson 9.4 — Юклашов Александр", 2417, "prometheus",
                "/usr/local/bin/prometheus --config.file /etc/prometheus/prometheus.yml …",
                "21.3M", 7),
         "Учебный пример: systemctl status prometheus")

terminal("02-systemctl-status-node-exporter.svg",
         status("node-exporter", "Node Exporter Netology Lesson 9.4 — Юклашов Александр", 2589, "node_exporter",
                "/etc/prometheus/node-exporter/node_exporter", "5.1M", 4),
         "Учебный пример: systemctl status node-exporter")


def web(name, title, heading, content, width=1000):
    height = 96 + content[1] + 34
    parts = [f'<rect width="{width}" height="{height}" fill="#ffffff"/>',
             f'<rect width="{width}" height="44" fill="#212529"/>',
             '<text x="18" y="28" fill="#fff" font-family="Arial, sans-serif" font-size="17" font-weight="bold">Prometheus</text>',
             '<text x="130" y="28" fill="#bbb" font-family="Arial, sans-serif" font-size="14">Alerts    Graph    Status ▾    Help</text>',
             f'<text x="{width-18}" y="28" fill="#888" font-family="Arial, sans-serif" font-size="12" text-anchor="end">localhost:9090</text>',
             f'<text x="18" y="80" fill="#212529" font-family="Arial, sans-serif" font-size="22">{escape(heading)}</text>',
             content[0]]
    (OUT / name).write_text(frame(width, height, "\n".join(parts), title), encoding="utf-8")


cfg = """global:
  scrape_interval: 15s
  scrape_timeout: 10s
  evaluation_interval: 15s
alerting:
  alertmanagers:
  - follow_redirects: true
    enable_http2: true
    scheme: http
    timeout: 10s
    api_version: v2
    static_configs:
    - targets: []
scrape_configs:
- job_name: prometheus
  honor_timestamps: true
  scrape_interval: 15s
  scrape_timeout: 10s
  metrics_path: /metrics
  scheme: http
  follow_redirects: true
  enable_http2: true
  static_configs:
  - targets:
    - localhost:9090
    - localhost:9100""".splitlines()
y = 112
rows = ['<rect x="18" y="94" width="964" height="%d" fill="#f5f5f5" stroke="#ddd"/>' % (len(cfg) * 18 + 22)]
for line in cfg:
    color = "#b00020" if "localhost:9100" in line else "#212529"
    weight = ' font-weight="bold"' if "localhost:9100" in line else ""
    rows.append(f'<text x="30" y="{y}" fill="{color}" font-family="{FONT}" font-size="13"{weight} xml:space="preserve">{escape(line)}</text>')
    y += 18
web("03-status-configuration.svg", "Учебный пример: Status > Configuration", "Configuration",
    ("\n".join(rows), len(cfg) * 18 + 40))

tgt = ['<text x="18" y="114" fill="#212529" font-family="Arial, sans-serif" font-size="16" font-weight="bold">prometheus (2/2 up)</text>',
       '<rect x="18" y="126" width="964" height="30" fill="#f1f3f5"/>']
cols = [(26, "Endpoint"), (300, "State"), (380, "Labels"), (720, "Last Scrape"), (850, "Scrape Duration")]
for x, h in cols:
    tgt.append(f'<text x="{x}" y="146" fill="#212529" font-family="Arial, sans-serif" font-size="13" font-weight="bold">{h}</text>')
for i, (port, ago, dur) in enumerate([("9090", "3.412s ago", "6.218ms"), ("9100", "7.905s ago", "21.774ms")]):
    yy = 182 + i * 40
    tgt += [f'<line x1="18" y1="{yy-22}" x2="982" y2="{yy-22}" stroke="#dee2e6"/>',
            f'<text x="26" y="{yy}" fill="#0d6efd" font-family="Arial, sans-serif" font-size="13">http://localhost:{port}/metrics</text>',
            f'<rect x="300" y="{yy-15}" width="38" height="20" rx="4" fill="#198754"/>',
            f'<text x="319" y="{yy}" fill="#fff" font-family="Arial, sans-serif" font-size="12" font-weight="bold" text-anchor="middle">UP</text>',
            f'<text x="380" y="{yy}" fill="#212529" font-family="{FONT}" font-size="12">instance="localhost:{port}"  job="prometheus"</text>',
            f'<text x="720" y="{yy}" fill="#212529" font-family="Arial, sans-serif" font-size="13">{ago}</text>',
            f'<text x="850" y="{yy}" fill="#212529" font-family="Arial, sans-serif" font-size="13">{dur}</text>']
web("04-status-targets.svg", "Учебный пример: Status > Targets", "Targets", ("\n".join(tgt), 150))
print("ok")
