#!/bin/sh
# Resuelve el host del relay en cada arranque (los servidores usan DNS dinamico)
SERVER="${LANPLAY_SERVER:-switch.lan-play.com:11451}"
NETIF="${LANPLAY_NETIF:-eth0}"
HOST="${SERVER%:*}"; PORT="${SERVER##*:}"
IP="$HOST"
case "$HOST" in
  *[a-zA-Z]*) IP="$(getent ahostsv4 "$HOST" | awk '{print $1; exit}')" ;;
esac
if [ -z "$IP" ]; then echo "[ERROR] no se pudo resolver $HOST"; exit 1; fi
echo "[lan-play] relay: $HOST -> $IP:$PORT | interfaz: $NETIF"
exec /usr/local/bin/lan-play --netif "$NETIF" --relay-server-addr "$IP:$PORT" "$@"
