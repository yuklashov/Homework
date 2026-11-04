# Шаги 2–4 — реальный стенд netology-mail-lab, 28 октября 2026

## Шаг 2. Настройки в панели и «у провайдера DNS»
- NAT по инструкции курса: «IP-адреса» → «Настройки NAT», внутренний 10.130.0.10 → внешний 127.0.0.1 (`step2-nat.png`, `step2-ip-adresa.png`).
- SSL: самоподписанный сертификат `mail-yuklashov-lab` (CN yuklashov-lab.ru, SAN mail.yuklashov-lab.ru), включён для почтового домена; IMAPS 993 и SMTPS 465 отдают его (`step2-ssl.png`). Let's Encrypt без публичного домена невозможен.
- Подписи: DKIM (2048, селектор `dkim`), SPF, DMARC — записи в DNS-зоне yuklashov-lab.ru панели (BIND на сервере) (`step2-dns-zapisi.png`). Публичной делегации нет — домен учебный, по инструкции курса для локального теста.
- Скриншоты разделов «Почта» и «Почтовые домены»: `step2-pochta.png`, `step2-pochtovye-domeny.png`.

## Шаг 3. Проверка
Онлайн-инструменты (mail-tester, smtp.bz) недоступны: Yandex Cloud блокирует исходящий TCP 25 ко всем серверам, кроме Яндекс Почты, а у учебного домена нет публичного DNS. По инструкции курса выполнена локальная проверка: `exim4 -bt`, `exim4 -bp`, поиск defer/delay, заголовки письма, оценка SpamAssassin 0.4/5.0, отказ антивируса на EICAR (`step3-proverka-exim.png`, `step3-vyvod-komand.txt`).

## Шаг 4. Фильтры, антивирус, автоответчик
- Фильтры ящика user2 (панель «Почта» → «Сортировка почты»): `reports` — тема содержит «report» → папка Reports; `promo` — отправитель содержит «promo» → папка Promo (`step4-filtry.png`).
- Автоответчик user2: тема «Автоответ: письмо получено» (`step4-avtootvetchik-nastrojka.png`).
- Письма отправлены по SMTP 587 с авторизацией (swaks): user1→user2 «Monthly report October», promo→user2 «Special offer», user1→user2 «Привет из user1», user2→user1, EICAR.
- Результат в Roundcube: Reports и Promo содержат отфильтрованные письма; во «Входящих» user1 — автоответ от user2 (`step4-rc-*.png`).
- Антивирус: ClamAV из пакета ispmanager не стартовал — в clamd.conf включён `FIPSCryptoHashLimits true`, а зеркало не отдаёт `.cvd.sign` (404). Базы проверены `sigtool` (Verification OK), параметр выключен, clamd запущен. Первое письмо с EICAR (08:53) прошло без проверки, пока clamd был остановлен — оно видно во «Входящих» user2; повторное (08:54) отклонено: «this message contains virus (Eicar-Test-Signature)».
