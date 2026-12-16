--[[
  Tamriel Splits — core
  ---------------------------------------------------------------
  How it works, in plain words:
   * When you enter a dungeon, trial or arena, the addon loads the
     records for that zone + difficulty (normal and veteran are kept apart).
   * The timer starts on your first fight (or on entry — your choice).
   * While you're fighting, it watches the boss health bars. When every
     boss in a fight is dead, it adds a split stamped with the exact
     moment the last boss died. No per-dungeon data files needed, so new
     DLC content works on day one.
   * The run ends when the trial completes, or when you kill the last boss
     of your saved route. On a first-ever run, it ends at the last boss
     you killed before leaving the instance.
   * The run in progress is saved after every split, so /reloadui or a
     disconnect doesn't lose it.
]]

TamrielSplits = TamrielSplits or {}
local TS = TamrielSplits

TS.name    = "TamrielSplits"
TS.version = "2.30.8"

local EM = EVENT_MANAGER
local MAX_BOSS_UNITS   = MAX_BOSSES or 12
-- A boss counts as killed when the game says so (death combat event, or the boss's "is dead" state
-- changing), or when its body stays on the field dead for STAYED_DEAD_MS. No health percentage
-- thresholds: on a wipe the bosses reset and vanish, which must never look like a kill.
-- Health 0 is used for the exact time of the kill.
local DEATH_TIME_WINDOW = 3000  -- ms: a 0-health reading this soon before the death gives the kill time
local STAYED_DEAD_MS    = 1000  -- ms a boss must stay on the field at 0 health / dead to count
local COMBAT_END_DELAY = 1200   -- ms to wait after combat drops, since ESO flickers combat state
local POLL_MS          = 100
local HISTORY_CAP      = 25
local RESUME_MAX_AGE   = 2 * 60 * 60  -- seconds

local defaults = {
    locked          = false,
    scale           = 1,
    rows            = 8,
    onlyInInstances = true,
    showFooter      = true,
    autoSplit       = true,
    chatMessages    = true,
    precision       = 2,
    confirmPB       = false,      -- ask before saving a new personal best (off: saved straight away)
    collapsed       = false,
    collapseDir     = "top",
    showBestSeg     = true,
    showInstanceTime = false,
    recentScores    = {},
    shareInstanceTime = true,
    hideGroup       = false,      -- hide group members (see HideGroup.lua)
    hgPlates        = "never",    -- group nameplates while hidden: "never", "always" or "keep"
    hgBars          = "never",    -- group health bars while hidden: "never", "always" or "keep"
    width           = 380,
    bgAlpha         = 0.9,
    left            = nil,
    top             = nil,
    hidden          = false,
    zones           = {},     -- the ACTIVE profile's records (other profiles live in `profiles`)
    memory          = {},
    activeProfile   = "Default",
    profiles        = {},
    activeRun       = nil,
}

----------------------------------------------------------------------
-- Developer tools: the "Developer" settings tab and /splits devreset only work
-- for the accounts listed here. Put your own @name in (it's case sensitive).
----------------------------------------------------------------------
TS.DEV_ACCOUNTS = { ["@Sazane"] = true }

----------------------------------------------------------------------
-- Feedback and donations (buttons at the bottom left of the settings window).
-- Donations are in-game gold only: the Donate button always opens an in-game mail to the author.
-- Feedback opens FEEDBACK_URL if one is set (the game asks before opening the browser),
-- otherwise an in-game mail too.
----------------------------------------------------------------------
TS.AUTHOR_ACCOUNT = "@Sazane"     -- your @name: in-game mail goes here (case sensitive)
TS.GITHUB_URL     = "https://github.com/Sazane-XII"
TS.FEEDBACK_URL   = nil           -- e.g. your ESOUI page, "https://www.esoui.com/downloads/info0000-TamrielSplits.html"

local function ComposeMail(to, subject)
    MAIL_SEND:ComposeMailTo(to, subject)
end

local function OpenLinkOrMail(url, subject)
    if url and url ~= "" and RequestOpenUnsafeURL then
        RequestOpenUnsafeURL(url)
    else
        if TS.CloseSettings then TS.CloseSettings(true) end
        ComposeMail(TS.AUTHOR_ACCOUNT, subject)
    end
end

function TS.OpenGitHub() if RequestOpenUnsafeURL then RequestOpenUnsafeURL(TS.GITHUB_URL) end end   -- the game asks before opening the browser
function TS.OpenFeedback() OpenLinkOrMail(TS.FEEDBACK_URL, "Tamriel Splits feedback") end
function TS.OpenDonate() OpenLinkOrMail(nil, "Tamriel Splits donation (gold)") end   -- in-game gold only

function TS.IsDev()
    return type(GetDisplayName) == "function" and TS.DEV_ACCOUNTS[GetDisplayName()] == true
end

-- Settings only: everything in `defaults` that isn't splits, records, profiles or history.
local KEEP_ON_SETTINGS_RESET = { zones = true, memory = true, profiles = true, activeProfile = true,
                                 activeRun = true, recentScores = true }
function TS.DevResetSettings()
    if not TS.IsDev() then return end
    if TS.HideGroup and TS.HideGroup.IsOn() then TS.HideGroup.Set(false) end   -- puts your nameplate settings back
    local sv = TS.sv
    for k, v in pairs(defaults) do
        if not KEEP_ON_SETTINGS_RESET[k] then sv[k] = (type(v) == "table") and {} or v end
    end
    sv.left, sv.top = nil, nil            -- window position (no default value)
    sv.colors = nil                       -- custom colours
    ReloadUI("ingame")
end

-- Everything: settings, splits, records, profiles, scores. Like a fresh install.
function TS.DevWipeAll()
    if not TS.IsDev() then return end
    local sv = TS.sv
    for k in pairs(sv) do
        if k ~= "version" and type(k) == "string" and k:sub(1, 1) ~= "$" then sv[k] = nil end
    end
    ReloadUI("ingame")
end

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function Now() return GetGameTimeMilliseconds() end

-- The accent colour as a chat colour code ("6BB5FF"), so text colours follow the Accent setting.
local function HexOf(r, g, b)
    return string.format("%02X%02X%02X", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
function TS.AccentHex()
    if TS.GetColor then return HexOf(TS.GetColor("accent")) end
    return "6BB5FF"
end
function TS.DimHex()
    if TS.GetColor then
        -- the timer's grey labels sit between the text colour and the background
        local tr, tg, tb = TS.GetColor("text")
        local br, bg, bb = TS.GetColor("bg")
        local t = 0.55
        return HexOf(br + (tr - br) * t, bg + (tg - bg) * t, bb + (tb - bb) * t)
    end
    return "8C949E"
end
-- "[Splits]" in front of chat messages, in the accent colour
function TS.Tag() return "|c" .. TS.AccentHex() .. "[Splits]|r" end

local function Msg(text)
    if TS.sv and not TS.sv.chatMessages then return end
    d(TS.Tag() .. " " .. text)
end

-- /splits debug: print what boss detection sees (for tracking down fights that split wrong)
-- Debug messages: printed in chat with /splits debug, and always kept in the Developer tab's
-- debug log for developer accounts (nothing is recorded for anyone else).
local DEBUGLOG_CAP = 300
local function Dbg(fmt, ...)
    local dev = TS.IsDev and TS.IsDev()
    if not TS.debug and not dev then return end
    local ok, text = pcall(string.format, fmt, ...)
    text = ok and text or fmt
    local runT = TS.run and TS.FormatTime and TS.FormatTime(TS.Elapsed and TS.Elapsed() or 0, 1) or "-"
    if TS.debug then d(string.format("|c8C949E[Splits debug %s]|r %s", runT, text)) end
    if dev and TS.sv then
        local log = TS.sv.debugLog or {}
        TS.sv.debugLog = log
        local clock = GetTimeString()
        log[#log + 1] = string.format("%s  [run %s]  %s", clock, runT, text)
        while #log > DEBUGLOG_CAP do table.remove(log, 1) end
        if TS.OnDebugLog then TS.OnDebugLog() end
    end
end
TS.Dbg = Dbg

-- Developer split log: what made each split fill (only kept for developer accounts).
-- Callers say why with Because(...) just before a condition is satisfied.
local DEVLOG_CAP = 40
local function Because(text) TS.why = text end
TS.Because = Because

local function CleanName(raw)
    if not raw or raw == "" then return nil end
    return zo_strformat("<<1>>", raw)
end

-- digits after the decimal point: 1 = tenths, 2 = hundredths
function TS.Precision()
    return zo_clamp((TS.sv and TS.sv.precision) or 2, 1, 2)
end

function TS.FormatTime(ms, digits)
    if not ms then return "-" end
    digits = digits or TS.Precision()
    local neg = ms < 0
    ms = math.floor(math.abs(ms) + 0.5)
    local frac = math.floor((ms % 1000) / (10 ^ (3 - digits)))
    local secs = math.floor(ms / 1000)
    local h = math.floor(secs / 3600)
    local m = math.floor(secs / 60) % 60
    local sec = secs % 60
    local out
    if h > 0 then
        out = string.format("%d:%02d:%02d", h, m, sec)
    elseif m > 0 then
        out = string.format("%d:%02d", m, sec)
    else
        out = string.format("%d", sec)
    end
    out = out .. string.format("." .. "%0" .. digits .. "d", frac)
    return (neg and "-" or "") .. out
end

function TS.FormatDelta(ms)
    if not ms then return "" end
    local sign = ms < 0 and "-" or "+"
    return sign .. TS.FormatTime(math.abs(ms))
end

-- "The Hive Lord" / "hive lord" / "Hive-Lord" all become "hivelord"
local function Norm(str)
    str = zo_strlower(str or "")
    str = str:gsub("^the ", "")
    return (str:gsub("[^%w]", ""))
end
TS.Norm = Norm

local function NamesMatch(a, b)
    if a == b then return true end
    if #a >= 5 and #b >= 5 then
        return a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil
    end
    return false
end

local PRESET_INDEX
local function FindPreset(zoneName)
    if not PRESET_INDEX then
        PRESET_INDEX = {}
        for name, list in pairs(TS.Presets or {}) do PRESET_INDEX[Norm(name)] = list end
    end
    return PRESET_INDEX[Norm(zoneName)]
end

local TRIAL_END_LABEL = "Trial complete"

-- Turns a preset entry into a row label ("A and B" -> "A & B")
local function PresetLabel(entry)
    if entry == "@trial" then return TRIAL_END_LABEL end
    return (entry:gsub(" and ", " & "))
end

-- Default splits from share codes (DefaultSplits.lua), keyed by instance + difficulty.
local CODE_INDEX
local function BuildCodeIndex()
    CODE_INDEX = {}
    if not (TS.Editor and TS.Editor.ParseCode) then return end
    for _, code in ipairs(TS.DefaultSplitCodes or {}) do
        local parsed = TS.Editor.ParseCode(code)
        if parsed then
            parsed.raw = code
            CODE_INDEX[Norm(parsed.name) .. (parsed.vet and "_v" or "_n")] = parsed
        end
    end
end

-- The share-code default for this place: this difficulty's code, or else the other difficulty's.
function TS.CodePreset(name, vet)
    if not CODE_INDEX then BuildCodeIndex() end
    local n = Norm(name or "")
    return CODE_INDEX[n .. (vet and "_v" or "_n")] or CODE_INDEX[n .. (vet and "_n" or "_v")]
end

-- Every place that has a share-code default: { [normName] = parsed }
-- Re-reads DefaultSplits.lua codes (they are read once, the first time one is needed).
function TS.RefreshDefaultCodes() CODE_INDEX = nil end

-- The exact code text a place's built-in list comes from (nil if it has none).
function TS.CodeSig(name, vet)
    local p = TS.CodePreset(name, vet)
    return p and p.raw or nil
end

function TS.CodePresetPlaces()
    if not CODE_INDEX then BuildCodeIndex() end
    local out = {}
    for _, parsed in pairs(CODE_INDEX) do out[Norm(parsed.name)] = parsed end
    return out
end

function TS.HasBuiltIn(name)
    return FindPreset(name) ~= nil or TS.CodePreset(name, true) ~= nil
end

-- Built-in split list for a place: route labels plus "Ends when" types and trigger text.
-- Share-code defaults win over the simple boss lists. There is no separate "Trial complete" split:
-- in veteran trials the LAST split also waits for the game's trial-complete event (a hidden
-- condition, see BuildMatchers). Normal trials have no such event, so they end on the last split.
function TS.PresetRoute(name, vet)
    local route, types, trigs, extras, modes = {}, {}, {}, {}, {}
    local code = TS.CodePreset(name, vet)
    if code then
        for _, row in ipairs(code.rows) do
            if row.kind == "trial" then
                -- old codes may still have a "Trial complete" row: it's now part of the last split
            else
                route[#route + 1] = row.label
                if row.kind ~= "boss" then types[#route] = row.kind end
                if row.trigger ~= "" then trigs[#route] = row.trigger end
                if row.extras and #row.extras > 0 then
                    local copy = {}
                    for k, c in ipairs(row.extras) do copy[k] = { kind = c.kind, text = c.text } end
                    extras[#route] = copy
                end
                if row.mode == "any" then modes[#route] = "any" end
            end
        end
        return route, true, types, trigs, extras, modes
    end
    local preset = FindPreset(name)
    for _, entry in ipairs(preset or {}) do
        if entry ~= "@trial" then route[#route + 1] = PresetLabel(entry) end
    end
    return route, preset ~= nil, types, trigs, extras, modes
end

-- Built-in boss splits also need the fight to end ("Next fight ends"), so a split can't fill
-- on a wipe or while a second boss is still up. Added as a normal condition you can remove.
function TS.AddCombatEndConds(data)
    data.extraConds = data.extraConds or {}
    for i = 1, #(data.route or {}) do
        if TS.RowType(data, i) == "boss" and (not data.condMode or data.condMode[i] ~= "any") then
            local list = data.extraConds[i] or {}
            local has = false
            for _, c in ipairs(list) do if c.kind == "combatEnd" then has = true end end
            if not has and #list < 4 then
                list[#list + 1] = { kind = "combatEnd", text = "" }
                data.extraConds[i] = list
            end
        end
    end
end

-- Removes a "Trial complete" split left from older versions. Its personal best time moves to the
-- split before it (that split now ends on the trial-complete event); that split's best segment is
-- dropped, since the segment now runs to the trial-complete event.
function TS.RemoveTrialRow(data)
    if not data or not data.route then return false end
    local changed = false
    for i = #data.route, 1, -1 do
        if data.route[i] == TRIAL_END_LABEL then
            local pb = data.pb and data.pb.splits
            if pb and i > 1 and pb[i] then pb[i - 1] = pb[i] end
            if data.best and i > 1 then data.best[i - 1] = nil end
            local function drop(t) if t then for k = i, #data.route do t[k] = t[k + 1] end end end
            drop(data.triggers) drop(data.triggerTypes) drop(data.extraConds) drop(data.condMode)
            drop(data.best) drop(pb)
            table.remove(data.route, i)
            changed = true
        end
    end
    return changed
end

-- Removes "Trial complete" from a normal-difficulty list (it can never be reached there).
function TS.StripTrialEnd(data)
    if data.vet then return end
    for i = #data.route, 1, -1 do
        if data.route[i] == TRIAL_END_LABEL then
            table.remove(data.route, i)
            if data.triggers then data.triggers[i] = nil end
            if data.triggerTypes then data.triggerTypes[i] = nil end
            if data.extraConds then data.extraConds[i] = nil end
            if data.condMode then data.condMode[i] = nil end
            if data.best then data.best[i] = nil end
            if data.pb and data.pb.splits then data.pb.splits[i] = nil end
        end
    end
end

-- Builds the per-row matchers for the current zone from its route labels.
-- What can end a split. Order here = order in the settings dropdown.
TS.TRIGGER_TYPES = {
    { id = "boss",        label = "Boss killed",        hint = "Boss names, separated by commas. The split fills once every listed boss (and every copy of it) is dead." },
    { id = "pull",        label = "Boss engaged",       hint = "Boss names. Fills when that boss's health bar first appears in combat (the end of the trash before it)." },
    { id = "kill",        label = "Any enemy killed",   hint = "Enemy names, separated by commas. Add x3 at the end to wait for 3 kills (e.g. Reef Guardian x3)." },
    { id = "area",        label = "Enter an area",      hint = "Part of the area or map name, e.g. \"Lower Vault\". Fires when you walk in." },
    { id = "spot",        label = "Cross a line",       hint = "Fills when you walk across a line. Press Set up line and stand at each end of it." },
    { id = "quest",       label = "Quest update",       hint = "Part of the quest objective text that appears when it updates." },
    { id = "say",         label = "NPC line",           hint = "Part of what an NPC or boss says, yells or emotes (or their name)." },
    { id = "combatStart", label = "Next fight starts",  hint = "No text needed." },
    { id = "combatEnd",   label = "Next fight ends",    hint = "No text needed. Wipes don't count." },
    { id = "manual",      label = "Keybind only",       hint = "No text needed. Press your Split key." },
}
TS.TRIGGER_BY_ID = {}
for _, t in ipairs(TS.TRIGGER_TYPES) do TS.TRIGGER_BY_ID[t.id] = t end

local function SplitList(text)
    local out = {}
    for part in ((text or "") .. ","):gmatch("([^,]*),") do
        local n = Norm(part)
        if n ~= "" then out[#out + 1] = n end
    end
    return out
end

function TS.RowType(data, i)
    if data.route[i] == TRIAL_END_LABEL then return "trial" end
    return (data.triggerTypes and data.triggerTypes[i]) or "boss"
end

-- "Cross a line" triggers, stored as the trigger text (game world coordinates, centimetres):
--   "line:zone,x1,y1,z1,x2,y2,z2"   fills when you cross the line from point A to point B.
-- A line with only point A set is kept as "line:zone,x1,y1,z1".
-- A leading "group " means anyone in the group counts, not just you.
-- (The trigger's internal id is still "spot", so saved splits keep working.)
function TS.SpotIsGroup(text)
    local t = text or ""
    return t:match("^%s*group%s") ~= nil or t:match("^%s*group$") ~= nil
end

function TS.ParseSpot(text)
    text = text or ""
    local group = TS.SpotIsGroup(text)
    if group then text = text:gsub("^%s*group%s*", "") end
    local rest = text:match("^%s*[Ll][Ii][Nn][Ee]:(.*)$")
    if not rest then return nil end
    local nums = {}
    for n in rest:gmatch("%-?%d+%.?%d*") do nums[#nums + 1] = tonumber(n) end
    local spot = { shape = "line", zone = nums[1], group = group }
    if #nums >= 4 then spot.p1 = { nums[2], nums[3], nums[4] } end
    if #nums >= 7 then spot.p2 = { nums[5], nums[6], nums[7] } end
    spot.complete = spot.p1 ~= nil and spot.p2 ~= nil
    return spot
end

function TS.SpotText(spot)
    if not spot or not spot.zone then return "" end
    local function pt(p) return string.format("%d,%d,%d", p[1], p[2], p[3]) end
    local out = (spot.group and "group " or "") .. "line:" .. spot.zone
    if spot.p1 then out = out .. "," .. pt(spot.p1) end
    if spot.p1 and spot.p2 then out = out .. "," .. pt(spot.p2) end
    return out
end

local function PlayerPos(unit)
    if type(GetUnitWorldPosition) ~= "function" then return nil end
    local zone, x, y, z = GetUnitWorldPosition(unit or "player")
    if not zone then return nil end
    return zone, x, y, z
end
TS.PlayerPos = PlayerPos

local function Cross(ax, az, bx, bz, cx, cz) return (bx - ax) * (cz - az) - (bz - az) * (cx - ax) end

-- How far you are from the line, in metres (on the ground plane), or nil if not in its zone.
function TS.LineDistance(spot, unit)
    if not spot or not spot.complete then return nil end
    local zone, x, y, z = PlayerPos(unit)
    if not zone or zone ~= spot.zone then return nil end
    local a, b = spot.p1, spot.p2
    local vx, vz = b[1] - a[1], b[3] - a[3]
    local len2 = vx * vx + vz * vz
    local t = len2 > 0 and zo_clamp(((x - a[1]) * vx + (z - a[3]) * vz) / len2, 0, 1) or 0
    local px, pz = a[1] + t * vx, a[3] + t * vz
    return math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) / 100
end

-- Did moving from prev to now cross the line A-B? (ends extended 1 m, within 5 m of its height)
function TS.CrossedLine(spot, prev, now)
    local a, b = spot.p1, spot.p2
    local vx, vz = b[1] - a[1], b[3] - a[3]
    local len = math.sqrt(vx * vx + vz * vz)
    if len < 1 then return false end
    local ex, ez = vx / len * 100, vz / len * 100
    local ax, az, bx, bz = a[1] - ex, a[3] - ez, b[1] + ex, b[3] + ez
    local y0, y1 = math.min(a[2], b[2]) - 500, math.max(a[2], b[2]) + 500
    if now[2] < y0 or now[2] > y1 then return false end
    local d1 = Cross(ax, az, bx, bz, prev[1], prev[3])
    local d2 = Cross(ax, az, bx, bz, now[1], now[3])
    local d3 = Cross(prev[1], prev[3], now[1], now[3], ax, az)
    local d4 = Cross(prev[1], prev[3], now[1], now[3], bx, bz)
    return (d1 * d2 < 0) and (d3 * d4 < 0)
end

-- Builds one condition's matcher. Returns match list and (for kills) how many kills are needed.
local function CondMatcher(kind, label, text)
    if kind == "kill" then
        -- "Reef Guardian x3" = needs three kills
        local need = text and tonumber(text:match("[xX](%d+)%s*$"))
        if need then text = text:gsub("%s*[xX]%d+%s*$", "") end
        return TS.TriggerSet(label, text), math.max(1, need or 1)
    elseif kind == "boss" then
        return TS.TriggerSet(label, text), 1
    elseif kind == "pull" then
        return SplitList(text), 1
    elseif kind == "spot" then
        return {}, 1, TS.ParseSpot(text)
    end
    local m = SplitList(text)
    if #m == 0 and (kind == "area" or kind == "quest" or kind == "say") then m = { Norm(label) } end
    return m, 1
end

-- Every split has one or more conditions ("Ends when" plus any extra ones) and a mode:
-- "all" = fills when every condition has happened, "any" = fills on the first one.
local function BuildMatchers()
    local z = TS.zone
    local data = z.data
    z.types, z.conds, z.mode = {}, {}, {}
    z.match = {}                      -- first condition's matcher (kept for older code paths)
    TS.killProgress, TS.condDone, TS.condWhy = {}, {}, {}
    z.trialEndRow = nil
    for i, label in ipairs(data.route) do
        local kind = TS.RowType(data, i)
        z.types[i] = kind
        z.mode[i] = (data.condMode and data.condMode[i]) or "all"
        local conds = {}
        if kind == "trial" then
            z.trialEndRow = i
        else
            local m, need, spot = CondMatcher(kind, label, data.triggers and data.triggers[i])
            conds[1] = { kind = kind, match = m, need = need, spot = spot }
            for _, extra in ipairs((data.extraConds and data.extraConds[i]) or {}) do
                if extra.kind and extra.kind ~= "trial" then
                    local em, eneed, espot = CondMatcher(extra.kind, label, extra.text)
                    conds[#conds + 1] = { kind = extra.kind, match = em, need = eneed, spot = espot }
                end
            end
        end
        z.conds[i] = conds
        z.match[i] = conds[1] and conds[1].match or {}
    end
    -- A "Boss engaged" condition with no names uses the boss names of the split right after it.
    for i, conds in ipairs(z.conds) do
        for _, c in ipairs(conds) do
            if c.kind == "pull" and #c.match == 0 then
                for _, nc in ipairs(z.conds[i + 1] or {}) do
                    if nc.kind == "boss" then c.match = nc.match break end
                end
            end
        end
    end
    -- Veteran trials: the last split also needs the game's trial-complete event (hidden condition).
    if not z.trialEndRow and z.vet and #data.route > 0 and TS.ZoneCategory(z.name, data) == "trial" then
        z.trialEndRow = #data.route
        z.waitTrialEvent = true
    else
        z.waitTrialEvent = false
    end
    TS.areaLast = {}
    TS.spotPrev = {}
end
TS.BuildMatchers = BuildMatchers
TS.TRIAL_END_LABEL = TRIAL_END_LABEL
TS.FindPreset = FindPreset
TS.PresetLabel = PresetLabel

-- Boss names that fill a row: the custom trigger text if set ("A, B"), otherwise the label ("A & B").
function TS.TriggerSet(label, triggerText)
    local set = {}
    if triggerText and triggerText ~= "" then
        for part in (triggerText .. ","):gmatch("([^,]*),") do
            local n = Norm(part)
            if n ~= "" then set[#set + 1] = n end
        end
    else
        for part in (label .. " & "):gmatch("(.-) & ") do set[#set + 1] = Norm(part) end
    end
    return set
end

-- "dungeon", "trial" or "arena"
local ARENA_INDEX
function TS.ZoneCategory(name, data)
    local preset = FindPreset(name)
    if preset then
        return (preset[#preset] == "@trial") and "trial" or "dungeon"
    end
    local code = TS.CodePreset(name, true)
    if code then return code.category end
    if not ARENA_INDEX then
        ARENA_INDEX = {}
        for n in pairs(TS.Arenas or {}) do ARENA_INDEX[Norm(n)] = true end
    end
    if ARENA_INDEX[Norm(name)] then return "arena" end
    return (data and data.kind) or "dungeon"
end

-- Best guess at what kind of place you're standing in.
function TS.GuessCategoryHere()
    local name = TS.zone and TS.zone.name or ""
    if TS.HasBuiltIn(name) then return TS.ZoneCategory(name) end
    if TS.ZoneCategory(name) == "arena" then return "arena" end
    if IsPlayerInRaid() then return "trial" end
    if IsUnitInDungeon("player") and GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE then return "dungeon" end
    return "other"
end

-- Records are keyed by zone name + difficulty, so you can edit splits for places you haven't entered yet.
function TS.KeyFor(name, vet)
    return Norm(name) .. "_" .. (vet and "v" or "n")
end

----------------------------------------------------------------------
-- Zone detection
----------------------------------------------------------------------
function TS.GetZoneInfo()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    local diff   = GetCurrentZoneDungeonDifficulty()
    local eligible = (IsUnitInDungeon("player") and diff ~= DUNGEON_DIFFICULTY_NONE) or IsPlayerInRaid()
    local vet = (diff == DUNGEON_DIFFICULTY_VETERAN)
    local name = CleanName(GetZoneNameById(zoneId)) or ("Zone " .. zoneId)
    local key = TS.KeyFor(name, vet)
    -- Instances you added yourself count too, even outside group content (delves, overland, ...).
    local saved = TS.sv and TS.sv.zones[key]
    if saved and saved.custom then eligible = true end
    return key, name, vet, eligible
end

-- Matches a new split list to an old one by split name, keeping the order (the longest run of
-- names the two lists share, so repeated names like "Trash" pair up with the right one).
-- Returns map[newIndex] = oldIndex.
local function MatchByName(newRoute, oldRoute)
    oldRoute = oldRoute or {}
    local n, m = #newRoute, #oldRoute
    -- S[i][j] = how many names new[i..n] and old[j..m] share in order
    local S = {}
    for a = 1, n + 1 do S[a] = {} S[a][m + 1] = 0 end
    for b = 1, m + 1 do S[n + 1][b] = 0 end
    for a = n, 1, -1 do
        for b = m, 1, -1 do
            if newRoute[a] == oldRoute[b] then S[a][b] = S[a + 1][b + 1] + 1
            else S[a][b] = math.max(S[a + 1][b], S[a][b + 1]) end
        end
    end
    local map, a, b = {}, 1, 1
    while a <= n and b <= m do
        if newRoute[a] == oldRoute[b] then map[a] = b a = a + 1 b = b + 1
        elseif S[a + 1][b] >= S[a][b + 1] then a = a + 1
        else b = b + 1 end
    end
    return map
end

-- The split list is being replaced by newRoute: carry personal best times over to the splits that
-- keep their name, and best segments where the split before is also unchanged. (Before 2.28.3,
-- Restore default and Import wiped every split's PB time while keeping the total.)
function TS.CarryRecords(data, newRoute)
    local map = MatchByName(newRoute, data.route)
    local pb = data.pb and data.pb.splits
    local newPB, newBest = {}, {}
    for i = 1, #newRoute do
        local j = map[i]
        if j then
            if pb then newPB[i] = pb[j] end
            local prevOk = (i == 1 and j == 1) or (i > 1 and map[i - 1] == j - 1)
            if prevOk and data.best then newBest[i] = data.best[j] end
        end
    end
    if data.pb then data.pb.splits = newPB end
    data.best = newBest
end

-- Personal best split times lost by older versions are rebuilt from the record run, which is kept
-- in the run history (matched by split name). Only fills splits that have no time.
function TS.RepairPBSplits(data)
    if not (data and data.pb and data.pb.total and data.route and data.history) then return 0 end
    local run
    for _, h in ipairs(data.history) do
        if h.total == data.pb.total and h.splits then run = h break end
    end
    if not run then return 0 end
    local names = {}
    for i = 1, #run.splits do names[i] = run.splits[i] and run.splits[i].name or "" end
    local map = MatchByName(data.route, names)
    data.pb.splits = data.pb.splits or {}
    local fixed = 0
    for i = 1, #data.route do
        local j = map[i]
        local t = j and run.splits[j] and run.splits[j].t
        if t and data.pb.splits[i] == nil then data.pb.splits[i] = t fixed = fixed + 1 end
    end
    -- a record run that ended on the old "Trial complete" split: that time belongs to the last split now
    local lastRun = run.splits[#run.splits]
    local n = #data.route
    if lastRun and lastRun.name == TRIAL_END_LABEL and lastRun.t and data.pb.splits[n] == nil then
        data.pb.splits[n] = lastRun.t
        fixed = fixed + 1
    end
    return fixed
end

-- Puts a saved list back to its DefaultSplits code, keeping personal best times for splits whose
-- name is still there. Best segments are kept only where the split before is also unchanged.
function TS.ApplyCodeList(data)
    local route, _, types, trigs, extras, modes = TS.PresetRoute(data.name, data.vet)
    TS.CarryRecords(data, route)
    data.route, data.triggerTypes, data.triggers = route, types, trigs
    data.extraConds, data.condMode = extras, modes
    data.codeSig = TS.CodeSig(data.name, data.vet)
    data.edited = nil
    -- a code is used exactly as written: no automatic trash splits or fight-end conditions
    data.trashAuto, data.combatEndAuto = true, true
    if not data.vet then TS.StripTrialEnd(data) end
end

-- A built-in list nobody has edited follows its DefaultSplits code (also when the code changes).
local function FollowCode(data)
    if not data or data.custom or data.edited or not data.preset then return false end
    local sig = TS.CodeSig(data.name, data.vet)
    if not sig or sig == data.codeSig then return false end
    TS.ApplyCodeList(data)
    return true
end
TS.FollowCode = FollowCode

-- At login: every saved list in every profile catches up with the codes in DefaultSplits.lua.
function TS.ApplyCodeDefaults()
    local lists = { TS.sv.zones }
    for _, prof in pairs(TS.sv.profiles or {}) do if prof.zones then lists[#lists + 1] = prof.zones end end
    for _, zones in ipairs(lists) do
        for _, data in pairs(zones) do FollowCode(data) end
    end
end

function TS.GetZoneData(key, name, vet)
    local zones = TS.sv.zones
    if not zones[key] then
        local route, hasPreset, types, trigs, extras, modes = TS.PresetRoute(name, vet)
        zones[key] = { name = name, vet = vet, route = route, preset = hasPreset, pb = nil, best = {}, history = {}, aliases = {},
            triggerTypes = types, triggers = trigs, extraConds = extras, condMode = modes }
        local sig = TS.CodeSig(name, vet)
        if sig then
            -- built from a DefaultSplits code: used exactly as written
            zones[key].codeSig = sig
            zones[key].trashAuto, zones[key].combatEndAuto = true, true
        end
    end
    FollowCode(zones[key])
    TS.RemoveTrialRow(zones[key])
    if not zones[key].vet then TS.StripTrialEnd(zones[key]) end
    zones[key].aliases = zones[key].aliases or {}
    zones[key].triggers = zones[key].triggers or {}
    zones[key].triggerTypes = zones[key].triggerTypes or {}
    -- Built-in lists always come with a Trash split before each boss (added once; delete any you don't want).
    -- Custom instances never get them automatically: add your own if you want them.
    if zones[key].preset and not zones[key].combatEndAuto then
        zones[key].combatEndAuto = true
        TS.AddCombatEndConds(zones[key])
    end
    if zones[key].preset and not zones[key].trashAuto then
        zones[key].trashAuto = true
        if TS.Editor and TS.Editor.SetTrashRows then TS.Editor.SetTrashRows(zones[key], true) end
    end
    return zones[key]
end

----------------------------------------------------------------------
-- Run state
----------------------------------------------------------------------
-- TS.run = { zoneKey, startMs, splits = { {name=, t=} ... }, finished, pendingGold = {} }
TS.run = nil
TS.zone = nil       -- { key, name, vet, eligible, data }
TS.lastResult = nil

local function CopyList(t)
    local o = {}
    for k, v in pairs(t or {}) do o[k] = v end
    return o
end

local function SaveActiveRun()
    local r = TS.run
    if not r or r.finished then TS.sv.activeRun = nil return end
    TS.sv.activeRun = {
        zoneKey   = r.zoneKey,
        startMs   = r.startMs,
        wallStart = r.wallStart,
        splits    = r.splits,
        savedAt   = GetTimeStamp(),
    }
end

function TS.Elapsed()
    local r = TS.run
    if not r then return 0 end
    if r.finished then return r.finalTime or 0 end
    return Now() - r.startMs
end

function TS.IsRunning()
    return TS.run ~= nil and not TS.run.finished
end

function TS.StartRun(reason)
    if TS.IsRunning() then return end
    local z = TS.zone
    if not z then return end
    Dbg("run started (%s) in %s", tostring(reason), z.name or "?")
    TS.killProgress = {}
    TS.rowKills = {}
    TS.condDone, TS.condWhy = {}, {}
    TS.run = {
        zoneKey   = z.key,
        startMs   = Now(),
        wallStart = GetTimeStamp(),
        splits    = {},
        finished  = false,
        compare   = z.data.pb and z.data.pb.splits,
        bestAtStart = CopyList(z.data.best),
    }
    SaveActiveRun()
    TS.UI_StartTicker()
    TS.UI_Refresh()
end

local function TryResume()
    local saved = TS.sv.activeRun
    if not saved or not TS.zone or saved.zoneKey ~= TS.zone.key then return false end
    local wallAge = GetTimeStamp() - (saved.wallStart or 0)
    if GetTimeStamp() - (saved.savedAt or 0) > RESUME_MAX_AGE then
        TS.sv.activeRun = nil
        return false
    end
    -- Game-time milliseconds survive /reloadui but not a client restart.
    -- If they still line up with wall-clock time, keep the exact start; otherwise rebuild from wall clock.
    local startMs = saved.startMs
    local gameAge = Now() - startMs
    if gameAge < 0 or math.abs(gameAge - wallAge * 1000) > 5000 then
        startMs = Now() - wallAge * 1000
    end
    TS.run = {
        zoneKey   = saved.zoneKey,
        startMs   = startMs,
        wallStart = saved.wallStart,
        splits    = saved.splits or {},
        finished  = false,
        resumed   = true,
        compare   = TS.zone.data.pb and TS.zone.data.pb.splits,
        bestAtStart = CopyList(TS.zone.data.best),
    }
    Msg("Resumed your run in progress.")
    TS.UI_StartTicker()
    return true
end

-- Commits gold segments into a zone's best segments (defaults: the current run and zone).
local function CommitGolds(splits, data)
    if not splits then
        if not TS.run then return end
        splits, data = TS.run.splits, TS.sv.zones[TS.run.zoneKey]
        if not data then return end
    end
    local best = data.best
    local prev = 0
    for i, s in ipairs(splits) do
        if s.t then
            if prev then
                local seg = s.t - prev
                if seg > 0 and (not best[i] or seg < best[i]) then best[i] = seg end
            end
            prev = s.t
        else
            prev = nil   -- skipped split: the next segment can't be measured
        end
    end
end

local function CopySplits(splits)
    local out = {}
    for i, s in ipairs(splits) do out[i] = { name = s.name, t = s.t } end
    return out
end

-- Writes a finished run into the records. keep = false throws it away entirely.
local function CommitResult(res, keep)
    local data = TS.sv.zones[res.key]
    if not data then return end
    if not keep then
        Msg(string.format("%s%s run discarded.", res.zone, res.vet and " (Vet)" or ""))
        if TS.lastResult and TS.lastResult.res == res then TS.lastResult.isPB = false TS.lastResult.discarded = true end
        TS.UI_Refresh()
        return
    end
    CommitGolds(res.splits, data)
    if res.isPB then
        -- keep the old PB so this one can still be undone (until the next run finishes)
        TS.sv.undoPB = { key = res.key, zone = res.zone, vet = res.vet, old = data.pb, total = res.total }
        local names, times = {}, {}
        for i, sp in ipairs(res.splits) do names[i] = sp.name times[i] = sp.t end
        data.pb = { total = res.total, splits = times, date = GetTimeStamp(), score = res.score }
        if #data.route == 0 then data.route = names end
    end
    table.insert(data.history, 1, { date = GetTimeStamp(), total = res.total, splits = res.splits, score = res.score, official = res.official })
    while #data.history > HISTORY_CAP do table.remove(data.history) end
    TS.UI_Refresh()
end

-- Answer to the "save new personal best?" prompt (from the pop-up, a chat link or a command).
function TS.ResolvePB(keep, quiet)
    local res = TS.pendingPB
    if not res then
        -- already saved (e.g. automatically at a loading screen): discarding now puts the old PB back
        if keep == false and TS.sv.undoPB then TS.UndoPB() return end
        if not quiet then d(TS.Tag() .. " No personal best is waiting to be saved.") end
        return
    end
    TS.pendingPB = nil
    TS.sv.pendingPB = nil
    ZO_Dialogs_ReleaseDialog("TAMRIELSPLITS_SAVE_PB")
    CommitResult(res, keep)
    if keep and not quiet then d(TS.Tag() .. " |cFFD700New personal best saved.|r") end
end

-- Puts back the personal best from before the last one was saved.
function TS.UndoPB()
    local u = TS.sv.undoPB
    if not u then
        d(TS.Tag() .. " There's no saved personal best to undo.")
        return
    end
    local data = TS.sv.zones[u.key]
    if data then data.pb = u.old end
    TS.sv.undoPB = nil
    d(string.format(TS.Tag() .. " Personal best for %s%s undone%s.", u.zone or "?", u.vet and " (Vet)" or "",
        (u.old and u.old.total) and (": back to " .. TS.FormatTime(u.old.total)) or ""))
    if TS.UI_Refresh then TS.UI_Refresh() end
end

-- A PB you didn't answer is saved at the next loading screen or logout, so it's never lost.
-- Chat then says so, with a link to undo it.
local function AutoSavePending()
    if not TS.pendingPB then return end
    TS.autoSavedPB = TS.pendingPB
    TS.ResolvePB(true, true)
end

function TS.PostAutoSavedPB()
    local res = TS.autoSavedPB
    if not res then return end
    TS.autoSavedPB = nil
    d(string.format(TS.Tag() .. " |cFFD700New personal best saved:|r %s%s  |cFFFFFF%s|r   %s",
        res.zone, res.vet and " (Vet)" or "", TS.FormatTime(res.total),
        string.format("|c%s|H1:%s:%s|h[%s]|h|r", "F26666", "tamrielsplits", "undopb", "Undo")))
end

-- Clickable [Save] / [Discard] in chat. Shown even with chat messages turned off, since it needs an answer.
local LINK_TYPE = "tamrielsplits"
local function ChatLink(action, label, color)
    return string.format("|c%s|H1:%s:%s|h[%s]|h|r", color, LINK_TYPE, action, label)
end

function TS.PostPendingPB()
    local res = TS.pendingPB
    if not res then return end
    d(string.format(TS.Tag() .. " |cFFD700New personal best waiting:|r %s%s  |cFFFFFF%s|r   %s   %s",
        res.zone, res.vet and " (Vet)" or "", TS.FormatTime(res.total),
        ChatLink("savepb", "Save", "5DDB85"), ChatLink("discardpb", "Discard", "F26666")))
    d(TS.Tag() .. " Or type |cFFFFFF/splits savepb|r or |cFFFFFF/splits discardpb|r. (If you don't answer, it's saved at your next loading screen.)")
end

local function OnLinkClicked(link, button, text, color, linkType, action)
    if linkType ~= LINK_TYPE then return end
    if action == "savepb" then TS.ResolvePB(true)
    elseif action == "discardpb" then TS.ResolvePB(false)
    elseif action == "undopb" then TS.UndoPB() end
    return true
end

local function AskToSavePB(res)
    if not TS.pbDialogRegistered then
        ZO_Dialogs_RegisterCustomDialog("TAMRIELSPLITS_SAVE_PB", {
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
            title = { text = "New personal best!" },
            mainText = { text = "<<1>>" },
            buttons = {
                { text = "Save",    callback = function() TS.ResolvePB(true) end },
                { text = "Discard", callback = function() TS.ResolvePB(false) end },
            },
            -- Closed without an answer (loading screen etc.): ask again in chat.
            noChoiceCallback = function() TS.PostPendingPB() end,
        })
        TS.pbDialogRegistered = true
    end
    local text = string.format("%s%s\n\n|cFFD700%s|r", res.zone, res.vet and " (Veteran)" or "", TS.FormatTime(res.total))
    if res.oldPB then
        text = text .. string.format("   (%s vs your old PB of %s)", TS.FormatDelta(res.total - res.oldPB), TS.FormatTime(res.oldPB))
    end
    text = text .. "\n\nSave this run as your new personal best?"
    ZO_Dialogs_ShowDialog("TAMRIELSPLITS_SAVE_PB", nil, { mainTextParams = { text } })
end

function TS.FinishRun()
    local r, z = TS.run, TS.zone
    if not r or r.finished or not z then return end
    Dbg("run finished")
    local last = r.splits[#r.splits]
    local finalTime = (last and last.t) or TS.Elapsed()
    r.finished = true
    r.finalTime = finalTime

    -- A PB still waiting for an answer from an earlier run gets saved now.
    if TS.pendingPB then TS.ResolvePB(true) end
    TS.sv.undoPB = nil           -- the previous run's PB can't be undone any more

    local data = z.data
    local oldPB = data.pb and data.pb.total
    local isPB = (not oldPB) or finalTime < oldPB
    local res = {
        key = z.key, zone = z.name, vet = z.vet, total = finalTime, oldPB = oldPB, isPB = isPB,
        splits = CopySplits(r.splits), score = r.score, official = r.official,
    }
    TS.lastResult = { zone = z.name, vet = z.vet, total = finalTime, delta = oldPB and (finalTime - oldPB), isPB = isPB, score = r.score, res = res }

    local line = string.format("%s%s finished in |cFFFFFF%s|r", z.name, z.vet and " (Vet)" or "", TS.FormatTime(finalTime))
    if oldPB then
        line = line .. string.format(" (%s vs PB)", TS.FormatDelta(finalTime - oldPB))
    end
    if isPB then line = line .. " |cFFD700— new personal best!|r" end
    if r.score then line = line .. string.format(" Score: %s", ZO_CommaDelimitNumber(r.score)) end
    Msg(line)

    if isPB and TS.sv.confirmPB then
        TS.pendingPB = res
        TS.sv.pendingPB = res      -- kept on disk until you answer
        AskToSavePB(res)
    else
        CommitResult(res, true)
    end

    TS.sv.activeRun = nil
    TS.UI_StopTicker()
    TS.UI_Refresh()
end

-- Discards the run (but keeps any gold segments you earned).
function TS.ResetRun(silent)
    if TS.run then Dbg("run reset") end
    TS.rowKills = {}
    TS.condDone, TS.condWhy = {}, {}
    if TS.run and not TS.run.finished then
        CommitGolds()
        if not silent then Msg("Run reset.") end
    end
    TS.run = nil
    TS.sv.activeRun = nil
    TS.fight = nil
    TS.UI_StopTicker()
    TS.UI_Refresh()
end

----------------------------------------------------------------------
-- Splitting
----------------------------------------------------------------------
local function RouteLength()
    return TS.zone and #TS.zone.data.route or 0
end

-- Which route row does this boss kill belong to? Returns nil if none.
-- Which open split (and which of its boss conditions) does this boss kill belong to?
local function FindRowForKill(killNames)
    local z, r = TS.zone, TS.run
    local norms = {}
    for i, n in ipairs(killNames) do
        norms[i] = Norm(n)
        local alias = z.data.aliases[norms[i]]
        if alias then norms[#norms + 1] = Norm(alias) end
    end
    local function rowOpen(j) return r.splits[j] == nil or r.splits[j].t == nil end
    local function condFor(j)
        local done = TS.condDone and TS.condDone[j]
        for ci, c in ipairs(z.conds[j] or {}) do
            if c.kind == "boss" and not (done and done[ci]) then
                for _, want in ipairs(c.match) do
                    for _, have in ipairs(norms) do
                        if NamesMatch(want, have) then return ci end
                    end
                end
            end
        end
    end
    -- Prefer the next splits in order, then any earlier split you skipped past.
    local nextIdx = #r.splits + 1
    for j = nextIdx, #z.data.route do
        if rowOpen(j) then local ci = condFor(j) if ci then return j, ci end end
    end
    for j = 1, nextIdx - 1 do
        if rowOpen(j) then local ci = condFor(j) if ci then return j, ci end end
    end
    return nil
end

local function GoldFor(r, z, idx, t)
    local prev = (idx == 1) and 0 or (r.splits[idx - 1] and r.splits[idx - 1].t)
    local best = z.data.best[idx]
    return prev ~= nil and t > prev and (best == nil or (t - prev) < best)
end

-- Fills row `idx` with time `t`. Rows passed over are marked skipped.
local function LogSplit(idx, t, name, reason)
    if not TS.IsDev() then return end
    local parts = {}
    local w = TS.condWhy and TS.condWhy[idx]
    if w then
        for ci = 1, 5 do
            local c = w[ci]
            if c then
                local label = (TS.TRIGGER_BY_ID[c.kind] and TS.TRIGGER_BY_ID[c.kind].label) or tostring(c.kind)
                parts[#parts + 1] = string.format("%s%s at %s", label, c.detail and (" (" .. c.detail .. ")") or "", TS.FormatTime(c.t))
            end
        end
        TS.condWhy[idx] = nil
    end
    if reason then table.insert(parts, 1, reason) end
    if #parts == 0 then parts[1] = "unknown" end
    Dbg("split %d (%s) filled at %s: %s", idx, tostring(name), TS.FormatTime(t), table.concat(parts, "; "))
    local log = TS.sv.devLog or {}
    TS.sv.devLog = log
    table.insert(log, 1, { row = idx, name = name, t = t, why = table.concat(parts, "\n"),
        zone = TS.zone and TS.zone.name, at = GetTimeStamp() })
    while #log > DEVLOG_CAP do table.remove(log) end
    if TS.Settings_Sync then TS.Settings_Sync() end
end

local function FillRow(idx, t, name, reason)
    local r, z = TS.run, TS.zone
    local route = z.data.route
    for j = #r.splits + 1, idx - 1 do r.splits[j] = { name = route[j], t = nil } end
    name = name or route[idx] or ("Split " .. idx)
    r.splits[idx] = { name = name, t = t, gold = GoldFor(r, z, idx, t) }
    LogSplit(idx, t, name, reason)
    if TS.condDone then TS.condDone[idx] = nil end
    SaveActiveRun()
    TS.UI_Refresh()
    if #route > 0 and r.splits[#route] and r.splits[#route].t then
        TS.FinishRun()
    end
end

-- Adds a split. killNames = list of boss names for auto-splits, nil for manual.
function TS.AddSplit(killNames, t, quiet)
    local r, z = TS.run, TS.zone
    if not r or r.finished or not z then return end
    t = t or TS.Elapsed()
    local route = z.data.route

    if killNames and #route > 0 then
        local row, ci = FindRowForKill(killNames)
        if row then
            -- A boss condition listing several bosses is met only once ALL of them have died this run,
            -- even if they die in separate stretches of combat. Time = the last death.
            TS.rowKills = TS.rowKills or {}
            local key = row .. ":" .. ci
            local got = TS.rowKills[key] or { names = {}, t = 0 }
            TS.rowKills[key] = got
            local wants = z.conds[row][ci].match or {}
            for _, n in ipairs(killNames) do
                local have = Norm(n)
                local alias = z.data.aliases[have]
                if alias and Norm(alias) == Norm(route[row]) then
                    for _, want in ipairs(wants) do got.names[want] = true end   -- learned name stands for the whole split
                end
                for _, want in ipairs(wants) do
                    if NamesMatch(want, have) then got.names[want] = true end
                end
            end
            if t > got.t then got.t = t end
            local missing = {}
            for _, want in ipairs(wants) do if not got.names[want] then missing[#missing + 1] = want end end
            if #missing == 0 then
                TS.rowKills[key] = nil
                Dbg("split %d (%s): bosses done", row, route[row] or "?")
                local names = {}
                for n in pairs(got.names) do names[#names + 1] = n end
                table.sort(names)
                Because("last death: " .. table.concat(killNames, " & ") .. (#names > 1 and ("; all of: " .. table.concat(names, ", ")) or ""))
                TS.SatisfyCond(row, ci, got.t)
            else
                Dbg("split %d (%s) waiting for: %s", row, route[row] or "?", table.concat(missing, ", "))
                local waitingFor = {}
                for part in ((route[row] or "") .. " & "):gmatch("(.-) & ") do
                    if not got.names[Norm(part)] then waitingFor[#waitingFor + 1] = part end
                end
                if #waitingFor == 0 then waitingFor = { "the rest" } end
                Msg(string.format("%s down — waiting for %s.", table.concat(killNames, " & "), table.concat(waitingFor, " & ")))
            end
        elseif not quiet then
            -- Probably a miniboss. Remember it briefly in case it was really a split with a different name.
            TS.unmatched = { names = killNames, t = t, at = Now() }
            Msg(string.format("Killed %s — not in this split list. Press Split within 15s to count it.", table.concat(killNames, " & ")))
        end
        return
    end

    local label = killNames and table.concat(killNames, " & ") or nil
    FillRow(#r.splits + 1, t, label, killNames and ("boss killed (no split list): " .. label) or "Split key pressed")
end

function TS.ManualSplit()
    if not TS.zone or (TS.sv.onlyInInstances and not TS.zone.eligible) then
        Msg("You're not in a dungeon, trial or arena.")
        return
    end
    if not TS.IsRunning() then
        if TS.run and TS.run.finished then TS.ResetRun(true) end
        TS.StartRun("manual")
        return
    end
    local u = TS.unmatched
    TS.unmatched = nil
    local route = TS.zone.data.route
    local idx = #TS.run.splits + 1
    -- A boss kill belongs to the boss split, not to the Trash split in front of it.
    if u and TS.RowType(TS.zone.data, idx) == "pull" and route[idx + 1] and TS.RowType(TS.zone.data, idx + 1) == "boss" then
        idx = idx + 1
    end
    if u and Now() - u.at < 15000 and route[idx] then
        -- Learn: next time this boss name fills this row automatically.
        for _, n in ipairs(u.names) do TS.zone.data.aliases[Norm(n)] = route[idx] end
        FillRow(idx, u.t, nil, "Split key pressed after an unlisted kill: " .. table.concat(u.names, " & "))
        Msg(string.format("Got it — %s will count as \"%s\" from now on.", table.concat(u.names, " & "), route[idx]))
        return
    end
    TS.AddSplit(nil, nil)
end

function TS.UndoSplit()
    TS.rowKills = {}
    TS.condDone, TS.condWhy = {}, {}
    local r = TS.run
    if not r or #r.splits == 0 then return end
    if r.finished then
        -- Reopen a run that ended by mistake. Records already written stay as they are.
        if TS.pendingPB then
            TS.pendingPB = nil
            TS.sv.pendingPB = nil
            ZO_Dialogs_ReleaseDialog("TAMRIELSPLITS_SAVE_PB")
        end
        r.finished = false
        r.finalTime = nil
        TS.UI_StartTicker()
    end
    table.remove(r.splits)
    while #r.splits > 0 and r.splits[#r.splits].t == nil do table.remove(r.splits) end
    SaveActiveRun()
    TS.UI_Refresh()
end

function TS.SkipSplit()
    local r = TS.run
    if not TS.IsRunning() then return end
    local idx = #r.splits + 1
    if idx > RouteLength() then return end
    r.splits[idx] = { name = TS.zone.data.route[idx], t = nil }
    SaveActiveRun()
    TS.UI_Refresh()
end

----------------------------------------------------------------------
-- Non-boss triggers: these only fire for the split you're currently on
----------------------------------------------------------------------
TS.recent = {}   -- last thing seen of each kind

----------------------------------------------------------------------
-- Memory: areas, enemies, NPC lines and quest updates seen in each instance,
-- kept between sessions so they can be picked when building splits.
----------------------------------------------------------------------
local MEMORY_CAP = { area = 60, enemy = 150, say = 80, quest = 60 }

function TS.MemoryFor(instanceName, create)
    local key = Norm(instanceName)
    local mem = TS.sv.memory[key]
    if not mem and create then
        mem = { name = instanceName, area = {}, enemy = {}, say = {}, quest = {} }
        TS.sv.memory[key] = mem
    end
    return mem
end

-- kind: "area", "enemy", "say" or "quest". Keeps first-seen order (roughly route order).
function TS.Remember(kind, text, tag)
    if not text or text == "" or not TS.zone or not TS.zone.eligible then return end
    local mem = TS.MemoryFor(TS.zone.name, true)
    local list = mem[kind]
    local n = Norm(text)
    if n == "" then return end
    for _, e in ipairs(list) do
        if Norm(e.text) == n then
            if tag == "boss" then e.tag = "boss" end
            return
        end
    end
    list[#list + 1] = { text = text, tag = tag }
    while #list > MEMORY_CAP[kind] do
        -- drop the oldest non-boss entry
        local drop = 1
        for i, e in ipairs(list) do if e.tag ~= "boss" then drop = i break end end
        table.remove(list, drop)
    end
end

local function AnyMatch(wants, haystacks)
    for _, want in ipairs(wants) do
        for _, h in ipairs(haystacks) do
            if h ~= "" and (h == want or h:find(want, 1, true)) then return true end
        end
    end
    return false
end

-- A fight ended without a wipe: any split whose boss/enemy part is already done and that only
-- waits for "Next fight ends" fills now, even if it isn't the current split (a boss killed out of order).
function TS.ConfirmFightEnd(t)
    local r, z = TS.run, TS.zone
    if not r or r.finished or not z or not z.conds or not TS.condDone then return end
    for row, done in pairs(TS.condDone) do
        local conds = z.conds[row]
        if conds and (r.splits[row] == nil or r.splits[row].t == nil) then
            local killDone, waitCi = false, nil
            for ci, c in ipairs(conds) do
                if (c.kind == "boss" or c.kind == "kill" or c.kind == "pull") and done[ci] then killDone = true end
                if c.kind == "combatEnd" and not done[ci] then waitCi = ci end
            end
            if killDone and waitCi then Because("fight ended without a wipe") TS.SatisfyCond(row, waitCi, t) end
            if r.finished then return end
        end
    end
end

-- kind: trigger id. texts: list of raw strings to match against (nil for combat triggers).
-- One condition of a split has happened. Fills the split when its mode says so.
function TS.SatisfyCond(row, ci, t)
    local z, r = TS.zone, TS.run
    if not r or r.finished or not z.conds[row] then return end
    TS.condDone = TS.condDone or {}
    local done = TS.condDone[row] or {}
    TS.condDone[row] = done
    if done[ci] then return end
    done[ci] = t
    local conds = z.conds[row]
    if TS.IsDev() then
        TS.condWhy = TS.condWhy or {}
        local w = TS.condWhy[row] or {}
        TS.condWhy[row] = w
        w[ci] = { kind = conds[ci] and conds[ci].kind, detail = TS.why, t = t }
    end
    TS.why = nil
    -- the last split of a veteran trial only fills on the game's trial-complete event
    if z.waitTrialEvent and row == z.trialEndRow then
        TS.Dbg("split %d: condition %d done, waiting for the trial to complete", row, ci)
        return
    end
    if z.mode[row] == "any" or #conds <= 1 then
        TS.condDone[row] = nil
        return FillRow(row, t)
    end
    -- With a boss/enemy condition in the row, "Next fight ends" only confirms the kill:
    -- the split keeps the time of the kill, not of the fight ending.
    local confirmOnly = false
    for _, c in ipairs(conds) do
        if c.kind == "boss" or c.kind == "kill" or c.kind == "pull" then confirmOnly = true end
    end
    local last, missing = 0, {}
    for k, c in ipairs(conds) do
        if c.kind ~= "manual" then
            if done[k] then
                if done[k] > last and not (confirmOnly and c.kind == "combatEnd") then last = done[k] end
            else
                missing[#missing + 1] = (TS.TRIGGER_BY_ID[c.kind] and TS.TRIGGER_BY_ID[c.kind].label) or c.kind
            end
        end
    end
    if #missing > 0 then
        TS.Dbg("split %d: condition %d done, still needs: %s", row, ci, table.concat(missing, ", "))
        return
    end
    TS.condDone[row] = nil
    FillRow(row, last)
end

-- kind: trigger id. texts: list of raw strings to match against (nil for combat triggers).
-- Non-boss conditions only count for the split you're currently on.
function TS.CheckTrigger(kind, texts, t)
    local r, z = TS.run, TS.zone
    if not r or r.finished or not z or not z.conds then return false end
    local idx = #r.splits + 1
    local conds = z.conds[idx]
    if not conds then return false end
    local hay
    if texts then
        hay = {}
        for i, s in ipairs(texts) do hay[i] = Norm(s) end
    end
    local hit = false
    for ci, c in ipairs(conds) do
        local done = TS.condDone and TS.condDone[idx]
        if c.kind == kind and not (done and done[ci]) and (not hay or AnyMatch(c.match, hay)) then
            local ok = true
            -- "Next fight ends" next to a boss/enemy condition only counts once those are done,
            -- so a trash fight ending before the boss doesn't tick it off early.
            if kind == "combatEnd" then
                for k, other in ipairs(conds) do
                    if k ~= ci and (other.kind == "boss" or other.kind == "kill" or other.kind == "pull") and not (done and done[k]) then ok = false end
                end
            end
            if kind == "kill" then
                local key = idx .. ":" .. ci
                TS.killProgress = TS.killProgress or {}
                TS.killProgress[key] = (TS.killProgress[key] or 0) + 1
                ok = TS.killProgress[key] >= (c.need or 1)
            end
            if ok then
                hit = true
                if texts then
                    local seen = {}
                    for _, s in ipairs(texts) do if s ~= "" then seen[#seen + 1] = s end end
                    Because(table.concat(seen, " / "))
                elseif kind == "combatEnd" then Because("fight ended without a wipe") end
                TS.SatisfyCond(idx, ci, t or TS.Elapsed())
                if #r.splits + 1 ~= idx or r.finished then break end   -- split filled
            end
        end
    end
    return hit
end

local function InZone() return TS.zone and TS.zone.eligible end

local function OnAnyDeath(_, result, _, _, _, _, _, _, targetName)
    local name = CleanName(targetName)
    if not name or not InZone() then return end
    -- DIED and DIED_XP can both report the same death
    local now = Now()
    if TS.lastDeath == name and now - (TS.lastDeathAt or 0) < 500 then return end
    TS.lastDeath, TS.lastDeathAt = name, now
    if TS.GroupWiped and TS.GroupWiped() then
        Dbg("%s died while the whole group was dead: ignored (encounter reset)", name)
        return
    end
    TS.recent.kill = name
    TS.Remember("enemy", name)
    TS.CheckTrigger("kill", { name })
end

local function CurrentAreaNames()
    return { CleanName(GetMapName()) or "", CleanName(GetPlayerActiveSubzoneName()) or "" }
end

-- Area splits fire when you walk INTO the area, not if you were already standing in it.
-- "Reach a spot": circle/box fire when you walk in (not if you were already inside);
-- a line fires when you cross it.
-- Who to check for a spot: you, plus (for "anyone in the group" spots) every groupmate
-- who is online and in this same instance. Each person gets a stable key (their name),
-- since group unit tags shift when people join or leave.
local function SpotUnits(spot)
    local units = { { tag = "player", id = "me" } }
    if not spot.group or type(GetGroupSize) ~= "function" then return units end
    local n = GetGroupSize()
    if type(n) ~= "number" or n < 2 then return units end
    for i = 1, n do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player")
           and (type(IsUnitOnline) ~= "function" or IsUnitOnline(tag))
           and (type(IsGroupMemberInSameInstanceAsPlayer) ~= "function" or IsGroupMemberInSameInstanceAsPlayer(tag)) then
            units[#units + 1] = { tag = tag, id = GetUnitName(tag) }
        end
    end
    return units
end

local function CheckSpots()
    local r, z = TS.run, TS.zone
    if not r or r.finished or not z or not z.conds then return end
    local idx = #r.splits + 1
    for ci, c in ipairs(z.conds[idx] or {}) do
        local spot = c.spot
        if c.kind == "spot" and spot and spot.complete then
            local key = idx .. ":" .. ci
            local fired, who = false, nil
            for _, u in ipairs(SpotUnits(spot)) do
                local ukey = key .. ":" .. u.id
                local zone, x, y, zz = PlayerPos(u.tag)
                local now = (zone == spot.zone) and { x, y, zz } or nil
                local prev = TS.spotPrev[ukey]
                TS.spotPrev[ukey] = now
                if prev ~= nil and now ~= nil and TS.CrossedLine(spot, prev, now) then fired = true end
                if fired then who = u; break end
            end
            if fired then
                if who.tag ~= "player" then Dbg("line crossed by %s", who.id) end
                Because("crossed by " .. (who.tag == "player" and "you" or who.id))
                TS.SatisfyCond(idx, ci, TS.Elapsed())
                if #r.splits + 1 ~= idx then return end
            end
        end
    end
end

local function CheckArea()
    if not InZone() then return end
    TS.spotPrev = TS.spotPrev or {}
    CheckSpots()
    local names = CurrentAreaNames()
    TS.recent.area = (names[2] ~= "" and names[2] ~= names[1]) and (names[1] .. " / " .. names[2]) or names[1]
    TS.Remember("area", names[1])
    if names[2] ~= "" and names[2] ~= names[1] then TS.Remember("area", names[2]) end
    local r, z = TS.run, TS.zone
    if not r or r.finished or not z.conds then return end
    local idx = #r.splits + 1
    local hay = { Norm(names[1]), Norm(names[2]) }
    for ci, c in ipairs(z.conds[idx] or {}) do
        if c.kind == "area" then
            local key = idx .. ":" .. ci
            local now = AnyMatch(c.match, hay)
            local before = TS.areaLast[key]
            TS.areaLast[key] = now
            -- fires when you walk INTO the area, not if you were already standing in it
            if now and before == false then
                Because("walked into " .. TS.recent.area)
                TS.SatisfyCond(idx, ci, TS.Elapsed())
                if #r.splits + 1 ~= idx then return end
            end
        end
    end
end
TS.CheckArea = CheckArea

local function OnQuestCounter(_, _, questName, conditionText)
    if not InZone() then return end
    TS.recent.quest = conditionText or questName
    TS.Remember("quest", conditionText)
    TS.CheckTrigger("quest", { conditionText or "", questName or "" })
end

local function OnQuestAdvanced(_, journalIndex, questName)
    if not InZone() then return end
    local stepText = GetJournalQuestStepInfo(journalIndex, 1) or ""
    local cond = GetJournalQuestConditionInfo(journalIndex, 1, 1)
    TS.recent.quest = (cond ~= "" and cond) or stepText
    TS.Remember("quest", (cond ~= "" and cond) or stepText)
    TS.CheckTrigger("quest", { cond, stepText, questName or "" })
end

local function OnQuestComplete(_, questName)
    if not InZone() then return end
    TS.recent.quest = (questName or "") .. " (complete)"
    TS.CheckTrigger("quest", { questName or "", "complete" })
end

local MONSTER_CHANNELS = {}
local function OnChat(_, channelType, fromName, text)
    if not MONSTER_CHANNELS[channelType] or not InZone() then return end
    local who = CleanName(fromName) or ""
    TS.recent.say = (who ~= "" and (who .. ": ") or "") .. (text or "")
    TS.Remember("say", text and string.sub(text, 1, 140), who ~= "" and who or nil)
    TS.CheckTrigger("say", { text or "", who })
end

----------------------------------------------------------------------
-- Boss detection
----------------------------------------------------------------------
-- TS.fight = { bosses = { [name] = { max, minPct, dead, deathMs, zeroMs, lastSeenMs } } }
TS.fight = nil

-- A boss seen alive again (encounter reset after a wipe) no longer counts as killed
-- towards a split that's waiting for several bosses.
local function BossAliveAgain(name)
    local pending = TS.rowKills
    if not pending or not next(pending) or not TS.zone then return end
    local n = Norm(name)
    for row, got in pairs(pending) do
        for want in pairs(got.names) do
            if NamesMatch(want, n) then
                Dbg("%s is alive again: its earlier kill no longer counts", name)
                got.names[want] = nil
                if not next(got.names) then pending[row] = nil end
            end
        end
    end
end

-- True when you and everyone in your group who is here are dead. Bosses can read as dead while
-- the encounter resets after a wipe, so nothing that "dies" while the whole group is down is a kill.
local function GroupWiped()
    if not IsUnitDead("player") then return false end
    local n = GetGroupSize()
    local here = GetUnitZoneIndex("player")
    for i = 1, n do
        local u = "group" .. i
        if DoesUnitExist(u) and not IsUnitDead(u)
            and IsUnitOnline(u) and GetUnitZoneIndex(u) == here then
            return false                       -- someone here is still alive
        end
    end
    return true
end
TS.GroupWiped = GroupWiped

-- Marks a boss of this fight as dead (the time is when its health hit 0, if that was just before).
local function MarkDead(name, how)
    local f = TS.fight
    local b = f and name and f.bosses[name]
    if not b then return end
    if GroupWiped() then
        Dbg("%s reads dead (%s) but the whole group is dead: encounter reset, not a kill", name, how)
        return
    end
    local now = TS.Elapsed()
    if b.lastDeathEvent and now - b.lastDeathEvent < 300 then return end   -- same death reported twice
    b.lastDeathEvent = now
    b.dead = true
    b.deathMs = (b.zeroMs and now - b.zeroMs <= DEATH_TIME_WINDOW) and b.zeroMs or now
    b.zeroMs = nil
    Dbg("%s died (%s)", name, how)
end

local function ScanBosses()
    if not TS.fight then TS.fight = { bosses = {} } end
    local bosses = TS.fight.bosses
    local t = TS.Elapsed()
    for i = 1, MAX_BOSS_UNITS do
        local unit = "boss" .. i
        if DoesUnitExist(unit) then
            local name = CleanName(GetUnitName(unit))
            if name then
                local cur, max = GetUnitPower(unit, COMBAT_MECHANIC_FLAGS_HEALTH)
                local b = bosses[name]
                if not b then
                    b = { max = max, minPct = 1, dead = false }
                    TS.Remember("enemy", name, "boss")
                    bosses[name] = b
                    Dbg("boss bar: %s (%s, %d%%)", name, unit, math.floor(((max and max > 0) and cur / max or 1) * 100))
                    if IsUnitInCombat("player") then TS.CheckTrigger("pull", { name }, t) end
                end
                local pct = (max and max > 0) and (cur / max) or 1
                if pct < b.minPct then b.minPct = pct end
                b.lastSeenMs = t
                b.present = true
                if cur == 0 or IsUnitDead(unit) then
                    if not b.zeroMs then b.zeroMs = t end
                    -- still on the field, dead, a second later: that's a body, not a reset
                    b.deadSince = b.deadSince or {}
                    b.deadSince[unit] = b.deadSince[unit] or t
                    b.counted = b.counted or {}
                    if not b.counted[unit] and t - b.deadSince[unit] >= STAYED_DEAD_MS then
                        b.counted[unit] = true             -- each copy of a same-name boss counts once
                        MarkDead(name, "stayed dead")
                    end
                else
                    if b.deadSince then b.deadSince[unit] = nil end
                    if b.counted then b.counted[unit] = nil end
                    BossAliveAgain(name)
                end
            end
        end
    end
end

local function OnBossDied(...)
    OnAnyDeath(...)
    local targetName = select(9, ...)
    local f = TS.fight
    if not f then return end
    local name = CleanName(targetName)
    local b = name and f.bosses[name]
    if b then MarkDead(name, "death event") end
end

-- Called a moment after combat ends: decides whether that fight was a boss kill.
-- wiped = you were dead when combat ended. On a wipe the game resets and hides the bosses, which
-- would otherwise look like a boss that dropped low and vanished. So after a wipe the fight only
-- counts if EVERY boss in it actually died (e.g. the last boss died, then the group fell over);
-- one twin down and then a wipe counts for nothing.
-- Returns true when the fight had bosses and every one of them died.
local function EvaluateFight(wiped)
    local f = TS.fight
    TS.fight = nil
    if not f then return false end
    local allDead, any = true, false
    for _, b in pairs(f.bosses) do
        any = true
        if not b.dead then allDead = false end
    end
    allDead = any and allDead
    if not TS.IsRunning() or not TS.sv.autoSplit then return allDead end
    if wiped and not allDead then
        Dbg("fight over: wipe with a boss still alive, no kills counted")
        return false
    end

    local names, killTime, count = {}, 0, 0
    -- Re-check which bosses are still standing right now.
    local standing = {}
    for i = 1, MAX_BOSS_UNITS do
        local unit = "boss" .. i
        if DoesUnitExist(unit) and not IsUnitDead(unit) then
            local cur = GetUnitPower(unit, COMBAT_MECHANIC_FLAGS_HEALTH)
            local n = CleanName(GetUnitName(unit))
            if n and cur and cur > 0 then standing[n] = true end
        end
    end

    local someoneStanding = false
    for name, b in pairs(f.bosses) do
        count = count + 1
        local defeated = not standing[name] and b.dead
        if defeated then
            names[#names + 1] = name
            local t = b.deathMs or b.lastSeenMs or TS.Elapsed()
            if t > killTime then killTime = t end
        else
            someoneStanding = true
        end
    end
    if count > 0 then
        local seen = {}
        for name, b in pairs(f.bosses) do
            seen[#seen + 1] = string.format("%s[%s%s, low %d%%]", name, b.dead and "dead" or "alive",
                standing[name] and ", standing" or "", math.floor(b.minPct * 100))
        end
        Dbg("fight over: %s", table.concat(seen, "  "))
    end
    if count == 0 or #names == 0 then return allDead end

    -- Bosses that died still count, even if another boss of the fight survived (e.g. one twin down,
    -- then a wipe). A split only fills once all of ITS bosses are dead, and a boss that resets
    -- (seen alive again) is forgotten, so wipes can't complete a split.
    table.sort(names)
    TS.AddSplit(names, killTime, someoneStanding)
    return allDead
end

local function StartPolling()
    EM:UnregisterForUpdate(TS.name .. "_CombatEnd")
    EM:RegisterForUpdate(TS.name .. "_Poll", POLL_MS, ScanBosses)
    ScanBosses()
end

local function StopPolling()
    EM:UnregisterForUpdate(TS.name .. "_Poll")
end

local function OnCombatState(_, inCombat)
    if not TS.zone or not TS.zone.eligible then return end
    Dbg(inCombat and "combat start" or "combat end")
    if inCombat then
        local fresh = not TS.run
        -- Trials wait for the game's own trial timer; everything else starts on the first fight.
        if fresh and not TS.IsTrialHere() then TS.StartRun("combat") end
        -- A flicker (combat resuming within the delay) isn't a new fight.
        local wasPending = TS.combatEndPending
        TS.combatEndPending = nil
        if not fresh and not wasPending then TS.CheckTrigger("combatStart") end
        StartPolling()
    else
        StopPolling()
        ScanBosses()
        local dropT = TS.Elapsed()
        TS.combatEndPending = true
        EM:UnregisterForUpdate(TS.name .. "_CombatEnd")
        EM:RegisterForUpdate(TS.name .. "_CombatEnd", COMBAT_END_DELAY, function()
            EM:UnregisterForUpdate(TS.name .. "_CombatEnd")
            if IsUnitInCombat("player") then return end
            TS.combatEndPending = nil
            local wiped = IsUnitDead("player")
            local idx = TS.run and #TS.run.splits + 1
            local allDead = EvaluateFight(wiped)
            -- The fight really ended (not a wipe): you're alive, or you died but your group
            -- finished every boss. "Next fight ends" only counts for the split that was current
            -- during this fight, so one fight can't fill two splits.
            local ended = not GroupWiped() and (not wiped or allDead)
            if wiped then Dbg(ended and "you died but the group finished the fight" or "fight over while you were dead: not counted as the fight ending") end
            if ended then TS.ConfirmFightEnd(dropT) end
            if ended and TS.run and #TS.run.splits + 1 == idx then
                TS.CheckTrigger("combatEnd", nil, dropT)
            end
        end)
    end
end

-- Fires the moment a boss's health changes, so a kill is stamped to the millisecond
-- instead of waiting for the next health check.
local function OnBossHealth(_, unitTag, _, _, powerValue)
    local f = TS.fight
    if not f then return end
    local name = CleanName(GetUnitName(unitTag))
    if not name then return end
    local b = f.bosses[name]
    if powerValue > 0 then
        if b then
            local _, max = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
            local pct = (max and max > 0) and (powerValue / max) or 1
            if pct < b.minPct then b.minPct = pct end
            b.zeroMs = nil
        end
        BossAliveAgain(name)
        return
    end
    if not b then
        local _, max = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
        b = { max = max, minPct = 1, dead = false }
        f.bosses[name] = b
        TS.Remember("enemy", name, "boss")
    end
    -- Not a kill by itself (a reset can read 0 too): remember the moment for the death event.
    b.zeroMs = TS.Elapsed()
    Dbg("%s (%s) health 0", name, unitTag)
end

-- The game's "this unit is now dead" for boss units.
local function OnBossDeathState(_, unitTag, isDead)
    if not isDead or not TS.fight then return end
    MarkDead(CleanName(GetUnitName(unitTag)), "death state")
end

local function OnBossesChanged()
    if IsUnitInCombat("player") then ScanBosses() end
end

----------------------------------------------------------------------
-- Zone changes and trial events
----------------------------------------------------------------------
----------------------------------------------------------------------
-- Time in instance: how long YOU have been inside this instance (since zoning in),
-- separate from the run and from the game's trial timer. Survives /reloadui.
----------------------------------------------------------------------
TS.instance = nil

function TS.UpdateInstanceClock(key, eligible)
    local sv = TS.sv
    if not eligible then
        TS.instance, sv.instance = nil, nil
        return
    end
    if TS.instance and TS.instance.key == key then
        -- Usually a loading screen inside the same instance. But in a veteran trial whose game clock
        -- went back to zero, this is a fresh copy (the old one was reset): start over.
        if not TS.IsFreshTrialInstance() then return end
        TS.NewInstance(true)
        return
    end
    local saved = sv.instance
    local now = GetTimeStamp()
    if not TS.instance and saved and saved.key == key and now - (saved.lastSeen or 0) < 120 then
        -- came back from /reloadui (or a quick disconnect): keep counting from the original entry
        TS.instance = { key = key, startMs = Now() - (now - saved.wallStart) * 1000, from = saved.from, gen = saved.gen }
    else
        TS.instance = { key = key, startMs = Now() }
        sv.instance = { key = key, wallStart = now }
    end
    if TS.GroupSync and TS.GroupSync.OnEnteredInstance then TS.GroupSync.OnEnteredInstance() end
    sv.instance.lastSeen = now
end

-- When you last loaded into this instance (a real loading screen, not /reloadui).
-- /splits newinstance uses it to set the clock to your own time inside.
function TS.TrackLoadIn(key, eligible)
    local sv, now = TS.sv, GetTimeStamp()
    if not eligible then
        sv.loadIn, TS.loadInMs = nil, nil
        return
    end
    local saved = sv.loadIn
    local firstAfterUiLoad = (TS.zone == nil)
    if firstAfterUiLoad and saved and saved.key == key and now - (saved.lastSeen or 0) < 120 then
        TS.loadInMs = Now() - (now - saved.wall) * 1000      -- came back from /reloadui
    else
        TS.loadInMs = Now()
        sv.loadIn = { key = key, wall = now }
    end
    sv.loadIn.lastSeen = now
end

-- True when the game's trial clock says this trial hasn't started, but we saw it running before.
function TS.IsFreshTrialInstance()
    if not (TS.instance and TS.instance.raidSeen) then return false end
    if type(IsRaidInProgress) ~= "function" then return false end
    return not IsRaidInProgress() and ((type(GetRaidDuration) == "function" and GetRaidDuration()) or 0) == 0
end

-- Start the instance clock (and any run here) over, e.g. after the instance was reset.
-- The clock is set to your own time inside: counted from when you last loaded into this instance.
function TS.NewInstance(silent)
    local z = TS.zone
    if TS.run then TS.ResetRun(true) end
    if z and z.eligible then
        local start = Now()
        local loadIn = TS.sv.loadIn
        if TS.loadInMs and loadIn and loadIn.key == z.key then start = TS.loadInMs end
        local manual = not silent
        local gen = (manual and TS.GroupSync and TS.GroupSync.NewGeneration) and TS.GroupSync.NewGeneration() or 0
        TS.instance = { key = z.key, startMs = start, gen = gen }
        local now = GetTimeStamp()
        TS.sv.instance = { key = z.key, wallStart = now - math.floor((Now() - start) / 1000), lastSeen = now, gen = gen }
        if manual and TS.GroupSync and TS.GroupSync.OnReset then
            TS.GroupSync.OnReset()
        elseif TS.GroupSync and TS.GroupSync.OnEnteredInstance then
            TS.GroupSync.OnEnteredInstance()
        end
    end
    if TS.UI_InstanceTick then TS.UI_InstanceTick() end
    if not silent then
        local ms = TS.InstanceElapsed()
        Msg("Run restarted. Instance clock set to your time here" .. (ms and (": " .. TS.ClockText(ms)) or "") .. ".")
    end
end

function TS.InstanceElapsed()
    return TS.instance and (Now() - TS.instance.startMs) or nil
end

local function OnPlayerActivated()
    TS.OnPlayerActivated = OnPlayerActivated
    local key, name, vet, eligible = TS.GetZoneInfo()
    Dbg("loaded into %s (%s)%s", tostring(name), vet and "veteran" or "normal", eligible and "" or ", not an instance")

    -- Left the zone the run was in?
    if TS.run and TS.run.zoneKey ~= key then
        if not TS.run.finished then
            local route = RouteLength()
            local splits = #TS.run.splits
            if route == 0 and splits > 0 then
                TS.FinishRun()          -- first run here: the last boss you killed is the finish line
            else
                if splits > 0 then Msg("Left the instance before the end — run not saved (gold segments kept).") end
                TS.ResetRun(true)
            end
        end
        TS.run = nil
    end

    TS.TrackLoadIn(key, eligible)
    TS.zone = { key = key, name = name, vet = vet, eligible = eligible }
    TS.UpdateInstanceClock(key, eligible)
    if eligible then
        TS.zone.data = TS.GetZoneData(key, name, vet)
        -- Remember what kind of place this is, for zones without a built-in list.
        if not TS.zone.data.kind then
            TS.zone.data.kind = IsPlayerInRaid() and "trial" or TS.ZoneCategory(name)
        end
        BuildMatchers()
        if not TS.run then
            TryResume()
        end
    end
    TS.UI_OnZoneChanged()
    TS.SyncTrialClock()
end

-- Veteran trials wait for the game's trial timer. (Normal trials have no trial timer,
-- so they start on the first fight like dungeons.)
function TS.IsTrialHere()
    local z = TS.zone
    if not z or not z.vet then return false end
    if IsPlayerInRaid() then return true end
    return z.name ~= nil and TS.ZoneCategory(z.name, z.data) == "trial"
end

-- Veteran trials: follow the game's own trial clock (the same for everyone in the group).
-- Joining late or reloading mid-trial picks up the right time; drift is corrected.
function TS.SyncTrialClock()
    if type(GetRaidDuration) ~= "function" or type(IsRaidInProgress) ~= "function" then return end
    local z = TS.zone
    if not z or not z.eligible or not TS.IsTrialHere() or not IsRaidInProgress() then return end
    local d = GetRaidDuration()
    if not d or d <= 0 then return end
    if TS.instance then TS.instance.raidSeen = true end
    local r = TS.run
    -- A run from an older copy of this trial (game clock restarted well below our time): start fresh.
    if r and not r.finished and r.zoneKey == z.key and (Now() - r.startMs) > d + 10000 and d < 10000 then
        TS.ResetRun(true)
        r = nil
    end
    if r and r.finished then return end
    if not r then
        TS.StartRun("trial")
        r = TS.run
        if not r then return end
        r.startMs = Now() - d
        SaveActiveRun()
        TS.UI_Refresh()
    elseif r.zoneKey == z.key and math.abs((Now() - r.startMs) - d) > 250 then
        r.startMs = Now() - d
        SaveActiveRun()
    end
end

local function OnTrialStarted()
    -- The trial just started, so anything still running belongs to an older copy of it.
    if TS.zone and TS.zone.eligible and TS.IsRunning() and TS.Elapsed() > 10000 then TS.ResetRun(true) end
    if TS.zone and TS.zone.eligible and not TS.IsRunning() then
        if TS.run then TS.ResetRun(true) end
        TS.StartRun("trial")
    end
end

----------------------------------------------------------------------
-- Recent trial scores (last 10, all profiles) + replaying the end-of-trial announcement
----------------------------------------------------------------------
local SCORE_CAP = 10

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
end

local function RecordScore(trialName, score, totalTime)
    local entry = {
        name = CleanName(trialName) or (TS.zone and TS.zone.name) or "Trial",
        vet = (TS.zone == nil) or TS.zone.vet == true,
        score = score, time = totalTime, date = GetTimeStamp(),
        vitalityBonus = Call(GetCurrentRaidLifeScoreBonus),
        revives = Call(GetRaidReviveCountersRemaining),
        revivesMax = Call(GetCurrentRaidStartingReviveCounters),
        profile = TS.ActiveProfile(),
    }
    local dur, target = Call(GetRaidDuration), Call(GetRaidTargetTime)
    if dur and target then entry.underTarget = dur <= target end
    local list = TS.sv.recentScores
    table.insert(list, 1, entry)
    while #list > SCORE_CAP do table.remove(list) end
end

local function ClockText(ms)
    local secs = math.floor((ms or 0) / 1000)
    local h, m, sec = math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
    return string.format("%d:%02d", m, sec)
end
TS.ClockText = ClockText

function TS.ScoreVitalityText(e)
    if e.revives and e.revivesMax then return string.format("%d/%d", e.revives, e.revivesMax) end
    return "-"
end

-- Shows the score again in the middle of the screen, like the game does when a trial ends.
function TS.ShowScore(e)
    if not e or not CENTER_SCREEN_ANNOUNCE then return end
    local timeText = ClockText(e.time)
    local shown = false
    -- First try the game's own end-of-trial layout.
    if CSA_CATEGORY_RAID_COMPLETE_TEXT then
        shown = pcall(function()
            local p = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_RAID_COMPLETE_TEXT, SOUNDS.RAID_TRIAL_COMPLETED)
            if not p.SetEndOfRaidData then error("no raid layout") end
            local revives = (e.revives and e.revivesMax and SI_REVIVE_COUNTER_REVIVES_USED)
                and zo_strformat(SI_REVIVE_COUNTER_REVIVES_USED, e.revives, e.revivesMax) or TS.ScoreVitalityText(e)
            p:SetEndOfRaidData({ e.score, timeText, e.underTarget and true or false, e.vitalityBonus or 0, revives })
            p:SetText(SI_TRIAL_COMPLETED_LARGE and zo_strformat(SI_TRIAL_COMPLETED_LARGE, e.name) or (e.name .. " Complete"))
            if p.SetCSAType and CENTER_SCREEN_ANNOUNCE_TYPE_RAID_TRIAL then p:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_RAID_TRIAL) end
            CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(p)
        end)
    end
    -- Otherwise a large announcement with the same numbers.
    if not shown then
        local p = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, SOUNDS.RAID_TRIAL_COMPLETED)
        p:SetText(e.name .. " - Trial Complete",
            string.format("Score %s     Time %s     Vitality %s", ZO_CommaDelimitNumber(e.score or 0), timeText, TS.ScoreVitalityText(e)))
        CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(p)
    end
end

local function OnTrialComplete(_, trialName, score, totalTime)
    if score then RecordScore(trialName, score, totalTime) end
    local r, z = TS.run, TS.zone
    if r and r.finished then
        -- Already finished on the last boss; just attach the score.
        if TS.lastResult then TS.lastResult.score = score end
        if TS.pendingPB then
            TS.pendingPB.score, TS.pendingPB.official = score, totalTime
        else
            local h = z and z.data and z.data.history[1]
            if h then h.score = score h.official = totalTime end
            if z and z.data and z.data.pb and TS.lastResult and TS.lastResult.isPB then z.data.pb.score = score end
        end
        return
    end
    if not TS.IsRunning() then return end
    r.score, r.official = score, totalTime
    local t = TS.Elapsed()
    if z.trialEndRow then
        FillRow(z.trialEndRow, t, nil, "the game's trial-complete event")
    else
        r.splits[#r.splits + 1] = { name = TRIAL_END_LABEL, t = t, gold = GoldFor(r, z, #r.splits + 1, t) }
        TS.FinishRun()
    end
end

----------------------------------------------------------------------
-- Comparisons used by the UI
----------------------------------------------------------------------
function TS.GetComparison()
    local z, r = TS.zone, TS.run
    if not z or not z.data then return nil end
    local data = z.data
    local c = {}
    c.pb = data.pb and data.pb.total
    local sob, complete = 0, #data.route > 0
    for i = 1, #data.route do
        if data.best[i] then sob = sob + data.best[i] else complete = false end
    end
    c.sumOfBest = complete and sob or nil

    if r and complete and not r.finished then
        -- Best possible: time at the last real split + best segments for everything after it.
        local lastIdx, lastT = 0, 0
        for i, s in ipairs(r.splits) do
            if s.t then lastIdx, lastT = i, s.t end
        end
        if lastIdx == #r.splits then
            local rest = 0
            for i = lastIdx + 1, #data.route do rest = rest + (data.best[i] or 0) end
            c.bestPossible = math.max(lastT + rest, TS.Elapsed())
        end
    end

    -- Previous segment delta vs PB segment
    local cmp = r and r.compare
    if r and #r.splits > 0 and cmp then
        local i = #r.splits
        local cur, prev = r.splits[i], r.splits[i - 1]
        local pbCur, pbPrev = cmp[i], cmp[i - 1] or (i == 1 and 0 or nil)
        local prevT = prev and prev.t or (i == 1 and 0 or nil)
        if cur.t and prevT and pbCur and pbPrev then
            c.prevSegDelta = (cur.t - prevT) - (pbCur - pbPrev)
        end
    end
    return c
end

----------------------------------------------------------------------
-- Profiles: separate sets of splits + records (e.g. one per group).
-- The active profile's records sit in sv.zones; every other profile keeps its own copy
-- in sv.profiles[name].zones. Switching swaps them, so nothing is stored twice.
----------------------------------------------------------------------
local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = DeepCopy(v) end
    return out
end

-- Copy of a profile's split lists only: no PBs, best segments or history.
local function SplitsOnly(zones)
    local out = {}
    for key, data in pairs(zones or {}) do
        out[key] = {
            name = data.name, vet = data.vet, kind = data.kind, custom = data.custom, preset = data.preset,
            route = DeepCopy(data.route or {}), triggers = DeepCopy(data.triggers or {}),
            triggerTypes = DeepCopy(data.triggerTypes or {}), aliases = DeepCopy(data.aliases or {}),
            best = {}, history = {},
        }
    end
    return out
end

function TS.ActiveProfile() return TS.sv.activeProfile or "Default" end

function TS.ProfileNames()
    local list, seen = {}, {}
    local function add(n) if n and not seen[n] then seen[n] = true list[#list + 1] = n end end
    add(TS.ActiveProfile())
    for name in pairs(TS.sv.profiles) do add(name) end
    table.sort(list, function(a, b)
        if a == "Default" then return true elseif b == "Default" then return false end
        return zo_strlower(a) < zo_strlower(b)
    end)
    return list
end

local function ProfileZones(name)
    if name == TS.ActiveProfile() then return TS.sv.zones end
    local p = TS.sv.profiles[name]
    return p and p.zones or {}
end

function TS.ValidProfileName(name, except)
    name = zo_strtrim(name or "")
    if name == "" or #name > 30 then return nil end
    for _, n in ipairs(TS.ProfileNames()) do
        if zo_strlower(n) == zo_strlower(name) and n ~= except then return nil end
    end
    return name
end

function TS.SwitchProfile(name)
    local sv = TS.sv
    local current = TS.ActiveProfile()
    if name == current or not (sv.profiles[name]) then return false end
    if TS.pendingPB then TS.ResolvePB(true) end      -- an unanswered PB is saved to the profile it belongs to
    if TS.run then TS.ResetRun(true) end
    sv.profiles[current] = sv.profiles[current] or {}
    sv.profiles[current].zones = sv.zones
    sv.zones = sv.profiles[name].zones or {}
    sv.profiles[name].zones = nil
    sv.activeProfile = name
    sv.activeRun = nil
    if TS.OnPlayerActivated then TS.OnPlayerActivated() end
    TS.UI_Refresh()
    if TS.Editor and TS.Editor.Refresh then TS.Editor.Refresh() end
    d(string.format(TS.Tag() .. " Profile: |cFFFFFF%s|r", name))
    return true
end

-- copyFrom: nil = start with built-in splits only; otherwise a profile name whose splits are copied (no times).
function TS.CreateProfile(name, copyFrom)
    name = TS.ValidProfileName(name)
    if not name then return nil end
    TS.sv.profiles[name] = { zones = copyFrom and SplitsOnly(ProfileZones(copyFrom)) or {} }
    return name
end

function TS.RenameProfile(old, new)
    new = TS.ValidProfileName(new, old)
    if not new or new == old then return false end
    local sv = TS.sv
    sv.profiles[new] = sv.profiles[old] or {}
    sv.profiles[old] = nil
    if sv.activeProfile == old then sv.activeProfile = new end
    TS.UI_Refresh()
    return true
end

function TS.DeleteProfile(name)
    if name == TS.ActiveProfile() or #TS.ProfileNames() <= 1 then return false end
    TS.sv.profiles[name] = nil
    return true
end

----------------------------------------------------------------------
-- Share / slash commands
----------------------------------------------------------------------
function TS.ShareLastRun()
    local res = TS.lastResult
    if not res then Msg("No finished run to share yet.") return end
    local text = string.format("%s%s: %s", res.zone, res.vet and " (Vet)" or "", TS.FormatTime(res.total))
    if res.isPB then text = text .. " (new PB!)" elseif res.delta then text = text .. string.format(" (%s vs PB)", TS.FormatDelta(res.delta)) end
    if res.score then text = text .. " | Score " .. res.score end
    local channel = IsUnitGrouped("player") and CHAT_CHANNEL_PARTY or CHAT_CHANNEL_SAY
    StartChatInput(text, channel)   -- fills the chat box; you press Enter to send
end

function TS.ResetZoneRecords()
    if not TS.zone or not TS.zone.data then return end
    TS.sv.zones[TS.zone.key] = nil
    TS.zone.data = TS.GetZoneData(TS.zone.key, TS.zone.name, TS.zone.vet)
    BuildMatchers()
    TS.ResetRun(true)
    Msg("Records cleared for " .. TS.zone.name .. (TS.zone.vet and " (Vet)." or "."))
end

local function OnSlash(arg)
    arg = zo_strlower(zo_strtrim(arg or ""))
    if arg == "" or arg == "toggle" then TS.ToggleWindow()
    elseif arg == "split" then TS.ManualSplit()
    elseif arg == "undo" then TS.UndoSplit()
    elseif arg == "skip" then TS.SkipSplit()
    elseif arg == "reset" then TS.ResetRun()
    elseif arg == "share" then TS.ShareLastRun()
    elseif arg == "clearzone" then TS.ResetZoneRecords()
    elseif arg == "settings" then TS.OpenSettings()
    elseif arg == "collapse" then TS.ToggleCollapsed()
    elseif arg == "debug" then
        TS.debug = not TS.debug
        Msg("Debug messages " .. (TS.debug and "ON (type /splits debug again to turn off)" or "OFF") .. ".")
    elseif arg == "newinstance" then TS.NewInstance()
    elseif arg == "hidegroup" then TS.HideGroup.Toggle()
    elseif TS.IsDev() and arg == "devreset settings" then TS.DevResetSettings()
    elseif TS.IsDev() and arg == "devreset all" then TS.DevWipeAll()
    elseif arg:sub(1, 8) == "profile " then
        local want = zo_strtrim(arg:sub(9))
        for _, n in ipairs(TS.ProfileNames()) do
            if zo_strlower(n) == want then TS.SwitchProfile(n) return end
        end
        Msg("No profile called \"" .. want .. "\". Profiles: " .. table.concat(TS.ProfileNames(), ", "))
    elseif arg == "savepb" then TS.ResolvePB(true)
    elseif arg == "discardpb" then TS.ResolvePB(false)
    elseif arg == "undopb" then TS.UndoPB()
    else
        Msg("/splits [toggle | split | undo | skip | reset | share | clearzone | settings | savepb | discardpb | undopb | newinstance | hidegroup | debug]")
    end
end
----------------------------------------------------------------------
-- Preset fixes: boss rows that were missing from a built-in list are added to
-- split lists people already saved (every profile), right before the boss that follows them.
----------------------------------------------------------------------
local PRESET_FIXES = {
    { zone = "Ossein Cage", add = "Shaper of Flesh", before = "Jynorah and Skorkhif" },   -- 2.13.2
}

local function FixZone(data, fix)
    if not data or not data.route or Norm(data.name or "") ~= Norm(fix.zone) then return false end
    local route = data.route
    local at
    for i, label in ipairs(route) do
        if Norm(label) == Norm(fix.add) then return false end          -- already there
        if not at and Norm(label) == Norm(fix.before) then at = i end
    end
    if not at then return false end
    if at > 1 and TS.RowType(data, at - 1) == "pull" then at = at - 1 end   -- go in front of that boss's trash split
    -- shift every per-row table down by one from 'at'
    local n = #route
    local function shift(t)
        if not t then return end
        for i = n, at, -1 do t[i + 1] = t[i] end
        t[at] = nil
    end
    shift(data.route); data.route[at] = fix.add
    shift(data.triggers); shift(data.triggerTypes); shift(data.extraConds); shift(data.condMode)
    shift(data.best)
    if data.pb and data.pb.splits then shift(data.pb.splits) end
    data.best[at + 1] = nil            -- the next segment now starts at the new boss, so its old best no longer fits
    data.extraConds = data.extraConds or {}
    data.extraConds[at] = { { kind = "combatEnd", text = "" } }
    -- a name learned earlier for the missing boss pointed at the wrong row
    for k in pairs(data.aliases or {}) do
        if NamesMatch(Norm(k), Norm(fix.add)) then data.aliases[k] = nil end
    end
    if TS.Editor and TS.Editor.SetTrashRows then TS.Editor.SetTrashRows(data, true) end   -- built-in lists have trash splits
    return true
end

function TS.ApplyPresetFixes()
    local sv = TS.sv
    local lists = { sv.zones }
    for _, prof in pairs(sv.profiles or {}) do if prof.zones then lists[#lists + 1] = prof.zones end end
    for _, zones in ipairs(lists) do
        for _, data in pairs(zones) do
            if data.preset and not TS.CodeSig(data.name, data.vet) then
                for _, fix in ipairs(PRESET_FIXES) do FixZone(data, fix) end
            end
        end
    end
end
----------------------------------------------------------------------
-- Startup
----------------------------------------------------------------------
local function OnLoaded(_, addonName)
    if addonName ~= TS.name then return end
    EM:UnregisterForEvent(TS.name, EVENT_ADD_ON_LOADED)

    TS.sv = ZO_SavedVars:NewAccountWide("TamrielSplitsSV", 2, nil, defaults)
    TS.sv.showSegGain, TS.sv.segColOff = nil, nil      -- the segment column was removed in 2.16.1
    if TS.sv.precision == 3 then TS.sv.precision = 2 end -- milliseconds were removed in 2.16.2
    if TS.sv.hgBars == "injured" then TS.sv.hgBars = "always" end -- "Injured" was replaced in 2.27.2
    if not TS.sv.confirmPBOff then TS.sv.confirmPB = false TS.sv.confirmPBOff = true end  -- off by default since 2.29.1

    TS.sv.profiles[TS.ActiveProfile()] = TS.sv.profiles[TS.ActiveProfile()] or {}
    TS.sv.profiles[TS.ActiveProfile()].zones = nil

    TS.ApplyPresetFixes()
    TS.ApplyCodeDefaults()
    do  -- "Trial complete" splits are gone (2.29.0): fold them into the last split
        local lists = { TS.sv.zones }
        for _, prof in pairs(TS.sv.profiles or {}) do if prof.zones then lists[#lists + 1] = prof.zones end end
        for _, zones in ipairs(lists) do
            for _, data in pairs(zones) do TS.RemoveTrialRow(data) end
        end
    end
    do
        local lists = { TS.sv.zones }
        for _, prof in pairs(TS.sv.profiles or {}) do if prof.zones then lists[#lists + 1] = prof.zones end end
        for _, zones in ipairs(lists) do
            for _, data in pairs(zones) do TS.RepairPBSplits(data) end
        end
    end

    TS.UI_Create()
    TS.UI_ApplyColors()
    if TS.GroupSync_Init then TS.GroupSync_Init() end
    if TS.HideGroup then TS.HideGroup.Init() end
    TS.SettingsWindow_Create()
    TS.Settings_Create()

    EM:RegisterForEvent(TS.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(TS.name, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EM:RegisterForEvent(TS.name, EVENT_BOSSES_CHANGED, OnBossesChanged)
    EM:RegisterForEvent(TS.name .. "_BossHP", EVENT_POWER_UPDATE, OnBossHealth)
    EM:AddFilterForEvent(TS.name .. "_BossHP", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "boss",
        REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    EM:RegisterForEvent(TS.name, EVENT_RAID_TRIAL_STARTED, OnTrialStarted)
    EM:RegisterForEvent(TS.name, EVENT_RAID_TRIAL_COMPLETE, OnTrialComplete)

    EM:RegisterForEvent(TS.name, EVENT_ZONE_CHANGED, CheckArea)
    EM:RegisterForUpdate(TS.name .. "_Area", 100, CheckArea)
    EM:RegisterForEvent(TS.name, EVENT_QUEST_CONDITION_COUNTER_CHANGED, OnQuestCounter)
    EM:RegisterForEvent(TS.name, EVENT_QUEST_ADVANCED, OnQuestAdvanced)
    EM:RegisterForEvent(TS.name, EVENT_QUEST_COMPLETE, OnQuestComplete)
    for _, ch in ipairs({ CHAT_CHANNEL_MONSTER_SAY, CHAT_CHANNEL_MONSTER_YELL, CHAT_CHANNEL_MONSTER_WHISPER, CHAT_CHANNEL_MONSTER_EMOTE }) do
        if ch then MONSTER_CHANNELS[ch] = true end
    end
    EM:RegisterForEvent(TS.name, EVENT_CHAT_MESSAGE_CHANNEL, OnChat)

    EM:RegisterForEvent(TS.name .. "_BossDead", EVENT_UNIT_DEATH_STATE_CHANGED, OnBossDeathState)
    EM:AddFilterForEvent(TS.name .. "_BossDead", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EM:RegisterForEvent(TS.name .. "_Died", EVENT_COMBAT_EVENT, OnBossDied)
    EM:AddFilterForEvent(TS.name .. "_Died", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED)
    EM:RegisterForEvent(TS.name .. "_DiedXP", EVENT_COMBAT_EVENT, OnBossDied)
    EM:AddFilterForEvent(TS.name .. "_DiedXP", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)

    LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, OnLinkClicked)
    -- a PB left unanswered last session is saved now (with an Undo link in chat)
    TS.pendingPB = TS.sv.pendingPB
    AutoSavePending()
    EM:RegisterForEvent(TS.name .. "_PBSaved", EVENT_PLAYER_ACTIVATED, function() TS.PostAutoSavedPB() end)
    EM:RegisterForEvent(TS.name .. "_PBBeforeLoad", EVENT_PLAYER_DEACTIVATED, AutoSavePending)
    TS.SpotViz.RegisterEvents()

    -- keep the instance clock's "last seen" fresh (for /reloadui) and redraw it
    EM:RegisterForUpdate(TS.name .. "_Instance", 500, function()
        if TS.instance and TS.sv.instance then TS.sv.instance.lastSeen = GetTimeStamp() end
        if TS.sv.loadIn then TS.sv.loadIn.lastSeen = GetTimeStamp() end
        if TS.UI_InstanceTick then TS.UI_InstanceTick() end
        TS.SyncTrialClock()
    end)

    SLASH_COMMANDS["/splits"] = OnSlash
    SLASH_COMMANDS["/splitsettings"] = function() TS.OpenSettings() end
end

EM:RegisterForEvent(TS.name, EVENT_ADD_ON_LOADED, OnLoaded)
