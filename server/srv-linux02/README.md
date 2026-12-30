# srv-linux02

Segundo servidor del Homelab. Se conecta con `srv-linux01` por una red interna de VirtualBox.

**Estado: pendiente de validación.** Las guías están escritas, pero todavía no se ejecutaron en las VMs.

---

## Información

| Parámetro | Valor |
|---|---|
| Hostname | `srv-linux02` |
| Sistema operativo | Ubuntu Server 26.04 LTS |
| Arquitectura | amd64 |
| CPU | 2 vCPU |
| RAM | 2 GB |
| Disco | 25 GB |
| Virtualizador | VirtualBox |
| Adaptador 1 (`enp0s3`) | NAT, `10.0.2.15` por DHCP |
| Adaptador 2 (`enp0s8`) | Red interna `homelab`, `10.10.10.12/24` |
| SSH desde el anfitrión | `127.0.0.1:2223` |

---

## Guías, en orden

1. [Instalación de la VM](./installation/README.md)
2. [Red interna con IPs estáticas](./networking/01-red-interna.md)
3. [SSH entre servidores y UFW por origen](./security/01-ssh-y-ufw-por-origen.md)

## Listo cuando

- [ ] Los dos servidores se conectan por SSH en ambos sentidos.
- [ ] UFW bloquea lo que no está permitido, con evidencia en los registros.
- [ ] Todo sigue funcionando después de reiniciar las dos VMs.

---

## Uso previsto

- Destino de los backups de `srv-linux01`.
- Servicios y Docker, más adelante.
