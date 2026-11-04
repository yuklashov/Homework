#!/usr/bin/env bash
# ARP-сканирование адресов вида PREFIX.SUBNET.HOST (маска /24).
# Использование: sudo ./scanner.sh <PREFIX> <INTERFACE> [SUBNET] [HOST]
#   PREFIX и INTERFACE          — вся сеть PREFIX.1-255.1-255
#   + SUBNET                    — все хосты одной подсети
#   + SUBNET и HOST             — один адрес

trap 'echo; echo "Сканирование прервано."; exit 130' SIGINT

readonly PREFIX="${1:-NOT_SET}"
readonly INTERFACE="${2:-}"
readonly SUBNET_ARG="${3:-}"
readonly HOST_ARG="${4:-}"
# Каталог интерфейсов; переопределяется только в тестах
readonly NET_DIR="${SCANNER_NET_DIR:-/sys/class/net}"

die() {
    echo "Ошибка: $*" >&2
    exit 1
}

usage() {
    echo "Использование: $0 <PREFIX> <INTERFACE> [SUBNET] [HOST]" >&2
    exit 1
}

check_root() {
    if [[ "$EUID" -ne 0 ]]; then
        die "скрипт должен быть запущен с правами root (sudo)."
    fi
}

# check_octet <имя> <значение> <минимум> <максимум>
check_octet() {
    local name="$1" value="$2" min="$3" max="$4"
    if [[ ! "$value" =~ ^[0-9]{1,3}$ ]]; then
        die "$name должен быть числом, получено «$value»."
    fi
    # 10# — чтобы «08» не считалось восьмеричным числом
    if (( 10#$value < min || 10#$value > max )); then
        die "$name должен быть в диапазоне $min–$max, получено $value."
    fi
}

scan_ip() {
    local ip="$1"
    if arping -c 1 -I "$INTERFACE" "$ip" 2> /dev/null; then
        echo "!!! Хост обнаружен: $ip"
    fi
}

check_root

if [[ "$PREFIX" == "NOT_SET" || -z "$INTERFACE" ]]; then
    usage
fi

if [[ ! "$PREFIX" =~ ^([0-9]{1,3})\.([0-9]{1,3})$ ]]; then
    die "PREFIX должен быть в формате XXX.XXX, получено «$PREFIX»."
fi
# Сохраняем октеты: check_octet сам выполняет =~ и перезаписывает BASH_REMATCH
prefix_octet1="${BASH_REMATCH[1]}"
prefix_octet2="${BASH_REMATCH[2]}"
check_octet "Первый октет PREFIX" "$prefix_octet1" 0 255
check_octet "Второй октет PREFIX" "$prefix_octet2" 0 255

if [[ ! -d "$NET_DIR/$INTERFACE" ]]; then
    die "интерфейс $INTERFACE не найден."
fi

subnet_start=1 subnet_end=255
if [[ -n "$SUBNET_ARG" ]]; then
    check_octet "SUBNET" "$SUBNET_ARG" 0 255
    subnet_start=$((10#$SUBNET_ARG)) subnet_end=$((10#$SUBNET_ARG))
fi

host_start=1 host_end=255
if [[ -n "$HOST_ARG" ]]; then
    [[ -n "$SUBNET_ARG" ]] || die "HOST задаётся только вместе с SUBNET."
    check_octet "HOST" "$HOST_ARG" 1 254
    host_start=$((10#$HOST_ARG)) host_end=$((10#$HOST_ARG))
fi

echo "Начинаю сканирование сети $PREFIX.$subnet_start...$subnet_end.$host_start...$host_end через $INTERFACE"

for (( subnet = subnet_start; subnet <= subnet_end; subnet++ )); do
    for (( host = host_start; host <= host_end; host++ )); do
        scan_ip "${PREFIX}.${subnet}.${host}"
    done
done

echo "Сканирование завершено."
