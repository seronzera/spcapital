# Ajustes no illenium-appearance 5.7.0 (recurso de terceiros, fica em `server/data/resources/[deps]/`)

Usamos **só o editor de aparência**. Para instalar numa máquina nova:
1. Copiar `client/main.lua` daqui para `illenium-appearance/client/framework/spc/main.lua` e
   `server/main.lua` para `illenium-appearance/server/framework/spc/main.lua`.
2. No `fxmanifest.lua` dele, adicionar `"client/framework/spc/main.lua",` logo depois de `"client/framework/ox/main.lua",`
   e `"server/framework/spc/main.lua",` logo depois de `"server/framework/ox/main.lua",`.
3. No fim de `shared/config.lua`, adicionar:
   ```lua
   Config.Stores = {}
   Config.ClothingRooms = {}
   Config.PlayerOutfitRooms = {}
   Config.EnablePedMenu = false
   Config.UseTarget = false
   Config.UseRadialMenu = false
   Config.EnableJobOutfitsCommand = false
   ```
4. No `server.cfg`: `setr illenium-appearance:locale "pt-BR"`, `ensure illenium-appearance` e depois `ensure spc_appearance`.
