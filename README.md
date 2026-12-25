# moniblood

> Monitor de recursos para la terminal, escrito en [Blood](https://blood-lang.org/).

`moniblood` reúne en una sola TUI el estado de **CPU por núcleo, memoria, GPU, red, discos y
procesos**. Sigue el sistema visual de [blood-lang.org](https://blood-lang.org/): fondo casi
negro, tipografía monoespaciada, un único acento rojo sangre y mucho espacio negativo.

## Estado actual

- Versión de paquete y visible en la TUI: **`v1.0.0`**.
- **Dashboard (`1`)**, **Pro (`2`)** y **Procesos (`3`)** están integrados en el shell y
  consumen datos reales de `/proc` y `/sys` con refresco periódico (~1,5 s; procesos solo
  mientras su vista está activa).
- **Procesos** permite filtrar, ordenar, inspeccionar y cerrar con confirmación
  (`SIGTERM`/`SIGKILL`) tras revalidar el PID y la política de seguridad.
- **Ayuda `?`** y **snapshot de texto** (`--snapshot`, `--once`, `--no-color`) integrados.
- Documentación: [guía de uso](docs/USAGE.md), [arquitectura](docs/ARCHITECTURE.md),
  [sistema visual](docs/DESIGN.md), [plan de proyecto](docs/PLAN.md) y
  [contribución](CONTRIBUTING.md).

## Vista general

```text
MONIBLOOD  ▸ monitor de recursos                              v1.0.0
──────────────────────────────────────────────────────────────────────
 1 DASHBOARD   2 PRO   3 PROCESOS
 ━━━━━━━━━━━━━
  CPU  42%  ████████░░░░░░░░░░░░   ▸ carga 0.82 0.74 0.69 · uptime 3d 04h 12m
  RAM  62%  ██████░░░░░░░░░░░░░░   ▸ 9.8 / 15.6 GiB · swap 0%
  GPU  40%  ████░░░░░░░░░░░░░░░░   ▸ RX 580 · 4.8 / 8.0 GiB · 54 °C · 120 W
  RED  eth0 up                     ▸ rx 1.2 GiB · tx 340 MiB
  DSK  /    40%  ████░░░░░░░░░░░░  ▸ 40 / 100 GiB · ext4 · I/O sda 120ms
```

*Mockup ilustrativo. Dashboard, Pro y Procesos consumen datos reales de los colectores con
refresco periódico (el Dashboard usa tarjetas con barras y sparklines en CPU/RAM/RED; GPU y
DISCOS muestran datos sin sparkline) y el snapshot de texto está integrado.*

## Vistas y teclas

| Tecla | Vista | Descripción |
|-------|-------|-------------|
| `1` | Dashboard | Resumen de solo lectura, pensado para mirar de un vistazo |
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
- Para compilar y ejecutar binarios nativos: Clang 16+ (`BLOOD_CC`, ver [Blood](https://blood-lang.org/)).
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

## Uso

```sh
blood test --engine vm          # pruebas puras, sin Clang
blood run                       # TUI (requiere terminal interactiva)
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
