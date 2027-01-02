-- Compare gear: save your numbers, change gear, see what changed. The same part on the Setup check tab
-- of every role toolset, with the numbers that role looks at.

local L = LibFury

local Compare = { rows = {} }
L.Compare = Compare
local COMPARE_PCT = { [STAT_CRITICAL_STRIKE] = true, [STAT_SPELL_CRITICAL] = true }
-- Penetration past an enemy's armor does nothing.
local CAPS = { [STAT_PHYSICAL_PENETRATION] = L.Roles.ENEMY_ARMOR, [STAT_SPELL_PENETRATION] = L.Roles.ENEMY_ARMOR }
local COMPARE_STATS = {
    healer = { STAT_SPELL_POWER, STAT_POWER, STAT_SPELL_CRITICAL, STAT_CRITICAL_STRIKE, STAT_MAGICKA_MAX,
        STAT_STAMINA_MAX, STAT_HEALTH_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_STAMINA_REGEN_COMBAT },
    dps = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL, STAT_PHYSICAL_PENETRATION,
        STAT_SPELL_PENETRATION, STAT_MAGICKA_MAX, STAT_STAMINA_MAX, STAT_HEALTH_MAX, STAT_MAGICKA_REGEN_COMBAT,
        STAT_STAMINA_REGEN_COMBAT },
}
-- A tank compares what keeps you standing: the fields of Roles.Defense.Read. pct = points of a percent, less = lower
-- is better, cap = more than this does nothing.
local TANK_STATS = {
    { key = "physical", name = GetString(SI_LIBFURY_PHYSICAL_RESIST), cap = true },
    { key = "spell", name = GetString(SI_LIBFURY_SPELL_RESIST), cap = true },
    { key = "block", name = GetString(SI_LIBFURY_BLOCK_MITIGATION), pct = true },
    { key = "blockCost", name = GetString(SI_LIBFURY_BLOCK_COST), less = true },
    { key = "health", name = GetString(SI_LIBFURY_MAX_HEALTH) },
    { key = "stamina", name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", STAT_STAMINA_MAX)) },
    { key = "magicka", name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", STAT_MAGICKA_MAX)) },
    { key = "critResist", name = GetString(SI_LIBFURY_CRIT_RESIST) },
}

local function ReadTank()
    local list, now = {}, L.Roles.Defense.Read()
    for i, stat in ipairs(TANK_STATS) do
        list[i] = { key = stat.key, name = stat.name, value = now[stat.key], pct = stat.pct, less = stat.less, cap = stat.cap }
    end
    return list
end

function Compare.Read(role)
    if role == "tank" then return ReadTank() end
    local list = {}
    for _, stat in ipairs(COMPARE_STATS[role] or {}) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        if name ~= "" then
            local value = GetPlayerStat(stat)
            if COMPARE_PCT[stat] then value = GetCriticalStrikeChance(value) end
            list[#list + 1] = { key = "s" .. stat, name = name, value = value, pct = COMPARE_PCT[stat] == true, cap = CAPS[stat] }
        end
    end
    return list
end

local function CompareRow(cfg)
    local row = Compare.rows[cfg.name]
    if row then return row end
    local T = cfg.T
    row = WINDOW_MANAGER:CreateControl(cfg.name, cfg.parent, CT_CONTROL)
    row:SetDimensions(330, 30)
    row.save = T.Button(cfg.name .. "Save", row, GetString(SI_LIBFURY_COMPARE_SAVE), function()
        local saved = { when = GetDateStringFromTimestamp(GetTimeStamp()) .. " " .. GetTimeString() }
        for _, entry in ipairs(Compare.Read(cfg.role)) do saved[entry.key] = entry.value end
        cfg.set(saved)
        cfg.redraw()
    end, GetString(SI_LIBFURY_COMPARE_SAVE_TIP))
    row.save:SetDimensions(190, 28)
    row.save:SetAnchor(LEFT, row, LEFT, 0, 0)
    row.clear = T.Button(cfg.name .. "Clear", row, GetString(SI_LIBFURY_W_CLEAR), function()
        cfg.set(nil)
        cfg.redraw()
    end, GetString(SI_LIBFURY_COMPARE_CLEAR_TIP))
    row.clear:SetDimensions(110, 28)
    row.clear:SetAnchor(LEFT, row.save, RIGHT, 10, 0)
    Compare.rows[cfg.name] = row
    return row
end

-- Green when the change helps you, red when it costs you, plain when it is all over a cap.
local function Kind(entry, old)
    local gain = entry.value - old
    if entry.cap then
        local cap = entry.cap == true and L.Roles.Defense.RESIST_CAP or entry.cap
        gain = math.min(entry.value, cap) - math.min(old, cap)
    end
    if gain == 0 then return nil end
    return (gain > 0) ~= (entry.less == true) and "good" or "bad"
end

function Compare.Fill(cfg)
    local T, Lines = cfg.T, cfg.L
    Lines.Add(GetString(SI_LIBFURY_COMPARE_GEAR), "title")
    Lines.Add(GetString(SI_LIBFURY_COMPARE_INTRO), "sub", 2)
    local saved = cfg.get()
    if Lines.Control then
        local row = CompareRow(cfg)
        row.clear:SetEnabled(saved ~= nil)
        Lines.Control(row, 8)
    end
    if not saved then
        Lines.Add(GetString(SI_LIBFURY_COMPARE_NONE), "sub")
        return
    end
    Lines.Add(string.format(GetString(SI_LIBFURY_COMPARE_SAVED_WHEN), saved.when or ""), "sub")
    local function Text(entry, value)
        if entry.pct then return T.Fmt("%.1f%%", value) end
        return T.Num(zo_round(value))
    end
    Lines.Heads(GetString(SI_LIBFURY_H_SAVED), GetString(SI_LIBFURY_H_NOW), GetString(SI_LIBFURY_H_CHANGE))
    for _, entry in ipairs(Compare.Read(cfg.role)) do
        local old = saved[entry.key]
        if old then
            local diff = entry.value - old
            local change = { GetString(SI_LIBFURY_COMPARE_SAME), "muted" }
            if math.abs(diff) >= 0.05 then
                change = { (diff > 0 and "+" or "-") .. Text(entry, math.abs(diff)), Kind(entry, old) }
            end
            Lines.Row(entry.name, { Text(entry, old), Text(entry, entry.value), change },
                string.format(GetString(SI_LIBFURY_COMPARE_LINE), entry.name, Text(entry, old), Text(entry, entry.value), change[1]))
        end
    end
end
