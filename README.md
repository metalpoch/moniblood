# moniblood

Monitor de recursos para terminal, escrito en [Blood](https://blood-lang.org/). Muestra CPU por núcleo, RAM, GPU (AMD y NVIDIA), red y discos, y permite analizar y cerrar procesos.

> Estado: **pre-alfa** (`v0.1.0` en desarrollo). Ver [docs/PLAN.md](docs/PLAN.md).

## Vistas

| Tecla | Vista | Descripción |
|-------|-------|-------------|
| `1` | Dashboard | Resumen de solo lectura, pensado para mirar de un vistazo |
| `2` | Pro | Detalle por núcleo, memoria, GPU, red y discos |
| `3` | Procesos | Listar, filtrar, inspeccionar y cerrar procesos |

El diseño visual sigue el sistema de [docs/DESIGN.md](docs/DESIGN.md).

## Requisitos

- [Blood](https://blood-lang.org/) 0.0.22 o superior.
- Linux x86-64 (lectura de `/proc` y `/sys`).
- Para compilar binarios: Clang 16+ (`BLOOD_CC`).
- Opcional: `nvidia-smi` para GPUs NVIDIA.

## Uso

```sh
blood test --engine vm      # pruebas
blood run -- --view dashboard
```

## Desarrollo

Ver [CONTRIBUTING.md](CONTRIBUTING.md) para ramas, commits y PR.
