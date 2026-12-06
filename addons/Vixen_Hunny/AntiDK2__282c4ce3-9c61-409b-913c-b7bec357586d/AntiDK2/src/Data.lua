--[[---------------------------------------------------------------------------
    AntiDK2 - Data (ability info + LibESQL history)

      Data.Ability(id)        { name, icon, durationMs } straight from the game
                              API. AntiDK2 never reads LibESQL's `abilities`
                              table, so it can never start an ability scan.
      Data.IsDKAbility(id)    hard-coded ids + ids learned by name as they hit you
      Data.BuildCatalog()     clears the learned-id cache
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

Data.catalog      = {}      -- [abilityId] = true/false, learned as ids hit you
Data.catalogCount = 0
Data.catalogState = "on demand"  -- on demand | off

function Data.HasESQL()
    return type(E) == "table" and type(E.Select) == "function"
end

-- ── Ability info ─────────────────────────────────────────────────────────────
local infoCache = {}

function Data.Ability(id)
    if not id then return nil end
    local c = infoCache[id]
    if c then return c end
    -- game API only: no LibESQL `abilities` table, no scan
    local info = {
        name       = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id) or ""),
        icon       = GetAbilityIcon(id),
        durationMs = GetAbilityDuration and GetAbilityDuration(id) or 0,
    }
    if not info.name or info.name == "" then info.name = "#" .. tostring(id) end
    if not info.icon or info.icon == "" then info.icon = "/esoui/art/icons/icon_missing.dds" end
    infoCache[id] = info
    return info
end

function Data.Icon(id) local i = Data.Ability(id); return i and i.icon end
function Data.Name(id) local i = Data.Ability(id); return i and i.name or "" end

-- ── DK catalog ───────────────────────────────────────────────────────────────
-- Learned on demand: the first time an ability id hits you, its name is
-- checked against ADK.DK_SKILL_NAMES and the answer is cached for that id.
-- This replaces the old "WHERE name IN (...)" query over the whole abilities
-- table, which made LibESQL read (and, on PC, keep in memory) the name of
-- every ability in the game. Now only ids you are actually hit by are ever
-- looked at, so the cache stays at a few hundred entries.
local DK_NAMES = {}
for _, n in ipairs(ADK.DK_SKILL_NAMES) do DK_NAMES[zo_strlower(n)] = true end

local MAX_CACHED = 4000        -- distinct ability ids remembered per session

function Data.LearnAbility(id)
    local known = Data.catalog[id]
    if known ~= nil then return known end
    local name = GetAbilityName(id)
    local isDK = false
    if name and name ~= "" then
        isDK = DK_NAMES[zo_strlower(zo_strformat(SI_ABILITY_NAME, name))] == true
    end
    if Data.catalogCount >= MAX_CACHED then
        Data.catalog, Data.catalogCount = {}, 0      -- PvP never gets near this; just a safety valve
    end
    Data.catalog[id] = isDK
    Data.catalogCount = Data.catalogCount + 1
    return isDK
end

-- true when the source of this ability should be treated as a Dragonknight
function Data.IsDKAbility(id)
    if not id then return false end
    if ADK.CORE_DK_IDS[id] then return true end
    if not ADK.Get("deepCatalog") then return false end
    if Data.LearnAbility(id) then
        return not ADK.Get("catalogPvPOnly") or ADK.InPvPZone()
    end
    return false
end

--- kept for the settings button / slash command: forget learned ids
function Data.BuildCatalog(force)
    if ADK.savedVars then ADK.savedVars.catalog = nil end   -- old v2.0 cache of scanned ids
    if force then
        Data.catalog, Data.catalogCount = {}, 0
        ADK.Msg("DK skill cache cleared; ids are learned again as they hit you.")
    end
    Data.catalogState = ADK.Get("deepCatalog") and "on demand" or "off"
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
