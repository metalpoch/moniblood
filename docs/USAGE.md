# Guía de uso — moniblood

`moniblood` es un monitor de recursos de terminal escrito en [Blood](https://blood-lang.org/).
Esta guía cubre la instalación, los modos de ejecución, las vistas, los atajos de teclado, el
origen de cada métrica, la interpretación de los colores y la solución de problemas habituales.

## 1. Instalación

### 1.1 Blood

Se recomienda el instalador oficial de Blood (Linux x86-64 / arm64 según disponibilidad de
toolchain):

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh | sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version
```

El proyecto usa Blood `0.0.22` o superior. Para compilar y ejecutar binarios nativos hace falta
Clang 16+ (`BLOOD_CC`); para pruebas puras no es necesario.

### 1.2 Proyecto

```sh
git clone https://github.com/metalpoch/moniblood.git
cd moniblood
blood check
blood test --engine vm
```

`blood check` valida el código y `blood test --engine vm` ejecuta las pruebas en la VM de Blood
sin requerir Clang.

## 2. Modos de ejecución

### 2.1 TUI interactiva

```sh
blood run
blood run -- --view dashboard   # dashboard | pro | procs
blood run -- --view=pro
```

La TUI usa `pkg/tui` y requiere una terminal interactiva (`stdin` y `stdout` conectados a una
TTY). La vista inicial por defecto es **Dashboard**; `--view` (o `--view=...`) permite arrancar
en otra vista. Valores no reconocidos se ignoran y mantienen la vista por defecto.

### 2.2 Snapshot de texto

```sh
blood run -- --snapshot
```

`--snapshot` fuerza la salida de texto sin TUI. Además, si `stdin` o `stdout` no son una TTY
(por ejemplo en una tubería o en CI), `moniblood` entra automáticamente en modo snapshot para no
intentar inicializar la terminal.

- El módulo `src/ui/snapshot.blood` genera una instantánea completa de ~80 columnas con
  secciones `CPU`, `MEMORIA`, `GPU`, `RED`, `DISCOS` y `PROCESOS` (top 5 por RSS), en texto plano
  o con ANSI 24-bit opcional (`render_snapshot(data, color)` / `render_snapshot_plain(data)`).
- Estado de integración: `main.blood` aún muestra el resumen de memoria en modo snapshot; la
  conexión del snapshot completo con los colectores está en curso.
- `--once` (captura única y salida) está previsto en la misma integración.

## 3. Vistas

### 3.1 Dashboard (`1`)

Resumen de solo lectura para consultar de un vistazo. En la interfaz actual muestra tarjetas de
**CPU**, **RAM**, **GPU**, **RED** y **DISCOS** con sus barras de uso; el módulo de memoria ya
está conectado y el resto de tarjetas están preparadas para recibir los colectores.

En la vista objetivo (`v0.2.0`) cada tarjeta mostrará valor principal, barra de progreso y
detalle, junto con sparklines (`▁▂▃▄▅▆▇█`) para las series relevantes.

### 3.2 Pro (`2`)

Vista detallada con tarjetas y desplazamiento vertical. La vista está implementada en
`src/ui/pro.blood`; su conexión con el shell y los colectores está en integración. Secciones:

- **NÚCLEOS**: carga total y por núcleo en rejilla (hasta 16 núcleos visibles; si hay más,
  indica cuántos quedan ocultos), carga media 1/5/15 minutos y uptime.
- **MEMORIA**: uso total y barra de uso, total/usada/disponible, swap usada/total con barra y
  desglose de `buffers`, `cached`, `shmem`, `slab`, `dirty` y `swap cached`.
- **GPU**: una entrada por tarjeta con nombre, vendor, PCI, driver, VRAM usada/total y
  porcentaje, uso de GPU, temperatura y potencia cuando están disponibles.
- **RED**: tabla por interfaz con estado, velocidad de enlace, MAC y contadores RX/TX; las
  interfaces loopback se marcan como `loopback`. Líneas opcionales de tasa RX/TX por segundo.
- **DISCOS**: tabla de dispositivos montados con punto de montaje, sistema de archivos,
  usado/total, porcentaje y barra; línea de I/O por dispositivo (lecturas/escrituras/ms, hasta
  cuatro dispositivos y contador de ocultos).

### 3.3 Procesos (`3`)

Vista interactiva implementada en `src/ui/procs_view.blood` (integración con el shell y envío
real de señales en curso). Incluye:

- Barra de filtro y orden (`PID`, `RSS`, `NOMBRE`; indicador `↑`/`↓`).
- Tabla con `PID`, `PPID`, `UID`, `ESTADO`, `HILOS`, `RSS` y `PROCESO/CMD` (usa la línea de
  comandos completa cuando existe y `comm` como alternativa).
- Selección resaltada y línea de detalle del proceso seleccionado; el proceso propio del monitor
  se marca como `(actual)`.
- Diálogo modal de confirmación para `SIGTERM` (`x`) o `SIGKILL` (`X`) con `y`/`n`. Las
  protecciones impiden señalar PID `0`/`1`, el propio proceso, procesos fuera de rango o
  zombies/terminados.

## 4. Atajos de teclado

### 4.1 Globales

| Tecla | Acción |
|-------|--------|
| `1` | Vista Dashboard |
| `2` | Vista Pro |
| `3` | Vista Procesos |
| `Tab` | Siguiente vista |
| `Shift+Tab` | Vista anterior |
| `q` | Salir del shell o de la vista según el modo |
| `?` | Ayuda contextual (prevista para `v1.0.0`; no conectada todavía) |

### 4.2 Vista Procesos

| Tecla | Acción |
|-------|--------|
| `↑` / `↓` | Mover selección una fila |
| `k` / `j` | Mover selección una fila (estilo vi) |
| `PgUp` / `PgDn` | Desplazar una página (10 filas) |
| `Home` / `End` | Ir al primer / último proceso visible |
| `s` | Ciclar orden: PID → RSS → NOMBRE |
| `r` | Invertir el sentido del orden |
| `/` | Entrar en modo filtro (comm, cmdline o PID) |
| `Enter` | Aplicar filtro y volver al listado |
| `Esc` | Salir del filtro o cancelar confirmación |
| `⌫` (Backspace) | Borrar el último carácter del filtro |
| `x` | Solicitar `SIGTERM` para el proceso seleccionado |
| `X` | Solicitar `SIGKILL` para el proceso seleccionado |
| `y` / `Y` | Confirmar la señal pendiente |
| `n` / `N` | Cancelar la señal pendiente |
| `q` | Salir de la vista de procesos |

Los combinaciones con `Ctrl` o `Alt` se ignoran en la vista de procesos.

## 5. Origen de las métricas

| Métrica | Fuente | Notas |
|---------|--------|-------|
| CPU y núcleos | `/proc/stat` | Contadores en ticks; el uso se calcula entre dos muestras. `iowait` cuenta como ocioso. |
| Carga media | `/proc/loadavg` | Valores de 1, 5 y 15 minutos. |
| Uptime | `/proc/uptime` | Segundos desde el arranque. |
| Memoria y swap | `/proc/meminfo` | `MemTotal`, `MemAvailable`, `SwapTotal`, `SwapFree`, `Buffers`, `Cached`, `Shmem`, `Dirty`, `Slab`, `SwapCached`. La usada cae a `total - disponible` si no viene explícita. |
| GPU AMD/Intel/NVIDIA | `/sys/class/drm/card*` | Vendor PCI (`1002`, `10de`, `8086`), VRAM total/usada, uso, `uevent` (driver/PCI) e `hwmon` (temperatura/potencia) cuando existe. |
| GPU NVIDIA (opcional) | `nvidia-smi` | Consulta CSV `--query-gpu=name,pci.bus_id,memory.total,memory.used,utilization.gpu,temperature.gpu,power.draw --format=csv,noheader,nounits`; se fusiona con `sysfs`. Si falla, se omite. |
| Red | `/proc/net/dev` + `/sys/class/net/<if>/` | Contadores RX/TX, paquetes, errores y drops; estado, velocidad y MAC desde `sysfs`. `lo` se marca como loopback. |
| Discos montados | `/proc/mounts` + `df -B1` | `/proc/mounts` filtra pseudo-filesystems (proc, sysfs, tmpfs, devtmpfs, cgroup*, overlay…) y conserva FS reales (ext2/3/4, xfs, btrfs, f2fs, vfat, ntfs, exfat, zfs, nfs, cifs, fuseblk, etc.). `df -B1 --output=source,fstype,size,used,avail,target` aporta tamaño/uso; si falla, se cae a `/proc/mounts` sin uso. |
| I/O de discos | `/proc/diskstats` | Por dispositivo: lecturas/escrituras, sectores (512 B) y tiempo de I/O en ms. |
| Procesos | `/proc/<pid>/` | `stat` (estado, ppid, hilos, RSS en páginas), `status` (`Uid`, `VmRSS`), `cmdline` y `comm`. Los procesos que desaparecen durante el escaneo se omiten. |

Todas las funciones de parseo son puras y se prueban con texto de muestra; los lectores de
`/proc` y `/sys` son tolerantes a archivos ausentes o ilegibles siempre que sea posible.

## 6. Colores y estética

La paleta está centralizada en `src/ui/theme.blood` y deriva de `docs/DESIGN.md`. Nunca se
hardcodean colores en las vistas.

| Token | Hex | Uso |
|-------|-----|-----|
| `ground` | `#0a0a0a` | Fondo general y de tarjetas |
| `ink` | `#f2f2f2` | Texto principal, títulos y valores |
| `ink_dim` | `#a0a0a0` | Texto secundario y detalles |
| `ink_faint` | `#666666` | Etiquetas, unidades y ayudas |
| `rule` | `#262626` | Separadores `─` y bordes finos |
| `red` | `#dc1f3a` | Acento principal, barras de uso alto, `SIGKILL`/alertas |
| `red_kick` | `#f4475f` | Énfasis, `▸`, teclas y valores críticos |
| `red_dim` | `#4c1f2e` | Pista de barras `░` y fondo de selección |
| `ok` | `#7fb88a` | Estados sanos (uso bajo, interfaz `up`) |

Cómo interpretar:

- Las barras de uso tienen relleno `█` y pista `░`; el color del relleno pasa a rojo a partir
  del 70 % de uso y el valor se enfatiza en `red_kick` a partir del 85 %.
- En la vista de red, `up` se pinta en `ok`, `down` en rojo y el estado desconocido/loopback en
  tonos apagados.
- La selección de procesos usa fondo `red_dim` y texto `ink`.
- El rojo marca lo que importa (alertas, acciones destructivas, uso alto); no es decoración.
- En el snapshot de texto, `color=false` no emite códigos ANSI; `color=true` usa colores
  24-bit equivalentes a los tokens de `theme.blood`.

## 7. Solución de problemas

### `blood: command not found`

Añade el binario a la sesión:

```sh
export PATH="$HOME/.blood/bin:$PATH"
```

### Sin Clang o fallo al compilar en nativo

`blood build`, `blood run` nativo y `blood test` nativo requieren Clang 16+ (`BLOOD_CC`). Para
trabajar sin Clang usa:

```sh
blood check
blood test --engine vm
```

Si solo quieres validar la lógica en herramientas/CI, `--engine vm` es suficiente.

### La TUI no arranca o la salida se corta

`moniblood` necesita una TTY para la TUI. Si ejecutas desde un pipe, CI o un entorno sin
terminal, entra automáticamente en modo snapshot. Para forzar el modo texto:

```sh
blood run -- --snapshot
```

### GPU no detectada o sin temperatura/potencia

- Comprueba que existe `/sys/class/drm/card*` y que el vendor PCI es AMD (`1002`), NVIDIA
  (`10de`) o Intel (`8086`).
- En contenedores o máquinas virtuales puede no estar montado `/sys/class/drm`.
- Para NVIDIA, instala/expón `nvidia-smi` en `PATH`; si no está, solo se usará `sysfs` si el
  driver lo expone.
- Es normal que `temp`, `potencia` o `uso` aparezcan como `n/d`/`—`: dependen de `hwmon` o de
  `nvidia-smi` y no todos los drivers los exponen.

### Errores leyendo `/proc` o `/sys`

El entorno debe tener montados `/proc` y `/sys` (entornos Linux normales). En sandboxes muy
restringidos la lectura puede fallar con `IoError`. Algunas entradas de procesos desaparecen
mientras se recorren `/proc/<pid>` (el proceso terminó); `moniblood` las ignora.

### No se puede cerrar un proceso

El envío de señales usa el permiso del usuario actual del monitor. No se permite señalizar PID
`0`, `1`, el propio proceso del monitor, procesos fuera de rango de `pid_t` ni procesos en
estado zombie/terminado. Si el proceso pertenece a otro usuario o está protegido por el sistema
necesitarás permisos adicionales (`sudo`/políticas del sistema).

## 8. Más información

- [README](../README.md)
- [Sistema visual](DESIGN.md)
- [Plan de proyecto](../docs/PLAN.md)
- [Contribuir](../CONTRIBUTING.md)
