# Linux Homelab

Laboratorio personal de infraestructura orientado al aprendizaje práctico de Linux, administración de sistemas, redes, seguridad, automatización y servicios.

Este repositorio documenta la construcción y evolución de un entorno de laboratorio virtualizado utilizando VirtualBox y servidores Linux.

## Objetivos

El objetivo principal de este Homelab es transformar los conocimientos adquiridos durante la formación en Linux en prácticas reproducibles y documentadas.

Los principales objetivos son:

- Administrar servidores Linux.
- Comprender la configuración y administración del sistema.
- Trabajar con usuarios, grupos y permisos.
- Administrar servicios y procesos.
- Configurar redes en entornos Linux.
- Utilizar SSH para administración remota.
- Implementar reglas básicas de firewall.
- Analizar logs y realizar troubleshooting.
- Implementar servicios de infraestructura.
- Automatizar tareas mediante Bash.
- Incorporar contenedores con Docker.
- Introducir automatización de infraestructura con Ansible.
- Implementar herramientas de monitoreo.
- Documentar procedimientos técnicos de manera reproducible.

---

## Estado actual

* Se levanto la [Documentacion](./docs/README.md)

* Las [Desiciones de arquitectura](./architecture/architecture.md) ya fueron tomadas 

* [srv-linux01](./server/srv-linux01/README.md) ya está instalado y en funcionamiento:
  * Sistema: usuarios y grupos, permisos y directorios.
  * Red: interfaces, rutas, DNS y netplan.
  * Seguridad: acceso remoto por SSH, autenticación por clave pública con hardening, auditoría de registros de autenticación, intentos fallidos y firewall UFW.

* [srv-linux02](./server/srv-linux02/README.md) está en curso: guías de instalación, red interna y SSH con UFW por origen, pendientes de validación.

* Próximos pasos en srv-linux01: servicios y backups.

---

## Tecnologías y herramientas incorporadas e instaladas

### Virtualización

- VirtualBox

### Sistemas operativos

- Ubuntu Server
- Debian

### Administración Linux

- Bash
- systemd
- APT
- SSH
- UFW
- herramientas GNU/Linux

## Tecnlogias y herramientas planificadas

### Servicios

- Nginx
- Docker
- Samba
- servicios de red

### Automatización

- Bash
- Ansible

### Monitoreo

- Prometheus
- Grafana

> Las tecnologías se incorporarán progresivamente a medida que avance el laboratorio.

---

## Arquitectura inicial

El laboratorio comienza con una única máquina virtual Linux:

```text
                    HOST
                     │
                  VirtualBox
                     │
                     ▼
              ┌───────────────┐
              │ srv-linux01   │
              │ Ubuntu Server │
              │               │
              │ 2 vCPU        │
              │ 2 GB RAM      │
              │ 25 GB Disk    │
              └───────────────┘
                     │
                     │ NAT
                     ▼
                  Internet
```
