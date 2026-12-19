# Scripts

Scripts utilizados para automatizar tareas del Linux Homelab.

---

## Objetivos

Practicar automatización mediante Bash y desarrollar herramientas reutilizables para administración de sistemas.

---

## Posibles scripts

Ejemplos de tareas que podrán automatizarse:

- Obtener información del sistema.
- Crear usuarios.
- Crear grupos.
- Realizar backups.
- Verificar servicios.
- Verificar espacio en disco.
- Revisar conectividad.
- Generar reportes.

---

## Estructura

```text
scripts/
├── README.md
├── system-info.sh
├── backup.sh
└── monitoring.sh
```
---

## system-info.sh

Muestra un resumen del estado del servidor en una sola pantalla. Es útil para verificar rápidamente un servidor recién instalado o para dejar registro de su estado.

### Qué información muestra

| Sección | Contenido | Fuente |
|---|---|---|
| General | Hostname, sistema operativo, kernel, arquitectura, uptime y fecha | `hostname`, `/etc/os-release`, `uname`, `uptime` |
| CPU | Modelo, cantidad de núcleos y carga promedio (1, 5 y 15 min) | `/proc/cpuinfo`, `nproc`, `/proc/loadavg` |
| Memoria | RAM y swap: total, usada y disponible | `free -h` |
| Disco | Espacio usado y libre de cada sistema de archivos | `df -h` |
| Direcciones IP | IP de cada interfaz, gateway por defecto y servidores DNS | `ip -brief address`, `ip route`, `/etc/resolv.conf` |
| Puertos abiertos | Puertos TCP y UDP en escucha | `ss -tulnp` |

### Uso

Dar permisos de ejecución (solo la primera vez):

```bash
chmod +x scripts/system-info.sh
```

Ejecutar el script:

```bash
./scripts/system-info.sh
```

Guardar el reporte en un archivo, además de mostrarlo en pantalla:

```bash
./scripts/system-info.sh -o reporte-$(hostname)-$(date +%F).txt
```

Ver qué proceso usa cada puerto abierto (requiere permisos de administrador):

```bash
sudo ./scripts/system-info.sh
```

Ver la ayuda:

```bash
./scripts/system-info.sh -h
```

### Opciones

| Opción | Descripción |
|---|---|
| `-o ARCHIVO` | Guarda el reporte también en `ARCHIVO`. |
| `-h` | Muestra la ayuda. |

### Requisitos

Funciona en Ubuntu Server y Debian sin instalar nada extra. Usa herramientas que ya vienen en el sistema (`iproute2` para `ip` y `ss`, `procps` para `free` y `uptime`). Si `ss` no está disponible, intenta usar `netstat`.

### Ejemplo de salida

```text
Reporte del sistema - srv-linux01

=== General ===
Hostname:        srv-linux01
Sistema:         Ubuntu 24.04.1 LTS
Kernel:          6.8.0-45-generic
Arquitectura:    x86_64
Uptime:          2 hours, 14 minutes
Fecha:           2026-12-11 11:19:07 -03

=== CPU ===
Modelo:          Intel(R) Core(TM) i5-8250U CPU @ 1.60GHz
Núcleos:         2
Carga (1/5/15):  0.05, 0.03, 0.00

=== Memoria ===
               total        used        free      shared  buff/cache   available
Mem:           1.9Gi       312Mi       1.2Gi       1.0Mi       463Mi       1.5Gi
Swap:          2.0Gi          0B       2.0Gi

=== Disco ===
Filesystem      Size  Used Avail Use% Mounted on
/dev/sda2        24G  5.1G   18G  23% /

=== Direcciones IP ===
enp0s3           UP             10.0.2.15/24
enp0s8           UP             192.168.56.10/24
Gateway:         10.0.2.2
DNS:             127.0.0.53

=== Puertos abiertos (en escucha) ===
Netid State  Recv-Q Send-Q Local Address:Port Peer Address:Port Process
udp   UNCONN 0      0      127.0.0.53%lo:53        0.0.0.0:*
tcp   LISTEN 0      4096   127.0.0.53%lo:53        0.0.0.0:*
tcp   LISTEN 0      128          0.0.0.0:22        0.0.0.0:*
(Ejecutá con sudo para ver el proceso de cada puerto)
```

> El ejemplo es ilustrativo: los valores cambian según cada servidor.
