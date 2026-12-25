# Plan de proyecto

Cada hito termina en una versión **usable** y se publica como tag en `main`.

## Hitos

| Versión | Hito | Contenido |
|---------|------|-----------|
| `v0.1.0` | Base + métricas + shell | Colectores CPU/RAM/red/discos/GPU/procesos y shell TUI con navegación básica (publicado) |
| `v0.2.0` | Dashboard | Vista 1 con datos reales: tarjetas de CPU, RAM, GPU, red y discos con barras y sparklines, refresco periódico |
| `v0.3.0` | Pro + snapshot | Vista 2 detallada (núcleos, memoria, GPU, red, discos e I/O) y snapshot de texto completo (`--snapshot` / sin TTY) |
| `v0.4.0` | Procesos interactivos | Vista 3 conectada al shell: listar, filtrar, ordenar, inspeccionar y cerrar procesos con confirmación (`SIGTERM`/`SIGKILL`) |
| `v1.0.0` | Pulido | Pruebas, documentación de usuario, empaquetado, ayuda contextual (`?`) y navegación completa |

## Flujo de ramas

- `main`: solo versiones estables etiquetadas (`vX.Y.Z`). Se actualiza desde `dev` al cerrar un hito.
- `dev`: integración. Todo PR de agente apunta aquí.
- `feat/<area>-<descripcion>`, `fix/...`, `docs/...`, `chore/...`: ramas de trabajo desde `dev`.

## Roles de agentes

- **Agentes de implementación** (pi, `opencode-go/iceman-contributor-free`): cada uno toma un área, trabaja en su rama y abre PR a `dev`.
- **Agente revisor/integrador**: revisa cada PR contra `dev` actualizado, ejecuta `blood check` y `blood test --engine vm`, y deja un veredicto. Detecta conflictos y regresiones.
- **Humano (`metalpoch`)**: aprueba merges a `main` y decide el alcance de cada hito.
