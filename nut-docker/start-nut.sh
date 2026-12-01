#!/usr/bin/env bash
# Arranca (o recrea) el contenedor de Nut y muestra la URL que hay que poner en Tinfoil/DBI.
set -euo pipefail
cd "$(dirname "$0")"
[[ -f .env ]] || { echo "Falta .env: ejecuta ./instalar.sh primero" >&2; exit 1; }
set -a
# shellcheck disable=SC1091
source .env
set +a
[[ -d nut ]] || { echo "Falta ./nut: ejecuta ./instalar.sh primero" >&2; exit 1; }

if [[ ! -d "${ROM_DIR:-}" ]]; then
    echo "ERROR: no existe la carpeta de juegos ROM_DIR=${ROM_DIR:-} (¿está montado el disco?)" >&2
    exit 1
fi

PORT="${NUT_PORT:-9000}"
echo "==> Iniciando Nut (Docker)"
echo "    Juegos (host)   : $ROM_DIR -> /switch (solo lectura)"
echo "    Escuchando en   : 0.0.0.0:$PORT"
if [[ -n "${NUT_USER:-}" ]]; then LOGIN="activado (usuario $NUT_USER)"; else LOGIN="desactivado"; fi
echo "    Login           : $LOGIN"
echo "    URL para Tinfoil: http://${PUBLIC_HOST:-<tu-host>}:$PORT/"
echo "    (el primer arranque descarga la titledb, unos 3 GB: el servidor tarda varios minutos en responder)"
echo
docker compose up -d --build
echo
docker compose ps
echo
echo "Logs en vivo: docker compose logs -f"
