# moniblood

[![CI](https://github.com/metalpoch/moniblood/actions/workflows/ci.yml/badge.svg)](https://github.com/metalpoch/moniblood/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/metalpoch/moniblood)](https://github.com/metalpoch/moniblood/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Blood](https://img.shields.io/badge/Blood-0.0.28%2B-dc1f3a)](https://blood-lang.org/)

![moniblood banner](docs/screenshots/banner.png)

A terminal resource monitor for Linux, written in [Blood](https://blood-lang.org/).

`moniblood` puts per-core CPU load, memory, GPU telemetry, network throughput, disk usage and
process management in one responsive TUI. It uses Unicode Braille and block characters, stays
readable from an 80×24 terminal up to a large pane, and ships as a single native executable with
no VM or interpreter.

## Video short

![Watch the 25-second Moniblood short in English](docs/shorts/moniblood-short-en.gif)

*25-second vertical short (English) · rendered with [Bloodshot](https://github.com/anomalyco/bloodshot).*

![moniblood Dashboard](docs/screenshots/dashboard.png)

*Dashboard: card-based overview with CPU, RAM, GPU and disk summaries, per-core load, GPU
temperature and power, network and disk panels, and a live top-processes list.*

## Features

- **Dashboard**: Braille donut gauges, history graphs, temperature and power gauges, per-core
  load bars and a top-processes panel. The layout switches between compact and wide modes based
  on the terminal size.
- **Pro**: scrollable detail view with per-core usage, memory breakdown (used, cached, buffers,
  swap), VRAM, temperature and power per GPU, network interfaces with live rates, disks and I/O.
- **Processes**: filter by command, name or PID; sort by PID, RSS or name; inspect a process; and
  send `SIGTERM` or `SIGKILL` only after confirming and revalidating the target.
- **Help panel**: quick reference for global and Processes shortcuts, toggled from normal/list
  views with `?`.
- **Bilingual interface**: English by default, with Spanish selectable at startup via
  `--lang es` / `--language es` (or `MONIBLOOD_LANG=es`) and at runtime from the language menu
  (`l`). The text snapshot follows the selected language too.
- **Snapshot mode**: text output for scripts, pipes and CI. It is selected automatically when
  stdin or stdout is not a TTY, and supports `--once` and `--no-color`.
- **Pure core**: parsers, calculations, state transitions and rendering helpers are tested with
  sample data, so the test suite does not depend on the host hardware.

## Requirements

- [Blood](https://blood-lang.org/) `0.0.28` or newer.
- Linux with `/proc` and `/sys`. `df` (coreutils) is required for disk usage metrics.
- Clang 16+ for native builds (`BLOOD_CC`); pure tests in the Blood VM need no Clang.
- Native Blood builds on Linux target x86-64-v3. On Debian/Ubuntu without root,
  `./scripts/setup-clang-local.sh` installs Clang 19 + lld under `~/.local/opt/clang19`, creates
  wrappers in `~/.local/bin`, and also supports arm64 (subject to Blood toolchain availability).
- Optional: `nvidia-smi` for NVIDIA GPU telemetry (falls back to `sysfs` when unavailable).

## Installation

Install Blood with the official installer:

```sh
curl -fsSL https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh | sh
export PATH="$HOME/.blood/bin:$PATH"
blood --version
```

Clone the repository:

```sh
git clone https://github.com/metalpoch/moniblood.git
cd moniblood
```

### Build a native binary

If Clang 16+ is already available:

```sh
mkdir -p ~/.local/bin
blood build -o ~/.local/bin/moniblood
export PATH="$HOME/.local/bin:$PATH"
```

On Debian/Ubuntu without root:

```sh
./scripts/setup-clang-local.sh
export PATH="$HOME/.local/bin:$PATH"
clang --version
mkdir -p ~/.local/bin
blood build -o ~/.local/bin/moniblood
```

On other distributions, install `clang` and `lld` with your package manager, or point
`BLOOD_CC` at a suitable Clang binary.

## Usage

```sh
moniblood                     # interactive TUI in English, starting on the Dashboard
moniblood --view pro          # dashboard | pro | procs
moniblood --view procs
moniblood --lang es           # Spanish interface (--language es and --lang=es also work)
moniblood --snapshot          # text snapshot for pipes and CI
moniblood --snapshot --no-color
moniblood --snapshot --lang es
```

From the checkout, without installing a binary (requires Clang 16+ for the native build):

```sh
blood run
blood run -- --view dashboard
blood run -- --view=pro
blood run -- --lang es
blood run -- --snapshot
blood run -- --snapshot --no-color
blood run -- --once           # alias of --snapshot
```

When stdin or stdout is not a TTY, `moniblood` enters snapshot mode automatically. `--snapshot`
and `--once` force that mode explicitly. Snapshot output uses ANSI color only when stdout is a
TTY; `--no-color` disables color for snapshot output only (the interactive TUI follows the
terminal's color capabilities).

The interface language defaults to English. `--lang en|es`, `--language en|es`, `--lang=es`
(and `--language=es`) choose Spanish; when no flag is passed, `MONIBLOOD_LANG` is honored. An
explicit flag takes precedence over the environment variable. In the TUI, press `l` to open the
language menu (`English` / `Español`), move with `↑`/`↓` or `j`/`k`, press `Enter` to apply and
`Esc` to close. The change applies immediately to the whole interface.

Snapshot mode takes two samples about 250 ms apart to calculate CPU and per-core percentages,
then prints CPU/load/uptime, memory, GPU, network counters, disk/I/O and the top-5 processes by
RSS.

## Screenshots

### Pro

![moniblood Pro view](docs/screenshots/pro.png)

*Top of the scrollable Pro view: per-core CPU, memory, GPU and network metrics; the disk section
is below the fold.*

### Processes

![moniblood Processes view](docs/screenshots/procs.png)

*Interactive process list with filtering, sorting, inspection and confirmed `SIGTERM` /
`SIGKILL` actions.*

### Help

![moniblood help panel](docs/screenshots/help.png)

*Quick shortcut reference, opened with `?` from Dashboard, Pro or the Processes list.*

### Compact layout

![moniblood compact Dashboard at 80×24](docs/screenshots/compact.png)

*At 80×24 the Dashboard reflows into a compact card layout without clipping; detailed
per-core/GPU panels and `TOP PROCESOS` appear when height allows.*

## Views and shortcuts

### Global

| Key | Action |
|-----|--------|
| `1` / `2` / `3` | Switch to Dashboard / Pro / Processes |
| `Tab` / `Shift+Tab` | Cycle views forward / backward |
| `?` | Open or close the help panel from Dashboard, Pro or the Processes list |
| `l` | Open the language menu (`English` / `Español`); `↑`/`↓` or `j`/`k` move, `Enter` applies, `Esc` closes |
| `q` | Quit the program |
| `Ctrl+C` | Quit immediately, including while help is open, while filtering or while confirming |

While the help panel is open, `Esc` or `?` closes it, `q` and `Ctrl+C` still quit, and other
shortcuts are ignored. In the Processes filter, `?` and `l` are typed literally; confirmation
dialogs ignore them. In Processes list mode `l` opens the language menu like the other global
shortcuts.

### Processes view

| Key | Action |
|-----|--------|
| `↑` / `↓` or `k` / `j` | Move the selection |
| `PgUp` / `PgDn` / `Home` / `End` | Move by page or jump to the ends |
| `s` | Cycle the sort column: PID → RSS → name |
| `r` | Reverse the sort order |
| `/` | Edit the filter (command, name or PID); `Enter` applies, `Esc` exits, `Backspace` deletes; `?` is typed literally |
| `x` | Ask for confirmation before sending `SIGTERM` |
| `X` | Ask for confirmation before sending `SIGKILL` |
| `y` / `Y` | Confirm the signal |
| `n` / `N` / `Esc` | Cancel |
| `q` | Quit the program in list mode; type `q` in the filter; ignored while confirming |

For safety, `moniblood` never signals PID `0`, PID `1`, its own process, zombies or already
terminated processes. The target is revalidated before a confirmed signal is sent.

## Documentation

- [Usage guide](docs/USAGE.md) — views, metrics, colors and troubleshooting.
- [Architecture](docs/ARCHITECTURE.md) — data flow, modules and design principles.
- [Visual system](docs/DESIGN.md) — layout, components and rendering rules.
- [Project plan and milestones](docs/PLAN.md).
- [Dashboard QA](docs/QA-DASHBOARD.md) — visual checks and responsive layouts.
- [Contributing](CONTRIBUTING.md) — branches, commits, tests and pull requests.
- [Releases](https://github.com/metalpoch/moniblood/releases).

*Note: the TUI and text snapshot default to English; Spanish is available at runtime through the
language menu or `--lang es`. Most detailed documentation under `docs/` and `CONTRIBUTING.md` is
kept in Spanish.*

## Development

```sh
blood check                    # types, effects and visibility
blood test --engine vm         # pure tests in the Blood VM, no Clang required
blood test                     # native tests, requires Clang 16+
```

Before opening a pull request, make sure `blood check` and `blood test --engine vm` pass. Pull
requests target `dev` and follow Conventional Commits; see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
