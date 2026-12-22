#!/usr/bin/env bash
# Gera os objetos próprios do Projeto ET (trono, coroa, capa, panfleto, página, lousa, pegadas) em Gen9
# e o ytyp com os arquétipos, e copia para spc_zancudo/stream.
# Requisitos: Python 3 (numpy, pillow, matplotlib), fonte DejaVu ou Liberation, .NET 8 SDK e um clone do CodeWalker
#   (padrão: ../../../../dexyfex/codewalker; ou CODEWALKER_CORE=/caminho/CodeWalker.Core.csproj).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
TOOLS="$(dirname "$HERE")"
DEST="$TOOLS/../game/resources/[spc-core]/spc_zancudo/stream"
PROPS=()
[ -n "${CODEWALKER_CORE:-}" ] && PROPS+=("-p:CodeWalkerCore=$CODEWALKER_CORE")

python3 "$HERE/generate.py" "$@"
dotnet build -c Release "$TOOLS/cwconvert/cwconvert.csproj" "${PROPS[@]}" >/dev/null
CW="$TOOLS/cwconvert/bin/Release/net8.0/cwconvert"
mkdir -p "$DEST" "$HERE/build/gen8"
for NAME in spc_z_throne spc_z_crown spc_z_cape spc_z_flyer spc_z_page spc_z_chalkboard spc_z_footprints; do
  "$CW" --gen9 ytd "$HERE/build/$NAME.ytd.xml" "$HERE/build" "$HERE/build/$NAME.ytd"
  "$CW" --gen9 ydr "$HERE/build/$NAME.ydr.xml" "$HERE/build" "$HERE/build/$NAME.ydr"
  "$CW" ytd "$HERE/build/$NAME.ytd.xml" "$HERE/build" "$HERE/build/gen8/$NAME.ytd" >/dev/null
  "$CW" ydr "$HERE/build/$NAME.ydr.xml" "$HERE/build" "$HERE/build/gen8/$NAME.ydr" >/dev/null
  cp "$HERE/build/$NAME.ydr" "$HERE/build/$NAME.ytd" "$DEST/"
done
"$CW" ytyp "$HERE/build/spc_zancudo_props.ytyp.xml" "$HERE/build/spc_zancudo_props.ytyp"
cp "$HERE/build/spc_zancudo_props.ytyp" "$DEST/"
echo "Objetos do Projeto ET (Gen9) gerados em $DEST"
