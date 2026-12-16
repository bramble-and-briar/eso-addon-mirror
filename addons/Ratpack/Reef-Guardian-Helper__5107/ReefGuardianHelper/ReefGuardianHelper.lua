-- Reef Guardian Helper
-- Dreadsail Reef, zweiter Boss. Zeigt alle 5 Guardians mit Leben und Status.
-- Noch nicht gespawnte Guardians stehen transparent mit "Soon" in der Liste.
-- Kopfzeile: Toetungssperre (Gross/Mittel-1 erst toeten, wenn Mittel-2 sein Riff gestartet hat).
-- Erster Boss: eigenes Fenster mit Lylanar und Turlassil (Striche bei 80 % und 20 %).

-- alles lokal: Addon aus einer Datei, keine globale Tabelle noetig
local RG = {}
RG.name = "ReefGuardianHelper"
RG.version = "1.8.1"   -- muss zu "## Version" im Manifest passen

local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER
local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH

local ZONE_DSR = 1344
local MAX_BOSS_TAGS = 12

-- Erster Boss: Zwillinge (Name in allen Sprachen gleich)
local TWINS = {
    { key = "L", label = "Lylanar",   name = "lylanar" },
    { key = "T", label = "Turlassil", name = "turlassil" },
}
local TWIN_MARKS = { 0.8, 0.2 }

-- Ability-IDs (aus Encounter.log / ESO Logs)
local ID_REPLICATION = 163701  -- Cast 2,5 s
local ID_CHARGE      = 166022  -- Losrennen zum Riff
local ID_HEARTBURN   = 163692  -- Riff gesetzt (Kanal 60 s)
local ID_ACIDREFLUX  = 163702  -- Kotzen, Kanal ~12 s
local TRACKED = { ID_REPLICATION, ID_CHARGE, ID_HEARTBURN, ID_ACIDREFLUX }
-- Effekte auf dem Guardian selbst (Boss-Tag):
local ID_EFF_RIFF    = 170481  -- "Heartburn": Riff offen, max. 60 s, verschwindet wenn das Reef Heart zerstoert ist
local ID_EFF_VULN    = 166031  -- "Heartburn Vulnerability": 10 s nach Zerstoerung des Riffs
local RIFF_MAX       = 60
-- Spieler im Riff: Hoehe (Weltkoordinate y) oben 39-40k, im Riff ~36k (Werte aus "Qcell's Dreadsail Reef Helper", Credit: Qcell)
local PORTAL_Y       = 37000
-- ab wie vielen Sekunden Riff-Dauer immer "KILL" kommt: Einstellung RG.sv.reefWait (/rgh reefwait)

-- Bekannte Namen (kleingeschrieben). Unbekannte Sprache: Name wird erkannt,
-- sobald zwei Bosse gleichen Namens gleichzeitig da sind (Replication).
local KNOWN_NAMES = { ["reef guardian"] = true, ["riffwächter"] = true, ["gardien du récif"] = true }

-- Reihenfolge der Zeilen
local ORDER = { "G", "M1", "M2", "K1", "K2" }
local LABEL = { G = "Large", M1 = "Medium 1", M2 = "Medium 2", K1 = "Small 1", K2 = "Small 2" }
local CLASS = { G = "G", M1 = "M", M2 = "M", K1 = "K", K2 = "K" }

local defaults = {
    left = 500,
    top = 250,
    tleft = 500,         -- Fenster erster Boss
    ttop = 150,
    locked = true,
    showKillLock = true,
    alwaysShow = false,
    alertMode = "all",   -- Meldungen in der Bildschirmmitte: "all" | "dd" | "off"
    stopPct = 10,        -- "STOP DAMAGE", wenn Large/Medium 1 darunter und Medium 2 noch kein Riff
    reefWait = 35,       -- Spieler im Riff von Medium 2: "WAIT" bis Large + Medium 1 tot, spaetestens nach so vielen s "KILL"
    acidShow = true,     -- Fenster Acidic Vulnerability (Stacks auf mir)
    dodgeAt = 5,        -- ab so vielen Stacks "DODGE" + Ping
    acidSound = true,
    aleft = 700,         -- Position Stack-Fenster
    atop = 420,
}

local ALERT_TEXT = "KILL THE GUARDIANS"
local ALERT_SUB = "Medium 2 reef is up"
local ALERT_DUR = 3

local ROW_H = 26
local WIDTH = 326
local NAME_W = 74
local SQ = ROW_H - 4     -- Kantenlaenge des Riff-Quadrats
local UPDATE_NS = "ReefGuardianHelper_Update"

local recs = {}          -- [key] = Datensatz pro Guardian
local tagToKey = {}      -- [bossTag] = key
local unitIdToTag = {}   -- [unitId] = bossTag (aus Effekt-Events)
local largeMax = 0       -- hoechstes Max-Leben dieses Kampfs (= Large), Bezug fuer die Klassen
local guardianName = nil
local heartburnCount = 0
local m2RiffStarted = false
local killAlertShown = false
local stopActive = false
local alertUntil = 0
local alertKind = nil    -- "kill" | "stop"
local testUntil = 0
local debugMode = false
local rows = {}
local twinRows = {}
local twin = {}          -- [key] = { pct, dead, present }
local twinTestUntil = 0
local noneSince = nil    -- seit wann keine Guardians sichtbar sind
local reefCount = 0      -- Anzahl gesetzter Riffe in diesem Kampf
local reefState = nil    -- "wait" | "kill" (Meldung fuer Spieler im Riff), "none" = unten ohne bekanntes Riff
local wasInReef = false  -- fuer das Diagnose-Protokoll (Wechsel oben/unten)
local lastReefKey = nil  -- fuer das Diagnose-Protokoll (gewaehltes Riff unten)
local lastReefScanDiag = nil -- fuer das Diagnose-Protokoll (sichtbare Boss-Tags unten)
local reefTestStart = nil
local updating = false
local TestTick, TestEnd   -- weiter unten definiert

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------
local function Print(msg)
    d("|c55AACC[ReefGuardian]|r " .. msg)
end

local function Now()
    return GetFrameTimeSeconds()
end

-- Diagnose-Protokoll in den SavedVariables (letzte DIAG_MAX Zeilen), damit Spieler es nach dem Raid
-- schicken koennen: SavedVariables\ReefGuardianHelper.lua -> ["diag"]
local DIAG_MAX = 400
local function Diag(msg)
    if debugMode then Print(msg) end
    if not RG.sv then return end
    local log = RG.sv.diag
    if type(log) ~= "table" then
        log = {}
        RG.sv.diag = log
    end
    log[#log + 1] = string.format("%s %.1f %s", GetTimeString(), Now(), msg)
    while #log > DIAG_MAX do table.remove(log, 1) end
end

local function NewRec(key)
    return {
        key = key, spawned = false, dead = false, tag = nil, unitId = nil,
        hp = 0, max = 0, pct = 100, missingSince = nil,
        runs = 0, runStart = nil, riffAt = nil, arEnd = 0, replEnd = 0,
        riffEnd = nil, vulnEnd = nil,
    }
end

local function ResetFight()
    if recs.G and recs.G.spawned then Diag("Reset (Kampf vorbei)") end
    for _, k in ipairs(ORDER) do recs[k] = NewRec(k) end
    ZO_ClearTable(tagToKey)
    ZO_ClearTable(unitIdToTag)
    largeMax = 0
    guardianName = nil
    heartburnCount = 0
    m2RiffStarted = false
    killAlertShown = false
    stopActive = false
    reefCount = 0
    reefState = nil
end

-- Neues Riff eines Guardians: Nummer, Startzeit und Ort (Position des Guardians beim Setzen) merken
local function NewReef(r, now)
    if r.riffStart and now - r.riffStart < 20 then return end
    reefCount = reefCount + 1
    r.reefNo, r.riffStart, r.riffX, r.riffZ = reefCount, now, r.x, r.z
end

---------------------------------------------------------------------------
-- Meldung in der Bildschirmmitte
---------------------------------------------------------------------------
local function ShouldAlertMe()
    local mode = RG.sv.alertMode
    if mode == "all" then return true end
    if mode == "dd" then return GetSelectedLFGRole() == LFG_ROLE_DPS end
    return false
end

local ALERT_COLOR = { kill = { 1, 0.45, 0.1 }, stop = { 1, 0.1, 0.1 }, wait = { 1, 0.85, 0.1 } }

local function ShowCenterAlert(text, sub, kind, ping)
    kind = kind or "kill"
    local c = ALERT_COLOR[kind]
    RG.alertText:SetText(text)
    RG.alertText:SetColor(c[1], c[2], c[3], 1)
    RG.alertSub:SetText(sub or "")
    RG.alertWin:SetHidden(false)
    alertUntil = Now() + ALERT_DUR
    alertKind = kind
    if ping ~= false then PlaySound(SOUNDS.DUEL_START or SOUNDS.NEW_NOTIFICATION) end
end

local function InZone()
    return GetZoneId(GetUnitZoneIndex("player")) == ZONE_DSR
end

-- Spieler unten im Riff (Hoehe unter dem Portal)
local function PlayerInReef()
    if not InZone() then return false end
    local _, _, py = GetUnitRawWorldPosition("player")
    return py ~= nil and py < PORTAL_Y
end


-- Klasse ueber das Verhaeltnis zum Max-Leben von Large (Hard Mode: Medium 2/3, Small 1/2).
-- Neue Klone erscheinen ca. 0,5 s lang mit falschen Werten: erst mit Grund-Leben
-- (Medium 4/9, Small 1/3 von Large), dann mit hochgesetztem Max-Leben, aber noch
-- altem Leben (genau 66,7 %). Diese Zwischenstaende werden uebersprungen (nil).
local function ClassOf(maxHp)
    if largeMax <= 0 then return nil end
    local q = maxHp / largeMax
    if q >= 0.9 then return "G" end
    if math.abs(q - 2 / 3) < 0.03 then return "M" end
    if math.abs(q - 0.5) < 0.03 then return "K" end
    return nil
end

-- unitId ist pro Einheit fest, Boss-Tags nicht: erst ueber die gespeicherte unitId suchen
local function RecByUnitId(unitId)
    for _, k in ipairs(ORDER) do
        if recs[k].unitId == unitId then return recs[k] end
    end
    local tag = unitIdToTag[unitId]
    if tag and tagToKey[tag] then return recs[tagToKey[tag]] end
end

local function SetUnitId(k, unitId)
    for _, o in ipairs(ORDER) do
        if o ~= k and recs[o].unitId == unitId then recs[o].unitId = nil end
    end
    recs[k].unitId = unitId
end

---------------------------------------------------------------------------
-- Boss-Tags auslesen und den 5 Guardians zuordnen
---------------------------------------------------------------------------
local function ScanBosses()
    local now = Now()
    local present = {}
    local inReef = PlayerInReef()

    -- erst alle Tags einsammeln
    local all, nameCount = {}, {}
    for i = 1, MAX_BOSS_TAGS do
        local tag = "boss" .. i
        if DoesUnitExist(tag) then
            local name = zo_strformat("<<1>>", GetUnitName(tag))
            local cur, max = GetUnitPower(tag, HEALTH)
            if max and max > 0 then
                local _, x, _, z = GetUnitRawWorldPosition(tag)
                all[#all + 1] = { tag = tag, cur = cur, max = max, name = name, x = x, z = z }
                nameCount[name] = (nameCount[name] or 0) + 1
            end
        end
    end
    -- Guardian-Name: bekannter Name, oder ein Bossname, der mehrfach gleichzeitig vorkommt
    if not guardianName then
        for name, c in pairs(nameCount) do
            if KNOWN_NAMES[zo_strlower(name)] or c >= 2 then guardianName = name end
        end
    end
    local list = {}
    for _, b in ipairs(all) do
        if b.name == guardianName then
            list[#list + 1] = b
            if b.max > largeMax then largeMax = b.max end
        end
    end
    -- Diagnose: was sieht man unten im Riff von den Boss-Tags? (alle 3 s)
    if inReef and recs.G.spawned and now - (lastReefScanDiag or 0) >= 3 then
        lastReefScanDiag = now
        local t = {}
        for _, b in ipairs(list) do
            t[#t + 1] = string.format("%s %.1fM %.0f%%", b.tag, b.max / 1e6, 100 * b.cur / b.max)
        end
        Diag("unten sichtbar: " .. (#t > 0 and table.concat(t, ", ") or "keine Guardians"))
    end

    -- Guardians den Datensaetzen zuordnen.
    -- ESO sortiert die Boss-Tags um, wenn Guardians erscheinen oder sterben. Deshalb wird pro Klasse
    -- ueber den Lebensverlauf zugeordnet (Leben sinkt nur), der Tag zaehlt nur als Gleichstand-Entscheider.
    -- Neue Klone erscheinen mit vollem Leben.
    ZO_ClearTable(tagToKey)
    local byClass = { G = {}, M = {}, K = {} }
    for _, b in ipairs(list) do
        b.pct = 100 * b.cur / b.max
        local cls = ClassOf(b.max)
        -- Spawn-Zwischenstand (Leben genau 2/3 nach dem Hochsetzen des Max-Lebens) ueberspringen
        if cls and math.abs(b.pct - 200 / 3) >= 0.02 then
            local c = byClass[cls]
            c[#c + 1] = b
        elseif debugMode then
            Print(string.format("Spawn-Zwischenstand uebersprungen (%s %.1fM %.1f%%)", b.tag, b.max / 1e6, b.pct))
        end
    end
    for cls, units in pairs(byClass) do
        if #units > 0 then
            local keys = {}
            for _, k in ipairs(ORDER) do
                local r = recs[k]
                if CLASS[k] == cls and r.spawned and (not r.dead or r.lost) then keys[#keys + 1] = k end
            end
            local function cost(u, k)
                local r = recs[k]
                local c
                -- laenger nicht gesehen (z.B. unten im Riff ausser Reichweite): Leben kann stark gesunken sein
                if r.missingSince or r.lost or (r.seenAt and now - r.seenAt > 1) then
                    -- eine Weile nicht gesehen: darf deutlich weniger Leben haben, aber nicht mehr
                    if u.pct > r.pct + 3 then return nil end
                    c = 4 + (r.pct - u.pct) * 0.1
                else
                    c = math.abs(r.pct - u.pct)
                    if c > 15 then return nil end
                end
                if r.tag ~= u.tag then c = c + 2 end
                -- Position als zusaetzliches Merkmal (Weltkoordinaten in cm, gedeckelt bei 10 m)
                if r.x and u.x then
                    local dx, dz = r.x - u.x, r.z - u.z
                    c = c + math.min(math.sqrt(dx * dx + dz * dz) / 100, 10) * 0.3
                end
                return c
            end
            -- kleinste Gesamtabweichung (pro Klasse hoechstens 2-3 Einheiten, also Ausprobieren aller Varianten)
            local best, bestCost, assign, usedK = nil, nil, {}, {}
            local function try(i, acc)
                if bestCost and acc >= bestCost then return end
                if i > #units then
                    best = {}
                    for j = 1, #units do best[j] = assign[j] end
                    bestCost = acc
                    return
                end
                local u = units[i]
                for _, k in ipairs(keys) do
                    if not usedK[k] then
                        local c = cost(u, k)
                        if c then
                            usedK[k], assign[i] = true, k
                            try(i + 1, acc + c)
                            usedK[k] = nil
                        end
                    end
                end
                assign[i] = false     -- neu gespawnt
                try(i + 1, acc + (u.pct >= 95 and 20 or 60))
            end
            try(1, 0)
            for i, u in ipairs(units) do
                local key = best and best[i]
                if key == false then
                    key = nil
                    for _, k in ipairs(ORDER) do
                        if CLASS[k] == cls and not recs[k].spawned then key = k break end
                    end
                end
                if key then
                    tagToKey[u.tag] = key
                    local r = recs[key]
                    if not r.spawned then
                        r.spawned = true
                        Diag(string.format("%s erscheint (%s, %.1fM)", LABEL[key], u.tag, u.max / 1e6))
                    elseif debugMode and r.tag ~= u.tag then
                        Print(string.format("%s: Tag %s -> %s (%.0f%%)", LABEL[key], tostring(r.tag), u.tag, u.pct))
                    end
                    if r.lost then Diag(LABEL[key] .. " wieder da " .. string.format("%.0f%%", u.pct)) end
                    r.tag, r.hp, r.max, r.pct, r.x, r.z = u.tag, u.cur, u.max, u.pct, u.x, u.z
                    r.missingSince, r.lost, r.seenAt = nil, nil, now
                    -- 0 Leben unten im Riff nur glauben, wenn das Spiel die Einheit auch als tot meldet
                    local dead = u.cur <= 0
                    if dead and inReef and not IsUnitDead(u.tag) then dead = r.dead end
                    if dead and not r.dead then Diag(LABEL[key] .. " tot") end
                    r.dead = dead
                    present[key] = true
                end
            end
        end
    end

    -- nicht mehr sichtbare Guardians als tot markieren (nur wenn ueberhaupt Guardians sichtbar sind,
    -- sonst ist man nur ausser Reichweite). Kommt er wieder, wird er wiedererkannt (r.lost).
    -- Unten im Riff sieht man die Guardians oben oft nicht (ausser Reichweite): dort nichts als tot werten,
    -- Tode kommen dann ueber das Todes-Event (OnGuardianDied) oder spaetestens beim Auftauchen.
    if #list > 0 and not inReef then
        for _, k in ipairs(ORDER) do
            local r = recs[k]
            if r.spawned and not r.dead and not present[k] then
                r.missingSince = r.missingSince or now
                if now - r.missingSince > 1.5 then
                    r.dead, r.lost = true, true
                    Diag(LABEL[k] .. " tot / weg (nicht mehr sichtbar)")
                end
            end
        end
    elseif inReef then
        for _, k in ipairs(ORDER) do recs[k].missingSince = nil end
    end

    return #list
end

-- Erster Boss: Lylanar und Turlassil ueber die Boss-Tags suchen
local function ScanTwins()
    local n = 0
    for _, t in ipairs(TWINS) do twin[t.key] = nil end
    for i = 1, MAX_BOSS_TAGS do
        local tag = "boss" .. i
        if DoesUnitExist(tag) then
            local name = zo_strlower(zo_strformat("<<1>>", GetUnitName(tag)))
            for _, t in ipairs(TWINS) do
                if name == t.name then
                    local cur, max = GetUnitPower(tag, HEALTH)
                    if max and max > 0 then
                        twin[t.key] = { pct = 100 * cur / max, dead = cur <= 0 or IsUnitDead(tag) }
                        n = n + 1
                    end
                end
            end
        end
    end
    return n
end

local function UpdateTwinRows()
    for i, t in ipairs(TWINS) do
        local s, row = twin[t.key], twinRows[i]
        if not s then
            row.ctrl:SetAlpha(0.35)
            row.bar:SetValue(1)
            row.bar:SetColor(0.5, 0.5, 0.5, 0.6)
            row.pct:SetText("")
        elseif s.dead then
            row.ctrl:SetAlpha(0.35)
            row.bar:SetValue(0)
            row.pct:SetText("dead")
        else
            row.ctrl:SetAlpha(1)
            row.bar:SetValue(zo_clamp(s.pct / 100, 0, 1))
            row.bar:SetColor(0.7, 0.15, 0.15, 0.9)
            row.pct:SetText(string.format("%.0f%%", s.pct))
        end
    end
end

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------
local function StatusOf(r, now)
    if not r.spawned then return "Soon", 0.8, 0.8, 0.8 end
    if r.dead then return "dead", 0.6, 0.6, 0.6 end
    if r.replEnd > now then return "Replication", 0.6, 0.85, 1 end
    if r.runStart and not r.riffAt and now - r.runStart < 14 then
        return string.format("CHARGE! Reef in ~%ds", math.max(0, math.ceil(r.runStart + 7.2 - now))), 1, 0.5, 0.2
    end
    if r.arEnd > now then return string.format("Acid Reflux %.0fs", r.arEnd - now), 0.6, 1, 0.4 end
    if r.riffAt and now - r.riffAt < 4 then return "Reef placed", 0.6, 0.85, 1 end
    return "", 1, 1, 1
end

local function UpdateRows()
    local now = Now()
    for i, k in ipairs(ORDER) do
        local r, row = recs[k], rows[i]
        local status, sr, sg, sb = StatusOf(r, now)
        row.status:SetText(status)
        row.status:SetColor(sr, sg, sb, 1)
        row.name:SetText(LABEL[k] .. (r.runs > 0 and "|c88AACC*|r" or ""))

        if not r.spawned then
            row.ctrl:SetAlpha(0.35)
            row.bar:SetValue(1)
            row.bar:SetColor(0.5, 0.5, 0.5, 0.6)
            row.pct:SetText("")
        elseif r.dead then
            row.ctrl:SetAlpha(0.35)
            row.bar:SetValue(0)
            row.pct:SetText("")
        else
            row.ctrl:SetAlpha(1)
            row.bar:SetValue(zo_clamp(r.pct / 100, 0, 1))
            row.pct:SetText(string.format("%.0f%%", r.pct))
            if r.runs == 0 and k ~= "G" and r.pct <= 85 then
                row.bar:SetColor(0.9, 0.55, 0.15, 0.9)   -- kurz vor / unter 80 %, noch nicht gerannt
            else
                row.bar:SetColor(0.7, 0.15, 0.15, 0.9)
            end
        end

        -- Riff-Quadrat: Restzeit des offenen Riffs (max. 60 s), danach 10 s Vulnerability
        local riffLeft = r.riffEnd and (r.riffEnd - now) or 0
        local vulnLeft = r.vulnEnd and (r.vulnEnd - now) or 0
        if riffLeft > 0 then
            row.sqFill:SetValue(zo_clamp(riffLeft / RIFF_MAX, 0, 1))
            if riffLeft <= 10 then row.sqFill:SetColor(0.95, 0.15, 0.15, 0.95)
            elseif riffLeft <= 25 then row.sqFill:SetColor(0.95, 0.75, 0.15, 0.95)
            else row.sqFill:SetColor(0.25, 0.55, 0.95, 0.95) end
            row.sqText:SetText(string.format("%d", math.ceil(riffLeft)))
            row.sqText:SetColor(1, 1, 1, 1)
            row.sq:SetHidden(false)
        elseif vulnLeft > 0 then
            row.sqFill:SetValue(zo_clamp(vulnLeft / 10, 0, 1))
            row.sqFill:SetColor(0.25, 0.8, 0.3, 0.95)
            row.sqText:SetText(string.format("%d", math.ceil(vulnLeft)))
            row.sqText:SetColor(1, 1, 1, 1)
            row.sq:SetHidden(false)
        else
            row.sqFill:SetValue(0)
            row.sqText:SetText("")
            row.sq:SetHidden(false)
        end
        if r.riffEnd and riffLeft <= 0 then r.riffEnd = nil end
        if r.vulnEnd and vulnLeft <= 0 then r.vulnEnd = nil end
    end

    -- Toetungssperre
    if RG.sv.showKillLock then
        local anyAlive = recs.G.spawned and (not recs.G.dead or not recs.M1.dead)
        if m2RiffStarted then
            RG.lock:SetText("KILL OK")
            RG.lock:SetColor(0.4, 1, 0.4, 1)
        elseif anyAlive then
            RG.lock:SetText("DON'T KILL")
            RG.lock:SetColor(1, 0.25, 0.25, 1)
        else
            RG.lock:SetText("")
        end
        RG.lock:SetHidden(false)
    else
        RG.lock:SetHidden(true)
    end

    RG.caption:SetText(RG.testCaption or "")
    RG.caption:SetHidden(RG.testCaption == nil)
end

---------------------------------------------------------------------------
-- Acidic Vulnerability: Stacks auf mir (kommt von den Saeure-Pfuetzen beim Kotzen).
-- Jeder Stack erhoeht den Schaden der Pfuetzen; faellt ~5 s nach dem letzten Stack ab.
---------------------------------------------------------------------------
local ID_ACID_VULN = 174659
local ACID_ICON = 64
local acid = { stacks = 0, endTime = 0, warned = false }
local acidTestStart = nil

local function OnAcidEffect(_, changeType, _, _, _, _, endTime, stackCount)
    if changeType == EFFECT_RESULT_FADED then
        acid.stacks, acid.endTime = 0, 0
    else
        acid.stacks = math.max(stackCount or 1, 1)
        acid.endTime = endTime or 0
    end
end

-- Test: jede Sekunde ein Stack bis 7, danach 5 s Restlaufzeit
local function AcidTestValues(now)
    local t = now - acidTestStart
    if t >= 11 then acidTestStart = nil; return 0, 0 end
    if t < 7 then return math.floor(t) + 1, 5 end
    return 7, 11 - t
end

local function UpdateAcid(now)
    local stacks, remain = 0, 0
    if acidTestStart then
        stacks, remain = AcidTestValues(now)
    elseif acid.stacks > 0 then
        remain = acid.endTime - now
        if acid.endTime > 0 and remain < -1 then acid.stacks, acid.endTime = 0, 0 end -- Sicherheit, falls FADED fehlt
        stacks = acid.stacks
    end
    local thr = RG.sv.dodgeAt
    local danger = stacks >= thr

    if danger and not acid.warned then
        acid.warned = true
        if RG.sv.acidSound and RG.sv.acidShow then PlaySound(SOUNDS.DUEL_START or SOUNDS.NEW_NOTIFICATION) end
    elseif not danger then
        acid.warned = false
    end

    local show = RG.sv.acidShow and (stacks > 0 or not RG.sv.locked)
    RG.acidContent:SetHidden(not show)
    if not show then return end

    RG.acidStacks:SetText(stacks > 0 and tostring(stacks) or "-")
    if danger then RG.acidStacks:SetColor(1, 0.15, 0.1, 1)
    elseif stacks >= thr - 2 and stacks > 0 then RG.acidStacks:SetColor(1, 0.85, 0.1, 1)
    else RG.acidStacks:SetColor(1, 1, 1, 1) end
    RG.acidTime:SetText(stacks > 0 and remain > 0 and string.format("%.1f", remain) or "")
    RG.acidEdge:SetEdgeColor(danger and 1 or 0, danger and 0.1 or 0, danger and 0.1 or 0, 1)
    RG.acidDodge:SetHidden(not danger)
    if danger then RG.acidDodge:SetAlpha(0.55 + 0.45 * math.abs(math.sin(now * 6))) end
end

local function OnUpdate()
    local now = Now()
    local n = 0
    UpdateAcid(now)
    -- Bin ich gerade im Riff? Dann kein STOP DAMAGE / KILL THE GUARDIANS (die gelten nur oben)
    local inReef = now >= testUntil and PlayerInReef()
    if inReef ~= wasInReef then
        if recs.G.spawned then
            local _, _, py = GetUnitRawWorldPosition("player")
            Diag(string.format("%s (Hoehe %.0f)", inReef and "unten im Riff" or "oben", py or -1))
        end
        wasInReef = inReef
    end
    if now >= testUntil then
        if InZone() then n = ScanBosses() end
        if n > 0 then noneSince = nil else noneSince = noneSince or now end
        -- Reset nach Kill/Wipe: nicht im Kampf und seit 10 s keine Guardians mehr sichtbar
        -- (kurz ausser Reichweite oder selbst tot reicht nicht) oder alle wieder auf vollem Leben.
        -- Unten im Riff nie (dort sieht man die Guardians oft nicht).
        if recs.G.spawned and not IsUnitInCombat("player") and not inReef then
            local allFull, happened = true, heartburnCount > 0
            for _, k in ipairs(ORDER) do
                local r = recs[k]
                if r.spawned and not r.dead and r.pct < 99.5 then allFull = false end
                if r.dead or r.runs > 0 then happened = true end
            end
            if (noneSince and now - noneSince > 10) or (n > 0 and allFull and happened) then ResetFight() end
        end
        if RG.testCaption then TestEnd() end
    else
        TestTick(now)
        n = 1
    end
    UpdateRows()

    -- Meldung "Kill the Guardians", einmal pro Kampf, sobald Medium 2 sein Riff gesetzt hat.
    -- Ist man in dem Moment im Riff, kommt sie beim Zurueckkommen nach oben,
    -- aber nur, wenn Large oder Medium 1 dann noch lebt.
    if m2RiffStarted and not killAlertShown and not inReef then
        killAlertShown = true
        local relevant = now < testUntil or (recs.G.spawned and not recs.G.dead) or (recs.M1.spawned and not recs.M1.dead)
        if relevant and (now < testUntil or ShouldAlertMe()) then ShowCenterAlert(ALERT_TEXT, ALERT_SUB, "kill") end
    end

    -- "STOP DAMAGE": Large oder Medium 1 unter stopPct, Medium 2 hat noch kein Riff.
    -- Ping beim ersten Mal, die Meldung bleibt stehen, solange die Bedingung gilt.
    local low
    if not m2RiffStarted and not inReef then
        for _, k in ipairs({ "G", "M1" }) do
            local r = recs[k]
            if r.spawned and not r.dead and r.pct < RG.sv.stopPct and (not low or r.pct < low.pct) then low = r end
        end
    end
    if low then
        local sub = string.format("%s %.0f%% - Medium 2 reef not up yet", LABEL[low.key], low.pct)
        if now < testUntil or ShouldAlertMe() then
            if not stopActive then
                ShowCenterAlert("STOP DAMAGE", sub, "stop", true)
            elseif alertKind == "stop" then
                RG.alertSub:SetText(sub)
                alertUntil = now + 0.5
            end
        end
        stopActive = true
    else
        stopActive = false
    end

    -- Meldung fuer Spieler im Riff (jedes Riff; Warten nur beim Riff von Medium 2):
    -- Large oder Medium 1 lebt -> "WAIT", beide tot oder Riff schon reefWait s offen -> "KILL"
    local reef, lAlive, mAlive
    if reefTestStart and now < reefTestStart + 12 then
        reef = { key = "M2", reefNo = 3, riffStart = reefTestStart + 6 - RG.sv.reefWait }
        lAlive, mAlive = true, true
    else
        reefTestStart = nil
        if now >= testUntil and InZone() then
            local _, px, py, pz = GetUnitRawWorldPosition("player")
            if py and py < PORTAL_Y then
                local bestD, cand = nil, {}
                for _, k in ipairs(ORDER) do
                    local r = recs[k]
                    if r.riffEnd and r.riffEnd > now and r.riffStart then
                        local dd = (r.riffX and px) and ((r.riffX - px) ^ 2 + (r.riffZ - pz) ^ 2) or 0
                        if not bestD or dd < bestD then reef, bestD = r, dd end
                        cand[#cand + 1] = string.format("%s %.0fm", LABEL[k], math.sqrt(dd) / 100)
                    end
                end
                local rk = reef and reef.key or "-"
                if rk ~= lastReefKey and recs.G.spawned then
                    Diag(string.format("Riff-Auswahl: %s (Kandidaten: %s; ich bei %.0f/%.0f/%.0f)",
                        reef and LABEL[rk] or "keins", table.concat(cand, ", "), px or 0, py or 0, pz or 0))
                    lastReefKey = rk
                end
            else
                lastReefKey = nil
            end
        end
        lAlive = recs.G.spawned and not recs.G.dead
        mAlive = recs.M1.spawned and not recs.M1.dead
    end
    if reef and RG.sv.alertMode ~= "off" then
        local age = now - reef.riffStart
        -- Warten nur beim Riff von Medium 2 (Riff 3); das Riff von Medium 1 kann sofort gespielt werden
        local state = (reef.key ~= "M2" or (not lAlive and not mAlive) or age >= RG.sv.reefWait) and "kill" or "wait"
        local text, sub
        if state == "wait" then
            text = string.format("REEF %d: WAIT", reef.reefNo or 0)
            sub = string.format("Large / Medium 1 alive - kill in %ds", math.max(0, math.ceil(RG.sv.reefWait - age)))
        else
            text = string.format("REEF %d: KILL THE HEART", reef.reefNo or 0)
            if reef.key ~= "M2" then sub = ""
            elseif not lAlive and not mAlive then sub = "Large + Medium 1 dead"
            else sub = string.format("Reef open %ds", math.floor(age)) end
        end
        if state ~= reefState then
            Diag(string.format("Riff-Meldung %s: %s, Riff von %s, offen %.0fs, Large %s, Medium 1 %s",
                state, text, LABEL[reef.key] or "?", age,
                lAlive and string.format("lebt %.0f%%", recs.G.pct) or "tot",
                mAlive and string.format("lebt %.0f%%", recs.M1.pct) or "tot"))
            ShowCenterAlert(text, sub, state, true)
        else
            local c = ALERT_COLOR[state]
            RG.alertText:SetText(text)
            RG.alertText:SetColor(c[1], c[2], c[3], 1)
            RG.alertSub:SetText(sub)
            RG.alertWin:SetHidden(false)
        end
        alertKind = "reef"
        alertUntil = now + 0.5
        reefState = state
    else
        if inReef and not reef and recs.G.spawned and reefState ~= "none" then
            local open = {}
            for _, k in ipairs(ORDER) do
                if recs[k].riffEnd and recs[k].riffEnd > now then open[#open + 1] = LABEL[k] end
            end
            Diag("unten, aber kein offenes Riff bekannt (offen: " .. (#open > 0 and table.concat(open, ", ") or "keins") .. ")")
            reefState = "none"
        elseif not inReef then
            reefState = nil
        end
    end

    if alertUntil > 0 and now >= alertUntil then
        alertUntil = 0
        RG.alertWin:SetHidden(true)
    end

    -- Guardian-Fenster erst, wenn die Guardians als Boss da sind (nicht schon beim Betreten des Gebiets)
    local show = n > 0 or recs.G.spawned or now < testUntil or not RG.sv.locked or RG.sv.alwaysShow
    RG.content:SetHidden(not show)

    -- Fenster erster Boss
    local nt = 0
    if now < twinTestUntil then
        nt = 2
        twin.L = { pct = 83, dead = false }
        twin.T = { pct = 77, dead = false }
    elseif InZone() then
        nt = ScanTwins()
    else
        for _, t in ipairs(TWINS) do twin[t.key] = nil end
    end
    UpdateTwinRows()
    local showTwins = nt > 0 or not RG.sv.locked or RG.sv.alwaysShow
    RG.twinContent:SetHidden(not showTwins)
end

local function StartUpdates()
    if updating then return end
    EM:RegisterForUpdate(UPDATE_NS, 100, OnUpdate)
    updating = true
end

local function StopUpdates()
    if not updating then return end
    EM:UnregisterForUpdate(UPDATE_NS)
    updating = false
    RG.content:SetHidden(true)
    RG.twinContent:SetHidden(true)
    RG.acidContent:SetHidden(true)
end

local function AcidTest()
    acidTestStart = Now()
    acid.warned = false
    Print(string.format("Stack-Anzeige: 7 Stacks in 7 s, DODGE + Ping ab %d", RG.sv.dodgeAt))
    StartUpdates()
end

-- Stack-Fenster: Icon mit Stack-Zahl, Restzeit darunter, rechts daneben "DODGE"
local function CreateAcidUI()
    local win = WM:CreateTopLevelWindow("ReefGuardianHelperAcid")
    win:SetDimensions(ACID_ICON + 190, ACID_ICON + 22)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetMovable(not RG.sv.locked)
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, RG.sv.aleft, RG.sv.atop)
    win:SetHandler("OnMoveStop", function(self)
        RG.sv.aleft = self:GetLeft()
        RG.sv.atop = self:GetTop()
    end)

    local content = WM:CreateControl("$(parent)Content", win, CT_CONTROL)
    content:SetAnchorFill(win)

    local edge = WM:CreateControl("$(parent)Edge", content, CT_BACKDROP)
    edge:SetDimensions(ACID_ICON + 4, ACID_ICON + 4)
    edge:SetAnchor(TOPLEFT, content, TOPLEFT, 0, 0)
    edge:SetCenterColor(0, 0, 0, 0.6)
    edge:SetEdgeColor(0, 0, 0, 1)
    edge:SetEdgeTexture("", 2, 2, 2)

    local icon = WM:CreateControl("$(parent)Icon", edge, CT_TEXTURE)
    icon:SetDimensions(ACID_ICON, ACID_ICON)
    icon:SetAnchor(CENTER, edge, CENTER, 0, 0)
    icon:SetTexture(GetAbilityIcon(ID_ACID_VULN))
    icon:SetColor(1, 1, 1, 0.75)
    icon:SetDrawLevel(2)

    local stacks = WM:CreateControl("$(parent)Stacks", edge, CT_LABEL)
    stacks:SetFont("$(BOLD_FONT)|40|soft-shadow-thick")
    stacks:SetAnchor(CENTER, edge, CENTER, 0, 0)
    stacks:SetDrawLevel(3)

    local time = WM:CreateControl("$(parent)Time", content, CT_LABEL)
    time:SetFont("$(BOLD_FONT)|18|soft-shadow-thick")
    time:SetColor(1, 1, 1, 1)
    time:SetAnchor(TOP, edge, BOTTOM, 0, 0)

    local dodge = WM:CreateControl("$(parent)Dodge", content, CT_LABEL)
    dodge:SetFont("$(BOLD_FONT)|48|soft-shadow-thick")
    dodge:SetColor(1, 0.15, 0.1, 1)
    dodge:SetText("DODGE")
    dodge:SetAnchor(LEFT, edge, RIGHT, 10, 0)
    dodge:SetHidden(true)

    local title = WM:CreateControl("$(parent)Title", content, CT_LABEL)
    title:SetFont("ZoFontGameSmall")
    title:SetColor(0.6, 0.85, 1, 1)
    title:SetAnchor(BOTTOMLEFT, edge, TOPLEFT, 0, -2)

    RG.acidWin, RG.acidContent, RG.acidEdge = win, content, edge
    RG.acidStacks, RG.acidTime, RG.acidDodge, RG.acidTitle = stacks, time, dodge, title
    content:SetHidden(true)

    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

-- Fenster erster Boss: zwei Zeilen, Striche bei 80 % und 20 %
local function CreateTwinUI()
    local win = WM:CreateTopLevelWindow("ReefGuardianHelperTwins")
    win:SetDimensions(WIDTH, ROW_H * (#TWINS + 1) + 6)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetMovable(not RG.sv.locked)
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, RG.sv.tleft, RG.sv.ttop)
    win:SetHandler("OnMoveStop", function(self)
        RG.sv.tleft = self:GetLeft()
        RG.sv.ttop = self:GetTop()
    end)

    local content = WM:CreateControl("$(parent)Content", win, CT_CONTROL)
    content:SetAnchorFill(win)

    local bg = WM:CreateControl("$(parent)BG", content, CT_BACKDROP)
    bg:SetAnchorFill(content)
    bg:SetCenterColor(0, 0, 0, 0.5)
    bg:SetEdgeColor(0, 0, 0, 0)

    local title = WM:CreateControl("$(parent)Title", content, CT_LABEL)
    title:SetFont("ZoFontGameBold")
    title:SetColor(0.6, 0.85, 1, 1)
    title:SetAnchor(TOPLEFT, content, TOPLEFT, 6, 2)
    RG.twinTitle = title

    local barW = WIDTH - 8 - NAME_W
    for i, t in ipairs(TWINS) do
        local row = WM:CreateControl("$(parent)Row" .. i, content, CT_CONTROL)
        row:SetDimensions(WIDTH - 8, ROW_H - 4)
        row:SetAnchor(TOPLEFT, content, TOPLEFT, 4, ROW_H * i)

        local name = WM:CreateControl("$(parent)Name", row, CT_LABEL)
        name:SetFont("ZoFontGameSmall")
        name:SetDimensions(NAME_W, ROW_H - 4)
        name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        name:SetAnchor(LEFT, row, LEFT, 2, 0)
        name:SetText(t.label)

        local barBg = WM:CreateControl("$(parent)BarBG", row, CT_BACKDROP)
        barBg:SetAnchor(TOPLEFT, row, TOPLEFT, NAME_W, 0)
        barBg:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 0)
        barBg:SetCenterColor(0.15, 0.15, 0.15, 0.8)
        barBg:SetEdgeColor(0, 0, 0, 1)

        local bar = WM:CreateControl("$(parent)Bar", row, CT_STATUSBAR)
        bar:SetAnchor(TOPLEFT, barBg, TOPLEFT, 1, 1)
        bar:SetAnchor(BOTTOMRIGHT, barBg, BOTTOMRIGHT, -1, -1)
        bar:SetMinMax(0, 1)
        bar:SetDrawLevel(2)

        for m, f in ipairs(TWIN_MARKS) do
            local mark = WM:CreateControl("$(parent)Mark" .. m, row, CT_TEXTURE)
            mark:SetColor(1, 1, 1, 0.7)
            mark:SetDimensions(2, ROW_H - 6)
            mark:SetAnchor(LEFT, barBg, LEFT, math.floor(barW * f), 0)
            mark:SetDrawLevel(3)
        end

        local pct = WM:CreateControl("$(parent)Pct", row, CT_LABEL)
        pct:SetFont("ZoFontGameBold")
        pct:SetAnchor(RIGHT, bar, RIGHT, -4, 0)
        pct:SetDrawLevel(4)

        twinRows[i] = { ctrl = row, bar = bar, pct = pct }
    end

    RG.twinWin = win
    RG.twinContent = content
    content:SetHidden(true)

    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

local function CreateUI()
    local win = WM:CreateTopLevelWindow("ReefGuardianHelperWindow")
    win:SetDimensions(WIDTH, ROW_H * (#ORDER + 1) + 6)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetMovable(not RG.sv.locked)
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, RG.sv.left, RG.sv.top)
    win:SetHandler("OnMoveStop", function(self)
        RG.sv.left = self:GetLeft()
        RG.sv.top = self:GetTop()
    end)

    local content = WM:CreateControl("$(parent)Content", win, CT_CONTROL)
    content:SetAnchorFill(win)

    local bg = WM:CreateControl("$(parent)BG", content, CT_BACKDROP)
    bg:SetAnchorFill(content)
    bg:SetCenterColor(0, 0, 0, 0.5)
    bg:SetEdgeColor(0, 0, 0, 0)

    local title = WM:CreateControl("$(parent)Title", content, CT_LABEL)
    title:SetFont("ZoFontGameBold")
    title:SetColor(0.6, 0.85, 1, 1)
    title:SetAnchor(TOPLEFT, content, TOPLEFT, 6, 2)
    RG.title = title

    local lock = WM:CreateControl("$(parent)Lock", content, CT_LABEL)
    lock:SetFont("ZoFontGameBold")
    lock:SetAnchor(TOPRIGHT, content, TOPRIGHT, -6, 2)
    RG.lock = lock

    -- Szenentext im Testmodus (unter dem Fenster)
    local caption = WM:CreateControl("$(parent)Caption", content, CT_LABEL)
    caption:SetFont("ZoFontGameBold")
    caption:SetColor(1, 0.85, 0.3, 1)
    caption:SetAnchor(TOPLEFT, content, BOTTOMLEFT, 4, 4)
    caption:SetHidden(true)
    RG.caption = caption

    local barW = WIDTH - 8 - NAME_W - 2 - (SQ + 4)
    for i = 1, #ORDER do
        local row = WM:CreateControl("$(parent)Row" .. i, content, CT_CONTROL)
        row:SetDimensions(WIDTH - 8, ROW_H - 4)
        row:SetAnchor(TOPLEFT, content, TOPLEFT, 4, ROW_H * i)

        local name = WM:CreateControl("$(parent)Name", row, CT_LABEL)
        name:SetFont("ZoFontGameSmall")
        name:SetDimensions(NAME_W, ROW_H - 4)
        name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        name:SetAnchor(LEFT, row, LEFT, 2, 0)

        local barBg = WM:CreateControl("$(parent)BarBG", row, CT_BACKDROP)
        barBg:SetAnchor(TOPLEFT, row, TOPLEFT, NAME_W, 0)
        barBg:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -(SQ + 4), 0)
        barBg:SetCenterColor(0.15, 0.15, 0.15, 0.8)
        barBg:SetEdgeColor(0, 0, 0, 1)

        -- Riff-Quadrat rechts neben dem Balken (leert sich von oben nach unten)
        local sq = WM:CreateControl("$(parent)Sq", row, CT_BACKDROP)
        sq:SetDimensions(SQ, SQ)
        sq:SetAnchor(RIGHT, row, RIGHT, 0, 0)
        sq:SetCenterColor(0.15, 0.15, 0.15, 0.8)
        sq:SetEdgeColor(0, 0, 0, 1)

        local sqFill = WM:CreateControl("$(parent)SqFill", sq, CT_STATUSBAR)
        sqFill:SetAnchor(TOPLEFT, sq, TOPLEFT, 1, 1)
        sqFill:SetAnchor(BOTTOMRIGHT, sq, BOTTOMRIGHT, -1, -1)
        sqFill:SetOrientation(ORIENTATION_VERTICAL)
        sqFill:SetMinMax(0, 1)
        sqFill:SetValue(0)
        sqFill:SetDrawLevel(2)

        local sqText = WM:CreateControl("$(parent)SqText", sq, CT_LABEL)
        sqText:SetFont("ZoFontGameSmall")
        sqText:SetAnchor(CENTER, sq, CENTER, 0, 0)
        sqText:SetDrawLevel(4)

        local bar = WM:CreateControl("$(parent)Bar", row, CT_STATUSBAR)
        bar:SetAnchor(TOPLEFT, barBg, TOPLEFT, 1, 1)
        bar:SetAnchor(BOTTOMRIGHT, barBg, BOTTOMRIGHT, -1, -1)
        bar:SetMinMax(0, 1)
        bar:SetDrawLevel(2)

        -- Markierung bei 80 %
        local mark = WM:CreateControl("$(parent)Mark80", row, CT_TEXTURE)
        mark:SetColor(1, 1, 1, 0.7)
        mark:SetDimensions(2, ROW_H - 6)
        mark:SetAnchor(LEFT, barBg, LEFT, math.floor(barW * 0.8), 0)
        mark:SetDrawLevel(3)

        local status = WM:CreateControl("$(parent)Status", row, CT_LABEL)
        status:SetFont("ZoFontGameSmall")
        status:SetAnchor(LEFT, bar, LEFT, 4, 0)
        status:SetDrawLevel(4)

        local pct = WM:CreateControl("$(parent)Pct", row, CT_LABEL)
        pct:SetFont("ZoFontGameBold")
        pct:SetAnchor(RIGHT, bar, RIGHT, -4, 0)
        pct:SetDrawLevel(4)

        rows[i] = { ctrl = row, name = name, bar = bar, status = status, pct = pct,
                    sq = sq, sqFill = sqFill, sqText = sqText }
    end

    RG.win = win
    RG.content = content
    content:SetHidden(true)

    -- Grosse Meldung in der Bildschirmmitte
    local aw = WM:CreateTopLevelWindow("ReefGuardianHelperAlert")
    aw:SetDimensions(900, 120)
    aw:SetAnchor(CENTER, GuiRoot, CENTER, 0, -180)
    aw:SetMouseEnabled(false)
    aw:SetHidden(true)
    local at = WM:CreateControl("$(parent)Text", aw, CT_LABEL)
    at:SetFont("$(BOLD_FONT)|52|soft-shadow-thick")
    at:SetColor(1, 0.45, 0.1, 1)
    at:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    at:SetAnchor(TOP, aw, TOP, 0, 0)
    local as = WM:CreateControl("$(parent)Sub", aw, CT_LABEL)
    as:SetFont("$(BOLD_FONT)|26|soft-shadow-thick")
    as:SetColor(1, 0.85, 0.5, 1)
    as:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    as:SetAnchor(TOP, at, BOTTOM, 0, 4)
    RG.alertWin, RG.alertText, RG.alertSub = aw, at, as

    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

local function ApplyLock()
    RG.win:SetMovable(not RG.sv.locked)
    RG.title:SetText(RG.sv.locked and "Reef Guardian" or "Reef Guardian (verschiebbar)")
    RG.twinWin:SetMovable(not RG.sv.locked)
    RG.twinTitle:SetText(RG.sv.locked and "Lylanar & Turlassil" or "Lylanar & Turlassil (verschiebbar)")
    RG.acidWin:SetMovable(not RG.sv.locked)
    RG.acidTitle:SetText(RG.sv.locked and "" or "Acid Stacks (verschiebbar)")
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- Effekte auf Boss-Tags liefern unitTag + unitId -> Zuordnung fuer Combat-Events
-- und die Riff-Effekte direkt am Guardian (Heartburn / Vulnerability)
local function OnBossEffect(_, changeType, _, _, unitTag, _, endTime, _, _, _, _, _, _, _, unitId, abilityId)
    if not unitTag or unitTag == "" then return end
    if unitId and unitId ~= 0 then
        unitIdToTag[unitId] = unitTag
        local k = tagToKey[unitTag]
        if k then SetUnitId(k, unitId) end
    end
    if abilityId ~= ID_EFF_RIFF and abilityId ~= ID_EFF_VULN then return end
    local k = tagToKey[unitTag]
    if not k then return end
    local r = recs[k]
    local gone = changeType == EFFECT_RESULT_FADED
    if abilityId == ID_EFF_RIFF then
        if gone then
            if r.riffEnd then Diag(string.format("Riff %d von %s zu", r.reefNo or 0, LABEL[k])) end
            r.riffEnd = nil
        else
            if not r.riffEnd then
                NewReef(r, Now())
                Diag(string.format("Riff %d von %s (Effekt)", r.reefNo or 0, LABEL[k]))
            end
            r.riffEnd = (endTime and endTime > Now()) and endTime or (Now() + RIFF_MAX)
            r.riffAt = r.riffAt or Now()
            r.runs = math.max(r.runs, 1)
            if k == "M2" then m2RiffStarted = true end
        end
    else
        r.vulnEnd = (not gone and endTime and endTime > Now()) and endTime or nil
    end
    if debugMode then
        Print(string.format("%s: %s %s", LABEL[k], abilityId == ID_EFF_RIFF and "Riff" or "Vulnerability",
            gone and "weg" or string.format("%.0fs", (endTime or 0) - Now())))
    end
end

local lastEvent = {}
-- Ergebnis und isError filtert ESO bereits ueber die Event-Filter (RegisterFightEvents)
local function OnCombat(_, result, _, _, _, _, sourceName, _, _, _, hitValue, _, _, _, sourceUnitId, _, abilityId)
    local now = Now()
    -- Doppelte Events (BEGIN + GAINED) zusammenfassen
    local dk = abilityId .. ":" .. tostring(sourceUnitId)
    if lastEvent[dk] and now - lastEvent[dk] < 1.0 then return end
    lastEvent[dk] = now

    local r = RecByUnitId(sourceUnitId)
    if debugMode then
        Print(string.format("%s (%d) res=%d hit=%d src=%s id=%d -> %s",
            GetAbilityName(abilityId), abilityId, result, hitValue or 0,
            zo_strformat("<<1>>", sourceName), sourceUnitId, r and LABEL[r.key] or "?"))
    end

    if abilityId == ID_HEARTBURN then
        heartburnCount = heartburnCount + 1
        if r then
            r.riffAt = now
            r.runs = math.max(r.runs, 1)
            -- Rueckfall, falls der Riff-Effekt am Guardian nicht ankommt
            if not r.riffEnd then
                NewReef(r, now)
                r.riffEnd = now + RIFF_MAX
                Diag(string.format("Riff %d von %s (Cast)", r.reefNo or 0, LABEL[r.key]))
            end
            if r.key == "M2" then m2RiffStarted = true end
        else
            Diag(string.format("Heartburn %d ohne Zuordnung (unitId %d)", heartburnCount, sourceUnitId or 0))
        end
        if not r and heartburnCount >= 3 then
            -- Rueckfall ohne Zuordnung: 3. Riff ist in der Praxis Mittel-2
            m2RiffStarted = true
        end
        return
    end
    if not r then return end

    if abilityId == ID_CHARGE then
        -- neuer Lauf, wenn der letzte Charge laenger her ist (2. Charge = Ankunft)
        if not r.runStart or now - r.runStart > 13 then
            r.runStart = now
            r.riffAt = nil
            r.runs = r.runs + 1
        end
    elseif abilityId == ID_ACIDREFLUX then
        local dur = (hitValue and hitValue > 1000 and hitValue < 20000) and hitValue / 1000 or 12
        r.arEnd = now + dur
    elseif abilityId == ID_REPLICATION then
        r.replEnd = now + 2.5
    end
end

-- Tod eines Guardians ueber das Kampf-Event (kommt auch, wenn man unten im Riff die Boss-Tags nicht sieht)
local function OnGuardianDied(_, result, _, _, _, _, _, _, _, _, _, _, _, _, _, targetUnitId)
    local r = RecByUnitId(targetUnitId)
    if r and r.spawned and not r.dead then
        r.dead, r.hp, r.pct = true, 0, 0
        Diag(LABEL[r.key] .. " tot (Todes-Event)")
    end
end

-- Pro Faehigkeit und Ergebnis eine Registrierung, damit ESO Faehigkeit, Ergebnis und Fehler filtert
local TRACKED_RESULTS = { ACTION_RESULT_BEGIN, ACTION_RESULT_EFFECT_GAINED, ACTION_RESULT_EFFECT_GAINED_DURATION }
local DEATH_RESULTS = { ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP }

local function RegisterFightEvents(on)
    for _, id in ipairs(TRACKED) do
        for _, res in ipairs(TRACKED_RESULTS) do
            local ns = RG.name .. "_ce_" .. id .. "_" .. res
            if on then
                EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, OnCombat)
                EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT,
                    REGISTER_FILTER_ABILITY_ID, id,
                    REGISTER_FILTER_COMBAT_RESULT, res,
                    REGISTER_FILTER_IS_ERROR, false)
            else
                EM:UnregisterForEvent(ns, EVENT_COMBAT_EVENT)
            end
        end
    end
    for _, res in ipairs(DEATH_RESULTS) do
        local dns = RG.name .. "_died_" .. res
        if on then
            EM:RegisterForEvent(dns, EVENT_COMBAT_EVENT, OnGuardianDied)
            EM:AddFilterForEvent(dns, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_COMBAT_RESULT, res,
                REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_NONE,
                REGISTER_FILTER_IS_ERROR, false)
        else
            EM:UnregisterForEvent(dns, EVENT_COMBAT_EVENT)
        end
    end
    local ns = RG.name .. "_bosseff"
    if on then
        EM:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, OnBossEffect)
        EM:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    else
        EM:UnregisterForEvent(ns, EVENT_EFFECT_CHANGED)
    end
    local ans = RG.name .. "_acid"
    if on then
        EM:RegisterForEvent(ans, EVENT_EFFECT_CHANGED, OnAcidEffect)
        EM:AddFilterForEvent(ans, EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_ABILITY_ID, ID_ACID_VULN,
            REGISTER_FILTER_UNIT_TAG, "player")
    else
        EM:UnregisterForEvent(ans, EVENT_EFFECT_CHANGED)
        acid.stacks, acid.endTime = 0, 0
    end
end

local function OnPlayerActivated()
    if InZone() or RG.sv.alwaysShow then
        RegisterFightEvents(true)
        StartUpdates()
    else
        RegisterFightEvents(false)
        StopUpdates()
    end
end

---------------------------------------------------------------------------
-- Testanzeige
---------------------------------------------------------------------------
-- Szenen nach eurer Taktik. Fehlender Guardian = noch nicht gespawnt ("Soon").
-- st: run = rennt, riff = Riff gerade gesetzt, ar = kotzt, repl = repliziert, dead = tot
-- runs = Anzahl bisheriger Laeufe (Stern hinter dem Namen), free = Toetungssperre aufgehoben
-- rf = Riff noch offen (s), vu = Vulnerability nach Zerstoerung (s)
local SCENES = {
    { cap = "Large charges to Reef 1",
      G = { 99, st = "run", t = 0.5 } },
    { cap = "Reef 1 placed, Medium 1 Acid Reflux",
      G = { 96, runs = 1, st = "riff", rf = 57 }, M1 = { 93, st = "ar", t = 9 } },
    { cap = "Large + Medium 1 < 80 %: Replication",
      G = { 78, runs = 1, st = "repl" }, M1 = { 76, st = "repl" } },
    { cap = "Medium 1 charges to Reef 2, Medium 2 + Small 1 spawn",
      G = { 70, runs = 1 }, M1 = { 60, st = "run", t = 1 }, M2 = { 100 }, K1 = { 100 } },
    { cap = "Move to Reef 2",
      G = { 58, runs = 1 }, M1 = { 57, runs = 1, st = "riff", rf = 59 }, M2 = { 97, st = "ar", t = 10 }, K1 = { 95, st = "ar", t = 7 } },
    { cap = "Medium 2 close to 80 % (orange)",
      G = { 36, runs = 1 }, M1 = { 54, runs = 1, rf = 50 }, M2 = { 82 }, K1 = { 93 } },
    { cap = "Medium 2 charges to Reef 3 - DON'T KILL",
      G = { 20, runs = 1 }, M1 = { 50, runs = 1, rf = 46 }, M2 = { 72, st = "run", t = 2 }, K1 = { 92 } },
    { cap = "Large < 10 %, Medium 2 still charging -> STOP DAMAGE",
      G = { 8, runs = 1 }, M1 = { 44, runs = 1, rf = 42 }, M2 = { 71, st = "run", t = 5 }, K1 = { 92 } },
    { cap = "Reef 3 placed -> KILL THE GUARDIANS (Ping)",
      G = { 5, runs = 1 }, M1 = { 38, runs = 1, rf = 39 }, M2 = { 70, runs = 1, st = "riff", rf = 59 }, K1 = { 91 }, free = true },
    { cap = "Large + Medium 1 dead -> move to Reef 3 + ults",
      G = { 0, runs = 1, st = "dead" }, M1 = { 0, runs = 1, st = "dead" }, M2 = { 64, runs = 1, rf = 48 }, K1 = { 88, st = "ar", t = 8 }, free = true },
    { cap = "Reef 3 < 25 s (yellow) - Medium 2 can't replicate while his reef is up",
      G = { 0, runs = 1, st = "dead" }, M1 = { 0, runs = 1, st = "dead" }, M2 = { 55, runs = 1, rf = 24 }, K1 = { 84 }, free = true },
    { cap = "Reef 3 down -> Medium 2 vulnerable 10 s (green)",
      G = { 0, runs = 1, st = "dead" }, M1 = { 0, runs = 1, st = "dead" }, M2 = { 30, runs = 1, vu = 8 }, K1 = { 82 }, free = true },
    { cap = "Vulnerability over -> Medium 2 replicates Small 2",
      G = { 0, runs = 1, st = "dead" }, M1 = { 0, runs = 1, st = "dead" }, M2 = { 22, runs = 1, st = "repl" }, K1 = { 81 }, free = true },
    { cap = "Small 1 < 80 % -> charges to Reef 4",
      G = { 0, runs = 1, st = "dead" }, M1 = { 0, runs = 1, st = "dead" }, M2 = { 0, runs = 1, st = "dead" }, K1 = { 77, st = "run", t = 1 }, K2 = { 84 }, free = true },
    { cap = "Small 2 < 80 % -> charges to Reef 5",
      G = { 0, runs = 1, st = "dead" }, M1 = { 0, runs = 1, st = "dead" }, M2 = { 0, runs = 1, st = "dead" }, K1 = { 40, runs = 1, rf = 56 }, K2 = { 76, st = "run", t = 3 }, free = true },
}
local SCENE_DUR = 4
local testStart, testScene, testFixed = 0, 0, nil

local function ApplyScene(i)
    local s = SCENES[i]
    ResetFight()
    local now = Now()
    for _, k in ipairs(ORDER) do
        local spec = s[k]
        if spec then
            local r = recs[k]
            r.spawned, r.pct, r.runs = true, spec[1], spec.runs or 0
            if spec.st == "run" then r.runStart = now - (spec.t or 0); r.runs = r.runs + 1
            elseif spec.st == "riff" then r.riffAt = now
            elseif spec.st == "ar" then r.arEnd = now + (spec.t or 8)
            elseif spec.st == "repl" then r.replEnd = now + SCENE_DUR
            elseif spec.st == "dead" then r.dead = true end
            if spec.rf then r.riffEnd = now + spec.rf end
            if spec.vu then r.vulnEnd = now + spec.vu end
        end
    end
    m2RiffStarted = s.free or false
    -- Meldung nur beim Wechsel von "gesperrt" zu "frei" (Szene 8), nicht in jeder freien Szene
    killAlertShown = (s.free and i > 1 and SCENES[i - 1].free) and true or false
    testScene = i
    RG.testCaption = string.format("Test %d/%d: %s", i, #SCENES, s.cap)
end

local function Test(arg)
    local n = tonumber(arg)
    local now = Now()
    if arg == "reef" then
        reefTestStart = now
        Print(string.format("Riff-Meldung: 6 s WAIT, dann KILL (Wartezeit jetzt %d s)", RG.sv.reefWait))
        StartUpdates()
        return
    end
    if arg == "acid" then
        AcidTest()
        return
    end
    if arg == "twins" then
        twinTestUntil = now + 20
        Print("Fenster erster Boss fuer 20 s (Beispielwerte)")
        StartUpdates()
        return
    end
    if n and SCENES[n] then
        testFixed = n
        testUntil = now + 20
        ApplyScene(n)
        Print(string.format("Szene %d fuer 20 s: %s", n, SCENES[n].cap))
    else
        testFixed = nil
        testStart = now
        testUntil = now + #SCENES * SCENE_DUR
        ApplyScene(1)
        Print(string.format("Testablauf: %d Szenen a %d s (/rgh test <1-%d> fuer eine einzelne)", #SCENES, SCENE_DUR, #SCENES))
    end
    StartUpdates()
end

TestTick = function(now)
    if testFixed then return end
    local i = math.min(#SCENES, math.floor((now - testStart) / SCENE_DUR) + 1)
    if i ~= testScene then ApplyScene(i) end
end

TestEnd = function()
    RG.testCaption = nil
    testScene, testFixed = 0, nil
    ResetFight()
    ApplyLock()
    RG.caption:SetHidden(true)
end

---------------------------------------------------------------------------
-- Slash-Commands
---------------------------------------------------------------------------
local function Help()
    Print("Version " .. RG.version .. " - Befehle:")
    d("  /rgh unlock | lock  - Fenster verschieben / fixieren")
    d("  /rgh test           - Testablauf: alle Szenen nach unserer Taktik (je 4 s)")
    d("  /rgh test <nr>      - eine Szene 20 s stehen lassen (1-" .. #SCENES .. ")")
    d("  /rgh test twins     - Fenster erster Boss (Lylanar / Turlassil) 20 s anzeigen")
    d("  /rgh test reef      - Meldung fuer Spieler im Riff (WAIT, dann KILL) anzeigen")
    d("  /rgh reefwait <s>   - im Riff von Medium 2 spaetestens nach so vielen s 'KILL' (jetzt: " .. RG.sv.reefWait .. " s)")
    d("  /rgh killlock       - Toetungssperre-Anzeige an/aus")
    d("  /rgh alert all|dd|off - Meldungen STOP DAMAGE / KILL fuer alle / nur DDs / aus (jetzt: " .. RG.sv.alertMode .. ")")
    d("  /rgh alert test     - beide Meldungen nacheinander anzeigen")
    d("  /rgh stop <pct>     - Schwelle fuer 'STOP DAMAGE' (jetzt: " .. RG.sv.stopPct .. " %)")
    d("  /rgh acid <n>       - Acid-Stacks: DODGE + Ping ab n Stacks (jetzt: " .. RG.sv.dodgeAt .. "); on|off|sound|test")
    d("  /rgh always       - Fenster ueberall anzeigen an/aus (sonst nur in Dreadsail Reef)")
    d("  /rgh debug          - erkannte Casts und Zuordnungen im Chat loggen")
    d("  /rgh reset          - Position zuruecksetzen")
    d("  /rgh diag           - Diagnose-Protokoll (Riff-Meldungen), /rgh diag clear zum Leeren")
end

-- Gemeinsam fuer Befehle und Einstellungsfenster
local function SetLocked(v)
    RG.sv.locked = v
    ApplyLock()
    if v then OnPlayerActivated() else StartUpdates() end
end

local function ResetPositions()
    RG.sv.left, RG.sv.top = defaults.left, defaults.top
    RG.win:ClearAnchors()
    RG.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, RG.sv.left, RG.sv.top)
    RG.sv.tleft, RG.sv.ttop = defaults.tleft, defaults.ttop
    RG.twinWin:ClearAnchors()
    RG.twinWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, RG.sv.tleft, RG.sv.ttop)
    RG.sv.aleft, RG.sv.atop = defaults.aleft, defaults.atop
    RG.acidWin:ClearAnchors()
    RG.acidWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, RG.sv.aleft, RG.sv.atop)
end

local function AlertTest()
    ShowCenterAlert("STOP DAMAGE", "Large 8% - Medium 2 reef not up yet", "stop")
    zo_callLater(function() ShowCenterAlert(ALERT_TEXT, ALERT_SUB, "kill") end, 3500)
    StartUpdates()
end

---------------------------------------------------------------------------
-- Einstellungsfenster (ESO > Einstellungen > Erweiterungen), nur wenn LibAddonMenu-2.0 da ist.
-- Ohne die Bibliothek funktioniert alles weiter ueber /rgh.
---------------------------------------------------------------------------
local function CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local id = RG.name .. "Options"
    LAM:RegisterAddonPanel(id, {
        type = "panel",
        name = "Reef Guardian Helper",
        displayName = "Reef Guardian Helper",
        author = "Ratpack X",
        version = RG.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })
    local half = "half"
    LAM:RegisterOptionControls(id, {
        { type = "description", text = "Dreadsail Reef (hard mode). All settings are also available as /rgh commands." },

        { type = "header", name = "Windows" },
        { type = "checkbox", name = "Lock windows", tooltip = "Unlock to drag both windows.",
          getFunc = function() return RG.sv.locked end, setFunc = SetLocked, default = defaults.locked },
        { type = "checkbox", name = "Show everywhere", tooltip = "Otherwise the windows are only shown in Dreadsail Reef.",
          getFunc = function() return RG.sv.alwaysShow end,
          setFunc = function(v) RG.sv.alwaysShow = v; OnPlayerActivated() end, default = defaults.alwaysShow },
        { type = "checkbox", name = "Show kill lock", tooltip = "DON'T KILL / KILL OK in the guardian window.",
          getFunc = function() return RG.sv.showKillLock end,
          setFunc = function(v) RG.sv.showKillLock = v end, default = defaults.showKillLock },
        { type = "button", name = "Reset window positions", func = ResetPositions, width = half },

        { type = "header", name = "Center alerts" },
        { type = "dropdown", name = "Who sees the alerts", tooltip = "STOP DAMAGE, KILL THE GUARDIANS and the reef WAIT / KILL alert.",
          choices = { "Everyone", "DDs only", "Off" }, choicesValues = { "all", "dd", "off" },
          getFunc = function() return RG.sv.alertMode end,
          setFunc = function(v) RG.sv.alertMode = v end, default = defaults.alertMode },
        { type = "slider", name = "STOP DAMAGE below (%)", tooltip = "Large or Medium 1 health while Medium 2 has no reef yet.",
          min = 1, max = 50, step = 1,
          getFunc = function() return RG.sv.stopPct end,
          setFunc = function(v) RG.sv.stopPct = v end, default = defaults.stopPct },
        { type = "slider", name = "Reef of Medium 2: KILL after (s)", tooltip = "WAIT while Large or Medium 1 is alive, KILL at the latest after this many seconds.",
          min = 0, max = 60, step = 1,
          getFunc = function() return RG.sv.reefWait end,
          setFunc = function(v) RG.sv.reefWait = v end, default = defaults.reefWait },

        { type = "header", name = "Acid stacks (Acidic Vulnerability)" },
        { type = "description", text = "Your stacks from the acid pools. At the threshold: DODGE + ping." },
        { type = "checkbox", name = "Show acid stacks",
          getFunc = function() return RG.sv.acidShow end,
          setFunc = function(v) RG.sv.acidShow = v end, default = defaults.acidShow },
        { type = "slider", name = "DODGE from stacks", min = 1, max = 12, step = 1,
          getFunc = function() return RG.sv.dodgeAt end,
          setFunc = function(v) RG.sv.dodgeAt = v end, default = defaults.dodgeAt },
        { type = "checkbox", name = "Ping sound",
          getFunc = function() return RG.sv.acidSound end,
          setFunc = function(v) RG.sv.acidSound = v end, default = defaults.acidSound },
        { type = "button", name = "Test acid stacks", func = AcidTest, width = half },

        { type = "header", name = "Test" },
        { type = "description", text = "Close the settings to watch the test, it runs on the HUD." },
        { type = "button", name = "Guardian scenes", func = function() Test() end, width = half },
        { type = "button", name = "First boss window", func = function() Test("twins") end, width = half },
        { type = "button", name = "Reef alert", func = function() Test("reef") end, width = half },
        { type = "button", name = "Center alerts", func = AlertTest, width = half },

        { type = "header", name = "Debug" },
        { type = "checkbox", name = "Debug output in chat", tooltip = "Detected casts, guardian assignments, tag changes. Not saved.",
          getFunc = function() return debugMode end,
          setFunc = function(v) debugMode = v end, default = false },
    })
end

local function OnSlash(args)
    local cmd, arg = zo_strsplit(" ", zo_strlower(args or ""))
    if cmd == "unlock" then
        SetLocked(false)
    elseif cmd == "lock" then
        SetLocked(true)
    elseif cmd == "test" then
        Test(arg)
    elseif cmd == "killlock" then
        RG.sv.showKillLock = not RG.sv.showKillLock
        Print("Toetungssperre anzeigen: " .. tostring(RG.sv.showKillLock))
    elseif cmd == "stop" then
        local v = tonumber(arg)
        if v and v > 0 and v < 100 then
            RG.sv.stopPct = v
            Print(string.format("'STOP DAMAGE' unter %d %% (Large / Medium 1, solange Medium 2 kein Riff hat)", v))
        else
            Print("Schwelle jetzt: " .. RG.sv.stopPct .. " %  (z.B. /rgh stop 10)")
        end
    elseif cmd == "reefwait" then
        local v = tonumber(arg)
        if v and v >= 0 and v <= 60 then
            RG.sv.reefWait = v
            Print(string.format("Im Riff von Medium 2: 'WAIT' solange Large oder Medium 1 lebt, spaetestens nach %d s 'KILL'", v))
        else
            Print("Wartezeit jetzt: " .. RG.sv.reefWait .. " s  (0-60, z.B. /rgh reefwait 35)")
        end
    elseif cmd == "alert" then
        if arg == "dd" or arg == "all" or arg == "off" then
            RG.sv.alertMode = arg
            Print("Meldung 'Kill the Guardians': " .. ({ dd = "nur DDs", all = "alle", off = "aus" })[arg])
        elseif arg == "test" then
            AlertTest()
        else
            Print("Meldung 'Kill the Guardians' jetzt: " .. RG.sv.alertMode .. "  (/rgh alert dd | all | off | test)")
        end
    elseif cmd == "acid" then
        local v = tonumber(arg)
        if arg == "test" then
            AcidTest()
        elseif arg == "on" or arg == "off" then
            RG.sv.acidShow = (arg == "on")
            Print("Acid-Stacks anzeigen: " .. tostring(RG.sv.acidShow))
        elseif arg == "sound" then
            RG.sv.acidSound = not RG.sv.acidSound
            Print("Acid-Ping: " .. tostring(RG.sv.acidSound))
        elseif v and v >= 1 and v <= 12 then
            RG.sv.dodgeAt = v
            Print(string.format("DODGE + Ping ab %d Stacks", v))
        else
            Print(string.format("Acid-Stacks: %s, DODGE ab %d, Ping %s  (/rgh acid on|off|<1-12>|sound|test)",
                RG.sv.acidShow and "an" or "aus", RG.sv.dodgeAt, RG.sv.acidSound and "an" or "aus"))
        end
    elseif cmd == "always" then
        RG.sv.alwaysShow = not RG.sv.alwaysShow
        Print("Ueberall anzeigen: " .. tostring(RG.sv.alwaysShow))
        OnPlayerActivated()
    elseif cmd == "debug" then
        debugMode = not debugMode
        Print("Debug " .. (debugMode and "an" or "aus"))
    elseif cmd == "reset" then
        ResetPositions()
    elseif cmd == "diag" then
        if arg == "clear" then
            RG.sv.diag = {}
            Print("Diagnose-Protokoll geleert")
        else
            Print(string.format("Diagnose-Protokoll: %d Zeilen in SavedVariables\\ReefGuardianHelper.lua (wird beim Ausloggen / /reloadui geschrieben). /rgh diag clear = leeren",
                type(RG.sv.diag) == "table" and #RG.sv.diag or 0))
        end
    else
        Help()
    end
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
local function OnAddOnLoaded(_, addonName)
    if addonName ~= RG.name then return end
    EM:UnregisterForEvent(RG.name, EVENT_ADD_ON_LOADED)

    RG.sv = ZO_SavedVars:NewAccountWide("ReefGuardianHelper_SV", 1, nil, defaults)
    -- 1.0.1: Standard fuer Meldungen von "dd" auf "all" geaendert; alte gespeicherte Werte einmalig umstellen
    if not RG.sv.alertDefaultV2 then
        if RG.sv.alertMode == "dd" then RG.sv.alertMode = "all" end
        RG.sv.alertDefaultV2 = true
    end
    -- 1.2.0: Gruppenfenster entfernt, alte Einstellungen aufraeumen
    for _, k in ipairs({ "gleft", "gtop", "showGroup", "staticWarn", "staticDanger", "acidWarn", "acidDanger", "selfWarn", "maskWearers" }) do
        RG.sv[k] = nil
    end
    ResetFight()
    CreateUI()
    CreateTwinUI()
    CreateAcidUI()
    CreateSettings()

    ApplyLock()

    EM:RegisterForEvent(RG.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    SLASH_COMMANDS["/rgh"] = OnSlash
end

EM:RegisterForEvent(RG.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
