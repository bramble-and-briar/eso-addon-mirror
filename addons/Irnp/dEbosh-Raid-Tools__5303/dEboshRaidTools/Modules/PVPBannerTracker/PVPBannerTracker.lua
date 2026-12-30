local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("PVPBannerTracker")
local EVENT_MANAGER = RaidTools.Events("PVPBannerTracker", "PVPBannerTracker")
RaidTools.PVPBannerTracker = {}
local PBT = RaidTools.PVPBannerTracker

PBT.name = "PVPBannerTracker"
PBT.version = "1.1.2"
PBT.isUIUnlocked = false

PBT.defaults = {
    x = 300,
    y = 300,
    isCombatOnly = false,
    pollDelay = 50,
}

-- ID скилла знамени на панели
local BANNER_SKILLS = { [217699] = true, [252259] = true, [230289] = true }
-- ID баффов (запасная проверка, зависят от скриптов)
local BANNER_EFFECTS = { [227082] = true, [227070] = true }

local OAKENSOUL_LINK = "|H1:item:187658:364:50:45884:370:50:31:0:0:0:0:0:0:0:2049:0:0:1:0:0:0|h|h"
-- Задержка действует только сразу после смены панели, в остальное время сигнал мгновенный
local SWAP_GRACE_MS = 400
local lastSwapMs = -SWAP_GRACE_MS
local logEnabled = false
local wasActive = nil

local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }

local function GetSlotAbilityId(slot, bar)
    local id = GetSlotBoundId(slot, bar)
    if GetSlotType(slot, bar) == ACTION_TYPE_CRAFTED_ABILITY then
        id = GetAbilityIdForCraftedAbilityId(id)
    end
    return id
end

local function FindBannerSlot(bar)
    for slot = 3, 7 do
        if BANNER_SKILLS[GetSlotAbilityId(slot, bar)] then
            return slot
        end
    end
end

local function IsOakensoulEquipped()
    return select(4, GetItemLinkSetInfo(OAKENSOUL_LINK, true)) >= 1
end

local function IsBannerEquipped()
    local front = FindBannerSlot(HOTBAR_CATEGORY_PRIMARY)
    local back = FindBannerSlot(HOTBAR_CATEGORY_BACKUP)
    if front and back then return true end
    return (front or back) ~= nil and IsOakensoulEquipped()
end

local function IsBannerActive()
    -- Знамя это переключаемый скилл: смотрим, включён ли слот
    for _, bar in ipairs(BARS) do
        local slot = FindBannerSlot(bar)
        if slot and IsSlotToggled(slot, bar) then return true end
    end
    for i = 1, GetNumBuffs("player") do
        local abilityId = select(11, GetUnitBuffInfo("player", i))
        if BANNER_EFFECTS[abilityId] then return true end
    end
    return false
end

function PBT.Refresh()
    local now = GetGameTimeMilliseconds()
    local active = IsBannerActive()

    if logEnabled and active ~= wasActive then
        d(string.format(L("PBT %d: active=%s, после смены панели %d мс"),
            now, tostring(active), now - lastSwapMs))
    end
    wasActive = active

    local show = PBT.isUIUnlocked
    if not show then
        show = not IsReticleHidden()
            and not IsUnitDead("player")
            and (not PBT.sv.isCombatOnly or IsUnitInCombat("player"))
            and IsBannerEquipped()
            and not active
            and now - lastSwapMs >= SWAP_GRACE_MS
    end
    PVPBannerTracker_UI:SetHidden(not show)
end

local function OnWeaponSwap()
    lastSwapMs = GetGameTimeMilliseconds()
end

local function StartPolling()
    EVENT_MANAGER:UnregisterForUpdate(PBT.name)
    EVENT_MANAGER:RegisterForUpdate(PBT.name, PBT.sv.pollDelay, PBT.Refresh)
end

function PBT.OnMoveStop()
    PBT.sv.x, PBT.sv.y = PVPBannerTracker_UI:GetCenter()
end

function PBT.ToggleUiLock()
    PBT.isUIUnlocked = not PBT.isUIUnlocked
    PVPBannerTracker_UI:SetMouseEnabled(PBT.isUIUnlocked)
    PVPBannerTracker_UI:SetMovable(PBT.isUIUnlocked)
    PBT.Refresh()
end

-- /pbtdebug: печатает ID скиллов на панелях и ID всех баффов
local function Debug()
    for _, bar in ipairs(BARS) do
        for slot = 3, 7 do
            local id = GetSlotAbilityId(slot, bar)
            d(string.format("bar %d slot %d: %d %s toggled=%s",
                bar, slot, id, GetAbilityName(id), tostring(IsSlotToggled(slot, bar))))
        end
    end
    for i = 1, GetNumBuffs("player") do
        local buffName = GetUnitBuffInfo("player", i)
        local abilityId = select(11, GetUnitBuffInfo("player", i))
        d(string.format("buff %d %s", abilityId, buffName))
    end
end

local function SetupMenu()
    local LAM = LibAddonMenu2
    local panel = PBT.name .. "Options"

    LAM:RegisterAddonPanel(panel, {
        type = "panel",
        name = "PVP Banner Tracker",
        displayName = "PVP Banner Tracker",
        author = "@Irnp",
        version = PBT.version,
        registerForRefresh = true,
    })

    LAM:RegisterOptionControls(panel, {
        { type = "header", name = "Positioning" },
        { type = "button", name = "Lock/Unlock UI", func = PBT.ToggleUiLock, width = "full" },
        { type = "header", name = "Performance" },
        {
            type = "slider",
            name = "Poll delay (ms)",
            tooltip = "Как часто проверять знамя. Рекомендуется 100–200.",
            min = 50, max = 500, step = 10,
            getFunc = function() return PBT.sv.pollDelay end,
            setFunc = function(value)
                PBT.sv.pollDelay = value
                StartPolling()
            end,
        },
        {
            type = "checkbox",
            name = "In Combat Only",
            tooltip = "(DEFAULT OFF)",
            getFunc = function() return PBT.sv.isCombatOnly end,
            setFunc = function(value)
                PBT.sv.isCombatOnly = value
                PBT.Refresh()
            end,
        },
    })
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= PBT.name then return end
    EVENT_MANAGER:UnregisterForEvent(PBT.name, EVENT_ADD_ON_LOADED)

    PBT.sv = ZO_SavedVars:NewAccountWide("PVPBannerTrackerSV", 1, nil, PBT.defaults)

    PVPBannerTracker_UI:ClearAnchors()
    PVPBannerTracker_UI:SetAnchor(CENTER, GuiRoot, TOPLEFT, PBT.sv.x, PBT.sv.y)

    SetupMenu()
    EVENT_MANAGER:RegisterForEvent(PBT.name, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, OnWeaponSwap)
    SLASH_COMMANDS["/pbtlog"] = function()
        logEnabled = not logEnabled
        wasActive = nil
        d("PBT log: " .. tostring(logEnabled))
    end
    SLASH_COMMANDS["/pbtdebug"] = Debug
    RaidTools.AddMover(function(value)
        if PBT.isUIUnlocked ~= value then PBT.ToggleUiLock() end
    end)
    StartPolling()
end

EVENT_MANAGER:RegisterForEvent(PBT.name, EVENT_ADD_ON_LOADED, OnAddonLoaded)
