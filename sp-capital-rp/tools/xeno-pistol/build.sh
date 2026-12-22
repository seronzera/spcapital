#!/usr/bin/env bash
# Gera a Pistola Xeno (modelo + texturas) e copia para o recurso spc_xeno.
# Requisitos: Python 3 (numpy, pillow, matplotlib), .NET 8 SDK e um clone do CodeWalker
#   (padrão: ../../../../dexyfex/codewalker; ou CODEWALKER_CORE=/caminho/CodeWalker.Core.csproj).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLS="$(dirname "$HERE")"
DEST="$TOOLS/../game/resources/[spc-core]/spc_xeno/stream"
PROPS=()
[ -n "${CODEWALKER_CORE:-}" ] && PROPS+=("-p:CodeWalkerCore=$CODEWALKER_CORE")

python3 "$HERE/generate.py"
dotnet build -c Release "$TOOLS/cwconvert/cwconvert.csproj" "${PROPS[@]}" >/dev/null
CW="$TOOLS/cwconvert/bin/Release/net8.0/cwconvert"
"$CW" ytd "$HERE/build/w_pi_xeno.ytd.xml" "$HERE/build" "$HERE/build/w_pi_xeno.ytd"
"$CW" ydr "$HERE/build/w_pi_xeno.ydr.xml" "$HERE/build" "$HERE/build/w_pi_xeno.ydr"
mkdir -p "$DEST"
cp "$HERE/build/w_pi_xeno.ydr" "$HERE/build/w_pi_xeno.ytd" "$DEST/"
echo "Pistola Xeno gerada em $DEST"
