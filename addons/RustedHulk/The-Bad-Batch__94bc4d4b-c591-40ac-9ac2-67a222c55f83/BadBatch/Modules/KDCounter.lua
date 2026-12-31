--[[
    War Analytics (was K:D Counter until 1.2.1)
    Part of "The Bad Batch" PvP suite for The Elder Scrolls Online (PS5 / console), by RustedHulk.

    One panel on screen:
      * WAR list: every keep, outpost, town, resource and Imperial City
        district that is under attack right now, from any alliance. Each row:
        the game's own map icon (in the owner's colour), the name, how many
        siege weapons each alliance has on it (fixed AD / EP / DC columns)
        and how long it has been under attack. Rows are tinted in the owner's
        colour; attacks that just ended stay faded for a minute.
      * Score line: campaign score per alliance and time to the next score.
      * Team K:D: swords + kills, skull + deaths, ratio. FPS and PING under it.
    Reset the K:D from the Bad Batch menu (press twice to confirm).

    War data (esoui source, Dec 2026): GetNumKeeps / GetKeepKeysByIndex,
    GetKeepUnderAttack, GetKeepAlliance, GetKeepType, GetKeepResourceType,
    GetNumSieges(keepId, bgContext, alliance) work for the whole map (the
    world map uses them). The game has NO capture countdown. The flag capture
    meter (EVENT_CAPTURE_AREA_STATUS) only reaches us while YOU stand at the
    flags, so the row then fills with the attacker's progress. Elsewhere the
    time shown is how long the place has been under attack since we saw it.

    What the game lets add-ons see (Dec 2026, not yet confirmed in game):
      * Deaths: EVENT_UNIT_DEATH_STATE_CHANGED fires for you and for every
        group member, so group deaths are counted reliably.
      * Kills: EVENT_COMBAT_EVENT only gives full detail when YOU are the
        source or target, so a groupmate's killing blow on someone else is
        not visible there. Kills come from the Cyrodiil kill feed event
        (EVENT_PVP_KILL_FEED_DEATH), which names the killer and the victim by
        @account name. We count a kill when the killer is in your group.
        GUESS: how complete the kill feed is (range, settings) is unknown
        until tested; the Info footer shows how many feed events were seen.
      * A "kill" is a killing blow by someone in the group, not an assist.

    Lines marked "GUESS:" are not confirmed in game yet.
]]

local ADDON_NAME = "BadBatch_KDCounter"

KDCounter = KDCounter or {}
local KD = KDCounter

KD.name        = ADDON_NAME
KD.displayName = "War Analytics"
KD.version     = "1.8.7"

local SV_VERSION = 1

local TEX_ICON   = "BadBatch/textures/bb_kd.dds"
local TEX_SKULL  = "BadBatch/textures/bb_skull.dds"   -- 1.2.1: deaths (RustedHulk)
local TEX_WHITE  = "BadBatch/textures/bb_white.dds"
local TEX_CIRCLE = "BadBatch/textures/bb_circle.dds"

local DEDUPE_SECONDS = 4   -- one death can arrive from two events (death state + kill feed)
local POP_SECONDS    = 2
local CONFIRM_MS     = 3000

KD.defaults = {
    enabled   = true,
    countMode = "group",   -- 1.2.1: always "group" (Team K:D only, RustedHulk)
    autoReset = "never",   -- "never", "leave" (leaving Cyrodiil / Imperial City) or "login"
    pops      = true,      -- "+1 KILL" / "+1 DEATH" under the chip
    pvpOnly   = true,      -- count and show only in Cyrodiil, Imperial City and battlegrounds
    align     = "left",   -- which panel edge sits at the position: "left", "center" or "right"
    posX      = 1,         -- % of screen width: where the aligned edge (or centre) sits
    posY      = 24,        -- % of screen height: top of the panel
    scale     = 100,       -- %
    showPerf  = true,      -- FPS and PING line under the K:D

    -- 1.2.1 War Analytics
    warOn         = true,  -- the war list
    showKeeps     = true,
    showOutposts  = true,
    showTowns     = true,
    showResources = true,
    showDistricts = true,  -- Imperial City districts
    rows          = 6,     -- 4, 6 or 8
    showScore     = true,  -- campaign score line
    keepEnded     = true,  -- attacks that just ended stay faded for a minute
    showTitle     = true,  -- 1.4.3: the "WAR" heading (RustedHulk)
    showScrolls   = true,  -- 1.4.3: SCROLLS section
    showHammer    = true,  -- 1.8.6: Volendrung row in the same section
    showKD        = true,
    showAP        = true,  -- 1.7.5: AP earned, right half of the K:D row (RustedHulk)
    width         = 100,   -- 1.3.3: % of the normal panel width (longer names fit)
    kdAnchor      = true,  -- 1.3.1: K:D stays put, the war list grows upward (RustedHulk)
    warLayout     = 0,     -- 2 once the 1.2.9 panel position (left side) has been applied

    -- The counts live in saved variables so a reload or crash doesn't wipe them.
    kills     = 0,
    deaths    = 0,
    myKills   = 0,
    myDeaths  = 0,
    since     = 0,         -- GetTimeStamp() of the last reset (0 = never)
    ap        = 0,         -- 1.7.5: Alliance Points earned since the last reset
}

-- Alignment of the two pills (chip and FPS / ping line). The point is the
-- spot on the counter that sits at Horizontal / Vertical position.
local ALIGN = {
    left   = { name = "Left",   top = TOPLEFT,  bottom = BOTTOMLEFT },
    center = { name = "Center", top = TOP,      bottom = BOTTOM },
    right  = { name = "Right",  top = TOPRIGHT, bottom = BOTTOMRIGHT },
}
local ALIGN_ORDER = { "left", "center", "right" }

-- rustedhulk.com colours, same as the menu.
local function Hex(hex, a)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, a or 1 }
end
local C_BG    = Hex("0B0706", 0.82)
local C_BG_SOLID = Hex("0B0706")
local C_GOLD  = Hex("FFDF6E")
local C_TEXT  = Hex("F4EFEA")
local C_MUTED = Hex("B39C90")
local C_FAINT = Hex("8A766C")
local C_GREEN = Hex("7BC47F") -- ping dot only
local C_RED   = Hex("E0675C")
local C_AP    = Hex("729269")  -- 1.7.5: soft green; PS5 draws it ~1.47x brighter (~#A8D69A)
local C_DIV   = Hex("8A766C", 0.45)

-- PS5 draws add-on colours ~1.47x brighter than the hex (Bars, 1.1.x photos),
-- so coloured fills are divided down to land on the intended shade.
local BRIGHTEN = 1.47
-- 1.6.3: each shade is made once and kept (Dim runs many times a second).
local dimCache = {}
local function Dim(c, a)
    a = a or c[4]
    local byAlpha = dimCache[c]
    if not byAlpha then byAlpha = {}; dimCache[c] = byAlpha end
    local d = byAlpha[a]
    if not d then
        d = { c[1] / BRIGHTEN, c[2] / BRIGHTEN, c[3] / BRIGHTEN, a }
        byAlpha[a] = d
    end
    return d
end

-- Alliances, always in this column order: AD, EP, DC.
local AD = ALLIANCE_ALDMERI_DOMINION or 1
local EP = ALLIANCE_EBONHEART_PACT or 2
local DC = ALLIANCE_DAGGERFALL_COVENANT or 3
local ALLIANCES = { AD, EP, DC }
local ALLY = {
    [AD] = { short = "AD", fill = Hex("C9A23F"), text = "E3C060", art = "Aldmeri",    low = "aldmeri" },
    [EP] = { short = "EP", fill = Hex("C2453A"), text = "E07A6E", art = "Ebonheart",  low = "ebonheart" },
    [DC] = { short = "DC", fill = Hex("4A7FC0"), text = "7FA8DD", art = "Daggerfall", low = "daggerfall" },
}
for _, a in pairs(ALLY) do a.textCol = Hex(a.text) end

-- 1.2.1 font mix (RustedHulk): names regular, numbers bold.
local FONT_NAME  = "ZoFontGamepad22"
local FONT_NUMB  = "ZoFontGamepadBold22"
local FONT_SMALL = "ZoFontGamepad18"
local FONT_HEAD  = "ZoFontGamepadBold18"
local FONT_KD    = "ZoFontGamepadBold27"
local FONT_POP   = "ZoFontGamepadBold22"
local FONT_PERF  = "ZoFontGamepad20"
local FALLBACK   = "ZoFontWinH2"
local function Font(name) return _G[name] and name or FALLBACK end


-- 0.5.7: true only while the normal game view is up (not a menu or the map).
-- Same check as Crown Beam's CB:HudUp, which hides correctly on PS5.
local HUD_SCENES = { hud = true, hudui = true, siegeBar = true, siegeBarUI = true }
local function HudUp()
    if not SCENE_MANAGER or not SCENE_MANAGER.IsShowing then return true end
    for name in pairs(HUD_SCENES) do
        if SCENE_MANAGER:IsShowing(name) then return true end
    end
    return false
end

-- Ping dot colours (ms): green under 100, gold up to 200, red above.
local function PingColor(ms)
    if ms < 100 then return C_GREEN elseif ms <= 200 then return C_GOLD end
    return C_RED
end

---------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------

local function Now() return GetFrameTimeSeconds() end

function KD:InPvPZone()
    local inAvA = IsPlayerInAvAWorld and IsPlayerInAvAWorld() or false
    local inBG  = IsActiveWorldBattleground and IsActiveWorldBattleground() or false
    return inAvA or inBG
end

function KD:Counting()
    if BadBatch and BadBatch.IsEnabled and not BadBatch:IsEnabled() then return false end
    if not self.sv.enabled then return false end
    return (not self.sv.pvpOnly) or self:InPvPZone()
end

-- True if this @account name is you, or (in group mode) one of your group.
function KD:IsOurs(displayName)
    if not displayName or displayName == "" then return false end
    if displayName == GetDisplayName() then return true end
    if self.sv.countMode ~= "group" or not IsUnitGrouped("player") then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetUnitDisplayName(tag) == displayName then return true end
    end
    return false
end

-- One event per death, even if both events report it.
function KD:Seen(kind, name)
    self.recent = self.recent or {}
    local key = kind .. ":" .. (name or "?")
    local t = Now()
    if self.recent[key] and t - self.recent[key] < DEDUPE_SECONDS then return true end
    -- 1.6.3: forget old entries, or this list grows all session.
    for k, at in pairs(self.recent) do
        if t - at >= DEDUPE_SECONDS then self.recent[k] = nil end
    end
    self.recent[key] = t
    return false
end

function KD:AddKill(killerName)
    if self:Seen("kill", killerName .. ">" .. (self.lastVictim or "")) then return end
    local sv = self.sv
    sv.kills = sv.kills + 1
    if killerName == GetDisplayName() then sv.myKills = sv.myKills + 1 end
    if sv.since == 0 then sv.since = GetTimeStamp() end
    self:Pop("+1 KILL", C_GOLD)
    self:Render()
end

function KD:AddDeath(victimName)
    if self:Seen("death", victimName) then return end
    local sv = self.sv
    sv.deaths = sv.deaths + 1
    if victimName == GetDisplayName() then sv.myDeaths = sv.myDeaths + 1 end
    if sv.since == 0 then sv.since = GetTimeStamp() end
    self:Pop("+1 DEATH", C_TEXT)
    self:Render()
end

-- EVENT_UNIT_DEATH_STATE_CHANGED (unitTag, isDead)
function KD:OnDeathState(unitTag, isDead)
    if not isDead or not self:Counting() then return end
    if not unitTag or (unitTag ~= "player" and not unitTag:find("^group")) then return end
    if not IsUnitPlayer(unitTag) then return end
    local name = GetUnitDisplayName(unitTag)
    if self:IsOurs(name) then self:AddDeath(name) end
end

-- EVENT_PVP_KILL_FEED_DEATH. GUESS: the argument order is not relied on;
-- the first @name is taken as the killer and the second as the victim.
-- 1.7.5: AP counter. Adds up only AP you gain (kills, captures, ticks,
-- rewards); spending and bank moves are ignored. Your own AP, not the group's.
local AP_SKIP = {}
for _, k in ipairs({ "CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL", "CURRENCY_CHANGE_REASON_GUILD_BANK_WITHDRAWAL",
                     "CURRENCY_CHANGE_REASON_PLAYER_INIT" }) do
    if _G[k] ~= nil then AP_SKIP[_G[k]] = true end
end

function KD:OnAPUpdate(difference, reason)
    difference = tonumber(difference) or 0
    if difference <= 0 or AP_SKIP[reason] then return end
    local sv = self.sv
    if not sv.enabled then return end
    if sv.pvpOnly and not self:InPvPZone() then return end
    sv.ap = (tonumber(sv.ap) or 0) + difference
    self.apHeard = (self.apHeard or 0) + 1
    if sv.since == 0 then sv.since = GetTimeStamp() end
    self:Render()
end

local function FormatAP(n)
    n = tonumber(n) or 0
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    if n >= 10000 then return string.format("%.1fK", n / 1000) end
    if n >= 1000 then return string.format("%d,%03d", math.floor(n / 1000), n % 1000) end
    return tostring(n)
end

function KD:OnKillFeed(...)
    self.feedSeen = (self.feedSeen or 0) + 1
    if not self:Counting() then return end
    local killer, victim
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" and v:byte(1) == 64 then -- "@"
            if not killer then killer = v elseif not victim then victim = v end
        end
    end
    if not killer or not victim then return end
    self.lastVictim = victim
    if self:IsOurs(victim) then self:AddDeath(victim) end
    if self:IsOurs(killer) and not self:IsOurs(victim) then self:AddKill(killer) end
end

-- EVENT_COMBAT_EVENT, killing blows by you. Diagnostic only: it can't tell
-- a player from an NPC guard, so it is shown in the Info footer, not counted.
function KD:OnKillingBlow(_, result, _, _, _, _, _, sourceType)
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then
        self.combatKBs = (self.combatKBs or 0) + 1
    end
end

function KD:Reset()
    local sv = self.sv
    sv.kills, sv.deaths, sv.myKills, sv.myDeaths = 0, 0, 0, 0
    sv.ap = 0
    sv.since = GetTimeStamp()
    self.recent = {}
    self:Render()
end

function KD:Ratio()
    local k, d = self.sv.kills, self.sv.deaths
    return string.format("%.2f", k / math.max(d, 1))
end

---------------------------------------------------------------------------
-- War data: which places are under attack
---------------------------------------------------------------------------

local ENDED_SECONDS = 60   -- a finished attack stays (faded) this long
local FLAG_SECONDS  = 6    -- flag meter data older than this is dropped

-- Place kinds we list, and the setting that switches each one.
local KIND_SETTING = {
    keep     = "showKeeps",
    outpost  = "showOutposts",
    town     = "showTowns",
    resource = "showResources",
    district = "showDistricts",
}

local function KeepKind(keepId)
    local t = GetKeepType(keepId)
    if t == KEEPTYPE_KEEP then return "keep" end
    if t == KEEPTYPE_OUTPOST then return "outpost" end
    if KEEPTYPE_TOWN and t == KEEPTYPE_TOWN then return "town" end
    if t == KEEPTYPE_RESOURCE then return "resource" end
    if t == KEEPTYPE_IMPERIAL_CITY_DISTRICT then return "district" end
    return nil -- border keeps, scroll temples, gates, bridges, milegates: not listed
end

-- The game's own map icon for a place, in the owner's colour.
-- Paths from the esoui UI source (EsoUI/Art/MapPins). GUESS: they load on PS5.
local function IconFor(kind, keepId, owner)
    local a = ALLY[owner]
    local cap = a and a.art or "Neutral"
    if kind == "keep" then
        return "EsoUI/Art/MapPins/AvA_largeKeep_" .. (a and a.art or "neutral") .. ".dds"
    elseif kind == "outpost" then
        return "EsoUI/Art/MapPins/AvA_outpost_" .. (a and a.low or "neutral") .. ".dds"
    elseif kind == "town" then
        return "EsoUI/Art/MapPins/AvA_town_" .. cap .. ".dds"
    elseif kind == "district" then
        return "EsoUI/Art/MapPins/AvA_imperialDistrict_" .. cap .. ".dds"
    elseif kind == "resource" then
        local r = GetKeepResourceType and GetKeepResourceType(keepId)
        local what = "farm"
        if r == RESOURCETYPE_ORE then what = "mine" elseif r == RESOURCETYPE_WOOD then what = "lumbermill" end
        return "EsoUI/Art/MapPins/AvA_" .. what .. "_" .. cap .. ".dds"
    end
    return TEX_WHITE
end

local function CleanName(keepId)
    local n = GetKeepName(keepId) or ""
    if zo_strformat then n = zo_strformat("<<1>>", n) end
    return n
end

-- 1.6.3 (PS5 "Low Add-On memory: 70 MB/100 MB", RustedHulk): the map is read
-- every second, and until 1.6.2 every read made new tables and texts for
-- every keep, flag and scroll. Now each place, flag, scroll and list row has
-- one table that is filled in again on every read, and names are kept.
-- ResetWarCache forgets them all after a load screen.
function KD:ResetWarCache()
    self.places, self.objectives, self.flagLists = {}, {}, {}
    self.objFlags, self.warBuffer, self.scrollBuffer, self.scrollRowBuffer = {}, {}, {}, {}
    self.war, self.scrollRows, self.nearKeep = nil, nil, nil
    self.hammer, self.hammerRow, self.hammerTaken = nil, nil, nil
    self.scanId = 0
end

local function Wipe(list)
    for i = #list, 1, -1 do list[i] = nil end
    return list
end

-- One place: { kind (false = not listed), name, row }.
function KD:Place(keepId)
    local p = self.places[keepId]
    if not p then
        p = { kind = KeepKind(keepId) or false }
        self.places[keepId] = p
    end
    return p
end

-- A flag being taken first (1.4.3), then live attacks with the most
-- siege, then the longest-running; ended ones last.
local function WarOrder(a, b)
    if a.ended ~= b.ended then return not a.ended end
    if a.taking ~= b.taking then return a.taking end
    if a.total ~= b.total then return a.total > b.total end
    return a.since > b.since
end

-- Walks every keep once. Fills self.war = { rows..., hidden = n }.
function KD:ScanWar()
    local sv = self.sv
    self.attackStart = self.attackStart or {}
    self.endedAt = self.endedAt or {}
    self.flags = self.flags or {}
    if not self.places then self:ResetWarCache() end
    self.warScan = (self.warScan or 0) + 1
    local scan = self.warScan
    local now = Now()
    local list, tracked = Wipe(self.warBuffer), 0
    local numKeeps = GetNumKeeps and GetNumKeeps() or 0
    for i = 1, numKeeps do
        local keepId, bg = GetKeepKeysByIndex(i)
        local place = keepId and self:Place(keepId)
        -- 1.4.1: the game lists each keep once per battleground context (three
        -- times in Cyrodiil), so only the first entry for a keep is used.
        if place and place.kind and place.scan ~= scan then
            place.scan = scan
            tracked = tracked + 1
            -- 1.4.3: a flag being taken lists the place too.
            local flags = self.objFlags and self.objFlags[keepId]
            local taking = false
            if flags then
                for _, f in ipairs(flags) do if f.taker then taking = true end end
            end
            local attacked = GetKeepUnderAttack(keepId, bg)
            if attacked or taking then
                self.attackStart[keepId] = self.attackStart[keepId] or now
                self.endedAt[keepId] = nil
            elseif self.attackStart[keepId] then
                self.attackStart[keepId] = nil
                self.endedAt[keepId] = now
            end
            local ended = self.endedAt[keepId]
            if ended and now - ended > ENDED_SECONDS then self.endedAt[keepId] = nil; ended = nil end
            local show = attacked or taking or (ended and sv.keepEnded)
            if show and sv[KIND_SETTING[place.kind]] then
                local row = place.row
                if not row then
                    row = { keepId = keepId, kind = place.kind, sieges = {} }
                    place.row = row
                end
                if not place.name or place.name == "" then place.name = CleanName(keepId) end
                local owner = GetKeepAlliance(keepId, bg)
                if row.owner ~= owner or not row.icon then
                    row.owner, row.icon = owner, IconFor(place.kind, keepId, owner)
                end
                local total = 0
                for _, al in ipairs(ALLIANCES) do
                    local n = (al ~= owner and GetNumSieges) and GetNumSieges(keepId, bg, al) or 0
                    row.sieges[al] = n
                    total = total + n
                end
                row.name, row.total = place.name, total
                row.ended = not (attacked or taking)
                row.since = self.attackStart[keepId] and (now - self.attackStart[keepId]) or 0
                row.flags, row.taking = flags, taking
                list[#list + 1] = row
            end
        end
    end
    table.sort(list, WarOrder)
    local maxRows = sv.rows or 6
    local hidden = 0
    while #list > maxRows do list[#list] = nil; hidden = hidden + 1 end
    list.hidden = hidden
    self.war = list
    self.keepsTracked = tracked
end

---------------------------------------------------------------------------
-- 1.4.3 Flags and Elder Scrolls (RustedHulk, Dec 19 mockups FLAGBARS / SCROLLC)
--
-- The map's objectives (GetNumObjectives / GetObjectiveIdsForIndex) hold every
-- keep flag (OBJECTIVE_CAPTURE_AREA) and every Elder Scroll
-- (OBJECTIVE_ARTIFACT_OFFENSIVE / _DEFENSIVE), map-wide.
-- Per flag: GetCaptureAreaObjectiveOwner = who holds it;
-- GetCaptureAreaObjectiveLastInfluenceState = which alliance is on it and
-- whether anyone is in range; GetObjectiveControlState = above / below half.
-- The exact % only arrives at your own flag (EVENT_CAPTURE_AREA_STATUS).
-- GUESS: "above control threshold" = the holder still has more than half,
-- so the taker shows ~30%; "below" / "no control" = past half, ~75%.
---------------------------------------------------------------------------

local TAKE_EARLY = 0.30
local TAKE_LATE  = 0.75
local SCROLL_FLASH = 6      -- seconds a scroll row stays lit after a change

-- The game's own scroll pins (ingame/map/mappin.lua), by home alliance.
local SCROLL_ART = {
    [AD] = { off = "altadoon", def = "mnem" },
    [EP] = { off = "ghartok",  def = "chim" },
    [DC] = { off = "nimohk",   def = "almaruma" },
}
local SCROLL_TYPE_ICON = {
    [AD] = "EsoUI/Art/Campaign/overview_scrollIcon_aldmeri.dds",
    [EP] = "EsoUI/Art/Campaign/overview_scrollIcon_ebonheart.dds",
    [DC] = "EsoUI/Art/Campaign/overview_scrollIcon_daggefall.dds", -- sic, game file name
}
local function ScrollIcon(home, otype)
    local art = SCROLL_ART[home]
    if art then
        local which = (otype == OBJECTIVE_ARTIFACT_DEFENSIVE) and art.def or art.off
        return "EsoUI/Art/MapPins/AvA_artifact_" .. which .. ".dds"
    end
    return SCROLL_TYPE_ICON[home] or TEX_WHITE
end

local function CleanText(n)
    n = n or ""
    if zo_strformat then n = zo_strformat("<<1>>", n) end
    return n
end

local function ScrollName(n)
    n = CleanText(n)
    n = n:gsub("^[Ee]lder [Ss]croll of ", ""):gsub("^[Ss]croll of ", "")
    return n
end

-- One flag's state, written into f: { objId, owner, taker, pct, live }.
function KD:FlagState(f, key, k, o, bg, now)
    local owner = GetCaptureAreaObjectiveOwner and GetCaptureAreaObjectiveOwner(k, o, bg) or 0
    f.objId, f.owner = o, owner or 0
    f.taker, f.pct, f.live = nil, nil, nil
    local infl, inRange = 0, false
    if GetCaptureAreaObjectiveLastInfluenceState then
        infl, inRange = GetCaptureAreaObjectiveLastInfluenceState(k, o, bg)
        infl = infl or 0
    end
    local state = GetObjectiveControlState and GetObjectiveControlState(k, o, bg)
    -- Exact numbers while you stand at this flag.
    local live = self.flags and self.flags[key]
    if live and now - live.t <= FLAG_SECONDS and live.size > 0 then
        local share = zo_clamp(live.value / live.size, 0, 1)
        local held = live.alliance or 0
        if held ~= 0 then f.owner = held end
        if f.owner ~= 0 and share < 1 and infl ~= 0 and infl ~= f.owner then
            f.taker, f.pct, f.live = infl, 1 - share, true
        elseif f.owner == 0 and infl ~= 0 and share > 0 then
            f.taker, f.pct, f.live = infl, share, true
        end
        return f
    end
    if not inRange or infl == 0 or infl == f.owner then return f end
    if f.owner == 0 then
        -- Neutral flag filling for the taker.
        f.taker = infl
        f.pct = (state == OBJECTIVE_CONTROL_STATE_AREA_ABOVE_CONTROL_THRESHOLD) and TAKE_LATE or TAKE_EARLY
    else
        f.taker = infl
        local late = state == OBJECTIVE_CONTROL_STATE_AREA_BELOW_CONTROL_THRESHOLD
                  or state == OBJECTIVE_CONTROL_STATE_AREA_NO_CONTROL
        f.pct = late and TAKE_LATE or TAKE_EARLY
    end
    return f
end

-- One objective: { key, name, otype, flag or scroll table }. 1.6.3: kept
-- between reads. Its kind and name don't change, so they are read once
-- (again only while the game has no name for it yet).
function KD:Objective(k, o, bg)
    local id = k * 10000000 + o
    local obj = self.objectives[id]
    if not obj then
        obj = { key = k .. ":" .. o }
        self.objectives[id] = obj
    end
    if not obj.name or obj.name == "" then
        local name, otype, state = GetObjectiveInfo(k, o, bg)
        obj.otype, obj.state = otype, state
        obj.isHammer = OBJECTIVE_DAEDRIC_WEAPON ~= nil and otype == OBJECTIVE_DAEDRIC_WEAPON
        obj.isScroll = otype == OBJECTIVE_ARTIFACT_OFFENSIVE or otype == OBJECTIVE_ARTIFACT_DEFENSIVE
        obj.name = obj.isScroll and ScrollName(name) or CleanText(name)
    end
    return obj
end

local function FlagOrder(a, b) return a.objId < b.objId end

-- Reads every objective once: flags per place, and the Elder Scrolls.
function KD:ScanObjectives()
    if not self.objectives then self:ResetWarCache() end
    self.scanId = self.scanId + 1
    local scan = self.scanId
    local now = Now()
    local flagsBy, scrolls = self.objFlags or {}, Wipe(self.scrollBuffer)
    local nFlags, nPlaces = 0, 0
    local num = GetNumObjectives and GetNumObjectives() or 0
    local px, py = 0, 0
    if GetMapPlayerPosition then px, py = GetMapPlayerPosition("player") end
    local near, nearD
    local hammer
    for i = 1, num do
        local k, o, bg = GetObjectiveIdsForIndex(i)
        local obj = k and o and self:Objective(k, o, bg)
        if obj and obj.scan ~= scan then
            obj.scan = scan
            local enabled = (not IsObjectiveEnabled) or IsObjectiveEnabled(k, o, bg)
            if enabled and obj.otype == OBJECTIVE_CAPTURE_AREA then
                local f = obj.flag
                if not f then f = {}; obj.flag = f end
                self:FlagState(f, obj.key, k, o, bg, now)
                f.name, f.bg = obj.name, bg
                if GetObjectivePinInfo then
                    local _, x, y = GetObjectivePinInfo(k, o, bg)
                    f.x, f.y = x or 0, y or 0
                    local d = (f.x - (px or 0)) ^ 2 + (f.y - (py or 0)) ^ 2
                    if f.x ~= 0 and (not nearD or d < nearD) then near, nearD = k, d end
                end
                local list = self.flagLists[k]
                if not list then list = {}; self.flagLists[k] = list end
                if list.scan ~= scan then
                    list.scan = scan
                    Wipe(list)
                    flagsBy[k] = list
                    nPlaces = nPlaces + 1
                end
                list[#list + 1] = f
                nFlags = nFlags + 1
            elseif obj.isScroll then
                local s = obj.scroll
                if not s then s = { key = obj.key, k = k, o = o, otype = obj.otype }; obj.scroll = s end
                s.bg, s.name, s.state = bg, obj.name, obj.state
                scrolls[#scrolls + 1] = s
            elseif enabled and obj.isHammer then
                hammer = obj
                hammer.k, hammer.o, hammer.bg = k, o, bg
            end
        end
    end
    -- Front / back order is not known yet: keep the game's objective order.
    for k, list in pairs(flagsBy) do
        if list.scan ~= scan then
            flagsBy[k] = nil -- none of its flags are active any more
        elseif #list > 1 then
            table.sort(list, FlagOrder)
        end
    end
    self.objFlags = flagsBy
    self.nFlags, self.nPlaces, self.nObjectives, self.nearKeep = nFlags, nPlaces, num, near
    self:ScanScrolls(scrolls, now)
    self:ScanHammer(hammer, now)
end

-- Bug-report lines. 1.6.3: made only when the menu asks for them.
function KD:FlagCountText()
    if not self.nFlags then return "not read yet" end
    return string.format("%d flags at %d places, %d objectives", self.nFlags, self.nPlaces, self.nObjectives)
end

-- Names and map spots of the flags nearest you, to work out which one is
-- the front flag.
function KD:FlagsHereText()
    local near = self.nearKeep
    local list = near and self.objFlags and self.objFlags[near]
    if not list then return self.nFlags and "no flag near you" or "not read yet" end
    local parts = {}
    for _, f in ipairs(list) do
        local d = GetObjectiveDesignation and GetObjectiveDesignation(near, f.objId, f.bg)
        parts[#parts + 1] = string.format("#%d %s %s (%.3f, %.3f)", f.objId, f.name ~= "" and f.name or "?",
            tostring(d or "-"), f.x or 0, f.y or 0)
    end
    return CleanName(near) .. ": " .. table.concat(parts, "; ")
end

function KD:ScrollText()
    if not self.scrollsFound then return "not read yet" end
    return string.format("%d found, %d out of their temple, %d scroll messages heard",
        self.scrollsFound, self.scrollsOut or 0, self.artifactSeen or 0)
end

local function ScrollOrder(a, b)
    if (a.flash ~= nil) ~= (b.flash ~= nil) then return a.flash ~= nil end
    if a.flash then return a.flashT > b.flashT end
    return a.since < b.since
end

-- Scroll rows: every scroll that is carried or lying dropped, plus one that
-- just went home or was captured (lit for 6 s, then gone).
function KD:ScanScrolls(scrolls, now)
    self.scrollPrev = self.scrollPrev or {}
    self.scrollSince = self.scrollSince or {}
    self.scrollFlash = self.scrollFlash or {}
    local first = not self.scrollsPrimed
    self.scrollsPrimed = true
    local rows, out = Wipe(self.scrollRowBuffer), 0
    local HELD, DROPPED = OBJECTIVE_CONTROL_STATE_FLAG_HELD, OBJECTIVE_CONTROL_STATE_FLAG_DROPPED
    local AT_BASE, AT_ENEMY = OBJECTIVE_CONTROL_STATE_FLAG_AT_BASE, OBJECTIVE_CONTROL_STATE_FLAG_AT_ENEMY_BASE
    for _, s in ipairs(scrolls) do
        local k, o, bg = s.k, s.o, s.bg
        local state = GetObjectiveControlState and GetObjectiveControlState(k, o, bg) or s.state
        local home = GetArtifactScrollObjectiveOriginalOwningAlliance and GetArtifactScrollObjectiveOriginalOwningAlliance(k, o, bg) or 0
        local holding, last = 0, 0
        if GetCarryableObjectiveHoldingAllianceInfo then
            holding, last = GetCarryableObjectiveHoldingAllianceInfo(k, o, bg)
        end
        local carrier
        if state == HELD and GetCarryableObjectiveHoldingCharacterInfo then
            local raw, disp = GetCarryableObjectiveHoldingCharacterInfo(k, o, bg)
            if disp and disp ~= "" then carrier = disp elseif raw and raw ~= "" then carrier = CleanText(raw) end
        end
        -- 1.6.1 (PS5 photo): far away the game gives no carrier here, so use
        -- the campaign-wide "X has taken the scroll" message we heard.
        local heard = self.scrollTakers and self.scrollTakers[s.name]
        if state == HELD and heard then
            if not carrier then carrier = heard.who end
            if (holding or 0) == 0 then holding = heard.alliance or 0 end
        end
        local prev = self.scrollPrev[s.key]
        self.scrollPrev[s.key] = state
        local moving = state == HELD or state == DROPPED
        if moving then
            out = out + 1
            if not self.scrollSince[s.key] then self.scrollSince[s.key] = now end
        else
            self.scrollSince[s.key] = nil
        end
        -- A change since the last look lights the row up.
        if not first and prev ~= nil and prev ~= state then
            local tag
            if state == HELD then tag = "JUST TAKEN"
            elseif state == DROPPED then tag = "DROPPED"
            elseif state == AT_BASE then tag = "RETURNED"
            elseif state == AT_ENEMY then tag = "CAPTURED" end
            if tag then
                self.scrollFlash[s.key] = { tag = tag, t = now }
                if state == HELD then self.scrollSince[s.key] = now end
            end
        end
        local flash = self.scrollFlash[s.key]
        if flash and now - flash.t > SCROLL_FLASH then self.scrollFlash[s.key] = nil; flash = nil end
        if moving or flash then
            local holder = (state == HELD and holding) or (state == DROPPED and last) or 0
            if state == AT_BASE then holder = home end
            if state == AT_ENEMY and GetKeepThatHasCapturedThisArtifactScrollObjective then
                local at = GetKeepThatHasCapturedThisArtifactScrollObjective(k, o, bg)
                if at and at ~= 0 and GetKeepAlliance then holder = GetKeepAlliance(at, bg) or holding end
            end
            if holder == 0 then holder = holding ~= 0 and holding or last end
            local row = s.row
            if not row then row = { scroll = true, key = s.key }; s.row = row end
            row.name, row.home, row.holder = s.name, home, holder
            row.icon = ScrollIcon(home, s.otype)
            row.right = (state == HELD and (carrier or (ALLY[holder] and (ALLY[holder].short .. " player")) or "carried"))
                     or (state == DROPPED and "dropped") or ""
            row.flash, row.flashT = flash and flash.tag or nil, flash and flash.t or 0
            row.since = self.scrollSince[s.key] and (now - self.scrollSince[s.key]) or 0
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, ScrollOrder)
    self.scrollRows = rows
    self.scrollsFound, self.scrollsOut = #scrolls, out
end

-- 1.8.6 The hammer, Volendrung (RustedHulk picked "Two lines"): who has it,
-- the nearest keep, and how long. The game never says a place, only a map
-- spot, so the nearest keep, outpost or town is worked out from the pins.
-- GUESS: the holder's name reaches us far away (for scrolls it doesn't); if
-- not, the row says "EP player". The "Hammer" bug-report line shows what the
-- game really sent.
local HAMMER_ART = "EsoUI/Art/MapPins/AvA_daedricArtifact_volendrung_"
local HAMMER_PLACES = { keep = true, outpost = true, town = true }

-- "Near Chalman Keep" for a map spot, or nil when no place is on this map.
function KD:NearText(x, y)
    local best, bestD
    for i = 1, GetNumKeeps and GetNumKeeps() or 0 do
        local keepId, bg = GetKeepKeysByIndex(i)
        local place = keepId and self:Place(keepId)
        if place and HAMMER_PLACES[place.kind] then
            local _, kx, ky = GetKeepPinInfo(keepId, bg)
            if kx and ky and (kx ~= 0 or ky ~= 0) then
                local d = (kx - x) * (kx - x) + (ky - y) * (ky - y)
                if not bestD or d < bestD then best, bestD = keepId, d end
            end
        end
    end
    if not best then return nil end
    local place = self.places[best]
    if not place.near then
        local n = CleanName(best)
        if n == "" then return nil end
        place.near = "Near " .. n
    end
    return place.near
end

function KD:ScanHammer(obj, now)
    self.hammerRow = nil
    local h = self.hammer
    if not h then h = { row = { hammer = true } }; self.hammer = h end
    local taken = self.hammerTaken
    self.hammerTaken = nil
    local first = not h.primed
    h.primed = true
    h.found = obj ~= nil
    if not obj then h.state = nil; return end
    local k, o, bg = obj.k, obj.o, obj.bg
    local HELD, DROPPED = OBJECTIVE_CONTROL_STATE_FLAG_HELD, OBJECTIVE_CONTROL_STATE_FLAG_DROPPED
    local state = GetObjectiveControlState(k, o, bg)
    local holding, last = GetCarryableObjectiveHoldingAllianceInfo(k, o, bg)
    holding, last = holding or 0, last or 0
    local pin, x, y = GetObjectivePinInfo(k, o, bg)
    x, y = x or 0, y or 0
    local onMap = pin ~= nil and pin ~= MAP_PIN_TYPE_INVALID and (x ~= 0 or y ~= 0)
    h.pin, h.x, h.y, h.raw, h.holding, h.last = pin, x, y, state, holding, last
    -- Not in the game (or not shown to anyone yet): no row.
    if state == OBJECTIVE_CONTROL_STATE_UNKNOWN or (state ~= HELD and not onMap) then
        h.state = nil
        return
    end
    local who
    if state == HELD then
        local raw, disp = GetCarryableObjectiveHoldingCharacterInfo(k, o, bg)
        if disp and disp ~= "" then who = disp
        elseif raw and raw ~= "" then who = CleanText(raw)
        elseif IsCarryableObjectiveCarriedByLocalPlayer and IsCarryableObjectiveCarriedByLocalPlayer(k, o, bg) then
            who = GetDisplayName()
        else
            -- The scroll messages may also cover the hammer (GUESS).
            local heard = self.scrollTakers and self.scrollTakers[obj.name]
            if heard and (holding == 0 or heard.alliance == holding) then who = heard.who end
        end
    end
    -- New state or new holder: the time starts again; a pickup lights the row up.
    local newHolder = state == HELD and h.state == HELD
        and ((who and h.who and who ~= h.who) or (holding ~= 0 and h.side ~= 0 and holding ~= h.side) or taken)
    if state ~= h.state or newHolder then
        h.since = now
        h.flashT = (state == HELD and not first) and now or nil
        h.who = nil
    end
    if h.flashT and now - h.flashT > SCROLL_FLASH then h.flashT = nil end
    h.state = state
    if who then h.who = who end
    if state == HELD and holding ~= 0 then h.side = holding
    elseif state == DROPPED then h.side = last ~= 0 and last or h.side or 0
    elseif state ~= HELD then h.side = 0 end
    h.side = h.side or 0
    if onMap then h.near = self:NearText(x, y) or h.near end

    local row = h.row
    local ally = ALLY[h.side]
    if row.holder ~= h.side or not row.icon then
        row.holder = h.side
        row.icon = HAMMER_ART .. (ally and ally.low or "neutral") .. ".dds"
        row.anyone = ally and (ally.short .. " player") or "carried"
    end
    row.right = state == HELD and (h.who or row.anyone) or (ally and "dropped" or "not taken")
    row.muted = state ~= HELD
    row.place = h.near
    row.flash = h.flashT ~= nil
    row.since = now - (h.since or now)
    self.hammerRow = row
end

-- Bug-report line: made only when the menu asks for it.
function KD:HammerText()
    local h = self.hammer
    if not h or not h.found then return "not in the game" end
    return string.format("state %s, sides %s/%s, name %s, pin %s at %.3f, %.3f, %s, %d messages",
        tostring(h.raw), tostring(h.holding), tostring(h.last), h.who or "none", tostring(h.pin),
        h.x or 0, h.y or 0, h.near or "no place", self.hammerSeen or 0)
end

-- EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_STATE_CHANGED (keepId, objectiveId,
-- bgContext, controlEvent, ...): catches a pickup between two reads.
function KD:OnHammer(_, _, _, controlEvent)
    self.hammerSeen = (self.hammerSeen or 0) + 1
    if controlEvent == OBJECTIVE_CONTROL_EVENT_FLAG_TAKEN then self.hammerTaken = true end
    self.redrawWanted = true
end

-- 1.6.1 EVENT_ARTIFACT_CONTROL_STATE (artifactName, keepId, characterName,
-- playerAlliance, controlEvent, controlState, campaignId, displayName): the
-- game's own campaign-wide scroll message. Remembers who took each scroll.
function KD:OnArtifact(artifactName, _, characterName, alliance, controlEvent, _, _, displayName)
    if not artifactName then return end
    self.scrollTakers = self.scrollTakers or {}
    self.artifactSeen = (self.artifactSeen or 0) + 1
    local key = ScrollName(artifactName)
    if controlEvent == OBJECTIVE_CONTROL_EVENT_FLAG_TAKEN then
        local who = (displayName and displayName ~= "") and displayName or CleanText(characterName)
        self.scrollTakers[key] = { who = (who ~= "" and who) or nil, alliance = alliance or 0 }
    elseif controlEvent == OBJECTIVE_CONTROL_EVENT_FLAG_RETURNED
        or controlEvent == OBJECTIVE_CONTROL_EVENT_FLAG_RETURNED_BY_TIMER
        or controlEvent == OBJECTIVE_CONTROL_EVENT_CAPTURED then
        self.scrollTakers[key] = nil
    end
end

-- EVENT_CAPTURE_AREA_STATUS (keepId, objectiveId, bgContext, value, size, capturing, contesting, owningAlliance)
function KD:OnCaptureStatus(keepId, objId, _, value, size, _, _, owning)
    if not keepId or not objId then return end
    self.flags = self.flags or {}
    self.flags[keepId .. ":" .. objId] = { value = value or 0, size = size or 0, alliance = owning or 0, t = Now() }
end

local function Short(n)
    if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
    if n >= 1000 then return string.format("%.1fK", n / 1000) end
    return tostring(n)
end

local function Clock(sec)
    sec = math.max(0, math.floor(sec))
    local f = math.floor
    if sec >= 3600 then return string.format("%d:%02d:%02d", f(sec / 3600), f((sec % 3600) / 60), sec % 60) end
    return string.format("%d:%02d", f(sec / 60), sec % 60)
end

-- "AD 31.7K  EP 33.3K  DC 37.7K", "Next 17:55" and the three score shares.
-- 1.6.3: one table, filled in again each time; the text is only rebuilt when
-- a score changes.
local score = { shares = {}, order = { ALLIANCES[1], ALLIANCES[2], ALLIANCES[3] }, parts = {} }
-- 1.3.1: highest score on the left (RustedHulk).
local function ScoreOrder(a, b)
    local sa, sb = score.shares[a], score.shares[b]
    if sa ~= sb then return sa > sb end
    return a < b
end

function KD:Scores()
    local id = GetCurrentCampaignId and GetCurrentCampaignId() or 0
    if not id or id == 0 or not GetCampaignAllianceScore then return nil end
    local changed, sum = not score.text, 0
    for _, al in ipairs(ALLIANCES) do
        local s = GetCampaignAllianceScore(id, al) or 0
        if score.shares[al] ~= s then score.shares[al] = s; changed = true end
        sum = sum + s
    end
    score.sum = sum
    if changed then
        table.sort(score.order, ScoreOrder)
        for i, al in ipairs(score.order) do
            score.parts[i] = string.format("|c%s%s|r %s", ALLY[al].text, ALLY[al].short, Short(score.shares[al]))
        end
        score.text = table.concat(score.parts, "   ")
    end
    local nextIn = GetSecondsUntilCampaignScoreReevaluation and GetSecondsUntilCampaignScoreReevaluation(id) or 0
    score.nextText = "Next " .. Clock(nextIn)
    return score
end

---------------------------------------------------------------------------
-- Display: one panel (war list, score line, K:D, FPS / PING)
---------------------------------------------------------------------------
-- Square Solid style like Bars: flat rectangles, dark backing, no rounding.

local wm = WINDOW_MANAGER

local BASE_W  = 440   -- panel width at Width 100% (UI units, before Size)
local PW      = BASE_W -- current width: BASE_W x sv.width (1.3.3, RustedHulk)

local ROW_H   = 32
local ROW_GAP = 3
local HAMMER_H = 52   -- 1.8.6 hammer row: name line + place line
local HAMMER_UP = -10 -- its first line, up from the middle
local KD_H    = 40
local AP_W    = 150 -- 1.7.5: right half of the K:D row (divider to edge)
local COL_W   = 34    -- each alliance siege column
local TIME_W  = 62
local ICON    = 26
local function NameW() return PW - (8 + ICON + 8) - 3 * COL_W - TIME_W - 14 end
-- 1.4.3 flag bars after the name (two stacked, one per flag)
local BAR_W, BAR_H, BAR_GAP = 34, 6, 4
local MAX_FLAGS = 3   -- 1.5.3: towns like Bruma and Vlastarus have 3 flags (RustedHulk)
local BAR_SPACE = BAR_W + 10
local CARRIER_EXTRA = 44   -- scroll rows: the carrier name also takes this from the name

local function Paint(c, col) c:SetColor(col[1], col[2], col[3], col[4]) end

local function Tex(name, parent, file, level)
    local t = wm:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(file or TEX_WHITE)
    t:SetDrawLevel(level or 1)
    return t
end

local function Label(name, parent, font, level)
    local l = wm:CreateControl(name, parent, CT_LABEL)
    l:SetFont(Font(font))
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLevel(level or 3)
    if l.SetMaxLineCount then l:SetMaxLineCount(1) end
    if l.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    return l
end

-- Owner tint that fades out across the row (left = colour, right = clear).
local function Tint(t, col, alpha)
    local c = Dim(col)
    if t.SetVertexColors and VERTEX_POINTS_TOPLEFT then
        t:SetColor(1, 1, 1, 1)
        t:SetVertexColors(VERTEX_POINTS_TOPLEFT, c[1], c[2], c[3], alpha)
        t:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, c[1], c[2], c[3], alpha)
        t:SetVertexColors(VERTEX_POINTS_TOPRIGHT, c[1], c[2], c[3], 0)
        t:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, c[1], c[2], c[3], 0)
    else
        t:SetColor(c[1], c[2], c[3], alpha * 0.5)
    end
end

local function MakeRow(name, parent)
    local r = wm:CreateControl(name, parent, CT_CONTROL)
    r:SetDimensions(PW, ROW_H)
    r.back = Tex(name .. "Back", r, TEX_WHITE, 1); r.back:SetAnchorFill(r); Paint(r.back, C_BG)
    r.tint = Tex(name .. "Tint", r, TEX_WHITE, 2); r.tint:SetAnchorFill(r)
    -- 1.4.3 scroll rows light up: glow round the row in the holder's colour
    r.glow = Tex(name .. "Glow", r, TEX_WHITE, 0)
    r.glow:SetAnchor(TOPLEFT, r, TOPLEFT, -3, -3); r.glow:SetAnchor(BOTTOMRIGHT, r, BOTTOMRIGHT, 3, 3)
    r.glow:SetHidden(true)
    -- 1.4.3 flag bars: outline, holder colour, taker fill, white edge, glow
    r.bars = {}
    for i = 1, MAX_FLAGS do
        local b = {}
        b.glow = Tex(name .. "BarGlow" .. i, r, TEX_WHITE, 4)
        b.out  = Tex(name .. "BarOut" .. i, r, TEX_WHITE, 5); Paint(b.out, { 0, 0, 0, 0.85 })
        b.base = Tex(name .. "Bar" .. i, r, TEX_WHITE, 6)
        b.fill = Tex(name .. "BarFill" .. i, r, TEX_WHITE, 7)
        b.edge = Tex(name .. "BarEdge" .. i, r, TEX_WHITE, 8); Paint(b.edge, { 1, 1, 1, 1 })
        b.glow:SetDimensions(BAR_W + 6, BAR_H + 6)
        b.out:SetDimensions(BAR_W + 2, BAR_H + 2)
        b.base:SetDimensions(BAR_W, BAR_H)
        b.edge:SetDimensions(2, BAR_H)
        function b:Hide(h)
            self.glow:SetHidden(h); self.out:SetHidden(h); self.base:SetHidden(h)
            self.fill:SetHidden(h); self.edge:SetHidden(h)
        end
        b:Hide(true)
        r.bars[i] = b
    end
    -- 1.4.3 scroll rows: home alliance tag, JUST TAKEN tag, carrier name
    r.home = Label(name .. "Home", r, FONT_SMALL, 4); r.home:SetDimensions(30, ROW_H); r.home:SetHidden(true)
    r.tagBg = Tex(name .. "TagBg", r, TEX_WHITE, 4); r.tagBg:SetHidden(true)
    r.tag = Label(name .. "Tag", r, FONT_HEAD, 5); r.tag:SetHidden(true)
    r.tag:SetHorizontalAlignment(TEXT_ALIGN_CENTER); Paint(r.tag, C_BG_SOLID)
    r.carrier = Label(name .. "Carrier", r, FONT_NAME, 4); r.carrier:SetHidden(true)
    r.carrier:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    r.carrier:SetDimensions(3 * COL_W + CARRIER_EXTRA, ROW_H)
    r.carrier:SetAnchor(RIGHT, r, RIGHT, -(TIME_W + 14), 0)
    Paint(r.carrier, C_TEXT)
    r.icon = Tex(name .. "Icon", r, TEX_WHITE, 4)
    r.icon:SetDimensions(ICON, ICON)
    r.icon:SetAnchor(LEFT, r, LEFT, 8, 0)
    r.name = Label(name .. "Name", r, FONT_NAME, 4)
    r.name:SetAnchor(LEFT, r, LEFT, 8 + ICON + 8, 0)
    r.name:SetDimensions(NameW(), ROW_H)
    Paint(r.name, C_TEXT)
    r.cols = {}
    for i, al in ipairs(ALLIANCES) do
        local c = Label(name .. "Col" .. i, r, FONT_NUMB, 4)
        c:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        c:SetDimensions(COL_W, ROW_H)
        c:SetAnchor(RIGHT, r, RIGHT, -(TIME_W + 10 + (3 - i) * COL_W), 0)
        Paint(c, Hex(ALLY[al].text))
        r.cols[al] = c
    end
    r.time = Label(name .. "Time", r, FONT_NUMB, 4)
    r.time:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    r.time:SetDimensions(TIME_W, ROW_H)
    r.time:SetAnchor(RIGHT, r, RIGHT, -10, 0)
    Paint(r.time, C_TEXT)
    return r
end

-- 1.8.6 The hammer row: a scroll row with a second line for the place.
local function MakeHammerRow(name, parent)
    local r = MakeRow(name, parent)
    r:SetDimensions(PW, HAMMER_H)
    r.name:ClearAnchors(); r.name:SetAnchor(LEFT, r, LEFT, 8 + ICON + 8, HAMMER_UP)
    r.name:SetText("Hammer")
    r.carrier:ClearAnchors(); r.carrier:SetAnchor(RIGHT, r, RIGHT, -(TIME_W + 14), HAMMER_UP)
    r.time:ClearAnchors(); r.time:SetAnchor(RIGHT, r, RIGHT, -10, HAMMER_UP)
    r.tag:SetText("JUST TAKEN")
    r.place = Label(name .. "Place", r, FONT_SMALL, 4)
    r.place:SetAnchor(LEFT, r, LEFT, 8 + ICON + 8, 12)
    Paint(r.place, Hex("E6D8CF"))
    for _, al in ipairs(ALLIANCES) do r.cols[al]:SetHidden(true) end
    r:SetHidden(true)
    return r
end

local function MakePanel(name)
    local tlw = wm:CreateTopLevelWindow(name)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetDrawTier(DT_HIGH)
    tlw:SetDimensions(PW, 100)
    local root = wm:CreateControl(name .. "Root", tlw, CT_CONTROL)
    root:SetAnchorFill(tlw)
    tlw.root = root

    -- War header + score line
    tlw.head = Label(name .. "Head", root, FONT_HEAD)
    tlw.head:SetText("WAR"); Paint(tlw.head, C_GOLD); tlw.head:SetDimensions(120, 20)
    tlw.segs = {}
    for i = 1, 3 do tlw.segs[i] = Tex(name .. "Seg" .. i, root, TEX_WHITE, 2) end
    tlw.score = Label(name .. "Score", root, FONT_SMALL)
    Paint(tlw.score, C_MUTED); tlw.score:SetDimensions(PW - 110, 20)
    tlw.nextIn = Label(name .. "Next", root, FONT_SMALL)
    Paint(tlw.nextIn, C_MUTED); tlw.nextIn:SetHorizontalAlignment(TEXT_ALIGN_RIGHT); tlw.nextIn:SetDimensions(110, 20)

    -- Column header: SIEGE ON IT   AD  EP  DC
    tlw.colHead = Label(name .. "ColHead", root, FONT_HEAD)
    tlw.colHead:SetText("SIEGE ON IT"); Paint(tlw.colHead, C_FAINT); tlw.colHead:SetDimensions(160, 18)
    tlw.colLabels = {}
    for i, al in ipairs(ALLIANCES) do
        local c = Label(name .. "ColL" .. i, root, FONT_HEAD)
        c:SetText(ALLY[al].short); c:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c:SetDimensions(COL_W, 18)
        Paint(c, Hex(ALLY[al].text))
        tlw.colLabels[i] = c
    end

    tlw.rows = {}
    for i = 1, 8 do tlw.rows[i] = MakeRow(name .. "Row" .. i, root) end
    tlw.more = Label(name .. "More", root, FONT_SMALL)
    Paint(tlw.more, C_FAINT); tlw.more:SetDimensions(PW, 20)

    -- 1.4.3 SCROLLS section: heading, CARRIED BY, one row per scroll out
    tlw.sHead = Label(name .. "SHead", root, FONT_HEAD)
    tlw.sHead:SetText("SCROLLS"); Paint(tlw.sHead, C_FAINT); tlw.sHead:SetDimensions(160, 18)
    tlw.sCarried = Label(name .. "SCarried", root, FONT_HEAD)
    tlw.sCarried:SetText("CARRIED BY"); Paint(tlw.sCarried, C_FAINT); tlw.sCarried:SetDimensions(160, 18)
    tlw.sCarried:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    tlw.srows = {}
    for i = 1, 6 do tlw.srows[i] = MakeRow(name .. "SRow" .. i, root) end
    tlw.hrow = MakeHammerRow(name .. "HRow", root)

    -- Team K:D bar: swords + kills, skull + deaths, ratio on the right.
    tlw.kd = wm:CreateControl(name .. "KD", root, CT_CONTROL)
    tlw.kd:SetDimensions(PW, KD_H)
    tlw.kdBack = Tex(name .. "KDBack", tlw.kd, TEX_WHITE, 1); tlw.kdBack:SetAnchorFill(tlw.kd); Paint(tlw.kdBack, C_BG)
    tlw.swords = Tex(name .. "Swords", tlw.kd, TEX_ICON, 3); tlw.swords:SetDimensions(26, 26); Paint(tlw.swords, C_GOLD)
    tlw.swords:SetAnchor(LEFT, tlw.kd, LEFT, 10, 0)
    tlw.kills = Label(name .. "Kills", tlw.kd, FONT_KD); Paint(tlw.kills, C_GOLD)
    tlw.kills:SetAnchor(LEFT, tlw.swords, RIGHT, 8, 0); tlw.kills:SetDimensions(90, KD_H)
    tlw.skull = Tex(name .. "Skull", tlw.kd, TEX_SKULL, 3); tlw.skull:SetDimensions(24, 24); Paint(tlw.skull, C_TEXT)
    tlw.deaths = Label(name .. "Deaths", tlw.kd, FONT_KD); Paint(tlw.deaths, C_TEXT)
    tlw.deaths:SetAnchor(LEFT, tlw.skull, RIGHT, 8, 0); tlw.deaths:SetDimensions(90, KD_H)
    tlw.ratio = Label(name .. "Ratio", tlw.kd, FONT_KD); Paint(tlw.ratio, C_GOLD)
    tlw.ratio:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    -- 1.7.5 split row: K:D | AP. Divider, AP icon and AP number on the right.
    tlw.kdDiv = Tex(name .. "KDDiv", tlw.kd, TEX_WHITE, 2); tlw.kdDiv:SetDimensions(1, KD_H - 14); Paint(tlw.kdDiv, C_DIV)
    local apIcon = (GetCurrencyGamepadIcon and CURT_ALLIANCE_POINTS) and GetCurrencyGamepadIcon(CURT_ALLIANCE_POINTS) or nil
    if not apIcon or apIcon == "" then apIcon = "EsoUI/Art/currency/gamepad/gp_alliancePoints.dds" end
    tlw.apIcon = Tex(name .. "APIcon", tlw.kd, apIcon, 3); tlw.apIcon:SetDimensions(26, 26)
    tlw.apIcon:SetAnchor(LEFT, tlw.kdDiv, RIGHT, 12, 0)
    tlw.ap = Label(name .. "AP", tlw.kd, FONT_KD); Paint(tlw.ap, C_AP)
    tlw.ap:SetAnchor(LEFT, tlw.apIcon, RIGHT, 8, 0); tlw.ap:SetDimensions(AP_W - 58, KD_H)
    tlw.kdSplit = nil -- set by KD:LayoutKD

    -- FPS and PING: plain text under the K:D, left-aligned, no backing.
    tlw.perf = Label(name .. "Perf", root, FONT_PERF); tlw.perf:SetDimensions(PW - 20, 22)
    tlw.dot = Tex(name .. "Dot", root, TEX_CIRCLE, 3); tlw.dot:SetDimensions(9, 9)

    tlw.pop = Label(name .. "Pop", root, FONT_POP)
    tlw.pop:SetDimensions(PW, 26)
    tlw.pop:SetHidden(true)
    return tlw
end

-- 1.7.5: K:D row with or without the AP half. Re-anchors only on change.
function KD:LayoutKD(split)
    local tlw = self.tlw
    if tlw.kdSplit == split then return end
    tlw.kdSplit = split
    tlw.kdDiv:SetHidden(not split); tlw.apIcon:SetHidden(not split); tlw.ap:SetHidden(not split)
    tlw.skull:ClearAnchors(); tlw.ratio:ClearAnchors(); tlw.kdDiv:ClearAnchors()
    if split then
        tlw.kills:SetDimensions(60, KD_H)
        tlw.skull:SetAnchor(LEFT, tlw.kd, LEFT, 110, 0)
        tlw.deaths:SetDimensions(60, KD_H)
        tlw.kdDiv:SetAnchor(RIGHT, tlw.kd, RIGHT, -AP_W, 0)
        tlw.ratio:SetAnchor(RIGHT, tlw.kdDiv, LEFT, -12, 0); tlw.ratio:SetDimensions(76, KD_H)
    else
        tlw.kills:SetDimensions(90, KD_H)
        tlw.skull:SetAnchor(LEFT, tlw.kd, LEFT, 140, 0)
        tlw.deaths:SetDimensions(90, KD_H)
        tlw.ratio:SetAnchor(RIGHT, tlw.kd, RIGHT, -12, 0); tlw.ratio:SetDimensions(110, KD_H)
    end
end

function KD:CreateDisplay()
    self.tlw = MakePanel(ADDON_NAME .. "_TLW")
    self.tlw:SetHidden(not HudUp())
    self:ApplyLayout()
end

-- 1.3.3: Width setting. Resizes the pieces whose width was set when made;
-- the rest is sized from PW on every draw.
function KD:ApplyWidth()
    PW = math.floor(BASE_W * zo_clamp(tonumber(self.sv.width) or 100, 100, 200) / 100)
    local tlw = self.tlw
    for _, list in ipairs({ tlw.rows, tlw.srows }) do
        for _, r in ipairs(list) do
            r:SetDimensions(PW, ROW_H)
            r.name:SetDimensions(NameW(), ROW_H)
        end
    end
    tlw.hrow:SetDimensions(PW, HAMMER_H)
    tlw.hrow.place:SetDimensions(PW - (8 + ICON + 8) - 10, 20)
    tlw.score:SetDimensions(PW - 110, 20)
    tlw.more:SetDimensions(PW, 20)
    tlw.kd:SetDimensions(PW, KD_H)
    tlw.perf:SetDimensions(PW - 20, 22)
    tlw.pop:SetDimensions(PW, 26)
end

function KD:ApplyLayout()
    local sv = self.sv
    self:ApplyWidth()
    local a = ALIGN[sv.align] or ALIGN.right
    local scale = (sv.scale or 100) / 100
    local x = GuiRoot:GetWidth() * (sv.posX or 99) / 100
    local y = GuiRoot:GetHeight() * (sv.posY or 24) / 100
    local tlw = self.tlw
    tlw:SetScale(scale)
    self.anchorAt = { point = a, x = x / scale, y = y / scale }
    self:PlacePanel()
    self:Render()
end

-- Anchors the panel. With "K:D stays put" (sv.kdAnchor) the Vertical
-- position is where the top of the K:D bar sits, and the war list grows
-- upward from it; otherwise it is the top of the panel and the list grows
-- down. GUESS: anchor offsets are multiplied by the control's own scale,
-- so they are divided back out (anchorAt) to land on the same spot at any size.
function KD:PlacePanel()
    local at, tlw = self.anchorAt, self.tlw
    if not at or not tlw then return end
    local dy = 0
    if self.sv.kdAnchor then dy = -(self.kdTop or 0) end
    if self.placedDy == dy and self.placedAt == at then return end
    self.placedDy, self.placedAt = dy, at
    tlw:ClearAnchors()
    tlw:SetAnchor(at.point.top, GuiRoot, TOPLEFT, at.x, at.y + dy)
end

local function Place(c, parent, y, x)
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x or 0, y)
end

local function AllyCol(al) return ALLY[al] and ALLY[al].fill or C_MUTED end

local function AtLeft(c, r, x, y)
    c:ClearAnchors(); c:SetAnchor(LEFT, r, LEFT, x, y)
end

-- Name, then the flag bars right after the name text.
local function DrawFlagBars(r, flags, nameX, nameW)
    local n = flags and math.min(#flags, MAX_FLAGS) or 0
    for i = 1, MAX_FLAGS do r.bars[i]:Hide(i > n) end
    if n == 0 then return end
    local textW = r.name.GetTextWidth and r.name:GetTextWidth() or nameW
    local x = nameX + math.min(textW, nameW) + 8
    local gap = (n >= 3) and 3 or BAR_GAP  -- three bars sit a little closer
    local total = n * BAR_H + (n - 1) * gap
    for i = 1, n do
        local f, b = flags[i], r.bars[i]
        local y = -total / 2 + (i - 1) * (BAR_H + gap) + BAR_H / 2
        AtLeft(b.glow, r, x - 3, y); AtLeft(b.out, r, x - 1, y); AtLeft(b.base, r, x, y)
        Paint(b.base, Dim(AllyCol(f.owner)))
        if f.taker then
            local w = math.max(2, math.floor(BAR_W * zo_clamp(f.pct or TAKE_EARLY, 0, 1)))
            Paint(b.fill, Dim(AllyCol(f.taker)))
            b.fill:SetDimensions(w, BAR_H); AtLeft(b.fill, r, x, y)
            AtLeft(b.edge, r, x + w - 2, y)
            Paint(b.glow, Dim(AllyCol(f.taker), 0.6))
        end
        b.fill:SetHidden(not f.taker); b.edge:SetHidden(not f.taker); b.glow:SetHidden(not f.taker)
    end
end

local function ResetScrollBits(r)
    r.glow:SetHidden(true); r.home:SetHidden(true); r.tag:SetHidden(true)
    r.tagBg:SetHidden(true); r.carrier:SetHidden(true)
end

function KD:DrawRow(r, row)
    r:SetHidden(false)
    ResetScrollBits(r)
    local ownerAlly = ALLY[row.owner]
    if ownerAlly then Tint(r.tint, ownerAlly.fill, 0.40) else Tint(r.tint, C_MUTED, 0.25) end
    r.icon:SetTexture(row.icon)
    r.icon:SetColor(1, 1, 1, 1)
    local nameX = 8 + ICON + 8
    local nameW = NameW() - ((row.flags and #row.flags > 0) and BAR_SPACE or 0)
    r.name:SetDimensions(nameW, ROW_H)
    r.name:SetText(row.name)
    for _, al in ipairs(ALLIANCES) do
        local n = row.sieges[al] or 0
        r.cols[al]:SetHidden(false)
        r.cols[al]:SetText((n > 0 and not row.ended) and tostring(n) or "")
    end
    r.time:SetText(row.ended and "ended" or Clock(row.since))
    Paint(r.time, row.ended and C_FAINT or C_TEXT)
    DrawFlagBars(r, row.flags, nameX, nameW)
    r:SetAlpha(row.ended and 0.45 or 1)
end

-- 1.4.3 one Elder Scroll, drawn like a keep row (RustedHulk).
function KD:DrawScrollRow(r, row)
    r:SetHidden(false)
    r:SetAlpha(1)
    for i = 1, MAX_FLAGS do r.bars[i]:Hide(true) end
    for _, al in ipairs(ALLIANCES) do r.cols[al]:SetHidden(true) end
    local col = AllyCol(row.holder)
    Tint(r.tint, col, row.flash and 0.6 or 0.40)
    r.icon:SetTexture(row.icon)
    r.icon:SetColor(1, 1, 1, 1)
    local nameX = 8 + ICON + 8
    local tagW = 0
    if row.flash then
        r.tag:SetText(row.flash)
        tagW = math.floor((r.tag.GetTextWidth and r.tag:GetTextWidth() or 90) + 12)
    end
    local nameW = NameW() - CARRIER_EXTRA - 30 - (row.flash and (tagW + 6) or 0)
    r.name:SetDimensions(math.max(nameW, 40), ROW_H)
    r.name:SetText(row.name)
    local textW = r.name.GetTextWidth and r.name:GetTextWidth() or nameW
    local x = nameX + math.min(textW, nameW) + 6
    local a = ALLY[row.home]
    r.home:SetHidden(not a)
    if a then
        r.home:SetText(a.short); Paint(r.home, a.textCol)
        r.home:ClearAnchors(); r.home:SetAnchor(LEFT, r, LEFT, x, 0)
        x = x + 30
    end
    r.glow:SetHidden(not row.flash)
    r.tag:SetHidden(not row.flash); r.tagBg:SetHidden(not row.flash)
    if row.flash then
        Paint(r.glow, Dim(col, 0.55))
        Paint(r.tagBg, Dim(col))
        r.tagBg:SetDimensions(tagW, 20)
        r.tagBg:ClearAnchors(); r.tagBg:SetAnchor(LEFT, r, LEFT, x, 0)
        r.tag:SetDimensions(tagW, 20)
        r.tag:ClearAnchors(); r.tag:SetAnchor(LEFT, r, LEFT, x, 0)
    end
    r.carrier:SetHidden(false)
    r.carrier:SetText(row.right or "")
    Paint(r.carrier, row.right == "dropped" and C_MUTED or C_TEXT)
    r.time:SetText(row.flash and "now" or Clock(row.since))
    Paint(r.time, C_TEXT)
end

-- 1.8.6 The hammer: first line like a scroll row, the place under it.
function KD:DrawHammerRow(r, row)
    r:SetHidden(false)
    local col = AllyCol(row.holder)
    Tint(r.tint, col, row.flash and 0.6 or 0.40)
    r.icon:SetTexture(row.icon)
    r.icon:SetColor(1, 1, 1, 1)
    local nameX = 8 + ICON + 8
    local textW = r.name.GetTextWidth and r.name:GetTextWidth() or 70
    r.name:SetDimensions(textW + 4, ROW_H)
    local x = nameX + textW + 8
    r.glow:SetHidden(not row.flash)
    r.tag:SetHidden(not row.flash); r.tagBg:SetHidden(not row.flash)
    if row.flash then
        local tagW = math.floor((r.tag.GetTextWidth and r.tag:GetTextWidth() or 90) + 12)
        Paint(r.glow, Dim(col, 0.55))
        Paint(r.tagBg, Dim(col))
        r.tagBg:SetDimensions(tagW, 20)
        r.tagBg:ClearAnchors(); r.tagBg:SetAnchor(LEFT, r, LEFT, x, HAMMER_UP)
        r.tag:SetDimensions(tagW, 20)
        r.tag:ClearAnchors(); r.tag:SetAnchor(LEFT, r, LEFT, x, HAMMER_UP)
        x = x + tagW + 8
    end
    r.carrier:SetHidden(false)
    r.carrier:SetDimensions(math.max(PW - x - TIME_W - 14, 60), ROW_H)
    r.carrier:SetText(row.right)
    Paint(r.carrier, row.muted and C_MUTED or C_TEXT)
    r.time:SetText(row.flash and "now" or Clock(row.since))
    r.place:SetText(row.place or "")
end

function KD:Visible()
    if BadBatch and BadBatch.IsEnabled and not BadBatch:IsEnabled() then return false end
    if not self.sv.enabled then return false end
    if not self.sv.warOn and not self.sv.showKD then return false end
    return (not self.sv.pvpOnly) or self:InPvPZone()
end

-- 1.2.9: why the panel is hidden, for the bug-report footer.
function KD:HiddenReason()
    if BadBatch and BadBatch.IsEnabled and not BadBatch:IsEnabled() then return "hidden: All Tools off" end
    if not self.sv.enabled then return "hidden: tool off" end
    if not self.sv.warOn and not self.sv.showKD then return "hidden: war list and K:D both off" end
    if self.sv.pvpOnly and not self:InPvPZone() then return "hidden: not in a PvP zone" end
    return "hidden"
end

function KD:Render()
    local tlw = self.tlw
    if not tlw then return end
    local sv = self.sv
    local show = self:Visible()
    tlw.root:SetHidden(not show)
    self.panelState = show and "drawn" or self:HiddenReason()
    if not show then return end

    local y = 0
    -- War list only where the map has keeps (Cyrodiil, Imperial City).
    local warOn = sv.warOn and ((not IsPlayerInAvAWorld) or IsPlayerInAvAWorld())
    -- WAR header and score line
    local title = warOn and sv.showTitle ~= false   -- 1.4.3 "Show WAR title"
    tlw.head:SetHidden(not title)
    local sc = (warOn and sv.showScore) and self:Scores() or nil
    for i = 1, 3 do tlw.segs[i]:SetHidden(not sc) end
    tlw.score:SetHidden(not sc); tlw.nextIn:SetHidden(not sc)
    if warOn then
        if title then Place(tlw.head, tlw, y); y = y + 22 end
        if sc then
            local x, gap = 0, 2
            local usable = PW - 2 * gap
            for i, al in ipairs(sc.order) do
                local share = sc.sum > 0 and sc.shares[al] / sc.sum or 1 / 3
                local w = (i == 3) and (PW - x) or math.floor(usable * share)
                local s = tlw.segs[i]
                Paint(s, Dim(ALLY[al].fill))
                s:SetDimensions(math.max(w, 1), 4)
                Place(s, tlw, y, x)
                x = x + w + gap
            end
            y = y + 8
            tlw.score:SetText(sc.text); Place(tlw.score, tlw, y)
            tlw.nextIn:SetText(sc.nextText); Place(tlw.nextIn, tlw, y, PW - 110)
            y = y + 24
        end
    end

    -- Column header + rows
    local rows = (warOn and self.war) or {}
    local any = #rows > 0
    tlw.colHead:SetHidden(not (warOn and any))
    for i = 1, 3 do tlw.colLabels[i]:SetHidden(not (warOn and any)) end
    if warOn and any then
        Place(tlw.colHead, tlw, y, 8)
        for i = 1, 3 do
            Place(tlw.colLabels[i], tlw, y, PW - (TIME_W + 10 + (4 - i) * COL_W))
        end
        y = y + 20
    end
    for i, r in ipairs(tlw.rows) do
        local row = rows[i]
        if row then
            self:DrawRow(r, row)
            Place(r, tlw, y)
            y = y + ROW_H + ROW_GAP
        else
            r:SetHidden(true)
        end
    end
    local moreText
    if warOn and not any then
        moreText = "No attacks right now"
    elseif warOn and (rows.hidden or 0) > 0 then
        moreText = string.format("+%d more", rows.hidden)
    end
    tlw.more:SetHidden(not moreText)
    if moreText then
        tlw.more:SetText(moreText); Place(tlw.more, tlw, y, 2); y = y + 22
    end

    -- 1.4.3 SCROLLS: hidden, headings too, while every scroll is home.
    local srows = (warOn and sv.showScrolls ~= false and self.scrollRows) or {}
    local hrow = (warOn and sv.showHammer ~= false and self.hammerRow) or nil   -- 1.8.6
    local anyS = #srows > 0 or hrow ~= nil
    tlw.sHead:SetHidden(not anyS); tlw.sCarried:SetHidden(not anyS)
    if anyS then
        y = y + 6
        tlw.sHead:SetText(not hrow and "SCROLLS" or (#srows > 0 and "HAMMER & SCROLLS" or "HAMMER"))
        Place(tlw.sHead, tlw, y, 8)
        Place(tlw.sCarried, tlw, y, PW - (TIME_W + 14) - 160)
        y = y + 20
    end
    if hrow then
        self:DrawHammerRow(tlw.hrow, hrow)
        Place(tlw.hrow, tlw, y)
        y = y + HAMMER_H + ROW_GAP
    else
        tlw.hrow:SetHidden(true)
    end
    for i, r in ipairs(tlw.srows) do
        local row = srows[i]
        if row then
            self:DrawScrollRow(r, row)
            Place(r, tlw, y)
            y = y + ROW_H + ROW_GAP
        else
            r:SetHidden(true)
        end
    end
    if warOn then y = y + 8 end

    -- Team K:D
    self.kdTop = y
    tlw.kd:SetHidden(not sv.showKD)
    if sv.showKD then
        tlw.kills:SetText(tostring(sv.kills))
        tlw.deaths:SetText(tostring(sv.deaths))
        tlw.ratio:SetText(self:Ratio())
        self:LayoutKD(sv.showAP ~= false)
        if sv.showAP ~= false then tlw.ap:SetText(FormatAP(sv.ap)) end
        Place(tlw.kd, tlw, y)
        y = y + KD_H + 4
    end

    -- FPS and PING
    local perfOn = sv.showPerf
    tlw.perf:SetHidden(not perfOn); tlw.dot:SetHidden(not perfOn)
    if perfOn then
        local fps  = zo_round(GetFramerate and GetFramerate() or 0)
        local ping = zo_round(GetLatency and GetLatency() or 0)
        Place(tlw.dot, tlw, y + 7, 2)
        Paint(tlw.dot, PingColor(ping))
        tlw.perf:SetText(string.format("%d |cB39C90FPS|r   %d |cB39C90PING|r", fps, ping))
        Paint(tlw.perf, C_TEXT)
        Place(tlw.perf, tlw, y - 1, 16)
        y = y + 24
    end

    Place(tlw.pop, tlw, y, 2)
    tlw:SetDimensions(PW, y + 28)
    self:PlacePanel()
end

function KD:UpdateHud()
    if not self.tlw then return end
    local hide = not HudUp()
    if self.tlw:IsHidden() ~= hide then self.tlw:SetHidden(hide) end
end

-- 1.6.3: attack and scroll events ask for a redraw instead of each doing a
-- full map read. In a big fight many arrive at once; the 0.2 s check below
-- turns them into one read.
function KD:HudTick()
    self:UpdateHud()
    if self.redrawWanted then self:Tick() end
end

function KD:Pop(text, color)
    if not self.sv.pops or not self.tlw then return end
    local pop = self.tlw.pop
    pop:SetText(text)
    Paint(pop, color)
    pop:SetHidden(false)
    self.popId = (self.popId or 0) + 1
    local id = self.popId
    zo_callLater(function()
        if self.popId ~= id then return end
        pop:SetHidden(true)
    end, POP_SECONDS * 1000)
end

-- Once a second: rescan the map and redraw (timers, FPS, ping).
-- 1.2.9: errors are caught and shown in the bug-report footer.
function KD:Tick()
    self.redrawWanted = nil
    local ok, err = pcall(self.TickInner, self)
    if not ok then
        self.lastError = tostring(err)
        self.errorCount = (self.errorCount or 0) + 1
    end
end

function KD:TickInner()
    if not self:Visible() then
        if self.tlw then self.tlw.root:SetHidden(true) end
        return
    end
    if self.sv.warOn and ((not IsPlayerInAvAWorld) or IsPlayerInAvAWorld()) then
        -- A map read that fails must not take the K:D down with it.
        -- 1.4.3: flags and scrolls first (the war list uses the flags).
        local okO, errO = pcall(self.ScanObjectives, self)
        if not okO then
            self.objFlags, self.scrollRows, self.hammerRow = nil, nil, nil
            self.lastError = "flags: " .. tostring(errO)
            self.errorCount = (self.errorCount or 0) + 1
        end
        local ok, err = pcall(self.ScanWar, self)
        if not ok then
            self.war = nil
            self.lastError = "war list: " .. tostring(err)
            self.errorCount = (self.errorCount or 0) + 1
        end
    else
        self.war, self.scrollRows, self.hammerRow = nil, nil, nil
    end
    self:Render()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

function KD:OnPlayerActivated()
    local inPvP = self:InPvPZone()
    if self.sv.autoReset == "login" and not self.loginDone then
        self:Reset()
    elseif self.sv.autoReset == "leave" and self.wasInPvP and not inPvP then
        self:Reset()
    end
    self.loginDone = true
    self.wasInPvP = inPvP
    -- New zone: forget attack timers and flag data from the old one.
    self:ResetWarCache()
    self.attackStart, self.endedAt, self.flags = {}, {}, {}
    self.scrollPrev, self.scrollSince, self.scrollFlash, self.scrollsPrimed = {}, {}, {}, nil
    self:Tick()
end

function KD:RegisterEvents()
    local em = EVENT_MANAGER
    if BadBatch and BadBatch.OnEnabledChanged then BadBatch:OnEnabledChanged(function() self:Tick() end) end

    em:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function() self:OnPlayerActivated() end)

    -- Deaths: you, and each group member (two registrations, each filtered).
    em:RegisterForEvent(ADDON_NAME .. "_DeathPlayer", EVENT_UNIT_DEATH_STATE_CHANGED,
        function(_, unitTag, isDead) self:OnDeathState(unitTag, isDead) end)
    em:AddFilterForEvent(ADDON_NAME .. "_DeathPlayer", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    em:RegisterForEvent(ADDON_NAME .. "_DeathGroup", EVENT_UNIT_DEATH_STATE_CHANGED,
        function(_, unitTag, isDead) self:OnDeathState(unitTag, isDead) end)
    em:AddFilterForEvent(ADDON_NAME .. "_DeathGroup", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    -- Kills: the PvP kill feed (if this game version has it).
    if EVENT_PVP_KILL_FEED_DEATH then
        em:RegisterForEvent(ADDON_NAME .. "_Feed", EVENT_PVP_KILL_FEED_DEATH, function(_, ...) self:OnKillFeed(...) end)
        self.feedRegistered = true
    end

    -- 1.7.5: AP earned (your own).
    em:RegisterForEvent(ADDON_NAME .. "_AP", EVENT_ALLIANCE_POINT_UPDATE,
        function(_, _, _, difference, reason) self:OnAPUpdate(difference, reason) end)

    -- War: attack changes redraw within 0.2 s; the 1 s tick does the rest.
    if EVENT_KEEP_UNDER_ATTACK_CHANGED then
        em:RegisterForEvent(ADDON_NAME .. "_Attack", EVENT_KEEP_UNDER_ATTACK_CHANGED, function() self.redrawWanted = true end)
    end
    if EVENT_CAPTURE_AREA_STATUS then
        em:RegisterForEvent(ADDON_NAME .. "_Flag", EVENT_CAPTURE_AREA_STATUS, function(_, ...)
            self:OnCaptureStatus(...)
            self.flagSeen = (self.flagSeen or 0) + 1
        end)
    end
    -- 1.4.3: a scroll picked up, dropped, returned or captured redraws at once.
    if EVENT_ARTIFACT_SCROLL_STATE_CHANGED then
        em:RegisterForEvent(ADDON_NAME .. "_Scroll", EVENT_ARTIFACT_SCROLL_STATE_CHANGED, function() self.redrawWanted = true end)
    end
    -- 1.8.6: the hammer picked up, dropped, revealed or gone.
    if EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_STATE_CHANGED then
        em:RegisterForEvent(ADDON_NAME .. "_Hammer", EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_STATE_CHANGED, function(_, ...) self:OnHammer(...) end)
    end
    if EVENT_ARTIFACT_CONTROL_STATE then
        em:RegisterForEvent(ADDON_NAME .. "_Artifact", EVENT_ARTIFACT_CONTROL_STATE, function(_, ...)
            local ok, err = pcall(self.OnArtifact, self, ...)
            if not ok then self.lastError = "scroll event: " .. tostring(err) end
            self.redrawWanted = true
        end)
    end
    if EVENT_HIDE_OBJECTIVE_STATUS then
        em:RegisterForEvent(ADDON_NAME .. "_FlagHide", EVENT_HIDE_OBJECTIVE_STATUS, function() self.flags = {} end)
    end

    -- Hide in menus: on every scene change, and a quick check as a backup.
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function() self:UpdateHud() end)
    end
    em:RegisterForUpdate(ADDON_NAME .. "_Hud", 200, function() self:HudTick() end)
    em:RegisterForUpdate(ADDON_NAME .. "_Tick", 1000, function() self:Tick() end)

    -- Your own killing blows (diagnostic count only).
    if ACTION_RESULT_KILLING_BLOW then
        em:RegisterForEvent(ADDON_NAME .. "_KB", EVENT_COMBAT_EVENT, function(...) self:OnKillingBlow(...) end)
        em:AddFilterForEvent(ADDON_NAME .. "_KB", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_KILLING_BLOW)
    end
end

---------------------------------------------------------------------------
-- Settings (Bad Batch menu)
---------------------------------------------------------------------------

local function SinceText(stamp)
    if not stamp or stamp == 0 then return "not started" end
    local mins = math.floor(GetDiffBetweenTimeStamps(GetTimeStamp(), stamp) / 60)
    if mins < 60 then return string.format("%d min ago", mins) end
    return string.format("%d h %d min ago", math.floor(mins / 60), mins % 60)
end

function KD:RegisterBadBatchMenu()
    if not (BadBatch and BadBatch.RegisterTool) then return end
    local sv, def = self.sv, self.defaults
    local function Off() return not sv.enabled end
    local function WarOff() return not sv.enabled or not sv.warOn end
    local function KDOff() return not sv.enabled or not sv.showKD end
    local function Redraw() self:Tick() end

    -- Reset asks for a second press within 3 seconds.
    local resetOpt
    resetOpt = {
        type = "button", label = "Reset K:D", buttonText = "RESET",
        tooltip = "Sets team kills and deaths back to 0. Press once, then again within 3 seconds to confirm.",
        onClick = function()
            if self.confirmUntil and GetFrameTimeMilliseconds() < self.confirmUntil then
                self.confirmUntil = nil
                resetOpt.buttonText = "RESET"
                self:Reset()
                if PlaySound and SOUNDS and SOUNDS.GAMEPAD_MENU_FORWARD then PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD) end
                return
            end
            self.confirmUntil = GetFrameTimeMilliseconds() + CONFIRM_MS
            resetOpt.buttonText = "PRESS AGAIN"
            zo_callLater(function()
                if self.confirmUntil and GetFrameTimeMilliseconds() >= self.confirmUntil then
                    self.confirmUntil = nil
                    resetOpt.buttonText = "RESET"
                    if BadBatch.Refresh then BadBatch:Refresh() end
                end
            end, CONFIRM_MS + 50)
        end,
        disabled = KDOff,
    }

    local alignChoices = {}
    for _, key in ipairs(ALIGN_ORDER) do
        alignChoices[#alignChoices + 1] = { name = ALIGN[key].name, data = key }
    end

    local function PlaceToggle(key, label, tip)
        return { type = "toggle", label = label, default = def[key], tooltip = tip,
                 get = function() return sv[key] end,
                 set = function(v) sv[key] = v; Redraw() end,
                 disabled = WarOff }
    end

    BadBatch:RegisterTool({
        id = "kdcounter",
        icon = TEX_ICON,
        name = "War Analytics",
        order = 40,
        isOn = function() return sv.enabled end,
        description = "Shows every keep, outpost, town and resource under attack, who is sieging it and for how long, plus the campaign score and your team's K:D.",
        pages = {
            {
                name = "War list",
                description = "Places under attack anywhere on the map, from every alliance.",
                options = {
                    { type = "toggle", label = "Enabled", default = def.enabled,
                      tooltip = "Shows the War Analytics panel.",
                      get = function() return sv.enabled end,
                      set = function(v) sv.enabled = v; Redraw() end },
                    { type = "toggle", label = "Show war list", default = def.warOn,
                      tooltip = "Lists places under attack, with siege per alliance and time under attack.",
                      get = function() return sv.warOn end,
                      set = function(v) sv.warOn = v; Redraw() end,
                      disabled = Off },
                    PlaceToggle("showKeeps", "Keeps", "Lists keeps under attack."),
                    PlaceToggle("showOutposts", "Outposts", "Lists outposts under attack."),
                    PlaceToggle("showTowns", "Towns", "Lists towns under attack."),
                    PlaceToggle("showResources", "Resources", "Lists farms, mines and lumber mills under attack."),
                    PlaceToggle("showDistricts", "Imperial City districts", "Lists Imperial City districts under attack."),
                    { type = "choice", label = "Rows", default = def.rows,
                      tooltip = "How many places to show. The rest are counted in a +N more line.",
                      choices = { { name = "4", data = 4 }, { name = "6", data = 6 }, { name = "8", data = 8 } },
                      get = function() return sv.rows end,
                      set = function(v) sv.rows = v; Redraw() end,
                      disabled = WarOff },
                    PlaceToggle("showTitle", "Show WAR title", "Shows the WAR heading at the top. Off moves the score line up."),
                    PlaceToggle("showScrolls", "Elder Scrolls", "Lists each Elder Scroll that is carried or dropped, with who has it. Its row lights up for 6 seconds when it is taken, dropped, returned or captured."),
                    PlaceToggle("showHammer", "Hammer (Volendrung)", "Shows who has the hammer, the nearest keep, and for how long. Its row lights up for 6 seconds when it is picked up."),
                    PlaceToggle("showScore", "Score line", "Shows each alliance's campaign score and the time to the next score."),
                    PlaceToggle("keepEnded", "Keep ended attacks for a minute", "A place that is no longer under attack stays on the list, faded, for one minute."),
                    { type = "info", label = "Places tracked", diag = true, value = function()
                        return string.format("%d, %d listed", self.keepsTracked or 0, self.war and #self.war or 0) end },
                    { type = "info", label = "Flag updates seen", diag = true, value = function()
                        return tostring(self.flagSeen or 0) end },
                    { type = "info", label = "Flags", diag = true, value = function()
                        return self:FlagCountText() end },
                    { type = "info", label = "Flags here", diag = true, value = function()
                        return self:FlagsHereText() end },
                    { type = "info", label = "Scrolls", diag = true, value = function()
                        return self:ScrollText() end },
                    { type = "info", label = "Hammer", diag = true, value = function()
                        return self:HammerText() end },
                    { type = "info", label = "Panel", diag = true, value = function()
                        local t = self.tlw
                        local onScreen = t and not t:IsHidden() and "on" or "off"
                        return string.format("%s, HUD %s, at %d%% / %d%%", self.panelState or "not drawn yet", onScreen, sv.posX or 0, sv.posY or 0) end },
                    { type = "info", label = "Problems", diag = true, value = function()
                        if not self.lastError then return "none" end
                        return string.format("%d: %s", self.errorCount or 0, self.lastError) end },
                },
            },
            {
                name = "K:D",
                description = "Your team's kills and deaths, with the ratio.",
                options = {
                    { type = "toggle", label = "Show K:D", default = def.showKD,
                      tooltip = "Shows team kills, deaths and the K:D ratio under the war list.",
                      get = function() return sv.showKD end,
                      set = function(v) sv.showKD = v; Redraw() end,
                      disabled = Off },
                    { type = "toggle", label = "Show AP", default = def.showAP,
                      tooltip = "Shows the Alliance Points you earned since the last reset, at the right end of the K:D row.",
                      get = function() return sv.showAP ~= false end,
                      set = function(v) sv.showAP = v; Redraw() end,
                      disabled = KDOff },
                    resetOpt,
                    { type = "choice", label = "Auto reset", default = def.autoReset,
                      tooltip = "Resets the K:D for you. Never keeps it until you press Reset.",
                      choices = {
                          { name = "Never", data = "never" },
                          { name = "On leaving Cyrodiil", data = "leave" },
                          { name = "Each login", data = "login" },
                      },
                      get = function() return sv.autoReset end,
                      set = function(v) sv.autoReset = v end,
                      disabled = KDOff },
                    { type = "toggle", label = "Kill and death pop-ups", default = def.pops,
                      tooltip = "Shows +1 KILL or +1 DEATH under the panel for 2 seconds.",
                      get = function() return sv.pops end,
                      set = function(v) sv.pops = v end,
                      disabled = KDOff },
                    { type = "toggle", label = "Show FPS and PING", default = def.showPerf,
                      tooltip = "Shows your frame rate and ping under the K:D. The dot is green under 100 ms, gold up to 200 ms, red above.",
                      get = function() return sv.showPerf end,
                      set = function(v) sv.showPerf = v; Redraw() end,
                      disabled = Off },
                    { type = "info", label = "Counting since", diag = true, value = function() return SinceText(sv.since) end },
                    { type = "info", label = "AP", diag = true, value = function()
                        return string.format("%d earned, %d updates heard", tonumber(sv.ap) or 0, KD.apHeard or 0) end },
                    { type = "info", label = "Mine", diag = true, value = function()
                        return string.format("%d kills, %d deaths", sv.myKills, sv.myDeaths) end },
                    { type = "info", label = "Kill feed events seen", diag = true, value = function()
                        if not self.feedRegistered then return "not available" end
                        return tostring(self.feedSeen or 0) end },
                },
            },
            {
                name = "Display",
                description = "Where the panel sits and how big it is.",
                options = {
                    { type = "choice", label = "Alignment", default = def.align,
                      tooltip = "Which edge of the panel sits at the horizontal position: left edge, centre or right edge.",
                      choices = alignChoices,
                      get = function() return sv.align end,
                      set = function(v) sv.align = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "slider", label = "Horizontal position", default = def.posX, min = 0, max = 100, step = 1, unit = "%",
                      tooltip = "Left to right across the screen. 0 is the left edge, 50 the middle, 100 the right edge.",
                      get = function() return sv.posX end,
                      set = function(v) sv.posX = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "slider", label = "Vertical position", default = def.posY, min = 0, max = 95, step = 1, unit = "%",
                      tooltip = "Top to bottom. 0 is the top edge. With K:D stays put on, this is where the K:D sits; otherwise it is the top of the panel.",
                      get = function() return sv.posY end,
                      set = function(v) sv.posY = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "toggle", label = "K:D stays put", default = def.kdAnchor,
                      tooltip = "On: the K:D never moves and new war list rows push the list up. Vertical position then sets where the K:D sits. Off: the list grows down and pushes the K:D down.",
                      get = function() return sv.kdAnchor end,
                      set = function(v) sv.kdAnchor = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "slider", label = "Width", default = def.width, min = 100, max = 200, step = 10, unit = "%",
                      tooltip = "Makes the panel wider without making the text bigger, so long place names fit.",
                      get = function() return sv.width end,
                      set = function(v) sv.width = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "slider", label = "Size", default = def.scale, min = 60, max = 150, step = 10, unit = "%",
                      tooltip = "How big the panel is.",
                      get = function() return sv.scale end,
                      set = function(v) sv.scale = v; self:ApplyLayout() end,
                      disabled = Off },
                    { type = "toggle", label = "Only in PvP zones", default = def.pvpOnly,
                      tooltip = "Shows only in Cyrodiil, Imperial City and battlegrounds.",
                      get = function() return sv.pvpOnly end,
                      set = function(v) sv.pvpOnly = v; Redraw() end,
                      disabled = Off },
                },
            },
        },
    })
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function KD:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("KDCounter_SV", SV_VERSION, nil, self.defaults)
    local sv = self.sv
    sv.position = nil
    sv.countMode = "group" -- 1.2.1: Team K:D only
    -- 1.2.1: the small chip became a taller panel. Move it once to the
    -- new spot (right side, under the minimap area); the sliders still work.
    -- 1.2.9: default moved to the left side (RustedHulk); applied once.
    if (sv.warLayout or 0) < 2 then
        sv.align, sv.posX, sv.posY = self.defaults.align, self.defaults.posX, self.defaults.posY
        sv.warLayout = 2
    end
    -- 1.3.1: Vertical position now marks the K:D (the list grows up from it).
    -- Keep the K:D roughly where it sat under a full list: move it down once.
    if sv.warLayout < 3 then
        if sv.kdAnchor then sv.posY = zo_clamp((sv.posY or 24) + 30, 0, 95) end
        sv.warLayout = 3
    end
    if not ALIGN[sv.align] then sv.align = self.defaults.align end
    sv.posX = zo_clamp(tonumber(sv.posX) or self.defaults.posX, 0, 100)
    sv.posY = zo_clamp(tonumber(sv.posY) or self.defaults.posY, 0, 95)
    if sv.rows ~= 4 and sv.rows ~= 6 and sv.rows ~= 8 then sv.rows = 6 end

    self:CreateDisplay()
    self:RegisterBadBatchMenu()
    self:RegisterEvents()

    SLASH_COMMANDS["/kdreset"] = function() self:Reset() end
end

-- Bundled in the Bad Batch add-on: wait for "BadBatch" to load.
local HOST_ADDON = "BadBatch"

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= HOST_ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    KD:Initialize()
end)
