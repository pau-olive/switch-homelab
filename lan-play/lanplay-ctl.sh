#!/bin/bash
# lanplay-ctl.sh - control del cliente lan-play (juego online por LAN emulada)
#   ./lanplay-ctl.sh estado                 -> contenedor + tráfico con el relay
#   ./lanplay-ctl.sh logs                   -> logs del cliente
#   ./lanplay-ctl.sh servidor <host:puerto> -> cambia de servidor relay y reinicia
#   ./lanplay-ctl.sh servidores             -> lista de servidores públicos conocidos
#   ./lanplay-ctl.sh start|stop|restart
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"
cd "$D"
# shellcheck disable=SC1091
[ -f .env ] && { set -a; . ./.env; set +a; }
NETIF="${LANPLAY_NETIF:-eth0}"

relay_actual() { grep LANPLAY_SERVER docker-compose.yml | cut -d'"' -f2; }

case "${1:-estado}" in
  estado)
    docker ps --filter name=lanplay --format 'contenedor: {{.Names}}  {{.Status}}'
    S=$(relay_actual)
    echo "relay configurado: $S"
    IP=$(getent ahostsv4 "${S%:*}" | awk '{print $1; exit}')
    echo "ip del relay: ${IP:-NO RESUELVE}"
    if [ -n "$IP" ] && command -v tcpdump >/dev/null; then
      echo "escuchando 8 s el tráfico con el relay en $NETIF..."
      sudo -n timeout 8 tcpdump -n -i "$NETIF" -c 10 "udp and host $IP" 2>/dev/null | tail -5 || true
    fi
    ;;
  logs) docker logs --tail 50 -f lanplay ;;
  servidor)
    [ -z "${2:-}" ] && { echo "uso: $0 servidor <host:puerto>"; exit 1; }
    [[ "$2" =~ ^[A-Za-z0-9.-]+:[0-9]+$ ]] || { echo "formato: host:puerto"; exit 1; }
    sed -i "s|LANPLAY_SERVER: .*|LANPLAY_SERVER: \"$2\"|" docker-compose.yml
    docker compose up -d --force-recreate
    echo "relay cambiado a $2"
    ;;
  servidores) cat "$D/servidores.txt" ;;
  start)   docker compose up -d --build ;;
  stop)    docker compose down ;;
  restart) docker compose restart ;;
  *) echo "uso: $0 {estado|logs|servidor <host:puerto>|servidores|start|stop|restart}"; exit 1 ;;
esac
