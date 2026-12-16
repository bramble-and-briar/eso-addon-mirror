--[[
PerfWatch - Core.lua
Instrumentation + data collection.

How it works (all of it is approximate, see the notes in README):
  * Loads first (folder name starts with "!") and wraps EVENT_MANAGER:RegisterForEvent /
    RegisterForUpdate, so every handler registered by add-ons that load AFTER it is timed
    and its Lua memory allocation is measured. Each registration is attributed to the add-on
    folder it came from (via debug.traceback, falling back to matching the namespace).
  * Measures add-on load cost from the gap between consecutive EVENT_ADD_ON_LOADED events
    (file execution) plus the time spent in each add-on's own EVENT_ADD_ON_LOADED handlers.
  * Times load screens from EVENT_PLAYER_DEACTIVATED to EVENT_PLAYER_ACTIVATED and keeps
    counting handler work for 2 more seconds, because add-ons do a lot of work right after.
]]

PerfWatch = PerfWatch or {}
local PW = PerfWatch

PW.name        = "!PerfWatch"     -- folder name; this is what EVENT_ADD_ON_LOADED reports
PW.displayName = "PerfWatch"
PW.version     = "1.0.0"
PW.svName      = "PerfWatch_SavedVars"
PW.POST_LOAD_WINDOW_MS = 2000     -- keep attributing work to the "load screen" this long after activation
PW.TICK_MS             = 5000
PW.MAX_HISTORY         = 40

local GetMs   = GetGameTimeMilliseconds
local collect = collectgarbage
local EM      = EVENT_MANAGER
local UNKNOWN = "(unknown)"
PW.UNKNOWN = UNKNOWN

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------
PW.stats      = {}      -- [owner] = stat table (see PW:Stat)
PW.loaded     = {}      -- [addonName] = true once EVENT_ADD_ON_LOADED fired for it
PW.enabledSet = {}      -- [addonName] = info (enabled add-ons only)
PW.addons     = {}      -- ordered list of enabled add-on info tables
PW.counts     = { installed = 0, enabled = 0, disabled = 0, libs = 0, notLoaded = 0 }
PW.profiling  = true
PW.loading    = true    -- true from UI load until POST_LOAD_WINDOW_MS after first activation
PW.boot       = true    -- true until the first EVENT_PLAYER_ACTIVATED
PW.win        = {}      -- per-addon work during the current load window: [owner] = {ms, calls, kb}
PW.winId      = 0
PW.loadCount  = 0       -- number of completed load windows this session (login counts as one)
PW.activeMs   = 0
PW.keyE       = {}      -- active event registrations [ns .. "\0" .. code] = owner
PW.keyU       = {}      -- active update registrations [ns] = owner
PW.samples    = { fpsSum = 0, fpsN = 0, fpsMin = nil, pingSum = 0, pingN = 0, pingMax = 0 }
PW.memHist    = {}      -- ring of { ms, kb } samples
PW.sessionStartMs = GetMs()

-- Self-tracking: PerfWatch's own overhead (its raw handlers bypass the hooks)
PW._selfMs    = 0
PW._selfCalls = 0
PW.wrapN      = 0       -- how many handler wrappers PerfWatch created

function PW:Say(msg)
    msg = "|c7FD4FF" .. PW.displayName .. "|r: " .. tostring(msg)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage(msg)
    else
        d(msg)
    end
end

function PW:Stat(owner)
    local s = self.stats[owner]
    if not s then
        s = {
            runCalls = 0, runMs = 0, runKB = 0,       -- handler work while playing
            lCalls = 0, lMs = 0, lKB = 0,             -- handler work during load windows
            initCalls = 0, initMs = 0, initKB = 0,    -- own EVENT_ADD_ON_LOADED handlers
            fileMs = 0, fileKB = 0,                   -- file execution gap before EVENT_ADD_ON_LOADED
            nEv = 0, nUpd = 0,                        -- currently active registrations
            ev = {},                                  -- [eventCode or namespace] = calls while playing
        }
        self.stats[owner] = s
    end
    return s
end

local function stripColor(s)
    if not s then return "" end
    s = s:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return s
end
PW.StripColor = stripColor

-- ---------------------------------------------------------------------------
-- Installed / enabled add-on discovery
-- ---------------------------------------------------------------------------
function PW:RefreshAddons()
    local mgr = GetAddOnManager()
    local n = mgr:GetNumAddOns()
    local list, set = {}, {}
    local c = { installed = n, enabled = 0, disabled = 0, libs = 0, notLoaded = 0 }
    for i = 1, n do
        local name, title, author, desc, enabled, state, _, isLibrary = mgr:GetAddOnInfo(i)
        if enabled then
            local info = {
                name = name, title = stripColor(title), author = stripColor(author), description = stripColor(desc),
                isLibrary = isLibrary and true or false,
                badState = (ADDON_STATE_ENABLED ~= nil and state ~= ADDON_STATE_ENABLED) or false,
                index = i,
            }
            list[#list + 1] = info
            set[name] = info
            c.enabled = c.enabled + 1
            if info.isLibrary then c.libs = c.libs + 1 end
            if info.badState then c.notLoaded = c.notLoaded + 1 end
        else
            c.disabled = c.disabled + 1
        end
    end
    self.addons, self.enabledSet, self.counts = list, set, c
end

-- ---------------------------------------------------------------------------
-- Attribution: which add-on does a registration belong to?
-- ---------------------------------------------------------------------------
local nsCache = {}
local function normalize(s) return (tostring(s):lower():gsub("[^%w]", "")) end

function PW:ResolveOwner(namespace, callback)
    -- 1) Look at the call stack for ".../AddOns/<Folder>/..." paths.
    --    Prefer non-library add-ons over libraries when multiple folders appear.
    if debug and debug.traceback then
        local ok, tb = pcall(debug.traceback)
        if ok and type(tb) == "string" then
            local best, bestIsLib
            for folder in tb:gmatch("[Aa]dd[Oo]ns[/\\]([^/\\:]+)[/\\]") do
                if folder ~= self.name and self.enabledSet[folder] then
                    local isLib = self.enabledSet[folder].isLibrary
                    if not best or (bestIsLib and not isLib) then
                        best = folder
                        bestIsLib = isLib
                    end
                    if not isLib then break end   -- non-library found, stop searching
                end
            end
            if best then return best end
        end
    end

    -- 2) Try debug.getinfo on the callback to find its source file.
    if callback and debug and debug.getinfo then
        local ok2, info = pcall(debug.getinfo, callback, "S")
        if ok2 and info and type(info.source) == "string" then
            local folder = info.source:match("[Aa]dd[Oo]ns[/\\]([^/\\:]+)[/\\]")
            if folder and folder ~= self.name and self.enabledSet[folder] then
                return folder
            end
        end
    end

    -- 3) Fall back to matching the namespace string against enabled add-on names.
    local cached = nsCache[namespace]
    if cached then return cached end
    local nsn = normalize(namespace)
    local best, bestLen = nil, 0
    for name in pairs(self.enabledSet) do
        local nn = normalize(name)
        if #nn >= 3 and #nn > bestLen then
            -- Bidirectional substring match: addon name in namespace OR namespace in addon name
            if nsn:find(nn, 1, true) or (#nsn >= 4 and nn:find(nsn, 1, true)) then
                best, bestLen = name, #nn
            end
        end
    end
    best = best or UNKNOWN
    nsCache[namespace] = best
    return best
end

-- ---------------------------------------------------------------------------
-- Wrapping event handlers
-- ---------------------------------------------------------------------------
local function MakeWrapper(st, owner, cb, key)
    PW.wrapN = PW.wrapN + 1
    return function(...)
        if not PW.profiling then return cb(...) end
        local t0 = GetMs()
        local m0 = collect("count")
        cb(...)
        local t1 = GetMs()
        local m1 = collect("count")
        local dt = t1 - t0
        local dk = m1 - m0
        if dk < 0 then dk = 0 end            -- a GC step ran inside the callback; ignore the negative
        PW.lastEndMs, PW.lastEndKB = t1, m1

        if key == EVENT_ADD_ON_LOADED then
            st.initCalls = st.initCalls + 1
            st.initMs = st.initMs + dt
            st.initKB = st.initKB + dk
        elseif PW.loading then
            st.lCalls = st.lCalls + 1
            st.lMs = st.lMs + dt
            st.lKB = st.lKB + dk
            local w = PW.win[owner]
            if not w then w = { 0, 0, 0 }; PW.win[owner] = w end
            w[1] = w[1] + dt; w[2] = w[2] + 1; w[3] = w[3] + dk
        else
            st.runCalls = st.runCalls + 1
            st.runMs = st.runMs + dt
            st.runKB = st.runKB + dk
            local ev = st.ev
            ev[key] = (ev[key] or 0) + 1
        end
    end
end

local origRFE = EM.RegisterForEvent
local origRFU = EM.RegisterForUpdate
local origUFE = EM.UnregisterForEvent
local origUFU = EM.UnregisterForUpdate

local function hookRegisterForEvent(_, namespace, code, callback, ...)
    if type(callback) ~= "function" then
        return origRFE(EM, namespace, code, callback, ...)
    end
    local owner = PW:ResolveOwner(namespace, callback)
    local st = PW:Stat(owner)
    local k = tostring(namespace) .. "\0" .. tostring(code)
    if not PW.keyE[k] then st.nEv = st.nEv + 1 end
    PW.keyE[k] = owner
    return origRFE(EM, namespace, code, MakeWrapper(st, owner, callback, code), ...)
end

local function hookRegisterForUpdate(_, namespace, interval, callback, ...)
    if type(callback) ~= "function" then
        return origRFU(EM, namespace, interval, callback, ...)
    end
    local owner = PW:ResolveOwner(namespace, callback)
    local st = PW:Stat(owner)
    if not PW.keyU[namespace] then st.nUpd = st.nUpd + 1 end
    PW.keyU[namespace] = owner
    return origRFU(EM, namespace, interval, MakeWrapper(st, owner, callback, "update:" .. tostring(namespace)), ...)
end

local function hookUnregisterForEvent(_, namespace, code, ...)
    local k = tostring(namespace) .. "\0" .. tostring(code)
    local owner = PW.keyE[k]
    if owner then
        local st = PW.stats[owner]
        if st and st.nEv > 0 then st.nEv = st.nEv - 1 end
        PW.keyE[k] = nil
    end
    return origUFE(EM, namespace, code, ...)
end

local function hookUnregisterForUpdate(_, namespace, ...)
    local owner = PW.keyU[namespace]
    if owner then
        local st = PW.stats[owner]
        if st and st.nUpd > 0 then st.nUpd = st.nUpd - 1 end
        PW.keyU[namespace] = nil
    end
    return origUFU(EM, namespace, ...)
end

-- Raw (un-wrapped) registration for PerfWatch's own handlers.
local function rawEvent(ns, code, fn) return origRFE(EM, ns, code, fn) end
local function rawUpdate(ns, ms, fn) return origRFU(EM, ns, ms, fn) end
PW.rawUpdate = rawUpdate
PW.rawUnregisterUpdate = function(ns) return origUFU(EM, ns) end

-- Self-timed wrapper: measures PerfWatch's own raw handler overhead.
local function selfTimed(fn)
    return function(...)
        local t0 = GetMs()
        fn(...)
        local dt = GetMs() - t0
        PW._selfMs = PW._selfMs + dt
        PW._selfCalls = PW._selfCalls + 1
    end
end

local function installHooks()
    local ok = pcall(function()
        EM.RegisterForEvent      = hookRegisterForEvent
        EM.RegisterForUpdate     = hookRegisterForUpdate
        EM.UnregisterForEvent    = hookUnregisterForEvent
        EM.UnregisterForUpdate   = hookUnregisterForUpdate
    end)
    if ok and EM.RegisterForEvent == hookRegisterForEvent then
        PW.hookMode = "direct"
        return
    end
    -- EVENT_MANAGER does not accept new fields: replace the global with a forwarding proxy.
    local overrides = {
        RegisterForEvent    = hookRegisterForEvent,
        RegisterForUpdate   = hookRegisterForUpdate,
        UnregisterForEvent  = hookUnregisterForEvent,
        UnregisterForUpdate = hookUnregisterForUpdate,
    }
    local proxy = setmetatable({}, {
        __index = function(_, k)
            local o = overrides[k]
            if o then return o end
            local v = EM[k]
            if type(v) == "function" then
                return function(_, ...) return v(EM, ...) end
            end
            return v
        end,
    })
    EVENT_MANAGER = proxy
    PW.hookMode = "proxy"
end

-- ---------------------------------------------------------------------------
-- Load-screen tracking
-- ---------------------------------------------------------------------------
local function currentZone()
    local ok, z = pcall(function()
        local zone = GetUnitZone("player")
        if SI_ZONE_NAME and zo_strformat then return zo_strformat(SI_ZONE_NAME, zone) end
        return zone
    end)
    if ok and z and z ~= "" then return z end
    return "?"
end

local function topFromWindow(win, n)
    local list = {}
    for owner, r in pairs(win) do
        list[#list + 1] = { name = owner, ms = r[1], calls = r[2], kb = r[3] }
    end
    table.sort(list, function(a, b)
        if a.ms ~= b.ms then return a.ms > b.ms end
        return a.kb > b.kb
    end)
    local out = {}
    for i = 1, math.min(n, #list) do out[i] = list[i] end
    return out
end

function PW:PushHistory(rec)
    local h = self.sv and self.sv.history
    if not h then
        self.pendingHistory = self.pendingHistory or {}
        table.insert(self.pendingHistory, rec)
        return
    end
    h[#h + 1] = rec
    while #h > self.MAX_HISTORY do table.remove(h, 1) end
end

function PW:ActiveSeconds()
    local ms = self.activeMs
    if self.activeStartMs then ms = ms + (GetMs() - self.activeStartMs) end
    return ms / 1000
end

local function OnDeactivated()
    local now = GetMs()
    if PW.activeStartMs then
        PW.activeMs = PW.activeMs + (now - PW.activeStartMs)
        PW.activeStartMs = nil
    end
    PW.winId = PW.winId + 1
    PW.win = {}
    PW.loading = true
    PW.loadStartMs = now
    PW.loadStartTs = GetTimeStamp()
    PW.loadStartKB = collect("count")
    PW.loadFromZone = PW.lastZone
    if PW.SaveSnapshot then pcall(PW.SaveSnapshot, PW) end
end

local function OnActivated(_, initial)
    local now = GetMs()
    local kind, durMs, approx

    if PW.boot then
        PW.boot = false
        kind = "Login / UI reload"
        durMs = now - PW.bootStartMs          -- from PerfWatch's own load, i.e. add-on init -> world ready
        PW.winId = PW.winId + 1               -- keep the initial window's records separate
    else
        durMs = now - (PW.loadStartMs or now)
        local dTs = (GetDiffBetweenTimeStamps and PW.loadStartTs)
            and GetDiffBetweenTimeStamps(GetTimeStamp(), PW.loadStartTs) or 0
        dTs = (tonumber(dTs) or 0) * 1000
        -- If the game clock stalled during the black screen, fall back to wall-clock seconds.
        if dTs - durMs > 1500 then durMs = dTs; approx = true end
    end

    local zone = currentZone()
    if not kind then
        if PW.lastZone and zone == PW.lastZone then
            kind = "Same zone (jump / respawn / instance)"
        else
            kind = "Zone change"
        end
    end
    PW.lastZone = zone

    local id, win = PW.winId, PW.win
    local rec = {
        ts = GetTimeStamp(), kind = kind, zone = zone, ms = durMs, approx = approx or nil,
        addons = PW.counts.enabled, kbStart = PW.loadStartKB or PW.bootStartKB, kbEnd = collect("count"),
    }

    zo_callLater(function()
        rec.kbEnd = collect("count")
        rec.top = topFromWindow(win, 3)
        rec.postMs = (GetMs() - now)
        PW:PushHistory(rec)
        PW.loadCount = PW.loadCount + 1
        if PW.winId == id then
            PW.loading = false
            PW.activeStartMs = GetMs()
        end
        if PW.OnLoadRecorded then pcall(PW.OnLoadRecorded, PW, rec) end
    end, PW.POST_LOAD_WINDOW_MS)
end

-- ---------------------------------------------------------------------------
-- Periodic sampling (every TICK_MS)
-- ---------------------------------------------------------------------------
local tickN = 0
local function OnTick()
    tickN = tickN + 1
    if not PW.loading then
        local s = PW.samples
        local fps = GetFramerate and GetFramerate() or 0
        if fps and fps > 0 then
            s.fpsSum = s.fpsSum + fps; s.fpsN = s.fpsN + 1
            if not s.fpsMin or fps < s.fpsMin then s.fpsMin = fps end
        end
        local ping = GetLatency and GetLatency() or 0
        if ping and ping > 0 then
            s.pingSum = s.pingSum + ping; s.pingN = s.pingN + 1
            if ping > s.pingMax then s.pingMax = ping end
        end
        local h = PW.memHist
        h[#h + 1] = { GetMs(), collect("count") }
        if #h > 120 then table.remove(h, 1) end
    end
    if tickN % 12 == 0 and PW.SaveSnapshot then pcall(PW.SaveSnapshot, PW) end   -- ~ every minute
end

-- ---------------------------------------------------------------------------
-- Add-on loaded: per-add-on load cost + our own initialisation
-- ---------------------------------------------------------------------------
local function OnAddOnLoaded(_, addonName)
    local now, mem = GetMs(), collect("count")

    if addonName == PW.name then
        PW.sv = ZO_SavedVars:NewAccountWide(PW.svName, 1, nil, { history = {}, profiling = true, simpleMode = true })
        PW.profiling = PW.sv.profiling ~= false
        PW.simpleMode = PW.sv.simpleMode ~= false
        if PW.pendingHistory then
            for _, rec in ipairs(PW.pendingHistory) do PW:PushHistory(rec) end
            PW.pendingHistory = nil
        end
        if PW.InitUI then PW:InitUI() end
        if PW.InitCommands then PW:InitCommands() end
    elseif PW.enabledSet[addonName] then
        -- File-execution cost: time/memory since the end of the previous event's work.
        local baseMs, baseKB
        if (PW.lastEndMs or 0) >= PW.lastMarkMs then
            baseMs, baseKB = PW.lastEndMs, PW.lastEndKB
        else
            baseMs, baseKB = PW.lastMarkMs, PW.lastMarkKB
        end
        local st = PW:Stat(addonName)
        st.fileMs = math.max(0, now - baseMs)
        st.fileKB = math.max(0, mem - baseKB)
        PW.loaded[addonName] = true
    end
    PW.lastMarkMs, PW.lastMarkKB = now, mem
end

-- ---------------------------------------------------------------------------
-- Reset (session stats only; load history is kept)
-- ---------------------------------------------------------------------------
function PW:ClearHistory()
    if self.sv then self.sv.history = {} end
    self.pendingHistory = nil
end

function PW:Reset()
    for _, st in pairs(self.stats) do
        st.runCalls, st.runMs, st.runKB = 0, 0, 0
        st.lCalls, st.lMs, st.lKB = 0, 0, 0
        st.ev = {}
    end
    self.activeMs = 0
    self.activeStartMs = self.loading and nil or GetMs()
    self.samples = { fpsSum = 0, fpsN = 0, fpsMin = nil, pingSum = 0, pingN = 0, pingMax = 0 }
    self.memHist = {}
    self.sessionStartMs = GetMs()
    self._selfMs = 0
    self._selfCalls = 0
    self.wrapN = 0
end

-- ---------------------------------------------------------------------------
-- Boot
-- ---------------------------------------------------------------------------
PW.bootStartMs, PW.bootStartKB = GetMs(), collect("count")
PW.lastMarkMs, PW.lastMarkKB = PW.bootStartMs, PW.bootStartKB
PW.lastEndMs, PW.lastEndKB = PW.bootStartMs, PW.bootStartKB

PW:RefreshAddons()
installHooks()

rawEvent("PerfWatch_Loaded", EVENT_ADD_ON_LOADED, selfTimed(OnAddOnLoaded))
rawEvent("PerfWatch_Deactivated", EVENT_PLAYER_DEACTIVATED, selfTimed(OnDeactivated))
rawEvent("PerfWatch_Activated", EVENT_PLAYER_ACTIVATED, selfTimed(OnActivated))
rawUpdate("PerfWatch_Tick", PW.TICK_MS, selfTimed(OnTick))
