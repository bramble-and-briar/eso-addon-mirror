local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local ADDONS_ENTRY_ID = P.ADDONS_ENTRY_ID

--------------------------------------------------
-- HUD
--------------------------------------------------
local hudState = { hud = false, hudui = false }
local hudWatchers = {}
local hudHooked = {}

local function HookHud()
    if not SCENE_MANAGER then return end
    local names = { "hud", "hudui" }
    for i = 1, #names do
        local sceneName = names[i]
        local scene = not hudHooked[sceneName] and SCENE_MANAGER:GetScene(sceneName)
        if scene then
            hudHooked[sceneName] = true
            hudState[sceneName] = scene:IsShowing()
            scene:RegisterCallback("StateChange", function(_, newState)
                hudState[sceneName] = newState == SCENE_SHOWING or newState == SCENE_SHOWN
                for j = 1, #hudWatchers do pcall(hudWatchers[j]) end
            end)
        end
    end
end

function L:IsHudShowing()
    HookHud()
    return hudState.hud or hudState.hudui
end

function L:WatchHud(callback)
    HookHud()
    if type(callback) == "function" then hudWatchers[#hudWatchers + 1] = callback end
end

--------------------------------------------------
-- Accounts
--------------------------------------------------
local function PlainAccount(name)
    local plain = tostring(name or "")
    plain = plain:gsub("^@", "")
    plain = plain:gsub("%s", "")
    return plain:lower()
end

function L:IsAllowedAccount(list)
    if type(list) ~= "table" then return true end
    if type(GetDisplayName) ~= "function" then return false end
    local mine = PlainAccount(GetDisplayName())
    if mine == "" then return false end
    for i = 1, #list do
        if PlainAccount(list[i]) == mine then return true end
    end
    return false
end

--------------------------------------------------
-- Main Menu
--------------------------------------------------
local function EntryText(entry)
    local text = entry.text
    if (text == nil or text == "") and entry.data then text = entry.data.name end
    if type(text) == "function" then text = text() end
    return text
end

local function AddonsEntryIndex()
    for i = 1, #ZO_MENU_ENTRIES do
        if ZO_MENU_ENTRIES[i].id == ADDONS_ENTRY_ID then return i end
    end
    local title = GetString(SI_GAME_MENU_ADDONS)
    for i = 1, #ZO_MENU_ENTRIES do
        local entry = ZO_MENU_ENTRIES[i]
        if type(entry.subMenu) == "table" and EntryText(entry) == title then return i end
    end
    return nil
end

function L:KeepBeforeAddons(entryId)
    if type(ZO_MENU_ENTRIES) ~= "table" then return end
    local own
    for i = 1, #ZO_MENU_ENTRIES do
        if ZO_MENU_ENTRIES[i].id == entryId then own = i break end
    end
    if not own then return end
    local addons = AddonsEntryIndex()
    if not addons or own == addons - 1 then return end
    local entry = table.remove(ZO_MENU_ENTRIES, own)
    if own < addons then addons = addons - 1 end
    table.insert(ZO_MENU_ENTRIES, addons, entry)
    if MAIN_MENU_GAMEPAD and MAIN_MENU_GAMEPAD.UpdateEntryEnabledStates then
        MAIN_MENU_GAMEPAD:UpdateEntryEnabledStates()
    end
end

function L:KeepBeforeAddonsSoon(entryId)
    zo_callLater(function() zo_callLater(function() L:KeepBeforeAddons(entryId) end, 0) end, 0)
end

local watchedEntries = {}

function L:WatchMainMenu(entryId)
    if watchedEntries[entryId] or not MAIN_MENU_GAMEPAD_SCENE then return end
    watchedEntries[entryId] = true
    MAIN_MENU_GAMEPAD_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then L:KeepBeforeAddonsSoon(entryId) end
    end)
end
