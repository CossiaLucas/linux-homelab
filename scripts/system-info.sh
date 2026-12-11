#!/usr/bin/env bash
#
# system-info.sh
# Muestra un resumen del estado del sistema: hostname, sistema operativo,
# uptime, CPU, memoria, disco, direcciones IP y puertos abiertos.
#
# Uso:
#   ./system-info.sh            # imprime el reporte en pantalla
#   ./system-info.sh -o FILE    # además guarda el reporte en FILE
#   ./system-info.sh -h         # muestra la ayuda
#
# Probado en Ubuntu Server y Debian.

set -uo pipefail

OUTPUT_FILE=""

uso() {
    cat <<USO
Uso: $(basename "$0") [-o ARCHIVO] [-h]

Muestra información básica del sistema.

Opciones:
  -o ARCHIVO   Guarda el reporte también en ARCHIVO.
  -h           Muestra esta ayuda.

Nota: ejecutándolo con sudo se ve qué proceso usa cada puerto abierto.
USO
}

while getopts ":o:h" opt; do
    case "$opt" in
        o) OUTPUT_FILE="$OPTARG" ;;
        h) uso; exit 0 ;;
        :) echo "Error: la opción -$OPTARG necesita un argumento." >&2; uso >&2; exit 1 ;;
        \?) echo "Error: opción inválida -$OPTARG" >&2; uso >&2; exit 1 ;;
    esac
done

# Imprime un título de sección
seccion() {
    echo
    echo "=== $1 ==="
}

# Comprueba si un comando existe
existe() {
    command -v "$1" >/dev/null 2>&1
}

info_general() {
    seccion "General"
    echo "Hostname:        $(hostname)"
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        echo "Sistema:         ${PRETTY_NAME:-desconocido}"
    else
        echo "Sistema:         desconocido"
    fi
    echo "Kernel:          $(uname -r)"
    echo "Arquitectura:    $(uname -m)"
    if uptime -p >/dev/null 2>&1; then
        echo "Uptime:          $(uptime -p | sed 's/^up //')"
    else
        echo "Uptime:          $(awk '{printf "%d min", $1/60}' /proc/uptime)"
    fi
    echo "Fecha:           $(date '+%Y-%m-%d %H:%M:%S %Z')"
}

info_cpu() {
    seccion "CPU"
    local modelo nucleos carga
    modelo=$(awk -F': ' '/^model name/ {print $2; exit}' /proc/cpuinfo)
    nucleos=$(nproc 2>/dev/null || grep -c '^processor' /proc/cpuinfo)
    carga=$(awk '{print $1", "$2", "$3}' /proc/loadavg)
    echo "Modelo:          ${modelo:-desconocido}"
    echo "Núcleos:         $nucleos"
    echo "Carga (1/5/15):  $carga"
}

info_memoria() {
    seccion "Memoria"
    if existe free; then
        free -h
    else
        grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo
    fi
}

info_disco() {
    seccion "Disco"
    # Solo sistemas de archivos reales (sin tmpfs, overlay, etc.)
    df -h -x tmpfs -x devtmpfs -x squashfs -x overlay 2>/dev/null || df -h
}

info_red() {
    seccion "Direcciones IP"
    if existe ip; then
        ip -brief address show | awk '$1 != "lo" {print}'
        local gw
        gw=$(ip route show default 2>/dev/null | awk '/default/ {print $3; exit}')
        echo "Gateway:         ${gw:-ninguno}"
    else
        hostname -I 2>/dev/null || echo "No se encontró el comando 'ip'."
    fi
    if [[ -r /etc/resolv.conf ]]; then
        echo "DNS:             $(awk '/^nameserver/ {print $2}' /etc/resolv.conf | paste -sd ' ' -)"
    fi
}

info_puertos() {
    seccion "Puertos abiertos (en escucha)"
    if existe ss; then
        ss -tulnp 2>/dev/null || ss -tuln
        if [[ $EUID -ne 0 ]]; then
            echo "(Ejecutá con sudo para ver el proceso de cada puerto)"
        fi
    elif existe netstat; then
        netstat -tuln
    else
        echo "No se encontró 'ss' ni 'netstat'."
    fi
}

reporte() {
    echo "Reporte del sistema - $(hostname)"
    info_general
    info_cpu
    info_memoria
    info_disco
    info_red
    info_puertos
}

if [[ -n "$OUTPUT_FILE" ]]; then
    reporte | tee "$OUTPUT_FILE"
    echo
    echo "Reporte guardado en: $OUTPUT_FILE"
else
    reporte
fi
