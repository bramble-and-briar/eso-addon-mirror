--[[
    Tech - Synergy.lua
    ------------------------------------------------------------------
    Synergy Priority: when several synergies are in range at once, the
    one higher in your list is offered first, so a heal synergy can no
    longer cover the Nova (Supernova / Gravity Crush) or Fulminating Rune
    (Runebreak) prompt you wanted.

    How it works (standard game API, no button presses are faked)
      * The game picks the synergy prompt by priority. Tech sets a
        priority for every listed synergy ID with
        SetSynergyPriorityOverride(synergyAbilityId, priority), following
        your order (Settings > "Tech: Synergy Priority", saved in
        TechSavedVars.synergy.order as entry keys).
      * The game chooses the HIGHER value first (other add-ons such as
        Satiated Hunger lower a synergy by giving it a small value). Your
        list gets 1000 + 10 per place from the bottom, which sits above
        the game's defaults, so listed synergies always beat unlisted ones.
      * Safety checks, because the exact default scale is not documented:
          - the value read back after setting it must match; if the game
            limits the range, Tech switches to a compact 1..N scale;
          - when two listed synergies are offered together, Tech checks
            which one the game shows. After 3 consistent sightings that
            show the game prefers LOWER values, the order is mirrored once
            and remembered (synergy.lowFirst).
      * Re-applied on load and after every zone change. Turning the
        feature off clears only the overrides Tech set, so other add-ons'
        overrides are left alone.
      * Synergy IDs the game reports that are not in AbilityData are
        recognised by their icon (language independent) and remembered in
        synergy.learned, so new ranks / variants still follow your order.

    /tech synergies prints the synergies in range with their IDs.
]]

local Tech = Tech
Tech.Synergy = Tech.Synergy or {}
local Syn = Tech.Synergy

local EM = EVENT_MANAGER
local NS = Tech.name .. "Synergy"

local TOP_VALUE  = 1000  -- value of the lowest listed synergy (see notes)
local STEP       = 10    -- gap between neighbours in your list
local LEARN_MAX  = 200   -- cap on remembered extra IDs
local CONFIRM_AT = 3     -- consistent sightings before mirroring the order

local applied = {}       -- [synergyAbilityId] = value Tech set
local compact = false    -- the game rejected large values: use 1..N
local evidence = { agree = 0, disagree = 0 } -- sightings vs. the current setting
local nameCache = {}
local L

local function Cfg()
    return Tech.sv.synergy
end

local function IsActive()
    local sv = Tech.sv
    return sv ~= nil and sv.enabled and sv.synergy.enabled
end

----------------------------------------------------------------------
-- Saved order: unknown keys dropped, new synergies inserted at their
-- default position, duplicates removed.
----------------------------------------------------------------------
local function NormalizeOrder(order)
    local data = Tech.Data
    local clean, seen = {}, {}
    if type(order) == "table" then
        for i = 1, #order do
            local key = order[i]
            if data.SYNERGIES[key] and not seen[key] then
                seen[key] = true
                clean[#clean + 1] = key
            end
        end
    end
    local defaults = data.SYNERGY_ORDER
    for i = 1, #defaults do
        local key = defaults[i]
        if not seen[key] then
            seen[key] = true
            table.insert(clean, math.min(i, #clean + 1), key)
        end
    end
    return clean
end

function Syn.GetOrder()
    local cfg = Cfg()
    if type(cfg.order) ~= "table" or #cfg.order ~= #Tech.Data.SYNERGY_ORDER then
        cfg.order = NormalizeOrder(cfg.order)
    end
    return cfg.order
end

----------------------------------------------------------------------
-- Applying the overrides
----------------------------------------------------------------------
local function ClearOurs()
    for id in pairs(applied) do
        ClearSynergyPriorityOverride(id)
    end
    ZO_ClearTable(applied)
end

-- rank 1 = top of the list, count = list length.
local function ValueFor(rank, count)
    local fromBottom = count - rank -- 0 for the last entry
    local value
    if compact then
        value = fromBottom + 1
    else
        value = TOP_VALUE + fromBottom * STEP
    end
    if Cfg().lowFirst then
        -- Lower wins: mirror the list (top gets the smallest value).
        if compact then
            return rank
        end
        return -value
    end
    return value
end

local function SetOne(id, value)
    SetSynergyPriorityOverride(id, value)
    applied[id] = value
end

local function ApplyOrder()
    local cfg = Cfg()
    local data = Tech.Data
    local order = Syn.GetOrder()
    local count = #order
    local rankOf = {}
    for rank = 1, count do
        local key = order[rank]
        rankOf[key] = rank
        local value = ValueFor(rank, count)
        for id in pairs(data.SYNERGIES[key].ids) do
            SetOne(id, value)
        end
    end
    for id, key in pairs(cfg.learned) do
        if rankOf[key] then
            SetOne(id, ValueFor(rankOf[key], count))
        end
    end
    return order
end

local function ApplyNow()
    ClearOurs()
    if not IsActive() then
        return
    end
    local order = ApplyOrder()
    -- Read one value back: a game that limits the range would store a
    -- different number. Then fall back to the compact 1..N scale once.
    if not compact and #order > 0 then
        local topId = Tech.Data.SYNERGIES[order[1]].nameId
        local want = applied[topId]
        local got = want and GetSynergyPriorityOverride(topId)
        if want and got ~= want then
            compact = true
            ClearOurs()
            ApplyOrder()
        end
    end
end

-- Re-applies everything (load, zone change, any settings change). Runs
-- guarded: a problem is reported once in chat and never breaks loading.
function Syn.Apply()
    if not Tech.sv then
        return
    end
    Tech.RunGuarded("Tech synergy priority", ApplyNow)
end

----------------------------------------------------------------------
-- Live checks while synergies are offered
----------------------------------------------------------------------
local function CountLearned()
    local n = 0
    for _ in pairs(Cfg().learned) do
        n = n + 1
    end
    return n
end

-- Remembers listed synergies whose ID is new, recognised by icon.
local function LearnNewIds(count)
    local cfg = Cfg()
    local learnedAny = false
    for i = 1, count do
        local _, icon, _, _, id = GetSynergyInfoAtIndex(i)
        if id and id ~= 0 and not L.synergyById[id] and not cfg.learned[id] then
            local key = L.synergyByIcon[Tech.Data.IconKey(icon) or ""]
            if key and CountLearned() < LEARN_MAX then
                cfg.learned[id] = key
                learnedAny = true
            end
        end
    end
    return learnedAny
end

-- Which listed synergy does the game show when two or more are usable?
-- If it is the one with Tech's highest value, the game prefers high
-- values (as expected); the lowest value means it prefers low ones.
local function CheckDirection(count)
    local cfg = Cfg()
    if cfg.directionChecked or count < 2 then
        return
    end
    local hasSynergy, curName, curIcon = GetCurrentSynergyInfo()
    if not hasSynergy then
        return
    end
    local curValue, minValue, maxValue, usable = nil, nil, nil, 0
    for i = 1, count do
        local name, icon, _, _, id, canBeUsed = GetSynergyInfoAtIndex(i)
        local value = id and applied[id]
        if value and canBeUsed then
            usable = usable + 1
            minValue = math.min(minValue or value, value)
            maxValue = math.max(maxValue or value, value)
            if name == curName and icon == curIcon then
                curValue = value
            end
        end
    end
    if usable < 2 or not curValue or minValue == maxValue then
        return
    end
    -- Values are mirrored while lowFirst is on, so compare to the side
    -- the current setting expects to win.
    local expected = cfg.lowFirst and minValue or maxValue
    local opposite = cfg.lowFirst and maxValue or minValue
    if curValue == expected then
        evidence.agree = evidence.agree + 1
    elseif curValue == opposite then
        evidence.disagree = evidence.disagree + 1
    end
    if evidence.agree >= CONFIRM_AT and evidence.disagree == 0 then
        cfg.directionChecked = true
    elseif evidence.disagree >= CONFIRM_AT and evidence.agree == 0 then
        cfg.lowFirst = not cfg.lowFirst
        cfg.directionChecked = true
        Syn.Apply()
        Tech.Print("Synergy priority: the game uses the opposite priority order, so your list was re-applied to match.")
    end
end

local function CheckOffered()
    local count = GetNumberOfAvailableSynergies() or 0
    if count == 0 then
        return
    end
    if LearnNewIds(count) then
        ApplyNow()
    end
    CheckDirection(count)
end

local function OnSynergyChanged()
    if IsActive() then
        Tech.RunGuarded("Tech synergy priority", CheckOffered)
    end
end

----------------------------------------------------------------------
-- Names, editing and status (used by Settings.lua)
----------------------------------------------------------------------
local function CleanName(name)
    if not name or name == "" then
        return nil
    end
    return zo_strformat("<<1>>", name)
end

-- Fallback when an ID has no name: "SPINAL_SURGE" -> "Spinal Surge".
local function KeyName(key)
    return (key:lower():gsub("_", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end))
end

-- "Supernova" and the skill that creates it, in the game's language.
function Syn.GetNames(key)
    local cached = nameCache[key]
    if not cached then
        local entry = Tech.Data.SYNERGIES[key]
        local name = CleanName(GetAbilityName(entry.nameId)) or KeyName(key)
        local source = entry.sourceId and CleanName(GetAbilityName(entry.sourceId))
        if source == name then
            source = nil
        end
        cached = { name = name, source = source }
        nameCache[key] = cached
    end
    return cached.name, cached.source
end

-- Moves the synergy at position "from" to position "to".
function Syn.Move(from, to)
    local order = Syn.GetOrder()
    if from == to or not order[from] or to < 1 or to > #order then
        return
    end
    local key = table.remove(order, from)
    table.insert(order, to, key)
    Syn.Apply()
end

function Syn.ResetOrder()
    Cfg().order = NormalizeOrder(nil)
    Syn.Apply()
end

function Syn.SetEnabled(on)
    Cfg().enabled = on and true or false
    Syn.Apply()
end

function Syn.GetStatusText()
    if not IsActive() then
        return "Off: the game's own synergy order is used."
    end
    local ids = 0
    for _ in pairs(applied) do
        ids = ids + 1
    end
    local learned = CountLearned()
    local text = string.format("On: %d synergy IDs follow your order", ids)
    if learned > 0 then
        text = text .. string.format(" (%d recognised in game)", learned)
    end
    return text .. "."
end

-- /tech synergies: what is in range right now.
function Syn.PrintAvailable()
    local count = GetNumberOfAvailableSynergies() or 0
    if count == 0 then
        Tech.Print("No synergy in range. Stand in one and try again.")
        return
    end
    local _, curName = GetCurrentSynergyInfo()
    for i = 1, count do
        local name, _, _, priority, id, canBeUsed = GetSynergyInfoAtIndex(i)
        local key = L.synergyById[id] or Cfg().learned[id]
        Tech.Print(string.format("%s%s  ID %d  game priority %s  Tech %s%s%s",
            (name == curName) and "> " or "  ",
            CleanName(name) or "?", id or 0, tostring(priority),
            tostring(applied[id] or "-"),
            key and ("  [" .. key .. "]") or "  [not listed]",
            canBeUsed and "" or "  (can't use now)"))
    end
end

function Syn.Initialize()
    L = Tech.lookups
    local cfg = Cfg()
    if type(cfg.learned) ~= "table" then
        cfg.learned = {}
    end
    -- Learned IDs for entries that no longer exist are dropped.
    for id, key in pairs(cfg.learned) do
        if not Tech.Data.SYNERGIES[key] or L.synergyById[id] then
            cfg.learned[id] = nil
        end
    end
    cfg.order = NormalizeOrder(cfg.order)
    EM:RegisterForEvent(NS, EVENT_SYNERGY_ABILITY_CHANGED, Tech.Guard("Tech synergy priority", OnSynergyChanged))
    Syn.Apply()
end
