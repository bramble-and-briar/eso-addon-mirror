-- Author: FiNk3--F13--
-- Standalone: native ESO world-space rendering, no external addon dependencies.
local NAME = "LucentLightningTimer"
local ZONE = 1478
local EFFECT = 214597 -- Fluctuating Current holder, not the Overloaded Current lockout.
local T = LucentLightningTimerLogic
local records = {}
local released = {}
local enabled, suspended = true, true
local renderer
local settings
local luster

local function Now()
    return GetGameTimeMilliseconds() / 1000
end

local function InZone()
    return GetZoneId(GetUnitZoneIndex("player")) == ZONE
end

local function Canonical(tag)
    if tag == "player" then
        for i = 1, GetGroupSize() do
            local member = GetGroupUnitTagByIndex(i)
            if member and AreUnitsEqual(member, "player") then return member end
        end
        return "player"
    end
    if string.match(tag or "", "^group%d+$") then return tag end
end

local function Remove(tag)
    if records[tag] then
        records[tag] = nil
        renderer:Hide(tag)
    end
end

local function Clear()
    records = {}
    released = {}
    if renderer then renderer:HideAll() end
    if luster then luster:Clear() end
end

local function Ready()
    return enabled and not suspended and InZone()
end

local function Render()
    if not Ready() or not (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")) then
        renderer:HideAll()
        luster.renderer:HideAll()
        return
    end
    luster:Render()
    if not next(records) then return end
    local now = Now()
    renderer:BeginFrame()
    for tag, record in pairs(records) do
        if not Ready() or not DoesUnitExist(tag) or IsUnitDead(tag)
            or GetUnitDisplayName(tag) ~= record.owner or now >= record.ending then
            Remove(tag)
        else
            local text, warning = T.Text(record, now)
            renderer:Show(tag, text, warning, now)
        end
    end
end

local function Apply(tag, started, ending, freshGain)
    tag = Canonical(tag)
    if not tag or not DoesUnitExist(tag) or not IsUnitPlayer(tag) or IsUnitDead(tag) then return end
    local owner = GetUnitDisplayName(tag)
    if not owner or owner == "" then return end
    local oldRelease = released[tag]
    if not freshGain and oldRelease and oldRelease.owner == owner and type(started) == "number"
        and started <= oldRelease.started + 0.05 then return end
    local now = Now()
    local record, changed = T.Apply(records, tag, owner, started, ending, now)
    if record then
        record.preview = nil
        if freshGain then
            released[tag] = nil
            if changed then record.holdStarted = now end
        end
    end
end

local function OnEffect(_, change, _, _, tag, started, ending,
    _, _, _, _, _, _, _, _, abilityId)
    if not Ready() or abilityId ~= EFFECT then return end
    tag = Canonical(tag)
    if not tag then return end
    if change == EFFECT_RESULT_FADED then
        -- Transfer/drop: remove the previous holder immediately, not at expiry.
        local record = records[tag]
        -- Ignore a delayed fade for a generation older than a known re-acquisition.
        if record and (type(started) ~= "number" or started <= 0
            or started >= record.started - 0.05) then
            released[tag] = {owner = record.owner, started = record.started}
            Remove(tag)
        end
    elseif change == EFFECT_RESULT_GAINED or change == EFFECT_RESULT_UPDATED then
        Apply(tag, started, ending, change == EFFECT_RESULT_GAINED)
    end
end

local function Reconcile()
    if not Ready() then return end
    luster:Reconcile()
    local now, scanned = Now(), {}
    local function Scan(tag)
        tag = Canonical(tag)
        if not tag or scanned[tag] then return end
        scanned[tag] = true
        if not DoesUnitExist(tag) or not IsUnitPlayer(tag) or IsUnitDead(tag) then
            Remove(tag)
            return
        end
        local found = false
        for index = 1, GetNumBuffs(tag) do
            local _, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(tag, index)
            if abilityId == EFFECT and ending > now then
                found = true
                Apply(tag, started, ending)
                break
            end
        end
        local record = records[tag]
        if record and not record.preview and (GetUnitDisplayName(tag) ~= record.owner
            or now >= record.ending or (not found and now - record.observed >= 0.5)) then
            Remove(tag)
        end
    end
    for i = 1, GetGroupSize() do Scan(GetGroupUnitTagByIndex(i)) end
    Scan("player")
    local obsolete = {}
    for tag in pairs(records) do
        if not scanned[tag] then obsolete[#obsolete + 1] = tag end
    end
    for _, tag in ipairs(obsolete) do Remove(tag) end
end

local function Activate()
    suspended = true
    Clear()
    suspended = false
    Reconcile()
end

local function SetEnabled(value)
    enabled = value
    if enabled then Reconcile() else Clear() end
end

local function Preview()
    if not Ready() or next(records) or luster:HasRecords() then
        d("Lucent Lightning Timer: Vorschau nur bei aktiver Anzeige in der Zitadelle ohne laufenden Timer.")
        return false
    end
    local tag = Canonical("player")
    Apply(tag, Now(), Now() + 15)
    if records[tag] then records[tag].preview = true return true end
    return false
end

local function Initialize(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    renderer = LucentLightningTimerRenderer.New()
    luster = LucentLightningTimerLusterbeam.New(Ready)
    settings = LucentLightningTimerSettings.New({
        size = function(percent) renderer:SetSize(percent) luster.renderer:SetSize(percent) end,
        enabled = SetEnabled,
        luster = function(value) luster:SetEnabled(value) end,
        preview = Preview,
        lusterPreview = function()
            if next(records) or not luster:Preview() then
                d("Lucent Lightning Timer: Lusterbeam-Vorschau nur in der Zitadelle bei aktiver Anzeige ohne laufenden Timer.")
                return false
            end
            return true
        end,
    })
    enabled = settings.data.enabled
    luster:SetEnabled(settings.data.luster)
    local updater = WINDOW_MANAGER:CreateControl(NAME .. "Updater", GuiRoot, CT_CONTROL)
    updater:SetHandler("OnUpdate", Render)
    for _, prefix in ipairs({"group", "player"}) do
        local eventName = NAME .. prefix
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_EFFECT_CHANGED, OnEffect)
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, EFFECT)
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, prefix)
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        suspended = true
        Clear()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, Activate)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, function()
        if not suspended then Clear() Reconcile() end
    end)
    EVENT_MANAGER:RegisterForUpdate(NAME, 250, Reconcile)
    SLASH_COMMANDS["/lclight"] = function(argument)
        if argument == "off" then
            settings:SetEnabled(false)
        elseif argument == "on" then
            settings:SetEnabled(true)
        elseif argument == "test" then
            Preview()
        else
            settings:Open()
        end
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, Initialize)
