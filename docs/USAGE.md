# Guía de uso — moniblood

`moniblood` es un monitor de recursos de terminal escrito en [Blood](https://blood-lang.org/).
Esta guía corresponde a `moniblood` `v1.3.0` y cubre la instalación, los modos de ejecución,
las vistas, los atajos de teclado, el origen de cada métrica, la interpretación de los colores
y la solución de problemas habituales.

## 1. Instalación

### 1.1 Blood

Se recomienda el instalador oficial de Blood (Linux x86-64 / arm64 según disponibilidad de
toolchain):

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh | sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version
```

El proyecto usa Blood `0.0.23` o superior. Para compilar y ejecutar binarios nativos hace falta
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

### 1.3 Compilar y ejecutar en local

Para generar el binario nativo hace falta Clang 16+ (`BLOOD_CC`). En Debian/Ubuntu sin permisos
de root, el repositorio incluye `scripts/setup-clang-local.sh`, que descarga con
`apt-get download` los paquetes Debian de Clang 19 y lld, los extrae en
`~/.local/opt/clang19` y crea wrappers (`clang`, `clang++`, `lld`, `ld.lld`, `lld-link`,
`wasm-ld`, …) en `~/.local/bin`. El script es idempotente, no usa `sudo` y se puede ejecutar
desde cualquier directorio:

```sh
./scripts/setup-clang-local.sh
export PATH="$HOME/.local/bin:$PATH"
clang --version
```

En otras distribuciones instala `clang` y `lld` con el gestor de paquetes del sistema (o exporta
`BLOOD_CC=/ruta/a/clang`). Con el toolchain disponible:

```sh
mkdir -p ~/.local/bin
blood build -o ~/.local/bin/moniblood
~/.local/bin/moniblood                 # TUI en inglés por defecto
~/.local/bin/moniblood --lang es       # interfaz y snapshot en español
~/.local/bin/moniblood --snapshot --no-color
~/.local/bin/moniblood --view pro      # dashboard | pro | procs
~/.local/bin/moniblood --snapshot --lang es
```

Pruebas:

```sh
blood test --engine vm    # pruebas puras en la VM (sin Clang, recomendado en CI)
blood test                # pruebas nativas (requiere Clang 16+)
blood check
```

Si no quieres instalar el binario, `blood run` ejecuta la TUI directamente usando `blood` y
el toolchain nativo configurado.

## 2. Modos de ejecución

### 2.1 TUI interactiva

```sh
blood run
blood run -- --view dashboard   # dashboard | pro | procs
blood run -- --view=pro
```

La TUI usa `pkg/tui` y requiere una terminal interactiva (`stdin` y `stdout` conectados a una
TTY). La vista inicial por defecto es **Dashboard**; `--view` (o `--view=...`) permite arrancar
en otra vista. Valores no reconocidos se ignoran y mantienen la vista por defecto. El idioma
por defecto es **inglés**; `--lang es` (o `--language es`, `--lang=es`, `--language=es`) arranca
en español. También se puede usar la variable `MONIBLOOD_LANG=es` si no se pasa una bandera
explícita; la bandera CLI tiene prioridad sobre el entorno. En la TUI, la tecla `l` abre el menú
de idioma (`English` / `Español`), que se navega con `↑`/`↓` o `j`/`k`, se aplica con `Enter` y
se cierra con `Esc`; al aplicar se actualiza toda la interfaz al instante.

### 2.2 Snapshot de texto

```sh
blood run -- --snapshot
blood run -- --snapshot --no-color
blood run -- --once
```

`--snapshot` (y su alias `--once`) fuerza la salida de texto sin TUI. Además, si `stdin` o
`stdout` no son una TTY (por ejemplo en una tubería o en CI), `moniblood` entra automáticamente
en modo snapshot para no intentar inicializar la terminal.

- Toma dos muestras separadas ~250 ms para calcular el uso de CPU y por núcleo.
- `--no-color` desactiva los códigos ANSI; por defecto el color se activa solo si `stdout` es
  una TTY (`std.sys.Stdio.is_tty(1)`).
- El snapshot sigue el mismo idioma: inglés por defecto y español con `--lang es`
  (`--language es`, `--lang=es` o `MONIBLOOD_LANG=es`).
- La instantánea incluye `CPU`, `MEMORIA`, `GPU`, `RED`, `DISCOS` y `PROCESOS` (top 5 por RSS).
  En `RED` lista las interfaces físicas (más loopback) y colapsa las virtuales de
  contenedor/bridge (`docker*`, `veth*`, `br-*`, `podman*`, `virbr*`, `cni*`, `flannel*`,
  `cali*`, `tunl*`, `weave*`, `vxlan*`) en una línea `+N virtuales (ejemplos)`.
  En `DISCOS` muestra tasas actuales de lectura/escritura (`R`/`W` en `/s`), utilización I/O
  (`util %`) agregada y por dispositivo, y conserva contadores acumulados (`acum`).

## 3. Vistas

> **Idioma:** los títulos y etiquetas visibles de la interfaz están en inglés por defecto. Con
> `--lang es` o desde el menú `l` se muestran sus equivalentes en español (p. ej. `CORES` →
> `NÚCLEOS`, `MEMORY` → `MEMORIA`, `NETWORK` → `RED`, `DISKS` → `DISCOS`, `TOP PROCESSES` →
> `TOP PROCESOS`, `STATE` → `ESTADO`, `THREADS` → `HILOS`, `PROCESS/CMD` → `PROCESO/CMD`,
> `filter:` → `filtro:`, `sort:` → `orden:`). Esta guía usa los nombres en inglés salvo cuando
> describe el modo español.

### 3.1 Dashboard (`1`)

Dashboard gráfico de solo lectura con datos reales y refresco periódico (~1,5 s; segunda
muestra rápida a los 250 ms para tener tasas de CPU y red). Está implementado en
`src/ui/dashboard.blood` sobre los gráficos puros de `src/ui/viz.blood`:

- **Donuts braille** (`⣿`/`⣀` en celdas 2x4 dots) para CPU, RAM, GPU (resumen y VRAM por
  tarjeta) y disco, con el porcentaje principal en el centro.
- **Medidores (gauges)** de temperatura y potencia por GPU y de uso de enlace/swap/montajes,
  con umbrales de color según el sistema visual.
- **Áreas de historial** braille para CPU, RAM, red, disco, VRAM y temperatura de GPU
  (ventanas acotadas de `HISTORY_LEN`; la altura del área se limita para no ocupar toda la
  pantalla). No hay área de potencia: `gpu_power_hist` solo alimenta la escala del medidor de
  potencia de cada GPU.
- **Por tarjeta GPU** se dibujan donut de VRAM, medidores de temperatura y potencia, y áreas de
  historial de VRAM y temperatura (sin área de potencia).
- **Barras por núcleo** (tira horizontal de una columna por cada núcleo, con índice máximo).
- **Tarjetas de resumen** para CPU, RAM, GPU y discos, con detalle de red, memoria y montajes.
  En `RED` se muestra la interfaz principal (preferentemente física `up`; si no hay físicas,
  una virtual `up`), sus tasas y totales, unas pocas interfaces físicas y una línea resumen
  `+N virtuales (ejemplos)` en lugar de listar todas las `veth*`/puentes de Docker.
  En `DISCOS` se muestran tasas actuales `R`/`W` en `/s` y utilización I/O (`%`) si caben en el
  ancho; en modo ancho se añaden los contadores acumulados cuando el espacio lo permite.
- **TOP PROCESOS** en modo ancho/alto con barras horizontales por proceso (RSS).
- **Tarjetas delimitadas**: todas las regiones del Dashboard van en tarjetas con borde `.Single`
  (`rule`), título canónico (`CPU`, `RAM`, `GPU`, `DISCOS`, `NÚCLEOS`, `GPUS`, `RED`,
  `TOP PROCESOS`) y divisor, con 1 celda de separación entre tarjetas, igual que `Pro` y `Procesos`.

Responsive y limitaciones:

- Layout **ancho** a partir de `120x30` (`vw >= 120 && vh >= 30`): bandas de tarjetas resumen
  (CPU/RAM/GPU/DISCOS), detalle (`NÚCLEOS` y tarjetas `GPU 1`/`GPU 2` dentro de `GPUS`) y paneles
  `RED`/`RAM`/`DISCOS`; si sobra altura aparece `TOP PROCESOS` (a `200x50` en una columna,
  llenando la pantalla). En pantallas altas (`200x120`) `TOP PROCESOS` se limita a 12 procesos
  en 2 columnas y altura 10, y el resto queda como margen `ground` limpio.
- Layout **compacto** cuando `vw < 120 || vh < 30` (p. ej. `80x24`): tarjetas con borde `.Single`
  y el título integrado en el borde superior (sin fila divisor extra para no perder datos), CPU
  con donut y % central, y bloques RAM/GPU/RED/DISCOS en rejilla, sin filas vacías. El
  Dashboard omite el divider del pie en `80x24` para ganar una fila.
- Las áreas de historial se capan a `HISTORY_GRAPH_MAX = 4` filas en todos los tamaños
  (sin muros de bloques en pantallas altas).
- `TOP PROCESOS` requiere que los procesos se hayan cargado (se refresca mientras el Dashboard
  está activo o en la vista Procesos) y espacio vertical suficiente; si no hay datos o no cabe,
  no se muestra.
- Sin GPU detectada se muestra el estado vacío (`sin GPU`/`—`), y la temperatura o potencia solo
  aparecen si `hwmon`/`nvidia-smi` las exponen.
- Hasta la segunda muestra, CPU y red aparecen como `—` y los historiales se van llenando a
  partir de ese momento (se reinician al salir).

Incluye el panel de ayuda contextual `?` (ver [4.1](#41-globales)).

### 3.2 Pro (`2`)

Vista detallada con tarjetas y desplazamiento vertical, conectada al shell y alimentada por el
snapshot real (incluidas tasas RX/TX por interfaz). Implementada en `src/ui/pro.blood`. En
terminales pequeños (80x24) usa una disposición compacta con las cinco secciones visibles; a
partir de 100 columnas reparte las tarjetas en dos columnas y en alturas mayores mantiene el
scroll vertical detallado. Secciones:

- **NÚCLEOS**: carga total y por núcleo en rejilla (hasta 16 núcleos visibles; si hay más,
  indica cuántos quedan ocultos), carga media 1/5/15 minutos y uptime.
- **MEMORIA**: uso total y barra de uso, total/usada/disponible, swap usada/total con barra y
  desglose de `buffers`, `cached`, `shmem`, `slab`, `dirty` y `swap cached`.
- **GPU**: una entrada por tarjeta con nombre, vendor, PCI, driver, VRAM usada/total y
  porcentaje, uso de GPU, temperatura y potencia cuando están disponibles.
- **RED**: tabla por interfaz con estado, velocidad de enlace, MAC y contadores RX/TX; las
  interfaces físicas van primero (luego loopback, marcado como `loopback`) y la lista se limita
  a ~8 filas. Las interfaces virtuales de contenedor/bridge se colapsan en una línea
  `+N virtuales (ejemplos)` sin volcar decenas de `veth*`; las tasas RX/TX por segundo solo se
  muestran para las interfaces visibles.
- **DISCOS**: tabla de dispositivos montados con punto de montaje, sistema de archivos,
  usado/total, porcentaje y barra; línea `I/O total` con tasas agregadas y `util %`; líneas
  por dispositivo con `R`/`W` en `/s`, `util %` y contadores acumulados compactos
  (`acum lect/escr ms`), hasta cuatro dispositivos y contador de ocultos. En 80x24 compacto
  se resume el dispositivo principal en una sola línea.

### 3.3 Procesos (`3`)

Vista interactiva implementada en `src/ui/procs_view.blood` e integrada en el shell
(`shell.blood`/`state.blood`): carga los procesos al arrancar, los refresca cada ~1,5 s solo
mientras la vista está activa, ejecuta las señales confirmadas con `send_signal` tras
revalidar el PID, conserva la selección por PID a través de refrescos y reordenados y usa un
único footer contextual en el shell. Incluye:

- Barra de filtro y orden (`PID`, `RSS`, `CPU%`, `NOMBRE`; indicador `↑`/`↓`).
- Tabla responsive: en anchos compactos (p. ej. 80 columnas) muestra `PID`, `ESTADO`, `CPU%`,
  `HILOS`, `RSS`, `MEM%` y `PROCESO/CMD`; a partir de ~100 columnas de contenido añade `PPID`,
  `UID` y `I/O R/W` acumulado del proceso (`read_bytes`/`write_bytes` de `/proc/<pid>/io`).
- Línea de detalle con `PID`, `PPID`, `UID`, `ESTADO`, `HILOS`, `CPU%`, `RAM` (RSS y `%`),
  `SWAP`, `I/O` real de disco acumulado y la línea de comandos completa (o `comm` como
  alternativa). El proceso propio del monitor se marca como `(actual)`.
- `% CPU` se calcula entre refrescos con los ticks `utime+stime` de `/proc/<pid>/stat`
  comparando `starttime` para no heredar CPU de un PID reutilizado; el primer refresco sin
  muestra previa vale `0`. `% RAM` usa `VmRSS` frente al total del snapshot (no se lee hardware
  en las pruebas).
- `SWAP` usa `VmSwap` de `/proc/<pid>/status`. La lectura de `/proc/<pid>/io` es tolerante a
  ausencia o falta de permisos: los contadores quedan en `0`.
- Selección resaltada; la selección por PID se conserva entre refrescos y reordenados.
- Diálogo modal de confirmación para `SIGTERM` (`x`) o `SIGKILL` (`X`) con `y`/`n`. Las
  protecciones impiden señalar PID `0`/`1`, el propio proceso, procesos fuera de rango o
  zombies/terminados; si el proceso pendiente desaparece o deja de ser señalable durante el
  refresco o antes de confirmar, la confirmación se cancela y se muestra el motivo.
- El filtro admite letras, dígitos, espacio, `_`, `-`, `.`, `/` y `?`; en modo filtro `?` es
  texto y no abre la ayuda.
- **Limitación GPU por proceso**: `/proc` no expone VRAM ni uso de GPU por proceso de forma
  portable (AMD/Intel/NVIDIA requieren APIs o herramientas de cada fabricante). `moniblood` no
  inventa esos datos ni añade FFI/dependencias: en Procesos solo se muestra telemetría real
  disponible (CPU, RAM, swap, I/O, hilos y estado). La GPU se consulta a nivel de sistema en
  Dashboard/Pro.

## 4. Atajos de teclado

### 4.1 Globales

| Tecla | Acción |
|-------|--------|
| `1` | Vista Dashboard |
| `2` | Vista Pro |
| `3` | Vista Procesos |
| `Tab` | Siguiente vista |
| `Shift+Tab` | Vista anterior |
| `q` | Salir del programa (en Procesos: en modo lista sale; en filtro escribe `q`; en confirmación se ignora) |
| `l` | Abrir el menú de idioma (`English` / `Español`); `↑`/`↓` o `j`/`k` mueven, `Enter` aplica, `Esc` cierra |
| `?` | Abrir/cerrar el panel de ayuda contextual (`?` o `Esc` lo cierran; `q` sale igualmente; el resto de atajos se ignoran mientras está abierto) |

### 4.2 Vista Procesos

| Tecla | Acción |
|-------|--------|
| `↑` / `↓` | Mover selección una fila |
| `k` / `j` | Mover selección una fila (estilo vi) |
| `PgUp` / `PgDn` | Desplazar una página (10 filas) |
| `Home` / `End` | Ir al primer / último proceso visible |
| `s` | Ciclar orden: PID → RSS → CPU% → NOMBRE |
| `r` | Invertir el sentido del orden |
| `/` | Entrar en modo filtro (comm, cmdline o PID; `/`, `?` y `l` se escriben como texto) |
| `Enter` | Aplicar filtro y volver al listado |
| `Esc` | Salir del filtro o cancelar confirmación |
| `⌫` (Backspace) | Borrar el último carácter del filtro |
| `x` | Solicitar `SIGTERM` para el proceso seleccionado |
| `X` | Solicitar `SIGKILL` para el proceso seleccionado |
| `y` / `Y` | Confirmar la señal pendiente |
| `n` / `N` | Cancelar la señal pendiente |
| `q` | En modo lista sale del programa; en filtro escribe `q`; en confirmación se ignora |

Las combinaciones con `Ctrl` o `Alt` se ignoran en la vista de procesos (salvo `Ctrl+C`, que
siempre sale). En `List` los atajos globales `1`/`2`/`3`, `Tab`/`Shift+Tab`, `?` y `l` se
atienden antes que los de la vista; en `Filter` y `ConfirmKill` no se disparan atajos globales
(por eso `l` se escribe en el filtro y se ignora en la confirmación). Mientras la ayuda está
abierta, `l` también se ignora hasta cerrarla con `Esc` o `?`.

## 5. Origen de las métricas

| Métrica | Fuente | Notas |
|---------|--------|-------|
| CPU y núcleos | `/proc/stat` | Contadores en ticks; el uso se calcula entre dos muestras. `iowait` cuenta como ocioso. |
| Carga media | `/proc/loadavg` | Valores de 1, 5 y 15 minutos. |
| Uptime | `/proc/uptime` | Segundos desde el arranque. |
| Memoria y swap | `/proc/meminfo` | `MemTotal`, `MemAvailable`, `SwapTotal`, `SwapFree`, `Buffers`, `Cached`, `Shmem`, `Dirty`, `Slab`, `SwapCached`. La usada cae a `total - disponible` si no viene explícita. |
| GPU AMD/Intel/NVIDIA | `/sys/class/drm/card*` | Vendor PCI (`1002`, `10de`, `8086`), VRAM total/usada, uso, `uevent` (driver/PCI) e `hwmon` (temperatura/potencia) cuando existe. |
| GPU NVIDIA (opcional) | `nvidia-smi` | Consulta CSV `--query-gpu=name,pci.bus_id,memory.total,memory.used,utilization.gpu,temperature.gpu,power.draw --format=csv,noheader,nounits`; deduplica por `pci_slot` sustituyendo la entrada NVIDIA de `sysfs` cuando responde. Si falla o no existe, se omite y quedan solo los datos de `sysfs`. |
| Red | `/proc/net/dev` + `/sys/class/net/<if>/` | Contadores RX/TX, paquetes, errores y drops; estado, velocidad y MAC desde `sysfs`. `lo` se marca como loopback. La clasificación pura distingue interfaces físicas de virtuales de contenedor/bridge (`veth*`, `docker*`, `br-*`, `podman*`, `virbr*`, `cni*`, `flannel*`, `cali*`, `tunl*`, `weave*`, `vxlan*`) para elegir la primaria (física `up` primero; si no hay, virtual `up`) y colapsar las virtuales en las vistas. |
| Discos montados | `/proc/mounts` + `df -B1` | `/proc/mounts` filtra pseudo-filesystems (proc, sysfs, tmpfs, devtmpfs, cgroup*, overlay…) y conserva FS reales (ext2/3/4, xfs, btrfs, f2fs, vfat, ntfs, exfat, zfs, nfs, cifs, fuseblk, etc.). `df -B1 --output=source,fstype,size,used,avail,target` aporta tamaño/uso; si falla, se cae a `/proc/mounts` sin uso. |
| I/O de discos | `/proc/diskstats` | Por dispositivo: lecturas/escrituras, sectores (512 B) y tiempo de I/O en ms. Entre dos muestras se calculan tasas `R`/`W` (`Δsectores × 512 / s`) y utilización (`Δio_ms / Δt`, saturada a 100 %) por dispositivo y agregadas; la primera muestra da 0 y un contador que retrocede se trata como 0. |
| Procesos | `/proc/<pid>/` | `stat` (estado, ppid, hilos, `utime`/`stime`, `starttime`, `vsize`, RSS en páginas), `status` (`Uid`, `VmRSS`, `VmSwap`), `cmdline`, `comm` y `io` (`read_bytes`/`write_bytes` reales de disco, tolerante a permisos). `% CPU` se calcula entre refrescos comparando `starttime`; `% RAM` frente al total del snapshot. Los procesos que desaparecen durante el escaneo se omiten. |
| GPU por proceso | — | No disponible de forma portable en `/proc`; requiere APIs o herramientas por fabricante (AMD/Intel/NVIDIA). No se inventan datos ni se usa FFI. |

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
- Es normal que `temp`, `pot` o `use`/`uso` aparezcan como `n/a`/`n/d` o `—` segun el idioma:
  dependen de `hwmon` o de `nvidia-smi` y no todos los drivers los exponen.

### Errores leyendo `/proc` o `/sys`

El entorno debe tener montados `/proc` y `/sys` (entornos Linux normales). En sandboxes muy
restringidos la lectura puede fallar con `IoError`. Algunas entradas de procesos desaparecen
mientras se recorren `/proc/<pid>` (el proceso terminó); `moniblood` las ignora.

### No se puede cerrar un proceso

El envío de señales usa el permiso del usuario actual del monitor. No se permite señalizar PID
`0`, `1`, el propio proceso del monitor, procesos fuera de rango de `pid_t` ni procesos en
estado zombie/terminado (`Z`, `X` o `x`). La confirmación se revalida antes de enviar y se
cancela si el PID desapareció o cambió de estado durante el refresco. Si el proceso pertenece a
otro usuario o está protegido por el sistema necesitarás permisos adicionales (`sudo`/políticas
del sistema).

## 8. Más información

- [README](../README.md)
- [Sistema visual](DESIGN.md)
- [Arquitectura](ARCHITECTURE.md)
- [Plan de proyecto](../docs/PLAN.md)
- [Contribuir](../CONTRIBUTING.md)
