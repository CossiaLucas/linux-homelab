# Firewall con UFW en `srv-linux01`

## 1. Objetivo

Activar el firewall del servidor con UFW (*Uncomplicated Firewall*), definir políticas por defecto restrictivas para el tráfico entrante, permitir únicamente SSH y verificar que el acceso desde Windows (equipo anfitrión) siga funcionando.

### 1.1 Estado

**Pendiente de validación:** este documento describe el procedimiento y las salidas esperadas. Al ejecutarlo en `srv-linux01`, reemplazar los bloques marcados como *salida esperada* por las salidas reales y agregar una captura en `screenshots/security/`.

## 2. Arquitectura de la conexión

```text
Windows (equipo anfitrión)
    |
    | Cliente SSH: 127.0.0.1:2222
    v
Regla NAT de VirtualBox
    |
    | TCP 2222 -> 10.0.2.15:22
    v
UFW (netfilter) en srv-linux01
    |
    | Entrante: deny por defecto
    | Excepción: 22/TCP (OpenSSH)
    v
ssh.socket / sshd -> usuario lucacoss
```

Algunos valores de esta práctica:

- Servidor: `srv-linux01`.
- Interfaz: `enp0s3`, dirección IPv4 `10.0.2.15/24`.
- Origen que ve el servidor para las conexiones desde Windows: `10.0.2.2` (gateway del NAT de VirtualBox, como se observó en la [auditoría de registros](./03-auditoria-de-registros.md)).
- Puerto SSH del invitado: `22/TCP`.

> **Importante:** UFW filtra el tráfico que llega a la VM, es decir, el puerto `22`. El puerto `2222` existe solo en Windows y no hace falta abrirlo en UFW.

## 3. Conceptos principales

| Concepto | Descripción |
|---|---|
| UFW | Interfaz simplificada para administrar las reglas de netfilter (`nftables`/`iptables`) del kernel. |
| Política por defecto | Qué se hace con un paquete que no coincide con ninguna regla: `allow`, `deny` o `reject`. |
| `deny` | Descarta el paquete sin responder. El cliente ve un *timeout*. |
| `reject` | Descarta el paquete y responde con un error. El cliente ve *connection refused* de inmediato. |
| `limit` | Permite la conexión, pero bloquea una IP que intente 6 o más conexiones en 30 segundos. |
| Perfil de aplicación | Archivo en `/etc/ufw/applications.d/` que agrupa puertos con un nombre, por ejemplo `OpenSSH`. |

UFW trabaja a nivel de red, antes de que el paquete llegue a SSH. Por eso funciona igual con la activación por socket de systemd descrita en [Acceso SSH](./01-acceso-ssh.md): lo que se filtra es el puerto `22`, sin importar si lo atiende `ssh.socket` o `ssh.service`.

## 4. Estado inicial

Antes de cambiar nada, se comprueba que UFW esté instalado y cuál es su estado:

```bash
dpkg -l ufw
sudo ufw status verbose
```

En Ubuntu Server, UFW viene instalado pero **inactivo**. Salida esperada:

```text
Status: inactive
```

Si no estuviera instalado:

```bash
sudo apt update
sudo apt install ufw
```

También se revisa que IPv6 esté habilitado en UFW, ya que el puerto 22 escucha en IPv4 e IPv6:

```bash
grep '^IPV6=' /etc/default/ufw
```

Salida esperada:

```text
IPV6=yes
```

Con `IPV6=yes`, cada regla se crea también para IPv6 (las líneas que terminan en `(v6)`).

## 5. Políticas por defecto

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
```

- `deny incoming`: toda conexión entrante que no tenga una regla explícita se descarta.
- `allow outgoing`: el servidor puede iniciar conexiones hacia afuera (actualizaciones con `apt`, DNS, `ping`, etc.).

Mientras UFW esté inactivo, estas políticas quedan guardadas pero no se aplican. Todavía no se corta ninguna conexión.

## 6. Permitir SSH antes de activar el firewall

> **Importante:** si se activa UFW con `deny incoming` **sin** una regla para SSH, la sesión remota se corta y la única vía de recuperación es la consola de VirtualBox. Por eso la regla se agrega primero.

Se listan los perfiles disponibles:

```bash
sudo ufw app list
sudo ufw app info OpenSSH
```

El perfil `OpenSSH` corresponde a `22/tcp`. Se agrega la regla con límite de intentos:

```bash
sudo ufw limit OpenSSH comment 'SSH desde Windows via NAT'
```

Se eligió `limit` en lugar de `allow` porque, además de permitir SSH, frena intentos repetidos de conexión desde una misma IP. Como la autenticación por contraseña ya está deshabilitada (ver [Autenticación por clave](./02-autenticacion-por-clave-y-hardening.md)), esto es una capa adicional, no un reemplazo.

> **Nota:** en este laboratorio todas las conexiones desde Windows llegan con origen `10.0.2.2`. Abrir más de 6 sesiones SSH en 30 segundos (por ejemplo, con scripts o con un cliente que abre varias conexiones) puede activar el límite y bloquear temporalmente el acceso. Si eso molesta, se puede cambiar por `sudo ufw allow OpenSSH`.

Antes de activar, se revisan las reglas agregadas y lo que UFW aplicaría:

```bash
sudo ufw show added
sudo ufw --dry-run enable
```

Salida esperada de `show added`:

```text
Added user rules (see 'ufw status' for running firewall):
ufw limit OpenSSH comment 'SSH desde Windows via NAT'
```

## 7. Activación

Se mantiene abierta la sesión SSH actual como vía de recuperación, igual que en la práctica de endurecimiento de SSH.

```bash
sudo ufw enable
```

UFW advierte que puede interrumpir conexiones SSH existentes y pide confirmación con `y`. Como la regla para `OpenSSH` ya existe, la sesión no se corta.

Activar UFW también lo habilita al arranque del sistema:

```bash
systemctl is-enabled ufw
```

Salida esperada:

```text
enabled
```

## 8. Verificación con `ufw status verbose`

```bash
sudo ufw status verbose
```

Salida esperada:

```text
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
22/tcp (OpenSSH)           LIMIT IN    Anywhere                   # SSH desde Windows via NAT
22/tcp (OpenSSH (v6))      LIMIT IN    Anywhere (v6)              # SSH desde Windows via NAT
```

Interpretación:

- `Status: active`: el firewall está aplicando las reglas.
- `Logging: on (low)`: se registran los paquetes bloqueados, con nivel bajo de detalle.
- `deny (incoming)`: lo entrante se descarta salvo excepción.
- `allow (outgoing)`: lo saliente está permitido.
- `disabled (routed)`: el servidor no reenvía tráfico entre redes (no actúa como router).
- `LIMIT IN` en `22/tcp`: SSH está permitido con límite de intentos, en IPv4 e IPv6.

Para ver las reglas con número (útil para borrarlas después):

```bash
sudo ufw status numbered
```

## 9. Prueba desde Windows

Con la sesión anterior todavía abierta, se abre una **nueva** ventana de PowerShell y se conecta igual que en la práctica anterior:

```powershell
ssh -i "$env:USERPROFILE\.ssh\id_ed25519_srv-linux01" -p 2222 lucacoss@127.0.0.1
```

Dentro de la nueva sesión:

```bash
hostname
    srv-linux01
whoami
    lucacoss
```

Si ambos comandos responden correctamente, el firewall está activo y SSH sigue accesible desde Windows. Recién entonces se puede cerrar la sesión de recuperación.

> **Ojo con `Test-NetConnection`:** un `Test-NetConnection 127.0.0.1 -Port 2222` desde Windows puede dar `TcpTestSucceeded : True` aunque UFW esté bloqueando el puerto 22. Esto pasa porque es VirtualBox, en Windows, quien acepta la conexión en el puerto 2222 antes de reenviarla a la VM. La prueba válida es una sesión SSH real.

## 10. Revisión de registros del firewall

Con `Logging: on (low)`, los paquetes bloqueados se registran con el prefijo `[UFW BLOCK]`:

```bash
sudo tail -n 20 /var/log/ufw.log
sudo journalctl -k --since "10 minutes ago" --no-pager | grep 'UFW BLOCK'
```

Ejemplo del formato de una línea:

```text
[UFW BLOCK] IN=enp0s3 OUT= MAC=... SRC=10.0.2.2 DST=10.0.2.15 ... PROTO=TCP SPT=51453 DPT=80 ...
```

- `SRC`: origen del paquete.
- `DST`: destino (la VM).
- `DPT`: puerto de destino que se intentó alcanzar.

Esto complementa la [auditoría de registros](./03-auditoria-de-registros.md): los registros de SSH muestran lo que pasó dentro del servicio, y los de UFW muestran lo que nunca llegó a un servicio.

## 11. Diagnóstico si deja de funcionar

### En Ubuntu Server (desde la consola de VirtualBox)

```bash
sudo ufw status verbose
sudo ss -tlnp | grep ':22'
sudo tail -n 20 /var/log/ufw.log
```

- Si no hay regla para `22/tcp`, agregarla con `sudo ufw limit OpenSSH`.
- Si aparecen líneas `[UFW BLOCK]` con `DPT=22` y `SRC=10.0.2.2`, revisar si se activó el límite por demasiadas conexiones seguidas.
- Como último recurso, desactivar temporalmente el firewall con `sudo ufw disable`, recuperar el acceso y corregir las reglas.

### En Windows

```powershell
ssh -vvv -p 2222 lucacoss@127.0.0.1
```

- **Connection timed out:** típico de un `deny` de UFW (el paquete se descarta sin respuesta).
- **Connection refused:** el puerto no tiene servicio escuchando o hay una regla `reject`.
- **Permission denied:** el firewall dejó pasar la conexión; el problema está en la autenticación.

## 12. Comandos de referencia

| Propósito | Comando |
|---|---|
| Ver estado detallado | `sudo ufw status verbose` |
| Ver reglas numeradas | `sudo ufw status numbered` |
| Políticas por defecto | `sudo ufw default deny incoming` / `sudo ufw default allow outgoing` |
| Permitir SSH con límite | `sudo ufw limit OpenSSH` |
| Revisar reglas antes de activar | `sudo ufw show added` |
| Activar / desactivar | `sudo ufw enable` / `sudo ufw disable` |
| Borrar una regla | `sudo ufw delete <número>` |
| Ver bloqueos | `sudo tail -n 20 /var/log/ufw.log` |

## 13. Seguridad y buenas prácticas

- Agregar siempre la regla de SSH **antes** de `ufw enable`.
- Mantener una sesión abierta y tener a mano la consola de VirtualBox al cambiar reglas.
- Abrir solo los puertos que se usan. Cuando se agreguen servicios (por ejemplo, Nginx), sumar una regla específica para cada uno.
- No usar `sudo ufw reset` sin revisar antes: borra todas las reglas y desactiva el firewall.
- La regla NAT de VirtualBox sigue escuchando solo en `127.0.0.1`, así que el puerto no queda expuesto a otras interfaces de Windows. UFW agrega una segunda capa dentro de la VM.
- El firewall no reemplaza el endurecimiento de SSH; ambas medidas se complementan.
