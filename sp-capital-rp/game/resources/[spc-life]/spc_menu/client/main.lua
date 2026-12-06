-- F1: menu de interação (chama os mesmos comandos das teclas). F10: lista de teclas.
local function cmd(c) return function() ExecuteCommand(c) end end

local DOORS = { { 'Porta do motorista', 0 }, { 'Porta do passageiro', 1 }, { 'Porta traseira esq.', 2 },
    { 'Porta traseira dir.', 3 }, { 'Capô', 4 }, { 'Porta-malas', 5 } }

local function myVehicle()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then return veh end
    return lib.getClosestVehicle(GetEntityCoords(ped), 3.0, false)
end

local function toggleDoor(i)
    local veh = myVehicle()
    if not veh or veh == 0 then return lib.notify({ description = 'Nenhum veículo perto.', type = 'error' }) end
    if GetVehicleDoorLockStatus(veh) == 2 then return lib.notify({ description = 'Veículo trancado.', type = 'error' }) end
    if GetVehicleDoorAngleRatio(veh, i) > 0.1 then SetVehicleDoorShut(veh, i, false) else SetVehicleDoorOpen(veh, i, false, false) end
end

local windowsDown = false
local function toggleWindows()
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if veh == 0 then return end
    windowsDown = not windowsDown
    for i = 0, 3 do if windowsDown then RollDownWindow(veh, i) else RollUpWindow(veh, i) end end
end

local function vehicleMenu()
    local opts = {
        { title = 'Ligar/desligar motor', description = 'Tecla Z', onSelect = cmd('motor') },
        { title = 'Trancar/destrancar', description = 'Tecla L', onSelect = cmd('trancar') },
        { title = 'Cinto de segurança', description = 'Tecla G', onSelect = cmd('cinto') },
        { title = 'Abrir/fechar vidros', onSelect = toggleWindows },
    }
    for _, d in ipairs(DOORS) do
        opts[#opts + 1] = { title = d[1], description = 'Abrir/fechar', onSelect = function() toggleDoor(d[2]) end }
    end
    lib.registerContext({ id = 'spc_menu_veh', title = 'Veículo', menu = 'spc_menu', options = opts })
    lib.showContext('spc_menu_veh')
end

local function openMenu()
    if IsEntityDead(PlayerPedId()) then return end
    lib.registerContext({
        id = 'spc_menu', title = 'Menu de interação',
        options = {
            { title = 'Celular', description = 'Tecla K', icon = 'mobile-screen', onSelect = cmd('celular') },
            { title = 'Mostrar documentos', description = 'Tecla F9', icon = 'id-card', onSelect = cmd('documentos') },
            { title = 'Emotes', description = 'Tecla F3', icon = 'person-walking', onSelect = cmd('menuemotes') },
            { title = 'Veículo', icon = 'car', arrow = true, onSelect = vehicleMenu },
            { title = 'Imóvel (baú, chaves, sair)', description = '/casa — quando estiver dentro', icon = 'house', onSelect = cmd('casa') },
            { title = 'Mãos pra cima', description = 'Tecla X', icon = 'hand', onSelect = cmd('maos') },
            { title = 'Agachar', description = 'Ctrl', icon = 'person', onSelect = cmd('agachar') },
            { title = 'Cair / levantar', description = 'Tecla U', icon = 'person-falling', onSelect = cmd('cair') },
            { title = 'Largar quem carrego / me soltar', description = '/largar', icon = 'hand', onSelect = cmd('largar') },
            { title = 'Teclas e comandos', description = 'Tecla F10', icon = 'keyboard', onSelect = cmd('ajuda') },
        },
    })
    lib.showContext('spc_menu')
end

RegisterCommand('menuinteracao', openMenu, false)
RegisterKeyMapping('menuinteracao', 'Menu de interação', 'keyboard', 'F1')

local HELP = [[
| Tecla | Ação |
|---|---|
| **TAB** | Inventário · **1–5** atalhos |
| **F1** | Menu de interação |
| **F3** | Emotes (`/e nome`, **Y** cancela) |
| **F9** | Mostrar documentos |
| **K** | Celular (ligações, Zap, banco/PIX, 190/192, Desapega, GPS) |
| **F7** | Chamar a staff (`/report texto`) · **F5** painel (só staff) |
| **F10** | Esta ajuda |
| **Alt** | Olhar/interagir com objetos e pessoas |
| **X** | Mãos pra cima |
| **B** | Apontar (a pé) · limitador (no carro) |
| **Ctrl** | Agachar · **U** cair/levantar |
| **Z** | Motor · **L** trancar · **G** cinto |
| **← → ↓** | Piscas e alerta |
| **N / Caps Lock** | Falar / rádio |

**Comandos:** `/me` ação · `/do` descrição · `/e nome` · `/emotes`

Você pode trocar qualquer tecla em **Esc → Configurações → Teclas → FiveM**.
]]

RegisterCommand('ajuda', function()
    lib.alertDialog({ header = 'Teclas da SP Capital', content = HELP, centered = true, size = 'lg' })
end, false)
RegisterKeyMapping('ajuda', 'Ajuda: teclas e comandos', 'keyboard', 'F10')
