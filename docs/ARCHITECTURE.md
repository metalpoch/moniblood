# Arquitectura — moniblood

Documento técnico de referencia para entender cómo está organizado `moniblood`, cómo fluyen
los datos desde el kernel hasta la terminal y cómo extender el proyecto sin romper sus
principios de diseño. Implementación en [Blood](https://blood-lang.org/) `0.0.22+`; licencia
[MIT](../LICENSE).

## 1. Visión general

`moniblood` es un monitor de recursos Linux con dos modos de salida:

1. **TUI** (`blood run`): shell interactivo sobre `pkg/tui` con tres vistas (Dashboard, Pro y
   Procesos) y refresco periódico.
2. **Snapshot de texto** (`--snapshot`, `--once` o stdout/stdin no TTY): una captura única de
   ~80 columnas con CPU, memoria, GPU, red, discos y top 5 de procesos por RSS.

El código se divide en tres capas:

```text
┌──────────────────────────────────────────────────────────────────────┐
│ main.blood            CLI, provisión de servicios y arranque         │
├──────────────────────────────────────────────────────────────────────┤
│ src/ui/               estado, colección tolerante, vistas y snapshot │
│   theme / format / state / dashboard / pro / procs_view / shell      │
├──────────────────────────────────────────────────────────────────────┤
│ src/metrics/          colectores Linux y parsers puros               │
│   cpu / memory / gpu / network / disk / processes                    │
└──────────────────────────────────────────────────────────────────────┘
```

Principio rector: **toda la lógica testeable es pura**. Los parsers de texto de `/proc`,
`/sys` o herramientas externas, los cálculos de porcentajes/tasas, las transiciones de estado
y el render de texto se prueban con datos de muestra; solo los lectores que tocan el sistema
y el bucle de terminal son impuros.

## 2. Estructura del repositorio

```text
.
├── main.blood                  # Entry point: CLI + snapshot/TUI
├── package.blood               # Manifiesto Blood (deps: tui, allow_ffi)
├── package.lock                # Lock de dependencias
├── docs/
│   ├── ARCHITECTURE.md         # Este documento
│   ├── DESIGN.md               # Sistema visual y paleta
│   ├── PLAN.md                 # Hitos y estado de releases
│   └── USAGE.md                # Guía de usuario
├── src/
│   ├── metrics/                # Colectores y parsers puros
│   │   ├── cpu.blood
│   │   ├── memory.blood
│   │   ├── gpu.blood
│   │   ├── network.blood
│   │   ├── disk.blood
│   │   ├── processes.blood
│   │   └── processes_tests.blood
│   └── ui/
│       ├── theme.blood         # Tokens visuales y paleta tui
│       ├── format.blood        # Utilidades puras de formato
│       ├── state.blood         # View/Msg/AppState/Model y parse CLI
│       ├── dashboard.blood     # Snapshot vivo, colección y Dashboard
│       ├── pro.blood           # Vista Pro (ProData + draw_pro)
│       ├── procs_view.blood    # Máquina de estados y render de Procesos
│       ├── shell.blood         # Shell TUI, header/footer/ayuda y bucle
│       ├── snapshot.blood      # Render de snapshot en texto
│       └── *_tests.blood       # Pruebas de UI (format/pro/shell/…)
└── .github/workflows/ci.yml    # Check + tests VM en Actions
```

### 2.1 `main.blood` — CLI y arranque

Responsabilidades:

- Declara `main() -> u8` con `fails { std.sys.IoError, std.Malformed }` y provee los servicios
  de host (`std.sys.Host`, `std.os.Libc`, `std.os.ExitCleanup`, `terminal.HostSys`,
  `terminal.TermWakeCtlSys`).
- Parsea argumentos con `moniblood.ui.parse_cli(std.os.args())`:
  - `--snapshot` o `--once`: fuerza salida de texto.
  - `--no-color`: desactiva ANSI en snapshot.
  - `--view <nombre>` o `--view=<nombre>`: vista inicial (`dashboard`, `pro`, `procs`).
- Decide snapshot vs TUI con `should_snapshot(opts.snapshot, is_tty(0), is_tty(1))`: si
  `stdin` o `stdout` no son TTY, entra automáticamente en modo snapshot.
- **Ruta snapshot**: toma dos muestras separadas ~250 ms (`collect_snapshot` + `std.time.sleep`)
  para calcular porcentajes de CPU y tasas de red; lee procesos de forma tolerante; adapta con
  `snapshot_data_with_procs(snap, procs)`; decide color con `snapshot_color(is_tty(1),
  opts.no_color)` y escribe `render_snapshot(data, color)` por stdout.
- **Ruta TUI**: delega en `moniblood.ui.run_tui(opts.view)`.

### 2.2 `src/metrics/` — colectores Linux

Todos los módulos exponen structs planos + funciones `parse_*` puras y `read_*` impuras que
declaran `needs`/`fails` explícitos. Los parsers ignoran líneas malformadas y usan valores por
defecto cuando un campo opcional falta.

| Módulo | Structs principales | Funciones puras clave | Fuentes del sistema |
|--------|---------------------|-----------------------|---------------------|
| `cpu.blood` | `CpuTimes`, `CpuStat`, `LoadAvg`, `CpuSample` | `parse_cpu_line`, `parse_cpu_stat`, `parse_loadavg`, `parse_uptime`, `cpu_usage_pct`, `per_core_usage_pct` | `/proc/stat` (obligatorio), `/proc/loadavg` y `/proc/uptime` (opcionales, `?? ""`) |
| `memory.blood` | `Memory` | `parse_meminfo`, `used_pct`, `swap_used_pct`, `format_kib`, `render_memory` | `/proc/meminfo` |
| `gpu.blood` | `Gpu` | `parse_pci_id`, `parse_uevent`, `parse_vram_pair`, `parse_hwmon_temp`, `parse_hwmon_power`, `parse_nvidia_smi_csv`, `parse_nvidia_smi_text`, `vendor_name`, `is_available`, `render_gpus` | `/sys/class/drm/card*`, sysfs `device/*`, `hwmon/*` y `nvidia-smi` opcional |
| `network.blood` | `NetCounters`, `NetIface` | `parse_proc_net_dev`, `rate_bytes_per_sec`, `render_network` | `/proc/net/dev` + `/sys/class/net/<if>/{operstate,address,speed}` |
| `disk.blood` | `DiskIo`, `Mount`, `DiskUsage` | `parse_diskstats`, `parse_mounts`, `parse_df_b1`, `render_disks` | `/proc/diskstats`, `/proc/mounts`, `df -B1 --output=...` (fallback sin uso) |
| `processes.blood` | `Proc`, `StatusInfo`, `ProcSortKey` | `parse_stat`, `parse_status`, `parse_cmdline`, `filter_procs`, `sort_procs`, `can_signal`, `render_procs` | `/proc/<pid>/{stat,status,cmdline}` y `/proc` |

Detalles relevantes por colector:

- **CPU**: acumula ticks de `user`, `nice`, `system`, `idle`, `iowait`, `irq`, `softirq` y
  `steal`; entre dos muestras calcula porcentaje por Delta de total y ocupado, contando
  `iowait` como ocioso. `per_core_usage_pct` usa la muestra previa si existe y cae al
  porcentaje agregado si un núcleo es nuevo. Un delta total cero devuelve 0.
- **Memoria**: campos `MemTotal`, `MemAvailable`, `SwapTotal`, `SwapFree`, `SwapCached`,
  `Buffers`, `Cached`, `Shmem`, `Dirty`, `Slab` y `MemUsed`/`Used` opcional. Si no hay usado
  explícito, `used_kib = total - available` (saturado a 0 si available > total).
- **GPU**: escanea `/sys/class/drm/card<digits>` (ignora `card0-DP-1`, `renderD*`). Reconoce
  vendors PCI `0x1002` (AMD), `0x10de` (NVIDIA) y `0x8086` (Intel). Lee `device/vendor`,
  `device/uevent` (`DRIVER`, `PCI_SLOT_NAME`, `MODEL`/`PCI_ID`), `product_name`,
  `mem_info_vram_total`, `mem_info_vram_used`, `gpu_busy_percent` y `hwmon/hwmon*/{temp1_input,
  power1_average,power1_input}`. Después intenta `nvidia-smi` con
  `--query-gpu=name,pci.bus_id,memory.total,memory.used,utilization.gpu,temperature.gpu,power.draw
  --format=csv,noheader,nounits`; normaliza `00000000:01:00.0` a `0000:01:00.0`. **Deduplicación
  NVIDIA**: si `nvidia-smi` devolvió datos, se descartan las entradas de `sysfs` con vendor
  NVIDIA cuyo `pci_slot` ya aparece en la lista de `nvidia-smi`; luego se añaden las de
  `nvidia-smi`. Cualquier archivo ausente o `nvidia-smi` fallido se ignora (lista vacía o
  campos `.None`).
- **Red**: parsea las 16 columnas de `/proc/net/dev` (`rx_bytes`, `rx_packets`, `rx_errs`,
  `rx_drop`, …, `tx_bytes` en índice 8, `tx_packets`, `tx_errors`, `tx_dropped`; índice 11) y
  marca `lo` con `is_loopback`. `read_network` completa `operstate`, `mac` y `speed_mbps` desde
  `/sys/class/net/<if>/`; los atributos ausentes o ilegibles quedan vacíos/0.
  `rate_bytes_per_sec` devuelve 0 si `dt_ms == 0` o si el contador retrocede (reset).
- **Discos**: `parse_diskstats` extrae `name`, `reads`, `read_sectors`, `writes`,
  `write_sectors` y `io_ms` (índice 12, tiempo total de I/O). `parse_mounts` filtra
  pseudo-filesystems y conserva sistemas reales (`ext2/3/4`, `xfs`, `btrfs`, `f2fs`, `vfat`,
  `ntfs`, `exfat`, `zfs`, `nfs`, `cifs`, `fuseblk`, etc.), desescapando `\040`/`\011`/`\012`/
  `\134`. `read_disks` ejecuta `df -B1 --output=source,fstype,size,used,avail,target`; si
  falla (`IoError`/`Nonzero`) o no devuelve ninguna partición real, cae a `/proc/mounts` sin
  uso (`total_bytes = used_bytes = avail_bytes = 0`).
- **Procesos**: recorre entradas numéricas de `/proc`; lee `stat` con `rfind(")")` para tolerar
  `comm` con espacios/paréntesis, y `status` (`Uid`, `VmRSS`) y `cmdline` (NUL → espacio). Los
  procesos que desaparecen durante el escaneo se omiten. `can_signal` rechaza PID 0/1, el
  propio proceso, zombies (`Z`/`X`), estados terminales y PID fuera de rango `pid_t`.
  `send_signal` es la única función que envía la señal (`std.sys.Process.kill`, `SIGTERM`/
  `SIGKILL`) y vive en la capa de métricas, no en la UI.

### 2.3 `src/ui/` — presentación y estado

| Módulo | Responsabilidad |
|--------|-----------------|
| `theme.blood` | Única fuente de colores: `Theme`/`Rgb` con los tokens de `docs/DESIGN.md`, `default_theme()`, `palette()` resuelta a `tui.Color`, `tui_theme(depth)` para `pkg/tui` y helpers `usage_bar_color`/`usage_value_color` (rojo a partir de 70 % de uso, `red_kick` a partir de 85 %). Nadie más define constantes de color. |
| `format.blood` | Utilidades puras sin dependencia de `tui`: `format_bytes`, `format_kib`, `format_rate`, `format_uptime` (con guardas NaN/inf/negativos), `format_temp`, `format_power`, `percent`, `permille` (sin overflow para `u64`), `bar_text`, `sparkline`, `truncate` (elipsis `…` respetando UTF-8) y `pad_left`/`pad_right`. |
| `state.blood` | Modelo de aplicación: `View` (`Dashboard`, `Pro`, `Procs`), `Msg`, `AppState` (`view`, `should_quit`, `selected`, `message`, `show_help`), `Model` (`app`, `snap: Snapshot`, historiales `cpu_hist`/`ram_hist`/`net_hist`), `CliOptions` y `parse_cli`. Transiciones puras (`next_view`/`prev_view`, `apply_key`, `toggle_help`) y adaptación de eventos (`handle_event`, `handle_msg`). `apply_key` gestiona `1`/`2`/`3`, `Tab`/`Shift+Tab`, `?`/`Esc` para ayuda, `q`, y `↑/↓`/`j/k` de selección; mientras la ayuda está abierta solo `?`/`Esc`/`q` actúan. `is_ctrl_c_event` detecta Ctrl-C crudo y layouts no US. |
| `dashboard.blood` | Núcleo de datos del refresco TUI: `Snapshot` (memoria, CPU, GPU, red, discos, I/O, tasas, marcas `initialized`/`has_prev`, `sampled_ns`) y `collect_snapshot(prev, now_ns)` que llama a todos los colectores de forma tolerante. Historiales acotados (`HISTORY_LEN = 60`, refresco `REFRESH_MS = 1500`). Helpers puros de resumen/red/discos/GPU/sparklines (`disk_summary`, `primary_iface_index`, `interface_rates`, `net_rates`, `net_bar_permille`, `gpu_vram_pct`, `sparkline_parts`, `format_gpu_metrics`, etc.). Adaptadores `build_pro_data(snap)` para Pro y `snapshot_data`/`snapshot_data_with_procs` para snapshot. `draw_dashboard` pinta las tarjetas CPU/RAM/RED y GPU/DISCOS + resumen `▸`. |
| `pro.blood` (`namespace moniblood.ui.pro`) | Vista detallada: `ProData` con todos los campos con default, `NetRate`, `CoreCell`, helpers puros (`cores_grid`, `gpu_lines`, `mem_breakdown_lines`, `disk_io_line`, formateo de enlace/MAC/tasas) y `draw_pro` en un `tui.Scroll` con tarjetas NÚCLEOS, MEMORIA, GPU, RED y DISCOS. |
| `procs_view.blood` | Máquina de estados y render de la vista de procesos. `ProcsState` (query, `ProcSortKey`, `descending`, `selected`, `mode`, `pending_pid`, `pending_signal`, `message`), `ProcsMode` (`List`, `Filter`, `ConfirmKill`), `SignalIntent` y `ProcsAction`. `procs_apply_key` es una transición pura que devuelve `SignalIntent` al confirmar con `y`; **no envía señales**. Helpers puros `visible_procs` (filtro `filter_procs` + orden `sort_procs`), `visible_window`, `clamp_selection`, `signal_block_reason`, `state_label`, `sort_label`. `draw_procs_view`/`draw_procs_view_with_rows` renderizan barra de filtro, tabla, detalle, footer y diálogo modal de confirmación. |
| `shell.blood` | Shell TUI: header con pestañas y subrayado `━` rojo, footer con atajos, overlay de ayuda (`draw_help`, tecla `?`), `draw_model` que enruta la vista activa (`draw_dashboard`, `draw_pro(build_pro_data(model.snap))`, o el placeholder de Procesos) y `run_tui`. El bucle principal es propio (no `tui.run`): gestiona refresco periódico, muestras iniciales, render/flush, polling de entrada y despacho de eventos; restaura la terminal al salir. |
| `snapshot.blood` | `SnapshotData` (todos los campos con default) y render de texto puro: `render_snapshot(data, color)` / `render_snapshot_plain(data)`, `bar(pct)`, `top_procs(procs, limit)`. Genera cabecera, carga/uptime, CPU, MEMORIA, GPU, RED, DISCOS (con I/O) y PROCESOS (top 5 por RSS). En `color=true` envuelve segmentos con ANSI 24-bit a partir de `default_theme()`; en `color=false` no emite ANSI. Las líneas se limitan a 78 columnas con recorte ANSI-aware en modo color. |

## 3. Flujo de datos

### 3.1 Recolección tolerante en TUI

```text
/proc, /sys, nvidia-smi, df
        │
        ▼
read_* de src/metrics (con fails tipados)
        │  try/catch o ?? dentro de collect_snapshot
        ▼
Snapshot (dashboard.blood) ◄── anterior (prev)
        │
        ├── apply_snapshot(mut Model, snap)
        │       ├── actualiza model.snap
        │       └── push_history(cpu/ram/net_hist, HISTORY_LEN)
        │
        ├── draw_dashboard(model)              → tarjetas + sparklines
        ├── build_pro_data(model.snap)         → draw_pro(ProData)
        └── snapshot_data_with_procs(...)      → render_snapshot (CLI)
```

`collect_snapshot(prev, now_ns)`:

- Memoria, CPU, red e I/O: si el lector falla, **conserva el valor previo** (`prev.*`) en
  lugar de propagar el error.
- GPU y discos: si la lectura fresca devuelve una lista vacía y había datos previos, conserva
  la lista previa; si no, usa la fresca.
- Calcula `dt_ms` entre `prev.sampled_ns` y `now_ns`; con la primera muestra (`initialized ==
  false`) los porcentajes de CPU son 0/cero por núcleo y las tasas de red 0, y se evita
  publicar picos falsos.
- `cpu_pct` usa `cpu_usage_pct(prev.cpu.aggregate, cpu.aggregate)`; `core_pct` usa
  `per_core_usage_pct`; las tasas de red se calculan emparejando interfaces por nombre y
  omitiendo loopback.

El bucle de `run_tui` toma una primera muestra al arrancar, programa una segunda a ~250 ms
para que CPU/red aparezcan casi de inmediato, y después refresca cada `REFRESH_MS` (1500 ms).
Solo repinta cuando hay `dirty` (cambio de estado o nuevo snapshot) y hace flush del frame.

### 3.2 Snapshot CLI

```blood
// main.blood (resumen del flujo)
let t0 = std.perf.now_ns()
let snap0 = moniblood.ui.collect_snapshot(moniblood.ui.empty_snapshot(), t0)
std.time.sleep(std.time.millis(250i64))
let snap = moniblood.ui.collect_snapshot(snap0, std.perf.now_ns())
let procs: Vec<moniblood.metrics.Proc> = try {
    moniblood.metrics.read_procs()?
} catch {
    _ => Vec.new<moniblood.metrics.Proc>(),
}
let data = moniblood.ui.snapshot_data_with_procs(snap, procs)
let color = moniblood.ui.snapshot_color(std.sys.Stdio.is_tty(1i32), opts.no_color)
std.sys.Stdio.write_out(std.bytes.of_str(moniblood.ui.render_snapshot(data, color)))?
```

El snapshot reutiliza el mismo `Snapshot` y los mismos colectores que la TUI; la única
diferencia es que toma exactamente dos muestras y no entra en el bucle de terminal. El render
es completamente puro respecto a `SnapshotData`.

## 4. Principios de diseño del código

### 4.1 Separación pura/impura

- **Parsers puros** (`parse_*`): reciben texto y devuelven structs/`Option`/`Vec`; se prueban
  con muestras de `/proc`, `/sys`, `df` o `nvidia-smi`. No tocan el sistema.
- **Cálculos puros**: porcentajes, permille, tasas, ventanas de selección, orden/filtro de
  procesos, sparklines, formateo y adaptadores entre modelos.
- **Transiciones puras**: `apply_key`/`procs_apply_key` reciben estado + teclas y devuelven un
  estado nuevo (y en Procesos un `SignalIntent`). No mutan el sistema ni ejecutan I/O.
- **Lectores impuros** (`read_*`): declaran `needs { std.sys.Fs }`/`Process` y `fails`
  explícitos. Viven en `src/metrics/` o en `collect_snapshot`/`run_tui`/`main`.
- **Render separado**: las funciones `draw_*` solo pintan a partir de estado/datos; el único
  efecto de terminal está en `run_tui`.

### 4.2 Sistema visual centralizado

- Todos los colores provienen de `src/ui/theme.blood` (`default_theme()` para RGB/ANSI de
  snapshot y `palette()`/`tui_theme()` para la TUI). Ninguna vista hardcodea valores RGB.
- Las barras usan `█`/`░` con `usage_bar_color`/`usage_value_color`; los separadores usan
  `─` en color `rule`; los títulos usan mayúsculas y las pestañas activas se subrayan con `━`
  en rojo; los avisos de contexto empiezan por `▸` en `red_kick`.
- `theme.blood` es la única pieza que conoce `pkg/tui` además de las vistas y el shell.

### 4.3 Señales fuera de las transiciones puras

`procs_view.blood` separa la decisión de la acción: al pulsar `x`/`X` y confirmar con `y`,
`procs_apply_key` devuelve `ProcsAction.signal_to_send = .Some(SignalIntent { pid, sig })`.
El integrador (en la futura conexión de la vista Procesos con el shell) es quien debe llamar
a `moniblood.metrics.send_signal(intent.pid, intent.sig)`, que es la función con `needs
{ std.sys.Process }` y `fails { std.os.Errno }`. Así las pruebas pueden verificar toda la
lógica de selección, filtro, confirmación y bloqueo de PID peligrosos sin enviar señales
reales.

### 4.4 Tolerancia a fallos

- Los lectores de sysfs/GPU y atributos de red tratan archivos ausentes o malformados como
  `.None`/vacío/0.
- `read_disks` cae a `/proc/mounts` sin uso si `df` falla.
- `collect_snapshot` conserva el último valor conocido de cada métrica si su colector falla,
  y la UI muestra estados vacíos (`sin GPU detectada`, `sin interfaces`, `sin discos`,
  `sin procesos`) sin entrar en pánico.
- En procesos, las carreras de salida (`/proc/<pid>` desaparece) se ignoran; la lectura de
  `cmdline`/`status` usa UTF-8 lossy y valores vacíos si falla.
- Los porcentajes usan helpers sin desbordamiento (`percent`/`permille`) y los formateadores
  de tiempo/potencia manejan NaN, infinito y negativos.

## 5. Estrategia de pruebas

Herramientas obligatorias antes de integrar un cambio:

```sh
blood check                 # tipos, efectos, visibilidad, contratos
blood test --engine vm      # pruebas puras en la VM de Blood (sin Clang)
```

Criterios y patrones usados en el repositorio:

- **Sin hardware real**: los tests de métricas construyen textos de muestra (`/proc/stat`,
  `/proc/meminfo`, `/proc/net/dev`, `/proc/diskstats`, `/proc/mounts`, salida de `df -B1`,
  CSV de `nvidia-smi`) o structs sintéticos. No se ejecuta `df` ni se leen dispositivos reales
  en tests unitarios.
- **Tests puros en archivos hermanos o inline**: `src/metrics/processes_tests.blood`,
  `src/ui/format_tests.blood`, `src/ui/pro_tests.blood`, `src/ui/procs_view_tests.blood`,
  `src/ui/shell_tests.blood`, `src/ui/snapshot_tests.blood`, además de bloques `test` inline
  en los colectores y en `dashboard.blood`/`state.blood`/`theme.blood`.
- **Render con layout real de `pkg/tui`**: `pro_tests`, `procs_view_tests` y `shell_tests`
  crean `tui.View.new`, dibujan (`draw_pro`, `draw_procs_view_with_rows`, `draw_model`),
  ejecutan `tui.engine.layout`, `paint_base`/`paint_overlays` sobre un `terminal.Grid`,
  capturan filas de texto y comprueban `tui.lint_layout(...).len() == 0`. Así se detectan
  desbordes, solapamientos y regresiones visuales sin abrir una terminal.
- **Snapshot de texto**: `snapshot_tests` verifica secciones, formato de bytes/porcentajes,
  top 5 por RSS, ausencia de ANSI con `color=false`, presencia de ANSI 24-bit con
  `color=true`, límite de 80 columnas en plano y defaults de `SnapshotData`.
- **Máquina de estados de Procesos**: `procs_view_tests` cubre filtro, orden, movimiento,
  `visible_window`, confirmación/cancelación y bloqueo de PID 0/1/zombie; comprueba que las
  transiciones no requieren `Process`.
- **CI**: `.github/workflows/ci.yml` ejecuta `blood check` y `blood test --engine vm` en
  `ubuntu-latest` para PRs a `dev` y pushes a `main`/`dev`, cacheando `~/.blood` y
  `~/.cache/blood`. No instala Clang ni `lld` porque el motor VM no los necesita.

## 6. Cómo extender el proyecto

### 6.1 Añadir una métrica nueva

1. **Crea/amplía el colector** en `src/metrics/` con un struct de datos con defaults.
2. **Separa el parser puro**: `parse_*(text: str) -> ...` que tolere líneas malformadas y
   campos ausentes. Añade tests con texto de muestra en el mismo archivo o en
   `*_tests.blood`.
3. **Añade el lector impuro** `read_*()` con `needs { std.sys.Fs }` (y `std.sys.Process` si
   usas `df`/`nvidia-smi`) y `fails { std.sys.IoError, std.Malformed }` si lee ficheros.
4. **Incorpora el campo** a `Snapshot` en `dashboard.blood` y a `empty_snapshot()`.
5. **Actualiza `collect_snapshot`** leyendo el colector de forma tolerante: ante fallo,
   conserva el valor de `prev` o usa el valor por defecto.
6. **Expón el dato** en los adaptadores/vistas que lo necesiten (`ProData`/`build_pro_data`,
   `draw_*`, `SnapshotData`/`render_snapshot`) y añade tests puros y de layout.
7. Ejecuta `blood check` y `blood test --engine vm`.

### 6.2 Añadir una vista nueva

1. **Añade la variante** en `View` (`state.blood`), actualiza `view_name`, `parse_view`,
   `next_view`/`prev_view`, las teclas `1`/`2`/`3`… de `apply_key` y `parse_cli`.
2. **Define un struct de datos con defaults** (como `ProData`) y helpers puros para
   resumir/formatear; si necesitas datos nuevos, extiende `Snapshot` y `collect_snapshot`.
3. **Implementa `draw_*`** usando `palette()`/`usage_*_color`, componentes de `pkg/tui`
   (`v.row`, `v.col`, `v.scroll`, `v.progress`, `v.rich`), `format.blood` y sin colores
   literales.
4. **Integra la vista en `draw_model`** (`shell.blood`) y añade su ayuda en `draw_help` y
   el footer si aporta atajos nuevos.
5. **Añade pruebas** de helpers puros y de render con `tui.View` + `lint_layout`.
6. Si la vista tiene interacción compleja, sepárala en un módulo propio con estado puro y
   una acción que describa efectos a ejecutar fuera del render (patrón de `procs_view`).

## 7. Decisiones y limitaciones conocidas

- **Linux-only**: la lectura de métricas depende de `/proc` y `/sys`. En otros sistemas los
  colectores no aplican y la TUI carece de datos.
- **Sin demonio ni base de datos**: el snapshot vive en memoria durante la ejecución de la
  TUI. Los historiales de sparklines son ventanas acotadas (`HISTORY_LEN = 60`) que se
  reinician al salir.
- **GPU sin refresco si no hay fuente**: si ni `sysfs` ni `nvidia-smi` exponen cambios, los
  datos de GPU se mantienen o aparecen como `.None`/`n/d`; la temperatura y la potencia son
  opcionales y dependen de `hwmon`/`nvidia-smi`. No se usa FFI ni `NVML`/`libdrm`.
- **`df` como proceso externo**: el uso de disco depende de `df`; si no está o falla se
  muestran las particiones reales de `/proc/mounts` sin tamaño/uso. `nvidia-smi` es asimismo
  opcional.
- **Procesos en integración**: `procs_view.blood` (estado, filtro, orden, confirmación y
  render) está implementado y probado, pero el shell aún muestra el placeholder de la vista
  3 y `send_signal` todavía no se invoca desde el bucle de eventos. Está planificado para
  `v0.4.0`.
- **Snapshot de una sola captura**: el modo snapshot usa dos muestras separadas 250 ms para
  tasas/porcentajes; no es un modo de seguimiento continuo (eso corresponde a la TUI). El
  color ANSI solo se emite si `stdout` es TTY y no se pasa `--no-color`.
- **Ancho y terminal**: el layout de la TUI está pensado para terminales de 80x24 en
  adelante; el snapshot de texto recorta a 78 columnas visibles. Las métricas de red/CPU
  muestran `—`/`n/d` hasta disponer de una segunda muestra.
- **Versión visual**: el header y la ayuda del shell muestran la cadena `v0.1.0`; conviene
  sincronizarla con `package.blood` durante el pulido de `v1.0.0`.
- **Sin empaquetado nativo en CI**: CI valida con la VM de Blood (`--engine vm`); `blood
  build` y `blood test` nativo requieren Clang 16+ y no se ejecutan en Actions.
