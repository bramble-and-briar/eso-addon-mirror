-- Fury's Healer Toolset - What you keep up
-- A box with how much of this fight each thing you give was up: heals over time, buffs for the
-- group, debuffs on the boss, synergies and set effects (Skills.lua reads them from your bars and
-- gear). Tick marks show the test's lines: 50% (Advanced) and 80% (Expert, and heals over time
-- for Basic). Between fights it shows the last fight.
--
-- Overheal trackers (each its own switch), counted from your heals and the game's overheal number:
--   Ink-Scribe's Verve    healing plus overheal toward 100,000 for the next Crux, and Cruxes made
--   Spell Power Cure      times your overheal gave a player Major Courage (5 piece bonus)
--   Maligalig's Maelstrom ready, or its 10 second cooldown, and times it fired (direct heals only)
--   Enlivening Overflow   times your overheal gave a player the recovery (champion point star)

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Keep"
local TICK = 500
local MAX_ROWS = 16
local ROW_H, WIDTH, PAD = 20, 330, 6
local NAME_W, BAR_W, PCT_W = 130, 140, 44
local VERVE_TOTAL = 100000
local MAELSTROM_CD = 10000
local LAPSE_SHOW = 30000     -- a lapse shows for 30 seconds

local KINDS = {
    { kind = "hot", key = "keepHots" }, { kind = "buff", key = "keepBuffs" }, { kind = "debuff", key = "keepDebuffs" },
    { kind = "synergy", key = "keepSynergies" }, { kind = "set", key = "keepSets" },
}

local b
local lines = {}
local looping = false
local last                   -- the last fight's record

local function SV() return HT.SV() end

local function Build()
    local T = HT.Theme
    b = HT.MakeBox(NAME, "keepX", "keepY", "keepScale")
    b.win:SetDimensions(WIDTH, PAD * 2 + ROW_H)
    for i = 1, MAX_ROWS do
        local y = PAD + (i - 1) * ROW_H
        local line = {}
        line.name = HT.Label(NAME .. "Name" .. i, b.box, 15, T.TEXT)
        line.name:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, y)
        line.name:SetDimensions(NAME_W, ROW_H)
        line.name:SetMaxLineCount(1)
        line.bar = HT.Bar(NAME .. "Bar" .. i, b.box, BAR_W, 10)
        line.bar.back:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD + NAME_W + 6, y + 6)
        line.tick50 = T.Rect(NAME .. "T50" .. i, b.box, T.TEXT, DL_CONTROLS, 3)
        line.tick50:SetDimensions(1, 14)
        line.tick50:SetAnchor(TOPLEFT, line.bar.back, TOPLEFT, zo_round(BAR_W * 0.5), -2)
        line.tick80 = T.Rect(NAME .. "T80" .. i, b.box, T.TEXT, DL_CONTROLS, 3)
        line.tick80:SetDimensions(1, 14)
        line.tick80:SetAnchor(TOPLEFT, line.bar.back, TOPLEFT, zo_round(BAR_W * 0.8), -2)
        line.pct = HT.Label(NAME .. "Pct" .. i, b.box, 15, T.SUB, TEXT_ALIGN_RIGHT)
        line.pct:SetAnchor(TOPRIGHT, b.box, TOPRIGHT, -PAD, y)
        line.pct:SetDimensions(PCT_W + 40, ROW_H)
        lines[i] = line
    end
end

local function SetLine(i, name, share, pctText, color, ticks, heading)
    local line = lines[i]
    local T = HT.Theme
    line.name:SetHidden(false)
    line.name:SetWidth(NAME_W)
    line.name:SetText(name)
    T.Paint(line.name, heading and T.BLUE or T.TEXT)
    line.pct:SetHidden(pctText == nil)
    line.pct:SetText(pctText or "")
    local hasBar = share ~= nil
    line.bar.SetHidden(not hasBar)
    if hasBar then line.bar.Set(share, color) end
    line.tick50:SetHidden(not (hasBar and ticks == 2))
    line.tick80:SetHidden(not (hasBar and ticks and ticks >= 1))
end

local function Pct(share) return zo_round(share * 100) .. "%" end

local KIND_TITLE = {
    hot = SI_FURYSHEALERTOOLSET_KEEP_HOTS, buff = SI_FURYSHEALERTOOLSET_KEEP_BUFFS, debuff = SI_FURYSHEALERTOOLSET_KEEP_DEBUFFS,
    synergy = SI_FURYSHEALERTOOLSET_KEEP_SYNERGIES, set = SI_FURYSHEALERTOOLSET_KEEP_SETS,
}

local function Update()
    local sv = SV()
    -- 2026.12.23.02 (full review C2): a box that cannot show does no reading and no drawing.
    if not sv.moving and not HT.WhenOk("keep") then
        b.Show(false)
        return
    end
    local T = HT.Theme
    local F, sk = HT.Fight.Current()
    local rows, oh, worn
    if F then
        rows = HT.Fight.Rows(F, sk)
        oh = { crux = F.oh.crux, verve = F.oh.verve, cure = F.oh.cure, mael = F.oh.mael, flow = F.oh.flow,
               maelLeft = MAELSTROM_CD - (GetFrameTimeMilliseconds() - F.oh.maelAt) }
        worn = sk
    elseif last then
        rows = last.rows
        oh = { crux = last.crux, verve = 0, cure = last.cure, mael = last.mael, flow = last.flow, maelLeft = 0 }
    else
        rows = {}
    end
    local n = 0
    local function Add(...)
        if n >= MAX_ROWS then return false end
        n = n + 1
        SetLine(n, ...)
        return true
    end
    for _, k in ipairs(KINDS) do
        if sv[k.key] then
            local first = true
            for _, r in ipairs(rows) do
                if r.kind == k.kind then
                    if first then
                        Add(GetString(KIND_TITLE[k.kind]), nil, nil, nil, nil, true)
                        first = false
                    end
                    local need = k.kind == "hot" and 0.8 or 0.5
                    local color = (r.pct >= 0.8 and T.GOOD) or (r.pct >= need and T.GOOD) or T.WARN
                    Add(r.name, r.pct, Pct(r.pct), color, k.kind == "hot" and 1 or 2)
                end
            end
        end
    end
    -- Lapse warning: something you keep up by casting has dropped (up to 2, newest first).
    if F and sv.keepLapse and F.nowUp then
        local nowMs = GetFrameTimeMilliseconds()
        local lapsed = {}
        for _, row in ipairs(sk.rows) do
            if row.dur > 0 and row.kind ~= "synergy" and row.untilMs > 0 and nowMs > row.untilMs
                and nowMs - row.untilMs < LAPSE_SHOW and not F.nowUp[row.key] then
                lapsed[#lapsed + 1] = row
            end
        end
        table.sort(lapsed, function(a, c) return a.untilMs > c.untilMs end)
        for i = 1, math.min(2, #lapsed) do
            if Add(string.format(GetString(SI_FURYSHEALERTOOLSET_KEEP_LAPSED), lapsed[i].name, math.floor((nowMs - lapsed[i].untilMs) / 1000))) then
                T.Paint(lines[n].name, T.BAD)
                lines[n].name:SetWidth(WIDTH - PAD * 2)
            end
        end
    end
    -- Casting: skills per minute so far, and how many had a light attack before them.
    if F and sv.keepCasting then
        local minutes = (GetFrameTimeMilliseconds() - F.startMs) / 60000
        local cpm = minutes > 0.05 and zo_round(F.casts / minutes) or 0
        local woven = F.casts > 0 and zo_round(F.woven / F.casts * 100) or 0
        if Add(string.format(GetString(SI_FURYSHEALERTOOLSET_KEEP_CASTING), cpm, woven)) then
            lines[n].name:SetWidth(WIDTH - PAD * 2)
        end
    end
    -- Potion: your quickslot potion is ready in a fight.
    if sv.keepPotion and IsUnitInCombat("player") then
        local slot = GetCurrentQuickslot()
        local link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
        if link ~= "" and GetItemLinkItemType(link) == ITEMTYPE_POTION then
            local remain = GetSlotCooldownInfo(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
            if remain <= 0 then
                if Add(GetString(SI_FURYSHEALERTOOLSET_KEEP_POTION)) then
                    T.Paint(lines[n].name, T.GOLD)
                    lines[n].name:SetWidth(WIDTH - PAD * 2)
                end
            end
        end
    end
    -- Synergies you take: each one's 20 second wait, and how many times you took it this fight.
    if F and F.took and next(F.took) then
        Add(GetString(SI_FURYSHEALERTOOLSET_KEEP_TOOK_TITLE), nil, nil, nil, nil, true)
        local names = {}
        for name in pairs(F.took) do names[#names + 1] = name end
        table.sort(names)
        local nowMs = GetFrameTimeMilliseconds()
        for _, name in ipairs(names) do
            local t = F.took[name]
            local wait = HT.Fight.SYN_WAIT - (nowMs - t.at)
            if wait > 0 then
                Add(name, nil, string.format(GetString(SI_FURYSHEALERTOOLSET_KEEP_TOOK_WAIT), math.ceil(wait / 1000), t.n), T.WARN)
            else
                Add(name, nil, string.format(GetString(SI_FURYSHEALERTOOLSET_KEEP_TOOK_READY), t.n), T.GOOD)
            end
        end
    end
    if oh and (sv.ohVerve or sv.ohCure or sv.ohMaelstrom or sv.ohOverflow) then
        Add(GetString(SI_FURYSHEALERTOOLSET_KEEP_OVERHEAL), nil, nil, nil, nil, true)
        if sv.ohVerve then
            Add(GetString(SI_FURYSHEALERTOOLSET_VERVE), oh.verve / VERVE_TOTAL,
                string.format(GetString(SI_FURYSHEALERTOOLSET_CRUX_COUNT), oh.crux), T.VIOLET)
        end
        if sv.ohCure then
            local text = (worn and not HT.Skills.WearsSet(worn, HT.SET_SPELL_POWER_CURE, 5))
                and GetString(SI_FURYSHEALERTOOLSET_NOT_WORN) or string.format(GetString(SI_FURYSHEALERTOOLSET_GIVEN_COUNT), oh.cure)
            Add(HT.SetName(HT.SET_SPELL_POWER_CURE), nil, text)
        end
        if sv.ohMaelstrom then
            local text
            if worn and not HT.Skills.WearsSet(worn, HT.SET_MALIGALIG, 5) then
                text = GetString(SI_FURYSHEALERTOOLSET_NOT_WORN)
            elseif oh.maelLeft > 0 then
                text = string.format(GetString(SI_FURYSHEALERTOOLSET_COOLDOWN_COUNT), math.ceil(oh.maelLeft / 1000), oh.mael)
            else
                text = string.format(GetString(SI_FURYSHEALERTOOLSET_READY_COUNT), oh.mael)
            end
            Add(HT.SetName(HT.SET_MALIGALIG), nil, text)
        end
        if sv.ohOverflow then
            Add(GetString(SI_FURYSHEALERTOOLSET_OVERFLOW), nil, string.format(GetString(SI_FURYSHEALERTOOLSET_GIVEN_COUNT), oh.flow))
        end
    end
    if n == 0 then
        Add(GetString(SI_FURYSHEALERTOOLSET_KEEP_NOTHING_YET), nil, nil)
    end
    for i = n + 1, MAX_ROWS do
        local line = lines[i]
        line.name:SetHidden(true)
        line.pct:SetHidden(true)
        line.bar.SetHidden(true)
        line.tick50:SetHidden(true)
        line.tick80:SetHidden(true)
    end
    b.win:SetHeight(PAD * 2 + n * ROW_H)
    local shown = HT.WhenOk("keep")
    b.Show(shown)
end

HT.Fight.OnEnd(function(record) last = record end)

local function Refresh()
    local sv = SV()
    local want = sv.keepOn == true
    if want and not b then Build() end
    if b then b.Place() end
    if want and not looping then
        looping = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
    elseif not want and looping then
        looping = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
    if b then
        if want then Update() else b.Show(false) end
    end
end
HT.OnRefresh(Refresh)
