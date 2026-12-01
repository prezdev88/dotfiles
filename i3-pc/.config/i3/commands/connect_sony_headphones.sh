#!/bin/bash

# El XM5 es el predeterminado; el XM3 sigue disponible con el argumento xm3.
case "${1:-xm5}" in
    xm5) MAC="58:18:62:14:2F:4D" ;;
    xm3) MAC="38:18:4C:4C:0D:EF" ;;
    *) echo "Uso: $0 [xm5|xm3]" >&2; exit 2 ;;
esac

# Comprobar si ya están conectados
if bluetoothctl info "$MAC" | grep -q "Connected: yes"; then
    # Lanzar la notificación ANTES de desconectar
    if command -v notify-send &> /dev/null; then
        notify-send "Bluetooth" "Desconectando audífonos Sony..." -t 3000
    fi
    
    # Si están conectados, desconectarlos
    bluetoothctl disconnect "$MAC"
else
    # Lanzar la notificación ANTES de conectar
    if command -v notify-send &> /dev/null; then
        notify-send "Bluetooth" "Conectando audífonos Sony..." -t 3000
    fi
    
    # Si no están conectados, conectarlos
    bluetoothctl connect "$MAC"
fi
