# moniblood

> Monitor de recursos para la terminal, escrito en [Blood](https://blood-lang.org/).

`moniblood` reúne en una sola TUI el estado de **CPU por núcleo, memoria, GPU, red, discos y
procesos**. Sigue el sistema visual de [blood-lang.org](https://blood-lang.org/): fondo casi
negro, tipografía monoespaciada, un único acento rojo sangre y mucho espacio negativo.

## Estado actual

- Versión de paquete y visible en la TUI: **`v1.2.0`**.
- **Dashboard gráfico (`1`)**: donuts braille para CPU, RAM, GPU y discos, medidores de
  temperatura y potencia, áreas de historial, barras por núcleo y panel `TOP PROCESOS` cuando
  hay espacio; layout responsive para 80x24 y pantallas grandes (200x50).
- **Pro (`2`)** y **Procesos (`3`)** están integrados en el shell y consumen datos reales de
  `/proc` y `/sys` con refresco periódico (~1,5 s; los procesos se releen mientras el
  Dashboard o la vista Procesos están activos).
- **Procesos** permite filtrar, ordenar, inspeccionar y cerrar con confirmación
  (`SIGTERM`/`SIGKILL`) tras revalidar el PID y la política de seguridad.
- **Ayuda `?`** y **snapshot de texto** (`--snapshot`, `--once`, `--no-color`) integrados.
- **Compilación local sin root** con `scripts/setup-clang-local.sh` (Clang 19 + lld en
  `~/.local/opt/clang19` y wrappers en `~/.local/bin`) para Debian/Ubuntu.
- Documentación: [guía de uso](docs/USAGE.md), [arquitectura](docs/ARCHITECTURE.md),
  [sistema visual](docs/DESIGN.md), [plan de proyecto](docs/PLAN.md) y
  [contribución](CONTRIBUTING.md).

## Vista general

![Dashboard de moniblood](docs/screenshots/dashboard.png)

*Captura real de la TUI en una terminal (ventana de herdr) con el Dashboard delimitado en
tarjetas: hero `CPU`/`RAM`/`GPU`/`DISCOS`, detalle `NÚCLEOS`/`GPUS`, paneles
`RED`/`RAM`/`DISCOS` y `TOP PROCESOS`.*

Mockup ASCII del modo compacto **80×24** basado en una captura real del binario: los datos
son de una ejecución de ejemplo y varían con el sistema; la disposición de bordes,
tarjetas y regiones es la del binario.

```text
 MONIBLOOD ▸ monitor de recursos                                         v1.2.0
 1 DASHBOARD  2 PRO  3 PROCESOS
 ━━━━━━━━━━━
────────────────────────────────────────────────────────────────────────────────

  ┌─ CPU ── 16 núcleos · 5% · carga 0.99/1.47/1.28 · 3d22h06m · █▁ ▂▂▁▁▁▂▁▁ ─┐
  │    ⣴⡾⠿⢷⣦    ⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣤ │
  │     5%      ⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿ │
  │    ⠻⢷⣶⡾⠟    ⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿ │
  └──────────────────────────────────────────────────────────────────────────┘

  ┌─ RAM ─ libre 47.7G · cache 41.8G ─┐ ┌─ GPU ─── 2 GPUs · AMD (1002:67DF) ─┐
  │ ⢠⣶⠿⠿⣶⡄ 11.0G/58.8G swap 1%        │ │ ⢠⣶⠿⠿⣶⡄ 4853/8192M 59% 38 °C 6 W    │
  │  18%   swap   ▏░░░░░░░░░░░     1% │ │  59%   AMD (1002:1638)             │
  │ ⠘⠿⣶⣶⠿⠃ ▄▄▄                        │ │ ⠘⠿⣶⣶⠿⠃ 16/4096M 0% 46 °C 27 W      │
  └───────────────────────────────────┘ └────────────────────────────────────┘

  ┌─ RED ──────── ▸ wlp41s0 up · n/d ─┐ ┌─ DISCOS ─ 33% · peor /mnt/mu… 65% ─┐
  │ ↓ 4.7 KiB/s  ↑ 18.8 KiB/s         │ │ ⢠⣶⠿⠿⣶⡄ 7 fs · 1.3T · 7 discos      │
  │ enlace ████████▊░░░           73% │ │  33%   libre 874.2G · usado 445.7G │
  │ ⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣤ │ │ ⠘⠿⣶⣶⠿⠃ I/O sda 2.8M/14.0M          │
  └───────────────────────────────────┘ └────────────────────────────────────┘

 1-3 vistas  ·  Tab ciclar  ·  q salir  ·  ? ayuda
```

Regiones del Dashboard:

- **Hero (`CPU`, `RAM`, `GPU`, `DISCOS`)**: una tarjeta por recurso con donut braille y
  porcentaje central, más un resumen corto (carga, libre, media de VRAM agregada, peor
  montaje). En modo ancho se muestran además las bandas de detalle y paneles.
- **Detalle (`NÚCLEOS`, `GPUS`)**: en modo ancho (umbral **120×30**; p. ej. 120×40 o
  mayor), `NÚCLEOS` muestra el historial de CPU y barras verticales por núcleo; `GPUS`
  agrupa 1–2 bloques de GPU con donut de VRAM, medidores `temp`/`pot`, `busy`, libre e
  historiales.
- **Paneles (`RED`, `RAM`, `DISCOS`)**: tarjetas de detalle con tasas ↓/↑, gauge `enlace`
  e interfaces; uso/swap/desglose de memoria e historial; y montajes, I/O, barras por
  montaje e historial de discos.
- **TOP PROCESOS**: procesos por RSS con barras horizontales; aparece cuando hay altura
  suficiente (1 columna en 200×50 y 2 columnas con hasta 12 procesos en 200×120, con
  altura acotada y margen `ground` limpio al fondo).

Por debajo de **120×30** (`vw < 120` o `vh < 30`) el Dashboard usa el layout compacto:
en 80×24 el título canónico y su meta se integran en el borde superior de cada tarjeta
(sin fila `divider` extra) y el pie omite su línea divisoria para conservar altura útil.
En modo ancho las tarjetas usan título en `ink_faint` + `divider` en `rule` y gap de 1
celda. Todos los gráficos usan braille/bloques y los tonos de `theme.blood`; el detalle del
sistema visual está en [docs/DESIGN.md](docs/DESIGN.md) y la checklist de QA en
[docs/QA-DASHBOARD.md](docs/QA-DASHBOARD.md).

## Vistas y teclas

| Tecla | Vista | Descripción |
|-------|-------|-------------|
| `1` | Dashboard | Dashboard gráfico responsive: donuts, medidores, historiales, núcleos y TOP PROCESOS |
| `2` | Pro | Detalle por núcleo, memoria con desglose, GPU, red, discos e I/O |
| `3` | Procesos | Lista interactiva de procesos con filtro, orden y cierre seguro |

### Navegación general

| Tecla | Acción |
|-------|--------|
| `1` / `2` / `3` | Cambiar a Dashboard / Pro / Procesos |
| `Tab` / `Shift+Tab` | Ciclar vistas hacia delante / atrás |
| `q` | Salir del programa (en Procesos: en modo lista sale; en filtro escribe `q`; en confirmación se ignora) |
| `?` | Abrir/cerrar el panel de ayuda contextual (`?` o `Esc` lo cierran; `q` sale igualmente y el resto de atajos se ignoran mientras está abierto) |

### Vista Procesos

La vista está integrada en el shell: carga los procesos al arrancar, los refresca cada ~1.5 s
mientras está activa, conserva la selección por PID y ejecuta las señales confirmadas con
`moniblood.metrics.send_signal` tras revalidar que el proceso sigue siendo señalable. El
detalle de teclas y comportamiento está en `src/ui/procs_view.blood`, `src/ui/state.blood` y
[docs/USAGE.md](docs/USAGE.md).

| Tecla | Acción |
|-------|--------|
| `↑` / `↓` o `k` / `j` | Mover la selección |
| `PgUp` / `PgDn` / `Home` / `End` | Moverse por páginas o a los extremos |
| `s` | Cambiar columna de orden: PID → RSS → NOMBRE |
| `r` | Invertir el orden ascendente/descendente |
| `/` | Editar el filtro (comm, cmdline o PID; `/` y `?` se escriben como texto); `Enter` aplicar, `Esc` salir, `⌫` borrar |
| `x` | Pedir confirmación para enviar `SIGTERM` al proceso seleccionado |
| `X` | Pedir confirmación para enviar `SIGKILL` al proceso seleccionado |
| `y` / `n` | Confirmar / cancelar el envío de la señal |
| `q` | En modo lista sale del programa; en filtro escribe `q`; en confirmación se ignora |

Por seguridad nunca se señalan PID `0`, `1`, el propio proceso del monitor ni procesos zombie o
terminados.

## Requisitos

- [Blood](https://blood-lang.org/) `0.0.22` o superior.
- Linux (`/proc` y `/sys`; la lectura de métricas está pensada para Linux x86-64).
- Para compilar y ejecutar binarios nativos: Clang 16+ (`BLOOD_CC`, ver [Blood](https://blood-lang.org/)). En Debian/Ubuntu sin root puedes usar `./scripts/setup-clang-local.sh`, que instala Clang 19 + lld en `~/.local/opt/clang19` y deja los wrappers en `~/.local/bin`.
- Para pruebas puras no se necesita Clang: se usa el motor de VM.
- Opcional: `nvidia-smi` para telemetría de GPUs NVIDIA (sustituye por `pci_slot` la entrada NVIDIA de `sysfs` cuando responde; si falta, se usa `sysfs`).

## Instalación

Instala Blood con el instalador oficial:

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh | sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version
```

Clona este repositorio y entra en él:

```sh
git clone https://github.com/metalpoch/moniblood.git
cd moniblood
```

### Compilación local y instalación en `~/.local/bin`

Si ya tienes Clang 16+ en el sistema, basta con `blood build`. En Debian/Ubuntu sin permisos
de root, el script incluido descarga y extrae Clang 19 + lld con `apt-get download`/`dpkg-deb`
en `~/.local/opt/clang19` y crea wrappers en `~/.local/bin` (es idempotente y no usa `sudo`):

```sh
./scripts/setup-clang-local.sh
export PATH="$HOME/.local/bin:$PATH"
clang --version                        # Debian clang 19.x (toolchain local)
mkdir -p ~/.local/bin
blood build -o ~/.local/bin/moniblood
```

El script es para Debian/Ubuntu; en otras distribuciones instala `clang` y `lld` con tu gestor
de paquetes (o exporta `BLOOD_CC`). Para compilar solo con el toolchain del sistema:

```sh
mkdir -p ~/.local/bin
blood build -o ~/.local/bin/moniblood
```

Ejecuta el binario resultante:

```sh
moniblood                     # TUI interactiva
moniblood --view pro          # abrir una vista concreta: dashboard | pro | procs
moniblood --view procs
moniblood --snapshot --no-color   # snapshot de texto para pipes/CI
```

## Uso

```sh
blood test --engine vm          # pruebas puras, sin Clang
blood check                     # tipos, efectos y visibilidad
blood build -o ~/.local/bin/moniblood   # binario nativo (requiere Clang 16+)
moniblood --view dashboard      # binario instalado: dashboard | pro | procs
moniblood --snapshot --no-color
blood run                       # TUI vía Blood (requiere terminal interactiva)
blood run -- --view dashboard   # abrir una vista concreta: dashboard | pro | procs
blood run -- --view=pro
blood run -- --snapshot         # salida de texto para pipes/CI
blood run -- --snapshot --no-color
blood run -- --once             # alias de --snapshot
```

Si `stdin` o `stdout` no son una TTY, `moniblood` entra automáticamente en modo snapshot para no
romper scripts. `--snapshot` / `--once` fuerzan la instantánea completa (CPU, memoria, GPU, red,
discos y top 5 de procesos por RSS). El color ANSI se activa solo en TTY y puede desactivarse
con `--no-color`.

Guía completa de vistas, métricas, colores y solución de problemas:
[docs/USAGE.md](docs/USAGE.md).

## Desarrollo y contribuciones

- Sistema visual: [docs/DESIGN.md](docs/DESIGN.md).
- Arquitectura: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
- Plan de proyecto e hitos: [docs/PLAN.md](docs/PLAN.md).
- Ramas, commits, pruebas y PR: [CONTRIBUTING.md](CONTRIBUTING.md).
- Releases: <https://github.com/metalpoch/moniblood/releases>.

Antes de abrir un PR:

```sh
blood check
blood test --engine vm
```
