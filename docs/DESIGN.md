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
  (`42%`, `75%`, `48%`, `50%`) con `donut_centered_runs`. El relleno usa el tono de uso:
  `Ok` por debajo de 70 %, `Red` desde 70 % y `RedKick` desde 85 %; la pista es `RedDim`
  y el porcentaje central pasa a `RedKick` solo en uso crítico.
- **Barras horizontales**: `hbar_runs` usa bloques completos `█` y octavos
  `▏▎▍▌▋▊▉`, con pista `░` en `RedDim`; los medidores de enlace, swap, montajes y
  potencia reutilizan la misma escala 0–1000 permille.
- **Medidores de temperatura y potencia**: temperatura en escala 0–100 °C
  (`80 °C` → `Red`, `90 °C` → `RedKick` tanto en la barra como en el valor); potencia
  relativa a una escala mínima de 150 W que crece con el pico del historial
  (`gpu_power_hist`), con umbrales 75 % (`Red`) y 90 % (`RedKick`) en barra y valor.
  Las etiquetas ocupan una columna fija de 6 celdas más un espacio (`temp  `, `pot   `,
  `swap  `, `busy  `, `enlace`) y los valores se alinean a la derecha en columna.
  Si una lectura es `.None` se muestra `—` en tono `Faint` y la pista en `Dim`.
- **Áreas de historial**: `graph_runs` dibuja el historial en braille alineado a la
  derecha, normalizado al máximo, con la columna actual en `RedKick`/`Ink` como pico.
  RED usa dos áreas (rx en `Ok`/`Ink`, tx en `Red`/`RedKick`); CPU, RAM, GPU (VRAM y
  temperatura) y discos usan su propio historial. La altura de las áreas se acota
  (máximo 4 filas en ancho y 3 en compacto) para evitar muros de bloques; la altura
  sobrante se dedica a más filas de interfaces/montajes, el panel `TOP PROCESOS · RSS`
  con hbars o espaciado limpio.
- **Barras por núcleo**: `bars_runs` dibuja una columna vertical por núcleo con octavos
  (`▁▂▃▄▅▆▇█`), en `Ok` y `Red` a partir de 70 % de uso.
- **Layout responsive**: con viewport ≥ 120×30 el Dashboard usa bandas (4 tarjetas de
  resumen con donuts braille, detalle de CPU/GPU y banda inferior de RED/RAM/DISCOS) y,
  si sobra altura, `TOP PROCESOS · RSS` con hbars; el donut hero de GPU se etiqueta como
  `media` de VRAM agregada. En 80×24 o pantallas pequeñas usa el layout compacto: CPU
  arriba y bloques RAM/GPU/RED/DISCOS sin filas vacías; en GPU con 2 tarjetas muestra
  nombre corto + línea `usada/total % temp °C W` por GPU sin recortar nombres a medias.
  Las tarjetas son columnas sin borde para mantener el presupuesto de pintado del
  runtime de pruebas. La línea de I/O usa contadores compactos (`sda 2.8M lect / 13.7M
  escr` o `sda 2.8M/13.7M`) sin elipsis dentro de un número.
