"""Генерирует учебные SVG для темы «Prometheus. Часть 2». Подпись «учебный пример» на каждом."""
import sys
from html import escape
from pathlib import Path

OUT = Path(sys.argv[1])
BANNER = "Учебный пример — не реальный запуск. Нарисовано по конфигурации из src/"
SANS = "Arial, sans-serif"
MONO = "Menlo, Consolas, 'DejaVu Sans Mono', monospace"
W = 1000


def text(x, y, s, size=13, color="#212529", font=SANS, bold=False, anchor="start"):
    weight = ' font-weight="bold"' if bold else ""
    return (f'<text x="{x}" y="{y}" fill="{color}" font-family="{font}" font-size="{size}"{weight} '
            f'text-anchor="{anchor}" xml:space="preserve">{escape(s)}</text>')


def badge(x, y, label, color, width=None):
    width = width or 12 + 8 * len(label)
    return (f'<rect x="{x}" y="{y - 15}" width="{width}" height="20" rx="4" fill="{color}"/>'
            + text(x + width / 2, y, label, 12, "#fff", bold=True, anchor="middle"))


def save(name, title, body, height, header):
    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{height}" viewBox="0 0 {W} {height}" role="img" aria-label="{escape(title)}">
<title>{escape(title)}</title>
<rect width="{W}" height="{height}" fill="#ffffff"/>
{header}
{body}
<rect x="0" y="{height - 34}" width="{W}" height="34" fill="#b00020"/>
{text(W / 2, height - 12, BANNER, 15, "#fff", bold=True, anchor="middle")}
</svg>
"""
    (OUT / name).write_text(svg, encoding="utf-8")


def prom_header(page):
    return ('<rect width="1000" height="44" fill="#212529"/>'
            + text(18, 28, "Prometheus", 17, "#fff", bold=True)
            + text(130, 28, "Alerts    Graph    Status ▾    Help", 14, "#bbb")
            + text(982, 28, f"127.0.0.1:9090/{page}", 12, "#888", anchor="end"))


LABELS = [("alertname", "InstanceDown"), ("instance", "localhost:9100"), ("job", "prometheus"), ("severity", "critical")]


def alerts_page(name, state):
    pending, firing = (1, 0) if state == "PENDING" else (0, 1)
    color = "#ffc107" if state == "PENDING" else "#dc3545"
    since = "2026-11-03T11:20:15Z"
    b = [text(18, 80, "Alerts", 22),
         f'<rect x="18" y="96" width="18" height="18" fill="#fff" stroke="#888"/>' + text(42, 110, "Inactive (0)", 13),
         f'<rect x="150" y="96" width="18" height="18" fill="#0d6efd"/>' + text(174, 110, f"Pending ({pending})", 13),
         f'<rect x="290" y="96" width="18" height="18" fill="#0d6efd"/>' + text(314, 110, f"Firing ({firing})", 13),
         text(18, 146, "/etc/prometheus/netology-test.yml > netology-test", 14, "#495057"),
         f'<rect x="18" y="158" width="964" height="38" fill="{color}" opacity="0.25"/>',
         text(30, 182, "InstanceDown (1 active)", 14, bold=True),
         f'<rect x="18" y="196" width="964" height="128" fill="#f8f9fa" stroke="#dee2e6"/>']
    rule = ["name: InstanceDown", "expr: up == 0", "for: 1m", "labels:", "  severity: critical"]
    for i, line in enumerate(rule):
        b.append(text(30, 216 + i * 18, line, 12, font=MONO))
    b.append(f'<rect x="18" y="336" width="964" height="28" fill="#f1f3f5"/>')
    for x, h in [(26, "Labels"), (660, "State"), (770, "Active Since"), (930, "Value")]:
        b.append(text(x, 355, h, 13, bold=True))
    x = 26
    for k, v in LABELS:
        s = f"{k}={v}"
        wdt = 12 + 7 * len(s)
        b.append(f'<rect x="{x}" y="372" width="{wdt}" height="20" rx="4" fill="#6c757d"/>' + text(x + 6, 386, s, 12, "#fff"))
        x += wdt + 6
    b.append(badge(660, 387, state, color))
    b.append(text(770, 386, since, 13))
    b.append(text(930, 386, "0", 13))
    save(name, f"Учебный пример: Prometheus Alerts — {state}", "\n".join(b), 450, prom_header("alerts"))


alerts_page("01-prometheus-alert-pending.svg", "PENDING")
alerts_page("02-prometheus-alert-firing.svg", "FIRING")

am_header = ('<rect width="1000" height="44" fill="#343a40"/>'
             + text(18, 28, "Alertmanager", 17, "#fff", bold=True)
             + text(150, 28, "Alerts    Silences    Status    Help", 14, "#ccc")
             + text(982, 28, "127.0.0.1:9093/#/alerts", 12, "#999", anchor="end"))
b = [text(18, 76, "Filter    Group", 14, "#495057"),
     '<rect x="18" y="88" width="700" height="32" fill="#fff" stroke="#ced4da"/>',
     text(28, 109, "Custom matcher, e.g. env=\"production\"", 13, "#adb5bd"),
     '<rect x="730" y="88" width="120" height="32" rx="4" fill="#0d6efd"/>' + text(790, 109, "+ New Silence", 13, "#fff", anchor="middle"),
     text(18, 156, "Receiver: All     ☐ Silenced     ☐ Inhibited", 13, "#495057"),
     '<rect x="18" y="172" width="964" height="36" fill="#e9ecef"/>',
     text(30, 195, "alertname=\"InstanceDown\"", 14, bold=True), text(260, 195, "+   1 alert", 13, "#495057"),
     '<rect x="18" y="208" width="964" height="84" fill="#fff" stroke="#dee2e6"/>',
     text(30, 232, "11:20:15, 2026-11-03 (UTC)", 13, "#495057"),
     '<rect x="250" y="217" width="40" height="22" rx="3" fill="#fff" stroke="#6c757d"/>' + text(270, 233, "Info", 12, anchor="middle"),
     '<rect x="296" y="217" width="56" height="22" rx="3" fill="#fff" stroke="#6c757d"/>' + text(324, 233, "Source", 12, anchor="middle"),
     '<rect x="358" y="217" width="58" height="22" rx="3" fill="#fff" stroke="#6c757d"/>' + text(387, 233, "Silence", 12, anchor="middle")]
x = 30
for k, v in LABELS[1:]:
    s = f"{k}=\"{v}\""
    wdt = 12 + 7 * len(s)
    b.append(f'<rect x="{x}" y="252" width="{wdt}" height="22" rx="4" fill="#17a2b8"/>' + text(x + 6, 268, s, 12, "#fff"))
    x += wdt + 6
save("03-alertmanager-alert.svg", "Учебный пример: Alertmanager — активное оповещение", "\n".join(b), 340, am_header)

browser = ('<rect width="1000" height="40" fill="#dee1e6"/>'
           '<rect x="80" y="8" width="840" height="24" rx="12" fill="#fff"/>'
           + text(100, 25, "127.0.0.1:9323/metrics", 13, "#202124")
           + '<circle cx="18" cy="20" r="6" fill="#ff5f56"/><circle cx="36" cy="20" r="6" fill="#ffbd2e"/><circle cx="54" cy="20" r="6" fill="#27c93f"/>')
metrics = """# HELP builder_builds_failed_total Number of failed image builds
# TYPE builder_builds_failed_total counter
builder_builds_failed_total{reason="build_canceled"} 0
# HELP engine_daemon_container_actions_seconds The number of seconds it takes to process each container action
# TYPE engine_daemon_container_actions_seconds histogram
engine_daemon_container_actions_seconds_count{action="start"} 1
# HELP engine_daemon_container_states_containers The count of containers in various states
# TYPE engine_daemon_container_states_containers gauge
engine_daemon_container_states_containers{state="paused"} 0
engine_daemon_container_states_containers{state="running"} 1
engine_daemon_container_states_containers{state="stopped"} 0
# HELP engine_daemon_engine_cpus_cpus The number of cpus that the host system of the engine has
# TYPE engine_daemon_engine_cpus_cpus gauge
engine_daemon_engine_cpus_cpus 2
# HELP engine_daemon_engine_memory_bytes The number of bytes of memory that the host system of the engine has
# TYPE engine_daemon_engine_memory_bytes gauge
engine_daemon_engine_memory_bytes 2.07800832e+09
# HELP engine_daemon_events_total The number of events logged
# TYPE engine_daemon_events_total counter
engine_daemon_events_total 4""".splitlines()
b = [text(14, 64 + i * 17, line, 12, "#202124", MONO) for i, line in enumerate(metrics)]
save("04-docker-metrics-endpoint.svg", "Учебный пример: эндпоинт метрик Docker", "\n".join(b), 64 + len(metrics) * 17 + 44, browser)

b = [text(18, 80, "Targets", 22)]
y = 112
for job, rows in [("docker", [("9323", "2.104s ago", "4.913ms")]),
                  ("prometheus", [("9090", "3.412s ago", "6.218ms"), ("9100", "7.905s ago", "21.774ms")])]:
    b.append(text(18, y, f"{job} ({len(rows)}/{len(rows)} up)", 16, bold=True))
    b.append(f'<rect x="18" y="{y + 12}" width="964" height="30" fill="#f1f3f5"/>')
    for x, h in [(26, "Endpoint"), (300, "State"), (380, "Labels"), (720, "Last Scrape"), (850, "Scrape Duration")]:
        b.append(text(x, y + 32, h, 13, bold=True))
    y += 68
    for port, ago, dur in rows:
        b += [f'<line x1="18" y1="{y - 22}" x2="982" y2="{y - 22}" stroke="#dee2e6"/>',
              text(26, y, f"http://localhost:{port}/metrics", 13, "#0d6efd"), badge(300, y, "UP", "#198754", 38),
              text(380, y, f'instance="localhost:{port}"  job="{job}"', 12, font=MONO),
              text(720, y, ago, 13), text(850, y, dur, 13)]
        y += 40
    y += 24
save("05-prometheus-targets.svg", "Учебный пример: Status > Targets с Docker", "\n".join(b), y + 30, prom_header("targets"))
print("ok")
