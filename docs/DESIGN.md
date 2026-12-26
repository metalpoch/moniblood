# Sistema visual — moniblood

Inspirado en [blood-lang.org](https://blood-lang.org/): tipografía monoespaciada, fondo casi negro, un único acento rojo sangre y mucho espacio negativo.

## Paleta (tomada de `Home.css` del sitio)

| Token        | Hex       | Uso                                             |
|--------------|-----------|--------------------------------------------------|
| `ground`     | `#0a0a0a` | fondo de toda la app                             |
| `ink`        | `#f2f2f2` | texto principal, encabezados                     |
| `ink_dim`    | `#a0a0a0` | texto secundario, subtítulos                     |
| `ink_faint`  | `#666666` | etiquetas, unidades, ejes                        |
| `rule`       | `#262626` | separadores y líneas finas                       |
| `red`        | `#dc1f3a` | acento principal, alertas, barras de uso alto    |
| `red_kick`   | `#f4475f` | texto de énfasis sobre fondo oscuro             |
| `red_dim`    | `#4c1f2e` | barras de fondo (pista) y fondos de selección    |
| `ok`         | `#7fb88a` | estados sanos (uso bajo, servicio up)            |

Regla: el rojo marca *lo que importa*. No se usa para decoración.

## Tipografía

- Texto: monoespaciada (en terminal, la del usuario). Sitio: *Open Mono*.
- Titulares: MAYÚSCULAS con tracking (`REALLY FAST`, `WEBASSEMBLY`), peso medio.
- Pestañas: texto `ink_dim`; activa en `ink` con subrayado rojo (`━━`).
- Código/valores: números alineados a la derecha, unidades en `ink_faint`.

## Componentes

- **Barras de uso**: relleno con `█` en rojo y pista con `░` en `red_dim` (o `╱` al estilo "hatching" de la comparativa del sitio).
- **Badge de estado**: fondo `red`, texto `ground`, mayúsculas (`BOTH OPEN`, `ALERT`).
- **Sparklines**: `▁▂▃▄▅▆▇█` en `ink_dim`, pico actual en `red_kick`.
- **Marcas de flecha**: `▸` antes de la frase de contexto (igual que el sitio).
- **Separadores**: `─` en `rule`. Sin cajas dobles ni bordes gruesos.

## Vistas

1. **Dashboard** (solo lectura): resumen amigable — CPU total, RAM, GPU, disco y red en tarjetas con sparklines. Modo por defecto.
2. **Pro** (detallado): tablas por núcleo de CPU, desglose de memoria (used/cached/buffers/swap), VRAM/temperatura/potencia por GPU, interfaces de red y particiones.
3. **Procesos** (interactiva): listar, filtrar, ordenar, inspeccionar y cerrar (SIGTERM / SIGKILL) procesos con confirmación.

Navegación: `1` `2` `3` cambian de vista · `Tab` cicla · `q` sale · `?` ayuda.

## Gráficos y medidores

Los gráficos del Dashboard son puros (`src/ui/viz.blood`) y devuelven filas de `Run`
(ancho visible exacto + `Tone` semántico). El color final siempre sale de `palette()`
vía `tone_color`; no hay RGB literales en vistas.

- **Donuts braille**: aro de 2x4 dots por celda con `donut_runs` y etiqueta central
  (`42%`, `75%`, `48%`, `50%`) con `donut_centered_runs`. El aro es grueso (radio
  interior 0.55 del exterior) y el tono de cada celda se decide por el ángulo de su
  centro, produciendo arcos `used`/`track` limpios sin moteado. El relleno usa el tono
  de uso: `Ok` por debajo de 70 %, `Red` desde 70 % y `RedKick` desde 85 %; la pista es
  `RedDim` y el porcentaje central pasa a `RedKick` solo en uso crítico.
- **Barras horizontales**: `hbar_runs` usa bloques completos `█` y octavos
  `▏▎▍▌▋▊▉`, con pista `░` en `RedDim`; los medidores de enlace, swap, montajes y
  potencia reutilizan la misma escala 0–1000 permille.
- **Medidores de temperatura y potencia**: temperatura en escala 0–100 °C
  (`80 °C` → `Red`, `90 °C` → `RedKick` en la barra y en el valor, que pasa de `Ink` a
  `Red`/`RedKick`); potencia relativa a una escala mínima de 150 W que crece con el pico
  del historial (`gpu_power_hist`), con umbrales 75 % (`Red`) y 90 % (`RedKick`) en barra
  y valor (valor `Ink` por debajo del umbral).
  Las etiquetas ocupan una columna fija de 6 celdas más un espacio (`temp  `, `pot   `,
  `swap  `, `busy  `, `enlace`) y los valores se alinean a la derecha en columna.
  Si una lectura es `.None` se muestra `—` en tono `Faint` y la pista en `Dim`.
- **Áreas de historial**: `graph_runs` remuestrea el historial por vecino a todo el
  ancho, lo dibuja como área braille sólida normalizada al máximo (con base visible para
  valores positivos) y destaca la columna actual en `RedKick`/`Ink` como pico.
  RED usa dos áreas (rx en `Ok`/`Ink`, tx en `Red`/`RedKick`); CPU, RAM, GPU (VRAM y
  temperatura) y discos usan su propio historial. La altura de las áreas se acota
  (máximo 4 filas en todos los tamaños, constante `HISTORY_GRAPH_MAX`) para evitar
  muros de bloques; la altura sobrante se dedica a más filas de interfaces/montajes, el
  panel `TOP PROCESOS` con hbars o espaciado limpio.
- **Barras por núcleo**: `bars_runs` dibuja una columna vertical sólida por núcleo con
  octavos (`▁▂▃▄▅▆▇█`), separando columnas con 1 celda cuando el ancho lo permite
  (`values.len() * 2 <= width`), en `Ok` y `Red` a partir de 70 % de uso.
- **Layout responsive**: con viewport ≥ 120×30 el Dashboard usa bandas (4 tarjetas de
  resumen con donuts braille, detalle de CPU/GPU y banda inferior de RED/RAM/DISCOS) y,
  si sobra altura, `TOP PROCESOS` con hbars; el donut hero de GPU se etiqueta como
  `media` de VRAM agregada. En 80×24 o pantallas pequeñas usa el layout compacto: CPU
  arriba y bloques RAM/GPU/RED/DISCOS sin filas vacías; en GPU con 2 tarjetas muestra
  nombre corto + línea `usada/total % temp °C W` por GPU sin recortar nombres a medias.
  La delimitación de tarjetas, los títulos canónicos y la organización por bandas se
  fijan en [Dashboard: tarjetas, regiones y gráficos](#dashboard-tarjetas-regiones-y-gráficos).
  La línea de I/O muestra tasas actuales legibles (`R 1.2M/s · W 300K/s · 42%` o su
  variante compacta `R 1.2M/s W 300K/s 42%` si el ancho es justo), con los contadores
  acumulados compactos (`2.8M/13.7M`) anexados solo cuando caben; nunca parte una cifra.

## Dashboard: tarjetas, regiones y gráficos

Esta sección fija el sistema visual objetivo del Dashboard para que comparta lenguaje
con **Pro** y **Procesos** y deje de ser una mezcla de columnas sin delimitar. Las
constantes de color siguen viviendo solo en `src/ui/theme.blood`; las vistas usan
`palette()` y `tone_color`.

### Tarjetas

- **Contenedor**: `tui.Box` con `border: .Single`, `border_color: p.rule` (`#262626`),
  `background: p.ground` (`#0a0a0a`) y `padding: .x(1)`. Mismo chrome que `pro_card` de
  Pro y que los paneles de Procesos.
- **Cabecera estándar**: en modo ancho, primera fila de altura fija 1, título en
  MAYÚSCULAS con `foreground: p.ink_faint` y `bold: true`, `cut: .Right`. Debajo,
  `v.divider(foreground: p.rule)`.
- **Variante compacta (todo modo compacto: `vw < 120` o `vh < 30`)**: las tarjetas
  compactas integran el título canónico y su meta en la fila superior del borde
  (`┌─ CPU ─ meta ─┐`, mediante overlay), sin fila de `divider` extra, para conservar
  las 3 filas útiles de cuerpo en el caso base 80×24. El umbral de modo ancho es
  `vw >= 120 && vh >= 30`; cualquier viewport con `vw < 120` o `vh < 30` usa compacto.
  El resto del chrome es el mismo: borde `.Single`, `background: ground`,
  padding `.x(1)` y gap 1.
- **Separación**: gap de 1 celda entre tarjetas de una misma fila y entre bandas. El
  borde de cada tarjeta ocupa 1 celda por lado; el padding horizontal ocupa 1 celda más
  por lado, así que el ancho útil interior es `ancho_tarjeta - 4`. Los cálculos de
  donuts, gauges y textos deben restar ese chrome para no desbordar.
- **Fondo y vacíos**: el fondo `ground` se pinta de extremo a extremo en el root; las
  tarjetas no dejan celdas sin pintar ni “huecos negros” entre bandas. Una tarjeta con
  datos ausentes conserva borde, título y divider, y muestra `▸ sin ...` en `ink_dim` o
  `ink_faint`; nunca desaparece ni queda como un bloque vacío.
- **Sin bordes dobles ni anidados**: un único borde `.Single` por tarjeta. No hay cajas
  decorativas dentro de otra tarjeta, ni bordes gruesos, ni dobles líneas, ni sombras.
  Si una tarjeta agrupa varios elementos (p. ej. `GPUS` con dos GPU), esos bloques se
  separan con `divider` en `rule` o con columnas y gap, no con bordes hijos.
- **Acento**: el borde de tarjeta nunca es rojo en el Dashboard. El rojo (`red`,
  `red_kick`) queda reservado a umbrales, alertas y el acento activo de la navegación;
  `red_dim` es pista de barras/donuts y fondo de selección. Nada de rojo decorativo.

### Bandas, regiones y títulos canónicos

Los títulos de tarjeta son exactamente estos, en mayúsculas y sin sufijos que los
sustituyan. La información contextual extra (número de núcleos, `· RSS`, estado de red)
va como meta alineada a la derecha en la misma fila de título o en el cuerpo, nunca
reemplazando al título canónico.

| Banda | Tarjetas / títulos canónicos | Contenido |
|-------|------------------------------|-----------|
| **Hero** | `CPU`, `RAM`, `GPU`, `DISCOS` (4 tarjetas, peso 1 cada una) | Donut braille con `%` central, resumen corto (`carga`, `libre`, `media` de VRAM agregada, `peor` montaje), 2–4 líneas de apoyo según altura |
| **Detalle** | `NÚCLEOS` (peso 2), `GPUS` (peso 3) | `NÚCLEOS`: CPU %, carga, uptime, área de historial CPU y barras verticales por núcleo. `GPUS`: 1–2 bloques de GPU dentro de la tarjeta, separados por `divider` o columnas (sin bordes hijos); cada bloque muestra `GPU n · nombre` (completo o truncado con `…`), donut VRAM, libre, gauges `temp`/`pot`, `busy`/usada, driver/slot/vendor/VRAM cuando cabe, línea `usada/total % temp W` e historiales VRAM/temperatura, con `+N` si hay más GPU |
| **Paneles** | `RED`, `RAM`, `DISCOS` (3 tarjetas, peso 1) | `RED`: interfaz principal (física `up` preferida; si no hay físicas, virtual `up`), estado, velocidad, tasas ↓/↑, gauge `enlace`, dos áreas historial rx/tx, totales e interfaces físicas primero con resumen `+N virtuales (ejemplos)` para `veth*`/puentes de Docker. `RAM`: uso, swap con gauge, desglose buffers/cached/shmem/slab/dirty y área historial. `DISCOS`: total/usado/libre/peor, tasas `R`/`W` y utilización I/O, barras por montaje y área historial |
| **Inferior** | `TOP PROCESOS` | Hasta 12 procesos por RSS con hbar; meta `${n} procesos` a la derecha; 1 columna en 200×50 (4 filas visibles con el presupuesto actual) y 2 columnas (6 por columna) en 200×120, con altura acotada a 10 filas (título+divider+6 filas) y el resto como margen `ground` limpio |

- **Títulos verificados en dev**: la implementación actual usa los títulos canónicos
  exactos `CPU`, `RAM`, `GPU`, `DISCOS`, `NÚCLEOS`, `GPUS` (en mayúsculas), `RED`,
  `TOP PROCESOS`; los descriptores (`· N NÚCLEOS`, `· N procesos`, interfaz, etc.) van
  en la meta alineada a la derecha o en el cuerpo. En todo modo compacto (`vw < 120` o
  `vh < 30`), el título y la meta se integran en el borde superior.
- **Prioridad compacta (todo compacto; 80×24 como caso base)**: se conservan las
  regiones `CPU` (que absorbe el strip de núcleos), `RAM`, `GPU`, `RED` y `DISCOS`,
  todas delimitadas y con título integrado en el borde superior. `NÚCLEOS` como tarjeta
  separada y `TOP PROCESOS` solo aparecen si el presupuesto de altura lo permite (no en
  80×24); no se sacrifican legibilidad ni bordes por mostrarlos. El Dashboard compacto
  con viewport ≤ 24 filas omite además el `divider` superior del pie para ganar una fila
  de contenido.

### Gráficos, medidores y umbrales

Los gráficos puros viven en `src/ui/viz.blood` y devuelven `Run` con tono semántico;
`tone_color` los resuelve a la paleta. Los umbrales reales de `src/ui/dashboard.blood`
(v1.2.0) son la fuente de verdad y se documentan tal cual:

| Elemento | Escala / forma | Relleno y valor | Pista / ausencia |
|----------|----------------|-----------------|------------------|
| **Donuts braille** | Aro 2×4 dots/celda con radio interior 0.55×exterior y tono por ángulo del centro de celda; `%` central con `donut_centered_runs`; pista `RedDim` | `usage_tone`: `Ok` < 70 %, `Red` 70–84.9 %, `RedKick` ≥ 85 %. `usage_center_tone`: `Ink` < 85 %, `RedKick` ≥ 85 % | Sin dato: centro `—` en `Faint`, relleno `Dim`, pista `RedDim` (o `Dim` si no hay lectura) |
| **Barras horizontales** | `hbar_runs`: `█` completos + octavos `▏▎▍▌▋▊▉` y pista `░`; misma escala 0–1000‰ para enlace, swap, montajes y potencia | `usage_tone` para uso/enlace/swap/montajes; potencia con su escala propia | Pista `RedDim`; en lectura ausente `Dim` |
| **Temperatura** | Escala 0–100 °C saturada (`temp_permille = min(c, 100) × 10`); gauge `temp` | Barra `temp_tone`: `Ok` < 80 °C, `Red` 80–89 °C, `RedKick` ≥ 90 °C. Valor `temp_value_tone`: `Ink` < 80 °C, `Red` 80–89 °C, `RedKick` ≥ 90 °C | Pista `RedDim`; ausente: barra `Faint`, pista `Dim`, valor `—` `Faint` |
| **Potencia** | Escala `max(150 W, pico histórico de gpu_power_hist)`; gauge `pot` | Barra `power_tone`: `Ok` < 75 %, `Red` 75–89.9 %, `RedKick` ≥ 90 %. Valor `power_value_tone`: `Ink` < 75 %, `Red` 75–89.9 %, `RedKick` ≥ 90 % | Pista `RedDim`; ausente: barra `Faint`, pista `Dim`, valor `—` `Faint` |
| **Barras por núcleo** | `bars_runs` vertical con `▁▂▃▄▅▆▇█`, una columna sólida por núcleo (hasta el ancho) y 1 celda de separación cuando `values.len() * 2 <= width` | `Ok` < 70 %, `Red` ≥ 70 % (`high_threshold = 70`) | Columnas de separación y celdas sobrantes a la derecha en tono base |
| **Strip de núcleos** | `core_strip_runs` compacto `▁▂▃▄▅▆▇█`, hasta 16 | `Ok` < 70 %, `Red` 70–84 %, `RedKick` ≥ 85 % | Núcleo en 0 % conserva `▁` |
| **Áreas de historial** | `graph_runs` área braille remuestreada a todo el ancho, relleno sólido normalizado al máximo y base visible para valores positivos; columna actual en tono pico | CPU/RAM/GPU VRAM/disco: `Ok`/`Red`/`RedKick` según uso y pico `RedKick`; RED rx `Ok`/pico `Ink`, tx `Red`/pico `RedKick`; GPU temp `Red`/pico `RedKick` | Sin datos o máximo 0: filas de espacios del ancho exacto |

- **Medidores con etiquetas fijas**: etiqueta de 6 celdas a la izquierda + 1 espacio de
  separación (`temp`, `pot`, `swap`, `busy`, `enlace`), barra de hasta 12 celdas, relleno
  hasta completar el área y valor alineado a la derecha en 6 celdas. Todos los medidores
  de una misma tarjeta comparten columnas para que los valores queden en columna.
- **Barras sólidas**: los bloques de relleno son `█` con octavo parcial en el borde; no
  se usan caracteres ASCII improvisados ni rellenos con espacios coloreados.
- **Áreas acotadas**: la altura de las áreas de historial se limita a 4 filas en todos
  los tamaños (constante `HISTORY_GRAPH_MAX = 4`; GPU reparte VRAM y temperatura
  dentro de ese presupuesto, también hasta 4 filas). Si sobra altura, se dedica a más
  filas de interfaces/montajes/procesos o a espaciado limpio; nunca se estiran las áreas
  hasta formar muros de bloques.
- **Valores ausentes**: `—` se reserva para datos no disponibles o muestras aún sin
  segunda lectura (`has_prev`); si el colector entrega un valor real, nunca se muestra
  `—` en su lugar.
- **Unidades y números**: números a la derecha en columna, unidades e etiquetas en
  `ink_faint`, sin elipsis dentro de una cifra; los nombres largos se truncan con `…` o
  se abrevian antes de partir un glifo.

### Reglas de respuesta

| Viewport | Presupuesto de contenido | Comportamiento esperado |
|----------|--------------------------|-------------------------|
| **80×24** | 76×17 (compacto, pie sin `divider`) | CPU arriba con strip de núcleos; fila RAM/GPU; fila RED/DISCOS. Tarjetas con borde `.Single`, título y meta integrados en el borde superior (sin fila `divider` extra) y gap 1; donuts y gauges legibles; sin overflow ni etiquetas cortadas a medias |
| **120×40** | 116×32 (ancho) | Bandas hero (`CPU`, `RAM`, `GPU`, `DISCOS`), detalle (`NÚCLEOS`, `GPUS`) y paneles (`RED`, `RAM`, `DISCOS`), con título + divider estándar. Sin `TOP PROCESOS` si no queda altura libre suficiente (en 120×40 no queda) |
| **200×50** | 196×42 (ancho estándar) | Incluye `TOP PROCESOS` en una columna (hasta 4 filas visibles con el reparto actual). Las bandas consumen la altura disponible y no dejan huecos negros al fondo; fondos `ground` continuos y tarjetas completas |
| **200×120** | 196×112 (ancho `tall`) | `TOP PROCESOS` en dos columnas con 12 procesos (6 por columna) en un panel de 10 filas como máximo; alturas de tarjeta naturales, áreas de historial acotadas (máx. 4 filas) y sin muros de bloques; el sobrante (~52–53 filas) queda como margen `ground` limpio al fondo, no estirando gráficos ni paneles |

Criterios transversales de respuesta:

- El umbral de modo ancho es `vw >= 120 && vh >= 30`; con `vw < 120` o `vh < 30` el
  Dashboard usa el layout compacto (título integrado en el borde superior).
- El fondo `ground` cubre todo el viewport; el espacio negativo es intencional y nunca
  una banda huérfana sin delimitar entre tarjetas.
- Ningún glifo braille, bloque de octavo, borde o etiqueta se parte por la mitad; los
  textos que no caben usan `truncate` con `…` o se eliminan antes que desbordar.
- Los bordes y el gap 1 se mantienen en todos los tamaños; si el espacio es insuficiente
  se omiten regiones secundarias (p. ej. `TOP PROCESOS`), no el chrome de las tarjetas.
- El Dashboard no usa bordes dobles, líneas gruesas, rojo decorativo ni colores fuera
  de `palette()`. El rojo de foco/confirmación pertenece a Procesos, no a las tarjetas
  del Dashboard.
- En modo compacto (`vw < 120` o `vh < 30`) el título integrado en el borde superior; en
  80×24 (filas ≤ 24) también se omite el `divider` del pie. Son decisiones para conservar
  3 filas de cuerpo por tarjeta; no cambian el chrome del resto de vistas ni el de modo
  ancho.

### Decisiones y limitaciones

- Solo existe un estilo de tarjeta (`.Single` en `rule` + padding horizontal 1); no se
  implementan bordes dobles, gruesos ni sombras para no competir con los gráficos ni
  salir del presupuesto de pintado del runtime.
- Los glifos braille y de octavo son monocromos por celda; la semántica se transmite
  solo con los tonos de la paleta (`Ok`/`Red`/`RedKick`/`RedDim`/`Ink`/`Dim`/`Faint`).
- Los donuts usan una aproximación geométrica de rejilla (máscara braille por dot y
  tono por ángulo del centro de celda, no mayoría de dots) y no vectores; su
  legibilidad depende de mantener el ancho interior suficiente tras descontar borde y
  padding.
- El modo compacto prioriza mostrar todas las regiones principales delimitadas y
  legibles antes que conservar `NÚCLEOS` como tarjeta aparte o `TOP PROCESOS`; estas
  regiones secundarias dependen de la altura disponible.
- Las alturas de banda y de las áreas de historial están acotadas para evitar muros de
  bloques en pantallas altas; el espacio sobrante es negativo (`ground`), no decorativo.
  En `tall` (200×120), el panel `TOP PROCESOS` acota su altura a las filas de procesos que
  realmente muestra (10 filas: título, divider y 6 filas para 12 procesos en dos
  columnas); el resto es margen `ground` limpio (~52–53 filas) y no una banda huérfana.
