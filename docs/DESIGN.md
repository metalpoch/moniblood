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
