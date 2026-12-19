# Detección de intentos fallidos de autenticación SSH

## 1. Objetivo

Aprender a reconocer en los registros de `srv-linux01` los intentos de autenticación SSH rechazados, distinguirlos de mensajes de otros componentes y relacionar cada intento con lo que se hizo desde el cliente.

Como segunda parte, evaluar y aplicar `PermitRootLogin no`, que quedó pendiente en la práctica de [hardening de SSH](./02-autenticacion-por-clave-y-hardening.md).

### 1.1 Estado

**Pendiente de validación:** este documento describe el procedimiento y las salidas esperadas. Al ejecutarlo en `srv-linux01`, reemplazar los bloques marcados como *salida esperada* por las salidas reales y agregar una captura en `screenshots/security/`.

## 2. Entorno

- **Servidor:** `srv-linux01` (Ubuntu Server 26.04 LTS).
- **Cliente:** Windows PowerShell, `ssh -p 2222 lucacoss@127.0.0.1`.
- **Origen que ve el servidor:** `10.0.2.2` (gateway del NAT de VirtualBox).
- **Configuración efectiva de partida:** clave pública habilitada; contraseña e interactiva por teclado deshabilitadas; `PermitRootLogin prohibit-password`.
- **Firewall:** UFW con `limit` sobre SSH, si ya se validó la [práctica de UFW](./04-firewall-ufw.md).

## 3. Estado inicial

### 3.1 Servicio y configuración efectiva

```bash
systemctl is-active ssh.socket
systemctl is-active ssh.service
sudo sshd -T | grep -E '^(pubkeyauthentication|passwordauthentication|kbdinteractiveauthentication|permitrootlogin|loglevel|maxauthtries) '
```

Salida esperada:

```text
permitrootlogin prohibit-password
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no
loglevel INFO
maxauthtries 6
```

### 3.2 Buscar evidencia existente

Antes de provocar nada, se revisa si ya hay intentos fallidos registrados:

```bash
sudo grep -Ei 'sshd.*(failed|invalid user|authentication failure|maximum authentication attempts|preauth)' /var/log/auth.log | tail -n 30
sudo journalctl --since "7 days ago" --no-pager | grep -Ei 'sshd.*(failed|invalid user|authentication failure|maximum authentication attempts|preauth)'
```

En la [auditoría anterior](./03-auditoria-de-registros.md) no se observaron intentos fallidos. Como el servidor solo es accesible desde Windows a través de `127.0.0.1:2222`, es esperable que siga sin haberlos: nadie más puede llegar al puerto. Registrar el resultado real.

## 4. Pruebas controladas desde Windows

Para tener evidencia concreta, se generan intentos fallidos propios, conocidos y acotados. Cada prueba se hace por separado y después se consultan los registros.

> **Importante:** si UFW tiene la regla `limit`, más de 6 conexiones en 30 segundos desde `10.0.2.2` bloquean SSH temporalmente. Dejar unos segundos entre prueba y prueba, y mantener abierta la sesión de administración.

Para consultar los registros de cada prueba, desde la sesión SSH abierta:

```bash
sudo journalctl --since "2 minutes ago" --no-pager | grep -E 'sshd-session|sshd\['
```

Anotar la hora de cada prueba para poder relacionarla con los registros.

### 4.1 Prueba 1: usuario inexistente

```powershell
ssh -p 2222 usuarioinexistente@127.0.0.1
```

En el cliente:

```text
usuarioinexistente@127.0.0.1: Permission denied (publickey).
```

Registros esperados en el servidor (pueden variar en detalle):

```text
sshd-session[...]: Invalid user usuarioinexistente from 10.0.2.2 port 5xxxx
sshd-session[...]: Connection closed by invalid user usuarioinexistente 10.0.2.2 port 5xxxx [preauth]
```

- `Invalid user`: el nombre no existe en el sistema. Es el patrón típico de los escaneos automáticos que prueban usuarios comunes (`admin`, `test`, `oracle`).
- `[preauth]`: la conexión terminó antes de completar la autenticación.

### 4.2 Prueba 2: usuario válido con una clave no autorizada

Se crea una clave descartable en Windows que **no** está en `authorized_keys`:

```powershell
ssh-keygen -t ed25519 -f "$env:TEMP\clave-no-autorizada" -N '""' -C "prueba-rechazo"
ssh -i "$env:TEMP\clave-no-autorizada" -o IdentitiesOnly=yes -p 2222 lucacoss@127.0.0.1
```

`IdentitiesOnly=yes` obliga al cliente a ofrecer solo esa clave, para que no use la clave válida por su cuenta.

En el cliente:

```text
lucacoss@127.0.0.1: Permission denied (publickey).
```

Registros esperados en el servidor (pueden variar en detalle):

```text
sshd-session[...]: Connection closed by authenticating user lucacoss 10.0.2.2 port 5xxxx [preauth]
```

Con `LogLevel INFO` (el valor por defecto), una clave rechazada suele aparecer como `Connection closed by authenticating user` y no necesariamente como `Failed publickey`. La diferencia con la prueba 1 es que el usuario existe (`authenticating user` en lugar de `invalid user`).

Al terminar, borrar la clave descartable:

```powershell
Remove-Item "$env:TEMP\clave-no-autorizada", "$env:TEMP\clave-no-autorizada.pub"
```

### 4.3 Prueba 3: intentar entrar con contraseña

```powershell
ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no -p 2222 lucacoss@127.0.0.1
```

En el cliente:

```text
lucacoss@127.0.0.1: Permission denied (publickey).
```

El cliente ni siquiera llega a pedir una contraseña: el servidor anuncia que solo acepta `publickey`. Por eso, con `PasswordAuthentication no`, **no deberían aparecer** líneas `Failed password`. Esta prueba confirma desde afuera lo que `sshd -T` muestra desde adentro.

### 4.4 Prueba 4 (opcional): registro más detallado con `LogLevel VERBOSE`

Con `LogLevel VERBOSE`, `sshd` registra la huella de la clave usada en cada intento, lo que permite saber **qué** clave se aceptó o rechazó. Es útil para auditoría.

Agregar al archivo de hardening:

```bash
echo 'LogLevel VERBOSE' | sudo tee -a /etc/ssh/sshd_config.d/00-local-hardening.conf
sudo sshd -t
```

Aplicar y repetir la prueba 4.2 (ver [sección 5.3](#53-aplicar-el-cambio) para cómo recargar el servicio). Registrar qué líneas nuevas aparecen y si ahora se ve `Failed publickey` con la huella `SHA256:...` de la clave descartable.

## 5. `PermitRootLogin no`

### 5.1 Por qué

`prohibit-password` impide que `root` entre con contraseña, pero permitiría entrar como `root` con una clave si alguien la agregara en `/root/.ssh/authorized_keys`. En este laboratorio la administración se hace con `lucacoss` y `sudo`, así que no hay ningún motivo para que `root` entre por SSH. Con `PermitRootLogin no`:

- Cada acción administrativa queda asociada a un usuario con nombre en los registros de `sudo`.
- Se elimina una vía de acceso que no se usa.

### 5.2 Comprobar el estado de `root`

```bash
sudo ls -la /root/.ssh 2>/dev/null || echo "root no tiene directorio .ssh"
sudo passwd -S root
```

`passwd -S root` debería mostrar `L` (cuenta bloqueada para contraseña), que es lo habitual en Ubuntu. Registrar el resultado.

### 5.3 Aplicar el cambio

Se agrega la directiva al archivo propio de hardening, no al de cloud-init:

```bash
echo 'PermitRootLogin no' | sudo tee -a /etc/ssh/sshd_config.d/00-local-hardening.conf
sudo cat /etc/ssh/sshd_config.d/00-local-hardening.conf
sudo sshd -t
```

`sshd -t` no debería mostrar nada. Luego:

```bash
systemctl is-active ssh.service
```

- Si responde `active`, recargar la configuración: `sudo systemctl reload ssh.service`.
- Si responde `inactive`, no hace falta hacer nada: el socket arrancará el servicio con la configuración nueva en la próxima conexión.

> **Importante:** mantener abierta la sesión actual hasta comprobar que una conexión nueva funciona.

### 5.4 Verificar

Configuración efectiva:

```bash
sudo sshd -T | grep -E '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication|loglevel) '
```

Salida esperada:

```text
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no
loglevel VERBOSE    # o INFO si no se hizo la prueba 4.4
```

Desde Windows, en una terminal nueva:

```powershell
ssh -p 2222 lucacoss@127.0.0.1     # debe funcionar
ssh -p 2222 root@127.0.0.1         # debe ser rechazado
```

Y en el servidor, revisar cómo quedó registrado el intento de `root`:

```bash
sudo journalctl --since "2 minutes ago" --no-pager | grep -E 'sshd-session|sshd\['
```

## 6. Interpretación de eventos

| Evento | Qué significa | ¿Se espera en este servidor? |
|---|---|---|
| `Accepted publickey for <usuario>` | Autenticación por clave aceptada. | Sí, en cada acceso normal. |
| `Invalid user <nombre>` | Se intentó un usuario que no existe. | Solo en la prueba 4.1. |
| `Connection closed by authenticating user <usuario> ... [preauth]` | Usuario válido que no completó la autenticación (por ejemplo, clave rechazada). | En la prueba 4.2. |
| `Failed publickey for <usuario>` | Clave rechazada, con detalle. | Posible con `LogLevel VERBOSE`. |
| `Failed password for <usuario>` | Contraseña rechazada. | No, porque la contraseña está deshabilitada. |
| `maximum authentication attempts exceeded` | Se superó `MaxAuthTries` en una conexión. | No, salvo un cliente con muchas claves cargadas. |
| `[UFW LIMIT BLOCK]` en `/var/log/ufw.log` | UFW frenó conexiones repetidas. | Solo si se hacen muchas pruebas seguidas. |

Regla que se mantiene de la [auditoría anterior](./03-auditoria-de-registros.md): un evento se clasifica por el proceso que lo generó y su contexto, no por contener la palabra `Failed`.

## 7. Problemas encontrados

*Completar con lo que haya surgido al ejecutar la práctica.*

## 8. Resultado final

*Completar después de ejecutar la práctica: qué pruebas se hicieron, qué líneas reales aparecieron para cada una y la configuración efectiva final de SSH.*

## 9. Comandos de referencia

| Propósito | Comando |
|---|---|
| Configuración efectiva | `sudo sshd -T \| grep -E '^(permitrootlogin\|passwordauthentication\|loglevel) '` |
| Validar sintaxis | `sudo sshd -t` |
| Buscar intentos fallidos | `sudo grep -Ei 'sshd.*(failed\|invalid user\|preauth)' /var/log/auth.log \| tail -n 30` |
| Eventos recientes de SSH | `sudo journalctl --since "2 minutes ago" --no-pager \| grep -E 'sshd-session\|sshd\['` |
| Recargar SSH | `sudo systemctl reload ssh.service` |
| Estado de la cuenta root | `sudo passwd -S root` |

## 10. Próximos pasos

- Con más de una VM, repetir las pruebas desde `srv-linux02` para ver intentos con un origen distinto a `10.0.2.2`.
- Evaluar `fail2ban` cuando exista un servicio expuesto a más de un cliente.
- Automatizar el resumen de estos eventos en un script `log-analyzer.sh`.
