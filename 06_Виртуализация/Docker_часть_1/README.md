# Docker — Юклашов Александр Михайлович

Выполнено самостоятельно. Решение переиспользовано: все три задания реально выполнены 26 февраля 2026 на Ubuntu (arm64) — [исходный DOCX](Домашнее%20задание%20к%20занятию%20«Docker.%20Часть%201»-Юклашов%20АМ.docx), [Google Doc](https://docs.google.com/document/d/1wyzOtQTqfpjAdYlx1wgjPRqNl9bdIqLoOILQVhq9AxA/edit). 3 ноября 2026 сверено с актуальным условием ([Задание.md](Задание.md)); снимки ниже — **исторические**, нового запуска не было.

## Задание 1. Docker, post-install, hello-world

Шаги [Linux post-installation](https://docs.docker.com/engine/install/linux-postinstall/) — пользователь в группе `docker`, без sudo:

```bash
sudo groupadd docker          # группа обычно уже создана пакетом
sudo usermod -aG docker $USER
newgrp docker                 # или перелогиниться
docker run hello-world
docker ps -a                  # узнать ID контейнера
docker rm <ID>
```

`hello-world` запущен без sudo, затем контейнер удалён — `docker ps -a` пуст:

![hello-world без sudo](evidence/2026-02-26_01.png)

![Удаление контейнера](evidence/2026-02-26_02.png)

## Задание 2. Apache из Docker Hub на 80 порту

```bash
docker run -d -p 80:80 --name sasha-apache-std httpd
```

![Запуск httpd](evidence/2026-02-26_03.png)

![Приветственная страница It works!](evidence/2026-02-26_04.png)

## Задание 3. Свой образ со страницей с ФИО

[src/Dockerfile](src/Dockerfile) — на основе `httpd`, подменяет `htdocs/index.html` на [src/index.html](src/index.html) с ФИО. Порт 80 должен быть свободен, поэтому контейнер из задания 2 перед запуском останавливается (на снимках этот шаг не виден).

```bash
docker stop sasha-apache-std
docker build -t sasha-apache-fio .
docker run -d -p 80:80 --name apache-final sasha-apache-fio
```

![Сборка и запуск образа](evidence/2026-02-26_05.png)

![Страница с ФИО](evidence/2026-02-26_06.png)

Dockerfile восстановлен по журналу сборки на снимке (шаг `COPY index.html /usr/local/apache2/htdocs/index.html` поверх `httpd:latest`); index.html — по снимку редактора.
