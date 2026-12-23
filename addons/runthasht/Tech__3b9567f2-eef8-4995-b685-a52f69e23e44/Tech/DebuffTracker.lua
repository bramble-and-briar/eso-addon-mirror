--[[
    Tech - DebuffTracker.lua
    ------------------------------------------------------------------
    Major debuffs on your current target and on you: Major Breach,
    Vulnerability, Defile, Maim, Cowardice and Brittle (Data.MAJOR_DEBUFFS).

    Matching (never by name, so it works in every game language)
      1. abilityId in the generated ID lists (every known skill and set
         that applies the debuff);
      2. otherwise the effect's icon file, for IDs added in later patches.
         Icon paths are the same in every language. Results are cached per
         icon, so this costs one table lookup after the first time.

    Tracking
      * Two EVENT_EFFECT_CHANGED listeners, filtered to the unit tags
        "reticleover" (your target) and "player" (you).
      * Each effect slot is tracked on its own, so two sources of Major
        Breach on one target do not cut each other short; a debuff shows
        the longest remaining time.
      * When your target changes, its debuffs are read again with
        GetUnitBuffInfo (effect events only report changes).

    Display: two icon rows, "TARGET" and "YOU". Each tile is the debuff's
    own icon with a coloured border and its countdown drawn over the
    middle of the icon (IconTile.lua). No bars.
]]

local Tech = Tech
Tech.Debuffs = Tech.Debuffs or {}
local Debuffs = Tech.Debuffs

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local NS          = Tech.name .. "Debuff"
local UNITS       = { "reticleover", "player" }
local ROW_LABELS  = { reticleover = "TARGET", player = "YOU" }
local ROW_COLORS  = { reticleover = { 0.4, 0.9, 0.5 }, player = { 1, 0.4, 0.4 } }

local slots = { reticleover = {}, player = {} } -- [unit][effectSlot] = { key, endTime, total }
local iconCache = {}       -- [iconName] = debuff key or false
local regs = {}
local active = false
local win = { rows = {} }
local L
local numKeys = 0

local function Now()
    return GetFrameTimeSeconds()
end

-- Slot entries are reused: changing target in a big fight happens many
-- times a minute, and each change re-reads every debuff on the target.
local entryPool = {}
local POOL_MAX = 40

local function TakeEntry()
    local n = #entryPool
    if n > 0 then
        local entry = entryPool[n]
        entryPool[n] = nil
        return entry
    end
    return {}
end

local function ReleaseEntry(entry)
    if #entryPool < POOL_MAX then
        entry.key, entry.endTime, entry.total = nil, nil, nil
        entryPool[#entryPool + 1] = entry
    end
end

local function ReleaseSlots(unitSlots)
    for slot, entry in pairs(unitSlots) do
        unitSlots[slot] = nil
        ReleaseEntry(entry)
    end
end

local function IsUnitEnabled(unit)
    local cfg = Tech.sv.debuffs
    if unit == "player" then
        return cfg.showSelf
    end
    return cfg.showTarget
end

local function IsDebuffEnabled(key)
    local items = Tech.sv.debuffs.items
    local cfg = items and items[key]
    return cfg == nil or cfg.enabled ~= false
end

-- abilityId first, icon second.
local function MatchDebuff(abilityId, iconName)
    local key = L.debuffById[abilityId]
    if key then
        return key
    end
    if not iconName or iconName == "" then
        return nil
    end
    local cached = iconCache[iconName]
    if cached == nil then
        cached = L.debuffByIcon[Tech.Data.IconKey(iconName)] or false
        iconCache[iconName] = cached
    end
    return cached or nil
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
-- Reads every effect on a unit (target change, zone change, reload).
local function ScanUnit(unit)
    local unitSlots = slots[unit]
    ReleaseSlots(unitSlots)
    if not active or not IsUnitEnabled(unit) or not DoesUnitExist(unit) then
        return
    end
    for i = 1, GetNumBuffs(unit) do
        local _, timeStarted, timeEnding, buffSlot, _, iconFilename, _, _, _, _, abilityId = GetUnitBuffInfo(unit, i)
        local key = MatchDebuff(abilityId, iconFilename)
        if key then
            local entry = unitSlots[buffSlot] or TakeEntry()
            entry.key = key
            entry.endTime = (timeEnding > timeStarted) and timeEnding or nil
            entry.total = entry.endTime and (timeEnding - timeStarted) or nil
            unitSlots[buffSlot] = entry
        end
    end
end

local function OnEffectChanged(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
                               stackCount, iconName, deprecatedBuffType, effectType, abilityType,
                               statusEffectType, unitName, unitId, abilityId)
    local unitSlots = slots[unitTag]
    if not unitSlots then
        return
    end
    if changeType == EFFECT_RESULT_FADED then
        local old = unitSlots[effectSlot]
        if old then
            unitSlots[effectSlot] = nil
            ReleaseEntry(old)
            Tech.UI.RequestUpdate()
        end
        return
    end
    if changeType == EFFECT_RESULT_FULL_REFRESH then
        ScanUnit(unitTag)
        Tech.UI.RequestUpdate()
        return
    end
    -- GAINED, UPDATED and TRANSFER (moved onto this unit)
    local key = MatchDebuff(abilityId, iconName)
    if not key then
        return
    end
    local entry = unitSlots[effectSlot]
    if not entry then
        entry = TakeEntry()
        unitSlots[effectSlot] = entry
    end
    entry.key = key
    -- endTime equal to beginTime means no timer (a permanent effect).
    entry.endTime = ((endTime or 0) > (beginTime or 0)) and endTime or nil
    -- Full length, for the border fade. A refresh (UPDATED) brings new
    -- times, so a refreshed debuff turns green again.
    entry.total = entry.endTime and (endTime - beginTime) or nil
    Tech.UI.RequestUpdate()
end

local function OnTargetChanged()
    ScanUnit("reticleover")
    Tech.UI.RequestUpdate()
end

local function Listen(name, event, callback, filterType, filterValue)
    EM:RegisterForEvent(name, event, Tech.Guard("Tech debuff tracker", callback))
    if filterType then
        EM:AddFilterForEvent(name, event, filterType, filterValue)
    end
    regs[#regs + 1] = name
    regs[#regs + 1] = event
end

local function UnlistenAll()
    for i = 1, #regs, 2 do
        EM:UnregisterForEvent(regs[i], regs[i + 1])
    end
    ZO_ClearNumericallyIndexedTable(regs)
end

-- Called by Core.RefreshActivation. force re-registers (a row was switched
-- on or off in the settings).
function Debuffs.SetActive(on, force)
    on = on and true or false
    if on == active and not force then
        return
    end
    UnlistenAll()
    active = on
    if on then
        if IsUnitEnabled("reticleover") then
            Listen(NS .. "T", EVENT_EFFECT_CHANGED, OnEffectChanged, REGISTER_FILTER_UNIT_TAG, "reticleover")
            Listen(NS .. "Target", EVENT_RETICLE_TARGET_CHANGED, OnTargetChanged)
        end
        if IsUnitEnabled("player") then
            Listen(NS .. "P", EVENT_EFFECT_CHANGED, OnEffectChanged, REGISTER_FILTER_UNIT_TAG, "player")
        end
        -- The game asks for a full re-read now and then (e.g. after a
        -- resurrect); effect events alone would miss changes.
        Listen(NS .. "Full", EVENT_EFFECTS_FULL_UPDATE, Debuffs.Reset)
    end
    for i = 1, #UNITS do
        ScanUnit(UNITS[i])
    end
    Tech.UI.RequestUpdate()
end

function Debuffs.RefreshRegistrations()
    if active then
        Debuffs.SetActive(true, true)
    end
end

function Debuffs.GetListenerCount()
    return #regs / 2
end

function Debuffs.Reset()
    for i = 1, #UNITS do
        ScanUnit(UNITS[i])
    end
    Tech.UI.RequestUpdate()
end

----------------------------------------------------------------------
-- Window: a label and up to one tile per debuff type in each row
----------------------------------------------------------------------
local Tile = Tech.IconTile

local function CreateWindow()
    local frame = Tech.UI.CreateFrame("debuffs", "Major debuffs", "TechDebuffsWindow")
    win.frame = frame
    win.tlw = frame.tlw
    numKeys = #Tech.Data.DEBUFF_ORDER
    for r = 1, #UNITS do
        local unit = UNITS[r]
        local row = { unit = unit, tiles = {} }
        local label = WM:CreateControl("$(parent)Label" .. r, win.tlw, CT_LABEL)
        label:SetText(ROW_LABELS[unit])
        local c = ROW_COLORS[unit]
        label:SetColor(c[1], c[2], c[3], 1)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        row.label = label
        for t = 1, numKeys do
            row.tiles[t] = Tile.Create(win.tlw, "$(parent)Tile" .. r .. "_" .. t)
        end
        win.rows[r] = row
    end
end

function Debuffs.ApplyLayout()
    if not win.tlw then
        return
    end
    local cfg = Tech.sv.debuffs
    local s = cfg.scale or 1
    local size = math.max(16, zo_round(cfg.iconSize * s))
    local spacing = zo_round(cfg.spacing * s)
    local fontSize = math.max(8, zo_round(cfg.fontSize * s))
    local labelWidth = zo_round(fontSize * 4.6)
    local labelFont = string.format(Tech.UI.FONT_BAR, fontSize)

    local width = labelWidth + spacing + numKeys * size + (numKeys - 1) * spacing
    win.tlw:SetDimensions(width, #UNITS * size + (#UNITS - 1) * spacing * 2)
    win.tlw:ClearAnchors()
    win.tlw:SetAnchor(CENTER, GuiRoot, CENTER, cfg.offsetX, cfg.offsetY)

    for r = 1, #win.rows do
        local row = win.rows[r]
        local y = (r - 1) * (size + spacing * 2)
        row.label:ClearAnchors()
        row.label:SetAnchor(TOPLEFT, win.tlw, TOPLEFT, 0, y)
        row.label:SetDimensions(labelWidth, size)
        row.label:SetFont(labelFont)
        for t = 1, numKeys do
            local tile = row.tiles[t]
            tile.control:ClearAnchors()
            tile.control:SetAnchor(TOPLEFT, win.tlw, TOPLEFT, labelWidth + spacing + (t - 1) * (size + spacing), y)
            Tile.Layout(tile, size, fontSize)
        end
    end
end

----------------------------------------------------------------------
-- Drawing
----------------------------------------------------------------------
local remaining = {}       -- [key] = seconds left (or math.huge), reused
local totals = {}          -- [key] = full length of that debuff, reused

-- The border fades green -> orange -> red with the time left (Settings:
-- "Debuff border shows time left"); otherwise, and for a debuff without a
-- timer, it is the debuff's own colour.
local function DrawTile(tile, key, left, total)
    local debuff = Tech.Data.MAJOR_DEBUFFS[key]
    Tile.SetIcon(tile, debuff.icon)
    Tile.SetDimmed(tile, false)
    local c = Tech.sv.debuffs.timeColors and Tile.TimeLeftColor(left, total)
    if c then
        Tile.SetBorderColor(tile, c[1], c[2], c[3])
    else
        Tile.SetBorderColor(tile, debuff.r, debuff.g, debuff.b)
    end
    Tile.SetTime(tile, Tile.FormatTime(left)) -- "" for a debuff with no timer
    Tile.Show(tile)
end

local function HideTiles(row, from)
    for t = from, numKeys do
        Tile.Hide(row.tiles[t])
    end
end

local SAMPLES = {
    reticleover = { BREACH = 6.2, VULNERABILITY = 3.1, DEFILE = 8.4 },
    player      = { MAIM = 2.4, DEFILE = 5.5 },
}
local SAMPLE_TOTAL = 10    -- sample full length, so the borders show the fade

-- Called by the UI update loop. Returns true while a timer is running.
function Debuffs.Update(now)
    if not win.tlw then
        return false
    end
    local cfg = Tech.sv.debuffs
    local order = Tech.Data.DEBUFF_ORDER
    local layout = Tech.IsLayoutMode() or Tech.state.preview
    local busy = false

    for r = 1, #win.rows do
        local row = win.rows[r]
        local unit = row.unit
        local shown = 0
        if cfg.enabled and IsUnitEnabled(unit) then
            ZO_ClearTable(remaining)
            ZO_ClearTable(totals)
            local real = false
            if active and Tech.sv.enabled then
                for slot, entry in pairs(slots[unit]) do
                    local left
                    if entry.endTime then
                        left = entry.endTime - now
                    else
                        left = math.huge
                    end
                    if left > 0 then
                        if IsDebuffEnabled(entry.key) and (remaining[entry.key] or 0) < left then
                            remaining[entry.key] = left
                            totals[entry.key] = entry.total
                            real = true
                        end
                    else
                        slots[unit][slot] = nil -- expired without a fade event
                        ReleaseEntry(entry)
                    end
                end
            end
            if not real and layout then
                for key, left in pairs(SAMPLES[unit]) do
                    if IsDebuffEnabled(key) then
                        remaining[key] = left
                        totals[key] = SAMPLE_TOTAL
                    end
                end
            end
            for i = 1, #order do
                local key = order[i]
                local left = remaining[key]
                if left then
                    shown = shown + 1
                    DrawTile(row.tiles[shown], key, left, totals[key])
                    if real and left ~= math.huge then
                        busy = true
                    end
                end
            end
        end
        HideTiles(row, shown + 1)
        -- The row label shows while the row has tiles, or while positioning.
        local showLabel = shown > 0 or (layout and cfg.enabled and IsUnitEnabled(unit))
        row.label:SetHidden(not showLabel)
    end
    return busy
end

function Debuffs.Initialize()
    L = Tech.lookups
    CreateWindow()
end
