# Especificaciones de máquinas virtuales

Este documento registra las especificaciones de las máquinas virtuales utilizadas en el Linux Homelab.

---

## srv-linux01

### Identificación

| Parámetro | Valor |
|---|---|
| Hostname | `srv-linux01` |
| Sistema operativo | Ubuntu Server 26.04 LTS |
| Arquitectura | amd64 |
| Virtualizador | VirtualBox |

### Recursos

| Recurso | Valor |
|---|---|
| CPU | 2 vCPU |
| RAM | 2 GB |
| Disco | 25 GB |

### Red

| Parámetro | Valor |
|---|---|
| Adaptador inicial | NAT |
| Objetivo | Acceso inicial a Internet |

### Estado

**Implementado y funcionando**

---

## srv-linux02

### Identificación

| Parámetro | Valor |
|---|---|
| Hostname | `srv-linux02` |
| Sistema operativo | Ubuntu Server 26.04 LTS |
| Arquitectura | amd64 |
| Virtualizador | VirtualBox |

### Recursos

| Recurso | Valor |
|---|---|
| CPU | 2 vCPU |
| RAM | 2 GB |
| Disco | 25 GB |

### Red

| Parámetro | Valor |
|---|---|
| Adaptador 1 | NAT, SSH en `127.0.0.1:2223` |
| Adaptador 2 | Red interna `homelab`, `10.10.10.12/24` |

### Estado

**En curso, pendiente de validación** ([guías](../../server/srv-linux02/README.md))

---

## Futuras máquinas

Las siguientes máquinas no están implementadas actualmente.

Podrán incorporarse cuando las prácticas del laboratorio lo requieran.

### srv-linux03

Posible función:

- Monitoring.
- Prometheus.
- Grafana.

Estas funciones son propuestas y podrán modificarse según las necesidades del laboratorio.