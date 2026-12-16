--[[
    Interaction prompt under the reticle: character names and set names
    on crafting stations ("Station (Set)").
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

-- "Station (Set — English set)" with a non-breaking space (U+00A0) before the
-- dash, so a wrapped prompt never starts a line with the dash.
local STATION_SET_FORMAT = "%s (%s\194\160— %s)"

local Interaction = RuESO:NewModule("interaction", {
    options = { OPTION.NPC, OPTION.CRAFT },
    requiresDatabase = false,
})

-- Actions where the reticle target is a character.
local NPC_ACTION_STRING_IDS = { SI_GAMECAMERAACTIONTYPE1, SI_GAMECAMERAACTIONTYPE2, SI_GAMECAMERAACTIONTYPE7, SI_GAMECAMERAACTIONTYPE21 }
-- The "Use" action: crafting stations.
local CRAFT_ACTION_STRING_ID = SI_GAMECAMERAACTIONTYPE5

local npcActions
local craftAction

local function BuildActionLookup()
    npcActions = {}
    for _, stringId in ipairs(NPC_ACTION_STRING_IDS) do
        npcActions[GetString(stringId)] = true
    end
    craftAction = GetString(CRAFT_ACTION_STRING_ID)
end

local function TranslateNpc(name, mode)
    local english = RuESO.modules.npc.Lookup(name)
    if not english then
        return name
    end
    return Util.Compose(mode, Util.Display(name, SI_UNIT_NAME), english, Util.STYLE.NEWLINE)
end

-- "Station (Set)" -> station and set with the English name.
local function TranslateCraftStation(name, mode)
    if not RuESO.Database:IsReady() then
        return name
    end
    local station, setName = name:match("^(.-) %((.+)%)$")
    if not station then
        return name
    end
    local key = Util.Key(setName)
    local english = key and RuESO.Database:GetData().SetsNames[key]
    if not english then
        return name
    end
    if mode == MODE.RUEN then
        return string.format(STATION_SET_FORMAT, station, setName, english)
    elseif mode == MODE.ENRU then
        return string.format(STATION_SET_FORMAT, station, english, setName)
    end
    return string.format("%s (%s)", station, english)
end

-- This function is polled every frame, so the result is cached.
local cacheSource, cacheMode, cacheResult

local function Translate(action, name)
    local mode, translator
    if npcActions[action] then
        mode, translator = RuESO:GetOption(OPTION.NPC), TranslateNpc
    elseif action == craftAction then
        mode, translator = RuESO:GetOption(OPTION.CRAFT), TranslateCraftStation
    else
        return name
    end

    if mode == MODE.RU then
        return name
    end
    if name == cacheSource and mode == cacheMode then
        return cacheResult
    end
    cacheSource, cacheMode, cacheResult = name, mode, translator(name, mode)
    return cacheResult
end

function Interaction:Install()
    BuildActionLookup()

    Hooks.WrapGlobal("GetGameCameraInteractableActionInfo", function(original, ...)
        local action, name, interactBlocked, isOwned, additionalInfo, contextualInfo, contextualLink, isCriminalInteract = original(...)
        if action and name and name ~= "" then
            name = Translate(action, name)
        end
        return action, name, interactBlocked, isOwned, additionalInfo, contextualInfo, contextualLink, isCriminalInteract
    end)
end

function Interaction:Refresh()
    cacheSource, cacheMode, cacheResult = nil, nil, nil
end
