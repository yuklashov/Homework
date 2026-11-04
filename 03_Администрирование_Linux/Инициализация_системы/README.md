# Инициализация системы. Systemd, init-v — Юклашов Александр

Выполнено самостоятельно. Основа — реальное выполнение 3 декабря 2025 в ВМ Ubuntu (VirtualBox): [Google Doc](https://docs.google.com/document/d/1WuKuijYW8vpx0gaXQTU4uP-Dwzz4zfQIlMr7xoV9EWI/edit), [DOCX](Инициализация%20системы.%20Systemd,%20init-v.docx). 3 ноября 2026 сверено с актуальным условием ([Задание.md](Задание.md)). Снимки исторические. Ответы на задания 1, 2 и 4 в документе были только снимками — текст добавлен по ним.

Снимок `systemd-analyze blame` содержит UUID дисков ВМ: полный хранится локально, в GitHub опубликована копия с закрытыми UUID.

## Задание 1. systemd-analyze blame

![systemd-analyze blame](evidence/1-blame.png)

Дольше всего загружались:
- `NetworkManager-wait-online.service` — 2,258 с: ждёт, пока сеть поднимется, и задерживает только юниты, которым нужна `network-online.target`;
- `plymouth-quit-wait.service` — 2,145 с: ожидание завершения заставки загрузки;
- `dev-rfkill.device` — 1,754 с, затем около 1,7 с — устройства дисков и CD-ROM ВМ (`dev-sda`, `dev-sr0`, гостевые дополнения VBox).

Время в blame — это длительность запуска каждого юнита, а не вклад в общую загрузку: юниты стартуют параллельно. Критический путь показывает `systemd-analyze critical-chain`.

## Задание 2. Ошибки ядра со вчерашнего дня

```bash
journalctl -k -S yesterday -p 3     # -k ядро, -S/--since yesterday, -p 3 = err и серьёзнее
```

![journalctl](evidence/2-journalctl-kernel.png)

На снимке видно и типичную ошибку синтаксиса: `-S=yesterday` не работает («Failed to parse timestamp»). Правильно — через пробел или `--since=yesterday`. Аналог без journald: `dmesg --level=err,crit,alert,emerg`, но без фильтра по дате.

## Задание 3. loginctl user-status

![loginctl user-status](evidence/3-loginctl.png)

`loginctl` — клиент systemd-logind, службы учёта входов в систему. `loginctl user-status` показывает для пользователя (здесь aleks, UID 1000):
- время входа и состояние (active);
- список сессий;
- Linger: продолжают ли работать пользовательские службы после выхода;
- дерево cgroup `user-1000.slice`: сессии и `user@1000.service` со всеми запущенными процессами.

Утилита нужна, чтобы видеть, кто и как вошёл, завершать сессии (`terminate-session`, `kill-user`) и включать linger (`enable-linger`) для служб, которые должны работать без входа пользователя.

## Задание 4. Службы, которые не запустились

```bash
systemctl --failed                       # то же: systemctl list-units --state=failed
```

![systemctl --failed](evidence/4-systemctl-failed.png) ![list-units --state=failed](evidence/4-list-units-failed.png)

Таких служб нет: «0 loaded units listed». Если бы были, причину смотрели бы так: `systemctl status <юнит>` и `journalctl -u <юнит> -b`. Сломанную конфигурацию из примечания к условию не моделировали: там предлагается сервер «JX», видимо nginx, с удалённой фигурной скобкой в конфиге.

## Задание 5* Отмонтирование через systemd

Да. Каждая точка монтирования в systemd — юнит `.mount`, имя которого получается из пути: `/mnt/data` → `mnt-data.mount`, а `systemd-escape -p --suffix=mount /mnt/data` выводит это имя.

```bash
sudo systemctl stop mnt-data.mount     # то же, что umount /mnt/data
sudo systemd-umount /mnt/data          # отдельная утилита для того же
```

Если на точку монтирования завязаны другие юниты (`Requires=`/`BindsTo=`), systemd остановит и их. Это преимущество перед простым `umount`.
