# Documentation

Documentación general relacionada con decisiones, metodología y evolución del Linux Homelab.

---

## Objetivos

Esta sección contiene documentación que no pertenece directamente a un servidor específico.

Ejemplos:

- Decisiones de arquitectura.
- Cambios importantes.
- Justificación de tecnologías.
- Metodología.
- Evolución del laboratorio.

---

## Estructura

```text
docs/
├── README.md
├── 01-decisions.md
├── 02-validacion-inicial-paquetes.md
├── 03-usuarios-grupos.md
├── 04-directorios.md
└── 05-autenticacion-ssh.md
```

## Índice

| Documento | Contenido |
|---|---|
| [01-decisions.md](./01-decisions.md) | Decisiones de arquitectura (ADR) del laboratorio. |
| [02-validacion-inicial-paquetes.md](./02-validacion-inicial-paquetes.md) | Actualización y validación inicial de paquetes con APT. |
| [03-usuarios-grupos.md](./03-usuarios-grupos.md) | Grupos secundarios, diferencias de permisos y `umask`. |
| [04-directorios.md](./04-directorios.md) | Jerarquía de directorios de Linux y rutas relativas/absolutas. |
| [05-autenticacion-ssh.md](./05-autenticacion-ssh.md) | Conceptos de autenticación SSH: clave pública, passphrase y directivas de OpenSSH. |