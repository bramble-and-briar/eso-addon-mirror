local DT = DebuffTracker
local M = DT.Migration
local U = DT.Util
local S = DT.Schema
local L = DT.L
local C = DT.Const
local ThisAccount, Walk, Mine = M.ThisAccount, M.Walk, M.Mine

------------------------------------------------------------------------------
-- Import from Meterskull (bibik92; 1.6.1).
--
-- It saves ZO_SavedVars:NewAccountWide("MeterskullSettings", 1, nil, defaults, GetWorldName()) -- or, with
-- "Account-wide Settings" off, NewCharacterIdSettings(...) for each character: sharedSettings = { combatOnly
-- (hide 5 s after combat), animationDuration (fast / standard / slow / off), show<Module> }, and per module
-- (armorskull, hybridarmorskull, powerskull, critskull, critresiskull, penskull, healthskull, magskull,
-- stamskull) = { location = {x, y} (top left, from the screen's top left), settings = { customScale (0-100,
-- 20 = 1x: 0.75x at 0, 1.5x at 100), backgroundColor, borderOpacity, textOpacity (%), levels = { [value] =
-- 3 x { level, color } } } } -- a value at or above a level (not 0) takes its colour, the later one wins.
-- DebuffTracker equivalent: the Library's "Character stats" trackers (Systems/Presets.lua), one per value,
-- with Meterskull's positions, sizes, colours, its thresholds as "Text color" rules, the animation and
-- "only in combat, 5 s after".
------------------------------------------------------------------------------

function M.FindMeterskull()
    local live = rawget(_G, "Meterskull")
    if type(live) == "table" and type(live.db) == "table" and type(live.db.sharedSettings) == "table" then return live.db end
    local raw = rawget(_G, "MeterskullSettings")
    if type(raw) ~= "table" then return nil end
    local world = GetWorldName() or nil
    local charId = GetCurrentCharacterId() or nil
    local accountWide, mine, any
    local function Walk(t, depth, key)
        for k, v in pairs(t) do
            if type(v) == "table" then
                if type(v.sharedSettings) == "table" then
                    any = any or v
                    if k == "$AccountWide" then accountWide = accountWide or v end
                    if charId and tostring(k) == tostring(charId) then mine = v end
                elseif depth < 4 then
                    Walk(v, depth + 1, k)
                end
            end
        end
    end
    local acct = ThisAccount(raw)
    if acct then Walk(acct, 2) end
    if not (accountWide or mine) then Walk((world and raw[world]) or raw, 1) end
    if not (accountWide or mine) and world and raw[world] then Walk(raw, 1) end
    -- "Account-wide Settings" off: each character has its own
    if accountWide and accountWide.sharedSettings.accountWideSettings == false and mine then return mine end
    return accountWide or mine or any
end

-- Meterskull's size slider (0-100, 20 = 1x) -> DebuffTracker's scale
function M.MeterskullScale(v)
    v = tonumber(v) or 20
    if v == 20 then return 1 end
    if v < 20 then return 0.75 + 0.25 * (v / 20) end
    return 1 + 0.5 * ((v - 20) / 80)
end

local MS_ANIMS = { off = "off", fast = "fast", standard = "standard", slow = "slow" }

function M.MeterskullTrackers(sv)
    local shared = type(sv.shared) == "table" and sv.shared or (type(sv.sharedSettings) == "table" and sv.sharedSettings or {})
    local cx, cy = (GuiRoot and GuiRoot:GetWidth() or 1920) / 2, (GuiRoot and GuiRoot:GetHeight() or 1080) / 2
    local list = {}
    for _, m in ipairs(DT.Presets.METER_MODULES) do
        local mod = type(sv[m.key]) == "table" and sv[m.key] or {}
        local ms = type(mod.settings) == "table" and mod.settings or {}
        local levels = type(ms.levels) == "table" and ms.levels or {}
        local showKey = "show" .. m.key:gsub("^%l", string.upper)
        local on = shared[showKey]
        if on == nil then on = m.on == true end
        local ts = DT.Presets.MeterTrackers(m, function(i, st)
            -- its thresholds: "at or above <level> -> <colour>" for each level that isn't 0, in order (later wins)
            local rules = {}
            for _, l in ipairs(type(levels[st[2]]) == "table" and levels[st[2]] or {}) do
                local lvl = tonumber(type(l) == "table" and l.level) or 0
                if lvl ~= 0 and type(l.color) == "table" then
                    -- the crit resistance % tile shares the crit resistance levels: compared with the resistance
                    if st[1] == "critResistPct" then break end
                    rules[#rules + 1] = { prop = "value", op = ">=", value = lvl, action = "textColor", arg = U.Copy(l.color) }
                end
            end
            return rules
        end)
        local scale = M.MeterskullScale(ms.customScale)
        local bg = type(ms.backgroundColor) == "table" and ms.backgroundColor or { 0, 0, 0, 0.8 }
        local border = tonumber(ms.borderOpacity) or 50
        local text = (tonumber(ms.textOpacity) or 100) / 100
        for i, t in ipairs(ts) do
            t.enabled = on == true
            t.fromMeterskull = true
            local ds = t.display
            ds.scale = scale
            ds.background = { bg[1] or 0, bg[2] or 0, bg[3] or 0, bg[4] or 0.8 }
            ds.rowBorder = border > 0
            ds.borderSize = 1
            ds.borderColor = { 0.6, 0.6, 0.6, border / 100 }
            ds.textColor = { 1, 1, 1, text }
            ds.meterCaptionColor = { 0.95, 0.87, 0.64, text }
            ds.meterAnim = MS_ANIMS[shared.animationDuration] or "standard"
            if shared.combatOnly then t.load = { combat = "in", combatLinger = 5 } end
            if i == 1 then
                local loc = type(mod.location) == "table" and mod.location or nil
                if loc and tonumber(loc.x) and tonumber(loc.y) then
                    local x, y = math.floor(loc.x - cx + 0.5), math.floor(loc.y - cy + 0.5)
                    if x == 0 and y == 0 then x = 1 end      -- (0, 0) means "not placed yet"
                    t.position = { x = x, y = y }
                end
            end
            list[#list + 1] = t
        end
    end
    return list
end

function M.ImportMeterskull()
    local sv = M.FindMeterskull()
    if not sv then
        return M.NotLoaded("Meterskull")
    end
    local list = M.MeterskullTrackers(sv)
    local replaced = M.RemoveImported("fromMeterskull")
    local added = DT.Profiles.AddTrackers(list)
    local shown = 0
    for _, t in ipairs(added) do if t.enabled then shown = shown + 1 end end
    DT.Profiles.SV().meterskullImported = true
    return added, { trackers = #added, shown = shown, replaced = replaced }
end

function M.RemoveMeterskullImport()
    return M.RemoveImported("fromMeterskull")
end
