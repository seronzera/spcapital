#!/usr/bin/env bash
# Correção do ox_lib 3.43 para o FiveM for GTAV Enhanced: o cliente do Enhanced não tem o native
# GetEntitiesInRadius, e o ox_lib o chama sem checar → todo recurso que usa ox_lib quebra no cliente
# (inventário, HUD, banco, multichar...). O patch usa o substituto em Lua que o próprio ox_lib já traz.
# Uso: infra/scripts/patch-ox-lib.sh /caminho/do/server/resources/[deps]/ox_lib   (idempotente)
set -euo pipefail
TARGET="${1:?informe o caminho do ox_lib}"
F="$TARGET/init.lua"
[ -f "$F" ] || { echo "ox_lib não encontrado em $TARGET"; exit 1; }
if grep -q "not GetEntitiesInRadius or" "$F"; then echo "ox_lib já corrigido"; exit 0; fi
sed -i "s/and GetEntitiesInRadius(0.0, 0.0, 0.0, 0.0, 1, false, {}) == nil then/and (not GetEntitiesInRadius or GetEntitiesInRadius(0.0, 0.0, 0.0, 0.0, 1, false, {}) == nil) then/" "$F"
grep -q "not GetEntitiesInRadius or" "$F" && echo "ox_lib corrigido" || { echo "padrão não encontrado — versão diferente do ox_lib?"; exit 1; }
