#!/usr/bin/env python3
"""Fills the course report template with verified facts and real panel screenshots.

Run with a venv that has python-docx and Pillow:
  python build_report.py <out.docx>
No credentials or operator addresses are read or written. Screenshots come from ../evidence/.
"""
import copy
import sys
from pathlib import Path

from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
EV = ROOT / "evidence"
TEMPLATE = ROOT / "source_docs" / "Шаблон_Проектная_работа.docx"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "Отчёт_Юклашов_итоговый_ISPM.docx"
TMP = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("/tmp/report_img")
TMP.mkdir(parents=True, exist_ok=True)

BULLET, NUMBER = 900, 901


def prepare_numbering(doc):
    root = doc.part.numbering_part.element
    first_num = root.find(qn("w:num"))

    def abstract(aid, fmt, text):
        el = OxmlElement("w:abstractNum")
        el.set(qn("w:abstractNumId"), str(aid))
        lvl = OxmlElement("w:lvl")
        lvl.set(qn("w:ilvl"), "0")
        for tag, val in (("w:start", "1"), ("w:numFmt", fmt), ("w:lvlText", text), ("w:lvlJc", "left")):
            e = OxmlElement(tag)
            e.set(qn("w:val"), val)
            lvl.append(e)
        ppr = OxmlElement("w:pPr")
        ind = OxmlElement("w:ind")
        ind.set(qn("w:left"), "454")
        ind.set(qn("w:hanging"), "284")
        ppr.append(ind)
        lvl.append(ppr)
        el.append(lvl)
        if first_num is not None:
            first_num.addprevious(el)
        else:
            root.append(el)

    abstract(aid=BULLET, fmt="bullet", text="•")
    abstract(aid=NUMBER, fmt="decimal", text="%1.")
    for nid in (BULLET, NUMBER):
        num = OxmlElement("w:num")
        num.set(qn("w:numId"), str(nid))
        a = OxmlElement("w:abstractNumId")
        a.set(qn("w:val"), str(nid))
        num.append(a)
        root.append(num)


def clear(cell):
    for p in cell.paragraphs[1:]:
        p._p.getparent().remove(p._p)
    first = cell.paragraphs[0]
    for r in list(first.runs):
        r._r.getparent().remove(r._r)
    return first


def fmt(p, before=0, after=4, align=None, keep=False):
    p.paragraph_format.space_before = Pt(before)
    p.paragraph_format.space_after = Pt(after)
    if align is not None:
        p.alignment = align
    if keep:
        p.paragraph_format.keep_with_next = True


def runs(p, text, size=None):
    """**bold** markup inside text."""
    parts = text.split("**")
    for i, part in enumerate(parts):
        if not part:
            continue
        r = p.add_run(part)
        r.bold = (i % 2 == 1) or None
        if size:
            r.font.size = Pt(size)


class Writer:
    def __init__(self, cell):
        self.cell = cell
        self.first = clear(cell)
        self.used = False

    def _new(self):
        if not self.used:
            self.used = True
            return self.first
        return self.cell.add_paragraph()

    def par(self, text, after=4, before=0, keep=False):
        p = self._new()
        runs(p, text)
        fmt(p, before, after, keep=keep)
        return p

    def item(self, text, num_id, after=2):
        p = self._new()
        runs(p, text)
        fmt(p, 0, after)
        ppr = p._p.get_or_add_pPr()
        numpr = OxmlElement("w:numPr")
        il = OxmlElement("w:ilvl")
        il.set(qn("w:val"), "0")
        ni = OxmlElement("w:numId")
        ni.set(qn("w:val"), str(num_id))
        numpr.append(il)
        numpr.append(ni)
        ppr.append(numpr)
        return p

    def bullets(self, items):
        for t in items:
            self.item(t, BULLET)

    def steps(self, items):
        for t in items:
            self.item(t, NUMBER, after=3)


def shade(cell, fill):
    tcpr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), fill)
    tcpr.append(shd)


def security_table(w, rows, widths):
    t = w.cell.add_table(rows=1 + len(rows), cols=3)
    t.style = "Table Grid"
    t.autofit = False
    head = ("Мера", "Настройка (проверено на сервере)", "Зачем")
    for i, row in enumerate([head] + rows):
        for j, text in enumerate(row):
            c = t.rows[i].cells[j]
            c.width = Cm(widths[j])
            p = c.paragraphs[0]
            runs(p, ("**%s**" % text) if i == 0 else text, size=8.5)
            fmt(p, 1, 1)
            if i == 0:
                shade(c, "D9D9D9")
    return t


def crop(src, box, name):
    im = Image.open(EV / src).convert("RGB")
    out = TMP / name
    im.crop(box).save(out)
    return out


def stack(parts, name, gap=8):
    ims = [Image.open(p).convert("RGB") for p in parts]
    w = max(i.width for i in ims)
    h = sum(i.height for i in ims) + gap * (len(ims) - 1)
    canvas = Image.new("RGB", (w, h), (255, 255, 255))
    y = 0
    for im in ims:
        canvas.paste(im, (0, y))
        y += im.height + gap
    out = TMP / name
    canvas.save(out)
    return out


def figure(w, path, caption, width_cm=15.3):
    p = w.cell.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.keep_with_next = True
    p.paragraph_format.space_before = Pt(6)
    p.paragraph_format.space_after = Pt(2)
    p.add_run().add_picture(str(path), width=Cm(width_cm))
    c = w.cell.add_paragraph()
    cap_style = next((st for st in w.cell.part.document.styles if st.name == "Caption"), None)
    if cap_style is not None:
        c.style = cap_style
    runs(c, caption, size=8.5)
    c.alignment = WD_ALIGN_PARAGRAPH.CENTER
    c.paragraph_format.space_after = Pt(6)


def main():
    doc = Document(str(TEMPLATE))
    prepare_numbering(doc)

    # byline under the title
    title = doc.paragraphs[0]
    by = copy.deepcopy(title._p)
    title._p.addnext(by)
    from docx.text.paragraph import Paragraph
    bp = Paragraph(by, title._parent)
    for r in list(bp.runs):
        r._r.getparent().remove(r._r)
    run = bp.add_run("Выполнил: Александр Юклашов, группа SYS-62. Проект: образовательный портал SelectAds Learn "
                     "(learn.selectads.ru), 30 октября 2026. Данные для доступа в отчёт не включены.")
    run.font.size = Pt(9)
    run.bold = False
    bp.alignment = WD_ALIGN_PARAGRAPH.LEFT

    t = doc.tables
    content = [tb.rows[-1].cells[0] for tb in t]
    # remove the template hint row of section 4
    hint = t[3].rows[1]._tr
    hint.getparent().remove(hint)

    # 1. infrastructure ---------------------------------------------------------
    w = Writer(content[0])
    w.par("Заказчику развёрнут образовательный портал для онлайн-курсов на одном сервере Yandex Cloud: 2 vCPU, 4 ГБ RAM, "
          "диск 20 ГБ, Ubuntu 22.04 LTS, статический публичный IP-адрес. Сервером управляет панель ispmanager 6 Lite "
          "(пробная лицензия до 11.11.2026). Сервер описан кодом (Terraform и cloud-init), поэтому его можно поднять заново.")
    w.bullets([
        "**Домен.** learn.selectads.ru — поддомен домена selectads.ru (DNS у Beget); основной сайт заказчика не затронут. "
        "A-записи learn и mail.learn указывают на сервер, MX — на mail.learn.selectads.ru; настроены SPF, DKIM (2048 бит), "
        "DMARC (p=none) и обратная запись PTR адреса сервера.",
        "**Сайт.** WordPress 7.1.4 с бесплатным плагином курсов LearnPress 4.4.12 и темой Twenty Twenty-Five, интерфейс на русском. "
        "Стек: Nginx + PHP-FPM 8.1, MySQL 8.0. Регистрация встроенная в WordPress: пользователь получает "
        "с noreply@ письмо со ссылкой подтверждения и установки пароля; до подтверждения вход закрыт (проверено). "
        "Преподаватель рассылает уведомления учащимся из консоли сайта (раздел «Уведомления курса»): письмо уходит с noreply@ "
        "всем, кто подтвердил почту.",
        "**Почта.** Exim, Dovecot и OpenDKIM; почтовый домен learn.selectads.ru, ящики support@ (автоответчик вне часов "
        "пн–пт 10:00–19:00 МСК) и noreply@ (письма сайта). SMTP и IMAP защищены TLS (SMTP — TLS 1.3).",
        "**Сертификаты.** Let's Encrypt для learn.selectads.ru и mail.learn.selectads.ru, действуют до 28.01.2027; "
        "HTTP перенаправляется на HTTPS, включён HSTS.",
        "**Резервные копии.** Средствами ispmanager: полная копия по воскресеньям в 03:00, разностная ежедневно с понедельника "
        "по субботу в 03:00, хранятся 7 полных и 7 ежедневных; на сервере копии лежат в /var/backup. "
        "Копия вне сервера скачана на компьютер администратора с проверкой контрольной суммы.",
    ])
    w.par("**Ограничения, о которых заказчику нужно знать.**", before=4, after=2, keep=True)
    w.bullets([
        "Yandex Cloud закрывает исходящий порт 25 для всех адресатов, кроме Яндекс Почты, поэтому проверка mail-tester и "
        "доставка в Gmail недоступны; исключение согласовано с координатором курса. Письма проверены на личном ящике Яндекса: "
        "три ранних искусственных тестовых письма с noreply@ попали в «Спам», а письмо подтверждения регистрации, уведомление "
        "преподавателя и автоответ support@ пришли во «Входящие».",
        "Сайт открывается из российских сетей; из-за рубежа и из некоторых домашних сетей соединение с сервером не "
        "устанавливается (пакеты не доходят до сервера, причина вне сервера не установлена). Chrome может показать "
        "предупреждение Safe Browsing для нового домена; запрос на пересмотр в Google подан.",
        "Веб-клиент для почты (Roundcube) не установлен; доступ к ящикам по IMAP закрыт брандмауэром, как требует условие "
        "(открыты только 25, 80, 443).",
        "Сертификаты выпущены проверкой DNS-записью у Beget, поэтому автоматически продлеваться не будут; "
        "продление — вручную до 28.01.2027 (см. инструкцию, шаг 5).",
    ])

    # 2. CMS ----------------------------------------------------------------------
    w = Writer(content[1])
    w.par("Выбран WordPress, потому что это самая распространённая CMS: специалиста для поддержки найти легко, а "
          "ispmanager устанавливает и обновляет её штатно (раздел «WordPress» показывает актуальность ядра, темы и плагинов). "
          "Для курсов есть бесплатные плагины; взят LearnPress: каталог курсов, личный кабинет студента, запись на курс — "
          "без доплат за расширения.")
    w.bullets([
        "Регистрация с подтверждением адреса встроена в WordPress: ссылка на установку пароля приходит письмом с noreply@, "
        "платные модули верификации не нужны; уведомления уходят через почту собственного сервера.",
        "Все данные находятся на сервере заказчика и входят в резервные копии панели.",
        "Минусы: плагины и темы требуют регулярных обновлений, поэтому включены лимит запросов, Fail2ban и проверка файлов антивирусом.",
    ])
    w.par("**Альтернативы.** Moodle функциональнее, но тяжелее в обслуживании и избыточен для первого запуска; конструкторы сайтов "
          "проще, но данные студентов хранятся у стороннего сервиса.", before=3, after=0)

    # 3. security -----------------------------------------------------------------
    w = Writer(content[2])
    w.par("Меры настроены на реальном сервере и проверены; значения взяты из панели и с сервера.", after=4)
    rows = [
        ("Брандмауэр", "Два слоя: группа безопасности облака и брандмауэр ispmanager (17 правил). Открыты 25, 80, 443; SSH (порт 2222) и "
         "панель (1500) — только с IP администратора; закрыты 21, 53, 110, 143, 465, 587, 993, 995, 1501, 3306, 33060. "
         "Проверка снаружи: порт 2222 недоступен с узлов в РФ, Нидерландах и США.",
         "Минимум открытых сервисов; второй слой на случай ошибки в первом"),
        ("SSH и доступ", "Нестандартный порт 2222, вход только по ключу (пароли отключены), отдельный администратор панели, "
         "в работе не используется root.", "Нет паролей для подбора, меньше автоматических попыток"),
        ("Fail2ban", "Защиты sshd, exim-isp (почта), dovecot и ispmanager-auth (панель): 5 неудач за 10 минут — блокировка на 1 час.",
         "Блокировка подбора паролей к SSH, почте и панели"),
        ("Защита от DDoS", "Лимит 15 запросов/с с одного IP, всплеск 30, ответ 429. Тест: 120 запросов за 3,7 с — принято 56, отклонено 64.",
         "Защита от HTTP-флуда одного источника; от объёмных атак нужна защита провайдера"),
        ("Антивирус", "ClamAV: сканирование файлов сайта — 6089 файлов, заражённых 0. Базы сигнатур загружены вручную (штатный CDN недоступен).",
         "Обнаружение заражённых файлов и загрузок"),
        ("SSL/TLS", "Let's Encrypt для сайта и почтового хоста, редирект на HTTPS, HSTS, TLS для SMTP и IMAP (SMTP — TLS 1.3).",
         "Шифрование паролей студентов и почты"),
        ("Почтовая репутация", "SPF, DKIM, DMARC, PTR, имя почтового хоста совпадает с HELO. Подтверждение адреса при регистрации.",
         "Письма портала доходят во «Входящие»; нельзя войти по чужому адресу"),
        ("Резервные копии", "Копии по расписанию, проверено восстановление файла и базы; копия вне сервера с контрольной суммой.",
         "Восстановление после сбоя или потери диска"),
    ]
    security_table(w, [list(r) for r in rows], widths=(2.7, 8.2, 4.6))
    spacer = w.cell.add_paragraph()
    fmt(spacer, 0, 0)

    # 4. restore instruction --------------------------------------------------------
    w = Writer(content[3])
    w.par("На сервере learn.selectads.ru работают сайт онлайн-школы на WordPress и почта. Резервные копии делает панель ispmanager: "
          "полная по воскресеньям, разностная ежедневно в 03:00, хранятся 7 + 7. Они лежат на самом сервере в /var/backup, "
          "а ещё одна полная копия вне сервера хранится у администратора (его компьютер; обновлять раз в неделю).")
    w.par("**Что делать, если сервер упал:**", before=3, after=2, keep=True)
    w.steps([
        "В консоли Yandex Cloud проверьте виртуальную машину netology-portal. Если она остановлена — запустите; если потеряна — "
        "создайте новую из кода (Terraform), установите ispmanager и лицензию.",
        "Войдите в панель (https://адрес-сервера:1500, только с разрешённого IP-адреса). Если IP администратора изменился, "
        "сначала разрешите новый адрес в группе безопасности облака и в разделе «Брандмауэр».",
        "На новом сервере скопируйте каталог копий из внешнего хранилища в /var/backup, откройте «Резервные копии» → «Сканировать» "
        "и выберите дату: сначала последнюю полную (воскресную), затем свежую ежедневную копию.",
        "Восстановите пользователя portal: сайт, базу данных, почтовый домен и ящики. Панель не перезаписывает базу, которую уже "
        "использует сайт; тогда распакуйте дамп из архива (файл .system/db.mysql.….sql.gz) и загрузите его в базу командой mysql.",
        "Если IP-адрес сервера изменился, обновите у регистратора (Beget) A-записи learn и mail.learn; MX менять не нужно. "
        "Затем перевыпустите сертификаты Let's Encrypt (проверка домена выполняется записью TXT в DNS) и обновите PTR.",
        "Проверьте: сайт открывается по HTTPS, вход в WordPress работает, письмо с noreply@ пришло, автоответ support@ пришёл.",
    ])
    w.par("**Риски и проверки.** Копии на самом сервере пропадут вместе с ним — храните свежую копию отдельно. "
          "Восстановление на чистом сервере целиком не проверялось: проверены файл и база на рабочем сервере, поэтому раз в месяц "
          "делайте пробное восстановление и сверяйте дату последней успешной копии. Плановые копии идут только при включённом сервере.",
          before=3, after=0)

    # 5. screenshots -----------------------------------------------------------------
    w = Writer(content[4])
    w.par("Снимки сделаны 30.10.2026 с реального сервера. Розовым закрыты поля ввода панели (поиск, пароль); адреса администратора на снимках отсутствуют.", after=2)
    shots = []
    shots.append((crop("panel-wordpress.png", (0, 0, 1440, 500), "s1.png"),
                  "Рис. 1. Панель ispmanager, раздел «WordPress»: сайт learn.selectads.ru, WordPress 7.1.4, тема, плагин LearnPress."))
    shots.append((crop("mail-certificates-current.png", (0, 0, 1440, 330), "s2.png"),
                  "Рис. 2. SSL-сертификат Let's Encrypt learn.selectads.ru_le1 до 28.01.2027, используется сайтом и почтой."))
    shots.append((crop("mailboxes-current.png", (0, 0, 1440, 370), "s3.png"),
                  "Рис. 3. Почтовые ящики support@ и noreply@ почтового домена learn.selectads.ru."))
    shots.append((crop("firewall-panel.png", (250, 90, 1370, 1100), "s4.png"),
                  "Рис. 4. Брандмауэр панели (17 правил): 25, 80, 443 разрешены всем; 2222 и 1500 — только администратору; служебные порты закрыты."))
    heights = {"sshd": 310, "exim4": 400, "dovecot": 310}
    f = [crop(n, (240, 40, 1380, heights[n.split("-")[-1][:-4]]), "f_%d.png" % i)
         for i, n in enumerate(("fail2ban-rules-sshd.png", "fail2ban-rules-exim4.png", "fail2ban-rules-dovecot.png"))]
    shots.append((stack(f, "s5.png"),
                  "Рис. 5. Fail2ban в панели: защиты sshd, exim-isp и dovecot включены (защита панели ispmanager-auth подключена на сервере)."))
    shots.append((crop("backup-schedule.png", (0, 0, 1440, 680), "s6.png"),
                  "Рис. 6. Резервные копии: расписание — полная копия по воскресеньям, разностная ежедневно, 03:00."))
    shots.append((crop("backup-list.png", (0, 0, 1440, 360), "s7.png"),
                  "Рис. 7. Список резервных копий: копия 2026-10-30, 58,72 МБ."))
    autoreply = EV / "autoreply-inbox.png"
    if autoreply.exists():
        shots.append((autoreply, "Рис. 8. Автоответ support@ во «Входящих» Яндекс Почты на письмо с личного ящика."))
    else:
        shots.append((crop("login-before-confirm.png", (0, 0, 1000, 640), "s8.png"),
                      "Рис. 8. Попытка входа до подтверждения почты отклонена: «Сначала подтвердите почту по ссылке из письма»."))
    widths = {3: 12.8, 4: 11.8}  # tall screenshots (firewall, Fail2ban) are narrower so they share a page
    for i, (path, cap) in enumerate(shots):
        figure(w, path, cap, width_cm=widths.get(i, 15.3))

    cp = doc.core_properties
    cp.author = "Александр Юклашов"
    cp.last_modified_by = "Александр Юклашов"
    cp.title = "Отчёт по проектной работе «Построение инфраструктуры под ключ»"
    OUT.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(OUT))
    print("saved", OUT)


if __name__ == "__main__":
    main()
