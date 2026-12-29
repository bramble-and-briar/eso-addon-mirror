-- The other boxes of the HUD: Enemy debuffs, Set timers, Group buffs, Meter, Resources and horn, Rhythm, Taunt list.

local L = LibFury
local Roles, RoleBox, Hud = L.Roles, L.RoleBox, L.Roles.Pieces
local FR, N, S, Defense = L.Fight, Roles.Now, Roles.Skills, Roles.Defense

local TICK = 250

local function Say(id, ...) return string.format(GetString(id), ...) end
local function Seconds(left) return Say(SI_LIBFURY_SECONDS_SHORT, math.ceil(left)) end
local function Pct(share) return zo_round(share * 100) .. "%" end

-- Enemy debuffs: the Major and Minor ones from anyone, yours, and Off Balance with its wait
local DEBUFF_ROWS, DEBUFF_LATE = 18, 3
local OFF_BALANCE, OFF_BALANCE_IMMUNE_ID, OFF_BALANCE_IMMUNE = "Off Balance", 134599, "Off Balance Immunity"

-- The boss and what is under your crosshair.
local function Enemies()
    local list = {}
    if DoesUnitExist("boss1") and not IsUnitDead("boss1") then list[1] = { "boss1", SI_LIBFURY_BOX_BOSS } end
    if DoesUnitExist("reticleover") and IsUnitAttackable("reticleover") and not IsUnitDead("reticleover")
        and not (list[1] and AreUnitsEqual("reticleover", "boss1")) then
        list[#list + 1] = { "reticleover", SI_LIBFURY_BOX_TARGET }
    end
    return list
end

-- Draw(R, own): own = names of debuffs your bars give, listed as off while they are missing.
local function DebuffDrawer(T)
    local mine, fightAt = {}, 0  -- enemy name -> your debuffs seen on it in this fight

    local function Read(tag)
        local list, byName, now = {}, {}, GetFrameTimeSeconds()
        local known, immune = RoleBox.DebuffNames(), nil
        for _, e in ipairs(FR.Buffs(tag)) do
            local left = e.ending - now
            if e.id == OFF_BALANCE_IMMUNE_ID or e.name == OFF_BALANCE_IMMUNE then
                immune = left
            elseif e.effectType == BUFF_EFFECT_TYPE_DEBUFF and (known[e.name] or e.name == OFF_BALANCE or e.byMe) then
                local entry = byName[e.name]
                if not entry then
                    entry = { name = e.name, left = left }
                    byName[e.name], list[#list + 1] = entry, entry
                end
                entry.mine, entry.left = entry.mine or e.byMe, math.max(entry.left, left)
            end
        end
        return list, byName, immune
    end

    local function Seen(name)
        local startMs = FR.StartMs() or 0
        if startMs ~= fightAt then mine, fightAt = {}, startMs end
        mine[name] = mine[name] or {}
        return mine[name]
    end

    -- The effects in names that are not on the enemy now: listed as off.
    local function AddGone(list, byName, names)
        for gone in pairs(names) do
            if not byName[gone] then
                byName[gone] = true
                list[#list + 1] = { name = gone, off = true }
            end
        end
    end

    return function(R, own)
        local enemies = Enemies()
        for _, enemy in ipairs(enemies) do
            local name = zo_strformat(SI_UNIT_NAME, GetUnitName(enemy[1]))
            R.Head(Say(enemy[2], name))
            local list, byName, immune = Read(enemy[1])
            local seen = Seen(name)
            for _, entry in ipairs(list) do
                if entry.mine then seen[entry.name] = true end
            end
            AddGone(list, byName, own)
            AddGone(list, byName, seen)
            table.sort(list, function(a, b) return a.name < b.name end)
            for _, entry in ipairs(list) do
                if R.Count() >= DEBUFF_ROWS then return true end
                if entry.off then
                    R.Add(entry.name, GetString(SI_LIBFURY_OFF), { color = T.BAD })
                else
                    local timed = entry.left > 0 and entry.left < 100
                    local color = timed and entry.left < DEBUFF_LATE and T.WARN or entry.mine and T.GOOD or T.TEXT
                    R.Add(entry.name, timed and Seconds(entry.left) or "+", { color = color })
                end
            end
            if immune and immune > 0 then
                R.Add(Say(SI_LIBFURY_EFFECT_IMMUNE, OFF_BALANCE), Seconds(immune), { color = T.MUTED })
            end
            if #list == 0 and not immune then R.Add(GetString(SI_LIBFURY_BOX_NO_DEBUFFS)) end
        end
        return #enemies > 0
    end
end

local barDebuffs, barsRead
local function BarDebuffs()
    local bars = S.Cached()
    if bars == barsRead then return barDebuffs end
    barDebuffs, barsRead = {}, bars
    for _, row in ipairs(bars.rows) do
        if row.kind == "debuff" then barDebuffs[row.name] = true end
    end
    return barDebuffs
end

local debBox = {
    key = "deb", title = SI_LIBFURY_BOX_DEBUFFS, tip = SI_LIBFURY_DEB_TIP, first = { -640, -330 },
}

function debBox.Make(A, piece)
    local Draw
    A.RowBox(piece, TICK, function(R)
        Draw = Draw or DebuffDrawer(A.Theme)
        return Draw(R, BarDebuffs())
    end)
end

Hud.Add(debBox)

-- Set timers: the sets you wear whose bonus has a cooldown
local SET_ROWS, SAME_PROC, SHORTEST = 8, 1, 3    -- seconds: hits of one proc count once; a learned cooldown is at least 3

-- Runs its events while on: Watch(on), Draw(R, sets).
local function SetTimers(name, T)
    local fired = {}             -- set name -> { at, start, gap }: gap = the shortest time seen between two procs
    local wearing = {}

    local function Seen(raw)
        if not raw or raw == "" then return end
        local set = L.Text.Clean(raw)
        if not wearing[set] then return end
        local now, seen = GetFrameTimeSeconds(), fired[set] or {}
        fired[set] = seen
        local again = seen.at ~= nil and now - seen.at < SAME_PROC
        seen.at = now
        if again then return end
        local gap = seen.start and now - seen.start
        if gap and gap >= SHORTEST then seen.gap = math.min(seen.gap or gap, gap) end
        seen.start = now
    end
    local FEEDS = {
        playerHit = function(_, _, abilityName) Seen(abilityName) end,
        playerEffect = function(changeType, _, effectName, _, _, _, _, _, _, _, _, _, _, _, _, sourceType)
            if changeType == EFFECT_RESULT_GAINED and sourceType == COMBAT_UNIT_TYPE_PLAYER then
                Seen(effectName)
            end
        end,
    }

    local function State(set)
        local seen = fired[set.name] or {}
        local cd = set.cd or (not set.timed and seen.gap)
        if cd and seen.start then
            local left = seen.start + cd - GetFrameTimeSeconds()
            if left <= 0 then return GetString(SI_LIBFURY_BOX_SET_READY), T.GOOD end
            return Seconds(left), T.WARN
        end
        if seen.at then
            return Say(SI_LIBFURY_BOX_SET_AGO, math.floor(GetFrameTimeSeconds() - seen.at)), T.TEXT
        end
        return GetString(SI_LIBFURY_BOX_SET_NOT_SEEN), T.MUTED
    end

    local on = false
    local W = {}
    function W.Watch(want)
        if want == on then return end
        on = want
        for feed, fn in pairs(FEEDS) do
            if want then FR.On(name, feed, fn) else FR.Off(name, feed) end
        end
    end
    function W.Draw(R, sets)
        wearing = {}
        for _, set in ipairs(sets) do
            wearing[set.name] = true
            local known = set.timed or set.cd or (fired[set.name] and fired[set.name].gap)
            if known and R.Count() < SET_ROWS then
                local text, color = State(set)
                R.Add(set.name, text, { color = color })
            end
        end
        return R.Count() > 0
    end
    return W
end

-- Every set you wear with its bonus active, or with a timed bonus.
local function WornSets()
    local list = {}
    for _, set in ipairs(L.Loadout.Sets()) do
        if set.active or set.timed then list[#list + 1] = set end
    end
    return list
end

local setsBox = {
    key = "sets", title = SI_LIBFURY_BOX_SETS, tip = SI_LIBFURY_SETS_TIP, first = { -640, -30 },
}

function setsBox.Make(A, piece)
    local timers
    A.RowBox(piece, TICK, function(R) return timers.Draw(R, WornSets()) end, function(on)
        timers = timers or SetTimers(A.name .. "_Hud_sets", A.Theme)
        timers.Watch(on)
    end)
end

Hud.Add(setsBox)

-- The same two boxes for a role toolset from before the one HUD, which brings its own box: cfg = { name, role, T, on(),
-- when(), moving(), makeBox(name), own(), sets() }. Each returns the function that applies a change of its settings.
local function Compat(kind, cfg, title, Draw, Also)
    local b, R
    RoleBox.Want(kind, cfg.role, function() return cfg.on() == true and cfg.when() == true end)
    local function Fill()
        local may = cfg.when() and RoleBox.Mine(kind, cfg.role)
        if not may and not cfg.moving() then return b.Show(false) end
        R.Begin()
        R.Done(Draw(R) and may == true)
    end
    local Loop = FR.Every(TICK, Fill)
    return function()
        local on = cfg.on() == true
        if on and not b then
            b = cfg.makeBox(cfg.name)
            R = RoleBox.Rows(cfg.T, b, cfg.name, { title = GetString(title) })
        end
        if b then b.Place() end
        if Also then Also(on) end
        Loop(on)
        if on then
            Fill()
        elseif b then
            b.Show(false)
        end
    end
end
function RoleBox.Debuffs(cfg)
    local Draw = DebuffDrawer(cfg.T)
    return Compat("debuffs", cfg, SI_LIBFURY_BOX_DEBUFFS, function(R) return Draw(R, cfg.own and cfg.own() or {}) end)
end
function RoleBox.Sets(cfg)
    local timers = SetTimers(cfg.name, cfg.T)
    local function Draw(R) return timers.Draw(R, cfg.sets and cfg.sets() or WornSets()) end
    return Compat("sets", cfg, SI_LIBFURY_BOX_SETS, Draw, timers.Watch)
end

-- Group buffs: one row per member, one column per buff you pick
local GRID = {
    { "Major Courage", SI_LIBFURY_GRID_MAJ_COURAGE }, { "Minor Courage", SI_LIBFURY_GRID_MIN_COURAGE },
    { "Powerful Assault", SI_LIBFURY_GRID_POWERFUL_ASSAULT }, { "Major Resolve", SI_LIBFURY_GRID_MAJ_RESOLVE },
    { "Major Slayer", SI_LIBFURY_GRID_MAJ_SLAYER }, { "Major Force", SI_LIBFURY_GRID_MAJ_FORCE },
    { "Minor Berserk", SI_LIBFURY_GRID_MIN_BERSERK }, { "Major Brutality", SI_LIBFURY_GRID_MAJ_BRUTALITY },
    { "Major Heroism", SI_LIBFURY_GRID_MAJ_HEROISM }, { "Major Prophecy", SI_LIBFURY_GRID_MAJ_PROPHECY },
    { "Major Savagery", SI_LIBFURY_GRID_MAJ_SAVAGERY }, { "Major Sorcery", SI_LIBFURY_GRID_MAJ_SORCERY },
    { "Minor Toughness", SI_LIBFURY_GRID_MIN_TOUGHNESS },
}
local GRID_START = { "Major Courage", "Minor Courage", "Powerful Assault", "Major Resolve", "Major Slayer", "Major Force", "Minor Berserk" }
Hud.GRID_START = GRID_START
local GRID_TICK, MEMBERS = 500, 12
local G = { row = 20, name = 156, col = 44, pad = 10, title = 22, head = 20 }

local GRID_LINES = {}
for i, buff in ipairs(GRID) do
    local name = Roles.Effect(buff[1])
    GRID_LINES[i] = { key = buff[1], name = name, short = buff[2] }
end
Hud.GRID = GRID_LINES

-- What a member has: name -> { mine, ends }.
local function Has(tag)
    local has = {}
    for _, e in ipairs(FR.Buffs(tag)) do
        local seen = has[e.name] or { ends = e.ending }
        has[e.name] = seen
        seen.mine, seen.ends = seen.mine or e.byMe, math.max(seen.ends, e.ending)
    end
    return has
end

-- The cells for as many columns and members as the grid had before, made ahead.
local function GridAhead(name, heads, rows, Head, RowCell)
    local NoteHeads = RoleBox.Ahead(name .. "Heads", function(i)
        if not heads[i] then Head(i):SetHidden(true) end
    end)
    local NoteRows = RoleBox.Ahead(name, function(r)
        if rows[r] then return end
        for i in ipairs(heads) do RowCell(r, i):SetHidden(true) end
        if rows[r] then rows[r].who:SetHidden(true) end
    end)
    return function(columns, members)
        NoteHeads(columns)
        NoteRows(members)
    end
end

-- The cells of the group grid, made when they are first needed.
local function AddGridCells(A, name, heads, rows, P)
    local function Cell(key, size, color, w, x, y)
        local cell = A.Label(name .. key, P.b.box, size, color, TEXT_ALIGN_CENTER)
        cell:SetDimensions(w, G.row)
        cell:SetAnchor(TOPLEFT, P.b.box, TOPLEFT, x, y)
        cell:SetMaxLineCount(1)
        return cell
    end
    -- Shows a cell; the game is told only what is new.
    local function Put(cell, text, color)
        if cell.furyText ~= text then
            cell.furyText = text
            cell:SetText(text)
        end
        if cell.furyColor ~= color then
            cell.furyColor = color
            A.Theme.Paint(cell, color)
        end
        cell:SetHidden(false)
    end
    local function Column(i) return G.pad + G.name + (i - 1) * G.col end
    local function Head(i)
        if heads[i] then return heads[i] end
        heads[i] = Cell("Head" .. i, 13, A.Theme.BLUE, G.col, Column(i), G.pad + G.title)
        A.Theme.Tip(heads[i], function() return Hud.Text(heads[i].furyLine.name) end)
        heads[i]:SetMouseEnabled(true)
        return heads[i]
    end
    local function Row(r)
        if rows[r] then return rows[r] end
        local who = Cell("Who" .. r, 15, A.Theme.SUB, G.name, G.pad, G.pad + G.title + G.head + (r - 1) * G.row)
        who:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        rows[r] = { who = who, cells = {} }
        return rows[r]
    end
    local function RowCell(r, i)
        local cells = Row(r).cells
        cells[i] = cells[i] or Cell("Cell" .. r .. "_" .. i, 14, A.Theme.GOOD, G.col, Column(i), G.pad + G.title + G.head + (r - 1) * G.row)
        return cells[i]
    end

    P.Put, P.Head, P.Row, P.RowCell = Put, Head, Row, RowCell
end

local function AddGridDrawing(A, heads, rows, P)
    local Put, Row, RowCell = P.Put, P.Row, P.RowCell

    -- Green = from you, blue = from someone else, red x = missing, a dash = dead or out of heal range.
    local function DrawMember(r, member, columns)
        local T, now = A.Theme, GetFrameTimeSeconds()
        local who = A.Who(member.tag)
        Put(Row(r).who, member.dead and Say(SI_LIBFURY_GRID_DEAD, who) or who, member.has and T.SUB or T.MUTED)
        for i in ipairs(columns) do
            local buff = member.has and member.has[columns.names[i]]
            local text, color = "x", T.BAD
            if not member.has then
                text, color = "-", T.MUTED
            elseif buff then
                local left = buff.ends - now
                text, color = left > 0 and left <= 99 and tostring(math.floor(left)) or "+", buff.mine and T.GOOD or T.BLUE
            end
            Put(RowCell(r, i), text, color)
        end
    end

    local function HidePast(members, columns)
        for i = columns + 1, #heads do heads[i]:SetHidden(true) end
        for r, row in ipairs(rows) do
            row.who:SetHidden(r > members)
            for i, cell in ipairs(row.cells) do cell:SetHidden(r > members or i > columns) end
        end
    end

    P.DrawMember, P.HidePast = DrawMember, HidePast
end

-- Who is in the grid.
local function AddGridMembers(A, P)
    local function MissesOne(member, columns)
        if not member.has then return true end
        for i in ipairs(columns) do
            if not member.has[columns.names[i]] then return true end
        end
        return false
    end

    local function Members(columns)
        local list = {}
        for i = 1, math.min(GetGroupSize(), MEMBERS) do
            local tag = GetGroupUnitTagByIndex(i)
            local member = { tag = tag, dead = IsUnitDead(tag) }
            if not member.dead and (AreUnitsEqual(tag, "player") or IsUnitInGroupSupportRange(tag)) then
                member.has = Has(tag)
            end
            if A.SV().moving or not A.SV().gridOnlyMissing or MissesOne(member, columns) then
                list[#list + 1] = member
            end
        end
        if #list == 0 and A.SV().moving then list[1] = { tag = "player", has = Has("player") } end
        return list
    end

    P.Members = Members
end

local function GridBox(A)
    local P = {}
    local name = A.name .. "_Hud_grid"
    local Note
    local heads, rows = {}, {}
    AddGridCells(A, name, heads, rows, P)
    AddGridDrawing(A, heads, rows, P)
    AddGridMembers(A, P)

    return function()
        P.b = A.MakeBox(name, "grid")
        local title = A.Label(name .. "Title", P.b.box, 16, A.Theme.BLUE)
        title:SetAnchor(TOPLEFT, P.b.box, TOPLEFT, G.pad, G.pad - 3)
        title:SetText(GetString(SI_LIBFURY_GRID_TITLE))
        Note = GridAhead(name, heads, rows, P.Head, P.RowCell)
        return P.b
    end, function()
        if not A.BoxShows("grid") then return P.b.Show(false) end
        local columns = { names = {} }
        for _, line in ipairs(GRID_LINES) do
            if A.LineOn("grid", line.key) then
                columns[#columns + 1] = line
                columns.names[#columns] = Hud.Text(line.name)
            end
        end
        local members = P.Members(columns)
        for i, line in ipairs(columns) do
            local head = P.Head(i)
            head.furyLine = line
            P.Put(head, GetString(line.short), A.Theme.BLUE)
        end
        for r, member in ipairs(members) do P.DrawMember(r, member, columns) end
        Note(#columns, #members)
        P.HidePast(#members, #columns)
        P.b.Size(2 * G.pad + G.name + #columns * G.col, 2 * G.pad + G.title + G.head + math.max(#members, 1) * G.row)
        P.b.Show(#members > 0)
    end
end

local gridBox = {
    key = "grid", title = SI_LIBFURY_GRID_TITLE, tip = SI_LIBFURY_GRID_TIP, lines = GRID_LINES, first = { 610, -360 },
    start = { tank = GRID_START, healer = GRID_START, dps = GRID_START }, defaults = { gridOnlyMissing = false },
    walk = { "gridOnlyMissing" },
    Make = function(A) A.LiveBox("grid", GRID_TICK, GridBox(A)) end,
}

function gridBox.Settings(A, off)
    local name, tip = GetString(SI_LIBFURY_GRID_ONLY_MISSING), GetString(SI_LIBFURY_GRID_ONLY_MISSING_TIP)
    return { shows = { A.Switch("gridOnlyMissing", name, tip, off) } }
end

Hud.Add(gridBox)

-- Meter: how much you stop
local BAR_WAIT = 2200            -- ms a bar may go without rising before its regen counts as stopped

local function ResistColor(value)
    if value < Defense.RESIST_CAP then return "TEXT" end
    if value <= Defense.RESIST_CAP + Defense.OVER_SMALL then return "GOOD" end
    return value <= Defense.RESIST_CAP + Defense.OVER_BIG and "WARN" or "BAD"
end
local function Resist(stat)
    return function(T)
        local value = GetPlayerStat(stat)
        return T.Num(value), ResistColor(value)
    end
end
local function Stopped(open, blocking)
    return function(T)
        local m = Defense.Mitigation()
        return T.Fmt("%.1f%% / %.1f%%", m[open] * 100, m[blocking] * 100)
    end
end
local HIT = 100000
local function HitLeft(open, blocking)
    return function(T)
        local m = Defense.Mitigation()
        return T.Fmt("%.1fk / %.1fk", HIT / 1000 * (1 - m[open]), HIT / 1000 * (1 - m[blocking])), "TEXT"
    end
end

-- Regen in combat, or that it stopped: its number is 0, or (with "Also watch the bar") the bar does not rise.
local rose = {}                  -- power type -> { last, at }
local function Rises(power)
    local now = GetFrameTimeMilliseconds()
    local current, max = GetUnitPower("player", power)
    local bar = rose[power] or { last = 0, at = now }
    rose[power] = bar
    if current > bar.last or current >= max then bar.at = now end
    bar.last = current
    return current >= max or now - bar.at <= BAR_WAIT
end
local function Regen(stat, power)
    return function(T, A)
        local value = GetPlayerStat(stat)
        if value <= 0 or (A.SV().meterWatchBar and not Rises(power)) then
            return GetString(SI_LIBFURY_STOPPED), "BAD"
        end
        return T.Num(value), "TEXT"
    end
end

local METER = {
    { key = "physical", name = SI_LIBFURY_PHYSICAL_RESIST, tip = SI_LIBFURY_PHYSICAL_RESIST_TIP, value = Resist(STAT_PHYSICAL_RESIST) },
    { key = "spell", name = SI_LIBFURY_SPELL_RESIST, tip = SI_LIBFURY_SPELL_RESIST_TIP, value = Resist(STAT_SPELL_RESIST) },
    { key = "health", name = SI_LIBFURY_MAX_HEALTH, tip = SI_LIBFURY_MAX_HEALTH_TIP,
        value = function(T) return T.Num(select(2, GetUnitPower("player", POWERTYPE_HEALTH))), "TEXT" end },
    { key = "critresist", name = SI_LIBFURY_CRIT_RESIST, tip = SI_LIBFURY_CRIT_RESIST_TIP,
        value = function(T) return T.Num(GetPlayerStat(STAT_CRITICAL_RESISTANCE)), "TEXT" end },
    { key = "mitigation", name = SI_LIBFURY_BLOCK_MITIGATION, tip = SI_LIBFURY_BLOCK_MITIGATION_TIP, value = function(T)
        local value = select(3, GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_MITIGATION)) or 0
        local over = value - Defense.BLOCK_CAP
        return T.Fmt("%.1f%%", value), over < -0.05 and "TEXT" or over <= 0.05 and "GOOD" or "BAD"
    end },
    { key = "cost", name = SI_LIBFURY_BLOCK_COST, tip = SI_LIBFURY_BLOCK_COST_TIP, value = function(T)
        return T.Num(select(2, GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_BLOCK_COST))), "TEXT"
    end },
    { key = "physStop", name = SI_LIBFURY_PHYSICAL_STOPPED, tip = SI_LIBFURY_PHYSICAL_STOPPED_TIP,
        value = Stopped("physOpen", "physBlock") },
    { key = "spellStop", name = SI_LIBFURY_SPELL_STOPPED, tip = SI_LIBFURY_SPELL_STOPPED_TIP, value = Stopped("spellOpen", "spellBlock") },
    { key = "physHit", name = SI_LIBFURY_PHYSICAL_HIT, tip = SI_LIBFURY_PHYSICAL_HIT_TIP, value = HitLeft("physOpen", "physBlock") },
    { key = "spellHit", name = SI_LIBFURY_SPELL_HIT, tip = SI_LIBFURY_SPELL_HIT_TIP, value = HitLeft("spellOpen", "spellBlock") },
    { key = "stamina", name = SI_LIBFURY_STAMINA_REGEN, tip = SI_LIBFURY_STAMINA_REGEN_TIP,
        value = Regen(STAT_STAMINA_REGEN_COMBAT, POWERTYPE_STAMINA) },
    { key = "magicka", name = SI_LIBFURY_MAGICKA_REGEN, tip = SI_LIBFURY_MAGICKA_REGEN_TIP,
        value = Regen(STAT_MAGICKA_REGEN_COMBAT, POWERTYPE_MAGICKA) },
}

-- A box whose lines each say their text and color: line.value(T, A, now).
local function ValueBox(A, piece, Also)
    A.RowBox(piece, TICK, function(R, now)
        local T = A.Theme
        for _, line in ipairs(piece.lines) do
            if A.LineOn(piece.key, line.key) then
                local text, color = line.value(T, A, now)
                if text then
                    R.Add(Hud.Text(line.label or line.name), text, { color = T[color or "GOOD"], tip = line.tip })
                end
            end
        end
        return R.Count() > 0
    end, Also)
end

local METER_START = { "physical", "spell", "mitigation", "cost" }
local meterBox = {
    key = "meter", title = SI_LIBFURY_METER_TITLE, tip = SI_LIBFURY_METER_TIP, lines = METER, first = { 320, -60 }, width = 290,
    start = { tank = METER_START, healer = METER_START, dps = METER_START }, defaults = { meterWatchBar = false, meterInventory = false },
    walk = { "meterInventory" },
}

function meterBox.Make(A, piece)
    local shown = false
    ValueBox(A, piece, function(on, b)
        local want = b ~= nil and on and A.SV().meterInventory == true
        if want == shown then return end
        shown = want
        local scene = SCENE_MANAGER:GetScene("inventory")
        if want then scene:AddFragment(b.fragment) else scene:RemoveFragment(b.fragment) end
    end)
end

function meterBox.Settings(A, off)
    return {
        shows = { A.Switch("meterWatchBar", GetString(SI_LIBFURY_WATCH_BAR), GetString(SI_LIBFURY_WATCH_BAR_TIP), off) },
        when = { A.Switch("meterInventory", GetString(SI_LIBFURY_METER_INVENTORY), GetString(SI_LIBFURY_METER_INVENTORY_TIP), off) },
    }
end

Hud.Add(meterBox)

-- Resources and horn
local LOW_POWER = 0.25
local function Power(power)
    return function()
        local current, max = GetUnitPower("player", power)
        local share = max > 0 and current / max or 0
        return Pct(share), share < LOW_POWER and "WARN" or "GOOD"
    end
end

-- Major Force on you from someone else: seconds left, or nil.
local function OthersForce()
    local now, force = GetFrameTimeSeconds(), Roles.EffectName("Major Force")
    for _, e in ipairs(FR.Buffs("player")) do
        if not e.byMe and e.name == force and e.ending > now then return e.ending - now end
    end
end

local RES = {
    { key = "magicka", name = SI_ATTRIBUTES2, value = Power(POWERTYPE_MAGICKA) },
    { key = "stamina", name = SI_ATTRIBUTES3, value = Power(POWERTYPE_STAMINA) },
    { key = "ultimate", name = SI_LIBFURY_ULTIMATE, value = function()
        local current, cost = GetUnitPower("player", POWERTYPE_ULTIMATE), S.Cached().ultCost
        if cost <= 0 then return tostring(current), "TEXT" end
        return current .. " / " .. cost, current >= cost and "GOLD" or "TEXT"
    end },
    { key = "horn", name = SI_LIBFURY_HORN, tip = SI_LIBFURY_HORN_TIP,
        label = function()
            local horn = S.Cached().horn
            return horn and zo_strformat(SI_ABILITY_NAME, GetAbilityName(horn.id)) or GetString(SI_LIBFURY_HORN)
        end,
        value = function()
            local horn = S.Cached().horn
            if not horn then return nil end
            local current = GetUnitPower("player", POWERTYPE_ULTIMATE)
            local cost = GetSlotAbilityCost(L.ULT_SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, horn.bar)
            if current >= cost then return GetString(SI_LIBFURY_BOX_SET_READY), "GOLD" end
            return current .. " / " .. cost, "TEXT"
        end },
    { key = "force", name = Roles.Effect("Major Force"), tip = SI_LIBFURY_FORCE_TIP, value = function()
        local left = OthersForce()
        if left then return Seconds(left), "BLUE" end
    end },
}
local RES_START = { "horn", "force" }
Hud.Add({
    key = "res", title = SI_LIBFURY_RES_TITLE, tip = SI_LIBFURY_RES_TIP, lines = RES, first = { 320, 230 },
    start = { tank = RES_START, healer = RES_START, dps = RES_START },
    Make = function(A, piece) ValueBox(A, piece) end,
})

-- Rhythm. o.aims = { light, casting }: the shares a role aims for, which color the line.
local function RhythmLine(which, Text)
    return function(_, A, now)
        local value = select(which, N.Rhythm(N.Fight(), now))
        if not value then return "-", "MUTED" end
        local aim = A.about.aims and (which == 1 and A.about.aims.light or which == 3 and A.about.aims.casting)
        return Text(value), aim and (value >= aim and "GOOD" or "WARN") or "GOOD"
    end
end
local RHYTHM = {
    { key = "skills", name = SI_LIBFURY_SKILLS_A_MINUTE, needs = { "casts" },
        value = RhythmLine(2, function(n) return tostring(zo_round(n)) end) },
    { key = "light", name = SI_LIBFURY_WITH_LIGHT, needs = { "casts" }, value = function(T, A, now)
        if A.SV().heavyBuild then return nil end   -- DPS Toolset: a build played with heavy attacks
        return RhythmLine(1, Pct)(T, A, now)
    end },
    { key = "casting", name = SI_LIBFURY_TIME_CASTING, needs = { "casts" }, value = RhythmLine(3, Pct) },
}
local RHYTHM_START = { "skills", "light", "casting" }
Hud.Add({
    key = "rhythm", title = SI_LIBFURY_RHYTHM, tip = SI_LIBFURY_RHYTHM_TIP, lines = RHYTHM, first = { 320, 370 },
    start = { tank = RHYTHM_START, healer = RHYTHM_START, dps = RHYTHM_START },
    Make = function(A, piece) ValueBox(A, piece) end,
})

-- Taunt list
local LIST_TICK, AREA_SOUND_AT = 100, 3
local Ta = Roles.Taunts

-- What a mob's row says: info, share of the bar, its color, and the color of the text. Dropped and missed taunts flash.
local function MobRow(T, sv, mob, now)
    local stacks = mob.stacks > 0 and string.format("x%d  ", mob.stacks) or ""
    local function Flash(since, word, color)
        local lit = math.floor((now - since) / 250) % 2 == 0
        return stacks .. GetString(word), 1, lit and color or T.STRIPE, lit and T.TEXT or color
    end
    if not mob.mine and mob.otherEnd and mob.immuneEnd <= now then
        local left = math.max(mob.otherEnd - now, 0)
        local share = (mob.otherLen or 0) > 0 and left / mob.otherLen or 0
        return Say(SI_LIBFURY_OTHER_TANK, zo_ceil(left / 1000)), share, T.EDGE, T.BLUE
    end
    if mob.immuneEnd > now then
        return Say(SI_LIBFURY_TAUNT_IMMUNE, zo_ceil((mob.immuneEnd - now) / 1000)), 1, T.EDGE, T.BLUE
    end
    if mob.noTauntAt and now - mob.noTauntAt <= Ta.LOST_SHOW then
        return Flash(mob.noTauntAt, SI_LIBFURY_NO_TAUNT, T.WARN)
    end
    if mob.lostAt then
        if mob.stolen and sv.tauntStolenBlue then return Flash(mob.lostAt, SI_LIBFURY_TAUNT_TAKEN, T.BLUE) end
        return Flash(mob.lostAt, SI_LIBFURY_TAUNT_LOST, T.BAD)
    end
    local left = math.max(mob.endMs - now, 0)
    return stacks .. Seconds(left / 1000), mob.lenMs > 0 and left / mob.lenMs or 0, left <= Ta.WARN_AT and T.WARN or T.SELECT, T.TEXT
end

-- One row: how many of your mobs an area taunt takes now, or the seconds until the next one is ready.
local function AreaRow(R, T, now)
    local ready, wait = Ta.AreaReady(now)
    if ready > 0 then
        R.Add(GetString(SI_LIBFURY_AREA_TAUNT), Say(SI_LIBFURY_N_READY, ready))
    elseif wait then
        R.Add(GetString(SI_LIBFURY_AREA_TAUNT), Seconds(wait), { color = T.TEXT })
    end
end

local LIST = {
    { key = "mobs", name = SI_LIBFURY_LIST_MINE, tip = SI_LIBFURY_LIST_TIP, needs = { "taunts" } },
    { key = "others", name = SI_LIBFURY_LIST_OTHERS, tip = SI_LIBFURY_LIST_OTHERS_TIP, needs = { "taunts" } },
    { key = "area", name = SI_LIBFURY_AREA_TAUNT, tip = SI_LIBFURY_LIST_AREA_TIP, needs = { "taunts" } },
}

-- The two sounds work with the list turned off too.
local function TauntSounds(A)
    local function On(sv) return (sv.tauntSoundOn or sv.areaSoundOn) and A.RoleOk("list" .. A.about.only) end
    N.User(function(Want)
        local sv = A.SV()
        if On(sv) then Want("taunts") end
        return sv.tauntSoundOn or sv.areaSoundOn
    end)
    local areaSounded = false
    local function Low(sv, mobs, now)
        local play = false
        for _, mob in pairs(mobs) do
            local left = mob.endMs - now
            if mob.mine and not mob.lostAt and not mob.fadedAt and left > 0 and left <= Ta.WARN_AT and not mob.warned
                and mob.immuneEnd <= now and (not sv.listPriority or Ta.Big(mob)) then
                mob.warned, play = true, true
            end
        end
        return play
    end
    Ta.OnStep(function(mobs, now)
        local sv = A.SV()
        if not On(sv) then return end
        if sv.tauntSoundOn and Low(sv, mobs, now) then Hud.Play(sv.tauntSound) end
        if not sv.areaSoundOn then return end
        local many = Ta.AreaReady(now) >= AREA_SOUND_AT
        if many and not areaSounded then Hud.Play(sv.tauntSound) end
        areaSounded = many
    end)
end

local listBox = {
    key = "list", title = SI_LIBFURY_LIST_TITLE, tip = SI_LIBFURY_LIST_BOX_TIP, lines = LIST, first = { 320, -360 }, width = 280,
    start = { tank = { "mobs" }, healer = { "mobs" }, dps = { "mobs" } },
    defaults = { listPriority = false, listMax = 6, tauntStolenBlue = false, tauntSoundOn = false, areaSoundOn = false,
        tauntSound = Hud.SOUND },
    walk = { "listPriority", "tauntStolenBlue", "tauntSoundOn", "tauntSound" },
}

function listBox.Make(A, piece)
    TauntSounds(A)
    A.RowBox(piece, LIST_TICK, function(R, now)
        local T, sv = A.Theme, A.SV()
        if sv.listLines.area then AreaRow(R, T, now) end
        local shown = 0
        for _, mob in ipairs((sv.listLines.mobs or sv.listLines.others) and Ta.Mobs(sv.listPriority, sv.listLines.others) or {}) do
            local wanted = sv.listLines.mobs or not mob.mine
            if wanted and shown < sv.listMax then
                shown = shown + 1
                local info, share, barColor, color = MobRow(T, sv, mob, now)
                R.Add(mob.name, info, { share = share, barColor = barColor, color = color, nameColor = color })
            end
        end
        return R.Count() > 0
    end)
end

function listBox.Settings(A, off)
    local names, keys = Hud.Sounds()
    local sound = A.Choice("tauntSound", GetString(SI_LIBFURY_W_WHICH_SOUND),
        GetString(SI_LIBFURY_W_WHICH_GAME_SOUND_PLAYS_PICKING_ONE), names, keys,
        function() return not (A.SV().tauntSoundOn or A.SV().areaSoundOn) end)
    sound.setFunc = function(key)
        A.SV().tauntSound = key
        Hud.Play(key)
    end
    return {
        shows = {
            A.Switch("listPriority", GetString(SI_LIBFURY_LIST_BIG), GetString(SI_LIBFURY_LIST_BIG_TIP)),
            A.Slider("listMax", GetString(SI_LIBFURY_MOST_ROWS), GetString(SI_LIBFURY_LIST_MAX_TIP), 1, 12, 1, off),
            A.Switch("tauntStolenBlue", GetString(SI_LIBFURY_LIST_BLUE), GetString(SI_LIBFURY_LIST_BLUE_TIP), off),
        },
        groups = { { heading = GetString(SI_LIBFURY_W_SOUND),
            A.Switch("tauntSoundOn", GetString(SI_LIBFURY_TAUNT_SOUND), GetString(SI_LIBFURY_TAUNT_SOUND_TIP)),
            A.Switch("areaSoundOn", GetString(SI_LIBFURY_AREA_SOUND), GetString(SI_LIBFURY_AREA_SOUND_TIP)), sound } },
    }
end

Hud.Add(listBox)
