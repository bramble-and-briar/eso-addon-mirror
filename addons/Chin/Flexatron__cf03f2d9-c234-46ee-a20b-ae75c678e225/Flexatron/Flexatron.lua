Flexatron = Flexatron or {}
local FT = Flexatron
FT.name = "Flexatron"
FT.version = "0.8.6"
FT.defaults = {
    active = false,
    rotate = true,
    titles = {},
    holdTime = 8,
    autoMode = true,
    celebrate = true,
    emoteOn = false,
    emoteId = 0,
    emoteEvery = 60,
    titleEnvy = true,
    quickPick = "",
}
local announced = false
local function OnPlayerActivated()
    if announced then return end
    announced = true
    FT.Settings.Init()
    FT.TitleIndex.Warm()
    if FT.sv.active then
        CHAT_ROUTER:AddSystemMessage(FT.L.LOADED)
    else
        CHAT_ROUTER:AddSystemMessage(FT.L.TURN_ON)
    end
end
local function Unwrap(value)
    if type(value) == "table" then
        return value.data
    end
    return value
end
local OLD_KEYS = { "enabled", "swapAnimation", "rotateInCombat", "worldRotation", "worldTitles", "pvpRotation",
    "pvpTitles", "banner", "animationStyle", "bannerPosition", "animateTargetBar", "flexEmote", "flexEmoteId",
    "flexEmoteCooldown", "celebrateMinutes", "speedTest", "animations" }
local function Migrate(sv)
    if sv.worldTitles ~= nil or sv.pvpTitles ~= nil then
        local names, seen = {}, {}
        for _, key in ipairs({ "worldTitles", "pvpTitles" }) do
            for _, name in ipairs(type(sv[key]) == "table" and sv[key] or {}) do
                name = Unwrap(name)
                if type(name) == "string" and name ~= "" and not seen[name] then
                    seen[name] = true
                    names[#names + 1] = name
                end
            end
        end
        sv.titles = names
        sv.rotate = sv.worldRotation ~= false
        local emoteId = Unwrap(sv.flexEmoteId)
        sv.emoteId = sv.flexEmote and type(emoteId) == "number" and emoteId or 0
    end
    for _, key in ipairs(OLD_KEYS) do
        sv[key] = nil
    end
end
local SAVED_VERSION = 1
local SHARED = "$AccountWide"
local function SavedAccount()
    local saved = Flexatron_SavedVariables
    local profile = type(saved) == "table" and saved.Default
    local account = type(profile) == "table" and profile[GetDisplayName()]
    return type(account) == "table" and account or nil
end
local function Kept(settings)
    if type(settings) ~= "table" or type(settings.version) ~= "number" or settings.version < SAVED_VERSION then
        return nil
    end
    for key in pairs(settings) do
        if key ~= "version" and key ~= "$LastCharacterName" then
            return settings
        end
    end
    return nil
end
local function Characters()
    local ids, count = {}, GetNumCharacters() or 0
    for i = 1, count do
        local id = select(7, GetCharacterInfo(i))
        if id then
            ids[tostring(id)] = true
        end
    end
    return count > 0 and ids
end
local function Copy(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for key, inner in pairs(value) do
        copy[key] = Copy(inner)
    end
    return copy
end
local function TakeShared(account, characterId)
    local shared = account and Kept(account[SHARED])
    if not shared or Kept(account[characterId]) then
        return nil
    end
    if shared.characters == nil then
        shared.characters = Characters()
    end
    if shared.characters and not shared.characters[characterId] then
        return nil
    end
    local settings = Copy(shared)
    settings.characters = nil
    account[characterId] = settings
    return settings
end
local function OnAddOnLoaded(_, addonName)
    if addonName ~= FT.name then return end
    EVENT_MANAGER:UnregisterForEvent(FT.name, EVENT_ADD_ON_LOADED)
    local taken = TakeShared(SavedAccount(), GetCurrentCharacterId())
    local updating = taken ~= nil and taken.active == nil
    local wasOff = taken ~= nil and taken.enabled == false
    FT.sv = ZO_SavedVars:NewCharacterIdSettings("Flexatron_SavedVariables", SAVED_VERSION, nil, FT.defaults)
    Migrate(FT.sv)
    if updating then
        FT.sv.active = not wasOff
        FT.sv.emoteOn = FT.sv.emoteId ~= 0
    end
    FT.Swap.Init()
    FT.Emote.Init()
    FT.Rotation.Init()
    FT.Celebrate.Init()
    FT.Envy.Init()
    EVENT_MANAGER:RegisterForEvent(FT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end
EVENT_MANAGER:RegisterForEvent(FT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
