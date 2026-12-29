-- /fcheck, a self-test of the whole set. Lists LibFury and every Fury addon in the AddOns folder with
-- its version, and says which are turned off, which did not load, and what each of those is missing (a
-- library that is not installed, turned off, or too old).

local L = LibFury
local FurySay = L.inner.FurySay

local function CheckVersion(n)
    local s = tostring(n or 0)
    if #s == 10 then return s:sub(1, 4) .. "." .. s:sub(5, 6) .. "." .. s:sub(7, 8) .. "." .. s:sub(9, 10) end
    return s
end

local function CheckName(title)
    local plain = title:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("v?%d%d%d%d%.%d%d%.%d%d%.%d%d", "")
    return zo_strtrim(plain)
end

-- One note per library the addon needs that is missing, off or too old. Returns true when the addon
-- is built on LibFury: only such an addon reports in through LibFury:New.
local function CheckNeeds(AM, i, notes)
    local usesLib = false
    for j = 1, AM:GetAddOnNumDependencies(i) do
        local dep, exists, active, minVersion, version = AM:GetAddOnDependencyInfo(i, j)
        if dep == "LibFury" then usesLib = true end
        if not exists then
            notes[#notes + 1] = string.format(GetString(SI_LIBFURY_CHECK_NEED_MISSING), dep)
        elseif not active then
            notes[#notes + 1] = string.format(GetString(SI_LIBFURY_CHECK_NEED_OFF), dep)
        elseif (version or 0) < (minVersion or 0) then
            notes[#notes + 1] = string.format(GetString(SI_LIBFURY_CHECK_NEED_NEWER),
                dep, CheckVersion(minVersion), CheckVersion(version))
        end
    end
    return usesLib
end

local function CheckRow(AM, i, plain, enabled, state, reports)
    local row = { name = plain, version = CheckVersion(AM:GetAddOnVersion(i)), state = "ok", notes = {} }
    if not enabled then
        row.state = "off"
        return row
    end
    local usesLib = CheckNeeds(AM, i, row.notes)
    if state ~= ADDON_STATE_ENABLED or #row.notes > 0 then
        row.state = "failed"
    elseif usesLib and not reports then
        row.state = "silent"
    end
    return row
end

function L:Check()
    local AM = GetAddOnManager()
    local stealth = L:IsStealth()
    local reported = {}
    for _, entry in ipairs(L.all) do reported[entry.name] = true end
    local rows, problems = {}, 0
    for i = 1, AM:GetNumAddOns() do
        local name, title, _, _, enabled, state = AM:GetAddOnInfo(i)
        local isLib = name == "LibFury"
        local plain = (isLib or name:sub(1, 5) == "Furys") and CheckName(title)
        local hidden = plain and stealth and (L.private[plain] or not (isLib or reported[plain]))
        if plain and not hidden then
            local row = CheckRow(AM, i, plain, enabled, state, reported[plain])
            if row.state == "failed" or row.state == "silent" then problems = problems + 1 end
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b) return a.name < b.name end)
    return rows, problems
end

local CHECK_LINE = {
    ok = SI_LIBFURY_CHECK_OK, off = SI_LIBFURY_CHECK_OFF,
    failed = SI_LIBFURY_CHECK_NOT_LOADED, silent = SI_LIBFURY_CHECK_SILENT,
}

local CHECK_FAIL_COLOR = ZO_ColorDef:New("FF6A5A")   -- failed or silent rows in /fcheck
local function CheckSlash()
    local rows, problems = L:Check()
    FurySay(GetString(SI_LIBFURY_CHECK_HEAD))
    for _, row in ipairs(rows) do
        local line = string.format(GetString(CHECK_LINE[row.state]), row.name, row.version)
        if row.state == "failed" or row.state == "silent" then line = CHECK_FAIL_COLOR:Colorize(line) end
        FurySay("  " .. line)
        for _, note in ipairs(row.notes) do FurySay("      " .. note) end
    end
    if problems == 0 then
        FurySay(string.format(GetString(SI_LIBFURY_CHECK_ALL_GOOD), #rows))
    else
        FurySay(string.format(GetString(SI_LIBFURY_CHECK_PROBLEMS), problems))
    end
end
L.inner.CheckSlash = CheckSlash
