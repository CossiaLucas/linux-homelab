# Red interna entre `srv-linux01` y `srv-linux02`

## 1. Objetivo

Agregar a cada VM un segundo adaptador conectado a una red interna de VirtualBox, con IP estática, para que los servidores se comuniquen entre sí.

### 1.1 Estado

**Pendiente de validación.** Los bloques marcados como *salida esperada* no son salidas reales: reemplazarlos al ejecutar la guía.

## 2. Diseño

```text
              CachyOS (equipo anfitrión)
          127.0.0.1:2222      127.0.0.1:2223
                 |                   |
              NAT (VM 1)          NAT (VM 2)
                 |                   |
              enp0s3              enp0s3
          +-------------+     +-------------+
          | srv-linux01 |     | srv-linux02 |
          +-------------+     +-------------+
              enp0s8              enp0s8
            10.10.10.11         10.10.10.12
                 |                   |
                 +--- red interna ---+
                       "homelab"
                     10.10.10.0/24
```

| Servidor | `enp0s3` (NAT) | `enp0s8` (red interna) |
|---|---|---|
| `srv-linux01` | Salida a Internet y SSH desde el anfitrión | `10.10.10.11/24` |
| `srv-linux02` | Salida a Internet y SSH desde el anfitrión | `10.10.10.12/24` |

- **Por qué red interna:** solo se ven las VMs conectadas a ella; ni el anfitrión ni la red de casa pueden entrar. El anfitrión sigue accediendo por NAT. La comparación con otras opciones está en [ADR-006](../../../docs/01-decisions.md#adr-006--red-interna-entre-servidores).
- **Por qué IP estática:** en la red interna no hay DHCP, y las reglas de UFW por origen necesitan direcciones que no cambien.
- **Sin gateway en `enp0s8`:** la ruta por defecto tiene que seguir saliendo por `enp0s3`. Un segundo gateway podría cortar el acceso a Internet.

## 3. Agregar el segundo adaptador

Los adaptadores se agregan con las VMs apagadas. En **cada servidor**:

```bash
sudo poweroff
```

**Anfitrión:**

```bash
VBoxManage list runningvms
VBoxManage snapshot srv-linux01 take antes-red-interna
VBoxManage modifyvm srv-linux01 --nic2=intnet --intnet2=homelab
VBoxManage modifyvm srv-linux02 --nic2=intnet --intnet2=homelab
VBoxManage showvminfo srv-linux01 | grep '^NIC [12]'
VBoxManage showvminfo srv-linux02 | grep '^NIC [12]'
```

- `list runningvms` no debe mostrar ninguna de las dos VMs antes de seguir.
- El nombre `homelab` tiene que ser idéntico en ambas. Si difiere, son dos redes separadas.
- La red se crea sola cuando arranca una VM que la usa.
- El snapshot permite volver atrás con `srv-linux01`. Borrarlo cuando todo funcione: `VBoxManage snapshot srv-linux01 delete antes-red-interna`.

En la interfaz gráfica equivale a **Configuración > Red > Adaptador 2 > Red interna**, con nombre `homelab`.

Iniciar ambas sin ventana:

```bash
VBoxManage startvm srv-linux01 --type=headless
VBoxManage startvm srv-linux02 --type=headless
```

## 4. Identificar la interfaz nueva

En **cada servidor**:

```bash
ip -br link
ls /etc/netplan/
```

Salida esperada (resumida):

```text
lo       UNKNOWN
enp0s3   UP
enp0s8   DOWN
```

> Si la interfaz nueva tiene otro nombre, usar ese nombre en el resto de las guías. La MAC permite confirmarlo: debe coincidir con la de `NIC 2` en `showvminfo`.

## 5. Configurar las IPs estáticas

Se agrega un archivo propio, sin tocar los existentes. Netplan los combina.

### 5.1 En `srv-linux01`

```bash
sudo nano /etc/netplan/70-red-interna.yaml
```

```yaml
network:
  version: 2
  ethernets:
    enp0s8:
      dhcp4: false
      dhcp6: false
      optional: true
      addresses:
        - 10.10.10.11/24
```

### 5.2 En `srv-linux02`

El mismo archivo, cambiando solo la dirección:

```yaml
network:
  version: 2
  ethernets:
    enp0s8:
      dhcp4: false
      dhcp6: false
      optional: true
      addresses:
        - 10.10.10.12/24
```

`optional: true` evita que el arranque quede esperando a esta interfaz si no está disponible.

### 5.3 Aplicar en los dos

```bash
sudo chmod 600 /etc/netplan/70-red-interna.yaml
sudo netplan generate
sudo netplan try
```

Comprobar que la sesión SSH sigue respondiendo y presionar `Enter` antes de los 120 segundos. Si no se confirma, netplan vuelve a la configuración anterior.

## 6. Nombres en `/etc/hosts`

Para usar nombres en lugar de IPs, en **ambos servidores**:

```bash
sudo cp -a /etc/hosts /etc/hosts.bak
sudo nano /etc/hosts
```

En `srv-linux01`, agregar al final:

```text
10.10.10.12 srv-linux02
```

En `srv-linux02`, agregar al final:

```text
10.10.10.11 srv-linux01
```

No modificar las líneas existentes. Cada servidor ya resuelve su propio nombre con `127.0.1.1`.

## 7. Verificar

En `srv-linux01` (en `srv-linux02`, cambiar por `srv-linux01` y `10.10.10.11`):

```bash
ip -br addr
ip route
ip route get 10.10.10.12
getent hosts srv-linux02
ping -c 3 srv-linux02
curl -I https://ubuntu.com
```

Salida esperada de `ip route`:

```text
default via 10.0.2.2 dev enp0s3 ...
10.0.2.0/24 dev enp0s3 ...
10.10.10.0/24 dev enp0s8 proto kernel scope link src 10.10.10.11
```

Qué mirar:

- Hay **una sola** ruta `default`, por `enp0s3`.
- `ip route get 10.10.10.12` sale por `enp0s8`.
- El `ping` responde. UFW permite las solicitudes de `ping` en su configuración por defecto, así que esto no demuestra que un puerto esté abierto.
- `curl` confirma que Internet sigue funcionando.

Reiniciar los dos servidores con `sudo reboot` y repetir `ip -br addr` y el `ping`, para confirmar que la configuración persiste.

## 8. Si algo falla

| Síntoma | Qué revisar |
|---|---|
| `enp0s8` no aparece | El adaptador 2 en `VBoxManage showvminfo`. |
| `enp0s8` sigue en `DOWN` | Nombre de la interfaz en el YAML y `sudo netplan get`. |
| `Destination Host Unreachable` | Que las dos VMs estén encendidas, con el mismo nombre de red interna y la máscara `/24`. |
| Hay `ping` por IP pero no por nombre | La línea en `/etc/hosts`. |
| Se perdió Internet | Que `enp0s8` no tenga `routes` ni gateway. |

Para deshacer: `sudo rm /etc/netplan/70-red-interna.yaml` y `sudo netplan apply`. Si `enp0s8` conserva la IP, reiniciar.

## 9. Resultado

*Completar con las salidas reales de los dos servidores y los problemas encontrados.*

Siguiente paso: [SSH entre servidores y UFW por origen](../security/01-ssh-y-ufw-por-origen.md).
