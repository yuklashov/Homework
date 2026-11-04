#!/usr/bin/env python3
"""Synchronize the ispmanager support autoresponder with Moscow working hours."""
from datetime import datetime
from zoneinfo import ZoneInfo
import argparse
import json
import subprocess

MAILBOX = 'support@learn.selectads.ru'
BODY = ('Здравствуйте! Ваше письмо получено.\n'
        'Поддержка SelectAds Learn работает пн–пт с 10:00 до 19:00 МСК.\n'
        'Мы ответим в ближайшее рабочее время.\n')


def outside_hours(now):
    return now.weekday() >= 5 or not 10 <= now.hour < 19


def api(**params):
    command = ['/usr/local/mgr5/sbin/mgrctl', '-m', 'ispmgr', '-o', 'json',
               'email.responder', 'elid=' + MAILBOX]
    command.extend(k + '=' + v for k, v in params.items())
    result = subprocess.run(command, capture_output=True, text=True, timeout=30, check=True)
    doc = json.loads(result.stdout).get('doc', {})
    if doc.get('error') or doc.get('$func') == 'nolicense.license':
        raise RuntimeError('ispmanager did not confirm autoresponder settings')
    return doc


def value(doc, name):
    return doc.get(name, {}).get('$', '')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true', help='Read and compare without making changes')
    args = parser.parse_args()
    desired = 'on' if outside_hours(datetime.now(ZoneInfo('Europe/Moscow'))) else 'off'
    before = api()
    if args.check:
        print(json.dumps({'expected_enabled': desired, 'actual_enabled': value(before, 'arenable')}, ensure_ascii=False))
        return
    fields = {'arfrom': MAILBOX, 'arsubj': 'Письмо получено — поддержка SelectAds Learn',
              'arbody': BODY, 'arenable': desired}
    if any(value(before, key).replace('\r\n', '\n').strip() != val.strip() for key, val in fields.items()):
        api(sok='ok', **fields)
    after = api()
    if value(after, 'arenable') != desired or value(after, 'arbody').strip() != BODY.strip():
        raise RuntimeError('Autoresponder readback does not match required state')
    print(json.dumps({'enabled': desired, 'timezone': 'Europe/Moscow'}, ensure_ascii=False))


if __name__ == '__main__':
    main()
