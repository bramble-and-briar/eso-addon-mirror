local PvPUA = PvPUAPatch
local U = PvPUA.util
local wm = U.wm

--------------------------------------------------
-- Imperial City Boss Rings (Patch)
--------------------------------------------------
-- In an Imperial City campaign the list always shows the six districts, clockwise round the city from
-- Memorial at the top, each row with its usual battle information and one extra slot: a hexagon whose white side
-- says where the district lies (the other five are gray), and inside it a ring for the district's
-- Patrolling Horror. The side is yellow instead of white on the row of the district the player is in.
--     blue ring    the boss was seen alive. Full for as long as it is in view; out of view it drains
--                  over 15 minutes from the last sighting, then the slot is empty (nothing is known)
--     green ring   the boss is dead and the kill was seen; the ring drains over the respawn time (15 minutes)
--     amber ring   a body was found and the time of the kill is unknown; the ring drains over the respawn
--                  time from the moment the body was found, which is the latest the boss can be back.
--                  Past that it grows again in amber over 15 minutes and then is gone: when the boss
--                  came back was never known, so nothing is called due
--     red ring     the respawn time of a kill that was seen has passed; the ring fills over the next
--                  15 minutes and stays full
--     no ring      nothing seen, or what was seen had run out when Imperial City was entered
-- No text and no boss names. A draining ring opens clockwise from the top; a filling one grows
-- clockwise from the top.
-- Off until switched on (Appearance > IC Boss Timers).
--
-- A body says a boss died and nothing more. It can lie there long after the next boss is up, and its
-- going says nothing either (James, 2026-12-03, who saw one beside the next boss: "if a body
-- disappeared ... it's not really indicative of anything except that you pretty much left Imperial
-- City"). So a boss's body is counted once, the first time it is seen: see Kill. (5.23.0 to 5.28.0
-- marked a found body in the world and cut its ring to 5 minutes when it was gone; both are removed.)
--
-- What counts as a sighting (all by unit name, English client):
--   - a death in the combat feed (EVENT_COMBAT_EVENT, filtered to the two "died" results)
--   - a boss unit tag (boss1..) or the unit under the reticle dying (EVENT_UNIT_DEATH_STATE_CHANGED)
--   - a boss unit tag or the unit under the reticle, read every tick and when either changes: alive
--     (blue, whatever ring was there), or a body. A body seen for the first time starts the amber
--     ring, 15 minutes from then; with that boss seen alive in the seconds before it is a seen kill
--     (green). Seen again it changes nothing.
--
-- What was seen lives in the saved variables themselves, per campaign (the CP and the no-CP Imperial
-- City each keep their own) and stamped with the wall clock, so rings survive a reload and a relog.
-- The saved variables are the account's, so every character of the account resumes the same rings.
-- A crash gives back what the game last wrote. A console writes at a loading screen, a
-- reload, a logout and when certain menus close, and otherwise only when its autosave is marked dirty,
-- so every change of a ring (a kill, a body found, a boss newly seen alive) marks it:
-- see AskSave. The saved table carries the time of its last tick, so the Debug Log says at each UI
-- load how old the state it found is. On entering
-- Imperial City a full red ring, an amber one past its growing and a blue one that has run out are
-- dropped. Nothing runs outside an Imperial City campaign: the events are registered on entering and
-- removed on leaving, and the tick rides the list's own 1 s update.
local ICB = {}
PvPUA.icBosses = ICB
local NS = PvPUA.name .. "_ICB"

local RESPAWN_S           = 15 * 60
local EVENT_RESPAWN_S     = 450     -- 7:30 in PvP events (Whitestrake's Mayhem): Settings > IC Boss Event Respawn
local OVERDUE_S           = 15 * 60 -- past the respawn time: the red ring is full after this long, the amber one gone
local ALIVE_S             = 15 * 60 -- the blue ring is empty this long after the boss was last seen alive
local ALIVE_LOG_GAP_S     = 60      -- seen alive again after this long out of view: a Debug Log line
local KILL_DEDUPE_S       = 90      -- one death reaches us through several signals
local ALIVE_AFTER_KILL_S  = 20      -- a dying boss can still read alive for a moment
local WATCHED_S           = 10      -- seen alive this recently: its body found now died just now
local PRIORITY_SAVE_GAP_S = 30
local HEX_INSET           = 1       -- px between the hexagon's frame and the row's top and bottom
local RING_INSET          = 6       -- px between the ring's frame and the row's top and bottom
local SLOT_GAP            = 6       -- px between the flag bar and the hexagon's frame
local TRACK_ALPHA         = 0.25    -- the whole ring, faint, under the part that is drawn full
-- Two white sheets (tools/make_ring_textures.py).
-- ring.dds, FRAME_COLS x FRAME_COLS frames: frame n is the arc n / FRAMES of the way round, clockwise
-- from the top, with round ends; the last frame is the whole ring.
-- hex.dds, HEX_COLS x HEX_COLS frames: frame 1 is a hexagon lying on a flat side, frames 2..7 its six
-- sides alone, clockwise from the top one, which is the order of DISTRICTS.
local TEXTURE             = "PvPUAPatch/Textures/ring.dds"
local FRAME_COLS          = 8
local FRAMES              = FRAME_COLS * FRAME_COLS
local HEX_TEXTURE         = "PvPUAPatch/Textures/hex.dds"
local HEX_COLS            = 4
local HEX_GRAY            = { 0.45, 0.45, 0.45 }
local SIDE_THERE          = { 1.00, 1.00, 1.00 } -- the district's side of its hexagon
local SIDE_HERE           = { 1.00, 0.92, 0.10 } -- the same, on the row of the district the player is in

-- RING_AMBER_PAST: a body found whose respawn time has passed, growing where RING_AMBER drains.
local RING_NONE, RING_GREEN, RING_RED, RING_BLUE, RING_AMBER, RING_AMBER_PAST = 0, 1, 2, 3, 4, 5
ICB.RING_NONE, ICB.RING_GREEN, ICB.RING_RED, ICB.RING_BLUE, ICB.RING_AMBER = RING_NONE, RING_GREEN, RING_RED, RING_BLUE, RING_AMBER
ICB.RING_AMBER_PAST = RING_AMBER_PAST
local RING_COLOR = {
    [RING_GREEN] = { 0.24, 0.88, 0.29 },
    [RING_RED]   = { 1.00, 0.27, 0.23 },
    [RING_BLUE]  = { 0.25, 0.60, 1.00 },
    [RING_AMBER] = { 1.00, 0.55, 0.10 }, -- toward orange, to stand apart from the yellow side
}
RING_COLOR[RING_AMBER_PAST] = RING_COLOR[RING_AMBER]
local RING_GROWS = { [RING_RED] = true, [RING_AMBER_PAST] = true } -- the others drain

-- Clockwise round the city from Memorial due north, as the game's map shows it, which is the order of
-- the rows and of the hexagon's sides. name: as PvPUA names the district's keep (InitDistricts), which is how a row finds
-- its district.
local DISTRICTS = {
    { key = "memorial",     name = "Memorial",      bosses = { "Nunatak", "Volghass" } },                              -- north
    { key = "arena",        name = "Arena",         bosses = { "Glorgoloch the Destroyer", "King Khrogo" } },          -- north-east
    { key = "arboretum",    name = "Arboretum",     bosses = { "Lady Malygda", "Ysenda Resplendent" } },               -- south-east
    { key = "temple",       name = "Temple",        bosses = { "Immolator Charr", "Mazaluhad" } },                     -- south
    { key = "nobles",       name = "Nobles",        bosses = { "Amoncrul", "Baron Thirsk" } },                         -- south-west
    { key = "elvenGardens", name = "Elven Gardens", bosses = { "The Screeching Matron", "Zoal the Ever-Wakeful" } },   -- north-west
}
ICB.districts = DISTRICTS

-- Boss name -> district index * 10 + boss index: one number, so a lookup allocates nothing.
local BOSS_CODE = {}
for i = 1, #DISTRICTS do
    for b = 1, #DISTRICTS[i].bosses do
        BOSS_CODE[DISTRICTS[i].bosses[b]] = i * 10 + b
    end
end
BOSS_CODE["Screeching Matron"] = BOSS_CODE["The Screeching Matron"] -- the game drops the article at times

local BOSS_TAG_FIRST = BOSS_RANK_ITERATION_BEGIN or 1
local BOSS_TAG_LAST  = BOSS_RANK_ITERATION_END or 12
local BOSS_TAGS, BOSS_TAG_LOG_KEYS = {}, {}
for i = BOSS_TAG_FIRST, BOSS_TAG_LAST do
    BOSS_TAGS[i] = "boss" .. i
    BOSS_TAG_LOG_KEYS[i] = "icbTag" .. i
end
local BODY_LOG_KEYS = {}
for i = 1, #DISTRICTS do BODY_LOG_KEYS[i] = "icbBody" .. i end

local function DLog(...)
    if PvPUA.DLog then PvPUA.DLog(...) end
end

local function DLogChange(...)
    if PvPUA.DLogChange then PvPUA.DLogChange(...) end
end

-- A unit name as the game hands it over ("King Khrogo", or "Name^M" with grammar markup).
local function Lookup(name)
    if name == nil or name == "" then return nil end
    local code = BOSS_CODE[name]
    if code ~= nil then return code end
    local caret = string.find(name, "^", 1, true)
    if caret ~= nil and caret > 1 then
        return BOSS_CODE[string.sub(name, 1, caret - 1)]
    end
    return nil
end
ICB.Lookup = Lookup

function ICB:Enabled()
    local sv = PvPUA.savedVariables
    return sv ~= nil and sv.icBossTimers == true
end

function ICB:RespawnSeconds()
    local sv = PvPUA.savedVariables
    if sv ~= nil and sv.icBossEventRespawn == true then return EVENT_RESPAWN_S end
    return RESPAWN_S
end

--------------------------------------------------
-- State: the saved table is the state
--------------------------------------------------
-- savedVariables.icBossState = { campaigns = { ["<server>/<campaign id>"] = { [districtKey] = st } } }
-- st = { k = killed at, body = true when that is the time a body was found (the kill unseen),
--        a = last seen alive at, b = which of the district's two bosses that sighting, dead or alive,
--        was of (0: not on record), known = { when the first boss's body was counted, the second's } }
-- At most one of k and a is set (the later sighting); 0 is unset.
-- The store itself also holds beat = the last tick's time and asked = the last priority save request's,
-- for the Debug Log line at the first attach of a UI load.
-- `entering` is true when Imperial City is being entered (as against a second zone check during the
-- same stay): only then are full red rings and run-out blue ones dropped, in every campaign, and with
-- them a campaign that has no ring left; and the bodies counted are forgotten, so the first body seen
-- on coming back counts (James takes bodies to be cleared when Imperial City is left).
function ICB:Attach(entering)
    local sv = PvPUA.savedVariables
    local now = GetTimeStamp()
    local store = sv.icBossState
    if type(store) ~= "table" or type(store.campaigns) ~= "table" then
        store = { campaigns = {} }
        sv.icBossState = store
    end
    local full = self:RespawnSeconds() + OVERDUE_S
    for campaignKey, seen in pairs(store.campaigns) do
        local live = false
        if type(seen) == "table" then
            for i = 1, #DISTRICTS do
                local key = DISTRICTS[i].key
                local st = seen[key]
                if type(st) ~= "table" then st = {} end
                st.k = tonumber(st.k) or 0
                st.a = tonumber(st.a) or 0
                if st.k > now then st.k = 0 end -- a stamp from the future (clock set back) says nothing
                if st.a > now or st.k > 0 then st.a = 0 end
                if entering and st.k > 0 and now - st.k >= full then st.k = 0 end
                if entering and st.a > 0 and now - st.a >= ALIVE_S then st.a = 0 end
                st.body = st.k > 0 and st.body == true
                st.b = (st.k > 0 or st.a > 0) and tonumber(st.b) or 0
                local known = st.known
                if entering or type(known) ~= "table" then known = {} end
                st.known = { tonumber(known[1]) or 0, tonumber(known[2]) or 0 }
                st.spot = nil -- 5.23.0 to 5.28.0: where a found body lay
                seen[key] = st
                if st.k > 0 or st.a > 0 then live = true end
            end
        end
        if entering and not live then store.campaigns[campaignKey] = nil end
    end
    local campaignKey = tostring(GetWorldName()) .. "/" .. tostring(GetCurrentCampaignId())
    local seen = store.campaigns[campaignKey]
    if type(seen) ~= "table" then
        seen = {}
        for i = 1, #DISTRICTS do seen[DISTRICTS[i].key] = { k = 0, body = false, b = 0, a = 0, known = { 0, 0 } } end
        store.campaigns[campaignKey] = seen
    end
    if self.campaignKey ~= campaignKey then DLog("ICB campaign %s", campaignKey) end
    if self.store == nil then
        -- The first attach of this UI load: what the game had on disk. After a reload or a logout in Imperial
        -- City the last tick is the moment of leaving; after a crash it is the game's last write.
        local rings = 0
        for i = 1, #DISTRICTS do
            local st = seen[DISTRICTS[i].key]
            if st.k > 0 or st.a > 0 then rings = rings + 1 end
        end
        local beat, asked = tonumber(store.beat), tonumber(store.asked)
        if beat == nil then
            DLog("ICB saved state: no tick on record, %d of 6 districts with a sighting", rings)
        else
            DLog("ICB saved state: its last tick came %d s before this UI load%s, %d of 6 districts with a sighting", now - beat,
                 asked and string.format(" and %d s after the last priority save request", math.max(0, beat - asked)) or "", rings)
        end
    end
    self.store, self.seen, self.campaignKey = store, seen, campaignKey
end

-- Asks the game to write the saved variables soon, so what was just seen outlives a crash. Asked at
-- most every PRIORITY_SAVE_GAP_S: a request inside the gap is owed, and the tick makes it once the gap is over.
--
-- On a console the add-ons' saved variables go to disk with the game's own save data, and that is
-- written when the game calls SavePlayerConsoleProfile: at a loading screen, and when certain menus
-- close (the world map, notifications, the inventory ...). In play with no menu opened nothing is
-- written, whatever priority was asked for (Error Catcher's log, 2026-12-03: 14 minutes and 29
-- requests in Imperial City without a write, then one as the map closed, then a crash). The game also
-- has an autosave of its own, ZO_AutoSaving_Console (the global AUTO_SAVING): once a minute, when it
-- was marked dirty, it calls SavePlayerConsoleProfile from the game's own code. Marking it dirty is
-- what the game's own UI does after changing a saved variable of its own on a console
-- (DeathRecap:SetWindowOpen), and it is the request made here; the priority save request goes with
-- it, so this add-on's file is first in line.
local function AskSave(now)
    if ICB.saveAskedAt ~= nil and now - ICB.saveAskedAt < PRIORITY_SAVE_GAP_S then
        ICB.saveOwed = true
        return
    end
    ICB.saveAskedAt, ICB.saveOwed = now, false
    if ICB.store ~= nil then ICB.store.asked = now end
    local manager = GetAddOnManager and GetAddOnManager()
    if manager and manager.RequestAddOnSavedVariablesPrioritySave then
        pcall(manager.RequestAddOnSavedVariablesPrioritySave, manager, PvPUA.name)
    end
    local autoSaving = rawget(_G, "AUTO_SAVING")
    if type(autoSaving) == "table" and type(autoSaving.MarkDirty) == "function" then
        pcall(autoSaving.MarkDirty, autoSaving)
    end
end

-- isBody: the unit was found dead (a tag or the reticle), as against a death reported as it happened.
--
-- A boss's body is counted once, the first time it is seen, and known from then on: for as long as
-- its ring can be on the list (the respawn time and OVERDUE_S after it), or until Imperial City is
-- entered anew. A body seen for the first time is
--   the running ring's own, when the ring is for that boss: the ring stays as it is;
--   an old one, when the district's other boss is known to be up or to have died less than a respawn
--     time ago (seen alive that recently, or its kill seen): this boss cannot have come back and died
--     since. Nothing changes;
--   otherwise a death: amber, 15 minutes from now, the latest the boss can be back; green when this
--     boss was seen alive in the seconds before. Under an amber ring for the other boss too, whose
--     time was never known: the ring starts anew.
-- A death that was seen leaves its body known.
function ICB:Kill(code, now, source, isBody)
    local i, b = math.floor(code / 10), code % 10
    local st = self.seen[DISTRICTS[i].key]
    if st.k > 0 and now - st.k < KILL_DEDUPE_S then return false end
    local respawn = self:RespawnSeconds()
    local watched = false
    if isBody then
        if st.known[b] > 0 and now - st.known[b] < respawn + OVERDUE_S then return false end
        st.known[b] = now
        if st.b == 0 or st.b == b then
            if st.k > 0 and now - st.k < respawn then return false end
            watched = st.a > 0 and now - st.a <= WATCHED_S
        elseif (st.a > 0 and now - st.a < respawn) or (st.k > 0 and not st.body and now - st.k < respawn) then
            DLog("ICB body %s: %s, an old one: %s %s %d s ago", DISTRICTS[i].name, DISTRICTS[i].bosses[b], DISTRICTS[i].bosses[st.b],
                 st.a > 0 and "was seen alive" or "died", now - math.max(st.a, st.k))
            return false
        end
    else
        st.known[b] = now
    end
    st.body = isBody and not watched
    st.k = now
    st.b = b
    st.a = 0
    DLog("ICB kill %s: %s via %s%s", DISTRICTS[i].name, DISTRICTS[i].bosses[b], tostring(source),
         st.body and " (body found, time of the kill unknown)" or "")
    AskSave(now)
    return true
end
function ICB:Alive(code, now, source)
    local i, b = math.floor(code / 10), code % 10
    local st = self.seen[DISTRICTS[i].key]
    if st.k > 0 and now - st.k < ALIVE_AFTER_KILL_S then return false end
    -- A sighting that changes the ring (not one more tick of a boss kept in view) is worth a save.
    if st.k > 0 then
        DLog("ICB alive %s: %s via %s, %d s after %s", DISTRICTS[i].name, DISTRICTS[i].bosses[b], tostring(source), now - st.k,
             st.body and "its body was found" or "its kill")
        AskSave(now)
    elseif st.a == 0 or now - st.a > ALIVE_LOG_GAP_S then
        DLog("ICB alive %s: %s via %s", DISTRICTS[i].name, DISTRICTS[i].bosses[b], tostring(source))
        AskSave(now)
    end
    st.a = now
    st.k = 0
    st.b = b
    st.body = false
    return true
end

-- The ring of district i: its kind, and the share of the ring drawn full (0..1).
function ICB:Ring(i, now)
    local st = self.seen[DISTRICTS[i].key]
    if st.k > 0 then
        local respawn = self:RespawnSeconds()
        local since = now - st.k
        if since < respawn then return st.body and RING_AMBER or RING_GREEN, (respawn - since) / respawn end
        local overdue = since - respawn
        if st.body then
            -- A body found: when the boss came back was never known, so the ring grows in amber and then goes.
            if overdue >= OVERDUE_S then return RING_NONE, 0 end
            return RING_AMBER_PAST, overdue / OVERDUE_S
        end
        if overdue >= OVERDUE_S then return RING_RED, 1 end
        return RING_RED, overdue / OVERDUE_S
    end
    if st.a > 0 and now - st.a < ALIVE_S then return RING_BLUE, (ALIVE_S - (now - st.a)) / ALIVE_S end
    return RING_NONE, 0
end

--------------------------------------------------
-- Sightings
--------------------------------------------------
local function OnCombatDied(_, result, _, _, _, _, _, _, targetName)
    local code = Lookup(targetName)
    if code == nil then return end
    ICB:Kill(code, GetTimeStamp(), result == ACTION_RESULT_DIED_XP and "combat (xp)" or "combat", false)
end

-- Reads one unit: a tracked boss counts as seen, alive or as a body. Returns its name and boss code.
local function SeeUnit(unitTag, now)
    local name = GetUnitName(unitTag)
    local code = Lookup(name)
    if code == nil then return name, nil end
    if IsUnitDead(unitTag) then
        ICB:Kill(code, now, unitTag, true)
        local i = math.floor(code / 10)
        ICB:LogBody(i, now)
    else
        ICB:Alive(code, now, unitTag)
    end
    return name, code
end

-- Field measurement, Debug Log only: how long a boss's body stays. One line per whole minute a body
-- is still seen after its kill (or after it was found), which bounds how old a found body can be.
function ICB:LogBody(i, now)
    local st = self.seen[DISTRICTS[i].key]
    if st.k == 0 then return end
    local minutes = math.floor((now - st.k) / 60)
    if minutes < 1 then return end
    DLogChange(BODY_LOG_KEYS[i], st.k * 100 + minutes, "ICB body %s still there %d min after %s", DISTRICTS[i].name, minutes,
               st.body and "it was found" or "its kill")
end

function ICB:ScanBossTags(now)
    for i = BOSS_TAG_FIRST, BOSS_TAG_LAST do
        local tag = BOSS_TAGS[i]
        if DoesUnitExist(tag) then
            local name = SeeUnit(tag, now)
            DLogChange(BOSS_TAG_LOG_KEYS[i], name, "ICB %s is %s", tag, tostring(name))
        end
    end
end

function ICB:CheckReticle(now)
    if not DoesUnitExist("reticleover") or IsUnitPlayer("reticleover") then return end
    local name, code = SeeUnit("reticleover", now)
    -- Field check of the name table: a boss-grade unit this table does not know, once per name.
    if code == nil and PvPUA:DebugLogEnabled() and GetUnitDifficulty("reticleover") == MONSTER_DIFFICULTY_DEADLY then
        DLogChange("icbUnknownReticle", name, "ICB reticle: deadly unit not in the boss table: %s", tostring(name))
    end
end

-- A death as it happens, for a boss tag or the unit under the reticle.
local function OnUnitDeathState(_, unitTag, isDead)
    if not isDead then return end
    local code = Lookup(GetUnitName(unitTag))
    if code == nil then return end
    ICB:Kill(code, GetTimeStamp(), unitTag .. " died", false)
end

local function OnBossesChanged()
    ICB:ScanBossTags(GetTimeStamp())
end

local function OnReticleChanged()
    ICB:CheckReticle(GetTimeStamp())
end

function ICB:RegisterEvents()
    local em = EVENT_MANAGER
    em:RegisterForEvent(NS .. "_Died", EVENT_COMBAT_EVENT, OnCombatDied)
    em:AddFilterForEvent(NS .. "_Died", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED)
    em:RegisterForEvent(NS .. "_DiedXP", EVENT_COMBAT_EVENT, OnCombatDied)
    em:AddFilterForEvent(NS .. "_DiedXP", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
    em:RegisterForEvent(NS .. "_BossDeath", EVENT_UNIT_DEATH_STATE_CHANGED, OnUnitDeathState)
    em:AddFilterForEvent(NS .. "_BossDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    em:RegisterForEvent(NS .. "_ReticleDeath", EVENT_UNIT_DEATH_STATE_CHANGED, OnUnitDeathState)
    em:AddFilterForEvent(NS .. "_ReticleDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
    em:RegisterForEvent(NS .. "_Bosses", EVENT_BOSSES_CHANGED, OnBossesChanged)
    em:RegisterForEvent(NS .. "_Reticle", EVENT_RETICLE_TARGET_CHANGED, OnReticleChanged)
end

function ICB:UnregisterEvents()
    local em = EVENT_MANAGER
    em:UnregisterForEvent(NS .. "_Died", EVENT_COMBAT_EVENT)
    em:UnregisterForEvent(NS .. "_DiedXP", EVENT_COMBAT_EVENT)
    em:UnregisterForEvent(NS .. "_BossDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    em:UnregisterForEvent(NS .. "_ReticleDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    em:UnregisterForEvent(NS .. "_Bosses", EVENT_BOSSES_CHANGED)
    em:UnregisterForEvent(NS .. "_Reticle", EVENT_RETICLE_TARGET_CHANGED)
end

--------------------------------------------------
-- Rows and rings
--------------------------------------------------
-- A place name as the game hands it over, without grammar markup and in one case.
local function Plain(name)
    if type(name) ~= "string" then return "" end
    local caret = string.find(name, "^", 1, true)
    if caret ~= nil then name = string.sub(name, 1, caret - 1) end
    return string.lower(name)
end

local function ByName(a, b)
    local nameA, nameB = tostring(a.name), tostring(b.name)
    if nameA ~= nameB then return nameA < nameB end
    return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
end

-- PvPUA's own district items in the order of the rows pinned to the list (clockwise from Memorial),
-- and each item's index in DISTRICTS by the name PvPUA gave it. A district this table does not know
-- (another client language) is still a row, after the known ones and by name, with an empty slot.
function ICB:MapDistricts()
    local districts = PvPUA.state.districts or {}
    local pinned, indexOf = {}, {}
    for _, item in pairs(districts) do
        pinned[#pinned + 1] = item
        local name = string.lower(tostring(item.name or ""))
        for i = 1, #DISTRICTS do
            if string.lower(DISTRICTS[i].name) == name then indexOf[item] = i end
        end
    end
    table.sort(pinned, function(a, b)
        local indexA, indexB = indexOf[a], indexOf[b]
        if indexA ~= nil and indexB ~= nil and indexA ~= indexB then return indexA < indexB end
        if (indexA ~= nil) ~= (indexB ~= nil) then return indexA ~= nil end
        return ByName(a, b)
    end)
    -- Each known district's keep name as the game gives it, to tell which one the player is in.
    local keepNames = {}
    for item, i in pairs(indexOf) do keepNames[i] = Plain(GetKeepName(item.id)) end
    self.mappedFrom, self.pinned, self.indexOf, self.keepNames = districts, pinned, indexOf, keepNames
    self.hereName = nil
end

-- The district the player is in (its index in DISTRICTS), or nil in the sewers and anywhere else:
-- the one whose keep carries the name of the player's location, which is how PvP Alerts marks the
-- current district and holds in any client language. Worked out when the location's name changes.
function ICB:PlayerDistrict()
    local name = GetPlayerLocationName()
    if name == self.hereName then return self.here end
    self.hereName = name
    local plain, here = Plain(name), nil
    if plain ~= "" then
        for i = 1, #DISTRICTS do
            if self.keepNames[i] == plain then here = i end
        end
    end
    self.here = here
    DLog("ICB location %s: %s", tostring(name), here and DISTRICTS[here].name or "no district")
    return here
end

local function CreateTexture(parent, path, size, offset, layer)
    local texture = wm:CreateControl(nil, parent, CT_TEXTURE)
    texture:SetAnchor(TOPLEFT, parent, TOPLEFT, offset, offset)
    texture:SetDimensions(size, size)
    texture:SetTexture(path)
    texture:SetDrawLayer(layer)
    return texture
end

local function SetHexFrame(texture, frame)
    local col, line = (frame - 1) % HEX_COLS, math.floor((frame - 1) / HEX_COLS)
    texture:SetTextureCoords(col / HEX_COLS, (col + 1) / HEX_COLS, line / HEX_COLS, (line + 1) / HEX_COLS)
end

-- The slot is where a keep row shows its siege counts, which a district row never has. Four plain
-- textures: the hexagon in gray, the district's own side in white over it, and inside them the whole
-- ring, faint, with the frame for the share drawn full over it.
local function CreateSlot(row)
    local cfg = PvPUA.config
    local size = cfg.entryHeight - HEX_INSET * 2
    local slot = wm:CreateControl(nil, row, CT_CONTROL)
    slot:SetDimensions(size, size)
    slot:SetAnchor(TOPLEFT, row, TOPLEFT, cfg.imageWidth + 4 + cfg.nameWidth + cfg.flagWidth + SLOT_GAP, HEX_INSET)
    slot:SetHidden(true)

    slot.hex = CreateTexture(slot, HEX_TEXTURE, size, 0, 1)
    SetHexFrame(slot.hex, 1)
    slot.hex:SetColor(HEX_GRAY[1], HEX_GRAY[2], HEX_GRAY[3], 1)
    slot.side = CreateTexture(slot, HEX_TEXTURE, size, 0, 2)
    slot.side:SetColor(SIDE_THERE[1], SIDE_THERE[2], SIDE_THERE[3], 1)
    slot.here = false

    local ringSize = cfg.entryHeight - RING_INSET * 2
    slot.track = CreateTexture(slot, TEXTURE, ringSize, RING_INSET - HEX_INSET, 1)
    slot.track:SetTextureCoords(1 - 1 / FRAME_COLS, 1, 1 - 1 / FRAME_COLS, 1) -- the last frame: the whole ring
    slot.track:SetHidden(true)
    slot.fill = CreateTexture(slot, TEXTURE, ringSize, RING_INSET - HEX_INSET, 2)
    slot.fill:SetHidden(true)

    slot.kind = RING_NONE
    row.icbSlot = slot
    return slot
end

-- district: the slot's index in DISTRICTS, which is also its side of the hexagon; nil hides the slot.
-- here: the player is in that district.
local function DrawSlot(slot, district, here)
    if slot.district ~= district then
        slot.district = district
        slot:SetHidden(district == nil)
        if district ~= nil then SetHexFrame(slot.side, district + 1) end
    end
    if district ~= nil and slot.here ~= here then
        slot.here = here
        local color = here and SIDE_HERE or SIDE_THERE
        slot.side:SetColor(color[1], color[2], color[3], 1)
    end
end

-- A share of 0 shows the faint ring alone; anything above it shows at least the first frame, a dot.
local function DrawRing(slot, kind, share)
    if slot.kind ~= kind then
        slot.kind = kind
        slot.step = nil
        slot.track:SetHidden(kind == RING_NONE)
        if kind == RING_NONE then
            slot.fill:SetHidden(true)
        else
            local color = RING_COLOR[kind]
            slot.track:SetColor(color[1], color[2], color[3], TRACK_ALPHA)
            slot.fill:SetColor(color[1], color[2], color[3], 1)
        end
    end
    if kind == RING_NONE then return end
    local step = math.min(FRAMES, math.ceil(share * FRAMES))
    if slot.step == step then return end
    slot.step = step
    slot.fill:SetHidden(step == 0)
    if step == 0 then return end
    local col, line = (step - 1) % FRAME_COLS, math.floor((step - 1) / FRAME_COLS)
    local left, right = col / FRAME_COLS, (col + 1) / FRAME_COLS
    -- A draining ring is the frame mirrored: what is left ends at the top, and the gap opens clockwise.
    if not RING_GROWS[kind] then left, right = right, left end
    slot.fill:SetTextureCoords(left, right, line / FRAME_COLS, (line + 1) / FRAME_COLS)
end

-- Every row the list has drawn: a district's row shows its hexagon and ring, any other row hides the
-- slot it had.
function ICB:Refresh(now)
    local items = PvPUA.state.lastItems
    local rows = PvPUA.state.visibleControls
    local here = self:PlayerDistrict()
    for r = 1, #rows do
        local row = rows[r]
        local item = items and items[r]
        local i = item and self.indexOf[item]
        local slot = row.icbSlot
        if slot == nil and i ~= nil then slot = CreateSlot(row) end
        if slot ~= nil then
            DrawSlot(slot, i, i ~= nil and i == here)
            if i ~= nil then DrawRing(slot, self:Ring(i, now)) end
        end
    end
end

function ICB:HideSlots()
    local rows = PvPUA.state.visibleControls
    for r = 1, #rows do
        local slot = rows[r].icbSlot
        if slot ~= nil then DrawSlot(slot, nil, false) end
    end
end

--------------------------------------------------
-- Hooks (called from PvPUA.lua and the settings)
--------------------------------------------------
-- Brings the events, the pinned rows and the rings in line with where the player is and the setting.
function ICB:Apply()
    local want = self.inIC == true and self:Enabled()
    if want then
        self:Attach(not self.active)
        self:MapDistricts()
        if not self.active then
            self.active = true
            self:RegisterEvents()
            DLog("ICB on: respawn %d s", self:RespawnSeconds())
        end
    elseif self.active then
        self.active = false
        self:UnregisterEvents()
        self:HideSlots()
        DLog("ICB off")
    end
end

-- ZoneCheck: inIC is true once the list is set up for an Imperial City campaign.
function PvPUA:ICBossesZone(inIC)
    ICB.inIC = inIC == true
    ICB:Apply()
end

function PvPUA:ICBossesApply()
    ICB:Apply()
end

-- CyroUpdateLoop, before the list is drawn: the rows to draw. In Imperial City that is every district,
-- clockwise from Memorial, whatever is happening there; a row with nothing happening shows its owner and flag.
-- A list capped below the number of districts (Cap List At) keeps the rows the cap would have left.
function PvPUA:ICBossesRows(items)
    if not ICB.active then return items end
    if self.state.districts ~= ICB.mappedFrom then ICB:MapDistricts() end
    local pinned = ICB.pinned
    local cap = tonumber(self.savedVariables.listCap) or 0
    if #pinned == 0 or (cap > 0 and cap < #pinned) then return items end
    local rows = {}
    for i = 1, #pinned do rows[i] = pinned[i] end
    return rows
end

-- CyroUpdateLoop, once a second, after the list is drawn.
function PvPUA:ICBossesTick()
    if not ICB.active then return end
    -- Reset All wipes the saved table: put the state back, it is still the truth. It also puts the
    -- setting back to off.
    if self.savedVariables.icBossState ~= ICB.store then self.savedVariables.icBossState = ICB.store end
    if not ICB:Enabled() then return ICB:Apply() end
    local now = GetTimeStamp()
    ICB.store.beat = now -- when the saved table was last alive: read back at the next UI load
    if ICB.saveOwed then AskSave(now) end
    ICB:ScanBossTags(now)
    ICB:CheckReticle(now)
    ICB:Refresh(now)
end
