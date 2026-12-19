# srv-linux01

Servidor Linux principal del Homelab.

---

## Información

| Parámetro | Valor |
|---|---|
| Hostname | `srv-linux01` |
| Sistema operativo | Ubuntu Server 26.04 LTS |
| Arquitectura | amd64 |
| CPU | 2 vCPU |
| RAM | 2 GB |
| Disco | 25 GB |
| Virtualizador | VirtualBox |
| Red inicial | NAT |

---

## Objetivos ya alcanzados

### Instalación

* [Instalacion de srv-linux01](./installation/README.md)

### Sistema

* [Se levantaron nuevos usuarios](./system/01-usuarios-grupos.md)

* [Se verificaron permisos](./system/02-permisos.md)

* [Se verificaron algunos directorios](./system/03-directorios.md)

### Seguridad

* [Acceso remoto por SSH desde Windows](./security/01-acceso-ssh.md)

* [Autenticación por clave pública y hardening de SSH](./security/02-autenticacion-por-clave-y-hardening.md)

* [Auditoría de registros de autenticación SSH](./security/03-auditoria-de-registros.md)

* [Seguridad: SSH, autenticación por clave, auditoría de registros y firewall UFW](./security/README.md)

## En curso (pendientes de validación)

* [Firewall con UFW](./security/04-firewall-ufw.md)

* [Detección de intentos fallidos de SSH y PermitRootLogin](./security/05-intentos-fallidos-ssh.md)

* [Configuración de red](./networking/01-configuracion-de-red.md)

## Objetivos futuros

El servidor será utilizado para practicar:

- Networking.
- Firewall.
- Servicios web.
- Backups.
- Automatización.

---

## Estructura

```text
srv-linux01/
├── README.md
├── installation/
├── system/
├── networking/
├── security/
└── troubleshooting/
```