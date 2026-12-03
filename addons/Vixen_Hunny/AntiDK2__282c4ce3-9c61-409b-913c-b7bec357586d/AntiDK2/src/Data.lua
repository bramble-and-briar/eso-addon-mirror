--[[---------------------------------------------------------------------------
    AntiDK2 - Data (LibESQL)

      Data.Ability(id)        { name, icon, durationMs } via the `abilities`
                              table (primary-key lookup, no scan needed)
      Data.IsDKAbility(id)    hard-coded ids + every id LibESQL found by name
      Data.BuildCatalog()     async name -> id resolution, cached per API version
      Data.SaveEncounters()   writes rows into the saved table antidk_encounters
      Data.History*()         SQL summaries for /antidk history
      antidk_threats          live table of the current radar, for the ESQL window
-----------------------------------------------------------------------------]]

local ADK  = AntiDK2
local Data = ADK.Data
local E    = LibESQL

local HISTORY_TABLE = "antidk_encounters"
local HISTORY_COLUMNS = {
    "at INT", "zone TEXT", "enemy TEXT", "damage INT", "hits INT", "top_ability TEXT",
    "wings INT", "whips_empowered INT", "lashes INT", "corrosive_ms INT",
    "rocks INT", "fossilize INT", "standard INT", "killed_me BOOL", "fight_id INT",
}

Data.catalog      = {}      -- [abilityId] = true, filled by BuildCatalog
Data.catalogCount = 0
Data.catalogState = "idle"  -- idle | building | ready | failed | off

function Data.HasESQL()
    return type(E) == "table" and type(E.Select) == "function"
end

-- ── Ability info ─────────────────────────────────────────────────────────────
local infoCache = {}

function Data.Ability(id)
    if not id then return nil end
    local c = infoCache[id]
    if c then return c end
    local info
    if Data.HasESQL() then
        local rows = E.Select("SELECT name, icon, duration_ms FROM abilities WHERE id = ?", { id })
        local r = rows and rows[1]
        if r then info = { name = r.name, icon = r.icon, durationMs = r.duration_ms or 0 } end
    end
    if not info then
        info = {
            name       = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id) or ""),
            icon       = GetAbilityIcon(id),
            durationMs = GetAbilityDuration and GetAbilityDuration(id) or 0,
        }
    end
    if not info.name or info.name == "" then info.name = "#" .. tostring(id) end
    if not info.icon or info.icon == "" then info.icon = "/esoui/art/icons/icon_missing.dds" end
    infoCache[id] = info
    return info
end

function Data.Icon(id) local i = Data.Ability(id); return i and i.icon end
function Data.Name(id) local i = Data.Ability(id); return i and i.name or "" end

-- ── DK catalog ───────────────────────────────────────────────────────────────
-- true when the source of this ability should be treated as a Dragonknight
function Data.IsDKAbility(id)
    if ADK.CORE_DK_IDS[id] then return true end
    if Data.catalog[id] then
        return not ADK.Get("catalogPvPOnly") or ADK.InPvPZone()
    end
    return false
end

local function LoadCatalog(ids)
    Data.catalog, Data.catalogCount = {}, 0
    for _, id in ipairs(ids) do
        Data.catalog[id] = true
        Data.catalogCount = Data.catalogCount + 1
    end
end

function Data.BuildCatalog(force)
    if not ADK.Get("deepCatalog") then Data.catalogState = "off" return end
    if not Data.HasESQL() or type(E.QueryAsync) ~= "function" then Data.catalogState = "failed" return end
    if Data.catalogState == "building" then return end

    local api   = GetAPIVersion()
    local cache = ADK.savedVars and ADK.savedVars.catalog
    if not force and cache and cache.api == api and type(cache.ids) == "table" then
        LoadCatalog(cache.ids)
        Data.catalogState = "ready"
        return
    end

    local names = ADK.DK_SKILL_NAMES
    local marks = {}
    for i = 1, #names do marks[i] = "?" end
    local sql = "SELECT id FROM abilities WHERE name IN (" .. table.concat(marks, ", ") .. ")"

    Data.catalogState = "building"
    E.QueryAsync(sql, function(res, err)
        if not res then
            Data.catalogState = "failed"
            ADK.Msg("DK catalog lookup failed: " .. tostring(err))
            return
        end
        local ids = {}
        for _, row in ipairs(res.rows or {}) do
            if row[1] then ids[#ids + 1] = row[1] end
        end
        LoadCatalog(ids)
        if ADK.savedVars then ADK.savedVars.catalog = { api = api, ids = ids } end
        Data.catalogState = "ready"
        ADK.Msg(string.format("DK catalog ready: %s ability ids from %d skill names.",
            ADK.Colorize(ADK.Theme().a1, Data.catalogCount), #names))
    end, { params = names })
end

-- ── Encounter history (saved SQL table) ──────────────────────────────────────
local historyReady = false

function Data.InitHistory()
    if not Data.HasESQL() or type(E.CreateTable) ~= "function" then return end
    local function setup()
        local ok, err = E.CreateTable(HISTORY_TABLE, HISTORY_COLUMNS, true)
        if ok == nil then ADK.Error("History table", err) return end
        historyReady = true
        local days = ADK.Get("historyDays") or 30
        E.Delete(HISTORY_TABLE, "at < ?", { GetTimeStamp() - days * 86400 })
    end
    if E.loaded then setup() else E.RegisterCallback("Loaded", setup) end
end

function Data.HistoryReady() return historyReady end

--- rows: array of row objects keyed by HISTORY_COLUMNS names
function Data.SaveEncounters(rows)
    if not historyReady or not ADK.Get("saveHistory") or #rows == 0 then return end
    local n, err = E.Insert(HISTORY_TABLE, rows)
    if not n then ADK.Error("History save", err) end
end

function Data.HistoryTop(limit)
    if not historyReady then return {} end
    return E.Select([[
        SELECT enemy, SUM(damage) AS damage, COUNT(*) AS fights,
               SUM(CASE WHEN killed_me THEN 1 ELSE 0 END) AS kills,
               SUM(wings) AS wings, SUM(whips_empowered) AS whips, SUM(rocks + fossilize) AS stuns
        FROM antidk_encounters
        GROUP BY enemy
        ORDER BY damage DESC
        LIMIT ?]], { limit or 5 }) or {}
end

function Data.HistoryTotals()
    if not historyReady then return nil end
    local rows = E.Select([[
        SELECT COUNT(DISTINCT enemy) AS enemies, COUNT(DISTINCT fight_id) AS fights,
               SUM(damage) AS damage, SUM(CASE WHEN killed_me THEN 1 ELSE 0 END) AS deaths
        FROM antidk_encounters]])
    return rows and rows[1]
end

function Data.HistoryTopAbility()
    if not historyReady then return nil end
    return E.Scalar([[
        SELECT top_ability FROM antidk_encounters
        WHERE top_ability IS NOT NULL
        GROUP BY top_ability ORDER BY COUNT(*) DESC LIMIT 1]])
end

function Data.ClearHistory()
    if not historyReady then return 0 end
    return E.Delete(HISTORY_TABLE) or 0
end

-- ── Live radar table for the ESQL window ─────────────────────────────────────
function Data.RegisterLiveTable()
    if not Data.HasESQL() or type(E.RegisterTable) ~= "function" then return end
    pcall(E.RegisterTable, {
        name    = "antidk_threats",
        desc    = "AntiDK2: Dragonknights currently on the radar",
        live    = true,
        columns = {
            { "enemy",        "text", "Enemy name" },
            { "damage",       "int",  "Damage they dealt to you this fight" },
            { "hits",         "int",  "Hits on you this fight" },
            { "whip_stacks",  "int",  "Seething Fury stacks (0-3)" },
            { "lash_stacks",  "int",  "Flame Lash stacks (0-5)" },
            { "wings",        "int",  "Wing Buffets on you" },
            { "last_ability", "text", "Last DK ability that hit you" },
            { "idle_s",       "num",  "Seconds since their last hit" },
        },
        build = function(rows)
            local now = ADK.Now()
            for _, e in pairs(ADK.Trackers.GetEnemies()) do
                rows[#rows + 1] = {
                    enemy = e.name, damage = e.damage, hits = e.hits,
                    whip_stacks = e.whip, lash_stacks = e.lash, wings = e.wings,
                    last_ability = e.lastAbility and Data.Name(e.lastAbility) or nil,
                    idle_s = (now - e.lastSeen) / 1000,
                }
            end
        end,
    })
end
