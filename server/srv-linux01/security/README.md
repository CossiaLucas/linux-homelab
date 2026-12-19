# Security

Documentación relacionada con la seguridad del servidor `srv-linux01`.

---

## Prácticas documentadas

1. [Acceso remoto por SSH desde Windows](./01-acceso-ssh.md)
2. [Autenticación por clave pública y hardening de SSH](./02-autenticacion-por-clave-y-hardening.md)
3. [Auditoría de registros de autenticación SSH](./03-auditoria-de-registros.md)
4. [Firewall con UFW](./04-firewall-ufw.md) (pendiente de validación)
5. [Detección de intentos fallidos de SSH y PermitRootLogin](./05-intentos-fallidos-ssh.md) (pendiente de validación)

---

## Objetivos

Practicar conceptos básicos de seguridad en servidores Linux:

- Usuarios.
- Grupos.
- Permisos.
- Principio de mínimo privilegio.
- SSH.
- Firewall.
- Actualizaciones.
- Logs.
- Servicios activos.

---

## Objetivos alcanzados

* [Acceso remoto por SSH desde Windows](./01-acceso-ssh.md)

* [Autenticación por clave pública y hardening de SSH](./02-autenticacion-por-clave-y-hardening.md)

* [Auditoría de registros de autenticación SSH](./03-auditoria-de-registros.md)

---

## Usuarios

Se deberá evitar utilizar privilegios administrativos innecesariamente.

Las tareas administrativas deberán realizarse mediante `sudo` cuando corresponda.

---

## Permisos

Se deberán revisar periódicamente:

```bash
ls -l
```