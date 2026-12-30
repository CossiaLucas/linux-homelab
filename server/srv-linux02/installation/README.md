# Instalación de `srv-linux02`

## 1. Objetivo

Crear la segunda VM del laboratorio con Ubuntu Server y poder entrar por SSH desde el equipo anfitrión, que ahora usa CachyOS (Linux).

### 1.1 Estado

**Pendiente de validación.** Al ejecutarla, completar la sección [Resultado](#7-resultado) con las salidas reales.

## 2. Decisiones

- **Instalación nueva, sin clonar `srv-linux01`.** Un clon hereda el `machine-id`, las claves de host de SSH, el hostname y las claves autorizadas. Habría que regenerar todo eso para que sean dos servidores distintos.
- **Mismos recursos que `srv-linux01`.** Con las dos VMs encendidas se usan 4 GB de RAM del anfitrión.
- **Solo NAT durante la instalación.** La red interna se agrega en la [guía siguiente](../networking/01-red-interna.md), así el instalador ve una única interfaz.

> Los comandos marcados como **anfitrión** se ejecutan en CachyOS. Funcionan igual en `fish` (la shell por defecto de CachyOS) y en `bash`.

## 3. Descargar y verificar la imagen

Si todavía está la ISO usada para `srv-linux01`, se puede reutilizar cambiando la ruta más abajo.

**Anfitrión:**

```bash
mkdir -p ~/isos
cd ~/isos
curl -LO https://releases.ubuntu.com/26.04/ubuntu-26.04.1-live-server-amd64.iso
curl -LO https://releases.ubuntu.com/26.04/SHA256SUMS
sha256sum --ignore-missing -c SHA256SUMS
```

La última línea debe terminar en `OK` (o `La suma coincide`). Si no coincide, borrar la ISO y descargarla de nuevo.

## 4. Crear la VM

**Anfitrión:**

```bash
VBoxManage list vms
VBoxManage createvm --name=srv-linux02 --ostype=Ubuntu_64 --register
VBoxManage modifyvm srv-linux02 --cpus=2 --memory=2048 --vram=16 --chipset=piix3 --graphicscontroller=vmsvga --nic1=nat
VBoxManage createmedium disk --filename="$HOME/VirtualBox VMs/srv-linux02/srv-linux02.vdi" --size=25600 --format=VDI
VBoxManage storagectl srv-linux02 --name=SATA --add=sata --controller=IntelAhci --portcount=2
VBoxManage storageattach srv-linux02 --storagectl=SATA --port=0 --device=0 --type=hdd --medium="$HOME/VirtualBox VMs/srv-linux02/srv-linux02.vdi"
VBoxManage storageattach srv-linux02 --storagectl=SATA --port=1 --device=0 --type=dvddrive --medium="$HOME/isos/ubuntu-26.04.1-live-server-amd64.iso"
```

`VBoxManage list vms` debe mostrar `srv-linux01` con ese nombre exacto; si tiene otro, usarlo en los comandos de las próximas guías.

### 4.1 Redirección de puerto para SSH

`srv-linux01` ya usa el puerto `2222` del anfitrión, así que `srv-linux02` usa el `2223`:

```bash
VBoxManage modifyvm srv-linux02 --nat-pf1=ssh,tcp,127.0.0.1,2223,,22
```

El puerto escucha solo en `127.0.0.1`: ningún otro equipo de la red puede usarlo.

## 5. Instalar Ubuntu Server

```bash
VBoxManage startvm srv-linux02
```

Se siguen los mismos pasos que en la [instalación de `srv-linux01`](../../srv-linux01/installation/README.md), con estos valores:

| Pantalla | Valor |
|---|---|
| Idioma / teclado | English / Spanish (Latin America) |
| Tipo de instalación | Ubuntu Server |
| Red | `enp0s3` por DHCP |
| Proxy | Vacío |
| Disco | Disco completo, sin LVM ni cifrado |
| Hostname | `srv-linux02` |
| Usuario | `lucacoss` |
| SSH | Instalar OpenSSH server y **permitir contraseña** |
| Snaps | Ninguno |

La contraseña por SSH se permite solo para copiar las claves públicas. Se deshabilita en la [guía de SSH y UFW](../security/01-ssh-y-ufw-por-origen.md#6-deshabilitar-la-contraseña-en-srv-linux02).

Al terminar, reiniciar y presionar `Enter` cuando pida quitar el medio de instalación.

## 6. Verificar

**Anfitrión:**

```bash
ssh -p 2223 lucacoss@127.0.0.1
```

**srv-linux02:**

```bash
hostnamectl
lscpu | grep '^CPU(s)'
free -h
df -h /
ip -br addr
systemctl is-active ssh.socket
sudo apt update && sudo apt upgrade
```

Qué mirar: hostname `srv-linux02`, 2 CPU, unos 2 GB de RAM, `enp0s3` con `10.0.2.15/24` y `ssh.socket` en `active`.

> Las dos VMs tienen `10.0.2.15` y no hay conflicto: cada una está en su propia red NAT, aislada de la otra.

### 6.1 Si algo falla

| Síntoma | Qué revisar |
|---|---|
| `VT-x is being used by another hypervisor` | Hay otra herramienta usando KVM (GNOME Boxes, virt-manager, un emulador). Cerrarla y volver a iniciar la VM. |
| `Connection refused` en el puerto `2223` | Que la VM esté encendida y la regla exista: `VBoxManage showvminfo srv-linux02 \| grep Rule`. |
| La VM vuelve a abrir el instalador | Apagarla y quitar la ISO: `VBoxManage storageattach srv-linux02 --storagectl=SATA --port=1 --device=0 --type=dvddrive --medium=emptydrive`. |

## 7. Resultado

*Completar con las salidas reales y una captura en `screenshots/installation/`.*

Siguiente paso: [Red interna con IPs estáticas](../networking/01-red-interna.md).
