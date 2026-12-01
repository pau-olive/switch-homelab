#!/usr/bin/env bash
# Descarga blawar/nut en ./nut a un commit fijo, aplica los parches de patches/ y copia nut.conf.
# Idempotente: si ./nut ya existe, solo comprueba que los parches estén aplicados.
set -euo pipefail
cd "$(dirname "$0")"
NUT_REPO="https://github.com/blawar/nut.git"
NUT_COMMIT="b4b9377b5113d00675c40c28b1c218c10ac66838"   # versión con la que se probó el parche

if [[ ! -d nut/.git ]]; then
    echo "==> Clonando blawar/nut ($NUT_COMMIT)"
    git clone --quiet "$NUT_REPO" nut
    git -C nut checkout --quiet "$NUT_COMMIT"
fi

for p in patches/*.patch; do
    if git -C nut apply --reverse --check "../$p" 2>/dev/null; then
        echo "    ya aplicado: $p"
    else
        echo "==> Aplicando $p"
        git -C nut apply "../$p"
    fi
done

cp nut.conf nut/conf/nut.conf
[[ -f .env ]] || { cp .env.example .env; echo "==> Creado .env desde .env.example: edítalo (ROM_DIR, NUT_USER, NUT_PASS)"; }
echo "==> Listo. Arranca con ./start-nut.sh"
