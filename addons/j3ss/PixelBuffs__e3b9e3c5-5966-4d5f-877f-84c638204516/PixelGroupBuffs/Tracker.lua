-- Reads buffs straight from the game, so timers only ever change when the
-- buff itself does. Swapping bars cannot restart them.
local PGB = PixelGroupBuffs
local Tracker = { units = {}, dirty = {}, scans = 0 }
PGB.Tracker = Tracker

local EVENT_NAME = "PixelGroupBuffs_Tracker"
local FULL_SCAN_SECONDS = 2

-- Lower case, without the grammar tags some languages add. Remembered per name.
local normalNames = {}
local function Normal(name)
    name = name or ""
    local normal = normalNames[name]
    if not normal then
        normal = zo_strlower((name:gsub("%^.*$", "")))
        normalNames[name] = normal
    end
    return normal
end

-- Works out which ability IDs and names belong to the chosen buffs. Two panels
-- may follow the same effect, so each ID or name keeps a list.
local function AddTo(map, index, key)
    map[index] = map[index] or {}
    map[index][#map[index] + 1] = key
end

function Tracker:Rebuild()
    self.byId, self.byName = {}, {}
    local seen = {}
    for _, panel in ipairs(PGB.sv.panels) do
        local buff = PGB.BuffFor(panel)
        if buff and not seen[buff.key] then
            seen[buff.key] = true
            local names = {}
            for _, id in ipairs(buff.ids) do
                AddTo(self.byId, id, buff.key)
                local name = Normal(GetAbilityName(id))
                if name ~= "" and not names[name] then
                    names[name] = true
                    AddTo(self.byName, name, buff.key)
                end
            end
        end
    end
    self:MarkAll()
end

function Tracker:MarkAll()
    self.nextFullScan = 0
    self.scans = self.scans + 1 -- also refreshes the cached names
end

function Tracker:IsTracked(abilityId, name)
    return self.byId[abilityId] ~= nil or self.byName[Normal(name)] ~= nil
end

-- Keeps whichever copy of a buff lasts longest.
local function Keep(found, keys, started, ending)
    if not keys then return end
    local permanent = ending <= started
    for _, key in ipairs(keys) do
        local old = found[key]
        if not old or (not old.permanent and (permanent or ending > old.ending)) then
            found[key] = { started = started, ending = ending, permanent = permanent }
        end
    end
end

function Tracker:Scan(unitTag)
    local found = {}
    for i = 1, GetNumBuffs(unitTag) do
        local name, started, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(unitTag, i)
        Keep(found, self.byId[abilityId], started, ending)
        Keep(found, self.byName[Normal(name)], started, ending)
    end
    self.units[unitTag] = found
end

-- Returns fraction left, seconds left, permanent. Nil when the buff is missing.
function Tracker:Get(unitTag, key, now)
    local buff = self.units[unitTag] and self.units[unitTag][key]
    if not buff then return nil end
    if buff.permanent then return 1, nil, true end
    local left = buff.ending - now
    if left <= 0 then return nil end
    return math.min(1, left / (buff.ending - buff.started)), left, false
end

function Tracker:Update(tags, now)
    local full = now >= (self.nextFullScan or 0)
    if full then
        self.nextFullScan = now + FULL_SCAN_SECONDS
        self.units = {}
        self.scans = self.scans + 1
    end
    for _, tag in ipairs(tags) do
        if full or self.dirty[tag] or not self.units[tag] then self:Scan(tag) end
    end
    self.dirty = {}
end

function Tracker:Start()
    local function OnEffect(_, _, _, effectName, unitTag, _, _, _, _, _, _, _, _, _, _, abilityId)
        if not self.dirty[unitTag] and self:IsTracked(abilityId, effectName) then
            self.dirty[unitTag] = true
        end
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Group", EVENT_EFFECT_CHANGED, OnEffect)
    EVENT_MANAGER:AddFilterForEvent(EVENT_NAME .. "Group", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Self", EVENT_EFFECT_CHANGED, OnEffect)
    EVENT_MANAGER:AddFilterForEvent(EVENT_NAME .. "Self", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")

    local function MarkAll() self:MarkAll() end
    for _, event in ipairs({ EVENT_GROUP_UPDATE, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT,
        EVENT_GROUP_MEMBER_CONNECTED_STATUS, EVENT_PLAYER_ACTIVATED, EVENT_UNIT_DEATH_STATE_CHANGED }) do
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, event, MarkAll)
    end
end
