# Contribuir

## Ramas

- `main` — versiones estables (tags `vX.Y.Z`). No se hace push directo.
- `dev` — integración. Destino de todos los PR.
- Ramas de trabajo: `<tipo>/<area>-<descripcion-corta>`, p. ej. `feat/gpu-amd-vram`, `fix/procs-kill-zombie`.

Tipos: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `perf`.

## Commits (Conventional Commits)

```
<tipo>(<area>): <resumen en imperativo, <= 72 caracteres>

<cuerpo opcional: por qué, no qué>
```

Ejemplos:
- `feat(gpu): leer VRAM de tarjetas AMD desde sysfs`
- `fix(procs): no marcar zombies como terminables`

## Pull requests

1. Rama desde `dev` actualizado.
2. Antes de abrir el PR: `blood check` y `blood test --engine vm` en verde.
3. Base del PR: `dev`. Título con la misma convención que el commit principal.
4. Completar la plantilla (`.github/pull_request_template.md`): qué cambia, por qué, cómo se probó, riesgos.
5. El revisor deja su veredicto antes de cualquier merge a `dev`.

## Pruebas

- `blood test --engine vm` para pruebas puras (no requiere Clang).
- `blood test` nativo y `blood build` requieren Clang 16+ (`BLOOD_CC`).
- Los colectores deben tener pruebas con texto de muestra (p. ej. contenido de `/proc/meminfo`) en lugar de depender del hardware del CI.
