# Производительность системы — Юклашов Александр

Выполнено самостоятельно. Основа — реальное выполнение 9 декабря 2025 в ВМ Ubuntu (aarch64, 2 CPU): [Google Doc](https://docs.google.com/document/d/1TVNt0lKFY3WJH9E0PIL8cq_stpEKIoH1Qm1_aoSmWXU/edit), [DOCX](Домашнее%20задание%20%22Производительность%20системы%22.docx). 3 ноября 2026 сверено с актуальным условием ([Задание.md](Задание.md)). Снимки исторические; в DOCX были только снимки, пояснения добавлены сейчас.

## Задание 1. top: сортировка

Внутри `top`: `Shift+M` — по памяти, `Shift+T` — по времени работы, `Shift+N` — по номеру (PID), `Shift+P` — по нагрузке на CPU. Также можно выбрать поле через `F` или запустить `top -o %MEM`.

| По памяти (%MEM) | По времени (TIME+) |
|---|---|
| ![](evidence/1-top-mem.png) | ![](evidence/1-top-time.png) |
| **По PID** | **По CPU** |
| ![](evidence/1-top-pid.png) | ![](evidence/1-top-cpu.png) |

## Задание 2. atop и atopsar

Общая нагрузка в `atop`, три параметра. В интерактивном режиме `m` сортирует по памяти, `C` — по CPU, `D` — по диску, `N` — по сети. На снимках: сортировка по памяти (MEM), столбцы роста памяти VGROW/RGROW и сортировка по CPU.

![atop, сортировка по памяти](evidence/2-atop-mem.png)

![atop, рост памяти VGROW/RGROW](evidence/2-atop-vgrow.png)

![atop, сортировка по CPU](evidence/2-atop-cpu.png)

Нагрузка за 10 минут — из журнала atop, отрезок 10:26–10:36:

```bash
atopsar -d -b 10:26:16 -e 10:36:16   # диски: busy, чтение/запись, avque, avserv
atopsar -m -b 10:26:16 -e 10:36:16   # память: memtotal, memfree, cached, swap
```

![atopsar -d](evidence/2-atopsar-disk-10min.png)

![atopsar -m](evidence/2-atopsar-mem-10min.png)

Снимок каждые полчаса — в `/etc/default/atop` задать `LOGINTERVAL=1800`, затем `sudo systemctl restart atop`:

![LOGINTERVAL=1800](evidence/2-atop-loginterval.png)

## Задание 3. mpstat -P

```bash
mpstat -P 0     # конкретный процессор (CPU 0)
mpstat -P ALL   # все процессоры и среднее all
```

![mpstat -P 0](evidence/3-mpstat-P0.png) ![mpstat -P ALL](evidence/3-mpstat-ALL.png)

## Задание 4. pidstat

```bash
pidstat -C gnome-shell 1 5      # статистика по имени процесса (-C — фильтр по имени), 5 замеров
pidstat -l -C gnome-shell       # -l — полный путь и аргументы команды
```

![pidstat -l -C sshd](evidence/4-pidstat.png)

Оговорка к снимку: на нём `pidstat -l -C sshd` нашёл только сам себя. В ВМ sshd не был запущен, а `-l` ищет совпадение по всей командной строке, где есть слово «sshd». Ключи выбраны верно, но для наглядной статистики нужно имя работающего процесса — например, gnome-shell, как выше. Нового снимка нет.

## Задание 5* (необязательное)

Не выполнялось.
