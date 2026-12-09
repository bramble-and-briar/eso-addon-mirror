-- ============================================================
-- Share Waypoint 0.6.2
-- created with the help of AI, tested by human, not read and check every line jet.
--
-- Share Waypoint helps a group collect wayshrines together. Every member's addon
-- automatically shares which wayshrines are still missing. The addon then works out
-- who can lead the way and who follows, so everyone can unlock the wayshrines that
-- at least one group member already knows.
--
-- HOW IT WORKS
-- 1. One player types /wsync. The sync starts automatically for every group member
-- who has the addon - no further input needed.
-- 2. When all data has arrived, you get a single summary line: who gets how many
-- wayshrines from the others, how many are unreachable, and how many steps the
-- plan has.
-- 3. Anyone types /wgo to start the plan for the whole group.
-- - The lead player (the one who knows the wayshrine) gets a notice: go to any
-- wayshrine and press E. The addon then picks the target and you travel at
-- once - no map needed, and free of charge when you start from a wayshrine.
-- - The others travel to the lead player automatically ("travel to player").
-- - When everyone has arrived, the next step starts by itself.
-- 4. /wstop pauses the plan for everyone; /wgo continues it.
-- 5. /wreset lets you drop out of a plan or decline a sync. The others recalculate
-- without you and carry on (as long as at least two players remain).
--
-- COMMANDS
-- /wsync          Start the sync for the whole group
-- /wgo            Start or continue the plan for everyone
-- /wgo gold       Travel immediately without a wayshrine (costs gold)
-- /wstop          Pause the plan for everyone
-- /wreset         Drop out / decline the sync
-- /wplan          Show the summary again
-- /wopt           List options and zones
-- /wopt a         Lead players take turns, strictly alternating
-- /wopt w | m     The player with the fewest | most wayshrines to lead goes first
-- /wopt <number>  Only plan for one zone (from the list shown by /wopt)
-- /wopt 0         Reset all options
-- /wtest          Self test
--
-- GOOD TO KNOW
-- - Only group members who have the addon are included in the plan.
-- - Everyone needs the same addon version and the same game update.
-- - Wayshrines in Cyrodiil and three special "Refuge" wayshrines are not part of the plan.
-- - The plan runs zone by zone to keep travelling short.
-- - Chat lines never exceed 350 characters.
-- - Messages are not sent while a player is in combat (library setting), so a plan
-- can pause if a member is fighting. Use /wstop and /wgo to continue.
-- - There is no timeout per step; use /wstop to pause at any time.
-- - Texts are localizable (i18n/de.lua is the default; en.lua is a template).
--
-- REQUIRED LIBRARIES
-- - LibGroupBroadcast
-- - LibAddonMenu-2.0
-- - LibDebugLogger
-- (LibAddonMenu-2.0 and LibDebugLogger are required by LibGroupBroadcast.)
--
-- NOTE
-- This addon uses the group data channel of LibGroupBroadcast. Its protocol IDs
-- (276, 277) are registered in the ESOUI wiki. If you disable the addon's protocols
-- in the LibGroupBroadcast settings, you will not take part in syncs.
--
-- ============================================================

local ADDON = "ShareWaypoint"

-- IDs laut ESOUI-Wiki (LibGroupBroadcast_IDs): Protokolle 276-279 (278-279 reserviert)
local PROTOCOL_ID, PROTOCOL_NAME = 276, "ShareWaypointState"   -- fehlende Wegschreine
local STEP_ID,     STEP_NAME     = 277, "ShareWaypointStep"    -- Ablaufsteuerung (inkl. Sync-Start)

-- Art der Ablaufnachricht (Feld "kind", 3 Bit; 0 ist frei)
local K_START, K_STOP, K_ARRIVED, K_DONE, K_OPT, K_RESET, K_SYNC = 1, 2, 3, 4, 5, 6, 7

-- Wegschreine, die nie als Ziel in Frage kommen: die drei "Zuflucht"-Wegschreine
-- (Glenumbra, Auridon, Steinfälle). Knotennummern gelten in allen Sprachen.
local EXCLUDED_NODES = { [210] = true, [211] = true, [212] = true }

local SYNC_TIMEOUT_MS = 10000   -- so lange wartet die Synchronisation höchstens auf fehlende Antworten (z.B. Spieler ohne Addon)
local PENDING_MS      = 90000   -- Ladebildschirm-Erkennung nach Reise/Sprung gilt höchstens so lange
local POLL_MS         = 200     -- Prüfintervall für die Wegschrein-Interaktion (nur solange "bereit")
local TRAVEL_DELAY_MS = 200     -- kurze Pause zwischen E und Reise

local state = {
  reports  = {},     -- [@name] = { missing = { [knotennummer] = true }, time = ms }
  own      = nil,    -- eigene fehlende Wegschreine zum Zeitpunkt der Synchronisation (für gleiche Pläne bei allen)
  excluded = {},     -- [@name] = true: ausgestiegen (/wreset)
  names    = {},     -- Teilnehmer des aktuellen Plans
  opts     = { alt = false, order = nil, zone = nil },   -- order: "w" | "m"; zone: Gebietsnummer
  plan     = {},
  step     = 1,      -- aktueller Schritt des Plans (bei allen gleich)
  running  = false,  -- Plan läuft (false = ausgesetzt)
  done     = {},     -- [schritt][@name] = true  (Nachreisende, die angekommen sind)
  pendingArrival = nil,  -- { step, node, time }: Vorreisender wartet auf Ankunft
  pendingDone    = nil,  -- { step, time }: Nachreisender wartet auf Ankunft
  sync     = nil,    -- { id, started }
  syncCounter = 0,
  armed    = nil,    -- { step, node }: wartet auf E am Wegschrein
}

local lgb = { handler = nil, protocol = nil, stepProtocol = nil, error = nil }

local onStepData, disarm, beginStep, sendStep   -- weiter unten definiert

-- ---------- Texte ---------------------------------------------------------
-- Schlüssel -> Text in ShareWaypointStrings[sprache] (i18n/*.lua). Fehlt ein Schlüssel oder ist er
-- leer, wird der deutsche Text benutzt.
local TEXTS = ShareWaypointStrings or {}

local function L(key, ...)
  local lang = TEXTS[GetCVar("language.2") or "de"]
  local s = lang and lang[key]
  if s == nil or s == "" then s = TEXTS.de and TEXTS.de[key] end
  if s == nil then s = key end
  if select("#", ...) > 0 then
    local ok, result = pcall(string.format, s, ...)
    if ok then return result end
  end
  return s
end

-- Chatzeilen dürfen höchstens 350 Zeichen lang sein (inkl. Präfix). Längere Meldungen werden
-- an " | ", ", " oder Leerzeichen geteilt, nie mitten in einem Zeichen.
local MAX_LINE = 350
local CHAT_PREFIX = "|c8FD3FF[WGS]|r "

local function lastIndexOf(text, sep)
  local last, from = nil, 1
  while true do
    local p = text:find(sep, from, true)
    if not p then return last end
    last, from = p, p + 1
  end
end

local function say(msg)
  local limit = MAX_LINE - #CHAT_PREFIX

  while #msg > limit do
    local head = msg:sub(1, limit)
    local cut

    for _, sep in ipairs({ " | ", ", ", " " }) do
      local p = lastIndexOf(head, sep)
      if p and p > limit / 2 then cut = (sep == ", ") and p or (p - 1) break end
    end

    if not cut then
      cut = limit
      -- nicht mitten in ein UTF-8-Zeichen schneiden
      while cut > 1 do
        local b = msg:byte(cut + 1)
        if b and b >= 128 and b < 192 then cut = cut - 1 else break end
      end
    end

    local part = msg:sub(1, cut)
    msg = msg:sub(cut + 1)
    msg = (msg:gsub("^ | ", "")) 
    msg = (msg:gsub("^%s+", ""))

    local _, opened = part:gsub("|c%x%x%x%x%x%x", "")
    local _, closed = part:gsub("|r", "")
    if opened > closed then part = part .. "|r" end

    CHAT_SYSTEM:AddMessage(CHAT_PREFIX .. part)
  end

  CHAT_SYSTEM:AddMessage(CHAT_PREFIX .. msg)
end

-- Namensliste kürzen: "a, b, c +2"
local function nameList(list, max)
  if #list <= max then return table.concat(list, ", ") end
  return table.concat(list, ", ", 1, max) .. " +" .. (#list - max)
end

local function nodeName(id)
  local _, name = GetFastTravelNodeInfo(id)
  return zo_strformat("<<1>>", name or ("#" .. id))
end

local ALPHA = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local function toB36Fixed(n, width)
  local s = ""
  for _ = 1, width do
    local r = n % 36
    s = ALPHA:sub(r + 1, r + 1) .. s
    n = math.floor(n / 36)
  end
  return s
end

-- ---------- Karten-/Wegschrein-Daten --------------------------------------
-- Die Knoten sind global durchnummeriert. Einmal werden alle Karten durchlaufen:
--  * Cyrodiil-Wegschreine (Karte mit Inhaltstyp AVA) werden ausgeschlossen.
--  * Jeder Knoten bekommt sein Gebiet: die kleinste Karte, auf der er liegt
--    (Tamriel/Aurbis zeigen fast alle Knoten und zählen nicht).
local mapData = nil   -- { ava, supported, zoneOf, zoneName }

local function computeMapData()
  local total = GetNumFastTravelNodes()
  local result = { ava = {}, supported = (MAP_CONTENT_AVA ~= nil), zoneOf = {}, zoneName = {} }
  local shownBy, avaMaps = {}, {}
  local originalMap = GetCurrentMapIndex()

  for mapIndex = 1, GetNumMaps() do
    if SetMapToMapListIndex(mapIndex) ~= SET_MAP_RESULT_FAILED then
      local name, _, contentType = GetMapInfo(mapIndex)
      local shown = {}
      for i = 1, total do
        local _, _, _, _, _, _, _, isShown = GetFastTravelNodeInfo(i)
        if isShown then shown[#shown + 1] = i end
      end
      shownBy[mapIndex] = shown
      result.zoneName[mapIndex] = zo_strformat("<<1>>", name or "")
      if MAP_CONTENT_AVA ~= nil and contentType == MAP_CONTENT_AVA then avaMaps[mapIndex] = true end
    end
  end

  if originalMap then SetMapToMapListIndex(originalMap) else SetMapToPlayerLocation() end

  local globalMaps = {}
  for m, shown in pairs(shownBy) do
    if #shown > total * 0.5 then globalMaps[m] = true end
  end

  for m in pairs(avaMaps) do
    if not globalMaps[m] then
      for _, i in ipairs(shownBy[m]) do result.ava[i] = true end
    end
  end

  for m, shown in pairs(shownBy) do
    if not globalMaps[m] and not avaMaps[m] then
      for _, i in ipairs(shown) do
        local cur = result.zoneOf[i]
        if cur == nil or #shown < #shownBy[cur] or (#shown == #shownBy[cur] and m < cur) then
          result.zoneOf[i] = m
        end
      end
    end
  end

  return result
end

-- Liste W: alle Wegschreine (Typ Wegschrein, nicht gesperrt, nicht Cyrodiil) aufsteigend;
-- Position in W = Bitposition im Datenpaket.
local function getWayshrines()
  if not mapData then mapData = computeMapData() end

  local W, missing, excluded = {}, {}, 0

  for i = 1, GetNumFastTravelNodes() do
    local known, _, _, _, _, _, poiType, _, isLocked = GetFastTravelNodeInfo(i)
    local isWayshrine = (POI_TYPE_WAYSHRINE == nil) or (poiType == POI_TYPE_WAYSHRINE)

    if isWayshrine and not isLocked and not EXCLUDED_NODES[i] then
      if mapData.ava[i] then
        excluded = excluded + 1
      else
        W[#W + 1] = i
        if not known then missing[i] = true end
      end
    end
  end

  return W, missing, excluded
end

-- Gebiete: fortlaufend nummeriert nach Kartenindex, "ohne Gebiet" zuletzt.
-- Liefert zones[nummer] = { map, name, nodes } und numberOf[knoten] = nummer.
local function buildZones(W)
  local byMap, order = {}, {}
  for _, node in ipairs(W) do
    local m = mapData.zoneOf[node] or 0
    if not byMap[m] then byMap[m] = {} order[#order + 1] = m end
    byMap[m][#byMap[m] + 1] = node
  end

  table.sort(order, function(a, b)
    if a == 0 then return false elseif b == 0 then return true end
    return a < b
  end)

  local zones, numberOf = {}, {}
  for n, m in ipairs(order) do
    zones[n] = { map = m, nodes = byMap[m],
                 name = (m == 0) and L("ZONE_NONE") or (mapData.zoneName[m] or ("#" .. m)) }
    for _, node in ipairs(byMap[m]) do numberOf[node] = n end
  end
  return zones, numberOf
end

-- Sprach- und patchunabhängiger Fingerabdruck der Wegschrein-Liste (21 Bit).
local function computeDbId(W)
  local h = #W
  for _, i in ipairs(W) do
    h = (h * 131 + i) % 1679616   -- 36^4
  end
  return h
end

-- ---------- Kodierung (Bitmaske, 8 Bit je Zahl, Bit gesetzt = FEHLT) -------
local function encodeMask(W, missing)
  local n = #W
  local mask = {}
  for b = 0, math.ceil(n / 8) - 1 do
    local v = 0
    for j = 1, 8 do
      local p = b * 8 + j
      v = v * 2 + ((p <= n and missing[W[p]]) and 1 or 0)
    end
    mask[#mask + 1] = v
  end
  return mask
end

-- liefert Menge der fehlenden Knoten oder nil, Fehlertext
local function decodeMask(W, ownDbId, dbid, mask)
  if dbid ~= ownDbId then return nil, L("ERR_DB") end
  if type(mask) ~= "table" then return nil, L("ERR_NODATA") end

  local n = #W
  if #mask ~= math.ceil(n / 8) then return nil, L("ERR_LENGTH") end

  local missing = {}
  for b = 0, #mask - 1 do
    local v = mask[b + 1]
    if type(v) ~= "number" or v < 0 or v > 255 or v ~= math.floor(v) then return nil, L("ERR_VALUE") end
    for j = 1, 8 do
      if math.floor(v / 2 ^ (8 - j)) % 2 == 1 then
        local p = b * 8 + j
        if p > n then return nil, L("ERR_PADBITS") end
        missing[W[p]] = true
      end
    end
  end

  return missing
end

local function sameSet(a, b)
  for k in pairs(a) do if not b[k] then return false end end
  for k in pairs(b) do if not a[k] then return false end end
  return true
end

local function countSet(s)
  local c = 0
  for _ in pairs(s) do c = c + 1 end
  return c
end

-- ---------- Gruppe --------------------------------------------------------
local function groupNameSet()
  local set = {}
  for i = 1, GetGroupSize() do
    set[GetUnitDisplayName(GetGroupUnitTagByIndex(i))] = true
  end
  return set
end

-- ---------- Auswertung ----------------------------------------------------
-- testReports: optional {name = missingSet} für /wtest plan (dann ohne Gruppenprüfung)
local function buildPlan(testReports)
  local me = GetDisplayName()
  local W, liveOwn = getWayshrines()
  local _, zoneOf = buildZones(W)
  local opts = state.opts
  local source = testReports or state.reports
  local inGroup = (not testReports) and groupNameSet() or nil

  local sets, names = {}, {}
  for name, r in pairs(source) do
    local missing = testReports and r or r.missing
    if missing and (testReports or inGroup[name]) and name ~= me and not state.excluded[name] then
      sets[name] = missing
      names[#names + 1] = name
    end
  end

  sets[me] = (not testReports and state.own) or liveOwn
  names[#names + 1] = me
  table.sort(names)

  -- alle Wegschreine, die irgendwem fehlen (ggf. nur ein Gebiet), nach Gebiet und Nummer sortiert
  local union = {}
  for _, name in ipairs(names) do
    for id in pairs(sets[name]) do
      if not opts.zone or zoneOf[id] == opts.zone then union[id] = true end
    end
  end
  local ids = {}
  for id in pairs(union) do ids[#ids + 1] = id end
  table.sort(ids, function(a, b)
    local za, zb = zoneOf[a] or 0, zoneOf[b] or 0
    if za ~= zb then return za < zb end
    return a < b
  end)

  local load, lastUsed, steps, unreachable = {}, {}, {}, {}
  for _, name in ipairs(names) do load[name] = 0 end

  local lastHost
  for idx, id in ipairs(ids) do
    local host
    if not opts.alt and lastHost and not sets[lastHost][id] then
      host = lastHost                      -- derselbe Vorreisende bleibt, solange er den Wegschrein kennt
    elseif opts.alt then
      -- strikt abwechselnd (unabhängig vom Gebiet): wer am längsten nicht dran war, nie zweimal hintereinander
      for _, name in ipairs(names) do
        if not sets[name][id] and name ~= lastHost then
          if host == nil or (lastUsed[name] or 0) < (lastUsed[host] or 0) then host = name end
        end
      end
      if host == nil and lastHost and not sets[lastHost][id] then host = lastHost end
    else
      for _, name in ipairs(names) do
        if not sets[name][id] then
          if host == nil or load[name] < load[host]
             or (load[name] == load[host] and (lastUsed[name] or 0) < (lastUsed[host] or 0)) then
            host = name
          end
        end
      end
    end

    if host then
      local needers, neederSet = {}, {}
      for _, name in ipairs(names) do
        if sets[name][id] then needers[#needers + 1] = name neederSet[name] = true end
      end
      load[host] = load[host] + 1
      lastUsed[host] = idx
      lastHost = host
      steps[#steps + 1] = { node = id, host = host, needers = needers, neederSet = neederSet, seq = #steps + 1 }
    else
      unreachable[#unreachable + 1] = id
    end
  end

  -- Reihenfolge der Vorreisenden: wenigste bzw. meiste Sprungziele zuerst
  if opts.order then
    table.sort(steps, function(a, b)
      local la, lb = load[a.host], load[b.host]
      if la ~= lb then
        if opts.order == "w" then return la < lb else return la > lb end
      end
      if a.host ~= b.host then return a.host < b.host end
      return a.seq < b.seq
    end)
  end

  return steps, unreachable, names
end

local function optsText()
  local o, parts = state.opts, {}
  if o.alt then parts[#parts + 1] = L("OPTS_ALT") end
  if o.order == "w" then parts[#parts + 1] = L("OPTS_W") end
  if o.order == "m" then parts[#parts + 1] = L("OPTS_M") end
  if o.zone then
    local W = getWayshrines()
    local zones = buildZones(W)
    parts[#parts + 1] = L("OPTS_ZONE", o.zone, zones[o.zone] and zones[o.zone].name or "?")
  end
  return table.concat(parts, ", ")
end

-- Zusammenfassung in EINER Meldung
local function summaryText(plan, unreachable, names, noData)
  local perPlayer = {}
  for _, st in ipairs(plan) do
    for _, name in ipairs(st.needers) do
      perPlayer[name] = (perPlayer[name] or 0) + 1
    end
  end

  local available = {}
  for _, name in ipairs(names) do
    available[#available + 1] = name .. " " .. (perPlayer[name] or 0)
  end

  local head = L("SUMMARY_HEAD", #names)
  if noData and #noData > 0 then head = head .. L("SUMMARY_NODATA", table.concat(noData, ", ")) end

  local o = optsText()
  local optPart = (o ~= "") and L("SUMMARY_OPTS", o) or ""

  if #plan == 0 then
    return head .. L("SUMMARY_NOTHING") .. ((#unreachable > 0) and L("SUMMARY_UNREACHABLE", #unreachable) or "") .. optPart
  end

  return L("SUMMARY_FULL", head, table.concat(available, ", "), #unreachable, #plan, optPart)
end

local function noDataList()
  local me, list = GetDisplayName(), {}
  for name in pairs(groupNameSet()) do
    if name ~= me and not state.excluded[name] and not state.reports[name] then list[#list + 1] = name end
  end
  table.sort(list)
  return list
end

-- Plan neu berechnen (Schritt 1, ausgesetzt) und Zusammenfassung ausgeben
local function printSummary(prefix)
  local plan, unreachable, names = buildPlan()
  state.plan, state.names = plan, names
  state.step, state.running, state.done = 1, false, {}
  state.pendingArrival, state.pendingDone = nil, nil
  disarm()
  if prefix then say(prefix) end
  say(summaryText(plan, unreachable, names, noDataList()))
end

-- ---------- Synchronisation (LibGroupBroadcast) ---------------------------
local function sendOwnState()
  local W = getWayshrines()
  local ok, result = pcall(lgb.protocol.Send, lgb.protocol, { dbid = computeDbId(W), mask = encodeMask(W, state.own) })
  return ok and result
end

local function allAnswered()
  local me = GetDisplayName()
  for name in pairs(groupNameSet()) do
    if name ~= me and not state.excluded[name] then
      local r = state.reports[name]
      if not (r and r.time >= state.sync.started - 3000) then return false end
    end
  end
  return true
end

local function finalizeSync(syncId)
  if not state.sync or state.sync.id ~= syncId then return end
  state.sync = nil
  printSummary()
end

local function beginSync()
  state.syncCounter = state.syncCounter + 1
  local id = state.syncCounter
  state.sync = { id = id, started = GetGameTimeMilliseconds() }
  state.excluded = {}
  local _, missing = getWayshrines()
  state.own = missing

  zo_callLater(function() finalizeSync(id) end, SYNC_TIMEOUT_MS)
  sendOwnState()

  if allAnswered() then finalizeSync(id) end
end

local function onSyncRequested(unitTag)
  local name = GetUnitDisplayName(unitTag)
  if not name or name == GetDisplayName() then return end
  if GetGroupSize() < 2 then return end

  say(L("SYNC_STARTED_BY", name))
  beginSync()
end

local function onData(unitTag, data)
  local name = GetUnitDisplayName(unitTag)
  if not name or name == GetDisplayName() then return end

  local W = getWayshrines()
  local missing, err = decodeMask(W, computeDbId(W), data.dbid, data.mask)

  if not missing then
    if state.sync then say(L("DATA_REJECTED", name, err)) end
    return
  end

  state.reports[name] = { missing = missing, time = GetGameTimeMilliseconds() }

  if state.sync and allAnswered() then finalizeSync(state.sync.id) end
end

local function initLibrary()
  local LGB = LibGroupBroadcast
  if not LGB then lgb.error = "LibGroupBroadcast nicht gefunden" return end

  local ok, err = pcall(function()
    lgb.handler = LGB:RegisterHandler(ADDON)

    local protocol = lgb.handler:DeclareProtocol(PROTOCOL_ID, PROTOCOL_NAME)
    protocol:AddField(LGB.CreateNumericField("dbid", { numBits = 21 }))
    protocol:AddField(LGB.CreateArrayField(LGB.CreateNumericField("mask", { numBits = 8 })))
    protocol:OnData(onData)
    if not protocol:Finalize() then error("Protokoll konnte nicht abgeschlossen werden (siehe LibDebugLogger)") end
    lgb.protocol = protocol

    -- Ablaufsteuerung: Nachrichten dürfen sich nicht gegenseitig ersetzen
    local stepProtocol = lgb.handler:DeclareProtocol(STEP_ID, STEP_NAME)
    stepProtocol:AddField(LGB.CreateNumericField("kind", { numBits = 3 }))
    stepProtocol:AddField(LGB.CreateNumericField("step", { numBits = 9 }))
    stepProtocol:AddField(LGB.CreateNumericField("node", { numBits = 10 }))
    stepProtocol:OnData(function(unitTag, data) onStepData(unitTag, data) end)
    if not stepProtocol:Finalize({ replaceQueuedMessages = false }) then error("Ablauf-Protokoll konnte nicht abgeschlossen werden") end
    lgb.stepProtocol = stepProtocol
  end)

  if not ok then lgb.error = tostring(err) end
end

local function cmdSync()
  if not lgb.protocol then say(L("LIB_NOT_READY", tostring(lgb.error))) return end
  if GetGroupSize() < 2 then say(L("NOT_GROUPED")) return end

  if not lgb.protocol:IsEnabled() or not lgb.stepProtocol:IsEnabled() then
    say(L("LIB_DISABLED"))
    return
  end

  say(L("SYNC_STARTING"))
  sendStep(K_SYNC, 0, 0)
  beginSync()
end

local function cmdPlan()
  if countSet(state.reports) == 0 then say(L("NO_DATA_YET")) return end
  printSummary()
end

-- ---------- Ausführen -----------------------------------------------------
local POLL_NAME = ADDON .. "_Poll"

disarm = function()
  state.armed = nil
  EVENT_MANAGER:UnregisterForUpdate(POLL_NAME)
end

sendStep = function(kind, step, node)
  if not lgb.stepProtocol then return false end
  local ok, result = pcall(lgb.stepProtocol.Send, lgb.stepProtocol, { kind = kind, step = step, node = node or 0 })
  return ok and result
end

local function doTravel(node)
  local ok, err = pcall(FastTravelToNode, node)
  if not ok then say(L("TRAVEL_FAILED", tostring(err))) return false end
  return true
end

local function doJump(name)
  local ok, err = pcall(JumpToGroupMember, name)
  if not ok then say(L("JUMP_FAILED", tostring(err))) return false end
  return true
end

-- Gelerntes festhalten: wer angekommen ist, kennt den Wegschrein jetzt (für Neuberechnungen)
local function markDone(step, name)
  state.done[step] = state.done[step] or {}
  state.done[step][name] = true

  local st = state.plan[step]
  if not st then return end
  if name == GetDisplayName() then
    if state.own then state.own[st.node] = nil end
  elseif state.reports[name] and state.reports[name].missing then
    state.reports[name].missing[st.node] = nil
  end
end

-- Schritt abgeschlossen, wenn alle Nachreisenden angekommen sind -> nächster Schritt.
-- Schleife, falls Meldungen für spätere Schritte schon vor dem Schrittwechsel eingetroffen sind.
local function checkStepComplete()
  if not state.running then return end

  local advanced = false
  while true do
    local st = state.plan[state.step]
    if not st then break end

    local done = state.done[state.step] or {}
    local complete = true
    for _, name in ipairs(st.needers) do
      if not done[name] then complete = false break end
    end
    if not complete then break end

    state.step = state.step + 1
    advanced = true
  end

  if advanced then beginStep() end
end

beginStep = function()
  local st = state.plan[state.step]
  local total = #state.plan

  if not st then
    state.running = false
    disarm()
    say(L("PLAN_DONE"))
    return
  end

  local me = GetDisplayName()
  if st.host == me then
    state.armed = { step = state.step, node = st.node }
    EVENT_MANAGER:RegisterForUpdate(POLL_NAME, POLL_MS, function()
      if INTERACTION_FAST_TRAVEL and GetInteractionType() == INTERACTION_FAST_TRAVEL then
        if state.armed then state.armedHandler(nil) end
      end
    end)
    say(L("STEP_YOUR_TURN", state.step, total, nodeName(st.node), nameList(st.needers, 4)))
  elseif st.neederSet[me] then
    disarm()
    say(L("STEP_WAIT", state.step, total, st.host, nodeName(st.node)))
  else
    disarm()
    say(L("STEP_OTHERS", state.step, total, st.host, nodeName(st.node), nameList(st.needers, 4)))
  end
end

-- Wird bei erkannter Wegschrein-Interaktion aufgerufen (Ereignis oder Abfrage)
local function onWayshrineInteraction(nodeIndex)
  local a = state.armed
  if not a then return end
  disarm()

  if nodeIndex and nodeIndex == a.node then
    say(L("AT_TARGET", nodeName(a.node)))
    sendStep(K_ARRIVED, a.step, a.node)
    return
  end

  say(L("TRAVELING", nodeName(a.node)))
  state.pendingArrival = { step = a.step, node = a.node, time = GetGameTimeMilliseconds() }
  zo_callLater(function() doTravel(a.node) end, TRAVEL_DELAY_MS)
end
state.armedHandler = onWayshrineInteraction

-- Nach dem Ladebildschirm: Ankunft melden
local function onActivated()
  local now = GetGameTimeMilliseconds()
  local me = GetDisplayName()

  local pa = state.pendingArrival
  state.pendingArrival = nil
  if pa and now - pa.time < PENDING_MS and state.running then
    say(L("ARRIVED_OWN"))
    sendStep(K_ARRIVED, pa.step, pa.node)
  end

  local pd = state.pendingDone
  state.pendingDone = nil
  if pd and now - pd.time < PENDING_MS and state.running then
    markDone(pd.step, me)
    sendStep(K_DONE, pd.step, 0)
    checkStepComplete()
  end
end

local function suspendRun(by)
  state.running = false
  state.pendingArrival, state.pendingDone = nil, nil
  disarm()
  say(L("SUSPENDED", by))
end

local function startRun(step)
  if #state.plan == 0 then say(L("PLAN_NONE")) return false end
  if step and state.plan[step] then state.step = step end
  state.running = true
  beginStep()
  return true
end

local function onArrived(name, step, node)
  if not state.running then return end

  local st = state.plan[step]
  if not st or st.host ~= name or st.node ~= node then
    say(L("MISMATCH", name, step))
    return
  end
  if step < state.step then return end
  state.step = step   -- gleicht einen verpassten Schritt an

  local me = GetDisplayName()
  if not st.neederSet[me] then return end
  if state.done[step] and state.done[step][me] then return end

  say(L("JUMPING", step, #state.plan, name, nodeName(node)))
  state.pendingDone = { step = step, time = GetGameTimeMilliseconds() }
  if not doJump(name) then state.pendingDone = nil end
end

-- ---------- Optionen (/wopt) ----------------------------------------------
local function applyOptions(alt, order, zone, by)
  state.opts = { alt = alt, order = order, zone = zone }
  state.running = false
  state.pendingArrival, state.pendingDone = nil, nil
  disarm()

  local text = optsText()
  if text == "" then text = L("OPTS_NONE") end
  if #state.plan > 0 or countSet(state.reports) > 0 then
    printSummary(L("OPT_CHANGED", by, text))
  else
    say(L("OPT_CHANGED", by, text))
  end
end

local function missingByZone()
  local W, own = getWayshrines()
  local zones, numberOf = buildZones(W)
  local union = {}
  for id in pairs(state.own or own) do union[id] = true end
  for name, r in pairs(state.reports) do
    if r.missing and not state.excluded[name] then
      for id in pairs(r.missing) do union[id] = true end
    end
  end
  local counts = {}
  for id in pairs(union) do
    local n = numberOf[id]
    if n then counts[n] = (counts[n] or 0) + 1 end
  end
  return zones, counts
end

local function listOptions()
  say(L("OPT_HELP"))
  say(L("OPT_A"))
  say(L("OPT_W"))
  say(L("OPT_M"))

  local zones, counts = missingByZone()
  local entries = {}
  for n = 1, #zones do
    if counts[n] then entries[#entries + 1] = string.format("%d %s (%d)", n, zones[n].name, counts[n]) end
  end

  if #entries == 0 then
    say(L("OPT_ZONES_NONE"))
  else
    say(L("OPT_ZONES"))
    for i = 1, #entries, 5 do
      say(table.concat(entries, ", ", i, math.min(i + 4, #entries)))
    end
  end

  local text = optsText()
  say(L("OPT_CURRENT", text ~= "" and text or L("OPTS_NONE")))
end

local function cmdOpt(arg)
  arg = (arg or ""):lower()
  if arg:match("^%s*$") then listOptions() return end

  local alt, order, zone = false, nil, nil
  for tok in arg:gmatch("%S+") do
    if tok == "a" then
      alt = true
    elseif tok == "w" or tok == "m" then
      if order and order ~= tok then say(L("OPT_CONFLICT_ORDER")) return end
      order = tok
    elseif tok:match("^%d+$") then
      zone = tonumber(tok)
    else
      say(L("OPT_UNKNOWN", tok))
      return
    end
  end

  if alt and order then say(L("OPT_CONFLICT_ALT")) return end

  if zone == 0 then zone = nil end
  if zone then
    local zones = buildZones((getWayshrines()))
    if not zones[zone] then say(L("OPT_BAD_ZONE", zone)) return end
  end

  local flags = (alt and 1 or 0) + (order == "w" and 2 or 0) + (order == "m" and 4 or 0)
  sendStep(K_OPT, zone or 0, flags)
  applyOptions(alt, order, zone, GetDisplayName())
end

-- ---------- Ablaufnachrichten der anderen ---------------------------------
local function clearPlan()
  state.plan, state.names, state.step, state.running, state.done = {}, {}, 1, false, {}
  state.pendingArrival, state.pendingDone = nil, nil
  disarm()
end

local function onReset(name)
  state.excluded[name] = true

  -- während der Synchronisation: nicht mehr auf ihn warten
  if state.sync then
    say(L("RESET_DECLINED", name))
    if allAnswered() then finalizeSync(state.sync.id) end
    return
  end

  if #state.plan == 0 then say(L("RESET_NOPLAN", name)) return end

  local wasRunning = state.running
  state.running = false
  state.pendingArrival, state.pendingDone = nil, nil
  disarm()

  local remaining = 0
  for _, n in ipairs(state.names) do
    if not state.excluded[n] then remaining = remaining + 1 end
  end

  if remaining < 2 then
    clearPlan()
    say(L("RESET_END", name))
    return
  end

  -- ohne den Aussteiger neu berechnen; lief der Plan, geht es sofort weiter
  printSummary(L(wasRunning and "RESET_RECALC_RUNNING" or "RESET_RECALC", name))
  if wasRunning then startRun(1) end
end

onStepData = function(unitTag, data)
  local name = GetUnitDisplayName(unitTag)
  if not name or name == GetDisplayName() then return end

  local kind, step, node = data.kind, data.step, data.node

  if kind == K_SYNC then
    onSyncRequested(unitTag)
  elseif kind == K_START then
    if #state.plan == 0 then say(L("START_NOPLAN", name)) return end
    say(L("START_BY", name))
    startRun(step)
  elseif kind == K_STOP then
    suspendRun(name)
  elseif kind == K_ARRIVED then
    onArrived(name, step, node)
  elseif kind == K_DONE then
    markDone(step, name)
    if step == state.step then checkStepComplete() end
  elseif kind == K_OPT then
    local order = (node >= 4 and "m") or ((node % 4 >= 2) and "w") or nil
    applyOptions(node % 2 == 1, order, (step > 0) and step or nil, name)
  elseif kind == K_RESET then
    onReset(name)
  end
end

local function cmdGo(arg)
  if #state.plan == 0 then say(L("PLAN_NONE")) return end

  if (arg or ""):lower() == "gold" then
    local st = state.plan[state.step]
    if not (state.running and st and st.host == GetDisplayName()) then
      say(L("GO_NOT_HOST"))
      return
    end
    disarm()
    say(L("GO_GOLD", state.step, #state.plan, nodeName(st.node)))
    state.pendingArrival = { step = state.step, node = st.node, time = GetGameTimeMilliseconds() }
    doTravel(st.node)
    return
  end

  sendStep(K_START, state.step, 0)
  startRun(state.step)
end

local function cmdStop()
  if #state.plan == 0 then say(L("STOP_NOPLAN")) return end
  sendStep(K_STOP, state.step, 0)
  suspendRun(L("BY_YOU"))
end

-- Aussteigen: die anderen berechnen den Plan ohne dich neu
local function cmdReset()
  if #state.plan > 0 or state.sync then sendStep(K_RESET, state.step, 0) end
  clearPlan()
  state.reports, state.own, state.excluded, state.sync = {}, nil, {}, nil
  say(L("RESET_SELF"))
end

-- ---------- Tests (/wtest) ------------------------------------------------
local function selfTest()
  local W, own, excluded = getWayshrines()
  local dbid = computeDbId(W)
  local n = #W
  local pass, fail = 0, 0

  local function check(name, cond)
    if cond then pass = pass + 1 else fail = fail + 1 say(L("TEST_ERR", name)) end
  end

  say(L("TEST_HEAD", n, countSet(own), toB36Fixed(dbid, 4)))
  if not mapData.supported then
    say(L("TEST_AVA_OFF"))
  else
    say(L("TEST_AVA_OK", excluded))
  end

  local zones = buildZones(W)
  say(L("TEST_ZONES", #zones))

  if lgb.protocol then
    say(L("TEST_LIB_OK", PROTOCOL_ID, STEP_ID, tostring(lgb.protocol:IsEnabled()), tostring(lgb.stepProtocol:IsEnabled())))
  else
    say(L("TEST_LIB_FAIL", tostring(lgb.error)))
  end
  say(INTERACTION_FAST_TRAVEL and L("TEST_INTERACTION_OK") or L("TEST_INTERACTION_NO"))

  -- Kodierung
  local mask = encodeMask(W, own)
  local dec = decodeMask(W, dbid, dbid, mask)
  check(L("T_ROUNDTRIP"), dec ~= nil and sameSet(dec, own))
  say(L("TEST_PACKET", #mask, math.ceil((#mask + 5) / 30)))

  local seed = 12345
  local function rnd() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end

  local function roundtrip(name, set)
    local d = decodeMask(W, dbid, dbid, encodeMask(W, set))
    check(name, d ~= nil and sameSet(d, set))
  end

  roundtrip(L("T_NONE_MISSING"), {})
  local all = {} for _, i in ipairs(W) do all[i] = true end
  roundtrip(L("T_ALL_MISSING"), all)
  for p = 1, n do roundtrip(L("T_SINGLE_MISSING", p), { [W[p]] = true }) end
  for p = 1, n do
    local s = {} for _, i in ipairs(W) do s[i] = true end
    s[W[p]] = nil
    roundtrip(L("T_SINGLE_KNOWN", p), s)
  end
  local probs = { 0.01, 0.1, 0.5, 0.9 }
  for t = 1, 200 do
    local prob, s = probs[t % 4 + 1], {}
    for _, i in ipairs(W) do if rnd() < prob then s[i] = true end end
    roundtrip(L("T_RANDOM", t), s)
  end

  -- fehlerhafte Pakete müssen abgelehnt werden
  check(L("T_REJ_DB"), decodeMask(W, dbid, (dbid + 1) % 1679616, mask) == nil)
  local short = {} for i = 1, #mask - 1 do short[i] = mask[i] end
  check(L("T_REJ_SHORT"), decodeMask(W, dbid, dbid, short) == nil)
  local long = {} for i = 1, #mask do long[i] = mask[i] end long[#long + 1] = 0
  check(L("T_REJ_LONG"), decodeMask(W, dbid, dbid, long) == nil)
  local bad = {} for i = 1, #mask do bad[i] = mask[i] end bad[1] = 256
  check(L("T_REJ_VALUE"), decodeMask(W, dbid, dbid, bad) == nil)
  if n % 8 ~= 0 then
    local stray = {} for i = 1, #mask do stray[i] = mask[i] end
    stray[#stray] = 1   -- niedrigstes Bit der letzten Zahl liegt hinter der letzten Position
    check(L("T_REJ_PAD"), decodeMask(W, dbid, dbid, stray) == nil)
  end
  check(L("T_REJ_NIL"), decodeMask(W, dbid, dbid, nil) == nil)

  if fail == 0 then
    say(L("TEST_PASS", pass))
  else
    say(L("TEST_FAIL", pass, fail))
  end
end

local function planTest()
  local W, own = getWayshrines()
  local known, missingList = {}, {}
  for _, i in ipairs(W) do
    if own[i] then missingList[#missingList + 1] = i else known[#known + 1] = i end
  end

  -- TestA kennt alles, was dir fehlt, aber ihm fehlen 5 Wegschreine, die du kennst.
  -- TestB kennt nur jeden zweiten, der dir fehlt.
  local a, b = {}, {}
  for k = 1, math.min(5, #known) do a[known[k]] = true end
  for k = 2, #missingList, 2 do b[missingList[k]] = true end

  say(L("PT_HEAD"))
  local plan, unreachable, names = buildPlan({ ["@TestA"] = a, ["@TestB"] = b })
  say(summaryText(plan, unreachable, names, {}))
  for i = 1, math.min(3, #plan) do
    local st = plan[i]
    say(L("PT_STEP", i, st.host, nodeName(st.node), nameList(st.needers, 4)))
  end
end

local function cmdTest(arg)
  arg = (arg or ""):lower()
  if arg == "plan" then planTest() else selfTest() end
end

-- ---------- Datenexport für die Entwicklung (/wdump) -----------------------
local function cmdDump()
  local total = GetNumFastTravelNodes()
  local dump = { api = GetAPIVersion(), total = total, nodes = {}, maps = {} }

  for i = 1, total do
    local known, name, _, _, _, _, poiType, _, isLocked = GetFastTravelNodeInfo(i)
    dump.nodes[i] = { name = name, poiType = poiType, locked = isLocked and 1 or 0,
                      known = known and 1 or 0, maps = {} }
  end

  local originalMap = GetCurrentMapIndex()

  for mapIndex = 1, GetNumMaps() do
    local result = SetMapToMapListIndex(mapIndex)

    if result ~= SET_MAP_RESULT_FAILED then
      local mapName, mapType, mapContent = GetMapInfo(mapIndex)
      local count = 0

      for i = 1, total do
        local _, _, _, _, _, _, _, isShown = GetFastTravelNodeInfo(i)
        if isShown then
          local list = dump.nodes[i].maps
          list[#list + 1] = mapIndex
          count = count + 1
        end
      end

      dump.maps[mapIndex] = { name = mapName, mapType = mapType, content = mapContent, nodes = count }
    end
  end

  if originalMap then SetMapToMapListIndex(originalMap) else SetMapToPlayerLocation() end

  ShareWaypointSV.dump = dump
  say(L("DUMP_DONE", total))
end

-- ---------- Start ---------------------------------------------------------
local function onLoaded(_, addonName)
  if addonName ~= ADDON then return end
  EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)

  ShareWaypointSV = ShareWaypointSV or {}

  initLibrary()

  -- Wegschrein-Interaktion (falls das Ereignis existiert; zusätzlich fragt beginStep() die Interaktion ab)
  if EVENT_START_FAST_TRAVEL_INTERACTION then
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_START_FAST_TRAVEL_INTERACTION, function(_, nodeIndex)
      if state.armed then onWayshrineInteraction(nodeIndex) end
    end)
  end

  EVENT_MANAGER:RegisterForEvent(ADDON .. "_Act", EVENT_PLAYER_ACTIVATED, function()
    if not mapData then mapData = computeMapData() end
    onActivated()
  end)

  SLASH_COMMANDS["/wsync"]  = cmdSync
  SLASH_COMMANDS["/wopt"]   = cmdOpt
  SLASH_COMMANDS["/wplan"]  = cmdPlan
  SLASH_COMMANDS["/wgo"]    = cmdGo
  SLASH_COMMANDS["/wstop"]  = cmdStop
  SLASH_COMMANDS["/wreset"] = cmdReset
  SLASH_COMMANDS["/wtest"]  = cmdTest
  SLASH_COMMANDS["/wdump"]  = cmdDump
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, onLoaded)
