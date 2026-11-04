#!/bin/bash

trap "exit" SIGINT

PREFIX="${1:-NOT_SET}"
INTERFACE="$2"
SUBNET_ARG="$3"
HOST_ARG="$4"

check_root() {
    if [[ $EUID -ne 0 ]]; then
        echo "Ошибка: Скрипт должен быть запущен с правами root."
        exit 1
    fi
}

usage() {
    echo "Использование: $0 <PREFIX> <INTERFACE> [SUBNET] [HOST]"
    exit 1
}

scan_ip() {
    if arping -c 1 -I "$INTERFACE" "$1" 2> /dev/null; then
        echo "!!! Хост обнаружен: $1"
    fi
}

check_root

if [[ "$PREFIX" == "NOT_SET" ]] || [[ -z "$INTERFACE" ]]; then
    usage
fi

if [[ ! "$PREFIX" =~ ^[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
    echo "Ошибка: PREFIX должен быть в формате XXX.XXX"
    exit 1
fi

IFS='.' read -r oct1 oct2 <<< "$PREFIX"
if (( oct1 > 255 || oct2 > 255 )); then
    echo "Ошибка: Числа в PREFIX не могут быть больше 255."
    exit 1
fi

if [[ ! -d "/sys/class/net/$INTERFACE" ]]; then
    echo "Ошибка: Интерфейс $INTERFACE не найден."
    exit 1
fi

if [[ -n "$SUBNET_ARG" ]]; then
    if [[ ! "$SUBNET_ARG" =~ ^[0-9]{1,3}$ ]] || (( SUBNET_ARG < 0 || SUBNET_ARG > 255 )); then
        echo "Ошибка: SUBNET должен быть числом от 0 до 255."
        exit 1
    fi
    S_START=$SUBNET_ARG
    S_END=$SUBNET_ARG
else
    S_START=1
    S_END=255
fi

if [[ -n "$HOST_ARG" ]]; then
    if [[ ! "$HOST_ARG" =~ ^[0-9]{1,3}$ ]] || (( HOST_ARG < 1 || HOST_ARG > 254 )); then
        echo "Ошибка: HOST должен быть числом от 1 до 254."
        exit 1
    fi
    H_START=$HOST_ARG
    H_END=$HOST_ARG
else
    H_START=1
    H_END=255
fi

echo "Начинаю сканирование сети $PREFIX.$S_START...$S_END.$H_START...$H_END через $INTERFACE"

for (( subnet=S_START; subnet<=S_END; subnet++ )); do
    for (( host=H_START; host<=H_END; host++ )); do
        CURRENT_IP="${PREFIX}.${subnet}.${host}"
        scan_ip "$CURRENT_IP"
    done
done

echo "Сканирование завершено."