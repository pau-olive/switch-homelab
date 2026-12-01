#!/usr/bin/env bash
# Crea (o añade a) .htpasswd un usuario para el login HTTP Basic de nginx, sin instalar apache2-utils.
# uso: ./crear-usuario.sh <usuario>     (pide la contraseña)
set -euo pipefail
cd "$(dirname "$0")"
U="${1:?uso: $0 <usuario>}"
read -rsp "Contraseña para $U: " P; echo
HASH=$(printf '%s' "$P" | openssl passwd -apr1 -stdin)
touch .htpasswd; grep -v "^$U:" .htpasswd > .htpasswd.tmp || true
echo "$U:$HASH" >> .htpasswd.tmp && mv .htpasswd.tmp .htpasswd && chmod 644 .htpasswd
echo "Usuario $U guardado en .htpasswd"
