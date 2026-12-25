# QA visual del Dashboard

Checklist accionable para validar el rediseño del Dashboard (tarjetas con borde `.Single`,
bandas delimitadas, títulos canónicos y gráficos) con el binario real en PTY a
**80×24**, **120×40**, **200×50** y **200×120**. El sistema visual de referencia está en
[`docs/DESIGN.md`](DESIGN.md#dashboard-tarjetas-regiones-y-gráficos).

## Preparación

Requisitos: Linux, `blood`, `hc` (herdr-core) y Clang 16+ (en este entorno, Clang 19 local
en `~/.local/bin`).

```sh
export PATH="$HOME/.local/bin:$PATH"
blood check
blood test --engine vm
blood build -o /tmp/moniblood-qa
```

Comprobación rápida de que el binario arranca en modo texto (no sustituye la QA visual):

```sh
/tmp/moniblood-qa --snapshot --no-color | head -n 40
```

## Renderizar en PTY con `hc` y `stty`

Cada tamaño se lanza en su propio terminal persistente con el PTY dimensionado antes de
ejecutar el binario. Usar `--bg` para no volcar la pantalla al invocador y
`hc read --lines 0` para leer solo la pantalla visible.

```sh
# 80x24
hc run --bg --name dash-80x24 --cwd "$PWD" bash -lc \
  'export PATH="$HOME/.local/bin:$PATH"; stty rows 24 cols 80; exec /tmp/moniblood-qa --view dashboard'

# 120x40
hc run --bg --name dash-120x40 --cwd "$PWD" bash -lc \
  'export PATH="$HOME/.local/bin:$PATH"; stty rows 40 cols 120; exec /tmp/moniblood-qa --view dashboard'

# 200x50
hc run --bg --name dash-200x50 --cwd "$PWD" bash -lc \
  'export PATH="$HOME/.local/bin:$PATH"; stty rows 50 cols 200; exec /tmp/moniblood-qa --view dashboard'

# 200x120
hc run --bg --name dash-200x120 --cwd "$PWD" bash -lc \
  'export PATH="$HOME/.local/bin:$PATH"; stty rows 120 cols 200; exec /tmp/moniblood-qa --view dashboard'
```

Lectura y captura de evidencia:

```sh
hc read --lines 0 dash-80x24   | tee /tmp/qa-80x24.txt
hc read --lines 0 dash-120x40  | tee /tmp/qa-120x40.txt
hc read --lines 0 dash-200x50  | tee /tmp/qa-200x50.txt
hc read --lines 0 dash-200x120 | tee /tmp/qa-200x120.txt
```

Esperar al menos dos refrescos (~3 s) antes de capturar para que CPU y red tengan
segunda muestra y desaparezcan los `—` transitorios de arranque. Si se necesita volver a
leer tras cambiar de vista o esperar el refresco:

```sh
sleep 3
hc read --lines 0 dash-200x50
```

### Prueba de teclado y refresco

Con cualquiera de los terminales anteriores (p. ej. `dash-80x24`):

```sh
hc keys dash-80x24 2      # vista Pro
hc read --lines 0 dash-80x24
hc keys dash-80x24 3      # vista Procesos
hc read --lines 0 dash-80x24
hc keys dash-80x24 1      # volver a Dashboard
hc read --lines 0 dash-80x24
# hc 0.1.23 no acepta '?' como nombre de tecla; para la ayuda usar tmux o un PTY real:
#   tmux new -d -s qa 'stty rows 40 cols 120; /tmp/moniblood-qa'
#   tmux send-keys -t qa '?'; tmux capture-pane -pt qa
#   tmux send-keys -t qa Escape; tmux kill-session -t qa
hc keys dash-80x24 esc    # cerrar ayuda (si está abierta)
hc read --lines 0 dash-80x24
hc keys dash-80x24 q      # salir
```

Para comprobar el refresco de `TOP PROCESOS` y los históricos: en `dash-200x50`
leer la pantalla, esperar 3–5 s, volver a leer y comparar las filas de procesos y que
los históricos/brasas de CPU hayan avanzado; opcionalmente lanzar una carga temporal
(`yes > /dev/null` y cerrarla) y verificar que aparece en `TOP PROCESOS` y sube RAM/CPU.

Al terminar, cerrar todos los terminales con `q` (o `hc ls` para localizarlos):

```sh
hc keys dash-80x24 q
hc keys dash-120x40 q
hc keys dash-200x50 q
hc keys dash-200x120 q
```

## Checklist de QA visual

Marcar cada casilla con `OK`, `FALLO` o `N/A` en la tabla de resultados. Los códigos
`A1…F6` se usan como referencia en la tabla.

### A. Tarjetas y delimitación

- **A1** Todas las regiones visibles del Dashboard tienen borde `.Single` en `rule`
  (`#262626`) y fondo `ground`, sin desaparecer en ningún tamaño ni en estado vacío.
- **A2** Cada tarjeta tiene título en MAYÚSCULAS `ink_faint` bold en la primera fila y
  `divider` en `rule` justo debajo.
- **A3** Hay exactamente 1 celda de separación entre tarjetas de una fila y entre bandas;
  no hay bordes pegados ni dobles caras compartidas.
- **A4** No hay bordes dobles, gruesos, sombras ni cajas anidadas dentro de otra
  tarjeta; `GPUs` agrupa sus bloques sin bordes hijos.
- **A5** El borde de ninguna tarjeta del Dashboard es rojo; el rojo solo aparece en
  valores/umbrales, acentos de título/estado y navegación activa.
- **A6** En 80×24 todas las tarjetas conservan borde y título (ninguna se convierte en
  columna suelta sin delimitar).

### B. Regiones, títulos y contenido

- **B1** Títulos canónicos exactos: hero `CPU`, `RAM`, `GPU`, `DISCOS`; detalle `NÚCLEOS`,
  `GPUS`; paneles `RED`, `RAM`, `DISCOS`; inferior `TOP PROCESOS`.
- **B2** Los descriptores extra (`· N NÚCLEOS`, `· RSS`, estado de red, GPUs) aparecen
  como meta alineada a la derecha o en el cuerpo, sin sustituir al título canónico.
- **B3** Orden de bandas: hero arriba, detalle debajo, paneles después y `TOP PROCESOS`
  al final; en 200×50 `TOP PROCESOS` está visible en una columna.
- **B4** En 200×120 `TOP PROCESOS` usa dos columnas con hasta 12 procesos (6 por columna)
  y no se corta a mitad de fila.
- **B5** En 120×40 las tres bandas (hero, detalle, paneles) están presentes y legibles;
  `TOP PROCESOS` no aparece si no hay altura libre (comportamiento esperado).
- **B6** GPU: nombre completo o truncado con `…` (nunca cortado a mitad de glifo), donut
  de VRAM con `%` central, `temp`/`pot` con etiquetas y valores alineados, `busy` y
  libre; con `+N` si hay más GPU de las mostradas.
- **B7** RED: interfaz principal, estado `up`/`down`/`unknown`, velocidad, tasas `↓`/`↑`,
  gauge `enlace`, doble área rx/tx, totales e interfaces extra cuando caben.
- **B8** RAM: uso, gauge `swap`, desglose buffers/cached/shmem/slab/dirty y área de
  historial; DISCOS: total/usado/libre/peor, I/O compacto, barras por montaje e historial.
- **B9** Mensajes vacíos útiles (`▸ sin GPU detectada`, `sin discos`, `sin red`,
  `sin procesos`) dentro de tarjeta delimitada, sin bloques vacíos sin explicación.
- **B10** No quedan textos de relleno o placeholders que confundan con datos reales
  (p. ej. “en la banda inferior”) una vez que las bandas existen.

### C. Alineación, etiquetas y valores

- **C1** `%` central de donuts centrado horizontal y verticalmente; no se sale del aro
  ni pisa el borde.
- **C2** Gauges `temp`, `pot`, `swap`, `enlace` con etiqueta fija a la izquierda y valor
  alineado a la derecha en columna; todas las filas de una misma tarjeta comparten
  columnas.
- **C3** Números y unidades: valores a la derecha, unidades en `ink_faint`, sin `…`
  dentro de una cifra ni espacios que desalineen columnas.
- **C4** Nombres de GPU, interfaces, procesos y montajes que no caben usan `…` o forma
  abreviada limpia; nunca se parte un carácter o glifo braille por la mitad.
- **C5** En 80×24 y 120×40 ningún texto se desborda fuera de su tarjeta ni empuja el
  borde derecho más allá del viewport.
- **C6** Las etiquetas y valores de los medidores no se solapan en ninguna tarjeta de
  ancho reducido (80×24, 120×40).

### D. Gráficos y umbrales

- **D1** Donuts legibles en todos los tamaños: aro braille reconocible, relleno
  `Ok`/`Red`/`RedKick` y pista `RedDim`, sin glifos rotos.
- **D2** Umbrales de uso: `< 70 %` en `Ok`, `70–84.9 %` en `Red`, `≥ 85 %` en
  `RedKick` en relleno; el `%` central solo pasa a `RedKick` desde 85 % (antes `Ink`).
- **D3** Temperatura: barra `Ok` < 80 °C, `Red` 80–89 °C, `RedKick` ≥ 90 °C; valor
  `Ink` < 80 °C, `Red` 80–89 °C, `RedKick` ≥ 90 °C.
- **D4** Potencia: escala mínima 150 W que crece con el pico histórico; barra `Ok`
  < 75 %, `Red` 75–89.9 %, `RedKick` ≥ 90 %; valor `Ink` < 75 %, `Red` 75–89.9 %,
  `RedKick` ≥ 90 %.
- **D5** Barras horizontales sólidas: `█` con octavo parcial `▏▎▍▌▋▊▉` en el borde y
  pista `░` en `RedDim`; nunca rellenos con espacios coloreados ni ASCII improvisado.
- **D6** Barras verticales por núcleo con octavos `▁▂▃▄▅▆▇█` en columnas sólidas y, cuando
  el ancho lo permite (`values.len() * 2 <= width`), 1 celda de separación entre barras;
  el strip compacto de núcleos conserva una columna por núcleo y `▁` para 0 %.
- **D7** Áreas de historial en braille remuestreadas a todo el ancho del gráfico, con
  relleno sólido normalizado al máximo y columna actual destacada; no se estiran en
  muros de bloques en 200×120.
- **D8** `—` solo aparece cuando falta dato o en la primera muestra transitoria de
  CPU/red; tras dos refrescos con colectores disponibles no debe quedar ningún `—` con
  datos reales (salvo lecturas realmente ausentes, p. ej. temperatura/potencia de GPU).
- **D9** La pista de medidores con lectura ausente es `Dim` y el valor `—` es `Faint`;
  no se pinta una barra verde/roja falsa sin dato.
- **D10** No se usan colores fuera de la paleta (`palette()`/`tone_color`): sin RGB
  literales en vistas y sin rojos decorativos.

### E. Layout y fondos

- **E1** 80×24: layout compacto íntegro (CPU con strip de núcleos, RAM/GPU, RED/DISCOS),
  todo delimitado, sin overflow y sin filas de más que recorten la última tarjeta.
- **E2** 120×40: bandas hero/detalle/paneles completas, sin huecos negros entre tarjetas
  ni tarjetas de altura inconsistente que dejen un borde abierto.
- **E3** 200×50: las cuatro bandas (incluido `TOP PROCESOS`) llenan la altura útil; no
  hay huecos negros al fondo ni bandas huérfanas sin borde.
- **E4** 200×120: sin muros de bloques; áreas de historial acotadas y espacio sobrante
  como espaciado controlado o filas de lista, con el fondo `ground` continuo.
- **E5** El fondo `ground` cubre todo el viewport (cabecera, contenido y pie); no se ven
  celdas con color por defecto de terminal mezcladas con `#0a0a0a`.
- **E6** Los bordes de tarjeta en los extremos quedan a 1 celda del padding del shell
  (2 celdas laterales, 1 vertical) y no se pegan al borde del terminal ni se cortan.

### F. Interacción, refresco y estabilidad

- **F1** `1` muestra el Dashboard, `2` Pro y `3` Procesos; al volver con `1` el Dashboard
  se redibuja completo y delimitado.
- **F2** `?` abre la ayuda superpuesta y `?`/`Esc` la cierran sin dejar restos ni
  tarjetas corruptas; `q` sale limpiamente y restaura el terminal.
- **F3** `TOP PROCESOS` se refresca cada ~1,5 s y conserva el orden por RSS; lanzar una
  carga nueva la hace aparecer sin duplicar filas ni romper columnas.
- **F4** Los históricos (CPU, RAM, GPU, RED, DISCOS) avanzan con el refresco sin
  congelarse ni dejar de pintar tramos.
- **F5** Redimensionar el PTY (si se prueba con `stty`/terminal real) no rompe el layout
  ni deja bordes huérfanos.
- **F6** CPU/red no muestran `—` permanente cuando el sistema tiene datos; los
  colectores ausentes (sin GPU, sin swap, sin disco) degradan a estado vacío legible.

## Tabla de resultados

Fecha de ejecución: `2026-12-25`
Commit/rama: `a8321d9` (`dev`, rama de trabajo `docs/dashboard-final`)
Binario: `/tmp/mb4-moniblood` (sha256 `b20484b1b0a19f9ee49e1c49b69ecff30be0b8549fda641d7ebdd8bd2f486d49`)
Entorno: Linux, Clang 19 local (`~/.local/bin`), `hc 0.1.23`, PTY con `stty rows/cols`, capturas en `/tmp/mb4-*.txt`
Estado: **Fase 2 parcial**; 200×120 pendiente de revalidar cuando `fix/dashboard-tall` (mb-1) se fusione en `dev`.

Rellenar/actualizar con `OK`, `FALLO` o `N/A`; `OK*` = verificado por código/tests o sin muestra live del umbral. Las capturas de `hc read` no conservan ANSI: los colores se revisaron en `src/ui/dashboard.blood` (`p.rule`/`palette()`/`tone_color`) y en tests.

| ID | Comprobación | 80×24 | 120×40 | 200×50 | 200×120 | Notas / evidencia |
|----|--------------|-------|--------|--------|---------|-------------------|
| A1 | Bordes `.Single` en todas las regiones | OK | OK | OK | OK | Todas las tarjetas delimitadas en las 4 capturas |
| A2 | Título `ink_faint` bold + divider por tarjeta | OK | OK | OK | OK | 80×24 variante compacta: título+meta en borde superior sin divider extra; wide con título+divider |
| A3 | Gap 1 entre tarjetas y bandas | OK | OK | OK | OK | Bordes separados 1 celda, sin caras compartidas |
| A4 | Sin bordes dobles/anidados | OK | OK | OK | OK | `GPUS` agrupa bloques con divider vertical, sin cajas hijas |
| A5 | Borde nunca rojo; rojo solo semántico | OK* | OK* | OK* | OK* | `dash_card` usa `border_color: p.rule`; captura sin ANSI |
| A6 | 80×24: todas las tarjetas delimitadas | OK | N/A | N/A | N/A | CPU, RAM, GPU, RED, DISCOS con borde |
| B1 | Títulos canónicos exactos | OK | OK | OK | OK | CPU/RAM/GPU/DISCOS/NÚCLEOS/GPUS/RED/TOP PROCESOS (80×24 solo muestra los de compacto) |
| B2 | Descriptores como meta/cuerpo | OK | OK | OK | OK | Meta en borde compacto o fila de título; `GPU n · nombre` en cuerpo |
| B3 | Orden de bandas y `TOP PROCESOS` en 200×50 | N/A | N/A | OK | OK | 200×50: hero→detalle→paneles→TOP PROCESOS en 1 columna |
| B4 | `TOP PROCESOS` 2 columnas en 200×120 | N/A | N/A | N/A | OK* | 12 procesos (6+6) en 2 columnas; panel con demasiado alto vacío → ver I1/E4 |
| B5 | 120×40: tres bandas legibles, sin procs forzados | N/A | OK | N/A | N/A | Hero, NÚCLEOS/GPUS y RED/RAM/DISCOS completos; sin TOP PROCESOS |
| B6 | GPUS completas y legibles | OK | OK | OK | OK* | 80×24: 2 GPU en compacto (nombre GPU2 en cuerpo); wide: bloques completos, sin truncar glifos |
| B7 | RED completa y legible | OK | OK | OK | OK* | Interfaz/estado/velocidad, tasas, gauge `enlace`, historial e interfaces |
| B8 | RAM/DISCOS completos y legibles | OK | OK | OK | OK* | 80×24 fallback compacto con separador pegado → I2; 200×120 filas vacías por tall → I1 |
| B9 | Estados vacíos dentro de tarjeta | N/A | N/A | N/A | N/A | Sistema con GPU/red/discos; revisado en código (`sin GPU detectada`, `sin discos`, `sin red`, `sin procesos`) |
| B10 | Sin placeholders confusos | OK | OK | OK | OK | Sin textos “en la banda inferior”; datos reales |
| C1 | `%` de donuts centrado | OK | OK | OK | OK | 5%, 18%, 39%, 33% centrados en el aro |
| C2 | Gauges con etiqueta fija y valor en columna | OK | OK | OK | OK | `temp`/`pot`, `swap`, `enlace` alineados; en compacto GPU usa líneas de métricas |
| C3 | Números/unidades alineados sin elipsis en cifras | FALLO | OK | OK | OK | 80×24: `libre 874.2G·usado 445.6G` sin espacios alrededor de `·` (I2); resto alineado |
| C4 | Nombres truncados limpiamente | OK | OK | OK | OK | Elipsis limpias (`/mnt/m…`, `/mnt/multimed…`, `/mnt/mult…`); ver observación I3 |
| C5 | Sin overflow horizontal | OK | OK | OK | OK | Ancho máximo de captura = 80/120/200/200 columnas, sin líneas extra |
| C6 | Sin solapes de etiquetas/valores | OK | OK | OK | OK | Sin solapes en capturas ni en compacto |
| D1 | Donuts legibles y con pista correcta | OK | OK | OK | OK | Aros braille reconocibles en 4 tamaños; 200×120 donut hero 8 filas |
| D2 | Umbrales de uso 70/85 | OK* | OK* | OK* | OK* | `usage_tone`/`usage_center_tone` verificados en código y tests; sistema en 5–39 % |
| D3 | Umbrales de temperatura 80/90 | OK* | OK* | OK* | OK* | Código/tests; GPU live 38–46 °C (bajo umbral) |
| D4 | Umbrales de potencia 75/90 y escala ≥150 W | OK* | OK* | OK* | OK* | Código/tests (`gpu_power_scale_w` mínimo 150 W); GPU live 6 W/35–40 W |
| D5 | Barras horizontales sólidas con octavos y `░` | OK | OK | OK | OK | `█` + `▎/▋/▉/▏` y pista `░` visibles en enlace/swap/montajes/procesos |
| D6 | Barras verticales y strip de núcleos | OK | OK | OK | OK | Columnas con espacio cuando cabe (`▁ ▂ ...`); strip compacto en meta CPU |
| D7 | Áreas de historial acotadas y alineadas | OK | OK | OK | OK | 4 filas máx. en wide/3 compacto; bandas braille sólidas por historial plano (I4), sin muro alto |
| D8 | Sin `—` con datos tras refresco | OK | OK | OK | OK | Tras 3 s sin `—` en CPU/RAM/red/GPU/discos; valores reales |
| D9 | Ausencia real: `—` Faint y pista Dim | N/A | N/A | N/A | N/A | Sin lecturas ausentes en el equipo; revisado en código |
| D10 | Solo tokens de `palette()`/`tone_color` | OK* | OK* | OK* | OK* | Sin RGB literales en dashboard/viz; revisión de código |
| E1 | 80×24 compacto sin overflow | OK | N/A | N/A | N/A | 76×17 útiles; 3 tarjetas de 5 filas + gaps 1; pie sin divider; I2 cosmético en DISCOS |
| E2 | 120×40 sin huecos entre tarjetas | N/A | OK | N/A | N/A | Bandas completas, gap 1 |
| E3 | 200×50 sin huecos negros al fondo | N/A | N/A | OK | N/A | 4 bandas (incl. TOP PROCESOS) llenan 42 filas útiles |
| E4 | 200×120 sin muros de bloques | N/A | N/A | N/A | FALLO | Sin muros braille altos, pero panel TOP PROCESOS con ~43 filas vacías (I1, `fix/dashboard-tall` en curso) y filas vacías en NÚCLEOS/GPUS/RAM/DISCOS |
| E5 | Fondo `ground` continuo | OK* | OK* | OK* | OK* | `root`/`content`/tarjetas con `background: p.ground`; captura sin ANSI |
| E6 | Márgenes exteriores correctos | OK | OK | OK | OK | 2 celdas laterales y 1 vertical; bordes no pegados al viewport |
| F1 | Teclas `1`/`2`/`3` conservan layout | N/A | OK | N/A | N/A | Probado en 120×40: Pro, Procesos y vuelta a Dashboard redibujan bien |
| F2 | `?` y `q` sin restos | N/A | OK | N/A | N/A | Ayuda verificada con PTY/tmux (hc keys no acepta `?` en 0.1.23), Esc cierra; `q` sale limpio |
| F3 | Refresco de `TOP PROCESOS` | N/A | N/A | OK | N/A | 538→535 procesos y RSS actualizado en 4 s en 200×50 |
| F4 | Históricos avanzan | N/A | N/A | OK | N/A | CPU/RAM/red actualizan sus series entre capturas de refresco |
| F5 | Redimensionado robusto | N/A | N/A | N/A | N/A | No probado en esta pasada (sin `stty` dinámico sobre proceso vivo) |
| F6 | Sin `—` permanente ni bloqueos | OK | OK | OK | OK | Valores numéricos tras refresco; sin cierres inesperados; `blood check`/tests OK |

## Hallazgos e incidencias (Fase 2 parcial, dev a8321d9)

1. **I1 (conocida, bloquea cierre de 200×120)**: en 200×120 la banda `tall` asigna h4≈54
   filas a `TOP PROCESOS`; el panel muestra solo 12 procesos (2 columnas × 6 filas) y
   deja ~43 filas vacías dentro del borde. El mismo reparto tall deja filas vacías al
   fondo de `NÚCLEOS` (~3), `GPUS`, `RAM` y `DISCOS`. En curso en `fix/dashboard-tall`
   (mb-1); 80×24, 120×40 y 200×50 no se ven afectados.
2. **I2 (menor, cosmético 80×24)**: el fallback compacto de `DISCOS` muestra
   `libre 874.2G·usado 445.6G` sin espacios alrededor de `·`; además el meta trunca
   `peor /mnt/m… 65%` con elipsis correcta. Propuesta: conservar ` · ` o abreviatura
   limpia cuando no cabe, sin pegar etiquetas.
3. **I3 (menor, cosmético en ancho)**: los nombres de montaje se truncan a 10 columnas
   fijas (`mount_w = min(10, width/3)` en `draw_mount_bar`), por lo que en 200×120
   `/mnt/multimedia` se ve `/mnt/mult…` pese a sobrar ancho en la tarjeta `DISCOS`. En
   120×40 el meta `peor /mnt/multimed…` es esperable por ancho limitado.
4. **I4 (observación visual)**: las áreas de historial se dibujan como bandas braille
   sólidas (`⣿`) porque el historial es plano y se normaliza a su máximo. Están
   acotadas a 4 filas (3 en compacto) y no forman muros altos, pero conviene revisarlas
   con carga variable y en color real.
5. **I5 (herramienta QA)**: `hc 0.1.23` rechaza `?` como nombre de tecla y `shift+/` no
   dispara la ayuda; se verificó con `tmux send-keys '?'`/PTY (`ATAJOS` se dibuja sobre
   el Dashboard y `Esc` lo cierra). Documentar tmux/PTY para esa tecla.
6. **I6 (cobertura de color/umbrales)**: `hc read` no conserva ANSI. Los bordes (`p.rule`)
   y el uso exclusivo de `palette()`/`tone_color` se revisaron en código y tests; no hubo
   muestras live por encima de 70 % de uso, 80 °C o 75 % de potencia, así que los tonos
   rojos de umbral quedan pendientes de una pasada visual con carga real.

## Revalidación pendiente (al fusionar fix/dashboard-tall)

- Reconstruir `blood build -o /tmp/mb4-moniblood` sobre `dev` actualizado.
- Repetir 200×120: confirmar que `TOP PROCESOS` en 2 columnas ajusta su altura a 12
  procesos (sin filas vacías) y que `NÚCLEOS`/`GPUS`/`RAM`/`DISCOS` no dejan huecos
  interiores; actualizar E4/B8/D7 y retirar I1 si procede.
- Revisar en color real los umbrales altos de uso/temperatura/potencia si hay carga
  disponible, y valorar I2/I3 si se incluyen en el mismo arreglo.
