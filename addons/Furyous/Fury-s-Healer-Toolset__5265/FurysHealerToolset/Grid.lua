-- Fury's Healer Toolset - Group buffs
-- Who in your group has which group buff right now. One row per group member, one column per buff
-- you pick in the settings. A square in each cell:
--   green   they have it, from you
--   blue    they have it from someone else (covered)
--   red     they don't have it
-- Members out of your heal range show grey (their effects can't be read from far away). It
-- shows only while you are in a group. Works in every zone; no zone list.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Grid"
local TICK = 500
local MAX_MEMBERS = 12
local ROW_H, NAME_W, COL_W, PAD, HEAD_H = 20, 120, 40, 6, 20

-- English effect names (the game's buff names), with a short header each.
HT.GRID_BUFFS = {
    { name = "Major Courage", short = FURYSHEALERTOOLSET_GRID_MAJ_COURAGE, on = true },
    { name = "Minor Courage", short = FURYSHEALERTOOLSET_GRID_MIN_COURAGE, on = true },
    { name = "Powerful Assault", short = FURYSHEALERTOOLSET_GRID_POWERFUL_ASSAULT, on = true },
    { name = "Major Resolve", short = FURYSHEALERTOOLSET_GRID_MAJ_RESOLVE, on = true },
    { name = "Major Slayer", short = FURYSHEALERTOOLSET_GRID_MAJ_SLAYER, on = true },
    { name = "Major Force", short = FURYSHEALERTOOLSET_GRID_MAJ_FORCE, on = true },
    { name = "Minor Berserk", short = FURYSHEALERTOOLSET_GRID_MIN_BERSERK, on = true },
    { name = "Major Brutality", short = FURYSHEALERTOOLSET_GRID_MAJ_BRUTALITY },
    { name = "Major Heroism", short = FURYSHEALERTOOLSET_GRID_MAJ_HEROISM },
    { name = "Major Prophecy", short = FURYSHEALERTOOLSET_GRID_MAJ_PROPHECY },
    { name = "Major Savagery", short = FURYSHEALERTOOLSET_GRID_MAJ_SAVAGERY },
    { name = "Major Sorcery", short = FURYSHEALERTOOLSET_GRID_MAJ_SORCERY },
    { name = "Minor Toughness", short = FURYSHEALERTOOLSET_GRID_MIN_TOUGHNESS },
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
        T.Tip(head, buff.name)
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
            local cell = T.Rect(NAME .. "Cell" .. r .. "_" .. c, b.box, T.GOOD, DL_CONTROLS, 2)
            cell:SetDimensions(12, 12)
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

-- name -> "me" or "other" for one unit's effects.
local function Has(tag)
    local has = {}
    for index = 1, GetNumBuffs(tag) do
        local name, _, _, _, _, _, _, _, _, _, _, _, byMe = GetUnitBuffInfo(tag, index)
        name = zo_strformat(SI_ABILITY_NAME, name)
        if byMe then has[name] = "me" elseif not has[name] then has[name] = "other" end
    end
    return has
end

local function Update()
    local T = HT.Theme
    local cols = Columns()
    local tags = {}
    if IsUnitGrouped("player") then
        for i = 1, math.min(GetGroupSize(), MAX_MEMBERS) do tags[i] = GetGroupUnitTagByIndex(i) end
    elseif SV().moving then
        tags[1] = "player"
    end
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
            if dead then label = string.format(GetString(FURYSHEALERTOOLSET_GRID_DEAD), label) end
            names[r]:SetText(label)
            T.Paint(names[r], (dead or not near) and T.MUTED or T.TEXT)
            local has = (near and not dead) and Has(tag) or {}
            for i, c in ipairs(cols) do
                local cell = cells[r][c]
                cell:ClearAnchors()
                cell:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD + NAME_W + (i - 1) * COL_W + (COL_W - 12) / 2,
                    PAD + HEAD_H + (r - 1) * ROW_H + 4)
                local state = has[HT.GRID_BUFFS[c].name]
                if dead or not near then
                    T.Paint(cell, T.MUTED)
                    cell:SetAlpha(0.4)
                elseif state == "me" then
                    T.Paint(cell, T.GOOD)
                    cell:SetAlpha(1)
                elseif state == "other" then
                    T.Paint(cell, T.BLUE)
                    cell:SetAlpha(1)
                else
                    T.Paint(cell, T.BAD)
                    cell:SetAlpha(0.7)
                end
                cell:SetHidden(false)
            end
        end
    end
    b.win:SetDimensions(width, PAD * 2 + HEAD_H + math.max(#tags, 1) * ROW_H)
    b.Show(#tags > 0 and HT.RoleOk("gridHealerOnly"))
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
