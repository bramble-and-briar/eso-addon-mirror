-- What you keep up: everything your bars, gear and group give that has a time, for every role.

local L = LibFury
local Roles, Hud = L.Roles, L.Roles.Pieces
local N, S = Roles.Now, Roles.Skills

local TICK, MAX_ROWS = 500, 18
local LATE_MS = 3000             -- the seconds turn orange from here
local GOOD = 0.8                 -- kept up this share of a finished fight: green
local VERVE_TOTAL = 100000       -- Ink-Scribe's Verve: healing for one Crux

local function Say(id, ...) return string.format(GetString(id), ...) end
local function Pct(share) return zo_round(share * 100) .. "%" end

-- One thing you keep up. In a fight: the seconds left and how much of the fight it was up; after it: the share.
local function Row(R, T, c, row, now)
    local share = (c.looks or 0) > 0 and (c.up[row.key] or 0) / c.looks or nil
    if c.over then
        if not share then return R.Add(row.name, "-", { color = T.MUTED }) end
        return R.Add(row.name, Pct(share), { color = share >= GOOD and T.GOOD or T.WARN })
    end
    local left, percent = S.Left(row, now), share and "  " .. Pct(share) or ""
    if left > 0 then
        local info = Say(SI_LIBFURY_SECONDS_SHORT, math.ceil(left / 1000)) .. percent
        return R.Add(row.name, info, { color = left <= LATE_MS and T.WARN or T.GOOD })
    end
    if c.nowUp and c.nowUp[row.key] then return R.Add(row.name, GetString(SI_LIBFURY_IS_ON) .. percent) end
    R.Add(row.name, GetString(SI_LIBFURY_OFF) .. percent, { color = T.BAD })
end

-- The rows of one kind; shown = the names that have a row already.
local function Kind(kind)
    return function(R, T, c, now, sk, shown)
        for _, row in ipairs(kind == "own" and sk.timed or sk.rows) do
            if row.kind == kind and not shown[row.name] and R.Count() < MAX_ROWS then
                shown[row.name] = true
                Row(R, T, c, row, now)
            end
        end
    end
end

local function Took(R, T, c, now)
    local names = {}
    for name in pairs(c.took) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local took = c.took[name]
        local wait = N.SYN_WAIT - (now - took.at)
        if wait > 0 then
            R.Add(name, Say(SI_LIBFURY_KEEP_TOOK_WAIT, math.ceil(wait / 1000), took.n), { color = T.WARN })
        else
            R.Add(name, Say(SI_LIBFURY_KEEP_TOOK_READY, took.n))
        end
    end
end

-- A set that overheal triggers: its name and what it did, or that you do not wear it.
local function SetRow(setId, Text)
    return function(R, T, c, now, sk)
        local worn = S.WearsSet(sk, setId, 5)
        R.Add(Roles.SetName(setId), worn and Text(c.oh, now) or GetString(SI_LIBFURY_NOT_WORN), { color = worn and T.GOOD or T.MUTED })
    end
end

local function Overflow(R, _, c) R.Add(GetString(SI_LIBFURY_OVERFLOW), Say(SI_LIBFURY_GIVEN_COUNT, c.oh.flow)) end

local LINES = {
    { key = "own", name = SI_LIBFURY_KEEP_OWN, tip = SI_LIBFURY_KEEP_OWN_TIP, needs = { "keep" }, Draw = Kind("own") },
    { key = "debuffs", name = SI_LIBFURY_KEEP_DEBUFFS, tip = SI_LIBFURY_KEEP_DEBUFFS_TIP, needs = { "keep" }, Draw = Kind("debuff") },
    { key = "sets", name = SI_LIBFURY_KEEP_SETS, tip = SI_LIBFURY_KEEP_SETS_TIP, needs = { "keep" }, Draw = Kind("set") },
    { key = "charges", name = SI_LIBFURY_CHG_LINE, tip = SI_LIBFURY_CHG_LINE_TIP, Draw = function(R, T) Roles.Charges.Draw(R, T) end },
    { key = "took", name = SI_LIBFURY_KEEP_TOOK, tip = SI_LIBFURY_KEEP_TOOK_TIP, needs = { "took" }, Draw = Took },
    { key = "hots", role = "healer", name = SI_LIBFURY_KEEP_HOTS, tip = SI_LIBFURY_KEEP_HOTS_TIP, needs = { "keep" }, Draw = Kind("hot") },
    { key = "buffs", role = "healer", name = SI_LIBFURY_KEEP_BUFFS, tip = SI_LIBFURY_KEEP_BUFFS_TIP, needs = { "keep" },
        Draw = Kind("buff") },
    { key = "synergies", role = "healer", name = SI_LIBFURY_KEEP_GIVE, tip = SI_LIBFURY_KEEP_SYNERGIES_TIP, needs = { "keep" },
        Draw = Kind("synergy") },
    { key = "verve", role = "healer", name = SI_LIBFURY_VERVE, tip = SI_LIBFURY_VERVE_TIP, needs = { "healing" }, Draw = function(R, _, c)
        R.Add(GetString(SI_LIBFURY_VERVE), Pct(c.oh.verve / VERVE_TOTAL) .. "  " .. Say(SI_LIBFURY_CRUX_COUNT, c.oh.crux))
    end },
    { key = "cure", role = "healer", name = function() return Roles.SetName(Roles.SET_SPELL_POWER_CURE) end, tip = SI_LIBFURY_CURE_TIP,
        needs = { "healing" }, Draw = SetRow(Roles.SET_SPELL_POWER_CURE, function(oh) return Say(SI_LIBFURY_GIVEN_COUNT, oh.cure) end) },
    { key = "maelstrom", role = "healer", name = function() return Roles.SetName(Roles.SET_MALIGALIG) end, tip = SI_LIBFURY_MAELSTROM_TIP,
        needs = { "healing" }, Draw = SetRow(Roles.SET_MALIGALIG, function(oh, now)
            local wait = N.MAELSTROM_CD - (now - oh.maelAt)
            if wait > 0 then return Say(SI_LIBFURY_COOLDOWN_COUNT, math.ceil(wait / 1000), oh.mael) end
            return Say(SI_LIBFURY_READY_COUNT, oh.mael)
        end) },
    { key = "overflow", role = "healer", name = SI_LIBFURY_OVERFLOW, tip = SI_LIBFURY_OVERFLOW_TIP, needs = { "healing" },
        Draw = Overflow },
}

local keepBox = {
    key = "keep", title = SI_LIBFURY_KEEP_TITLE, tip = SI_LIBFURY_KEEP_BOX_TIP, lines = LINES, first = { 610, -20 },
    start = { tank = { "own", "debuffs" }, healer = { "hots", "buffs", "debuffs", "synergies", "sets" }, dps = { "own" } },
}

function keepBox.Make(A, piece)
    A.RowBox(piece, TICK, function(R, now)
        local T, c = A.Theme, N.Fight()
        local sk, shown = c.sk or S.Cached(), {}
        for _, line in ipairs(A.HudLines("keep")) do
            if A.LineOn("keep", line.key) then line.Draw(R, T, c, now, sk, shown) end
        end
        if R.Count() == 0 then R.Add(GetString(SI_LIBFURY_KEEP_NOTHING_YET)) end
        return true
    end)
end

Hud.Add(keepBox)
