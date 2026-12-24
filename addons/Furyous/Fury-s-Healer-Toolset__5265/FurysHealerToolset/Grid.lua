-- Fury's Healer Toolset - Group buffs
-- Who in your group has which group buff right now. One row per group member, one column per buff
-- you pick in the settings. Each cell shows the seconds left, or a mark:
--   green number   they have it, from you
--   blue number    they have it from someone else (covered)
--   red x          they don't have it
--   grey -         out of your heal range or dead (their effects can't be read from far away)
-- "Only who is missing something" hides the members who have every buff shown. It shows only
-- while you are in a group. Works in every zone; no zone list.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Grid"
local TICK = 500
local MAX_MEMBERS = 12
local ROW_H, NAME_W, COL_W, PAD, HEAD_H = 20, 120, 40, 6, 20

-- English effect names (also the saved key), with a short header each. Matched by the name the
-- game client gives (HT.EffectName, from the ability ids in Skills.lua).
HT.GRID_BUFFS = {
    { name = "Major Courage", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_COURAGE, on = true },
    { name = "Minor Courage", short = SI_FURYSHEALERTOOLSET_GRID_MIN_COURAGE, on = true },
    { name = "Powerful Assault", short = SI_FURYSHEALERTOOLSET_GRID_POWERFUL_ASSAULT, on = true },
    { name = "Major Resolve", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_RESOLVE, on = true },
    { name = "Major Slayer", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_SLAYER, on = true },
    { name = "Major Force", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_FORCE, on = true },
    { name = "Minor Berserk", short = SI_FURYSHEALERTOOLSET_GRID_MIN_BERSERK, on = true },
    { name = "Major Brutality", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_BRUTALITY },
    { name = "Major Heroism", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_HEROISM },
    { name = "Major Prophecy", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_PROPHECY },
    { name = "Major Savagery", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_SAVAGERY },
    { name = "Major Sorcery", short = SI_FURYSHEALERTOOLSET_GRID_MAJ_SORCERY },
    { name = "Minor Toughness", short = SI_FURYSHEALERTOOLSET_GRID_MIN_TOUGHNESS },
}

-- Whether a column is on (sv.gridCols keeps only what you changed).
function HT.GridColOn(buff)
    local picked = HT.SV().gridCols[buff.name]
    if picked == nil then return buff.on == true end
    return picked
end

local b
local heads, cells, names = {}, {}, {}
local looping = false

local function SV() return HT.SV() end

local function Build()
    local T = HT.Theme
    b = HT.MakeBox(NAME, "gridX", "gridY", "gridScale")
    for c, buff in ipairs(HT.GRID_BUFFS) do
        local head = HT.Label(NAME .. "Head" .. c, b.box, 13, T.BLUE, TEXT_ALIGN_CENTER)
        head:SetDimensions(COL_W, HEAD_H)
        head:SetText(GetString(buff.short))
        head:SetMouseEnabled(true)
        T.Tip(head, HT.EffectName(buff.name))
        heads[c] = head
    end
    for r = 1, MAX_MEMBERS do
        local label = HT.Label(NAME .. "Who" .. r, b.box, 15, T.TEXT)
        label:SetDimensions(NAME_W, ROW_H)
        label:SetMaxLineCount(1)
        label:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, PAD + HEAD_H + (r - 1) * ROW_H)
        names[r] = label
        cells[r] = {}
        for c in ipairs(HT.GRID_BUFFS) do
            local cell = HT.Label(NAME .. "Cell" .. r .. "_" .. c, b.box, 14, T.GOOD, TEXT_ALIGN_CENTER)
            cell:SetDimensions(COL_W, ROW_H)
            cells[r][c] = cell
        end
    end
end

local function Columns()
    local list = {}
    for c, buff in ipairs(HT.GRID_BUFFS) do
        if HT.GridColOn(buff) then list[#list + 1] = c end
    end
    return list
end

-- name -> "me" or "other" for one unit's effects, and name -> when it ends (game seconds).
local function Has(tag)
    local has, ends = {}, {}
    for _, e in ipairs(LibFury.Fight.Buffs(tag)) do
        local name, ending, byMe = e.name, e.ending, e.byMe
        if byMe then has[name] = "me" elseif not has[name] then has[name] = "other" end
        if not ends[name] or ending > ends[name] then ends[name] = ending end
    end
    return has, ends
end

local function Left(ending, now)
    local left = ending - now
    if left <= 0 or left > 99 then return "+" end   -- no end time, or a long one
    return tostring(math.floor(left))
end

local function Update()
    -- 2026.12.23.02 (full review C2): a box that cannot show does no reading and no drawing.
    if not SV().moving and not (IsUnitGrouped("player") and HT.WhenOk("grid")) then
        b.Show(false)
        return
    end
    local T = HT.Theme
    local cols = Columns()
    local tags = {}
    if IsUnitGrouped("player") then
        for i = 1, math.min(GetGroupSize(), MAX_MEMBERS) do tags[i] = GetGroupUnitTagByIndex(i) end
    elseif SV().moving then
        tags[1] = "player"
    end
    local read = {}   -- tag -> { has, ends } already read this tick
    -- "Only who is missing something": keep the members out of range, dead or missing a buff.
    if SV().gridOnlyMissing and not SV().moving then
        local keep = {}
        for _, tag in ipairs(tags) do
            local ok = not IsUnitDead(tag) and (AreUnitsEqual(tag, "player") or IsUnitInGroupSupportRange(tag))
            if ok then
                local has, ends = Has(tag)
                read[tag] = { has, ends }
                for _, c in ipairs(cols) do
                    if not has[HT.EffectName(HT.GRID_BUFFS[c].name)] then ok = false break end
                end
            end
            if not ok then keep[#keep + 1] = tag end
        end
        tags = keep
    end
    local now = GetFrameTimeSeconds()
    local width = PAD * 2 + NAME_W + #cols * COL_W
    for c, head in ipairs(heads) do head:SetHidden(true) end
    for i, c in ipairs(cols) do
        local head = heads[c]
        head:SetHidden(false)
        head:ClearAnchors()
        head:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD + NAME_W + (i - 1) * COL_W, PAD)
    end
    for r = 1, MAX_MEMBERS do
        local tag = tags[r]
        names[r]:SetHidden(tag == nil)
        for c in ipairs(HT.GRID_BUFFS) do cells[r][c]:SetHidden(true) end
        if tag then
            local dead = IsUnitDead(tag)
            local near = AreUnitsEqual(tag, "player") or IsUnitInGroupSupportRange(tag)
            local label = HT.Who(tag)
            if dead then label = string.format(GetString(SI_FURYSHEALERTOOLSET_GRID_DEAD), label) end
            names[r]:SetText(label)
            T.Paint(names[r], (dead or not near) and T.MUTED or T.TEXT)
            local has, ends = {}, {}
            if near and not dead then
                if read[tag] then has, ends = read[tag][1], read[tag][2] else has, ends = Has(tag) end
            end
            for i, c in ipairs(cols) do
                local cell = cells[r][c]
                cell:ClearAnchors()
                cell:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD + NAME_W + (i - 1) * COL_W, PAD + HEAD_H + (r - 1) * ROW_H)
                local effect = HT.EffectName(HT.GRID_BUFFS[c].name)
                local state = has[effect]
                if dead or not near then
                    cell:SetText("-")
                    T.Paint(cell, T.MUTED)
                elseif state then
                    cell:SetText(Left(ends[effect], now))
                    T.Paint(cell, state == "me" and T.GOOD or T.BLUE)
                else
                    cell:SetText("x")
                    T.Paint(cell, T.BAD)
                end
                cell:SetHidden(false)
            end
        end
    end
    b.win:SetDimensions(width, PAD * 2 + HEAD_H + math.max(#tags, 1) * ROW_H)
    b.Show(#tags > 0 and HT.WhenOk("grid"))
end

local function Refresh()
    local sv = SV()
    local want = sv.gridOn == true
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
