-- Missing your buffs: for each buff that your skills, sets and passives give the group, who in heal range does not
-- have it. What you give is read from your bars and gear (Skills.lua), so every role has its own rows.

local L = LibFury
local Roles, Hud = L.Roles, L.Roles.Pieces
local FR, S = L.Fight, Roles.Skills

local TICK = 1000
local MAX_ROWS = 12
local NAME_ROOM = 26             -- letters of names that fit in a row; the rest is a number, and in the hover text

-- Which tick a giver of a buff belongs to: a set has its name there, a skill or passive its ability id.
local function GiverLine(sk, giver)
    if type(giver) == "string" then return "sets" end
    local info = sk.info[giver]
    if not info then return "passives" end
    return info.ult and "ults" or "skills"
end

-- Is this buff one to show, and does it only run now and then (an ultimate, a set with a cooldown)?
local function Wanted(A, sk, row)
    local wanted, always = false, false
    for giver in pairs(row.givers) do
        local line = GiverLine(sk, giver)
        if A.LineOn("gaps", line) then
            wanted = true
            always = always or not (line == "ults" or line == "sets" and sk.limits[giver] ~= nil)
        end
    end
    return wanted, not always
end

-- The others in your group who live and are in heal range, and how many are out of it: of those the game tells too little.
local function Others()
    local near, far = {}, 0
    for _, tag in ipairs(GetGroupSize() > 0 and FR.GroupTags() or {}) do
        if not AreUnitsEqual(tag, "player") and IsUnitOnline(tag) and not IsUnitDead(tag) then
            if IsUnitInGroupSupportRange(tag) then near[#near + 1] = tag else far = far + 1 end
        end
    end
    return near, far
end

local function FromYou(tag, name)
    for _, e in ipairs(FR.Buffs(tag)) do
        if e.byMe and e.name == name then return true end
    end
    return false
end

local function Running(near, name)
    if FromYou("player", name) then return true end
    for _, tag in ipairs(near) do
        if FromYou(tag, name) then return true end
    end
    return false
end

-- As many names as fit, then how many more.
local function Short(names)
    local text = names[1]
    for i = 2, #names do
        local longer = text .. ", " .. names[i]
        if ZoUTF8StringLength(longer) > NAME_ROOM then
            return string.format("%s +%d", text, #names - i + 1)
        end
        text = longer
    end
    return text
end

local LINES = {
    { key = "skills", name = SI_LIBFURY_GAPS_SKILLS, tip = SI_LIBFURY_GAPS_SKILLS_TIP },
    { key = "ults", name = SI_LIBFURY_GAPS_ULTS, tip = SI_LIBFURY_GAPS_ULTS_TIP },
    { key = "sets", name = SI_LIBFURY_GAPS_SETS, tip = SI_LIBFURY_GAPS_SETS_TIP },
    { key = "passives", name = SI_LIBFURY_GAPS_PASSIVES, tip = SI_LIBFURY_GAPS_PASSIVES_TIP },
    { key = "far", name = SI_LIBFURY_ALERT_RANGE, tip = SI_LIBFURY_GAPS_FAR_TIP },
}
local START = { "skills", "ults", "sets", "passives", "far" }

local gapsBox = {
    key = "gaps", group = 1, title = SI_LIBFURY_GAPS_TITLE, tip = SI_LIBFURY_GAPS_TIP, lines = LINES, first = { 590, 330 },
    width = 360, start = { tank = START, healer = START, dps = START }, defaults = { gapsOnlyMissing = false },
    walk = { "gapsOnlyMissing" },
}

function gapsBox.Make(A, piece)
    local full, tips = {}, {}    -- buff -> the hover text with every name, and the function that gives it
    local function Tip(name)
        tips[name] = tips[name] or function() return full[name] end
        return tips[name]
    end

    local function Row(R, name, near)
        local T, missing = A.Theme, {}
        for _, tag in ipairs(near) do
            if not FR.Names(tag)[name] then missing[#missing + 1] = A.Who(tag) end
        end
        if #missing == 0 then
            if not A.SV().gapsOnlyMissing then R.Add(name, GetString(SI_LIBFURY_GAPS_EVERYONE)) end
            return
        end
        full[name] = string.format(GetString(SI_LIBFURY_GAPS_WHO), name) .. "\n" .. table.concat(missing, "\n")
        local text = #missing == #near and #near > 1 and GetString(SI_LIBFURY_GAPS_NOBODY) or Short(missing)
        R.Add(name, text, { color = T.BAD, tip = Tip(name) })
    end

    A.RowBox(piece, TICK, function(R)
        local near, far = Others()
        local sk = S.Cached()
        for _, row in ipairs(#near > 0 and sk.rows or {}) do
            if row.kind == "buff" and R.Count() < MAX_ROWS then
                local wanted, nowAndThen = Wanted(A, sk, row)
                if wanted and (not nowAndThen or Running(near, row.name)) then Row(R, row.name, near) end
            end
        end
        if far > 0 and A.LineOn("gaps", "far") then
            R.Add(GetString(SI_LIBFURY_ALERT_RANGE), tostring(far), { color = A.Theme.MUTED, tip = SI_LIBFURY_GAPS_FAR_TIP })
        end
        if R.Count() == 0 and A.SV().moving then R.Add(GetString(SI_LIBFURY_GAPS_NONE)) end
        return R.Count() > 0
    end)
end

function gapsBox.Settings(A, off)
    return { shows = { A.Switch("gapsOnlyMissing", GetString(SI_LIBFURY_GAPS_ONLY), GetString(SI_LIBFURY_GAPS_ONLY_TIP), off) } }
end

Hud.Add(gapsBox)
