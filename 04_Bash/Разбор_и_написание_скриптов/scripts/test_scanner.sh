#!/usr/bin/env bash
# Локальный тест scanner.sh без root и сети: arping — заглушка, интерфейс — временный каталог.
# Проверка root отключается только в тестовой копии; в scanner.sh она остаётся.
set -u

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/bin" "$work/net/eth-test"
cat > "$work/bin/arping" <<'EOF'
#!/usr/bin/env bash
ip="${@: -1}"
echo "$ip" >> "$ARPING_LOG"
[[ "$ip" == "10.0.2.2" ]]
EOF
chmod +x "$work/bin/arping"
sed 's/^check_root$/: check_root отключена в тесте/' "$here/scanner.sh" > "$work/scanner.sh"

failures=0

run() {
    # run <описание> <ожидаемый код> <ожидаемое число arping> <ожидаемый фрагмент вывода> <аргументы...>
    local title="$1" want_rc="$2" want_calls="$3" want_text="$4"
    shift 4
    : > "$work/arping.log"
    out="$(ARPING_LOG="$work/arping.log" SCANNER_NET_DIR="$work/net" PATH="$work/bin:$PATH" \
        bash "$work/scanner.sh" "$@" 2>&1)"
    rc=$?
    calls=$(wc -l < "$work/arping.log" | tr -d ' ')
    if [[ "$rc" == "$want_rc" && "$calls" == "$want_calls" && "$out" == *"$want_text"* ]]; then
        echo "[OK]   $title — код $rc, arping вызван $calls раз"
    else
        echo "[FAIL] $title — код $rc (ожидался $want_rc), arping $calls (ожидалось $want_calls), нужен текст «$want_text»"
        failures=$((failures + 1))
    fi
    echo "$out" | grep -E 'Ошибка|Использование|Начинаю|Хост обнаружен' | head -n 2 | sed 's/^/       /'
}

out="$(bash "$here/scanner.sh" 10.0 eth-test 2>&1)"
if [[ "$EUID" -ne 0 && "$out" == *"правами root"* ]]; then
    echo "[OK]   Запуск без root (оригинальный скрипт) — уведомление выведено"
    echo "       $out"
else
    echo "[FAIL] Запуск без root — нет уведомления"
    failures=$((failures + 1))
fi

run "PREFIX + INTERFACE: вся сеть 255×255" 0 65025 "сети 10.0.1...255.1...255" 10.0 eth-test
run "PREFIX + INTERFACE + SUBNET: одна подсеть" 0 255 "сети 10.0.2...2.1...255" 10.0 eth-test 2
run "PREFIX + INTERFACE + SUBNET + HOST: один адрес" 0 1 "сети 10.0.2...2.15...15" 10.0 eth-test 2 15
run "Найденный хост отмечается" 0 1 "Хост обнаружен: 10.0.2.2" 10.0 eth-test 2 2
run "SUBNET «08» — десятичное 8, не восьмеричное" 0 255 "сети 10.0.8...8" 10.0 eth-test 08
run "Без аргументов — подсказка" 1 0 "Использование"
run "PREFIX 10.300 — отказ" 1 0 "Второй октет PREFIX должен быть в диапазоне" 10.300 eth-test
run "PREFIX из трёх октетов — отказ" 1 0 "формате XXX.XXX" 10.0.1 eth-test
run "Несуществующий интерфейс — отказ" 1 0 "интерфейс nope0 не найден" 10.0 nope0
run "SUBNET abc — отказ" 1 0 "SUBNET должен быть числом" 10.0 eth-test abc
run "HOST 255 — отказ" 1 0 "HOST должен быть в диапазоне 1–254" 10.0 eth-test 2 255
run "HOST без SUBNET невозможен по позиции — пустой SUBNET" 1 0 "HOST задаётся только вместе с SUBNET" 10.0 eth-test "" 5

echo "ИТОГ: $([[ $failures -eq 0 ]] && echo 'все проверки пройдены' || echo "ошибок: $failures")"
exit "$failures"
