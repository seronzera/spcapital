#!/usr/bin/env bash
# Gera as Pistolas Xeno (comum e do Líder: modelo + texturas, Gen9) e copia para o recurso spc_xeno.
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
# O servidor é FiveM Enhanced: o que vai para o recurso é Gen9. A cópia Gen8 fica em build/gen8 para comparação.
mkdir -p "$DEST" "$HERE/build/gen8"
for NAME in w_pi_xeno w_pi_xeno_leader; do
  "$CW" --gen9 ytd "$HERE/build/$NAME.ytd.xml" "$HERE/build" "$HERE/build/$NAME.ytd"
  "$CW" --gen9 ydr "$HERE/build/$NAME.ydr.xml" "$HERE/build" "$HERE/build/$NAME.ydr"
  "$CW" ytd "$HERE/build/$NAME.ytd.xml" "$HERE/build" "$HERE/build/gen8/$NAME.ytd" >/dev/null
  "$CW" ydr "$HERE/build/$NAME.ydr.xml" "$HERE/build" "$HERE/build/gen8/$NAME.ydr" >/dev/null
  cp "$HERE/build/$NAME.ydr" "$HERE/build/$NAME.ytd" "$DEST/"
done
echo "Pistolas Xeno (comum e do Líder, Gen9) geradas em $DEST"
