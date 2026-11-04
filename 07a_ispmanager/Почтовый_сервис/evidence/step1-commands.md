# Шаг 1 — реальный стенд netology-mail-lab, 28 октября 2026

Сервер: Yandex Cloud, Ubuntu 22.04, ispmanager 6 (6.152.3), лицензия Trial до 2026-11-11.

1. ispmanager-lite установлен официальным `install.sh --silent --release stable ispmanager-lite` (≈ 13 мин).
2. В «Конфигурация ПО» → «Почтовый сервер (SMTP/POP3/IMAP)» к Exim, Dovecot, OpenDKIM, RoundCube, sieve добавлены SpamAssassin и ClamAV (форма панели, вызвана через `mgrctl -m ispmgr feature.edit elid=email package_spamassassin=on package_clamav=on`).
   - Зеркало ClamAV от ispmanager (packages.microsoft.com/clamav) отдавало daily 28166 при объявленной 28167, freshclam отклонял базу. Базы скачаны с того же зеркала, проверены `sigtool --info` (Verification OK) и положены в /var/lib/clamav; clamav-daemon запущен.
3. Почтовый домен `yuklashov-lab.ru` (владелец www-root, DKIM 2048 селектор `dkim`, DMARC, SpamAssassin, антивирус): `mgrctl -m ispmgr emaildomain.edit ... sok=ok`.
4. Ящики `user1@yuklashov-lab.ru`, `user2@yuklashov-lab.ru` (пароли случайные, хранятся вне отчёта).

Скриншот: [step1-konfiguraciya-po.png](step1-konfiguraciya-po.png).
