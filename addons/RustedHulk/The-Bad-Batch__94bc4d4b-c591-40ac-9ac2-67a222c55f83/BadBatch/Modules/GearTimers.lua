--[[
    Gear Timers
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    One row on screen for each set you wear that has a cooldown or a timed buff:
      * Red line: the cooldown, fills left to right.
      * Gold line and check: ready.
      * Green line: a buff on you, shrinks right to left. A set with both
        shows the green line above the cooldown line.
      * A set with only a buff (Balorgh) shows only while the buff is on.
    Show setting: Bars only (default), Bars and numbers, Numbers only.

    How it knows:
      * Which sets: the item links of what you wear (both weapon bars).
      * How long the cooldown is: the set's own bonus text ("once every 8
        seconds"), so a patch that changes it needs no update here. English text.
      * When a set goes off: the game has no "set went off" message, so we watch
        your own combat events and the effects on you, and match them to the set
        by name, or by the ids in KNOWN.
      * How long a buff lasts: the start and end time the game sends with it.

    GUESS: every set's proc reaches add-ons on PS5 under a name like the set's.
    Test builds have a "Test" page that lists what was seen and what wasn't.

    Nothing here makes tables or strings while it runs (add-on memory).
]]

local ADDON_NAME = "BadBatch_GearTimers"

GearTimers = GearTimers or {}
local GT = GearTimers

GT.name        = ADDON_NAME
GT.displayName = "Gear Timers"
GT.version     = "1.8.7"

local SV_VERSION = 1

GT.defaults = {
    enabled  = true,
    show     = "bars",   -- "bars", "both" or "numbers"
    rows     = "always", -- "always" (every worn set keeps its row) or "auto" (buff-only rows leave with their buff)
    sort     = "gear",   -- "gear" (never moves) or "ready" (ready first)
    buffOnly = true,     -- sets with no cooldown
    grow     = "up",     -- new rows go "up" or "down"
    align    = "right",
    posX     = 98,       -- %: where the aligned edge sits
    posY     = 46,       -- %: bottom edge when rows go up, top edge when they go down
    width    = 100,      -- % of BASE_W, MIN_WIDTH to 200
    scale    = 100,      -- %
    pvpOnly  = true,
    off      = {},       -- [set key] = true: switched off by the player
    buffs    = {},       -- [set key] = seconds: buffs seen on you
}

-- Extra ability ids for sets whose proc may carry another name.
local KNOWN = {
    ["rallying cry"]  = { 166731 },
    ["rush of agony"] = { 160184 },
}
-- Sets a single timer can't describe (a cooldown per enemy, or a buff that is
-- refreshed on others all the time).
local SKIP = { ["plaguebreak"] = true, ["robes of transmutation"] = true }

-- "Effect ended" combat result. Not in the game's documented list any more, so
-- the number other add-ons know it by (2250) is the fallback.
local RESULT_FADED = rawget(_G, "ACTION_RESULT_EFFECT_FADED") or 2250

-- "Effect with a duration started" combat result (hit value = milliseconds).
local RESULT_TIMED = rawget(_G, "ACTION_RESULT_EFFECT_GAINED_DURATION") or 2245

local MIN_COOLDOWN = 2      -- shorter cooldowns are not worth a row
local MAX_BUFF     = 180    -- longer than this is not a proc
local SWAP_QUIET   = 0.4    -- seconds after a weapon swap or gear change when a set switching on is not a proc
local PREVIEW_SECONDS = 20
local TICK_MS      = 50
local WORN_CHECK_MS = 2000

local BASE_W = 440
local ROW_H, ROW_NUM_H, ROW_GAP = 52, 32, 3
local PAD = 10
local LINE_H = 4
local SLOT_W = 36
local MIN_WIDTH = 50
local FONT_NAME, FONT_NAME_S = "ZoFontGamepad22", "ZoFontGamepad18" -- small when a name does not fit
local MAX_SHOWN = 8

local wm = WINDOW_MANAGER
local TEX_WHITE = "BadBatch/textures/bb_white.dds"
local TEX_CHECK = "BadBatch/textures/bb_check.dds"
local TEX_ICON  = "BadBatch/textures/bb_timer.dds"

local function Now() return GetFrameTimeSeconds() end
local function Paint(c, col) c:SetColor(col[1], col[2], col[3], col[4] or 1) end

---------------------------------------------------------------------------
-- Names and bonus texts
---------------------------------------------------------------------------

local function CleanName(name)
    name = tostring(name or ""):gsub("%^.*$", "")
    return name
end

-- "Perfected Rallying Cry" and "Rallying Cry" are the same row.
local function Key(name)
    local k = zo_strlower(CleanName(name)):gsub("^perfected ", ""):gsub("’", "'")
    return k
end

local function PlainText(text)
    return zo_strlower((tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")))
end

local COOLDOWN_PATTERNS = {
    "once every ([%d%.]+) second",
    "([%d%.]+) second cooldown",
    "cooldown of ([%d%.]+) second",
}

-- Seconds, or nil. "Once every 8 seconds per enemy" is not one cooldown.
function GT.CooldownFrom(text)
    text = PlainText(text)
    local found
    for _, pattern in ipairs(COOLDOWN_PATTERNS) do
        local from = 1
        while true do
            local a, b, n = text:find(pattern, from)
            if not a then break end
            local after = text:sub(b + 1, b + 24)
            if not after:find("per ", 1, true) and not after:find("same ", 1, true) then found = tonumber(n) or found end
            from = b + 1
        end
        if found then break end
    end
    if found and found >= MIN_COOLDOWN then return found end
    return nil
end

local function HasTime(text)
    return PlainText(text):find("%d second") ~= nil
end

local function StripColors(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Every length a bonus text gives ("for 5 seconds"), without the "every N seconds" ones.
function GT.TimesFrom(text, into)
    text = StripColors(text)
    local from = 1
    while true do
        local a, b, n = text:find("([%d%.]+) second", from)
        if not a then break end
        local before = zo_strlower(text:sub(math.max(a - 6, 1), a - 1))
        n = tonumber(n)
        if n and n >= 1 and before ~= "every " then into[#into + 1] = n end
        from = b + 1
    end
    return into
end

-- Is the effect called by name in the text, as whole words? Case counts, so
-- "Bleed" is not found in "bleed damage".
local function TextNames(text, name)
    if #name < 4 then return false end
    local a, b = text:find(name, 1, true)
    if not a then return false end
    return not text:sub(a - 1, a - 1):find("%a") and not text:sub(b + 1, b + 1):find("%a")
end

-- An ability belongs to a set if the names are the same, or one holds the other
-- ("Martial Knowledge" / "Way of Martial Knowledge").
local function NamesMatch(abilityKey, setKey)
    if abilityKey == setKey then return true end
    local short, long = abilityKey, setKey
    if #short > #long then short, long = long, short end
    if #short < 5 or #short < #long * 0.6 then return false end
    return long:find(short, 1, true) ~= nil
end

---------------------------------------------------------------------------
-- What you wear
---------------------------------------------------------------------------

local BODY  = { "EQUIP_SLOT_HEAD", "EQUIP_SLOT_SHOULDERS", "EQUIP_SLOT_CHEST", "EQUIP_SLOT_HAND", "EQUIP_SLOT_WAIST",
                "EQUIP_SLOT_LEGS", "EQUIP_SLOT_FEET", "EQUIP_SLOT_NECK", "EQUIP_SLOT_RING1", "EQUIP_SLOT_RING2" }
local FRONT = { "EQUIP_SLOT_MAIN_HAND", "EQUIP_SLOT_OFF_HAND" }
local BACK  = { "EQUIP_SLOT_BACKUP_MAIN", "EQUIP_SLOT_BACKUP_OFF" }

local ALL_SLOTS = { BODY, FRONT, BACK }

GT.wornIds = {}   -- [slot name] = item id when last read
GT.sets    = {}   -- worn sets with a timer, in gear order
GT.byKey   = {}   -- [key] = set; kept after you take it off, so timers survive a swap
GT.match   = {}   -- [abilityId] = set key, or false (checked, not a set)
GT.named   = {}   -- [abilityId] = list of worn sets whose text names this effect, or false
GT.unknown = {}   -- test page: [abilityId] = name of effects on you that match no set
GT.unknownCount = 0
GT.otherHits = {} -- test page: the same for your combat events
GT.otherCount = 0

local function CountSlots(found, order, slots, front, back)
    for _, slotName in ipairs(slots) do
        local slot = _G[slotName]
        local link = slot and GetItemLink(BAG_WORN, slot) or ""
        if link and link ~= "" then
            local has, name, numBonuses = GetItemLinkSetInfo(link, false)
            if has then
                local key = Key(name)
                local s = found[key]
                if not s then
                    s = { key = key, name = CleanName(name):gsub("^Perfected ", ""), link = link, bonuses = 0, front = 0, back = 0 }
                    found[key] = s
                    order[#order + 1] = s
                end
                if (numBonuses or 0) > s.bonuses then s.bonuses, s.link = numBonuses, link end
                local weight = (GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND) and 2 or 1
                if front then s.front = s.front + weight end
                if back then s.back = s.back + weight end
            end
        end
    end
end

function GT:ScanGear()
    self:WornDiffers() -- remember what is being read now
    local found, order = {}, {}
    CountSlots(found, order, BODY, true, true)
    CountSlots(found, order, FRONT, true, false)
    CountSlots(found, order, BACK, false, true)

    -- Jorvuld's Guidance makes Major and Minor buffs last 40% longer.
    local jorvuld = found["jorvuld's guidance"]
    self.longer = jorvuld ~= nil and math.max(jorvuld.front, jorvuld.back) >= 5

    local list = {}
    for _, s in ipairs(order) do
        local pieces = math.max(s.front, s.back)
        local cooldown, timed, need = nil, false, 0
        local words, times = "", {}
        for i = 1, s.bonuses do
            local required, text = GetItemLinkSetBonusInfo(s.link, false, i)
            if required and required <= pieces then
                local cd = GT.CooldownFrom(text)
                if cd then cooldown, need = cd, required end
                if HasTime(text) then
                    words = words .. " " .. StripColors(text)
                    GT.TimesFrom(text, times)
                    timed = true; if not cd then need = math.max(need, required) end end
            end
        end
        if (cooldown or timed) and not SKIP[s.key] then
            local e = self.byKey[s.key]
            if not e then
                e = { key = s.key, seen = 0, start = 0, ready = 0, buffStart = 0, buffEnd = 0 }
                self.byKey[s.key] = e
            end
            e.name = s.name
            e.cooldown = cooldown
            e.words, e.times = words, times
            -- worn on one bar only: swapping switches the set on and off
            e.oneBar = (s.front >= need) ~= (s.back >= need)
            list[#list + 1] = e
        end
    end
    self.sets = list

    -- Names must be checked again: a different set may match now.
    self.match, self.named, self.unknown, self.unknownCount = {}, {}, {}, 0
    self.otherHits, self.otherCount = {}, 0
    for _, e in ipairs(list) do
        for _, id in ipairs(KNOWN[e.key] or {}) do self.match[id] = e.key end
    end
    self.quietUntil = Now() + 2
    self.gearVersion = (self.gearVersion or 0) + 1
    self:ReadBuffs()
    self:ListenCombat()
    self:BuildSetOptions()
    self.dirty = true
end

-- Safety net: whatever way the gear changed (Armory Station, loadouts), compare
-- the worn items with the ones last read. Returns true if any slot differs.
function GT:WornDiffers()
    local worn, changed = self.wornIds, false
    for _, slots in ipairs(ALL_SLOTS) do
        for _, slotName in ipairs(slots) do
            local slot = _G[slotName]
            local id = slot and GetItemInstanceId(BAG_WORN, slot) or 0
            if worn[slotName] ~= id then worn[slotName] = id; changed = true end
        end
    end
    return changed
end

function GT:CheckWorn()
    if self:Active() and self:WornDiffers() then self:GearChanged() end
end

-- Gear changes arrive one slot at a time: wait half a second, then read once.
function GT:GearChanged()
    self.quietUntil = Now() + 2
    if self.scanQueued then return end
    self.scanQueued = true
    zo_callLater(function()
        self.scanQueued = false
        self:SafeCall("ScanGear")
    end, 500)
end

---------------------------------------------------------------------------
-- When a set goes off
---------------------------------------------------------------------------

function GT:FindSet(abilityId, name)
    if not name or name == "" then name = GetAbilityName(abilityId, "player") end
    local key = Key(name)
    if key == "" then return false end
    for _, e in ipairs(self.sets) do
        if NamesMatch(key, e.key) then return e.key end
    end
    return false
end

-- The worn set an ability belongs to, or nil. Each id is worked out once.
function GT:SetFor(abilityId, name)
    local key = self.match[abilityId]
    if key == nil then
        key = self:FindSet(abilityId, name)
        self.match[abilityId] = key
    end
    if not key then return nil end
    return self.byKey[key]
end

function GT:TimeFits(e, length)
    for _, t in ipairs(e.times) do
        if math.abs(length - t) <= 0.6 then return true end
        if self.longer and math.abs(length - t * 1.4) <= 0.6 then return true end
    end
    return false
end

-- Many sets give a buff that isn't called after the set: Spell Power Cure gives
-- "Major Courage for 5 seconds". The set's own text says so, so no list is
-- needed: the text must name the effect AND give the same length (a skill's
-- Major Courage usually lasts another time).
function GT:NamedSetFor(abilityId, name, length)
    local list = self.named[abilityId]
    if list == nil then
        if not name or name == "" then name = GetAbilityName(abilityId, "player") end
        name = CleanName(name)
        for _, e in ipairs(self.sets) do
            if TextNames(e.words, name) then
                list = list or {}
                list[#list + 1] = e
            end
        end
        self.named[abilityId] = list or false
    end
    if not list then return nil end
    for _, e in ipairs(list) do
        if self:TimeFits(e, length) then return e end
    end
    return nil
end

-- A set's effect runs from beginTime to endTime. slot = its place in your own
-- buffs, or nil when it is on somebody else.
function GT:StartBuff(e, abilityId, beginTime, endTime, slot)
    e.id, e.how = abilityId, slot and "buff" or "given"
    if endTime >= e.buffEnd or (slot and e.buffSlot == slot) then
        e.buffStart, e.buffEnd, e.buffSlot = beginTime, endTime, slot
    end
    local seconds = zo_round(endTime - beginTime)
    if self.sv.buffs[e.key] ~= seconds then self.sv.buffs[e.key] = seconds end
    if e.cooldown then
        self:Proc(e, beginTime)
    elseif beginTime - (e.lastSeen or -1) > 0.3 then -- the game can tell us twice
        e.lastSeen = beginTime
        e.seen = e.seen + 1
    end
end

function GT:NoteUnknown(abilityId, name, length, where)
    if self.isTest and length > 0 and self.unknownCount < 40 and self.unknown[abilityId] == nil then
        self.unknown[abilityId] = string.format("%s %d s%s", CleanName(name), zo_round(length), where)
        self.unknownCount = self.unknownCount + 1
    end
end

function GT:Proc(e, at)
    if not e.cooldown then return end
    if at < e.ready - 0.25 then return end -- still cooling: a tick of the same proc
    e.start, e.ready = at, at + e.cooldown
    e.seen = e.seen + 1
end

function GT:OnCombat(result, isError, name, abilityId, hitValue)
    if isError or result == RESULT_FADED or result == ACTION_RESULT_ABILITY_ON_COOLDOWN then return end
    local e = self:SetFor(abilityId, name)
    if not e and result == RESULT_TIMED and hitValue and hitValue >= 1000 then
        -- a buff your set gave to you or to anyone else, also outside your group
        local length, now = hitValue / 1000, Now()
        e = self:NamedSetFor(abilityId, name, length)
        if e then
            if now < (self.quietUntil or 0) or (e.oneBar and now < (self.swapUntil or 0)) then return end
            if now + length > e.buffEnd + 0.25 then self:StartBuff(e, abilityId, now, now + length, nil) end
            return
        end
    end
    if not e then
        if self.isTest and self.otherCount < 60 and self.otherHits[abilityId] == nil then
            self.otherHits[abilityId] = CleanName(name)
            self.otherCount = self.otherCount + 1
        end
        return
    end
    e.id, e.how = abilityId, "hit"
    if not e.cooldown then return end
    local now = Now()
    -- Putting a set on, or swapping to the bar that completes it, can look like a proc.
    if now < (self.quietUntil or 0) or (e.oneBar and now < (self.swapUntil or 0)) then return end
    if not IsUnitInCombat("player") then return end
    self:Proc(e, now)
end

function GT:OnEffect(change, slot, name, beginTime, endTime, effectType, abilityId, sourceType)
    if effectType == BUFF_EFFECT_TYPE_DEBUFF then return end
    if sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_NONE then return end
    local length = (endTime or 0) - (beginTime or 0)
    local e = self:SetFor(abilityId, name) or (length >= 1 and self:NamedSetFor(abilityId, name, length)) or nil
    if change == EFFECT_RESULT_FADED then
        -- a fading effect may come without its times, so look for its slot
        for _, set in ipairs(self.sets) do
            if set.buffSlot == slot then set.buffEnd = 0 end
        end
        return
    end
    if not e then return self:NoteUnknown(abilityId, name, length, "") end
    if length < 1 or length > MAX_BUFF then return end
    self:StartBuff(e, abilityId, beginTime, endTime, slot)
end

-- Your effects on others: a healer set's buff on an ally, a debuff on an enemy.
function GT:OnEffectOnOther(change, name, beginTime, endTime, abilityId)
    if change == EFFECT_RESULT_FADED then return end -- others may still have it
    local length = (endTime or 0) - (beginTime or 0)
    if length < 1 or length > MAX_BUFF then return end
    local e = self:NamedSetFor(abilityId, name, length)
    if not e then
        e = self:SetFor(abilityId, name)
        if not e then return self:NoteUnknown(abilityId, name, length, " on others") end
        if e.cooldown or not self:TimeFits(e, length) then return end
    end
    if endTime > e.buffEnd + 0.25 then self:StartBuff(e, abilityId, beginTime, endTime, nil) end
end

-- Buffs already on you (after a loading screen or a gear change).
function GT:ReadBuffs()
    for i = 1, GetNumBuffs("player") do
        local name, started, ending, slot, _, _, _, effectType, _, _, abilityId, _, mine = GetUnitBuffInfo("player", i)
        if mine and effectType ~= BUFF_EFFECT_TYPE_DEBUFF and ending - started >= 1 and ending - started <= MAX_BUFF then
            local e = self:SetFor(abilityId, name) or self:NamedSetFor(abilityId, name, ending - started)
            if e and ending > e.buffEnd then
                e.id = abilityId
                e.buffStart, e.buffEnd, e.buffSlot = started, ending, slot
            end
        end
    end
end

-- Your combat events are only watched while a worn set has a timer.
function GT:ListenCombat()
    local want = false
    if self:Active() then
        for _, e in ipairs(self.sets) do if e.cooldown or #e.times > 0 then want = true end end
    end
    if want == (self.listening or false) then return end
    self.listening = want
    local em, name = EVENT_MANAGER, ADDON_NAME .. "_Combat"
    if want then
        em:RegisterForEvent(name, EVENT_COMBAT_EVENT,
            function(_, result, isError, abilityName, _, _, _, _, _, _, hitValue, _, _, _, _, _, abilityId)
                self:OnCombat(result, isError, abilityName, abilityId, hitValue)
            end)
        em:RegisterForEvent(name, EVENT_EFFECT_CHANGED,
            function(_, change, _, effectName, unitTag, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
                if unitTag ~= "player" then self:OnEffectOnOther(change, effectName, beginTime, endTime, abilityId) end
            end)
        em:AddFilterForEvent(name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        em:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    else
        em:UnregisterForEvent(name, EVENT_COMBAT_EVENT)
        em:UnregisterForEvent(name, EVENT_EFFECT_CHANGED)
    end
end

---------------------------------------------------------------------------
-- On screen
---------------------------------------------------------------------------

local COL -- filled in CreateDisplay (needs BadBatch.style)
local PW = BASE_W

local function Tex(name, parent, level, file)
    local t = wm:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(file or TEX_WHITE)
    t:SetDrawLevel(level)
    return t
end

local function Label(name, parent, font, align)
    local l = wm:CreateControl(name, parent, CT_LABEL)
    l:SetFont(font)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLevel(5)
    l:SetMaxLineCount(1)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return l
end

local function MakeRow(name, parent)
    local r = wm:CreateControl(name, parent, CT_CONTROL)
    r.back = Tex(name .. "Back", r, 1); r.back:SetAnchorFill(r); Paint(r.back, COL.back)
    r.name = Label(name .. "Name", r, FONT_NAME); Paint(r.name, COL.text)
    r.name:SetAnchor(TOPLEFT, r, TOPLEFT, PAD, 3)
    r.check = Tex(name .. "Check", r, 5, TEX_CHECK); Paint(r.check, COL.gold)
    r.check:SetDimensions(22, 22)
    r.check:SetAnchor(TOPRIGHT, r, TOPRIGHT, -PAD, 5)
    -- right slot: cooldown seconds (or the only buff); left slot: a second buff
    r.num = Label(name .. "Num", r, "ZoFontGamepadBold22", TEXT_ALIGN_RIGHT)
    r.num:SetDimensions(SLOT_W, 26)
    r.num:SetAnchor(TOPRIGHT, r, TOPRIGHT, -PAD, 3)
    r.num2 = Label(name .. "Num2", r, "ZoFontGamepadBold22", TEXT_ALIGN_RIGHT); Paint(r.num2, COL.green)
    r.num2:SetDimensions(SLOT_W, 26)
    r.num2:SetAnchor(TOPRIGHT, r, TOPRIGHT, -(PAD + SLOT_W), 3)
    -- lines: track + fill, buff above cooldown
    r.track = Tex(name .. "Track", r, 2); Paint(r.track, COL.track)
    r.track:SetAnchor(BOTTOMLEFT, r, BOTTOMLEFT, PAD, -6)
    r.fill = Tex(name .. "Fill", r, 3)
    r.fill:SetAnchor(TOPLEFT, r.track, TOPLEFT, 0, 0)
    r.track2 = Tex(name .. "Track2", r, 2); Paint(r.track2, COL.track)
    r.track2:SetAnchor(BOTTOMLEFT, r.track, TOPLEFT, 0, -3)
    r.fill2 = Tex(name .. "Fill2", r, 3); Paint(r.fill2, COL.greenLine)
    r.fill2:SetAnchor(TOPLEFT, r.track2, TOPLEFT, 0, 0)
    r:SetHidden(true)
    return r
end

function GT:CreateDisplay()
    local Hex, HUD = BadBatch.style.Hex, BadBatch.hud
    COL = {
        back = Hex("0B0706", 0.82), text = Hex("F4EFEA"),
        gold = Hex("FFDF6E"), red = Hex("E0675C"), green = Hex("7BC47F"),
        goldLine = HUD.Dim(Hex("FFDF6E")), redLine = HUD.Dim(Hex("E0675C")), greenLine = HUD.Dim(Hex("7BC47F")),
        track = HUD.Dim(Hex("47190C")),
    }
    self.tlw = HUD.Panel(ADDON_NAME .. "_TLW")
    self.rows = {}
    for i = 1, MAX_SHOWN do self.rows[i] = MakeRow(ADDON_NAME .. "Row" .. i, self.tlw.root) end
    -- see-through label without a size, only to measure names
    self.measure = Label(ADDON_NAME .. "Measure", self.tlw.root, FONT_NAME)
    self.measure:SetAnchor(TOPLEFT, self.tlw.root, TOPLEFT, 0, 0)
    self.measure:SetAlpha(0)
    self.view = {}    -- the sets drawn right now, top to bottom (reused)
    self:ApplyLayout()
end

function GT:RowHeight() return self.sv.show == "numbers" and ROW_NUM_H or ROW_H end

function GT:PanelHeight(n)
    n = math.max(n, 1)
    return n * (self:RowHeight() + ROW_GAP) - ROW_GAP
end

function GT:ApplyLayout()
    local sv = self.sv
    PW = math.floor(BASE_W * zo_clamp(tonumber(sv.width) or 100, MIN_WIDTH, 200) / 100)
    local rowH, lines = self:RowHeight(), sv.show ~= "numbers"
    for i, r in ipairs(self.rows) do
        r:SetDimensions(PW, rowH)
        r:ClearAnchors()
        r:SetAnchor(TOPLEFT, self.tlw.root, TOPLEFT, 0, (i - 1) * (rowH + ROW_GAP))
        r.track:SetDimensions(PW - 2 * PAD, LINE_H)
        r.track2:SetDimensions(PW - 2 * PAD, LINE_H)
        r.track:SetHidden(not lines)
        r.fill:SetHidden(not lines)
        -- forget what was drawn, so every part is set again
        r.key, r.state, r.shown, r.shown2, r.two, r.live = nil, nil, nil, nil, nil, nil
    end
    self.drawn = nil
    self.dirty = true
    self:ListenCombat()
    self:Tick()
end

-- 1 = ready, 2 = cooling down, 3 = buff only, 4 = buff only and not on you now
local function StateOf(e, now)
    if not e.cooldown then return e.buffEnd > now and 3 or 4 end
    return now >= e.ready and 1 or 2
end

local function DrawLine(fill, share)
    share = zo_clamp(share, 0, 1)
    fill:SetDimensions(math.max((PW - 2 * PAD) * share, 0.1), LINE_H)
end

local function DrawNumber(label, old, seconds)
    local n = zo_ceil(seconds)
    if n ~= old then label:SetText(n) end
    return n
end

-- Room for the name = the row minus what this set can show at the right: a check
-- (only with a cooldown), one number, or two. Too long: smaller text, and only
-- then the game cuts it with "...".
function GT:FitName(r, e, nums)
    local both = e.cooldown and (e.buff or self.sv.buffs[e.key]) ~= nil
    local right = nums and (both and 2 * SLOT_W or SLOT_W) or (e.cooldown and 30 or 0)
    local room = PW - 2 * PAD - right
    self.measure:SetText(e.name)
    local w = self.measure:GetTextWidth() or 0
    if w <= 0 then w = #e.name * 9.5 end
    r.name:SetFont(w > room and FONT_NAME_S or FONT_NAME)
    r.name:SetDimensions(room, 26)
    r.both = both
end

function GT:DrawRow(r, e, now)
    local lines, nums = self.sv.show ~= "numbers", self.sv.show ~= "bars"
    if r.key ~= e.key then
        r.key = e.key
        r.name:SetText(e.name)
        self:FitName(r, e, nums)
        r.state, r.shown, r.shown2, r.two, r.live = nil, nil, nil, nil, nil
    end
    local state = StateOf(e, now)
    local buffLeft = e.buffEnd - now
    -- Always on: a set with a buff keeps its second line, empty between buffs.
    local live = state < 3 and buffLeft > 0
    local two = live or (state < 3 and self.sv.rows ~= "auto" and (e.buff or self.sv.buffs[e.key]) ~= nil)
    if r.state ~= state then
        r.state, r.shown = state, nil
        Paint(r.fill, state == 1 and COL.goldLine or (state == 2 and COL.redLine or (state == 4 and COL.track or COL.greenLine)))
        r.check:SetHidden(state ~= 1)
        r.num:SetHidden(state == 1 or state == 4 or not nums)
        Paint(r.num, state == 3 and COL.green or COL.red)
        if state == 1 then DrawLine(r.fill, 1) elseif state == 4 then DrawLine(r.fill, 0) end
    end
    if two and nums and not r.both then self:FitName(r, e, nums) end -- its first buff ever: make room
    if r.two ~= two then
        r.two = two
        r.track2:SetHidden(not (two and lines))
    end
    if r.live ~= live then
        r.live, r.shown2 = live, nil
        r.fill2:SetHidden(not (live and lines))
        r.num2:SetHidden(not (live and nums))
    end
    if state == 2 then
        if lines then DrawLine(r.fill, (now - e.start) / e.cooldown) end
        if nums then r.shown = DrawNumber(r.num, r.shown, e.ready - now) end
    elseif state == 3 then
        if lines then DrawLine(r.fill, buffLeft / (e.buffEnd - e.buffStart)) end
        if nums then r.shown = DrawNumber(r.num, r.shown, buffLeft) end
    end
    if live then
        if lines then DrawLine(r.fill2, buffLeft / (e.buffEnd - e.buffStart)) end
        if nums then r.shown2 = DrawNumber(r.num2, r.shown2, buffLeft) end
    end
end

-- Sample sets for the preview, looping like a fight.
local SAMPLE = {
    { key = "~1", name = "Rush of Agony", cooldown = 8,  every = 11, first = 5,  start = 0, ready = 0, buffStart = 0, buffEnd = 0 },
    { key = "~2", name = "Rallying Cry",  cooldown = 15, every = 21, first = 13, buff = 20, start = 0, ready = 0, buffStart = 0, buffEnd = 0 },
    { key = "~3", name = "Balorgh",       buff = 12, every = 15, first = 4, start = 0, ready = 0, buffStart = 0, buffEnd = 0 },
}
function GT:RunSamples(now)
    for _, e in ipairs(SAMPLE) do
        local at = now - (now - self.previewStart + e.first) % e.every
        if e.cooldown then e.start, e.ready = at, at + e.cooldown end
        if e.buff then e.buffStart, e.buffEnd = at, at + e.buff end
    end
end

function GT:IsPreview(now)
    if not self.preview then return false end
    if self.previewStart and now > self.previewStart + PREVIEW_SECONDS then
        self.preview, self.previewStart = nil, nil
        return false
    end
    return true
end

function GT:StartPreview() self.preview, self.previewStart = true, nil end

function GT:Active()
    if BadBatch.IsEnabled and not BadBatch:IsEnabled() then return false end
    return self.sv.enabled
end

function GT:Collect(list, now, samples)
    local view, n, sv = self.view, 0, self.sv
    -- ready first = three passes, so sets keep their gear order inside each
    for pass = 1, 3 do
        for _, e in ipairs(list) do
            local state = StateOf(e, now)
            local rank = math.min(state, 3)
            if sv.sort ~= "ready" and state < 3 then rank = 1 end
            if rank == pass and n < MAX_SHOWN and (samples or not sv.off[e.key]) then
                if state < 3 or (sv.buffOnly and (state == 3 or sv.rows ~= "auto")) then
                    n = n + 1
                    view[n] = e
                end
            end
        end
    end
    return n
end

function GT:TickInner()
    local now = Now()
    local up = BadBatch.hud.Up()
    local preview = self:Active() and self:IsPreview(now)
    if preview and up and not self.previewStart then self.previewStart = now end
    local show = up and self:Active() and (preview or not self.sv.pvpOnly or BadBatch.hud.InPvP())
    local n = 0
    if show then
        if preview then
            self:RunSamples(now)
            n = self:Collect(SAMPLE, now, true)
        else
            n = self:Collect(self.sets, now, false)
        end
    end
    if self.tlw:IsHidden() ~= (n == 0) then self.tlw:SetHidden(n == 0) end
    self.count = n
    if n == 0 then return end
    if self.drawn ~= n then
        self.drawn = n
        for i, r in ipairs(self.rows) do r:SetHidden(i > n) end
        BadBatch.hud.Place(self.tlw, self.sv, PW, self:PanelHeight(n), self.sv.grow ~= "down")
    end
    for i = 1, n do self:DrawRow(self.rows[i], self.view[i], now) end
end

-- An error is kept for the bug-report line instead of popping up 20 times a second.
function GT:SafeCall(method, ...)
    local ok, err = pcall(self[method], self, ...)
    if not ok then
        self.lastError = tostring(err)
        self.errorCount = (self.errorCount or 0) + 1
    end
end

function GT:Tick()
    if self.tlw then self:SafeCall("TickInner") end
end

---------------------------------------------------------------------------
-- Settings (Bad Batch menu)
---------------------------------------------------------------------------

local function Off() return not GT.sv.enabled end

-- "Buff 20 s, cooldown 15 s"
function GT:SetText(e)
    local buff = self.sv.buffs[e.key]
    if e.cooldown and buff then return string.format("Buff %d s, cooldown %g s", buff, e.cooldown) end
    if e.cooldown then return string.format("Cooldown %g s", e.cooldown) end
    if buff then return string.format("Buff %d s, no cooldown", buff) end
    return "Buff only, no cooldown"
end

-- The My sets page: one switch per worn set. Rebuilt when your gear changes.
function GT:BuildSetOptions()
    local list, sv, def = self.setOptions, self.sv, self.defaults
    if not list then return end
    for i = #list, 1, -1 do list[i] = nil end
    list[1] = { type = "toggle", label = "Enabled", default = def.enabled,
        tooltip = "Shows a timer on screen for each set you wear that has a cooldown or a timed buff.",
        get = function() return sv.enabled end,
        set = function(v) sv.enabled = v; self:ListenCombat(); self:Tick() end }
    if #self.sets == 0 then
        list[#list + 1] = { type = "info", label = "No sets with a timer", section = "WORN NOW",
            tooltip = "None of the sets you wear has a cooldown or a timed buff.", value = "" }
    end
    for i, e in ipairs(self.sets) do
        list[#list + 1] = { type = "toggle", label = e.name, section = i == 1 and "WORN NOW" or nil, default = true,
            sub = function() return self:SetText(e) end,
            tooltip = e.cooldown
                and "Shows this set while you wear it. The red line fills as the cooldown runs, then turns gold with a check when it is ready. A green line is its buff on you."
                or "Shows this set while you wear it. The green line runs down while its buff is on you, or on the last ally or enemy you gave it to.",
            get = function() return not sv.off[e.key] end,
            set = function(v) sv.off[e.key] = (not v) or nil; self:Tick() end,
            disabled = Off }
    end
    list[#list + 1] = { type = "choice", label = "Sort by", section = "ORDER", default = def.sort,
        tooltip = "Gear order: rows never change places. Ready first: sets that are ready move to the top.",
        choices = { { name = "Gear order", data = "gear" }, { name = "Ready first", data = "ready" } },
        get = function() return sv.sort end, set = function(v) sv.sort = v; self:Tick() end, disabled = Off }
    list[#list + 1] = { type = "toggle", label = "Show sets with no cooldown", default = def.buffOnly,
        tooltip = "Sets like Balorgh that only give a buff. Turn off to show only sets with a cooldown.",
        get = function() return sv.buffOnly end, set = function(v) sv.buffOnly = v; self:Tick() end, disabled = Off }
    list[#list + 1] = { type = "info", label = "Rows", diag = true, value = function() return tostring(self.count or 0) end }
    list[#list + 1] = { type = "info", label = "Errors", diag = true, value = function()
        return self.lastError and (self.errorCount .. ": " .. self.lastError) or "none" end }

    -- Test builds: what the game told us about each set.
    local test = self.testOptions
    if test then
        for i = #test, 1, -1 do test[i] = nil end
        for i, e in ipairs(self.sets) do
            test[#test + 1] = { type = "info", label = e.name, section = i == 1 and "SEEN SO FAR" or nil,
                tooltip = "How often this set was seen going off since you logged in.",
                value = function()
                    if e.seen == 0 then return e.id and "heard, not counted" or "not seen" end
                    return string.format(e.seen == 1 and "%d time, %s %d" or "%d times, %s %d", e.seen, e.how or "", e.id or 0)
                end }
        end
        local function Names(t)
            local parts = {}
            for id, name in pairs(t) do parts[#parts + 1] = name .. " " .. id end
            table.sort(parts)
            return #parts > 0 and table.concat(parts, ", ") or "none"
        end
        test[#test + 1] = { type = "info", label = "Other effects from you", section = "NOT MATCHED",
            tooltip = "Your own timed effects, on you or on others, that match no set you wear. If a set above says not seen, its proc may be in this list.",
            value = function() return Names(self.unknown) end }
        test[#test + 1] = { type = "info", label = "Your other hits",
            tooltip = "Your own combat events that match no set you wear.",
            value = function() return Names(self.otherHits) end }
        test[#test + 1] = { type = "button", label = "Clear this list", buttonText = "CLEAR",
            tooltip = "Empties the counts and lists, for a fresh test.",
            onClick = function() self:ClearTest() end }
    end
    BadBatch:Refresh()
end

function GT:ClearTest()
    for _, e in ipairs(self.sets) do e.seen, e.id, e.how = 0, nil, nil end
    self.unknown, self.unknownCount, self.otherHits, self.otherCount = {}, 0, {}, 0
end

function GT:Rect()
    local n = math.max(#self.sets, 1)
    return BadBatch.hud.Rect(self.sv, PW, self:PanelHeight(math.min(n, MAX_SHOWN)), self.sv.grow ~= "down")
end

function GT:RegisterBadBatchMenu()
    local sv, def = self.sv, self.defaults
    local function Apply() self:ApplyLayout() end
    local display = BadBatch.hud.DisplayOptions(sv, def, Apply, Off, "Gear Timers", {
        { type = "choice", label = "New rows go", default = def.grow,
          tooltip = "Up: the bottom row stays put and Vertical position is the bottom edge. Down: the top row stays put and Vertical position is the top edge.",
          choices = { { name = "Up", data = "up" }, { name = "Down", data = "down" } },
          get = function() return sv.grow end, set = function(v) sv.grow = v; Apply() end, disabled = Off },
    }, function() self:StartPreview() end, MIN_WIDTH)
    table.insert(display, 1, { type = "choice", label = "Show", default = def.show,
        tooltip = "Choose Bars only, Bars and numbers, or Numbers only. Numbers are the seconds left.",
        choices = { { name = "Bars only", data = "bars" }, { name = "Bars and numbers", data = "both" }, { name = "Numbers only", data = "numbers" } },
        get = function() return sv.show end, set = function(v) sv.show = v; Apply() end, disabled = Off })

    table.insert(display, 2, { type = "choice", label = "Rows", default = def.rows,
        tooltip = "Always on: every set you wear keeps its row, and its line is empty when nothing is running. Auto hide: sets that only give a buff show while the buff is on you.",
        choices = { { name = "Always on", data = "always" }, { name = "Auto hide", data = "auto" } },
        get = function() return sv.rows end, set = function(v) sv.rows = v; Apply() end, disabled = Off })

    self.setOptions = {}
    local pages = {
        { name = "My sets", options = self.setOptions },
        { name = "Display", map = "geartimers", options = display },
    }
    if self.isTest then
        self.testOptions = {}
        pages[3] = { name = "Test", description = "Only in this test version. Highlight a row to read all of it.", options = self.testOptions }
    end
    BadBatch:RegisterTool({
        id = "geartimers",
        icon = TEX_ICON,
        name = "Gear Timers",
        isOn = function() return sv.enabled end,
        description = "A timer for each set you wear: when it is ready again, and how long its buff lasts.",
        pages = pages,
    })
    BadBatch:RegisterMapBox("war", "War", function()
        local kd = KDCounter
        if not (kd and kd.tlw and kd.sv and kd.sv.enabled) then return nil end
        local s = (kd.sv.scale or 100) / 100
        return kd.tlw:GetLeft(), kd.tlw:GetTop(), kd.tlw:GetWidth() * s, math.max(kd.tlw:GetHeight(), 200) * s
    end)
    BadBatch:RegisterMapBox("geartimers", "Timers", function()
        if not sv.enabled then return nil end
        return self:Rect()
    end)
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function GT:RegisterEvents()
    local em = EVENT_MANAGER
    em:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        self:GearChanged()
    end)
    -- The Armory Station changes gear with its own reason, so only skip the
    -- reasons that are not about which item is worn (they come mid-fight).
    em:RegisterForEvent(ADDON_NAME .. "_Gear", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, _, _, _, _, reason)
        if reason == INVENTORY_UPDATE_REASON_DURABILITY_CHANGE or reason == INVENTORY_UPDATE_REASON_ITEM_CHARGE
            or reason == INVENTORY_UPDATE_REASON_DYE_CHANGE then return end
        self:GearChanged()
    end)
    em:AddFilterForEvent(ADDON_NAME .. "_Gear", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    em:RegisterForUpdate(ADDON_NAME .. "_Worn", WORN_CHECK_MS, function() self:CheckWorn() end)
    em:RegisterForEvent(ADDON_NAME .. "_Swap", EVENT_ACTIVE_WEAPON_PAIR_CHANGED, function()
        self.swapUntil = Now() + SWAP_QUIET
    end)
    em:RegisterForEvent(ADDON_NAME .. "_Effect", EVENT_EFFECT_CHANGED,
        function(_, change, slot, name, _, beginTime, endTime, _, _, _, effectType, _, _, _, _, abilityId, sourceType)
            self:OnEffect(change, slot, name, beginTime, endTime, effectType, abilityId, sourceType)
        end)
    em:AddFilterForEvent(ADDON_NAME .. "_Effect", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function() self:Tick() end)
    end
    em:RegisterForUpdate(ADDON_NAME .. "_Tick", TICK_MS, function() self:Tick() end)
    BadBatch:OnEnabledChanged(function() self:ListenCombat(); self:Tick() end)
end

function GT:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("GearTimers_SV", SV_VERSION, nil, self.defaults)
    -- 1.7.7-test saved "Ready first" for everyone: move to rows that stay put, once.
    if not self.sv.rowsSet then self.sv.rowsSet, self.sv.sort = true, "gear" end
    self.isTest = self.version:find("test", 1, true) ~= nil
    self:RegisterBadBatchMenu()
    self:CreateDisplay()
    self:RegisterEvents()
    self:SafeCall("ScanGear")
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Load", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= "BadBatch" then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Load", EVENT_ADD_ON_LOADED)
    GT:Initialize()
end)
