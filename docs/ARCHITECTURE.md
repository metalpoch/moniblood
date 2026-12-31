# Arquitectura — moniblood

Documento técnico de referencia para entender cómo está organizado `moniblood`, cómo fluyen
los datos desde el kernel hasta la terminal y cómo extender el proyecto sin romper sus
principios de diseño. Implementación en [Blood](https://blood-lang.org/) `0.0.28+`; licencia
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
│   i18n / theme / format / state / dashboard / pro / procs_view / shell │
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
│       ├── i18n.blood          # Language (English/Spanish), parser y helper tr
│       ├── theme.blood         # Tokens visuales y paleta tui
│       ├── format.blood        # Utilidades puras de formato
│       ├── state.blood         # View/Msg/AppState/Model y parse CLI
│       ├── dashboard.blood     # Snapshot vivo, colección y Dashboard
│       ├── pro.blood           # Vista Pro (ProData + draw_pro)
│       ├── procs_view.blood    # Máquina de estados y render de Procesos
│       ├── shell.blood         # Shell TUI, header/footer/ayuda y bucle
│       ├── snapshot.blood      # Render de snapshot en texto
│       ├── viz.blood           # Gráficos puros (donuts braille, barras, áreas)
│       ├── render_tests.blood  # QA de render real con TestApp y layout
│       └── *_tests.blood       # Pruebas de UI (format/pro/shell/…)
├── scripts/
│   └── setup-clang-local.sh    # Clang 19 + lld sin root en Debian/Ubuntu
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
  - `--lang en|es` / `--language en|es` (también `--lang=es`, `--language=es`): idioma de la
    interfaz y del snapshot. Ingles por defecto; `resolve_language` aplica la bandera explícita
    con prioridad sobre `MONIBLOOD_LANG` (`std.sys.Env.var`) y sobre el valor por defecto.
- Decide snapshot vs TUI con `should_snapshot(opts.snapshot, tty)` usando un `TtyState`
  (`stdin`/`stdout` de `std.sys.Stdio.is_tty`): si `stdin` o `stdout` no son TTY, entra
  automáticamente en modo snapshot.
- **Ruta snapshot**: toma dos muestras separadas ~250 ms (`collect_snapshot` + `std.time.sleep`)
  para calcular porcentajes de CPU y tasas de red; lee procesos de forma tolerante; adapta con
  `snapshot_data_with_procs(snap, procs)`; decide color con `snapshot_color(tty,
  opts.no_color)` y escribe `render_snapshot(data, true)` o `render_snapshot_plain(data)` por
  stdout.
- **Ruta TUI**: delega en `moniblood.ui.run_tui(opts.view)`.

### 2.2 `src/metrics/` — colectores Linux

Todos los módulos exponen structs planos + funciones `parse_*` puras y `read_*` impuras que
declaran `needs`/`fails` explícitos. Los parsers ignoran líneas malformadas y usan valores por
defecto cuando un campo opcional falta.

| Módulo | Structs principales | Funciones puras clave | Fuentes del sistema |
|--------|---------------------|-----------------------|---------------------|
| `cpu.blood` | `CpuTimes`, `CpuStat`, `LoadAvg`, `CpuSample` | `parse_cpu_line`, `parse_cpu_stat`, `parse_loadavg`, `parse_uptime`, `cpu_usage_pct`, `per_core_usage_pct` | `/proc/stat` (obligatorio), `/proc/loadavg` y `/proc/uptime` (opcionales, `?? ""`) |
| `memory.blood` | `Memory` | `parse_meminfo`, `used_pct`, `swap_used_pct`, `format_kib` | `/proc/meminfo` |
| `gpu.blood` | `Gpu` | `parse_uevent`, `parse_vram_pair`, `parse_hwmon_temp`, `parse_hwmon_power`, `parse_nvidia_smi_csv`, `parse_nvidia_smi_text`, `vendor_name` | `/sys/class/drm/card*`, sysfs `device/*`, `hwmon/*` y `nvidia-smi` opcional |
| `network.blood` | `NetCounters`, `NetIface` | `parse_proc_net_dev`, `rate_bytes_per_sec`, `is_virtual_iface_name`, `is_virtual_iface` | `/proc/net/dev` + `/sys/class/net/<if>/{operstate,address,speed}` |
| `disk.blood` | `DiskIo`, `DiskRate`, `DiskRateSummary`, `Mount`, `DiskUsage` | `parse_diskstats`, `parse_mounts`, `parse_df_b1`, `disk_io_rate`, `disk_io_rates` | `/proc/diskstats`, `/proc/mounts`, `df -B1 --output=...` (fallback sin uso) |
| `processes.blood` | `Proc`, `StatusInfo`, `ProcIo`, `ProcSortKey` | `parse_stat`, `parse_status`, `parse_io`, `parse_cmdline`, `cpu_pct_delta`, `apply_cpu_pct`, `proc_mem_pct`, `filter_procs`, `sort_procs`, `can_signal` | `/proc/<pid>/{stat,status,cmdline,io}` y `/proc` |

El render de texto de estas métricas vive en `src/ui/` (`snapshot.blood`, `pro.blood`, `procs_view.blood` y los formatters de `format.blood`), no en los colectores.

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
  NVIDIA cuyo `pci_slot` ya aparece en la lista de `nvidia-smi` y se añaden las de
  `nvidia-smi` (sustitución por `pci_slot`, no fusión de campos); las NVIDIA sin coincidencia
  en `nvidia-smi` permanecen desde `sysfs`. Cualquier archivo ausente o `nvidia-smi` fallido se
  ignora (lista vacía o campos `.None`).
- **Red**: parsea las 16 columnas de `/proc/net/dev` (`rx_bytes`, `rx_packets`, `rx_errs`,
  `rx_drop`, …, `tx_bytes` en índice 8, `tx_packets`, `tx_errors`, `tx_dropped`; índice 11) y
  marca `lo` con `is_loopback`. `read_network` completa `operstate`, `mac` y `speed_mbps` desde
  `/sys/class/net/<if>/`; los atributos ausentes o ilegibles quedan vacíos/0.
  `rate_bytes_per_sec` devuelve 0 si `dt_ms == 0` o si el contador retrocede (reset).
  `is_virtual_iface_name`/`is_virtual_iface` clasifican interfaces virtuales de
  contenedor/bridge (`veth*`, `docker*`, `br-*`, `podman*`, `virbr*`, `cni*`, `flannel*`,
  `cali*`, `tunl*`, `weave*`, `vxlan*`, sin incluir loopback). `primary_iface_index` y
  `net_rates` prefieren física `up`, luego física, luego virtual `up` y por último virtual.
- **Discos**: `parse_diskstats` extrae `name`, `reads`, `read_sectors`, `writes`,
  `write_sectors` y `io_ms` (índice 12, tiempo total de I/O). Entre dos muestras,
  `disk_io_rates` calcula por dispositivo y en agregado `read_bps` (`Δread_sectors × 512`
  por segundo), `write_bps` (`Δwrite_sectors × 512` por segundo) y `util_pct`
  (`Δio_ms / dt_ms × 100`, saturado a 100 %). Un intervalo cero, un contador que retrocede
  o un dispositivo nuevo sin muestra previa producen 0 en la métrica afectada; la primera
  muestra siempre reporta tasas 0. `parse_mounts` filtra
  pseudo-filesystems y conserva sistemas reales (`ext2/3/4`, `xfs`, `btrfs`, `f2fs`, `vfat`,
  `ntfs`, `exfat`, `zfs`, `nfs`, `cifs`, `fuseblk`, etc.), desescapando `\040`/`\011`/`\012`/
  `\134`. `read_disks` ejecuta `df -B1 --output=source,fstype,size,used,avail,target`; si
  falla (`IoError`/`Nonzero`) o no devuelve ninguna partición real, cae a `/proc/mounts` sin
  uso (`total_bytes = used_bytes = avail_bytes = 0`).
- **Procesos**: recorre entradas numéricas de `/proc`; lee `stat` con `rfind(")")` para tolerar
  `comm` con espacios/paréntesis y extrae estado, `ppid`, `utime`/`stime`, `starttime`,
  `vsize`, hilos y RSS en páginas; `status` aporta `Uid`, `VmRSS` y `VmSwap`; `cmdline` se
  convierte de NUL a espacio; `io` aporta `read_bytes`/`write_bytes` reales de disco (si falta
  o no hay permiso quedan en 0, sin error). Los procesos que desaparecen durante el escaneo se
  omiten. `apply_cpu_pct` (puro) calcula `% CPU` entre dos muestras con los ticks de CPU y
  `dt_ms`, emparejando PID **y** `starttime` para no heredar CPU de un PID reutilizado; sin
  muestra previa o con `dt_ms == 0` el primer valor es 0 (con `dt_ms == 0` se conserva el
  porcentaje previo si PID/starttime coinciden). `proc_mem_pct` (puro) calcula `% RAM` frente
  al `total_kib` del snapshot, sin leer hardware. `can_signal` rechaza PID 0/1, el propio
  proceso, zombies (`Z`/`X`), estados terminales y PID fuera de rango `pid_t`. `send_signal` es
  la única función que envía la señal (`std.sys.Process.kill`, `SIGTERM`/`SIGKILL`) y vive en
  la capa de métricas, no en la UI.

### 2.3 `src/ui/` — presentación y estado

| Módulo | Responsabilidad |
|--------|-----------------|
| `i18n.blood` | `Language` (`English` / `Spanish`, default English), `parse_language` (códigos `en`/`es` y nombres), `resolve_language` (flag CLI > `MONIBLOOD_LANG` > default), `tr(lang, en, es)` para textos bilingües, `language_label`/`language_code`. Sin dependencias de `tui`. |
| `theme.blood` | Única fuente de colores: `Theme`/`Rgb` con los tokens de `docs/DESIGN.md`, `default_theme()`, `palette()` resuelta a `tui.Color`, `tui_theme(depth)` para `pkg/tui` y helpers `usage_bar_color`/`usage_value_color` (rojo a partir de 70 % de uso, `red_kick` a partir de 85 %). Nadie más define constantes de color. |
| `format.blood` | Utilidades puras sin dependencia de `tui`: `format_bytes`, `format_kib`, `format_rate`, `format_uptime` (con guardas NaN/inf/negativos), `format_temp`, `format_power`, `percent`, `permille` (sin overflow para `u64`), `bar_text`, `sparkline`, `truncate` (elipsis `…` respetando UTF-8) y `pad_left`/`pad_right`. |
| `viz.blood` | Gráficos puros sin `tui.View` ni efectos: `Tone`/`Run`, `tone_color` (mapea tonos semánticos a `palette()`), `donut_runs`/`donut_centered_runs` (aros braille 2x4 dots con radio interior 0.55 y etiqueta central, tono por ángulo del centro de celda), `hbar_runs` (bloques completos + octavos con pista), `graph_runs` (área braille de historial remuestreada a todo el ancho con relleno sólido), `bars_runs` (barras verticales por núcleo/GPU con octavos y separación de 1 columna cuando `values.len() * 2 <= width`) y helpers `runs_width`/`runs_plain`. Todas las filas devueltas miden exactamente el ancho solicitado. |
| `state.blood` | Modelo de aplicación: `View` (`Dashboard`, `Pro`, `Procs`), `Msg`, `AppState` (`view`, `should_quit`, `selected`, `message`, `show_help`, `lang`, `show_lang_menu`, `lang_menu_index`), `Model` (`app`, `snap: Snapshot`, historiales acotados `cpu_hist`/`ram_hist`/`net_hist`/`net_rx_hist`/`net_tx_hist`/`disk_hist`/`gpu_vram_hist`/`gpu_temp_hist`/`gpu_power_hist`, `procs`, `procs_state`, `me_pid`), `CliOptions` (incluye `lang` y `lang_explicit`), `TtyState`, `VERSION = "v1.3.0"` y `parse_cli`. Transiciones puras (`next_view`/`prev_view`, `apply_key`, `toggle_help`, `open_language_menu`, `apply_lang_menu_key`), enrutado de Procesos (`apply_procs_key` según modo, `apply_procs_action`, `guard_signal_intent`, `apply_signal_outcome`), refresco (`collect_procs_timed` con `dt_ms` para el `% CPU`, `collect_procs_tolerant`, `apply_procs_refresh` que calcula `% RAM` contra `model.snap.mem.total_kib`, con selección por PID y cancelación de `ConfirmKill` si el pendiente desaparece/deja de ser señalable) y adaptación de eventos (`handle_event`, `handle_msg`). `handle_event` necesita `std.sys.Fs`/`std.sys.Process` para ejecutar `send_signal` y mostrar éxito o `Errno`. `apply_key` conserva los atajos globales/legado, abre el menú de idioma con `l` y lo navega (`↑`/`↓`/`j`/`k`, `Enter`, `Esc`); `apply_procs_key` da prioridad a globales en `List` (incluido `l`, que en `Filter` se escribe como texto y en `ConfirmKill` se ignora) y los desactiva en `Filter`/`ConfirmKill` (salvo Ctrl+C, detectado por `is_ctrl_c_event`). `sync_app` sincroniza `app.lang` con `procs_state.lang` y los mensajes de estado usan el idioma activo. `new_model_lang`/`new_model_with_procs_lang` aceptan el idioma inicial. `should_refresh_procs(view)` decide si el tick debe releer `/proc`: `View.Dashboard` (TOP PROCESOS) y `View.Procs`, no `View.Pro`. |
| `dashboard.blood` | Núcleo de datos del refresco TUI: `Snapshot` (memoria, CPU, GPU, red, discos, I/O, tasas de red y disco `disk_rates`/`disk_read_bps`/`disk_write_bps`/`disk_util_pct`, marcas `initialized`/`has_prev`, `sampled_ns`) y `collect_snapshot(prev, now_ns)` que llama a todos los colectores de forma tolerante (la transición pura de tasas de disco vive en `disk_rate_fields`). Historiales acotados (`HISTORY_LEN = 60`, refresco `REFRESH_MS = 1500`): `cpu_hist`, `ram_hist`, `net_hist` (rx+tx), `net_rx_hist`, `net_tx_hist`, `disk_hist` (% agregado), `gpu_vram_hist` (máximo % VRAM entre GPU), `gpu_temp_hist` (máxima °C) y `gpu_power_hist` (máxima potencia redondeada a W; alimenta la escala del gauge de potencia, no un área). `gpu_temp_hist` alimenta además el minigráfico de temperatura de la tarjeta GPU. Helpers puros de resumen/red/discos/GPU/sparklines (`disk_summary`, `physical_ifaces`, `virtual_iface_count`, `virtual_iface_summary`, `net_list_ifaces`, `primary_iface_index`, `interface_rates`, `net_rates`, `net_bar_permille`, `gpu_vram_pct`, `gpu_summary_permille`, `gpu_vram_max_pct`, `gpu_temp_max_c`, `gpu_power_max_w`, `sparkline_parts`, `format_gpu_metrics`, `format_count_short`, `disk_io_brief`, `disk_rate_brief`, `primary_disk_rate_index`, `gauge_runs`, tonos `usage_tone`/`usage_center_tone`/`temp_tone`/`temp_value_tone`/`power_tone`/`power_value_tone`, etc.). Adaptadores `build_pro_data(snap)` para Pro y `snapshot_data`/`snapshot_data_with_procs` para snapshot. `draw_dashboard` usa `model.app.lang` para títulos, metas, etiquetas y vacíos (`virtual_iface_summary_lang`, `display_iface_state`, `disk_io_brief_lang`, etc.). Es responsive: layout ancho (`>=120x30`) con bandas de tarjetas resumen (CPU/RAM/GPU/DISCOS con donuts braille y `media` de VRAM en el hero), detalle CPU/GPU (gauges temp/potencia, áreas de VRAM/temperatura), RED/RAM/DISCOS (áreas acotadas máx. 4 filas, gauges, más interfaces/montajes y barras por mount) y panel `TOP PROCESOS` (sin sufijo · RSS) con hbars cuando sobra altura: a `200x50` ocupa una columna y llena hasta abajo; en pantallas altas (`200x120`) se limita a 12 procesos en 2 columnas con altura 10 y deja margen `ground` limpio. Todas las regiones usan tarjetas delimitadas (`dash_card`, borde `.Single` en `rule`, título canónico + divider, gap 1): `CPU`, `RAM`, `GPU`, `DISCOS`, `NÚCLEOS`, `GPUS` (con tarjetas `GPU 1`/`GPU 2`), `RED`, `TOP PROCESOS`. Layout compacto cuando `vw < 120 || vh < 30` (p. ej. `80x24`): tarjetas con borde `.Single` y título integrado en el borde superior, sin fila divider extra, CPU con donut y % central, bloques RAM/GPU/RED/DISCOS en rejilla y sin filas vacías; el Dashboard omite el divider del pie en `80x24`. Las áreas de historial se capan a `HISTORY_GRAPH_MAX = 4` filas en todos los tamaños. Con `has_prev=false` muestra `—` en CPU/red; datos opcionales `.None` muestran `—` con tono `Faint`. |
| `pro.blood` (`namespace moniblood.ui.pro`) | Vista detallada: `ProData` con todos los campos con default, `NetRate`, `CoreCell`, `disk_io`, `disk_rates` y totales de disco, helpers puros (`cores_grid`, `gpu_lines`/`gpu_lines_lang`, `mem_breakdown_lines`, `disk_io_line`, formateo de enlace/MAC/tasas con `format_link_speed_lang`) y `draw_pro`/`draw_pro_lang`. Los títulos, cabeceras, estados vacíos y etiquetas usan `tr` con el idioma de la vista; `draw_pro` mantiene compatibilidad en inglés. `draw_network` lista físicas primero (luego loopback), limita la tabla a ~8 filas y colapsa virtuales en `+N virtuales (ejemplos)` en español y `+N virtual` en inglés; las tasas solo se muestran para interfaces visibles. Layout responsivo: compacto en `80x24` (cinco secciones visibles), dos columnas asimétricas a partir de 100 columnas y `tui.Scroll` detallado en ventanas estrechas y altas. |
| `procs_view.blood` | Máquina de estados y render de la vista de procesos. `ProcsState` (query, `ProcSortKey`, `descending`, `selected`, `mode`, `pending_pid`, `pending_signal`, `message`, `lang`), `ProcsMode` (`List`, `Filter`, `ConfirmKill`), `SignalIntent` y `ProcsAction`. `ProcSortKey` cicla `PID → RSS → CPU% → NAME/NOMBRE`; `sort_key_label_lang`, `signal_block_reason_lang` y los mensajes de estado/confirmación usan `state.lang`. `procs_apply_key` es una transición pura que devuelve `SignalIntent` al confirmar con `y` y conserva la selección por PID al reordenar; **no envía señales**. El filtro acepta letras, dígitos, espacio, `_`, `-`, `.`, `/` y `?`. Helpers puros `visible_procs` (filtro `filter_procs` + orden `sort_procs`), `visible_window`, `clamp_selection`, `state_label`, `format_io_pair`/`format_swap`. `draw_procs_view`/`draw_procs_view_with_rows` renderizan barra de filtro, tabla responsive (compacta <100 columnas: PID/STATE/CPU%/THREADS/RSS/MEM%/PROCESS/CMD; ancha ≥100: añade PPID/UID/I/O R/W), detalle en dos líneas de métricas más `cmd`, footer contextual según `ProcsMode` (en `List` incluye `? help`/`? ayuda`) y diálogo modal de confirmación; todos los textos visibles se localizan en inglés/español. El shell usa esta función y omite su propio footer en Procs para no duplicarlo. En 80×24 el presupuesto fijo es 15 filas (9 filas de tabla). |
| `shell.blood` | Shell TUI: header con pestañas y subrayado `━` rojo y `VERSION`, footer global en Dashboard/Pro (omite el suyo en Procs porque la vista dibuja el contextual por modo), panel de ayuda bilingüe (`draw_help`, tecla `?`), menú modal de idioma (`draw_language_menu`, tecla `l`: `English`/`Español`, `↑`/`↓`/`j`/`k`, `Enter`, `Esc`), `draw_model` que enruta la vista activa (`draw_dashboard`, `draw_pro_lang(build_pro_data(model.snap), lang)` o `draw_procs_view_with_rows`) y `run_tui`/`run_tui_lang` (arranca con el `Language` recibido, por defecto inglés). El bucle principal es propio (no `tui.run`): carga `me_pid` y procesos al arrancar, gestiona refresco periódico (procesos con `View.Procs` o `View.Dashboard` activa para refrescar TOP PROCESOS vía `should_refresh_procs`), muestras iniciales, render/flush, polling de entrada y despacho de eventos; restaura la terminal al salir. |
| `snapshot.blood` | `SnapshotData` (todos los campos con default, incluidas `disk_rates` y totales de disco) y render de texto puro: `render_snapshot(data, color)` / `render_snapshot_plain(data)` (inglés por defecto), `render_snapshot_lang(data, color, lang)` / `render_snapshot_plain_lang(data, lang)`, `bar(pct)`, `top_procs(procs, limit)`. Cabecera, secciones, etiquetas y mensajes vacíos se traducen con `tr` (p. ej. `MEMORY`/`MEMORIA`, `NETWORK`/`RED`, `DISKS`/`DISCOS`, `PROCESSES`/`PROCESOS`). Genera cabecera, carga/uptime, CPU, MEMORIA, GPU, RED (físicas + loopback, con resumen `+N virtuales` en vez de volcar `veth*`), DISCOS (línea `io total` y por dispositivo con `R`/`W` en `/s`, `util %` y línea `acum` con contadores) y PROCESOS (top 5 por RSS). En `color=true` envuelve segmentos con ANSI 24-bit a partir de `default_theme()`; en `color=false` no emite ANSI. Las líneas se limitan a 78 columnas con recorte ANSI-aware en modo color. |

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
        │       └── push_history(cpu/ram/net/net_rx/net_tx/disk/gpu_vram/gpu_temp/gpu_power_hist, HISTORY_LEN)
        │
        ├── draw_dashboard(model)              → layout responsive con viz.blood (donuts, gauges, áreas acotadas, barras, TOP PROCESOS)
        ├── build_pro_data(model.snap)         → draw_pro(ProData)
        ├── collect_procs_tolerant + apply_procs_refresh → Model.procs/procs_state → draw_procs_view_with_rows
        └── snapshot_data_with_procs(...)      → render_snapshot (CLI)
```

`collect_snapshot(prev, now_ns)`:

- Memoria, CPU, red e I/O: si el lector falla, **conserva el valor previo** (`prev.*`) en
  lugar de propagar el error. Las tasas de disco (`disk_rates` y agregados) se calculan
  entre `prev.disk_io` y la muestra actual; con `has_prev == false` se publican en 0, y si
  el colector falla se conservan `prev.disk_rates`/agregados.
- GPU y discos: si la lectura fresca devuelve una lista vacía y había datos previos, conserva
  la lista previa; si no, usa la fresca.
- Calcula `dt_ms` entre `prev.sampled_ns` y `now_ns`; con la primera muestra (`initialized ==
  false`) los porcentajes de CPU son 0/cero por núcleo y las tasas de red 0, y se evita
  publicar picos falsos. Solo el Dashboard usa `has_prev=false` para mostrar `—` en CPU y
  `↓— ↑—` en la tasa de red hasta la segunda muestra (o `sin GPU`/`sin discos`/`sin red` si no
  hay datos); Pro representa el primer CPU como 0 % y el resto con sus valores 0/n/d.
- `cpu_pct` usa `cpu_usage_pct(prev.cpu.aggregate, cpu.aggregate)`; `core_pct` usa
  `per_core_usage_pct`; las tasas de red se calculan emparejando interfaces por nombre y
  omitiendo loopback.

El bucle de `run_tui` toma una primera muestra al arrancar (además de `me_pid` y la lista
inicial de procesos), programa una segunda a ~250 ms para que CPU/red aparezcan casi de
inmediato, y después refresca cada `REFRESH_MS` (1500 ms). En cada tick relee `/proc` si
`should_refresh_procs(view)` es cierto —`View.Dashboard` para mantener fresco el panel
TOP PROCESOS y `View.Procs` para la tabla interactiva—, con el `dt_ms` real entre lecturas
para calcular `% CPU` por proceso, preservando selección por PID y cancelando `ConfirmKill`
si el PID pendiente desapareció o dejó de ser señalable. Solo repinta
cuando hay `dirty` (cambio de estado o nuevo snapshot) y hace flush del frame. En Procs el
shell omite su footer y deja el footer contextual por modo de la propia vista, de forma que
solo se dibuja un footer.

En el Dashboard los historiales se actualizan en `apply_snapshot`: los de CPU/red solo tras la
primera muestra (`has_prev`), mientras disco y GPU registran también la muestra inicial (con 0
como centinela cuando no hay telemetría GPU). El render usa `viz.blood` para todos los gráficos
y limita la altura de las áreas de historial (máx. 4 filas en ancho y 3 en compacto) para evitar
muros de braille; la altura sobrante en terminales grandes se reparte en el panel de procesos,
más filas de interfaces/montajes y donuts mayores, o queda como espaciado limpio.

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
let tty = moniblood.ui.TtyState { stdin: std.sys.Stdio.is_tty(0i32), stdout: std.sys.Stdio.is_tty(1i32) }
let text = if moniblood.ui.snapshot_color(tty, opts.no_color) {
    moniblood.ui.render_snapshot(data, true)
} else {
    moniblood.ui.render_snapshot_plain(data)
}
std.sys.Stdio.write_out(std.bytes.of_str(text))?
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
`state.blood` (`handle_event`) es quien ejecuta el envío: antes de llamar a
`moniblood.metrics.send_signal(intent.pid, intent.sig)` (con `needs { std.sys.Process }` y
`fails { std.os.Errno }`) revalida con `guard_signal_intent` que el PID siga existiendo y
pase `can_signal`; aplica el resultado con `apply_signal_outcome` (mensaje de éxito o
`Errno.message`) y, si tuvo éxito, refresca procesos de inmediato. Las transiciones puras
(`apply_procs_key`, `guard_signal_intent`, `apply_signal_outcome`, `apply_procs_action`) y
el refresco con cancelación de confirmación se prueban sin enviar señales reales.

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
  `src/ui/shell_tests.blood`, `src/ui/snapshot_tests.blood`, `src/ui/render_tests.blood`,
  además de bloques `test` inline en los colectores y en
  `dashboard.blood`/`state.blood`/`theme.blood`.
- **Render con layout real de `pkg/tui`**: `pro_tests`, `procs_view_tests`, `shell_tests` y
  `render_tests` crean `tui.View.new` o `tui.TestApp`, dibujan (`draw_pro`,
  `draw_procs_view_with_rows`, `draw_model`), ejecutan `tui.engine.layout`,
  `paint_base`/`paint_overlays` sobre un `terminal.Grid` (o el grid del `TestApp`), capturan
  filas de texto y comprueban `tui.lint_layout(...).len() == 0` y que ninguna línea exceda el
  ancho de pantalla. Así se detectan desbordes, solapamientos y regresiones visuales sin abrir
  una terminal; `TestApp.draw` se reserva para ejecución nativa porque `View.reset` usa un
  presupuesto de runtime no disponible en la VM, por lo que las pruebas VM reutilizan los
  campos públicos de `TestApp` y su API de captura (`contains`/`row`/`text`). `render_tests`
  cubre Dashboard gráfico (80x24, 120x40, 200x50 con `assert_fits`, braille/bloques y ≥70% de
  filas con contenido a 200x50), dos GPU, telemetría ausente, Pro (80x24/120x40), Procesos
  (lista/filtro/confirmación/sin coincidencias) y ayuda `?` en 80x24. Los tests puros de
  `dashboard.blood` cubren además los umbrales de tono (uso 70/85, temperatura 80/90, potencia
  75/90), el formateo compacto de contadores/I/O (`format_count_short`, `disk_io_brief`, `disk_rate_brief`) y el
  ancho/alineación de `gauge_runs`; las tasas de disco se cubren con muestras sintéticas
  de `/proc/diskstats`, primera muestra en 0, contador que retrocede y saturación al 100 %.
- **Idioma (i18n)**: `i18n.blood` prueba `parse_language`/`tr`/`resolve_language`; `state` prueba `parse_cli` con `--lang`/`--language`/`--lang=es`, apertura/navegación/cierre del menú de idioma y mensajes en ambos idiomas; `shell_tests`/`render_tests` renderizan Dashboard, Pro, Procesos, ayuda y overlay del menú en inglés y español comprobando `lint_layout` y textos traducidos; `snapshot_tests`/`pro_tests`/`procs_view_tests` cubren variantes en español de snapshot, Pro y Procesos.
- **Snapshot de texto**: `snapshot_tests` verifica secciones, formato de bytes/porcentajes,
  tasas de disco (`io total`, `R`/`W` por dispositivo, `util`, línea `acum`), fallback de
  contadores acumulados sin tasas, top 5 por RSS, ausencia de ANSI con `color=false`,
  presencia de ANSI 24-bit con `color=true`, límite de 80 columnas en plano y defaults de
  `SnapshotData`.
- **Máquina de estados de Procesos**: `procs_view_tests` cubre filtro, orden (incluido `CPU%`)
  con selección por PID, movimiento, `visible_window`, confirmación/cancelación, bloqueo de PID
  0/1/zombie/`x`, formato de I/O/swap y render compacto 80×24 / ancho 120×40; comprueba que las
  transiciones no requieren `Process`. `processes_tests` cubre parseo de `stat`/`status`/`io`
  con muestras, `apply_cpu_pct` (delta, primera muestra en 0, reutilización de PID por
  `starttime`) y `proc_mem_pct` frente a un total de muestra. `shell_tests` cubre
  enrutado por modo, refresco con selección por PID, cancelación de `ConfirmKill` ante PID
  desaparecido/no señalable, revalidación previa al envío, éxito/error de señal, layout con
  un único footer y versión visible.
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
  TUI. Los historiales de gráficos y sparklines (`cpu_hist`, `ram_hist`, `net_hist`,
  `net_rx_hist`, `net_tx_hist`, `disk_hist`, `gpu_vram_hist`, `gpu_temp_hist`,
  `gpu_power_hist`) son ventanas acotadas (`HISTORY_LEN = 60`) que se reinician al salir. La
  altura de las áreas se acota en el render para no convertir pantallas altas en muros de
  bloques.
- **GPU sin refresco si no hay fuente**: si ni `sysfs` ni `nvidia-smi` exponen cambios, los
  datos de GPU se mantienen o aparecen como `.None`/`n/d`; la temperatura y la potencia son
  opcionales y dependen de `hwmon`/`nvidia-smi`. No se usa FFI ni `NVML`/`libdrm`.
- **GPU por proceso no disponible**: `/proc` no expone VRAM ni uso de GPU por proceso de forma
  portable; AMD/Intel/NVIDIA requieren APIs o herramientas de fabricante. No se inventan datos
  ni se añaden dependencias/FFI: la vista Procesos muestra solo telemetría real disponible
  (CPU, RAM, swap, I/O de disco, hilos y estado). La GPU se monitoriza a nivel de sistema en
  Dashboard/Pro.
- **`df` como proceso externo**: el uso de disco depende de `df`; si no está o falla se
  muestran las particiones reales de `/proc/mounts` sin tamaño/uso. `nvidia-smi` es asimismo
  opcional.
- **Procesos integrado**: la vista 3 (y el panel TOP PROCESOS del Dashboard) está conectada al
  shell con refresco de `/proc` cada `REFRESH_MS` mientras está activa (`should_refresh_procs`),
  selección estable por PID, un único footer
  contextual y envío real de `SIGTERM`/`SIGKILL` tras confirmación y revalidación de
  `can_signal`. En modo filtro `/` y `?` son texto (no abren atajos); en `ConfirmKill` los
  atajos globales se ignoran salvo `Ctrl+C`. Los permisos de señal son los del usuario que
  ejecuta el monitor.
- **Snapshot de una sola captura**: el modo snapshot usa dos muestras separadas 250 ms para
  tasas/porcentajes; no es un modo de seguimiento continuo (eso corresponde a la TUI). El
  color ANSI solo se emite si `stdout` es TTY y no se pasa `--no-color`.
- **Ancho y terminal**: el layout de la TUI está pensado para terminales de 80x24 en
  adelante; el snapshot de texto recorta a 78 columnas visibles. En Procesos caben 9 filas
  de tabla a 80x24 (15 en terminales altas) y en alturas cortas se satura a 0–2 filas; la tabla
  compacta y la línea de detalle se adaptan al ancho para no desbordar. Solo el
  Dashboard muestra `—` en CPU/red hasta la segunda muestra; Pro y el snapshot usan los
  valores disponibles (0/n/d).
- **Versión visual**: el header y el panel de ayuda del shell usan
  `VERSION = "v1.3.0"`, alineado con `package.blood` (`1.3.0`).
- **Sin empaquetado nativo en CI**: CI valida con la VM de Blood (`--engine vm`); `blood
  build` y `blood test` nativo requieren Clang 16+ y no se ejecutan en Actions.

## 8. Toolchain local (Clang 19 sin root)

La compilación nativa (`blood build`, `blood test` nativo) necesita Clang 16+. Para equipos
Debian/Ubuntu sin permisos de root, el repositorio incluye `scripts/setup-clang-local.sh`:

- Descarga con `apt-get download` los paquetes `clang-19`, `lld-19`, `libclang-cpp19`,
  `libclang-common-19-dev`, `libclang1-19`, `libllvm19` y `llvm-19-linker-tools` (sin `sudo`).
- Los extrae con `dpkg-deb -x` en `$HOME/.local/opt/clang19` (cabeceras de recursos en
  `usr/lib/llvm-19/lib/clang/19`, librerías compartidas en `usr/lib/<multiarch>`, incluida
  `libLLVM.so.19.1`). Otras dependencias de desarrollo (`libc6-dev`, `libstdc++-14-dev`,
  `libgcc-14-dev`, `binutils`) se asumen del sistema; el script avisa si no puede compilar su
  prueba C++ completa.
- Crea wrappers ejecutables en `$HOME/.local/bin` para `clang`, `clang-19`, `clang++`, `lld`,
  `ld.lld`, `lld-link` y `wasm-ld`. Los wrappers exportan `LD_LIBRARY_PATH` hacia
  `$HOME/.local/opt/clang19/usr/lib/<multiarch>` (de donde resuelve `libLLVM.so.19.1` y las
  librerías de Clang) y pasan `-resource-dir` al driver. `clang++` usa `--driver-mode=g++` para
  activar el modo C++ y enlazar `libstdc++`.
- Es idempotente: si el toolchain ya está extraído (comprobando también `libLLVM.so.19.1`)
  omite la descarga, y solo reescribe los wrappers cuyo contenido cambia. Valida
  `clang --version`, que `ldd` resuelva `libLLVM.so.19.1` desde el prefijo, que `clang++ -###`
  incluya `-lstdc++` y que `ld.lld`/`lld-link`/`wasm-ld`/`lld` respondan a `--version`.
- Si la distribución no es Debian/Ubuntu o falla la descarga, muestra alternativas: instalar
  `clang`/`lld` con el gestor de paquetes del sistema o exportar `BLOOD_CC`.

Uso típico:

```sh
./scripts/setup-clang-local.sh
export PATH="$HOME/.local/bin:$PATH"
clang --version
mkdir -p ~/.local/bin
blood build -o ~/.local/bin/moniblood
~/.local/bin/moniblood --snapshot --no-color
blood test          # nativo (requiere el toolchain)
blood test --engine vm
```

En CI no se usa este script ni Clang: el workflow de `.github/workflows/ci.yml` solo ejecuta
`blood check` y `blood test --engine vm` con el motor VM.
