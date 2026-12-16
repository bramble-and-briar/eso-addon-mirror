--[[
    Non-player character names: target frame, dialogue window, map tooltips.
    Uses the static names table and does not depend on the names database.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

local Npc = RuESO:NewModule("npc", {
    options = { OPTION.NPC },
    requiresDatabase = false,
})

local function Mode()
    return RuESO:GetOption(OPTION.NPC)
end

-- English character name or nil.
function Npc.Lookup(name)
    local key = Util.Key(name)
    if not key then
        return nil
    end
    -- The table is built on the first lookup.
    return RuESO.Static.GetNpcNames()[key]
end

local translations = Util.NewMemo(2000)
local NO_STYLE = ""

-- Final name according to the current mode (memoized per mode and style).
function Npc.Translate(name, style)
    local mode = Mode()
    if mode == MODE.RU or name == nil or name == "" then
        return name
    end
    local styleKey = style or NO_STYLE
    local cached = translations:Get(mode, styleKey, name)
    if cached then
        return cached
    end
    local english = Npc.Lookup(name)
    local result = english and Util.Compose(mode, Util.Display(name, SI_UNIT_NAME), english, style) or name
    return translations:Set(mode, styleKey, name, result)
end


local function ShouldTranslateUnit(unitTag)
    if type(unitTag) ~= "string" or unitTag == "player" then
        return false
    end
    if IsUnitPlayer(unitTag) then
        return false
    end
    -- LibCombat matches boss names against its own tables.
    if LibCombat and unitTag:find("^boss%d+$") then
        return false
    end
    return true
end

function Npc:Install()
    -- Compatibility scopes (AwesomeGuildStore data collection) are shared with
    -- Locations: inside them, names stay original.
    local locations = RuESO.modules.locations
    locations.ConfigureSharedScopes()
    local IsBypassed = locations.IsBypassed
    -- AwesomeGuildStore also reads trader names with GetUnitName from its own
    -- event handlers, outside any scope; trader names stay original for it.
    local keepKioskNames = AwesomeGuildStore ~= nil

    Hooks.WrapGlobal("GetUnitName", function(original, unitTag, ...)
        local name = original(unitTag, ...)
        if Mode() == MODE.RU or name == nil or name == "" or IsBypassed() or not ShouldTranslateUnit(unitTag) then
            return name
        end
        if keepKioskNames and IsUnitGuildKiosk(unitTag) then
            return name
        end
        return Npc.Translate(name)
    end)

    -- Characters in map location tooltips (merchants, trainers, etc.).
    Hooks.WrapGlobal("GetMapLocationTooltipLineInfo", function(original, ...)
        local icon, name, groupingId, categoryName = original(...)
        if Mode() ~= MODE.RU and name and name ~= "" and not IsBypassed() then
            name = Npc.Translate(name, Util.STYLE.DIM)
        end
        return icon, name, groupingId, categoryName
    end)
end
