-- Compare gear: save your numbers, change gear, see what changed. The same part on the Setup check tab
-- of every role toolset, with the numbers that role looks at.

local L = LibFury

local Compare = { rows = {} }
L.Compare = Compare
local COMPARE_PCT = { [STAT_CRITICAL_STRIKE] = true, [STAT_SPELL_CRITICAL] = true }
local COMPARE_STATS = {
    healer = { STAT_SPELL_POWER, STAT_POWER, STAT_SPELL_CRITICAL, STAT_CRITICAL_STRIKE, STAT_MAGICKA_MAX,
        STAT_STAMINA_MAX, STAT_HEALTH_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_STAMINA_REGEN_COMBAT },
    dps = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL, STAT_PHYSICAL_PENETRATION,
        STAT_SPELL_PENETRATION, STAT_MAGICKA_MAX, STAT_STAMINA_MAX, STAT_HEALTH_MAX, STAT_MAGICKA_REGEN_COMBAT,
        STAT_STAMINA_REGEN_COMBAT },
}

function Compare.Read(role)
    local list = {}
    for _, stat in ipairs(COMPARE_STATS[role] or {}) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        if name ~= "" then
            local value = GetPlayerStat(stat)
            if COMPARE_PCT[stat] then value = GetCriticalStrikeChance(value) end
            list[#list + 1] = { key = "s" .. stat, name = name, value = value, pct = COMPARE_PCT[stat] == true }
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
    for _, entry in ipairs(Compare.Read(cfg.role)) do
        local old = saved[entry.key]
        if old then
            local diff = entry.value - old
            local change, kind
            if math.abs(diff) < 0.05 then
                change = GetString(SI_LIBFURY_COMPARE_SAME)
            elseif diff > 0 then
                change, kind = "+" .. Text(entry, diff), "good"
            else
                change, kind = "-" .. Text(entry, -diff), "bad"
            end
            Lines.Add(string.format(GetString(SI_LIBFURY_COMPARE_LINE), entry.name, Text(entry, old), Text(entry, entry.value), change),
                kind)
        end
    end
end
