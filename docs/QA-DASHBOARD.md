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
hc keys dash-80x24 '?'    # abrir ayuda
hc read --lines 0 dash-80x24
hc keys dash-80x24 '?'    # cerrar ayuda (Esc también)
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
  `GPUs`; paneles `RED`, `RAM`, `DISCOS`; inferior `TOP PROCESOS`.
- **B2** Los descriptores extra (`· N NÚCLEOS`, `· RSS`, estado de red, GPUs) aparecen
  como meta alineada a la derecha o en el cuerpo, sin sustituir al título canónico.
- **B3** Orden de bandas: hero arriba, detalle debajo, paneles después y `TOP PROCESOS`
  al final; en 200×50 `TOP PROCESOS` está visible en una columna.
- **B4** En 200×120 `TOP PROCESOS` usa dos columnas (si hay procesos suficientes) y no
  se corta a mitad de fila.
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

Fecha de ejecución: `____-__-__`  
Commit/rama: `________________`  
Binario: `/tmp/moniblood-qa` (sha256 `________________`)  
Terminal/entorno: `________________`

Rellenar con `OK`, `FALLO` o `N/A`, y anotar evidencia (línea de captura, archivo
`/tmp/qa-*.txt` o descripción) en Notas.

| ID | Comprobación | 80×24 | 120×40 | 200×50 | 200×120 | Notas / evidencia |
|----|--------------|-------|--------|--------|---------|-------------------|
| A1 | Bordes `.Single` en todas las regiones | | | | | |
| A2 | Título `ink_faint` bold + divider por tarjeta | | | | | |
| A3 | Gap 1 entre tarjetas y bandas | | | | | |
| A4 | Sin bordes dobles/anidados | | | | | |
| A5 | Borde nunca rojo; rojo solo semántico | | | | | |
| A6 | 80×24: todas las tarjetas delimitadas | | | | | |
| B1 | Títulos canónicos exactos | | | | | |
| B2 | Descriptores como meta/cuerpo | | | | | |
| B3 | Orden de bandas y `TOP PROCESOS` en 200×50 | | | | | |
| B4 | `TOP PROCESOS` 2 columnas en 200×120 | | | | | |
| B5 | 120×40: tres bandas legibles, sin procs forzados | | | | | |
| B6 | GPUs completas y legibles | | | | | |
| B7 | RED completa y legible | | | | | |
| B8 | RAM/DISCOS completos y legibles | | | | | |
| B9 | Estados vacíos dentro de tarjeta | | | | | |
| B10 | Sin placeholders confusos | | | | | |
| C1 | `%` de donuts centrado | | | | | |
| C2 | Gauges con etiqueta fija y valor en columna | | | | | |
| C3 | Números/unidades alineados sin elipsis en cifras | | | | | |
| C4 | Nombres truncados limpiamente | | | | | |
| C5 | Sin overflow horizontal | | | | | |
| C6 | Sin solapes de etiquetas/valores | | | | | |
| D1 | Donuts legibles y con pista correcta | | | | | |
| D2 | Umbrales de uso 70/85 | | | | | |
| D3 | Umbrales de temperatura 80/90 | | | | | |
| D4 | Umbrales de potencia 75/90 y escala ≥150 W | | | | | |
| D5 | Barras horizontales sólidas con octavos y `░` | | | | | |
| D6 | Barras verticales y strip de núcleos | | | | | |
| D7 | Áreas de historial acotadas y alineadas | | | | | |
| D8 | Sin `—` con datos tras refresco | | | | | |
| D9 | Ausencia real: `—` Faint y pista Dim | | | | | |
| D10 | Solo tokens de `palette()`/`tone_color` | | | | | |
| E1 | 80×24 compacto sin overflow | | | | | |
| E2 | 120×40 sin huecos entre tarjetas | | | | | |
| E3 | 200×50 sin huecos negros al fondo | | | | | |
| E4 | 200×120 sin muros de bloques | | | | | |
| E5 | Fondo `ground` continuo | | | | | |
| E6 | Márgenes exteriores correctos | | | | | |
| F1 | Teclas `1`/`2`/`3` conservan layout | | | | | |
| F2 | `?` y `q` sin restos | | | | | |
| F3 | Refresco de `TOP PROCESOS` | | | | | |
| F4 | Históricos avanzan | | | | | |
| F5 | Redimensionado robusto | | | | | |
| F6 | Sin `—` permanente ni bloqueos | | | | | |

## Hallazgos estáticos de la base v1.1.0

Revisión de código previa a la QA visual (para verificar que el rediseño en paralelo
corrige o decide cada punto):

1. **Tarjetas sin borde/divider**: `draw_panel` usa `border: .None` y los bloques
   compactos usan `gap: 0` sin borde ni `divider`; es el punto de partida que el rediseño
   debe cambiar a `.Single` + título + divider + gap 1 (ver `docs/DESIGN.md`).
2. **Títulos no canónicos**: el código v1.1.0 usa `CPU · N NÚCLEOS`, `CPU · NÚCLEOS`,
   el nombre de la GPU como título y `TOP PROCESOS · RSS`; normalizar a los títulos
   canónicos de la tabla y pasar descriptores a meta/cuerpo.
3. **Umbral de núcleos en barras verticales**: `bars_runs` usa solo dos tonos
   (`Ok`/`Red` con `high_threshold = 70`) mientras `core_strip_runs` y `usage_tone`
   usan tres bandas (70 % y 85 % con `RedKick`). Unificar o documentar la excepción.
4. **Discrepancia de helpers de color Pro/Dashboard**: `theme.usage_bar_color` devuelve
   `Ok`/`Red` (sin `RedKick`) y `usage_value_color` `Ink`/`RedKick` (sin `Red` intermedio),
   frente a `usage_tone`/`usage_center_tone` del Dashboard con tres bandas. Revisar
   consistencia entre vistas si se mantiene el mismo lenguaje de umbrales.
5. **Valor de temperatura/potencia bajo umbral**: en el código es `Ink` (no `Ok`); solo
   la barra usa `Ok`. Comprobar que la documentación y la implementación coinciden y que
   no se pinta texto verde.
6. **Textos de relleno en tarjetas hero**: en alturas grandes aparecen frases como
   `núcleos N · historial cpu`, `barras por núcleo y área en la banda inferior` o
   `temp y potencia en la banda inferior`; con las bandas ya visibles pueden resultar
   ruido. Decidir si se eliminan o se sustituyen por datos reales.
7. **GPUs con dos tarjetas**: `wide_gpu_section` abre paneles separados
   (`dash_gpu_0`/`dash_gpu_1`); si se implementa `GPUs` como tarjeta única, evitar
   bordes anidados y separar los bloques con divider/columnas.
8. **Presupuesto de ancho en compacto**: los cálculos actuales de `compact_*` usan
   `col_w`/`width` sin descontar el chrome de la nueva tarjeta (borde 2 + padding 2 +
   gap 1). Verificar que donut de 9 celdas, gauges y textos no desbordan a 80×24.
9. **200×120 y espacio sobrante**: el layout ancho acota alturas (`h1=11`, `h2=12`,
   `h3=14`, `h4 máx. 7`), por lo que puede quedar una gran zona inferior en `ground`.
   Verificar que no se percibe como hueco negro y que no se estiran áreas en muros de
   bloques; si hace falta, distribuir mejor el sobrante sin romper los topes.
10. **`%` de montajes**: el porcentaje de montaje usa `usage_center_tone`
    (`Ink` hasta 85 %, `RedKick` desde 85 %) aunque la barra sí tenga tres tonos; es
    coherente con el `%` central de donuts, pero conviene confirmarlo visualmente en la
    banda de `DISCOS`.
