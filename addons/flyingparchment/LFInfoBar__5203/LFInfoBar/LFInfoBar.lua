--[[
Copyright (C) 2026 flyingparchment

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
--]]

local NAME = "LFInfoBar"
local AUTHOR = "@flyingparchment"
local VERSION = "0.2.0"
local MAX_CLOCK_FORMAT_CHARS = 32

LFInfoBar = {}
local addon = LFInfoBar
addon.defaultFontSize = 17

local defaults = {
    hideInCombat = true,
    server = false,
    latency = true,
    clock = false,
    clockFormat = "HH:m",
    fps = true,
    memory = true,
    riding = false,
    armour = false,
    weapons = false,
    weaponChargePercent = false,
    poisonTint = false,
    bags = true,
    gems = false,
    gold = false,
    transparency = 0,
    fontSize = addon.defaultFontSize,
}

local function validSlider(value, minimum, maximum)
    return type(value) == "number" and value >= minimum and value <= maximum and value % 1 == 0
end

local function clockFormatOrDefault(value)
    if type(value) == "string" and value:find("%S") and ZoUTF8StringLength(value) <= MAX_CLOCK_FORMAT_CHARS then
        return value
    end
    return defaults.clockFormat
end

local function validateSettings(saved)
    -- ZO_SavedVars fills missing keys but retains existing values of any type.
    for key, default in pairs(defaults) do
        if type(default) == "boolean" and type(saved[key]) ~= "boolean" then
            saved[key] = default
        end
    end
    if not validSlider(saved.fontSize, 10, 30) then
        saved.fontSize = defaults.fontSize
    end
    if not validSlider(saved.transparency, 0, 100) then
        saved.transparency = defaults.transparency
    end
    saved.clockFormat = clockFormatOrDefault(saved.clockFormat)
end

local refreshUpdate = NAME .. "Refresh"
local liveUpdate = NAME .. "Live"
local clockUpdate = NAME .. "Clock"
local pending = {}
local settings, hud
local visible, playerActive = false, false
local refreshScheduled, liveInterval, preciseClock = false, nil, false
local equipmentRefreshAt = 0

local function refresh(groups)
    local layoutChanged = false
    for _, meter in ipairs(addon.meters) do
        if not groups or groups[meter.group] then
            local text, colour, texture
            if settings[meter.setting or meter.id] then
                text, colour, texture = meter.read(settings)
            end
            if hud:SetMeter(meter.id, text, colour, texture) then
                layoutChanged = true
            end
        end
    end
    if layoutChanged then
        hud:Layout()
    end
end

local liveGroups = { performance = true, clock = true, riding = true }
local clockGroup = { clock = true }
local equipmentGroup = { equipment = true }

local function updateLive()
    refresh(liveGroups)
    local now = GetFrameTimeMilliseconds()
    if (settings.armour or settings.weapons) and now >= equipmentRefreshAt then
        refresh(equipmentGroup)
        equipmentRefreshAt = now + 5000
    end
end

local function queueRefresh(group)
    if not (visible and playerActive) then
        return
    end
    pending[group] = true
    if refreshScheduled then
        return
    end
    refreshScheduled = true
    EVENT_MANAGER:RegisterForUpdate(refreshUpdate, 50, function()
        EVENT_MANAGER:UnregisterForUpdate(refreshUpdate)
        refreshScheduled = false
        refresh(pending)
        pending = {}
    end)
end

local function updateTimers()
    local interval
    local needsPreciseClock = false
    if visible and playerActive then
        needsPreciseClock = settings.clock and settings.clockFormat:find("xy", 1, true) ~= nil
        if settings.latency or settings.fps or settings.memory or settings.riding
            or (settings.clock and not needsPreciseClock) then
            interval = 1000
        elseif settings.armour or settings.weapons then
            interval = 5000
        end
    end
    if liveInterval ~= interval then
        if liveInterval then
            EVENT_MANAGER:UnregisterForUpdate(liveUpdate)
        end
        liveInterval = interval
        if interval then
            equipmentRefreshAt = GetFrameTimeMilliseconds() + 5000
            EVENT_MANAGER:RegisterForUpdate(liveUpdate, interval, updateLive)
        end
    end
    if preciseClock ~= needsPreciseClock then
        preciseClock = needsPreciseClock
        if preciseClock then
            EVENT_MANAGER:RegisterForUpdate(clockUpdate, 50, function()
                refresh(clockGroup)
            end)
        else
            EVENT_MANAGER:UnregisterForUpdate(clockUpdate)
        end
    end
    if (not visible or not playerActive) and refreshScheduled then
        EVENT_MANAGER:UnregisterForUpdate(refreshUpdate)
        refreshScheduled = false
        pending = {}
    end
end

local function updateSettings()
    if visible and playerActive then
        refresh()
    end
    updateTimers()
end

local function registerSettings()
    local menu = LibAddonMenu2
    local panelName = NAME .. "Settings"
    local options = {
        { type = "header", name = "Info bar elements" },
    }

    local function checkbox(key, name, tooltip, prerequisite, onChange)
        onChange = onChange or updateSettings
        local option = {
            type = "checkbox",
            name = name,
            tooltip = tooltip,
            default = defaults[key],
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                settings[key] = value
                onChange()
            end,
        }
        if prerequisite then
            option.disabled = function() return not settings[prerequisite] end
        end
        options[#options + 1] = option
    end

    checkbox("server", "Show Server", "Show Live EU or Live NA in green, or PTS in red.")
    checkbox("latency", "Show Latency", "Round-trip latency to the game server in milliseconds.")
    checkbox("clock", "Show Clock", "Your local time.")
    options[#options + 1] = {
        type = "editbox",
        name = "Clock Format",
        tooltip = "HH or H for 24-hour time, hh or h for 12-hour time, m for minutes, s for seconds, "
            .. "A or a for AM/PM, and xy for approximate milliseconds. For example, HH:m or h:m A.",
        maxChars = MAX_CLOCK_FORMAT_CHARS,
        default = defaults.clockFormat,
        disabled = function() return not settings.clock end,
        getFunc = function() return settings.clockFormat end,
        setFunc = function(value)
            settings.clockFormat = clockFormatOrDefault(value)
            updateSettings()
        end,
    }
    checkbox("fps", "Show FPS", "Frames rendered per second.")
    checkbox("memory", "Show Memory Usage", "Size of ESO’s shared Lua heap in MiB.")
    checkbox("riding", "Show Mount Feed Timer", "Time until your next riding lesson. Hides when all riding skills are maxed.")
    checkbox("armour", "Show Armour Durability", "Average condition of equipped items that have durability.")
    checkbox("weapons", "Show Weapon Charges", "Charge indicators for the main and off hands on your active weapon bar.")
    checkbox("weaponChargePercent", "Show Weapon Charge Percentage", "Show the enchantment charge beside each chargeable weapon.", "weapons")
    checkbox("poisonTint", "Tint Weapons by Poison", "Colour the charge icons by the remaining poison stack while poison is equipped.", "weapons")
    checkbox("bags", "Show Bag Space", "Backpack slots used and total capacity.")
    checkbox("gems", "Show Soul Gems", "Filled and empty soul gems in your inventory.")
    checkbox("gold", "Show Gold Amount", "Gold carried by this character.")

    options[#options + 1] = { type = "header", name = "Appearance" }
    checkbox("hideInCombat", "Hide in Combat", "Hide the info bar while you are in combat.", nil, hud.RefreshVisibility)
    options[#options + 1] = {
        type = "slider",
        name = "Background Transparency (%)",
        tooltip = "At 100%, the background is fully transparent.",
        min = 0,
        max = 100,
        step = 1,
        default = defaults.transparency,
        getFunc = function() return settings.transparency end,
        setFunc = function(value)
            settings.transparency = value
            hud:SetBackgroundTransparency(value)
        end,
    }
    options[#options + 1] = {
        type = "slider",
        name = "Font Size",
        min = 10,
        max = 30,
        step = 1,
        default = defaults.fontSize,
        getFunc = function() return settings.fontSize end,
        setFunc = function(value)
            settings.fontSize = value
            hud:SetFontSize(value)
        end,
    }
    menu:RegisterAddonPanel(panelName, {
        type = "panel",
        name = NAME,
        author = AUTHOR,
        version = VERSION,
        registerForRefresh = true,
        registerForDefaults = true,
    })
    menu:RegisterOptionControls(panelName, options)
end

local function inventoryChanged()
    if settings.bags or settings.gems then
        queueRefresh("backpack")
    end
end

local function equipmentChanged()
    if settings.armour or settings.weapons then
        queueRefresh("equipment")
    end
end

local function registerEvents()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        hud.RefreshVisibility()
        playerActive = true
        updateSettings()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, hud.RefreshVisibility)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        playerActive = false
        updateTimers()
    end)
    local slotUpdate = EVENT_INVENTORY_SINGLE_SLOT_UPDATE
    local backpack, worn = NAME .. "Backpack", NAME .. "Worn"
    EVENT_MANAGER:RegisterForEvent(backpack, slotUpdate, inventoryChanged)
    EVENT_MANAGER:AddFilterForEvent(backpack, slotUpdate, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:RegisterForEvent(worn, slotUpdate, equipmentChanged)
    EVENT_MANAGER:AddFilterForEvent(worn, slotUpdate, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, function()
        inventoryChanged()
        equipmentChanged()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_BAG_CAPACITY_CHANGED, inventoryChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_ITEM_DESTROYED, inventoryChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_ITEMS_AUTO_TRANSFERRED_TO_CRAFT_BAG, inventoryChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, equipmentChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RIDING_SKILL_IMPROVEMENT, function()
        if settings.riding then
            queueRefresh("riding")
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CURRENCY_UPDATE, function(_, currencyType, location)
        if settings.gold and currencyType == CURT_MONEY and location == CURRENCY_LOCATION_CHARACTER then
            queueRefresh("gold")
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_LEVEL_UPDATE, function()
        if settings.gems then
            queueRefresh("backpack")
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_LEVEL_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, function()
        hud:RefreshLayout()
    end)
end

local function onAddonLoaded(_, name)
    if name ~= NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    settings = ZO_SavedVars:NewAccountWide("LFInfoBarSavedVariables", 1, nil, defaults)
    validateSettings(settings)
    hud = addon.hud
    hud:Initialize(settings, function(isVisible)
        if visible == isVisible then
            return
        end
        visible = isVisible
        if visible then
            updateSettings()
        else
            updateTimers()
        end
    end)
    registerEvents()
    registerSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onAddonLoaded)
