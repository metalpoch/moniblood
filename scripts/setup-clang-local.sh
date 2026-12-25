#!/usr/bin/env bash
# setup-clang-local.sh — instala Clang 19 + lld sin root en ~/.local/opt/clang19.
#
# Pensado para Debian/Ubuntu (probado en Debian 13 trixie amd64):
#   1. Descarga con `apt-get download` los paquetes de Clang/LLVM 19 sin privilegios.
#   2. Los extrae con `dpkg-deb -x` en $HOME/.local/opt/clang19.
#   3. Crea wrappers en $HOME/.local/bin para clang, clang-19, clang++, lld, ld.lld,
#      lld-link y wasm-ld, con LD_LIBRARY_PATH apuntando a las librerías extraídas y
#      -resource-dir para los headers de Clang.
#
# No usa sudo ni modifica el sistema. Es idempotente: si el toolchain ya está extraído
# omite la descarga, y solo reescribe un wrapper si su contenido ha cambiado.
#
# Uso:
#   ./scripts/setup-clang-local.sh
#   export PATH="$HOME/.local/bin:$PATH"
#   clang --version
#
# Si la distro no es Debian/Ubuntu o `apt-get download` falla, el script termina con
# un mensaje indicando alternativas (instalar clang/lld con el gestor de paquetes del
# sistema o definir BLOOD_CC=/ruta/al/clang).
set -eu

log() {
  printf '[setup-clang-local] %s\n' "$*"
}

fail() {
  printf '[setup-clang-local] ERROR: %s\n' "$*" >&2
  exit 1
}

: "${HOME:?HOME debe estar definido}"

PREFIX="${HOME}/.local/opt/clang19"
BIN_DIR="${HOME}/.local/bin"
LLVM_TOOLS="${PREFIX}/usr/lib/llvm-19/bin"
RESOURCE_DIR="${PREFIX}/usr/lib/llvm-19/lib/clang/19"

# --- Detección de distribución y arquitectura -------------------------------------

OS_ID=""
OS_LIKE=""
if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  OS_ID="${ID:-}"
  OS_LIKE="${ID_LIKE:-}"
fi

case " ${OS_ID} ${OS_LIKE} " in
  *" debian "* | *" ubuntu "*)
    ;;
  *)
    fail "distribución no reconocida como Debian/Ubuntu (ID='${OS_ID}', ID_LIKE='${OS_LIKE}'). Alternativas: instala clang y lld con el gestor de paquetes del sistema (por ejemplo 'sudo apt install clang lld', 'sudo dnf install clang lld' o 'sudo pacman -S clang lld') o exporta BLOOD_CC=/ruta/a/clang."
    ;;
esac

for cmd in apt-get dpkg dpkg-deb; do
  command -v "$cmd" >/dev/null 2>&1 || fail "falta el comando '$cmd'. Alternativas: instala clang y lld con el gestor de paquetes del sistema o exporta BLOOD_CC=/ruta/a/clang."
done

ARCH="$(dpkg --print-architecture)"
case "$ARCH" in
  amd64)
    MULTIARCH="x86_64-linux-gnu"
    ;;
  arm64)
    MULTIARCH="aarch64-linux-gnu"
    ;;
  *)
    fail "arquitectura '${ARCH}' no soportada por este script (solo amd64/arm64 en Debian/Ubuntu). Alternativas: instala clang y lld con el gestor de paquetes del sistema o exporta BLOOD_CC=/ruta/a/clang."
    ;;
esac

PACKAGES="clang-19 lld-19 libclang-cpp19 libclang-common-19-dev libclang1-19 llvm-19-linker-tools"

# --- Descarga y extracción (idempotente) ------------------------------------------

complete=1
for required in \
  "${LLVM_TOOLS}/clang" \
  "${LLVM_TOOLS}/lld" \
  "${RESOURCE_DIR}" \
  "${PREFIX}/usr/lib/${MULTIARCH}/libclang-cpp.so.19.1" \
  "${PREFIX}/usr/lib/${MULTIARCH}/libclang-19.so.1"
do
  if [ ! -e "$required" ]; then
    complete=0
  fi
done

if [ "$complete" -eq 1 ]; then
  log "toolchain local ya presente en ${PREFIX}; se omite la descarga"
else
  TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/setup-clang19.XXXXXX")"
  cleanup() {
    rm -rf "$TMP_DIR"
  }
  trap cleanup EXIT HUP INT TERM

  log "descargando paquetes Debian con apt-get download: ${PACKAGES}"
  if ! (cd "$TMP_DIR" && apt-get download $PACKAGES); then
    fail "no se pudieron descargar los paquetes Debian (${PACKAGES}). Alternativas: ejecuta 'sudo apt update' y vuelve a intentarlo, instala clang/lld con el gestor de paquetes del sistema, o exporta BLOOD_CC=/ruta/a/clang."
  fi

  if ! ls "${TMP_DIR}"/*.deb >/dev/null 2>&1; then
    fail "apt-get download no generó ningún .deb. Alternativas: instala clang/lld con el gestor de paquetes del sistema o exporta BLOOD_CC=/ruta/a/clang."
  fi

  log "extrayendo paquetes en ${PREFIX}"
  mkdir -p "${PREFIX}"
  for deb in "${TMP_DIR}"/*.deb; do
    dpkg-deb -x "$deb" "${PREFIX}"
  done

  rm -rf "$TMP_DIR"
  trap - EXIT HUP INT TERM
fi

[ -x "${LLVM_TOOLS}/clang" ] || fail "no se encontró ${LLVM_TOOLS}/clang tras la extracción. Alternativas: instala clang/lld con el gestor de paquetes del sistema o exporta BLOOD_CC=/ruta/a/clang."
[ -e "${RESOURCE_DIR}" ] || fail "no se encontró el directorio de recursos ${RESOURCE_DIR} tras la extracción."
[ -x "${LLVM_TOOLS}/lld" ] || fail "no se encontró ${LLVM_TOOLS}/lld tras la extracción."

# --- Wrappers en ~/.local/bin -----------------------------------------------------

mkdir -p "${BIN_DIR}"

write_wrapper() {
  local name="$1"
  local tool="$2"
  local with_resource="$3"
  local dest="${BIN_DIR}/${name}"
  local tmp
  tmp="$(mktemp "${BIN_DIR}/.${name}.tmp.XXXXXX")"

  {
    printf '%s\n' '#!/bin/sh'
    printf '%s\n' 'if [ -n "${LD_LIBRARY_PATH:-}" ]; then'
    printf '  export LD_LIBRARY_PATH="${HOME}/.local/opt/clang19/usr/lib/%s:${LD_LIBRARY_PATH}"\n' "$MULTIARCH"
    printf '%s\n' 'else'
    printf '  export LD_LIBRARY_PATH="${HOME}/.local/opt/clang19/usr/lib/%s"\n' "$MULTIARCH"
    printf '%s\n' 'fi'
    if [ "$with_resource" = "yes" ]; then
      printf 'exec "${HOME}/.local/opt/clang19/usr/lib/llvm-19/bin/%s" -resource-dir="${HOME}/.local/opt/clang19/usr/lib/llvm-19/lib/clang/19" "$@"\n' "$tool"
    else
      printf 'exec "${HOME}/.local/opt/clang19/usr/lib/llvm-19/bin/%s" "$@"\n' "$tool"
    fi
  } > "$tmp"

  chmod 755 "$tmp"
  if [ -f "$dest" ] && cmp -s "$tmp" "$dest"; then
    rm -f "$tmp"
    log "wrapper ya correcto: ${dest}"
  else
    mv -f "$tmp" "$dest"
    log "wrapper instalado: ${dest}"
  fi
}

write_wrapper clang clang yes
write_wrapper clang-19 clang yes
write_wrapper clang++ clang yes
write_wrapper lld lld no
write_wrapper ld.lld ld.lld no
write_wrapper lld-link lld-link no
write_wrapper wasm-ld wasm-ld no

# --- Comprobación final -----------------------------------------------------------

if ! PATH="${BIN_DIR}:${PATH}" clang --version; then
  fail "clang no se ejecutó correctamente desde ${BIN_DIR}/clang. Revisa las librerías en ${PREFIX}/usr/lib/${MULTIARCH} o instala clang/lld con el gestor de paquetes del sistema."
fi

case ":${PATH}:" in
  *":${BIN_DIR}:"*)
    ;;
  *)
    log "Añade ${BIN_DIR} a tu PATH: export PATH=\"${BIN_DIR}:\$PATH\""
    ;;
esac

log "listo. Para compilar moniblood en local: blood build -o ~/.local/bin/moniblood"
