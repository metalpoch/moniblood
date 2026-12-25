# Plan de proyecto

Cada hito termina en una versión **usable** y se publica como tag en `main`.

## Hitos

| Versión | Hito | Contenido |
|---------|------|-----------|
| `v0.1.0` | Base + métricas | Esqueleto, colectores CPU/RAM/disco/red/GPU (AMD vía `/sys/class/drm`, NVIDIA vía `nvidia-smi`), salida de snapshot |
| `v0.2.0` | Dashboard | Vista 1 (solo lectura) en TUI con tema del sitio, refresco periódico |
| `v0.3.0` | Vista Pro | Vista 2 detallada: núcleos, memoria, GPU, red, discos |
| `v0.4.0` | Procesos | Vista 3: listar, filtrar, ordenar, inspeccionar y cerrar procesos |
| `v1.0.0` | Pulido | Pruebas, documentación de usuario, empaquetado, navegación completa |

## Flujo de ramas

- `main`: solo versiones estables etiquetadas (`vX.Y.Z`). Se actualiza desde `dev` al cerrar un hito.
- `dev`: integración. Todo PR de agente apunta aquí.
- `feat/<area>-<descripcion>`, `fix/...`, `docs/...`, `chore/...`: ramas de trabajo desde `dev`.

## Roles de agentes

- **Agentes de implementación** (pi, `opencode-go/iceman-contributor-free`): cada uno toma un área, trabaja en su rama y abre PR a `dev`.
- **Agente revisor/integrador**: revisa cada PR contra `dev` actualizado, ejecuta `blood check` y `blood test --engine vm`, y deja un veredicto. Detecta conflictos y regresiones.
- **Humano (`metalpoch`)**: aprueba merges a `main` y decide el alcance de cada hito.
