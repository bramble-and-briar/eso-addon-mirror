-- =====================================================================
-- MODO MANDO. El juego abre sus pantallas de mando (inventario,
-- banco, almacén de casa y banco del gremio); en cuanto empiezan a abrirse
-- se cambian por las de NEW WORLD x ESO UI P/C, que muestran los mismos paneles
-- que la versión de PC. Al cerrar (B) se vuelve a donde estabas.
-- El inventario se abre encima del inventario de mando del juego (que queda
-- oculto debajo); B cierra los dos.
-- El banco usa escenas de interacción del juego (ZO_InteractScene) con la
-- misma interacción, así el banco no se cierra al cambiar de pantalla.
-- =====================================================================
local NWUI = NWInterfazPCConsole
local SC = {}
NWUI.Scenes = SC

SC.active = nil
SC.showing = nil

-- escena propia ← escena de mando del juego
local DEFS = {
    { mode = "inventory", name = "nwuic_inventory", native = "gamepad_inventory_root", top = "ZO_GamepadInventoryTopLevel" },
    { mode = "bank",      name = "nwuic_bank",      native = "gamepad_banking",        top = "ZO_GamepadBankingTopLevel", interaction = "BANKING_INTERACTION" },
    { mode = "guildbank", name = "nwuic_guildbank", native = "gamepad_guild_bank",     top = "ZO_GuildBankTopLevel_Gamepad", interaction = "GUILD_BANKING_INTERACTION" },
}

local function BankMode()
    if GetBankingBag() ~= BAG_BANK then return "housebank" end
    return "bank"
end

local function ModeOf(def)
    if def.mode == "bank" then return BankMode() end
    return def.mode
end

function SC.CurrentMode()
    if SC.showing then return SC.showing end
    if SC.active then return SC.active end
    -- con teclado manda la escena de teclado (ScenesKB.lua)
    local KB = NWUI.ScenesKB
    if KB and (KB.showing or KB.active or not IsInGamepadPreferredMode()) then return KB.CurrentMode() end
    local it = GetInteractionType()
    if it == INTERACTION_GUILDBANK then return "guildbank" end
    if it == INTERACTION_BANK then return BankMode() end
    return "inventory"
end

-- B: cerrar. Si el inventario está encima del del juego, se cierran los dos.
function SC.Close()
    local cur = SCENE_MANAGER:GetCurrentScene()
    if cur and cur:GetName() == "nwuic_inventory" and SCENE_MANAGER:IsSceneOnStack("gamepad_inventory_root") then
        SCENE_MANAGER:PopScenes(2)
    else
        SCENE_MANAGER:HideCurrentScene()
    end
end

function SC.Enabled()
    return NWUI.sv.inv.enabled and IsInGamepadPreferredMode()
end

-- Pantallas del juego: invisibles mientras se cambian por las nuestras
local function SetNativeAlpha(def, a)
    local c = _G[def.top]
    if c then c:SetAlpha(a) end
end

local function AddFragments(scene, def)
    local INV, EQ = NWUI.Inventory, NWUI.Equipment
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    if def.mode == "inventory" then
        -- personaje en el centro (como el inventario del juego) y su vista previa
        scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD)
        scene:AddFragment(FRAME_EMOTE_FRAGMENT_INVENTORY)
        scene:AddFragment(ITEM_PREVIEW_GAMEPAD:GetFragment())
    end
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    scene:AddFragment(INV.backpack.fragment)
    if def.mode == "bank" then scene:AddFragment(INV.bank.fragment) end
    if def.mode == "guildbank" then scene:AddFragment(INV.guild.fragment) end
    if EQ and EQ.fragment and (def.mode == "inventory" or NWUI.sv.inv.equipmentInBank) then
        scene:AddFragment(EQ.fragment)
    end
end

local function OnStateChange(def, newState)
    local INV, PAD = NWUI.Inventory, NWUI.Pad
    if newState == SCENE_SHOWING then
        local mode = ModeOf(def)
        SC.active, SC.showing = mode, mode
        if INV.PlaceTabs then INV.PlaceTabs(mode) end
        for _, p in ipairs(INV.panels or {}) do
            if p.mode ~= mode and p.ApplyLayout then
                p.mode = mode
                p:ApplyLayout(mode)
            end
        end
        if mode == "guildbank" and INV.guild and not GetSelectedGuildBankId() and GetNumGuilds() > 0 then
            INV.guild:CycleGuild(0)
        end
    elseif newState == SCENE_SHOWN then
        SC.showing = nil
        PAD.Activate(SC.active)
    elseif newState == SCENE_HIDING then
        PAD.Deactivate()
    elseif newState == SCENE_HIDDEN then
        PAD.Deactivate()
        SC.showing = nil
        SC.active = nil
    end
end

function SC.Init()
    local INV = NWUI.Inventory
    if not (INV and INV.backpack) then return end
    SC.scenes = {}
    for _, def in ipairs(DEFS) do
        local interaction = def.interaction and _G[def.interaction]
        local scene
        if interaction then
            scene = ZO_InteractScene:New(def.name, SCENE_MANAGER, interaction)
        else
            scene = ZO_Scene:New(def.name, SCENE_MANAGER)
        end
        AddFragments(scene, def)
        scene:RegisterCallback("StateChange", function(_, newState) OnStateChange(def, newState) end)
        SC.scenes[def.mode] = scene

        -- Pantalla del juego → la nuestra
        local native = SCENE_MANAGER:GetScene(def.native)
        if native then
            native:RegisterCallback("StateChange", function(_, newState)
                -- el arcón de mobiliario se queda con la pantalla de mando del juego
                -- (con su "Guardar todo el mobiliario"); con teclado ya se usa la
                -- ventana del juego
                if newState == SCENE_SHOWING and SC.Enabled()
                    and not (def.mode == "bank" and IsFurnitureVault(GetBankingBag())) then
                    SetNativeAlpha(def, 0)
                    zo_callLater(function()
                        if SCENE_MANAGER:IsShowing(def.native) or SCENE_MANAGER:GetCurrentScene() == native then
                            if def.mode == "inventory" then
                                -- El inventario va ENCIMA del del juego (no lo sustituye):
                                -- el juego solo abre el botín de un contenedor si su
                                -- inventario de mando está en la pila de escenas
                                -- (esoui/ingame/zo_loot/gamepad/lootcommon_gamepad.lua);
                                -- si no, cancela la apertura ("El objeto aún no está listo").
                                SCENE_MANAGER:Push(def.name)
                            else
                                SCENE_MANAGER:SwapCurrentScene(def.name)
                            end
                        end
                    end, 1)
                elseif newState == SCENE_HIDDEN then
                    SetNativeAlpha(def, 1)
                end
            end)
        end
    end
end

function SC.Diagnose()
    local out = {}
    for _, def in ipairs(DEFS) do
        out[#out + 1] = def.native .. " → " .. def.name .. ": "
            .. ((SCENE_MANAGER:GetScene(def.native) and NWUI.T("yes")) or NWUI.T("no"))
    end
    out[#out + 1] = "IsConsoleUI: " .. tostring(IsConsoleUI()) .. " · gamepad: " .. tostring(IsInGamepadPreferredMode())
    if NWUI.ScenesKB and not IsConsoleUI() then
        for _, line in ipairs(NWUI.ScenesKB.Diagnose()) do out[#out + 1] = line end
    end
    return out
end
