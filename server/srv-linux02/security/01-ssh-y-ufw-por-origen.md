# SSH entre servidores y UFW por origen

## 1. Objetivo

- Conectar `srv-linux01` y `srv-linux02` por SSH con claves, en ambos sentidos.
- Aplicar en `srv-linux02` el mismo endurecimiento que en `srv-linux01`.
- Permitir SSH solo desde orígenes conocidos y comprobar que UFW bloquea el resto.

### 1.1 Estado

**Pendiente de validación.** Las reglas de UFW se probaron en una simulación con espacios de nombres de red en Ubuntu 24.04, no en las VMs del laboratorio. Reemplazar las *salidas esperadas* por las reales.

## 2. Accesos permitidos

| Destino | Origen | Interfaz | Regla |
|---|---|---|---|
| `srv-linux01:22` | Anfitrión, visto como `10.0.2.2` | `enp0s3` | `limit` |
| `srv-linux01:22` | `10.10.10.12` | `enp0s8` | `allow` |
| `srv-linux02:22` | Anfitrión, visto como `10.0.2.2` | `enp0s3` | `limit` |
| `srv-linux02:22` | `10.10.10.11` | `enp0s8` | `allow` |

Todo lo demás se bloquea. Entre servidores se usa `allow` porque los backups futuros pueden abrir varias conexiones seguidas, y `limit` las cortaría.

> **Importante:** el orden de esta guía evita quedarse sin acceso. Mantener abierta una sesión SSH en cada servidor hasta el final. Si algo sale mal, la consola se abre desde VirtualBox con el botón **Mostrar**.

## 3. Alias en el anfitrión

En **CachyOS**, editar `~/.ssh/config`:

```bash
nano ~/.ssh/config
```

```text
Host srv-linux01
    HostName 127.0.0.1
    Port 2222
    User lucacoss
    IdentityFile ~/.ssh/id_ed25519

Host srv-linux02
    HostName 127.0.0.1
    Port 2223
    User lucacoss
    IdentityFile ~/.ssh/id_ed25519
```

Copiar la clave pública al servidor nuevo y probar los dos alias:

```bash
chmod 600 ~/.ssh/config
ssh-copy-id -i ~/.ssh/id_ed25519.pub srv-linux02
ssh srv-linux01 hostname
ssh srv-linux02 hostname
```

`ssh-copy-id` pide la contraseña de `lucacoss` en `srv-linux02`. Después, ninguna conexión debe pedirla (la passphrase de la clave, si tiene, es otra cosa).

## 4. De `srv-linux01` a `srv-linux02`

Cada servidor tiene su propia clave. La clave privada del anfitrión **no** se copia a los servidores: si uno se ve comprometido, alcanza con revocar la suya.

**srv-linux02**, ver la huella del servidor:

```bash
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

**srv-linux01**:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_srv-linux02 -C "lucacoss@srv-linux01"
ssh-copy-id -i ~/.ssh/id_ed25519_srv-linux02.pub lucacoss@srv-linux02
```

En la primera conexión, comparar la huella que muestra SSH con la anterior antes de escribir `yes`.

Crear el alias en `~/.ssh/config` de **srv-linux01**:

```text
Host srv-linux02
    User lucacoss
    IdentityFile ~/.ssh/id_ed25519_srv-linux02
```

```bash
chmod 600 ~/.ssh/config
ssh srv-linux02 hostname
```

## 5. De `srv-linux02` a `srv-linux01`

`srv-linux01` no acepta contraseñas, así que la clave pública se copia a través del anfitrión.

**srv-linux02**:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_srv-linux01 -C "lucacoss@srv-linux02"
```

**Anfitrión** (solo viaja la clave **pública**):

```bash
scp srv-linux02:.ssh/id_ed25519_srv-linux01.pub /tmp/
ssh-copy-id -f -i /tmp/id_ed25519_srv-linux01.pub srv-linux01
rm /tmp/id_ed25519_srv-linux01.pub
ssh srv-linux01 ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

`-f` hace falta porque el anfitrión no tiene la clave privada correspondiente. La última línea muestra la huella de `srv-linux01` para compararla en el paso siguiente.

Crear el alias en `~/.ssh/config` de **srv-linux02**:

```text
Host srv-linux01
    User lucacoss
    IdentityFile ~/.ssh/id_ed25519_srv-linux01
```

```bash
chmod 600 ~/.ssh/config
ssh srv-linux01 hostname
```

## 6. Deshabilitar la contraseña en `srv-linux02`

Solo después de comprobar que se puede entrar con clave desde el anfitrión y desde `srv-linux01`.

**srv-linux02**:

```bash
sudo nano /etc/ssh/sshd_config.d/00-local-hardening.conf
```

```text
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
```

```bash
sudo sshd -t
sudo systemctl reload ssh.service
sudo sshd -T | grep -E '^(pubkeyauthentication|passwordauthentication|kbdinteractiveauthentication|permitrootlogin) '
```

`sshd -t` no debe mostrar nada. Sin cerrar la sesión, comprobar desde el **anfitrión** que la clave funciona y la contraseña no:

```bash
ssh srv-linux02 hostname
ssh -o PubkeyAuthentication=no srv-linux02
```

La segunda conexión debe responder `Permission denied (publickey)`.

## 7. Reglas de UFW

### 7.1 Confirmar el origen real del anfitrión

Las reglas dependen de que el anfitrión aparezca como `10.0.2.2`. Eso se observó con Windows, así que hay que comprobarlo con CachyOS. En una sesión abierta **desde el anfitrión**, en **cada servidor**:

```bash
echo $SSH_CONNECTION
```

El primer valor es el origen. Si no es `10.0.2.2`, usar la dirección que aparezca en las reglas siguientes.

### 7.2 `srv-linux02`: activar UFW

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw limit in on enp0s3 from 10.0.2.2 to any port 22 proto tcp comment 'SSH desde el anfitrion via NAT'
sudo ufw allow in on enp0s8 from 10.10.10.11 to any port 22 proto tcp comment 'SSH desde srv-linux01'
sudo ufw show added
```

Revisar que estén las dos reglas y recién entonces activar:

```bash
sudo ufw enable
sudo ufw status verbose
```

### 7.3 `srv-linux01`: reemplazar la regla general

La regla actual, `limit OpenSSH`, acepta SSH desde **cualquier** origen, incluida la red interna. Primero se agregan las específicas y después se borra la general:

```bash
sudo ufw limit in on enp0s3 from 10.0.2.2 to any port 22 proto tcp comment 'SSH desde el anfitrion via NAT'
sudo ufw allow in on enp0s8 from 10.10.10.12 to any port 22 proto tcp comment 'SSH desde srv-linux02'
sudo ufw status numbered
sudo ufw delete limit OpenSSH
sudo ufw status verbose
```

Salida esperada:

```text
To                         Action      From
--                         ------      ----
22/tcp on enp0s3           LIMIT IN    10.0.2.2                   # SSH desde el anfitrion via NAT
22/tcp on enp0s8           ALLOW IN    10.10.10.12                # SSH desde srv-linux02
```

No debe quedar ninguna línea con `Anywhere`. Tampoco hay reglas `(v6)`: SSH queda cerrado por IPv6, que este laboratorio no usa.

### 7.4 Comprobar el acceso

Abrir conexiones **nuevas**, porque las que ya estaban abiertas no prueban las reglas:

```bash
ssh srv-linux01 hostname    # desde el anfitrión y desde srv-linux02
ssh srv-linux02 hostname    # desde el anfitrión y desde srv-linux01
```

Si el anfitrión pierde el acceso, entrar por la consola de VirtualBox, ejecutar `sudo ufw limit OpenSSH` y revisar los orígenes.

## 8. Probar que UFW bloquea

### 8.1 Un puerto no permitido

**srv-linux01**, abrir un servidor web temporal en un directorio vacío y dejarlo corriendo:

```bash
mkdir -p /tmp/prueba-ufw
python3 -m http.server 8080 --directory /tmp/prueba-ufw
```

**srv-linux01**, en otra sesión, confirmar que el servicio responde localmente:

```bash
curl -I http://10.10.10.11:8080
```

**srv-linux02**:

```bash
curl -m 5 http://10.10.10.11:8080
```

Localmente debe responder `200 OK` y desde `srv-linux02` debe dar *timeout*. Esa diferencia demuestra que bloquea el firewall, y no que falte el servicio. Cortar el servidor con `Ctrl+C`.

### 8.2 Un origen no permitido

El puerto `22` está abierto, pero solo para `10.10.10.12`. En **srv-linux02** se agrega una IP temporal y se intenta entrar desde ella:

```bash
sudo ip addr add 10.10.10.99/24 dev enp0s8
ssh -b 10.10.10.99 -o ConnectTimeout=5 srv-linux01 hostname
ssh -b 10.10.10.12 -o ConnectTimeout=5 srv-linux01 hostname
sudo ip addr del 10.10.10.99/24 dev enp0s8
```

El primer intento debe dar *timeout* y el segundo debe responder `srv-linux01`. La IP temporal no se guarda en netplan.

### 8.3 Evidencia en los registros

**srv-linux01**:

```bash
sudo journalctl -k --since "10 minutes ago" --no-pager | grep 'UFW BLOCK'
```

Buscar una línea con `SRC=10.10.10.12` y `DPT=8080`, y otra con `SRC=10.10.10.99` y `DPT=22`. UFW limita la cantidad de registros, así que puede no aparecer cada paquete.

### 8.4 Reinicio

Reiniciar las dos VMs y repetir la [sección 7.4](#74-comprobar-el-acceso).

## 9. Si algo falla

| Síntoma | Causa probable |
|---|---|
| `Connection timed out` | UFW descarta la conexión: revisar origen, interfaz y `UFW BLOCK` en los registros. |
| `Connection refused` | La VM responde, pero SSH no escucha: `systemctl status ssh.socket`. |
| `Permission denied (publickey)` | La red funciona; falta la clave en `authorized_keys` o el alias usa otra. Probar con `ssh -v`. |
| `Could not resolve hostname` | Falta la línea en `/etc/hosts` o el alias en `~/.ssh/config`. |
| Se corta después de varios intentos seguidos | Regla `limit`, o la penalización temporal de OpenSSH por autenticaciones fallidas. Esperar un minuto. |

## 10. Resultado

*Completar al ejecutar la guía:*

| Prueba | Esperado | Obtenido |
|---|---|---|
| Anfitrión a `srv-linux01` y `srv-linux02` | Conecta | |
| `srv-linux01` a `srv-linux02` | Conecta | |
| `srv-linux02` a `srv-linux01` | Conecta | |
| Contraseña en `srv-linux02` | `Permission denied` | |
| `srv-linux02` a `10.10.10.11:8080` | *Timeout* | |
| `10.10.10.99` a `10.10.10.11:22` | *Timeout* | |
| Todo lo anterior tras reiniciar | Igual | |
