"""Отрисовка сохранённого вывода стенда (evidence/*.txt) в PNG «окно терминала».

Текст берётся из файла без изменений; меняется только оформление.
Запуск: python3 render_evidence.py evidence/failover-port.txt evidence/failover-port.png "Подпись"
"""
import html
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

src, dst, caption = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
lines = src.read_text(encoding="utf-8").splitlines()


def paint(line: str) -> str:
    esc = html.escape(line)
    if line.startswith("==="):
        return f'<span class="h">{esc}</span>'
    if "$ " in line and line.split("$ ")[0] in {"node1", "node2", "node3"}:
        host, cmd = line.split("$ ", 1)
        return f'<span class="p">{host}$</span> {html.escape(cmd)}'
    if "192.168.104.250" in line:
        return esc.replace("192.168.104.250/24", '<span class="v">192.168.104.250/24</span>')
    if "FAULT" in line or "failed" in line or "returning" in line:
        return f'<span class="e">{esc}</span>'
    if "MASTER" in line or "lima-sflt" in line:
        return f'<span class="ok">{esc}</span>'
    return esc


body = "\n".join(paint(l) for l in lines)
page = f"""<!doctype html><meta charset="utf-8"><style>
body{{margin:0;background:#2b2b2b;font-family:Menlo,monospace}}
.bar{{background:#3c3c3c;color:#ddd;font:13px -apple-system,Helvetica,sans-serif;padding:8px 14px}}
.bar b{{color:#fff}}
pre{{margin:0;padding:14px 16px;color:#e6e6e6;font-size:13px;line-height:1.45}}
.h{{color:#e5c07b}} .p{{color:#61afef;font-weight:bold}} .v{{color:#98c379;font-weight:bold}}
.e{{color:#e06c75}} .ok{{color:#98c379}}
</style><div class="bar"><b>{html.escape(caption)}</b> — реальный вывод, файл {html.escape(src.name)}</div><pre>{body}</pre>"""

with sync_playwright() as p:
    try:
        b = p.chromium.launch()
    except Exception:
        b = p.chromium.launch(channel="chrome")
    pg = b.new_page(viewport={"width": 860, "height": 400}, device_scale_factor=2)
    pg.set_content(page)
    pg.screenshot(path=str(dst), full_page=True)
    b.close()
print(dst)
