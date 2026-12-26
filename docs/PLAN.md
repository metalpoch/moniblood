# Plan de proyecto

Cada hito termina en una versión **usable** y se publica como tag en `main`.

## Hitos

| Versión | Hito | Contenido |
|---------|------|-----------|
| `v0.1.0` | Métricas + shell TUI | Colectores CPU/RAM/GPU/red/discos/procesos y shell TUI con navegación básica (publicado) |
| `v0.2.0` | Dashboard real + refresco | Vista 1 conectada a todos los colectores, tarjetas CPU/RAM/RED/GPU/DISCOS con barras y sparklines, refresco periódico (publicado) |
| `v0.3.0` | Vista Pro + ayuda + snapshot | Vista 2 detallada (núcleos, memoria, GPU, red, discos e I/O), ayuda contextual `?`, snapshot completo (`--snapshot`/`--once`, `--no-color`) (publicado) |
| `v0.4.0` | Vista Procesos interactiva | Vista 3 conectada al shell: listar, filtrar, ordenar, inspeccionar y cerrar procesos con confirmación (`SIGTERM`/`SIGKILL`) (publicado) |
| `v1.0.0` | Pulido / QA final | Pruebas y documentación finales, empaquetado, QA de navegación y experiencia completa (publicado) |
| `v1.1.0` | Dashboard gráfico + toolchain local | Dashboard con donuts braille, medidores, áreas de historial, barras por núcleo y `TOP PROCESOS`; layout responsive 80x24/200x50 y script `setup-clang-local.sh` (publicado) |
| `v1.2.0` | Dashboard delimitado + pulido viz | Dashboard en tarjetas `.Single` con títulos canónicos y bandas (hero, detalle, paneles, `TOP PROCESOS`), gráficos pulidos, historiales capados a 4 filas, fixes de layout tall 200×120 y compacto 80×24, captura real en `docs/screenshots/dashboard.png` y QA visual (publicado) |
| `v1.3.0` | I/O de disco, red virtual, procesos e i18n | Tasas de lectura/escritura y utilización I/O de disco por dispositivo y agregadas; colapso de interfaces virtuales Docker/bridge; CPU%, RAM%, swap e I/O real por proceso con orden por CPU%; interfaz y snapshot en inglés por defecto con español seleccionable (`--lang es`/`MONIBLOOD_LANG`/menú `l`); títulos y versión visible alineados en `1.3.0` |

## Estado de releases

- **`v0.1.0`** — publicado: colectores de métricas Linux y shell TUI con vistas, cabecera,
  pestañas y navegación básica.
- **`v0.2.0`** — publicado: Dashboard con datos reales, tarjetas y sparklines, historiales
  acotados y refresco periódico (`REFRESH_MS`).
- **`v0.3.0`** — publicado: vista Pro detallada integrada en el shell, panel de ayuda (`?`)
  y snapshot de texto completo con color ANSI opcional y modo `--once`.
- **`v0.4.0`** — publicado: vista Procesos integrada en el shell con carga/refresco de
  `/proc`, filtro/orden, selección preservada por PID, confirmación con revalidación de
  seguridad y envío real de `SIGTERM`/`SIGKILL`; versión visible y manifiesto alineados en
  `0.4.0`.
- **`v1.0.0`** — publicado: QA final con revisión de render real sobre `pkg/tui`
  (`TestApp`), limpieza de lint, documentación final y versión visible y manifiesto
  alineados en `1.0.0`.
- **`v1.1.0`** — publicación histórica: Dashboard gráfico con `viz.blood` (donuts braille
  para CPU/RAM/GPU/disco, medidores de temperatura y potencia, áreas de historial, barras
  por núcleo, `TOP PROCESOS` y layout responsive 80x24/200x50), más toolchain local de
  compilación Clang 19 sin root (`scripts/setup-clang-local.sh`) y versión visible/manifiesto
  en `1.1.0`.
- **`v1.2.0`** — publicado: Dashboard delimitado en tarjetas `.Single` con título, divider y gap 1; títulos canónicos
  (`CPU`, `RAM`, `GPU`, `DISCOS`, `NÚCLEOS`, `GPUS`, `RED`, `TOP PROCESOS`) y bandas hero,
  detalle, paneles e inferior; gráficos pulidos (donuts braille con etiqueta central,
  medidores de temperatura/potencia, barras con octavos y separación, áreas de historial
  remuestreadas y capadas a 4 filas); fixes de layout tall 200×120 (`TOP PROCESOS` acotado a
  10 filas y margen `ground` limpio), compacto 80×24 (título integrado en el borde, pie sin
  divider, separación de DISCOS) y montajes sin truncar en ancho; captura real en
  `docs/screenshots/dashboard.png`, QA visual en `docs/QA-DASHBOARD.md` y versión
  visible/manifiesto en `1.2.0`.
- **`v1.3.0`** — publicado: tasas de I/O de disco (`R`/`W` bytes/s y utilización) por
  dispositivo y agregadas en Dashboard, Pro y snapshot; colapso de interfaces virtuales
  Docker/bridge en resumen `+N virtuales`; métricas ampliadas de Procesos (CPU%, RAM%,
  swap, I/O real, hilos, estado, orden por CPU%); interfaz y snapshot en inglés por defecto
  con español seleccionable mediante `--lang es`/`--language es`, `MONIBLOOD_LANG=es` o el
  menú de idioma (`l`) de la TUI; versión visible/manifiesto en `1.3.0`.

## Flujo de ramas

- `main`: solo versiones estables etiquetadas (`vX.Y.Z`). Se actualiza desde `dev` al cerrar un hito.
- `dev`: integración. Todo PR de agente apunta aquí.
- `feat/<area>-<descripcion>`, `fix/...`, `docs/...`, `chore/...`: ramas de trabajo desde `dev`.

## Roles de agentes

- **Agentes de implementación** (pi, `opencode-go/iceman-contributor-free`): cada uno toma un área, trabaja en su rama y abre PR a `dev`. Para esta release se usó `opencode-go/deepseek-v4.1-flash` como sustituto porque `iceman-contributor-free` estaba bloqueado por la política de entrenamiento del workspace.
- **Agente revisor/integrador**: revisa cada PR contra `dev` actualizado, ejecuta `blood check` y `blood test --engine vm`, y deja un veredicto. Detecta conflictos y regresiones.
- **Humano (`metalpoch`)**: aprueba merges a `main` y decide el alcance de cada hito.
