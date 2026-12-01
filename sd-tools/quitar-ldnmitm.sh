#!/bin/bash
# Desinstala ldn_mitm de la SD (por si Atmosphere 1.11.2 diera fatal error al arrancar).
# Requiere la SD conectada por Hekate -> Tools -> USB Tools -> SD Card.
set -euo pipefail
DEV=$(blkid -L "SWITCH SD" 2>/dev/null || sudo -n blkid -L "SWITCH SD" 2>/dev/null || true)
[ -z "${DEV:-}" ] && { echo "No encuentro la SD (Hekate -> USB Tools -> SD Card)"; exit 1; }
M="$(cd "$(dirname "$0")" && pwd)/mnt"; mkdir -p "$M"
mountpoint -q "$M" || sudo -n mount -o "rw,uid=$(id -u),gid=$(id -g),umask=022" "$DEV" "$M"
rm -rf "$M/atmosphere/contents/4200000000000010" \
       "$M/switch/.overlays/ldnmitm_config.ovl" \
       "$M/switch/ldnmitm_config"
sync; sudo -n umount "$M"
echo "ldn_mitm eliminado. Expulsa la SD desde Hekate y arranca normal."
