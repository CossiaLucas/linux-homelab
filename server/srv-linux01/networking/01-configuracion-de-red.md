# Configuración de red de `srv-linux01`

## 1. Objetivo

Relevar y documentar la configuración de red real de `srv-linux01`: interfaces, direccionamiento, rutas, DNS, puertos en escucha y conectividad. Además, practicar de forma segura el cambio de DHCP a IP estática con `netplan try`, que revierte el cambio solo si se pierde la conexión.

Esta práctica prepara el terreno para incorporar una segunda VM y una red interna en el laboratorio.

### 1.1 Estado

**Pendiente de validación:** este documento describe el procedimiento y las salidas esperadas. Al ejecutarlo en `srv-linux01`, reemplazar los bloques marcados como *salida esperada* por las salidas reales y agregar una captura en `screenshots/networking/`.

## 2. Entorno

- **Servidor:** `srv-linux01` (Ubuntu Server 26.04 LTS).
- **Adaptador de VirtualBox:** NAT.
- **Interfaz en Linux:** `enp0s3`.
- **Acceso desde Windows:** `ssh -p 2222 lucacoss@127.0.0.1` (regla NAT `127.0.0.1:2222 -> 10.0.2.15:22`).
- **Gestor de red:** netplan, que genera la configuración para `systemd-networkd`.

### 2.1 Cómo funciona la red NAT de VirtualBox

En modo NAT, VirtualBox crea una red privada **para cada VM por separado** y le ofrece estos servicios:

| Dirección | Función |
|---|---|
| `10.0.2.2` | Gateway. También es la IP con la que el servidor ve las conexiones que llegan desde Windows. |
| `10.0.2.3` | Servidor DNS que reenvía las consultas al DNS de Windows. |
| `10.0.2.15` | Dirección que el DHCP de VirtualBox entrega a la VM. |

Por eso las conexiones SSH aparecían con origen `10.0.2.2` en la [auditoría de registros](../security/03-auditoria-de-registros.md).

Una consecuencia importante: dos VMs en modo NAT **no se ven entre sí**, aunque las dos tengan `10.0.2.15`. Para que `srv-linux01` y una futura `srv-linux02` se comuniquen hará falta otra red (Red NAT o solo-anfitrión).

## 3. Relevamiento del estado actual

> Ejecutar estos comandos desde la sesión SSH. Ninguno modifica la configuración.

### 3.1 Interfaces y direcciones

```bash
ip -br link
ip -br addr
ip addr show enp0s3
```

Salida esperada (resumida):

```text
lo               UNKNOWN        127.0.0.1/8 ::1/128
enp0s3           UP             10.0.2.15/24 metric 100 fe80::.../64
```

Qué mirar:

- Estado `UP` de `enp0s3`.
- La dirección `10.0.2.15/24`: red `10.0.2.0`, máscara `255.255.255.0`, 254 hosts posibles.
- Si aparece `dynamic` en `ip addr show enp0s3`, la dirección viene de DHCP y tiene un tiempo de concesión (`valid_lft`).

### 3.2 Tabla de rutas

```bash
ip route
ip route get 1.1.1.1
```

Salida esperada:

```text
default via 10.0.2.2 dev enp0s3 proto dhcp src 10.0.2.15 metric 100
10.0.2.0/24 dev enp0s3 proto kernel scope link src 10.0.2.15 metric 100
```

- La ruta `default` envía todo lo que no es de la red local al gateway `10.0.2.2`.
- `proto dhcp` indica que esa ruta la instaló DHCP.
- `ip route get` muestra qué ruta y qué interfaz se usarían para llegar a un destino concreto.

### 3.3 Configuración de netplan

```bash
ls -l /etc/netplan/
sudo cat /etc/netplan/*.yaml
sudo netplan get
```

En una instalación con cloud-init es habitual encontrar `50-cloud-init.yaml` con un contenido similar a:

```yaml
network:
  version: 2
  ethernets:
    enp0s3:
      dhcp4: true
```

Registrar el nombre real del archivo y su contenido. Los archivos de netplan deben tener permisos `600` (solo `root`); si tienen permisos más abiertos, `netplan` muestra una advertencia.

### 3.4 Estado según systemd-networkd

```bash
networkctl
networkctl status enp0s3
```

Aquí se ve el estado de la interfaz, la dirección, el gateway, el DNS recibido por DHCP y el archivo de configuración generado por netplan.

### 3.5 Resolución DNS

```bash
resolvectl status enp0s3
ls -l /etc/resolv.conf
resolvectl query ubuntu.com
```

Salida esperada (resumida):

```text
Link 2 (enp0s3)
    Current Scopes: DNS
         Protocols: +DefaultRoute ...
Current DNS Server: 10.0.2.3
       DNS Servers: 10.0.2.3
```

- `/etc/resolv.conf` es un enlace a `/run/systemd/resolve/stub-resolv.conf` y apunta a `127.0.0.53`, el resolver local de `systemd-resolved`.
- `systemd-resolved` reenvía las consultas al DNS recibido por DHCP (`10.0.2.3`).

### 3.6 Puertos en escucha

```bash
sudo ss -tulpn
```

Salida esperada (puede variar):

```text
Netid State  Local Address:Port  Peer Address:Port Process
udp   UNCONN 127.0.0.54:53       0.0.0.0:*         users:(("systemd-resolve",...))
udp   UNCONN 127.0.0.53%lo:53    0.0.0.0:*         users:(("systemd-resolve",...))
udp   UNCONN 10.0.2.15%enp0s3:68 0.0.0.0:*         users:(("systemd-network",...))
tcp   LISTEN 127.0.0.53%lo:53    0.0.0.0:*         users:(("systemd-resolve",...))
tcp   LISTEN 0.0.0.0:22          0.0.0.0:*         users:(("systemd",pid=1,...))
tcp   LISTEN [::]:22             [::]:*            users:(("systemd",pid=1,...))
```

| Opción | Significado |
|---|---|
| `-t` / `-u` | Sockets TCP / UDP. |
| `-l` | Solo los que están en escucha. |
| `-p` | Proceso dueño del socket (requiere `sudo`). |
| `-n` | No traducir puertos ni direcciones a nombres. |

Qué mirar:

- El puerto `22` aparece con el proceso `systemd` porque el que escucha es `ssh.socket` (ver [auditoría de registros](../security/03-auditoria-de-registros.md#5-diferencia-entre-sshservice-y-sshsocket)).
- Los servicios en `127.0.0.x` solo son accesibles desde la propia VM.
- Todo lo que escucha en `0.0.0.0` o `[::]` es lo que el firewall debe controlar (ver [Firewall con UFW](../security/04-firewall-ufw.md)).

Para ver las conexiones establecidas (por ejemplo, la sesión SSH actual):

```bash
ss -tn state established
```

### 3.7 Pruebas de conectividad

Se prueba capa por capa, de lo más cercano a lo más lejano:

```bash
ping -c 3 10.0.2.2        # gateway
ping -c 3 1.1.1.1         # Internet por IP (sin DNS)
ping -c 3 ubuntu.com      # Internet por nombre (con DNS)
tracepath -n 1.1.1.1      # camino hasta el destino
```

> **Nota:** en la red NAT de VirtualBox, `ping` hacia Internet puede fallar aunque la conectividad TCP funcione, porque el NAT de VirtualBox maneja ICMP de forma limitada según el sistema anfitrión. Si `ping 1.1.1.1` falla, comprobar con `curl -I https://ubuntu.com` o `sudo apt update` antes de concluir que no hay salida.

`traceroute` no viene instalado por defecto; `tracepath` sí. Registrar qué comandos funcionaron y cuáles no.

## 4. Práctica: de DHCP a IP estática con `netplan try`

### 4.1 Por qué hacerlo y por qué con cuidado

En la red NAT, el DHCP de VirtualBox entrega siempre `10.0.2.15` a la VM, así que una IP estática no es imprescindible hoy. La práctica sirve para:

- Aprender a escribir una configuración de netplan a mano.
- Usar un procedimiento con vuelta atrás automática antes de necesitarlo en la red interna.

> **Importante:** un error en la red corta la sesión SSH. Antes de empezar:
>
> 1. Mantener abierta la consola de VirtualBox como vía de recuperación.
> 2. Hacer una copia de los archivos actuales: `sudo cp -a /etc/netplan /root/netplan-backup-$(date +%F)`.

### 4.2 Crear el archivo de configuración estática

Netplan lee los archivos de `/etc/netplan/` en orden alfabético y los combina; si un valor se repite, gana el del archivo que se lee después. Igual que con SSH, no se edita el archivo generado por cloud-init: se agrega uno propio.

```bash
sudo nano /etc/netplan/60-static-enp0s3.yaml
```

Contenido:

```yaml
network:
  version: 2
  ethernets:
    enp0s3:
      dhcp4: false
      addresses:
        - 10.0.2.15/24
      routes:
        - to: default
          via: 10.0.2.2
      nameservers:
        addresses:
          - 10.0.2.3
```

```bash
sudo chmod 600 /etc/netplan/60-static-enp0s3.yaml
sudo netplan generate
```

`netplan generate` valida el YAML y no aplica nada. Si muestra errores, corregirlos antes de seguir (la indentación debe ser con espacios, nunca con tabulaciones).

### 4.3 Aplicar con vuelta atrás automática

```bash
sudo netplan try
```

`netplan try` aplica la configuración y espera 120 segundos una confirmación con `Enter`. Si no se confirma (por ejemplo, porque se perdió la conexión), vuelve a la configuración anterior.

Mientras corre, abrir **otra** terminal en Windows y comprobar que se puede entrar:

```powershell
ssh -p 2222 lucacoss@127.0.0.1
```

Si la nueva conexión funciona, volver a la primera terminal y presionar `Enter` para confirmar.

### 4.4 Verificar

```bash
ip addr show enp0s3
ip route
resolvectl status enp0s3
ping -c 3 10.0.2.2
resolvectl query ubuntu.com
```

Qué debería cambiar:

- La dirección ya no muestra `dynamic` ni `valid_lft` con un tiempo limitado.
- La ruta por defecto pasa de `proto dhcp` a `proto static`.
- El DNS sigue siendo `10.0.2.3`, ahora porque está escrito en la configuración.

### 4.5 Volver a DHCP (opcional)

Si se decide mantener DHCP en la red NAT:

```bash
sudo rm /etc/netplan/60-static-enp0s3.yaml
sudo netplan try
```

Registrar en la sección de resultados qué configuración quedó finalmente y por qué.

### 4.6 Si se pierde el acceso

Desde la consola de VirtualBox:

```bash
sudo rm /etc/netplan/60-static-enp0s3.yaml
sudo netplan apply
ip -br addr
```

Si hiciera falta, restaurar la copia: `sudo cp -a /root/netplan-backup-<fecha>/. /etc/netplan/`.

## 5. Problemas encontrados

*Completar con lo que haya surgido al ejecutar la práctica.*

## 6. Resultado final

*Completar después de ejecutar la práctica. Por ejemplo:*

| Parámetro | Valor observado |
|---|---|
| Interfaz | `enp0s3` |
| Dirección IPv4 | |
| Origen de la dirección | DHCP / estática |
| Gateway | |
| DNS | |
| Puertos en escucha expuestos | |
| Archivos de netplan | |

## 7. Comandos de referencia

| Propósito | Comando |
|---|---|
| Interfaces y direcciones | `ip -br addr` |
| Tabla de rutas | `ip route` |
| Ruta hacia un destino | `ip route get 1.1.1.1` |
| Configuración de netplan | `sudo netplan get` |
| Estado de la interfaz | `networkctl status enp0s3` |
| DNS en uso | `resolvectl status enp0s3` |
| Resolver un nombre | `resolvectl query ubuntu.com` |
| Puertos en escucha | `sudo ss -tulpn` |
| Conexiones establecidas | `ss -tn state established` |
| Camino hasta un destino | `tracepath -n 1.1.1.1` |
| Validar configuración | `sudo netplan generate` |
| Aplicar con vuelta atrás | `sudo netplan try` |

## 8. Próximos pasos

- Agregar una segunda VM (`srv-linux02`) y una red interna (Red NAT o solo-anfitrión) con direccionamiento estático.
- Ajustar las reglas de UFW para permitir SSH entre VMs filtrando por origen.
