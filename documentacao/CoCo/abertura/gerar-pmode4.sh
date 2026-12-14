#!/bin/sh
set -eu
cd "$(dirname "$0")"
temporario=$(mktemp -d)
trap 'rm -rf "$temporario"' EXIT
"${PYTHON:-python3}" img2pmode4_blocks.py revisao-personagens/cipos-verdes/ebdt_cipos_rgb.png \
    --swap --dither 0 -o "$temporario/capa"
"${PYTHON:-python3}" gerar_alien_azul.py "$temporario/capa.raw"
