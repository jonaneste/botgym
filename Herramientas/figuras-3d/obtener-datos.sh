#!/bin/sh
# Descarga la malla humana de MakeHuman, que es CC0, y la deja donde la
# buscan los scripts. Son 45 MB y solo hace falta una vez por máquina.
set -e
DESTINO="${DATOS_MAKEHUMAN:-$HOME/.cache/forja-makehuman}"
mkdir -p "$DESTINO"
cd "$DESTINO"

if [ ! -f base.obj ]; then
    echo "Descargando la malla base…"
    curl -fsSL -o base.obj \
        https://raw.githubusercontent.com/makehumancommunity/makehuman/master/makehuman/data/3dobjs/base.obj
fi

if [ ! -d makehuman-master/makehuman/data/rigs ]; then
    echo "Descargando morphs y esqueleto…"
    curl -fsSL -o makehuman.tar.gz \
        https://codeload.github.com/makehumancommunity/makehuman/tar.gz/refs/heads/master
    tar xzf makehuman.tar.gz \
        'makehuman-master/makehuman/data/targets/macrodetails*' \
        'makehuman-master/makehuman/data/targets/torso/*' \
        'makehuman-master/makehuman/data/targets/stomach/*' \
        'makehuman-master/makehuman/data/targets/armslegs/*muscle*' \
        'makehuman-master/makehuman/data/rigs/*'
    rm -f makehuman.tar.gz
fi

echo "Listo en $DESTINO"
