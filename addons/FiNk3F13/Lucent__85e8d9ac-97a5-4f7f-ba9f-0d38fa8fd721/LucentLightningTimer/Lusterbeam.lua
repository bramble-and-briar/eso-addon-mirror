-- First boss: player auras that remove protection from the adds.
-- IDs verified against Code's Combat Alerts u42 (GAINED_DURATION on players).
LucentLightningTimerLusterbeam = {}
local L = LucentLightningTimerLusterbeam
L.__index = L
local NAME = "LucentLightningTimerLuster"
local COLORS = {[214237] = {1, 1, 0.4}, [214254] = {0.8, 0.2, 0.2}}
local T = LucentLightningTimerLogic
local function Now() return GetGameTimeMilliseconds() / 1000 end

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

function L.New(ready)
    local self = setmetatable({records = {}, released = {}, identities = {}, enabled = true,
        ready = ready, renderer = LucentLightningTimerRenderer.New(NAME)}, L)
    for _, prefix in ipairs({"group", "player"}) do
        local eventName = NAME .. prefix
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_EFFECT_CHANGED, function(...) self:OnEffect(...) end)
        -- All group effects identify the unit IDs used in the combat stream.
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, prefix)
    end
    for abilityId in pairs(COLORS) do
        local eventName = NAME .. tostring(abilityId)
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_COMBAT_EVENT, function(...) self:OnCombat(...) end)
        EVENT_MANAGER:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    return self
end

function L:Active() return self.enabled and self.ready() end
function L:HasRecords() return next(self.records) ~= nil end
function L:Remove(tag)
    self.records[tag] = nil
    self.renderer:Hide(tag)
end
function L:Clear()
    self.records, self.released, self.identities = {}, {}, {}
    self.renderer:HideAll()
end
function L:SetEnabled(value)
    self.enabled = value == true
    if self.enabled then self:Reconcile() else self:Clear() end
end

function L:Apply(tag, abilityId, started, ending, source)
    tag = Canonical(tag)
    if not COLORS[abilityId] or not tag or not DoesUnitExist(tag) or not IsUnitPlayer(tag) or IsUnitDead(tag) then return end
    local owner = GetUnitDisplayName(tag)
    if not owner or owner == "" then return end
    local release = self.released[tag]
    if release and release.owner == owner and release.abilityId == abilityId and type(started) == "number"
        and started <= release.started + 0.05 then return end
    local old = self.records[tag]
    if source == "combat" and old and old.owner == owner and old.abilityId == abilityId and old.ending > Now() then return end
    local target = old and old.abilityId ~= abilityId and {} or self.records
    local record = T.Apply(target, tag, owner, started, ending, Now())
    if record then
        self.records[tag] = record
        record.abilityId = abilityId
        record.buffSeen = source ~= "combat" and source ~= "preview"
        record.preview = source == "preview"
    end
end

function L:Release(tag, abilityId, started)
    local record = self.records[tag]
    if record and record.abilityId == abilityId and (type(started) ~= "number" or started <= 0 or started >= record.started - 0.05) then
        self.released[tag] = {owner = record.owner, abilityId = abilityId, started = record.started}
        self:Remove(tag)
    end
end

function L:OnEffect(_, change, _, _, tag, started, ending, _, _, _, _, _, _, _, unitId, abilityId)
    if not self:Active() then return end
    tag = Canonical(tag)
    if not tag or not DoesUnitExist(tag) or not IsUnitPlayer(tag) then return end
    if type(unitId) == "number" and unitId > 0 then
        self.identities[unitId] = {tag = tag, owner = GetUnitDisplayName(tag)}
    end
    if not COLORS[abilityId] then return end
    if change == EFFECT_RESULT_FADED then self:Release(tag, abilityId, started)
    elseif change == EFFECT_RESULT_GAINED or change == EFFECT_RESULT_UPDATED then
        self:Apply(tag, abilityId, started, ending, "buff")
    end
end

function L:Resolve(targetType, targetName, targetId)
    if targetType == COMBAT_UNIT_TYPE_PLAYER then return Canonical("player") end
    if targetType ~= COMBAT_UNIT_TYPE_GROUP then return end
    local known = self.identities[targetId]
    if known and DoesUnitExist(known.tag) and GetUnitDisplayName(known.tag) == known.owner then return known.tag end
    if not targetName or targetName == "" then return end
    local match
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitPlayer(tag) and zo_strformat("<<1>>", GetUnitName(tag)) == zo_strformat("<<1>>", targetName) then
            if match then return end -- Ambiguous names must not mark the wrong player.
            match = tag
        end
    end
    return match
end

function L:OnCombat(_, result, isError, _, _, _, _, _, targetName, targetType, duration, _, _, _, _, targetId, abilityId)
    if not self:Active() or isError or not COLORS[abilityId] then return end
    if result ~= ACTION_RESULT_EFFECT_GAINED_DURATION and result ~= ACTION_RESULT_EFFECT_FADED then return end
    local tag = self:Resolve(targetType, targetName, targetId)
    if not tag then return end
    if result == ACTION_RESULT_EFFECT_FADED then self:Release(tag, abilityId)
    elseif type(duration) == "number" and duration > 0 then
        self:Apply(tag, abilityId, Now(), Now() + duration / 1000, "combat")
    end
end

function L:Reconcile()
    if not self:Active() then return end
    local scanned, now = {}, Now()
    local function Scan(tag)
        tag = Canonical(tag)
        if not tag or scanned[tag] then return end
        scanned[tag] = true
        if not DoesUnitExist(tag) or not IsUnitPlayer(tag) or IsUnitDead(tag) then self:Remove(tag) return end
        local found = false
        for index = 1, GetNumBuffs(tag) do
            local _, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(tag, index)
            if COLORS[abilityId] and ending > now then
                found = true
                self:Apply(tag, abilityId, started, ending, "buff")
                break
            end
        end
        local record = self.records[tag]
        if record and (GetUnitDisplayName(tag) ~= record.owner or now >= record.ending
            or (record.buffSeen and not found and now - record.observed >= 0.5)) then self:Remove(tag) end
    end
    for i = 1, GetGroupSize() do Scan(GetGroupUnitTagByIndex(i)) end
    Scan("player")
    local obsolete = {}
    for tag in pairs(self.records) do if not scanned[tag] then obsolete[#obsolete + 1] = tag end end
    for _, tag in ipairs(obsolete) do self:Remove(tag) end
end

function L:Render()
    if not self:Active() then self.renderer:HideAll() return end
    if not next(self.records) then return end
    local now = Now()
    self.renderer:BeginFrame()
    for tag, record in pairs(self.records) do
        if not DoesUnitExist(tag) or IsUnitDead(tag) or GetUnitDisplayName(tag) ~= record.owner or now >= record.ending then
            self:Remove(tag)
        else
            local text, warning = T.Remaining(record, now)
            self.renderer:Show(tag, text, warning, now, COLORS[record.abilityId])
        end
    end
end

function L:Preview()
    if not self:Active() or self:HasRecords() then return false end
    local tag = Canonical("player")
    self:Apply(tag, 214237, Now(), Now() + 15, "preview")
    return self.records[tag] ~= nil
end
