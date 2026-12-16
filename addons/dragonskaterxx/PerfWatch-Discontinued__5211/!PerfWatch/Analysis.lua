--[[
PerfWatch - Analysis.lua
Turns the raw counters from Core.lua into a ranked list of offenders, and provides chat reports.
Tweak the thresholds below if you want PerfWatch to be stricter or more relaxed.
]]

local PW = PerfWatch
local GetMs = GetGameTimeMilliseconds
local collect = collectgarbage

-- Absolute "this is more than it should be" thresholds (used for the flags column).
PW.T = {
    cpuMsPerSec     = 2.0,      -- add-on handler time per second of play
    cpuShare        = 0.40,     -- fraction of ALL add-on handler time (and at least 0.3 ms/s)
    churnKBPerSec   = 150,      -- Lua memory allocated by handlers per second (garbage pressure)
    callsPerSec     = 300,      -- handler invocations per second
    initMs          = 400,      -- file execution + EVENT_ADD_ON_LOADED handlers
    loadKB          = 3000,     -- Lua memory growth while loading
    loadScreenMs    = 60,       -- handler time per load screen (incl. 2 s afterwards)
    savedKB         = 1024,     -- estimated saved-variable data held in memory
    handlers        = 40,       -- active event handlers + update loops
    minActiveSec    = 15,       -- need this much play time before CPU/garbage rates are shown
}

-- Metric weights for the 0-100 score (each metric = this add-on's share of the total).
local WEIGHTS = { cpu = 0.30, churn = 0.20, init = 0.15, loadKB = 0.10, ls = 0.10, saved = 0.10, regs = 0.05 }

local function f1(n) return string.format("%.1f", n or 0) end
local function f0(n) return string.format("%.0f", n or 0) end
local function normalize(s) return (tostring(s):lower():gsub("[^%w]", "")) end

-- ---------------------------------------------------------------------------
-- Saved-variable size estimate
-- ---------------------------------------------------------------------------
PW.svKB = {}

local function estimateBytes(root, seen, budget)
    local bytes, n = 0, 0
    local stack = { root }
    seen[root] = true
    while #stack > 0 do
        local t = table.remove(stack)
        bytes = bytes + 40
        for k, v in pairs(t) do
            n = n + 1
            if n > budget then return bytes, true end
            bytes = bytes + 16
            if type(k) == "string" then bytes = bytes + #k + 24 end
            local tv = type(v)
            if tv == "string" then
                bytes = bytes + #v + 24
            elseif tv == "table" and not seen[v] then
                seen[v] = true
                stack[#stack + 1] = v
            end
        end
    end
    return bytes, false
end

local SV_HINTS = { "sav", "sv", "var", "setting", "option", "config", "db", "profile" }
local function looksLikeSaved(kn)
    for _, h in ipairs(SV_HINTS) do
        if kn:find(h, 1, true) then return true end
    end
    return false
end

-- Finds global tables whose name contains an enabled add-on's name plus a "saved variables" hint
-- (e.g. MyAddon_SavedVars, MyAddonSV, MyAddon_Settings) and sums their approximate in-memory size.
function PW:ScanSavedData()
    local names = {}
    for name in pairs(self.enabledSet) do
        local nn = normalize(name)
        if #nn >= 4 then names[#names + 1] = { name = name, nn = nn } end
    end
    local result, truncated = {}, false
    local seen = {}
    for key, val in (zo_insecurePairs or pairs)(_G) do
        if type(key) == "string" and type(val) == "table" and key ~= "PerfWatch"
            and key:sub(1, 3) ~= "ZO_" and key:sub(1, 3) ~= "ZOS" and key ~= "_G" then
            local kn = normalize(key)
            if looksLikeSaved(kn) then
                local best, bestLen
                for _, a in ipairs(names) do
                    if kn:find(a.nn, 1, true) and (not bestLen or #a.nn > bestLen) then
                        best, bestLen = a.name, #a.nn
                    end
                end
                if best and not seen[val] then
                    local bytes, cut = estimateBytes(val, seen, 150000)
                    if cut then truncated = true end
                    result[best] = (result[best] or 0) + bytes / 1024
                end
            end
        end
    end
    self.svKB = result
    self.svScanned = GetTimeStamp()
    self.svTruncated = truncated
    return result
end

-- ---------------------------------------------------------------------------
-- Event names for tooltips
-- ---------------------------------------------------------------------------
local eventNames
function PW:EventName(code)
    if type(code) ~= "number" then return tostring(code) end
    if not eventNames then
        eventNames = {}
        for k, v in (zo_insecurePairs or pairs)(_G) do
            if type(k) == "string" and type(v) == "number" and k:sub(1, 6) == "EVENT_" then
                eventNames[v] = k
            end
        end
    end
    return eventNames[code] or ("event " .. tostring(code))
end

-- ---------------------------------------------------------------------------
-- Header tooltip text (shown when hovering column headers)
-- ---------------------------------------------------------------------------
PW.HEADER_TIPS = {
    -- Tab 1: Top Offenders (Advanced)
    [1] = {
        "Add-on name. Libraries are marked (lib).",
        "Overall performance score (0-100). Higher = bigger share of system resources. Based on CPU time, memory churn, load time, saved data size, and handler count.",
        "CPU time this add-on's handlers use per second of play.\nAbove 2.0 ms/s is flagged as heavy.",
        "How much temporary memory (garbage) the add-on creates per second.\nHigh garbage = more frequent garbage collection pauses.\nAbove 150 KB/s is flagged.",
        "Time spent loading this add-on at startup.\nIncludes file execution and EVENT_ADD_ON_LOADED handlers.\nAbove 400 ms is flagged.",
        "Memory used by this add-on during loading.\nAbove 3000 KB (3 MB) is flagged.",
        "Estimated size of this add-on's saved variables in memory.\nAbove 1024 KB (1 MB) is flagged.",
        "Reasons this add-on got flagged.\nShows which thresholds it exceeded.",
    },
    -- Tab 1: Top Offenders (Simple)
    [101] = {
        "Add-on name.",
        "Overall score from 0 to 100. Lower is better.\nIt shows this add-on's share of the total performance cost:\nCPU, memory churn, load time, saved data and handlers.\n0-5 great, 6-15 good, 16-30 fair, 31-50 heavy, over 50 very heavy.",
        "How much processing power the add-on uses.\nLow is best.",
        "How much temporary memory the add-on creates.\nLow is best.",
        "How long the add-on takes to start up.\nShorter is better.",
        "Memory the add-on uses when loading.\nLess is better.",
        "Size of the add-on's saved settings in memory.\nSmaller is better.",
        "Plain-language summary of any issues found.",
    },
    -- Tab 2: Load Screens
    [2] = {
        "The zone/area you loaded into.",
        "How many seconds the loading screen lasted.",
        "Date and time of the load screen.",
        "Whether this was a login, zone change, or same-zone jump.",
        "Total Lua memory in megabytes after loading.",
        "Number of enabled add-ons at the time.",
        "Extra milliseconds of add-on work after the load screen ended.\nAdd-ons do housekeeping right after loading.",
        "Which add-ons did the most work during this load screen.",
    },
    -- Tab 3: During Loads
    [3] = {
        "Add-on name.",
        "Average handler work (ms) per load screen.\nAbove 60 ms is flagged.",
        "Total handler time during all load screens combined.",
        "Number of handler calls during load screens.",
        "Memory churn during load screens (KB).",
        "Startup time (file execution + init handlers).",
        "Memory used during loading (KB).",
        "",
    },
    -- Tab 4: All Enabled
    [4] = {
        "Add-on name, sorted alphabetically.",
        "Whether this is a regular add-on or a library.",
        "Number of event handlers currently registered.\nThese fire in response to game events.",
        "Number of update loops currently running.\nThese fire repeatedly on a timer.",
        "CPU time per second of play.\nShown after enough play time is collected.",
        "Handler calls per second of play.\nShown after enough play time is collected.",
        "Startup time in milliseconds.",
        "Current status (OK, or not loaded).",
    },
}

-- ---------------------------------------------------------------------------
-- Friendly health grade (for simple mode)
-- ---------------------------------------------------------------------------
local function healthGrade(score)
    if score <= 5  then return "A",  "|c55D955"    -- green
    elseif score <= 15 then return "B",  "|c8BD98B"    -- light green
    elseif score <= 30 then return "C",  "|cFFC04D"    -- yellow
    elseif score <= 50 then return "D",  "|cFF8C42"    -- orange
    else                    return "F",  "|cFF6B6B"    -- red
    end
end
PW.HealthGrade = healthGrade

local function friendlyFlags(flags)
    if #flags == 0 then return "No issues" end
    -- Translate technical flags to plain English
    local friendly, seen = {}, {}
    for _, f in ipairs(flags) do
        if f:find("of all add%-on CPU") then friendly[#friendly + 1] = "Biggest share of add-on processing"
        elseif f:find("CPU") then friendly[#friendly + 1] = "Uses a lot of processing power"
        elseif f:find("garbage") then friendly[#friendly + 1] = "Creates a lot of temporary data"
        elseif f:find("calls/s") then friendly[#friendly + 1] = "Runs very frequently"
        elseif f:find("slow init") then friendly[#friendly + 1] = "Slow to start up"
        elseif f:find("MB at load") then friendly[#friendly + 1] = "Uses lots of memory at load"
        elseif f:find("load screens") then friendly[#friendly + 1] = "Slows down load screens"
        elseif f:find("saved data") then friendly[#friendly + 1] = "Large saved settings"
        elseif f:find("handlers") then friendly[#friendly + 1] = "Many active handlers"
        elseif f:find("not loaded") then friendly[#friendly + 1] = "Not loaded (broken?)"
        else friendly[#friendly + 1] = f end
    end
    -- drop repeats, keep order
    local uniq = {}
    for _, t in ipairs(friendly) do
        if not seen[t] then seen[t] = true; uniq[#uniq + 1] = t end
    end
    return table.concat(uniq, "; ")
end
PW.FriendlyFlags = friendlyFlags

-- ---------------------------------------------------------------------------
-- Report
-- ---------------------------------------------------------------------------
function PW:BuildReport()
    local T = self.T
    local activeSec = self:ActiveSeconds()
    local haveRates = activeSec >= T.minActiveSec
    local loads = math.max(1, self.loadCount)

    -- make sure every enabled add-on has an entry, even if it registered nothing
    for _, info in ipairs(self.addons) do self:Stat(info.name) end

    -- Inject PerfWatch's own self-tracked overhead into its stat entry
    local selfSt = self:Stat(self.name)
    selfSt.runMs  = self._selfMs
    selfSt.runCalls = self._selfCalls
    selfSt.nEv = 3   -- Loaded, Deactivated, Activated (raw events)
    selfSt.nUpd = 1   -- Tick (raw update)

    local entries = {}
    local sum = { cpu = 0, churn = 0, init = 0, loadKB = 0, ls = 0, saved = 0, regs = 0 }

    for owner, st in pairs(self.stats) do
        local info = self.enabledSet[owner]
        local isSelf = (owner == self.name)
        if info or owner == self.UNKNOWN or isSelf then
            local e = {
                name = owner, title = info and info.title or owner,
                isLib = info and info.isLibrary or false,
                badState = info and info.badState or false,
                isSelf = isSelf,
                st = st,
                cpu = haveRates and (st.runMs / activeSec) or nil,           -- ms per second
                churn = haveRates and (st.runKB / activeSec) or nil,         -- KB per second
                calls = haveRates and (st.runCalls / activeSec) or nil,
                initMs = st.initMs + st.fileMs,
                loadKB = st.initKB + st.fileKB,
                lsMs = st.lMs,
                lsPer = st.lMs / loads,
                savedKB = self.svKB[owner] or 0,
                regs = st.nEv + st.nUpd,
            }
            if isSelf then
                e.title = "PerfWatch"
                e.displaySelf = true
            end
            sum.cpu = sum.cpu + (e.cpu or 0)
            sum.churn = sum.churn + (e.churn or 0)
            sum.init = sum.init + e.initMs
            sum.loadKB = sum.loadKB + e.loadKB
            sum.ls = sum.ls + e.lsMs
            sum.saved = sum.saved + e.savedKB
            sum.regs = sum.regs + e.regs
            entries[#entries + 1] = e
        end
    end

    -- Score: weighted share of each metric (only metrics that have data take part).
    local wTotal = 0
    for k, w in pairs(WEIGHTS) do
        if sum[k] > 0 then wTotal = wTotal + w end
    end
    local value = function(e, k)
        if k == "cpu" then return e.cpu or 0 elseif k == "churn" then return e.churn or 0
        elseif k == "init" then return e.initMs elseif k == "loadKB" then return e.loadKB
        elseif k == "ls" then return e.lsMs elseif k == "saved" then return e.savedKB
        else return e.regs end
    end
    for _, e in ipairs(entries) do
        local s = 0
        if wTotal > 0 then
            for k, w in pairs(WEIGHTS) do
                if sum[k] > 0 then s = s + w * (value(e, k) / sum[k]) end
            end
            s = 100 * s / wTotal
        end
        e.score = s

        local flags, severe = {}, 0
        local function flag(text, isSevere)
            flags[#flags + 1] = text
            if isSevere ~= false then severe = severe + 1 end
        end
        if e.cpu and e.cpu >= T.cpuMsPerSec then flag("CPU " .. f1(e.cpu) .. " ms/s") end
        if e.cpu and sum.cpu > 0 and e.cpu >= 0.3 and e.cpu / sum.cpu >= T.cpuShare and #entries > 2 then
            flag(f0(100 * e.cpu / sum.cpu) .. "% of all add-on CPU")
        end
        if e.churn and e.churn >= T.churnKBPerSec then flag("garbage " .. f0(e.churn) .. " KB/s") end
        if e.calls and e.calls >= T.callsPerSec then flag(f0(e.calls) .. " calls/s") end
        if e.initMs >= T.initMs then flag("slow init " .. f0(e.initMs) .. " ms") end
        if e.loadKB >= T.loadKB then flag(f1(e.loadKB / 1024) .. " MB at load") end
        if self.loadCount > 0 and e.lsPer >= T.loadScreenMs then flag("load screens +" .. f0(e.lsPer) .. " ms") end
        if e.savedKB >= T.savedKB then flag("saved data ~" .. f1(e.savedKB / 1024) .. " MB") end
        if e.regs >= T.handlers then flag(e.regs .. " handlers") end
        if e.badState then flag("not loaded (missing dependency?)", false) end
        e.flags, e.severe = flags, severe
    end

    table.sort(entries, function(a, b)
        if a.severe ~= b.severe then return a.severe > b.severe end
        if a.score ~= b.score then return a.score > b.score end
        return a.name < b.name
    end)

    return { entries = entries, sum = sum, activeSec = activeSec, haveRates = haveRates, loads = loads }
end

-- ---------------------------------------------------------------------------
-- Session / load summaries
-- ---------------------------------------------------------------------------
function PW:MemoryTrendKBPerMin()
    local h = self.memHist
    local n = #h
    if n < 6 then return nil end
    local t0, sx, sy, sxx, sxy = h[1][1], 0, 0, 0, 0
    for i = 1, n do
        local x = (h[i][1] - t0) / 60000
        local y = h[i][2]
        sx, sy, sxx, sxy = sx + x, sy + y, sxx + x * x, sxy + x * y
    end
    local denom = n * sxx - sx * sx
    if denom <= 0 then return nil end
    return (n * sxy - sx * sy) / denom
end

function PW:LoadSummary()
    local h = (self.sv and self.sv.history) or {}
    local s = { count = #h, slowest = nil, avgZone = nil, avgAll = nil, last = h[#h] }
    local zSum, zN, aSum = 0, 0, 0
    local startIdx = math.max(1, #h - 19)
    for i = startIdx, #h do
        local r = h[i]
        aSum = aSum + r.ms
        if r.kind == "Zone change" then zSum, zN = zSum + r.ms, zN + 1 end
    end
    local n = #h - startIdx + 1
    if n > 0 then s.avgAll = aSum / n end
    if zN > 0 then s.avgZone = zSum / zN end
    for _, r in ipairs(h) do
        if r.kind ~= "Login / UI reload" and (not s.slowest or r.ms > s.slowest.ms) then s.slowest = r end
    end
    return s
end

function PW:SummaryLines()
    local c = self.counts
    local kb = collect("count")
    local lines = {}
    lines[1] = string.format("Add-ons: %d installed | %d enabled (%d libraries) | %d disabled%s",
        c.installed, c.enabled, c.libs, c.disabled,
        c.notLoaded > 0 and (" | " .. c.notLoaded .. " enabled but not loaded") or "")

    local s = self.samples
    local fps = s.fpsN > 0 and (f0(s.fpsSum / s.fpsN) .. " avg / " .. f0(s.fpsMin or 0) .. " min") or "collecting..."
    local ping = s.pingN > 0 and (f0(s.pingSum / s.pingN) .. " ms avg / " .. f0(s.pingMax) .. " max") or "-"
    local trend = self:MemoryTrendKBPerMin()
    local trendText = trend and string.format(" (%s%.0f KB/min)", trend >= 0 and "+" or "", trend) or ""
    local rep = self.lastReport
    local cpuText = ""
    if rep and rep.haveRates and rep.activeSec > 0 then
        local totalMsPerSec = rep.sum.cpu
        cpuText = string.format(" | add-on handlers: %.2f ms/s (%.2f%% of a second)", totalMsPerSec, totalMsPerSec / 10)
    end
    lines[2] = string.format("Lua memory: %.1f MB%s | FPS: %s | Ping: %s%s | profiling %s",
        kb / 1024, trendText, fps, ping, cpuText, self.profiling and "ON" or "OFF")

    local ls = self:LoadSummary()
    if ls.count > 0 then
        local parts = {}
        if ls.last then parts[#parts + 1] = "last " .. f1(ls.last.ms / 1000) .. " s" end
        if ls.avgZone then parts[#parts + 1] = "avg zone change " .. f1(ls.avgZone / 1000) .. " s" end
        if ls.slowest then parts[#parts + 1] = "slowest " .. f1(ls.slowest.ms / 1000) .. " s (" .. ls.slowest.zone .. ")" end
        lines[3] = "Load screens: " .. table.concat(parts, " | ")
    else
        lines[3] = "Load screens: none recorded yet (the login/reload is logged once the world has loaded)"
    end
    return lines
end

-- Beginner-friendly summary lines
function PW:SimpleSummaryLines()
    local c = self.counts
    local kb = collect("count")
    local lines = {}
    lines[1] = string.format("You have %d add-ons enabled (%d libraries).",
        c.enabled, c.libs)

    local s = self.samples
    local fpsText = s.fpsN > 0 and string.format("%.0f FPS (lowest: %.0f)", s.fpsSum / s.fpsN, s.fpsMin or 0) or "Collecting FPS data..."
    lines[2] = string.format("Performance: %s | Memory: %.0f MB used | Tracking: %s",
        fpsText, kb / 1024, self.profiling and "ON" or "OFF")

    local ls = self:LoadSummary()
    if ls.count > 0 then
        local parts = {}
        if ls.last then parts[#parts + 1] = "Last load: " .. f1(ls.last.ms / 1000) .. "s" end
        if ls.avgZone then parts[#parts + 1] = "Average zone change: " .. f1(ls.avgZone / 1000) .. "s" end
        lines[3] = table.concat(parts, " | ")
    else
        lines[3] = "No load screens recorded yet."
    end
    return lines
end

-- ---------------------------------------------------------------------------
-- Tooltip text for one add-on
-- ---------------------------------------------------------------------------
function PW:DescribeEntry(e, rep)
    local st = e.st
    local L = {}
    if e.displaySelf then
        L[#L + 1] = "PerfWatch (this add-on)"
        L[#L + 1] = string.format("Overhead: %.2f ms/s, %d calls/s", e.cpu or 0, e.calls and math.floor(e.calls) or 0)
        L[#L + 1] = string.format("Wrapped %d handlers across all add-ons", PW.wrapN)
    else
        L[#L + 1] = e.title ~= e.name and (e.title .. "  (" .. e.name .. ")") or e.name
        if e.name == PW.UNKNOWN then
            L[#L + 1] = "These are handler callbacks PerfWatch couldn't attribute"
            L[#L + 1] = "to a specific add-on. This can happen when add-ons"
            L[#L + 1] = "register callbacks through libraries or unusual patterns."
        end
    end
    if e.isLib then L[#L + 1] = "Library" end
    if e.cpu then
        L[#L + 1] = string.format("Playing: %.2f ms/s CPU in handlers, %.0f KB/s garbage, %.0f calls/s",
            e.cpu, e.churn, e.calls)
    else
        L[#L + 1] = "Playing: not enough play time yet for rates"
    end
    L[#L + 1] = string.format("Loading: %.0f ms (file run %.0f + init handlers %.0f), %.0f KB of Lua memory",
        e.initMs, st.fileMs, st.initMs, e.loadKB)
    L[#L + 1] = string.format("Load screens: %.0f ms of handler work in %d load(s) (%.0f ms each), %d calls",
        st.lMs, rep and rep.loads or 0, e.lsPer, st.lCalls)
    if e.savedKB > 0 then
        L[#L + 1] = string.format("Saved data (estimate): %.0f KB in memory", e.savedKB)
    end
    L[#L + 1] = string.format("Active handlers: %d event, %d update loop", st.nEv, st.nUpd)

    local evs = {}
    for k, n in pairs(st.ev) do evs[#evs + 1] = { k = k, n = n } end
    table.sort(evs, function(a, b) return a.n > b.n end)
    for i = 1, math.min(4, #evs) do
        L[#L + 1] = (i == 1 and "Busiest handlers: " or "   ") .. self:EventName(evs[i].k) .. "  x" .. evs[i].n
    end
    if #e.flags > 0 then L[#L + 1] = "Flags: " .. table.concat(e.flags, ", ") end
    return table.concat(L, "\n")
end

-- ---------------------------------------------------------------------------
-- Snapshot of the session (saved so /perfwatch last works after a reload)
-- ---------------------------------------------------------------------------
function PW:SaveSnapshot()
    if not self.sv then return end
    local rep = self:BuildReport()
    if not rep.haveRates then return end
    local out = {}
    for i = 1, math.min(15, #rep.entries) do
        local e = rep.entries[i]
        out[i] = { name = e.name, score = e.score, cpu = e.cpu, churn = e.churn, initMs = e.initMs,
                   savedKB = e.savedKB, flags = e.flags }
    end
    local s = self.samples
    self.sv.lastSession = {
        ts = GetTimeStamp(), activeSec = rep.activeSec, enabled = self.counts.enabled,
        fps = s.fpsN > 0 and (s.fpsSum / s.fpsN) or nil, top = out,
    }
end

-- ---------------------------------------------------------------------------
-- Chat reports
-- ---------------------------------------------------------------------------
local function colorFor(e)
    if e.severe >= 2 then return "|cFF6B6B" elseif e.severe == 1 then return "|cFFC04D" end
    return "|cD8D8D8"
end

function PW:PrintTop(n)
    n = n or 8
    local rep = self:BuildReport()
    self.lastReport = rep
    for _, l in ipairs(self:SummaryLines()) do self:Say(l) end
    if not rep.haveRates then
        self:Say("Only " .. f0(rep.activeSec) .. " s of play time so far - CPU/garbage rates need " .. self.T.minActiveSec .. " s.")
    end
    self:Say("Top offenders (score = weighted share of CPU, garbage, load time/memory, load-screen work, saved data):")
    local shown = 0
    for _, e in ipairs(rep.entries) do
        if shown >= n then break end
        shown = shown + 1
        local why = #e.flags > 0 and (" - " .. table.concat(e.flags, ", ")) or ""
        local dname = e.displaySelf and "PerfWatch (self)" or e.name
        self:Say(string.format("%s%d. %s|r  score %s | CPU %s ms/s | garbage %s KB/s | init %s ms%s",
            colorFor(e), shown, dname, f0(e.score), e.cpu and f1(e.cpu) or "?", e.churn and f0(e.churn) or "?",
            f0(e.initMs), why))
    end
end

local function stamp(ts)
    local ok, s = pcall(os.date, "%m/%d %H:%M", ts)
    return ok and s or tostring(ts)
end
PW.Stamp = stamp

function PW:PrintLoads(n)
    local h = (self.sv and self.sv.history) or {}
    if #h == 0 then self:Say("No load screens recorded yet.") return end
    self:Say("Recent load screens (newest last):")
    for i = math.max(1, #h - (n or 10) + 1), #h do
        local r = h[i]
        local top = r.top and r.top[1]
        self:Say(string.format("%s  %s%.1f s  %s  [%s]  Lua %.1f MB%s", stamp(r.ts), r.approx and "~" or "", r.ms / 1000,
            r.zone, r.kind, (r.kbEnd or 0) / 1024,
            top and (string.format("  busiest add-on: %s (%.0f ms)", top.name, top.ms)) or ""))
    end
end

function PW:PrintAddons()
    local c = self.counts
    self:Say(string.format("%d add-ons installed, %d enabled (%d are libraries), %d disabled.",
        c.installed, c.enabled, c.libs, c.disabled))
    local bad = {}
    for _, a in ipairs(self.addons) do
        if a.badState then bad[#bad + 1] = a.name end
    end
    if #bad > 0 then self:Say("Enabled but not loaded: " .. table.concat(bad, ", ")) end
end

function PW:PrintLast(n)
    local s = self.sv and self.sv.lastSession
    if not s then self:Say("No previous session saved yet.") return end
    self:Say(string.format("Previous session (%s, %s s played, %d add-ons enabled%s):", stamp(s.ts), f0(s.activeSec), s.enabled or 0,
        s.fps and (", " .. f0(s.fps) .. " FPS avg") or ""))
    for i = 1, math.min(n or 8, #s.top) do
        local e = s.top[i]
        self:Say(string.format("%d. %s  score %s | CPU %s ms/s | garbage %s KB/s | init %s ms%s", i, e.name, f0(e.score),
            f1(e.cpu), f0(e.churn), f0(e.initMs), (e.flags and #e.flags > 0) and (" - " .. table.concat(e.flags, ", ")) or ""))
    end
end

function PW:OnLoadRecorded(rec)
    if self.sv and self.sv.announce then
        local top = rec.top and rec.top[1]
        self:Say(string.format("Load screen: %s%.1f s (%s)%s", rec.approx and "~" or "", rec.ms / 1000, rec.zone,
            top and string.format(" - busiest add-on %s (%.0f ms)", top.name, top.ms) or ""))
    end
    if not self.svScanned and not self.scanScheduled then
        self.scanScheduled = true
        zo_callLater(function() pcall(PW.ScanSavedData, PW) end, 10000)
    end
    if self.RefreshUI then pcall(self.RefreshUI, self) end
end


-- ---------------------------------------------------------------------------
-- Full per-add-on report (the detail screen). Returns a list of rows:
--   { head = "Section title" }  or  { k = "label", v = "value", color = "warn"|"bad"|"good"|nil }
-- ---------------------------------------------------------------------------
local function wrapLines(text, width)
    local out = {}
    for para in ((text or "") .. "\n"):gmatch("(.-)\n") do
        local line = ""
        for word in para:gmatch("%S+") do
            if line ~= "" and #line + 1 + #word > width then
                out[#out + 1] = line
                line = word
            else
                line = (line == "") and word or (line .. " " .. word)
            end
        end
        if line ~= "" then out[#out + 1] = line end
    end
    return out
end

function PW:BuildDetail(name)
    local rep = self:BuildReport()
    local e, rank
    for i, x in ipairs(rep.entries) do
        if x.name == name then e, rank = x, i break end
    end
    if not e then return nil end
    local st, T = e.st, self.T
    local info = self.enabledSet[name]
    local rows = {}
    local function head(t) rows[#rows + 1] = { head = t } end
    local function kv(k, v, color) rows[#rows + 1] = { k = k, v = tostring(v), color = color } end
    local function lines(label, list, maxN)
        maxN = maxN or 40
        if #list == 0 then kv(label, "none") return end
        for i = 1, math.min(maxN, #list) do kv(i == 1 and label or "", list[i]) end
        if #list > maxN then kv("", string.format("... and %d more", #list - maxN)) end
    end

    local dname = e.displaySelf and "PerfWatch (self)" or (e.name == self.UNKNOWN and "Unattributed callbacks" or e.title)

    -- Identity ---------------------------------------------------------------
    head("About this add-on")
    kv("Name", dname)
    if e.name ~= dname then kv("Folder / internal name", e.name) end
    kv("Type", e.isLib and "Library (shared code used by other add-ons)" or "Add-on")
    if info then
        if info.author and info.author ~= "" then kv("Author", info.author) end
        local mgr = GetAddOnManager()
        local okV, ver = pcall(function() return mgr:GetAddOnVersion(info.index) end)
        if okV and ver and ver ~= 0 then kv("Version number", ver) end
        kv("Load state", info.badState and "ENABLED BUT NOT LOADED (missing dependency?)" or "Loaded and running",
            info.badState and "bad" or "good")
        local okN, nDep = pcall(function() return mgr:GetAddOnNumDependencies(info.index) end)
        if okN and nDep and nDep > 0 then
            local deps = {}
            for j = 1, nDep do
                local okD, dn, dActive = pcall(function() return mgr:GetAddOnDependencyInfo(info.index, j) end)
                if okD and dn then deps[#deps + 1] = dn .. (dActive == false and "  (NOT active)" or "") end
            end
            lines("Needs these add-ons", deps, 20)
        else
            kv("Needs these add-ons", "none")
        end
        if info.description and info.description ~= "" then
            lines("Description", wrapLines(info.description, 90), 8)
        end
    elseif e.name == self.UNKNOWN then
        kv("What this is", "Handlers PerfWatch could not match to any add-on")
        kv("", "(usually registered through a library or an unusual pattern)")
    end

    -- Score ------------------------------------------------------------------
    head("Overall score")
    local grade = PW.HealthGrade(e.score)
    kv("Score (0-100, lower is better)", f1(e.score) .. "   (grade " .. grade .. ")",
        e.score > 30 and "bad" or (e.score > 15 and "warn" or "good"))
    kv("Rank among enabled add-ons", string.format("#%d of %d", rank, #rep.entries))
    kv("Flags raised", #e.flags, #e.flags > 0 and "warn" or "good")
    for _, f in ipairs(e.flags) do kv("", f, "warn") end
    local fr = friendlyFlags(e.flags)
    kv("In plain words", fr)

    head("How the score is made (share of all enabled add-ons x weight)")
    local metrics = {
        { "cpu",    "CPU time while playing",       function() return e.cpu or 0 end,   "ms/s" },
        { "churn",  "Garbage created while playing", function() return e.churn or 0 end, "KB/s" },
        { "init",   "Startup time",                  function() return e.initMs end,      "ms" },
        { "loadKB", "Memory used at load",           function() return e.loadKB end,      "KB" },
        { "ls",     "Work during load screens",      function() return e.lsMs end,        "ms" },
        { "saved",  "Saved data size",               function() return e.savedKB end,     "KB" },
        { "regs",   "Active handlers",               function() return e.regs end,        "" },
    }
    local wTotal = 0
    for _, m in ipairs(metrics) do if rep.sum[m[1]] > 0 then wTotal = wTotal + WEIGHTS[m[1]] end end
    for _, m in ipairs(metrics) do
        local val, tot = m[3](), rep.sum[m[1]]
        local share = tot > 0 and (val / tot) or 0
        local pts = wTotal > 0 and (100 * WEIGHTS[m[1]] * share / wTotal) or 0
        kv(m[2], string.format("%s %s  =  %.1f%% of all add-ons  x  weight %.0f%%  =  %.1f points",
            f1(val), m[4], 100 * share, 100 * WEIGHTS[m[1]], pts))
    end

    -- Playing ----------------------------------------------------------------
    head("While playing (handler work)")
    if e.cpu then
        local share = rep.sum.cpu > 0 and (100 * e.cpu / rep.sum.cpu) or 0
        kv("CPU time per second", string.format("%.2f ms/s   (flag above %.1f)", e.cpu, T.cpuMsPerSec),
            e.cpu >= T.cpuMsPerSec and "warn" or nil)
        kv("Share of all add-on CPU", f1(share) .. "%", share >= 100 * T.cpuShare and "warn" or nil)
        kv("Garbage per second", string.format("%.0f KB/s   (flag above %d)", e.churn, T.churnKBPerSec),
            e.churn >= T.churnKBPerSec and "warn" or nil)
        kv("Handler calls per second", string.format("%.0f /s   (flag above %d)", e.calls, T.callsPerSec),
            e.calls >= T.callsPerSec and "warn" or nil)
    else
        kv("Rates", string.format("not available yet - need %d s of play time (have %.0f s)", T.minActiveSec, rep.activeSec))
    end
    kv("Total handler time this session", string.format("%.1f ms in %d calls", st.runMs, st.runCalls))
    kv("Total garbage this session", string.format("%.0f KB", st.runKB))
    if st.runCalls > 0 then
        kv("Average per call", string.format("%.3f ms and %.2f KB", st.runMs / st.runCalls, st.runKB / st.runCalls))
    end
    kv("Play time measured", string.format("%.0f s", rep.activeSec))

    -- Startup ----------------------------------------------------------------
    head("Startup (login / UI reload)")
    kv("Total startup time", string.format("%.0f ms   (flag above %d)", e.initMs, T.initMs), e.initMs >= T.initMs and "warn" or nil)
    kv("  running its files", string.format("%.0f ms, %.0f KB", st.fileMs, st.fileKB))
    kv("  its load-time handlers", string.format("%.0f ms in %d calls, %.0f KB", st.initMs, st.initCalls, st.initKB))
    kv("Memory used at load", string.format("%.0f KB (%.2f MB)   (flag above %d KB)", e.loadKB, e.loadKB / 1024, T.loadKB),
        e.loadKB >= T.loadKB and "warn" or nil)

    -- Load screens -----------------------------------------------------------
    head("During load screens")
    kv("Handler work in load windows", string.format("%.0f ms in %d calls, %.0f KB", st.lMs, st.lCalls, st.lKB))
    kv("Average per load screen", string.format("%.1f ms over %d load(s)   (flag above %d)", e.lsPer, rep.loads, T.loadScreenMs),
        e.lsPer >= T.loadScreenMs and "warn" or nil)
    local h = (self.sv and self.sv.history) or {}
    local seen, appear = 0, {}
    for i = #h, 1, -1 do
        for rank3, t in ipairs(h[i].top or {}) do
            if t.name == name then
                seen = seen + 1
                if #appear < 6 then
                    appear[#appear + 1] = string.format("%s - %s s load, #%d busiest, %.0f ms",
                        h[i].zone or "?", f1((h[i].ms or 0) / 1000), rank3, t.ms or 0)
                end
            end
        end
    end
    kv("In the top 3 busiest of", string.format("%d of the last %d recorded loads", seen, #h))
    lines("Recent appearances", appear, 6)

    -- Registrations ----------------------------------------------------------
    head("Active handlers")
    kv("Event handlers", st.nEv, st.nEv >= T.handlers and "warn" or nil)
    kv("Update loops (timers)", st.nUpd)
    local loops, evregs = {}, {}
    for ns, owner in pairs(self.keyU) do
        if owner == name then loops[#loops + 1] = tostring(ns) end
    end
    table.sort(loops)
    for k, owner in pairs(self.keyE) do
        if owner == name then
            local p = k:find("\0", 1, true)
            local ns, code = k, ""
            if p then ns, code = k:sub(1, p - 1), k:sub(p + 1) end
            evregs[#evregs + 1] = string.format("%s  ->  %s", ns, self:EventName(tonumber(code) or code))
        end
    end
    table.sort(evregs)
    lines("Update loop names", loops, 25)
    lines("Event registrations", evregs, 40)

    head("Busiest handlers while playing")
    local evs = {}
    for k, n in pairs(st.ev) do evs[#evs + 1] = { k = k, n = n } end
    table.sort(evs, function(a, b) return a.n > b.n end)
    if #evs == 0 then kv("Events", "none recorded yet") end
    for i = 1, math.min(12, #evs) do
        kv(i == 1 and "Calls by event / timer" or "", string.format("%s  x%d", self:EventName(evs[i].k), evs[i].n))
    end

    -- Saved data -------------------------------------------------------------
    head("Saved data")
    kv("Saved variables in memory (estimate)", e.savedKB > 0 and string.format("%.0f KB (%.2f MB)   (flag above %d KB)",
        e.savedKB, e.savedKB / 1024, T.savedKB) or "none found or not measured",
        e.savedKB >= T.savedKB and "warn" or nil)
    if self.svTruncated then kv("Note", "very large tables were only partly counted, so the real size may be higher") end

    return { rows = rows, title = dname, e = e, rank = rank, total = #rep.entries }
end
