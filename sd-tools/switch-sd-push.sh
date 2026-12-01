#!/bin/bash
# switch-sd-push.sh — instala en la SD de la Switch el sysmodule para jugar online
#
#   ./switch-sd-push.sh                       -> ldn_mitm, detectando version de Atmosphere
#   ./switch-sd-push.sh ldn_mitm --ams 1.11.1 -> forzar version de Atmosphere
#   ./switch-sd-push.sh ryu_ldn_nx            -> alternativa (red LDN de Ryujinx, sin PC)
#   ./switch-sd-push.sh --info                -> solo detectar SD y version, sin copiar
#   Añade una ruta al final para usar una SD ya montada en un lector:
#   ./switch-sd-push.sh ldn_mitm /media/$USER/SWITCH
#
# Sin ruta monta la SD por USB-MTP: en la consola abre DBI -> "Run MTP responder".
# Las builds de ldn_mitm se descargan solas de GitHub (releases de spacemeowx2/ldn_mitm) a ./cache.
# ryu_ldn_nx no tiene releases estables en un sitio fijo: descomprime la que uses en ./cache/ryu_ldn_nx/
# (que dentro queden las carpetas atmosphere/, switch/, config/).
set -euo pipefail

BASE="$(cd "$(dirname "$0")" && pwd)"
CACHE=$BASE/cache
MNT=$BASE/mnt
MODE=ldn_mitm; AMS=""; DEST=""
MOUNTED=0

log(){ printf '\033[1;36m==>\033[0m %s\n' "$*"; }
err(){ printf '\033[1;31m!!\033[0m %s\n' "$*" >&2; }
cleanup(){ if [ "$MOUNTED" = 1 ]; then fusermount -u "$MNT" 2>/dev/null || true; fi; }
trap cleanup EXIT

while [ $# -gt 0 ]; do
  case "$1" in
    --ams)  AMS="$2"; shift 2 ;;
    --info) MODE=info; shift ;;
    ldn_mitm|ryu_ldn_nx) MODE="$1"; shift ;;
    *) DEST="$1"; shift ;;
  esac
done

# Tabla oficial ldn_mitm -> Atmosphere (README de spacemeowx2/ldn_mitm)
ams_to_build(){
  case "$1" in
    1.11.1) echo 1.25.1 ;;  1.11.0) echo 1.25.0 ;;
    1.10.2) echo 1.24.0 ;;  1.10.1) echo 1.23.0 ;;
    1.9.3)  echo 1.22.0 ;;  # 1.20.0 en la tabla; la 1.22 es la nightly equivalente
    *) echo "" ;;
  esac
}

# ---- localizar la SD ----
if [ -z "$DEST" ]; then
  mkdir -p "$MNT"
  if ! lsusb | grep -qi '057e'; then
    err "No veo ninguna Switch por USB."
    err "En la consola: DBI -> 'Run MTP responder', conecta el cable y repite."
    exit 1
  fi
  log "Switch detectada, montando MTP..."
  jmtpfs "$MNT" >/dev/null 2>&1 || { err "Fallo al montar MTP"; exit 1; }
  MOUNTED=1
  DEST=$(find "$MNT" -mindepth 1 -maxdepth 2 -type d -iname '*SD*' | head -1)
  [ -z "$DEST" ] && DEST=$(find "$MNT" -mindepth 1 -maxdepth 1 -type d | head -1)
  [ -z "$DEST" ] && { err "No encuentro la SD dentro de $MNT"; exit 1; }
fi
log "Raiz de la SD: $DEST"
[ -d "$DEST/atmosphere" ] || err "AVISO: no hay carpeta 'atmosphere' ahi."

# ---- info de la consola ----
if [ -d "$DEST/emuMMC" ] || [ -f "$DEST/emummc/emummc.ini" ] || [ -f "$DEST/emuMMC/emummc.ini" ]; then
  log "emuMMC: SI (hay entorno CFW separado de la NAND interna)"
else
  log "emuMMC: no encontrado (parece que el CFW va sobre la NAND interna)"
fi
if [ -z "$AMS" ] && [ -f "$DEST/atmosphere/package3" ]; then
  AMS=$(strings "$DEST/atmosphere/package3" 2>/dev/null | grep -oE '^1\.[0-9]+\.[0-9]+$' | head -1 || true)
fi
log "Atmosphere detectada: ${AMS:-desconocida}"
[ "$MODE" = info ] && { ls "$DEST/atmosphere/contents" 2>/dev/null; exit 0; }

# ---- descargar una build de ldn_mitm si no esta en cache ----
# Deja en $CACHE/ldn_mitm_<ver>/ el contenido listo para copiar a la raiz de la SD (atmosphere/, switch/)
bajar_ldn_mitm(){
  local v=$1 d=$CACHE/ldn_mitm_$1 z
  [ -d "$d/atmosphere" ] && return 0
  mkdir -p "$d"; z=$CACHE/ldn_mitm_v$v.zip
  log "Descargando ldn_mitm v$v de GitHub..."
  curl -fsSL -o "$z" "https://github.com/spacemeowx2/ldn_mitm/releases/download/v$v/ldn_mitm_v$v.zip" \
    || { err "No se pudo descargar ldn_mitm v$v"; rm -rf "$d" "$z"; return 1; }
  unzip -q -o "$z" -d "$d"
  # algunas releases traen una carpeta intermedia (ldn_mitm_vX/atmosphere/...)
  if [ ! -d "$d/atmosphere" ]; then
    local sub; sub=$(find "$d" -mindepth 2 -maxdepth 2 -type d -name atmosphere | head -1)
    [ -n "$sub" ] && { mv "$(dirname "$sub")"/* "$d"/; rmdir "$(dirname "$sub")" 2>/dev/null || true; }
  fi
  [ -d "$d/atmosphere" ] || { err "El zip de v$v no tiene carpeta atmosphere/"; return 1; }
}

# ---- elegir la build ----
SRC=$CACHE/$MODE
if [ "$MODE" = ldn_mitm ]; then
  B=1.25.1
  if [ -n "$AMS" ]; then
    B=$(ams_to_build "$AMS")
    [ -z "$B" ] && { err "No conozco la build de ldn_mitm para Atmosphere $AMS."; \
                     err "Mira la tabla en https://github.com/spacemeowx2/ldn_mitm y usa --ams con una version conocida."; exit 1; }
    log "Usando ldn_mitm $B (para Atmosphere $AMS)"
  else
    log "Sin version de Atmosphere: usando la mas reciente (1.25.1 / AMS 1.11.1)"
  fi
  bajar_ldn_mitm "$B"
  SRC=$CACHE/ldn_mitm_$B
elif [ ! -d "$SRC/atmosphere" ]; then
  err "Falta $SRC/atmosphere: descomprime ahi la release de ryu_ldn_nx que quieras usar."; exit 1
fi

# ldn_mitm y ryu_ldn_nx comparten el title ID 4200000000000010: solo uno a la vez
TID="$DEST/atmosphere/contents/4200000000000010"
if [ -d "$TID" ]; then
  BK="$BASE/backup-$(date +%Y%m%d-%H%M%S)"
  log "Ya habia un sysmodule ldn; backup en $BK"
  mkdir -p "$BK"; cp -r "$TID" "$BK/" 2>/dev/null || true
  rm -rf "$TID"
fi

log "Copiando $(basename "$SRC") a la SD..."
cp -rv "$SRC/." "$DEST/"
sync
log "Hecho. Apaga del todo la consola, reinyecta el payload y entra al juego por 'Inalambrico local'."
