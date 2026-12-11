# Security

Documentación relacionada con la seguridad del servidor `srv-linux01`.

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