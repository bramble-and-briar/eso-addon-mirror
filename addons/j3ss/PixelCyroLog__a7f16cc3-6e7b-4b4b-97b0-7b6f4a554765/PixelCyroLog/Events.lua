-- Pixel Cyro Log: listens to Cyrodiil and writes the lines
local P = PixelCyroLog
local EM = EVENT_MANAGER
local NAME = P.name .. "Ava"
local POLL_MS = 1000         -- flags once a second, everything else every third time
local SEEN_SECONDS = 180     -- how long a player still counts as being at a keep
local LIVE_SECONDS = 4       -- how long an exact flag number is trusted

local owner = {}        -- keepId -> alliance
local fights = {}       -- keepId -> { start, flipped, siegeKey }
local objectives = {}   -- scrolls and hammer
local quietUntil = 0    -- the game resends everything after a loading screen
local fightId = 0
local lastAgeDraw = 0
local campaign

local function Now() return GetFrameTimeSeconds() end
local function Quiet() return Now() < quietUntil end
local function Part(text, color) return { text, color } end
local function IsResource(keepId) return GetKeepType(keepId) == KEEPTYPE_RESOURCE end
-- the user's icons: farm, mine, mill, outpost and keep ("res" if the game names no type)
local RESOURCE_ICON = { [RESOURCETYPE_FOOD] = "farm", [RESOURCETYPE_ORE] = "mine", [RESOURCETYPE_WOOD] = "mill" }
local function KeepIcon(keepId)
    local kind = GetKeepType(keepId)
    if kind == KEEPTYPE_RESOURCE then return RESOURCE_ICON[GetKeepResourceType(keepId)] or "res" end
    return kind == KEEPTYPE_OUTPOST and "outpost" or "keep"
end
local function FlipKind(keepId)
    local kind = GetKeepType(keepId)
    if kind == KEEPTYPE_RESOURCE then return "logResources" end
    if kind == KEEPTYPE_OUTPOST then return "logOutposts" end
    return kind == KEEPTYPE_KEEP and "logKeeps" or "logTowns"
end
local function IsLocal(context) return IsLocalBattlegroundContext(context) end
-- the game sends campaign 0 for the one you are standing in
local function IsHere(campaignId) return campaignId == 0 or campaignId == GetCurrentCampaignId() end

-- Ticks ------------------------------------------------------------------
local function OnAlliancePoints(_, _, _, difference, reason, keepId)
    local sv, ticks = P.sv, P.ticks
    if difference <= 0 then return end
    if reason == CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD then
        ticks.def, ticks.defCount = ticks.def + difference, ticks.defCount + 1
        P.Add("logDef", "tick", P.TICK_GREEN, { Part("D-TICK +" .. P.ShortNumber(difference) .. " ", sv.colDef), Part(P.KeepName(keepId), sv.colText) })
    elseif reason == CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD then
        ticks.off, ticks.offCount = ticks.off + difference, ticks.offCount + 1
        P.Add("logOff", "tick", P.TICK_GREEN, { Part("O-TICK +" .. P.ShortNumber(difference) .. " ", sv.colOff), Part(P.KeepName(keepId), sv.colText) })
    else
        return
    end
    P.Redraw(false)
end

-- Keeps ------------------------------------------------------------------
local function OnOwnerChanged(_, keepId, context, new, old)
    if not IsLocal(context) then return end
    local before = owner[keepId]
    owner[keepId] = new
    local fight = fights[keepId]
    if fight and before ~= new then
        fight.flipped = true
        if new ~= ALLIANCE_NONE then fight.flipAt, fight.flipFrom = Now(), before end
        P.UpdateFlags(keepId)
    end
    if Quiet() or new == old or before == new then return end
    local sv = P.sv
    local a = P.Alliance(new)
    local parts
    if new == ALLIANCE_NONE then
        parts = { Part(P.KeepName(keepId) .. " IS NEUTRAL", sv.colText) }
    else
        parts = { Part(a.tag, a.color), Part(" TOOK " .. P.KeepName(keepId), sv.colText) }
        if P.ALLIANCE[old] then
            parts[2][1] = parts[2][1] .. " FROM "
            parts[3] = Part(P.ALLIANCE[old].tag, P.ALLIANCE[old].color)
        end
    end
    P.Add(FlipKind(keepId), KeepIcon(keepId), a.color, parts, nil, new)
end

local function StartFight(keepId, silent)
    local old = fights[keepId]
    -- fights often stop and start again for a few seconds: that is still the same fight
    if old and (not old.ended or Now() - old.ended < 45) then
        old.ended = nil
        return
    end
    fightId = fightId + 1
    fights[keepId] = { key = "siege" .. fightId, silent = silent }
    local sv = P.sv
    P.cardsDirty = true
    if not silent and not IsResource(keepId) then
        P.Add("logAttack", "swords", sv.colAttack, { Part(P.KeepName(keepId), P.Alliance(owner[keepId]).color), Part(" UNDER ATTACK", sv.colAttack) })
    end
end

local function OnUnderAttack(_, keepId, context, underAttack)
    if not IsLocal(context) then return end
    if underAttack then
        StartFight(keepId, Quiet())
    elseif fights[keepId] then
        fights[keepId].ended = Now()
    end
end

local function SiegeParts(keepId)
    local total, most, parts = 0, 0, { Part("SIEGE " .. P.KeepName(keepId) .. " ", P.sv.colSiege) }
    for _, alliance in ipairs(P.ALLIANCE_ORDER) do
        local count = GetNumSieges(keepId, BGQUERY_LOCAL, alliance)
        if count > 0 then
            total = total + count
            if count > most then
                most = count
                parts.color = P.Alliance(alliance).color
            end
            parts[#parts + 1] = Part(P.Alliance(alliance).tag .. " " .. count .. " ", P.Alliance(alliance).color)
        end
    end
    return total, parts
end

-- Only keeps that are being fought over are checked
local function CheckFights()
    local sv, now = P.sv, Now()
    for keepId, fight in pairs(fights) do
        if fight.ended and now - fight.ended >= 45 then
            fights[keepId] = nil
            P.cardsDirty = true
            if not fight.silent and not fight.flipped and not IsResource(keepId) and P.ALLIANCE[owner[keepId]] then
                local a = P.Alliance(owner[keepId])
                P.Add("logHeld", "shield", a.color, { Part(a.tag, a.color), Part(" HELD " .. P.KeepName(keepId), sv.colText) }, nil, owner[keepId])
            end
        elseif sv.logSiege and not IsResource(keepId) then
            local total, parts = SiegeParts(keepId)
            local text = ""
            for _, part in ipairs(parts) do text = text .. part[1] end
            if text ~= fight.siegeText then
                if total >= sv.siegeMin and not fight.siegeText then
                    fight.siegeText = text
                    P.Add("logSiege", "catapult", parts.color, parts, fight.key)
                elseif fight.siegeText then
                    fight.siegeText = text
                    if total == 0 then parts[2] = Part("CLEARED", sv.colAge) end
                    P.Update(fight.key, parts)
                end
            end
        end
    end
end

local function OnGate(_, keepId, open)
    if Quiet() then return end
    P.Add("logGates", "gate", P.sv.colText, { Part(P.KeepName(keepId) .. (open and " OPEN" or " CLOSED"), P.sv.colText) })
end

-- Scrolls and hammer -----------------------------------------------------
local scrollHome = {}      -- scroll name -> the alliance it belongs to
local function FindObjectives()
    objectives = {}
    for i = 1, GetNumObjectives() do
        local keepId, objectiveId, context = GetObjectiveIdsForIndex(i)
        if IsLocal(context) then
            local name, kind = GetObjectiveInfo(keepId, objectiveId, context)
            local hammer = kind == OBJECTIVE_DAEDRIC_WEAPON
            if hammer or kind == OBJECTIVE_ARTIFACT_OFFENSIVE or kind == OBJECTIVE_ARTIFACT_DEFENSIVE then
                name = P.ScrollName(name)
                local home = 0
                if not hammer then
                    home = P.SCROLL_HOME[name] or GetArtifactScrollObjectiveOriginalOwningAlliance(keepId, objectiveId, context)
                    scrollHome[name] = home
                end
                objectives[#objectives + 1] = {
                    keepId = keepId, objectiveId = objectiveId, context = context, hammer = hammer, name = name, home = home,
                    -- AD, EP, DC, like the rest of the panel
                    order = home == ALLIANCE_ALDMERI_DOMINION and 1 or home == ALLIANCE_EBONHEART_PACT and 2 or 3,
                }
            end
        end
    end
    table.sort(objectives, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        if a.name ~= b.name then return a.name < b.name end
        if a.keepId ~= b.keepId then return a.keepId < b.keepId end
        return a.objectiveId < b.objectiveId
    end)
end

local function ReadStatus()
    local status = { scrolls = {} }
    local signature = {}
    for _, o in ipairs(objectives) do
        local state = GetObjectiveControlState(o.keepId, o.objectiveId, o.context)
        local held = state == OBJECTIVE_CONTROL_STATE_FLAG_HELD
        local alliance, who = o.home, nil
        if held then
            alliance = GetCarryableObjectiveHoldingAllianceInfo(o.keepId, o.objectiveId, o.context)
            local character, display = GetCarryableObjectiveHoldingCharacterInfo(o.keepId, o.objectiveId, o.context)
            who = P.PlayerName(display, character)
            if who == "?" then who = P.Alliance(alliance).tag .. " HAS IT" end
        end
        if o.hammer then
            if held then
                status.hammer = { state = "held", who = who, alliance = alliance }
            elseif state ~= OBJECTIVE_CONTROL_STATE_UNKNOWN then
                status.hammer = { state = "ground" }
            elseif P.hammerSpawned then
                status.hammer = { state = "hidden" }
            end
        else
            -- home: who it belongs to. alliance: who has it right now.
            local scroll = { name = o.name, home = o.home, alliance = alliance, carried = held, who = who, dropped = state == OBJECTIVE_CONTROL_STATE_FLAG_DROPPED }
            if state == OBJECTIVE_CONTROL_STATE_FLAG_AT_ENEMY_BASE then
                local keepId = GetKeepThatHasCapturedThisArtifactScrollObjective(o.keepId, o.objectiveId, o.context)
                if keepId and keepId ~= 0 then 
                    scroll.alliance = GetKeepAlliance(keepId, o.context)
                    scroll.at = scroll.alliance ~= o.home and P.KeepName(keepId) or nil
                end
            end
            status.scrolls[#status.scrolls + 1] = scroll
        end
        signature[#signature + 1] = tostring(state) .. tostring(alliance) .. tostring(who)
            .. (o.hammer and "" or tostring(status.scrolls[#status.scrolls].alliance) .. tostring(status.scrolls[#status.scrolls].at))
    end
    if not status.hammer and P.hammerSpawned then status.hammer = { state = "hidden" } end
    signature[#signature + 1] = tostring(P.hammerSpawned)
    signature = table.concat(signature, ":")
    if signature ~= P.statusSignature then
        P.statusSignature = signature
        P.status = status
        P.Redraw(false)
    end
end

local function OnScroll(_, artifact, keepId, character, alliance, event, _, campaignId, display)
    if not IsHere(campaignId) then return end
    ReadStatus()
    if Quiet() then return end
    local T, a = P.sv.colText, P.Alliance(alliance)
    local scroll, who = P.ScrollName(artifact), P.PlayerName(display, character)
    local at = keepId ~= 0 and " AT " .. P.KeepName(keepId) or ""
    -- the scroll always wears the colour of the alliance it belongs to
    local home = P.Alliance(P.SCROLL_HOME[scroll] or scrollHome[scroll]).color
    local scrollIcon = { "", home, icon = "scroll" }
    local parts
    local kind = "logScrolls"
    if event == OBJECTIVE_CONTROL_EVENT_FLAG_TAKEN then
        parts = { Part(who, a.color), Part(" HAS TAKEN ", T), scrollIcon, Part(scroll, home) }
    elseif event == OBJECTIVE_CONTROL_EVENT_FLAG_DROPPED then
        parts = { Part(who, a.color), Part(" HAS DROPPED ", T), scrollIcon, Part(scroll, home) }
        P.Alert("alertDrop", { Part(who, a.color), Part(" DROPPED ", T), scrollIcon, Part(scroll, home) })
    elseif event == OBJECTIVE_CONTROL_EVENT_CAPTURED then
        parts = { Part(a.tag, a.color), Part(" CAPPED ", T), scrollIcon, Part(scroll, home), Part(at, T) }
        P.Alert("alertPlaced", { Part(a.tag, a.color), Part(" PLACED ", T), scrollIcon, Part(scroll, home), Part(at, T) })
        kind = "logScrollCaps"
    elseif event == OBJECTIVE_CONTROL_EVENT_FLAG_RETURNED then
        parts = { Part(who, a.color), Part(" HAS RETURNED ", T), scrollIcon, Part(scroll, home) }
        P.Alert("alertPlaced", { Part(who, a.color), Part(" RETURNED ", T), scrollIcon, Part(scroll, home) })
        kind = "logScrollCaps"
    elseif event == OBJECTIVE_CONTROL_EVENT_FLAG_RETURNED_BY_TIMER then
        parts = { scrollIcon, Part(scroll, home), Part(" WENT HOME", T) }
        kind = "logScrollCaps"
    else
        return
    end
    if parts[1][1] == who then parts[1].shrink = true end      -- long names never push the scroll off the line
    P.Add(kind, nil, home, parts)
end

-- Remembered per campaign, also after logging out
local function HammerTimes()
    local id = GetCurrentCampaignId()
    P.sv.hammerTimes[id] = P.sv.hammerTimes[id] or {}
    P.hammerTimes = P.sv.hammerTimes[id]
    return P.hammerTimes
end

local function MarkSpawned()
    local times, now = HammerTimes(), GetTimeStamp()
    if times.spawned then return false end
    -- saw it leave and come back: use the real gap for the next guess
    local hours = times.gone and (now - times.gone) / 3600
    if hours and hours >= 2 and hours <= 8 then P.sv.hammerHours = math.floor(hours * 2 + 0.5) / 2 end
    times.spawned, times.gone = now, nil
    return true
end

-- After a loading screen: throw away times that can no longer be right
local function CheckHammerTimes()
    local times, now = HammerTimes(), GetTimeStamp()
    local h = P.status.hammer
    if h and h.state ~= "hidden" then
        if times.gone then times.gone, times.spawned = nil, nil end
    elseif times.spawned then
        if now - times.spawned < 20 * 60 then
            P.hammerSpawned = true
        else
            times.spawned = nil         -- it left while you were away, so nobody knows when
        end
    end
end

local function OnHammerSpawned()
    P.hammerSpawned = true
    HammerTimes().spawned = nil
    MarkSpawned()
    P.Alert("hammerAlert", P.HammerParts("HAMMER HAS SPAWNED!"))
    local sv = P.sv
    if not Quiet() then P.Add("logHammer", "hammer", sv.colHammer, { Part("HAMMER HAS SPAWNED", sv.colHammer) }) end
    ReadStatus()
end

local function OnHammer(_, keepId, objectiveId, context, event, state, alliance, lastAlliance, _, _, lastState)
    if not IsLocal(context) then return end
    local wasUp = lastState ~= OBJECTIVE_CONTROL_STATE_UNKNOWN
    if state == OBJECTIVE_CONTROL_STATE_UNKNOWN then
        if wasUp then
            local times = HammerTimes()
            times.spawned, times.gone = nil, GetTimeStamp()
        end
    elseif not wasUp then
        MarkSpawned()
        if state ~= OBJECTIVE_CONTROL_STATE_FLAG_HELD and not Quiet() then P.Alert("hammerAlert", P.HammerParts("HAMMER IS ON THE MAP!")) end
    end
    P.hammerSpawned = false
    FindObjectives()
    ReadStatus()
    local sv = P.sv
    if Quiet() then return end
    local parts, H = nil, sv.colHammer
    if state == OBJECTIVE_CONTROL_STATE_UNKNOWN then
        if wasUp then parts = { Part("HAMMER IS GONE", H) } end
    elseif state == OBJECTIVE_CONTROL_STATE_FLAG_HELD then
        if lastState ~= state or alliance ~= lastAlliance or event == OBJECTIVE_CONTROL_EVENT_FLAG_TAKEN then
            local character, display = GetCarryableObjectiveHoldingCharacterInfo(keepId, objectiveId, context)
            local who = P.PlayerName(display, character)
            if who == "?" then who = P.Alliance(alliance).tag end
            parts = { Part(who, P.Alliance(alliance).color), Part(" HAS HAMMER", H) }
        end
    elseif not wasUp then
        parts = { Part("HAMMER IS ON THE MAP", H) }
    elseif event == OBJECTIVE_CONTROL_EVENT_FLAG_DROPPED then
        parts = { Part(P.Alliance(lastAlliance).tag, P.Alliance(lastAlliance).color), Part(" DROPPED HAMMER", H) }
    end
    if parts then P.Add("logHammer", "hammer", state == OBJECTIVE_CONTROL_STATE_FLAG_HELD and P.Alliance(alliance).color or H, parts) end
end

-- Emperor ----------------------------------------------------------------
local function OnCrowned(_, campaignId, character, alliance, display)
    if not IsHere(campaignId) then return end
    local a = P.Alliance(alliance)
    P.Add("logEmperor", "crown", a.color, { Part(P.PlayerName(display, character), a.color), Part(" IS EMPEROR", P.sv.colText) })
end

local function OnDeposed(_, campaignId, character, alliance, _, display)
    if not IsHere(campaignId) then return end
    local a = P.Alliance(alliance)
    P.Add("logEmperor", "crown", a.color, { Part(P.PlayerName(display, character), a.color), Part(" LOST EMPEROR", P.sv.colText) })
end

-- Flags ------------------------------------------------------------------
local flags = {}        -- keepId -> list of flags
local ORDINAL = { "FIRST", "SECOND", "THIRD", "FOURTH" }

-- progress: 0 = still fully the owner's, 1 = fully taken.
-- A flag first drains to nothing (first half) and then fills for the attacker (second half).
local function SetFlag(flag, flagOwner, amount, keepId)
    local fight, now = fights[keepId], Now()
    local holder = owner[keepId]
    local progress
    if fight and fight.flipAt and now - fight.flipAt < 6 then
        progress = 1        -- keeps the full bars on screen while it says KEEP FLIPPED
        flag.attacker = holder
    elseif flagOwner == holder then
        progress = (1 - amount) / 2
    elseif flagOwner == ALLIANCE_NONE then
        progress = 0.5
    else
        progress = 0.5 + amount / 2
        flag.attacker = flagOwner
    end
    if progress <= 0.5 and progress > 0 then
        local last = GetCaptureAreaObjectiveLastInfluenceState(keepId, flag.objectiveId, flag.context)
        if P.ALLIANCE[last] and last ~= holder then
            flag.attacker = last
        elseif not flag.attacker or flag.attacker == holder then
            local mine = GetUnitAlliance("player")
            flag.attacker = mine ~= holder and mine or ALLIANCE_NONE
        end
    end
    if progress > 0.01 and not flag.order then
        local highest = 0
        for _, other in ipairs(flags[keepId]) do highest = math.max(highest, other.order or 0) end
        flag.order = highest + 1
    elseif progress <= 0.01 then
        flag.order = nil
    end
    if progress ~= flag.progress then
        -- who is winning right now: the attacker while it goes up, the defender while it goes back
        if progress > flag.progress then
            flag.pusher = flag.attacker
        else
            local last = GetCaptureAreaObjectiveLastInfluenceState(keepId, flag.objectiveId, flag.context)
            flag.pusher = P.ALLIANCE[last] and last ~= flag.attacker and last or holder
        end
        P.Aim(flag, progress, flag.live)
        P.cardsDirty = true
    end
end

function P.UpdateFlags(keepId)
    local now = Now()
    for _, flag in ipairs(flags[keepId] or {}) do
        local fight = fights[keepId]
        local flipping = fight and fight.flipAt and now - fight.flipAt < 6
        if flipping or not flag.liveAt or now - flag.liveAt > LIVE_SECONDS then
            if flag.live then
                flag.live = false
                P.cardsDirty = true
            end
            local state = GetObjectiveControlState(keepId, flag.objectiveId, flag.context)
            local amount = (state == OBJECTIVE_CONTROL_STATE_AREA_MAX_CONTROL and 1)
                or (state == OBJECTIVE_CONTROL_STATE_AREA_ABOVE_CONTROL_THRESHOLD and 0.75)
                or (state == OBJECTIVE_CONTROL_STATE_AREA_BELOW_CONTROL_THRESHOLD and 0.25)
                or (state == OBJECTIVE_CONTROL_STATE_AREA_NO_CONTROL and 0) or 1
            local flagOwner = GetCaptureAreaObjectiveOwner(keepId, flag.objectiveId, flag.context)
            -- you walked away and nothing big changed: the last exact number is better than a rough step
            if flag.liveAt and flag.liveState == state and flag.liveOwner == flagOwner then amount = flag.liveAmount end
            SetFlag(flag, flagOwner, amount, keepId)
        end
    end
end

-- Exact numbers. The game sends these only while you stand at the flag.
local function OnFlagLive(_, keepId, objectiveId, context, value, size, holding, against, flagOwner)
    if not IsLocal(context) or not flags[keepId] or size <= 0 then return end
    for _, flag in ipairs(flags[keepId]) do
        if flag.objectiveId == objectiveId then
            local amount = value / size
            if amount >= 1 and flagOwner == owner[keepId] and not fights[keepId] then return end
            StartFight(keepId, true)
            if not GetKeepUnderAttack(keepId, context) then fights[keepId].ended = Now() end
            local holder = flagOwner ~= ALLIANCE_NONE and flagOwner or flag.attacker or ALLIANCE_NONE
            if not flag.live or flag.holding ~= holding or flag.against ~= against or flag.holder ~= holder then P.cardsDirty = true end
            flag.live, flag.liveAt = true, Now()
            flag.liveAmount, flag.liveOwner = amount, flagOwner
            flag.liveState = GetObjectiveControlState(keepId, objectiveId, context)
            flag.holding, flag.against, flag.holder = holding, against, holder
            SetFlag(flag, flagOwner, amount, keepId)
            if P.cardsDirty then P.BuildCards() end
            return
        end
    end
end

local function FlagStatus(keepId, fight)
    local kind = GetKeepType(keepId)
    if fight.flipAt and Now() - fight.flipAt < 6 then
        local word = kind == KEEPTYPE_OUTPOST and "OUTPOST" or kind == KEEPTYPE_RESOURCE and "RESOURCE" or kind == KEEPTYPE_TOWN and "TOWN" or "KEEP"
        return word .. " FLIPPED!", owner[keepId]
    end
    local list = flags[keepId] or {}
    local moving, newest = 0, nil
    for _, flag in ipairs(list) do
        if flag.order then
            if flag.progress < 1 then moving = moving + 1 end
            if not newest or (flag.progress < 1 and newest.progress >= 1)
                or ((flag.progress < 1) == (newest.progress < 1) and flag.order > newest.order) then newest = flag end
        end
    end
    if not newest then return "" end
    local side = newest.pusher or newest.attacker
    local saving = newest.progress < 1 and side ~= newest.attacker
    local doing = newest.progress >= 1 and " FLAG COMPLETE!" or saving and " FLAG DEFENDING" or " FLAG FLIPPING"
    if #list == 1 then return doing:sub(2), side end
    if moving > 1 and not saving then return moving == 2 and "BOTH FLAGS FLIPPING" or "ALL FLAGS FLIPPING", side end
    return (ORDINAL[newest.order] or "LAST") .. doing, side
end

-- Players ----------------------------------------------------------------
-- The game never says how many people are at a keep, so names are collected from
-- the kill feed, from players you aim at and from your own group nearby.
local seen = {}         -- keepId -> name -> { alliance, time }
local placeToKeep = {}
local myKeep

local function See(keepId, name, alliance)
    if not name or name == "" or not P.ALLIANCE[alliance] then return end
    local list = seen[keepId]
    if not list then
        list = {}
        seen[keepId] = list
    end
    local entry = list[name]
    if entry then
        entry.alliance, entry.time = alliance, Now()
    else
        list[name] = { alliance = alliance, time = Now() }
    end
end

local function OnKillFeed(_, place, killer, _, killerAlliance, _, victim, _, victimAlliance)
    local keepId = placeToKeep[P.Pixel(place)] or myKeep
    if not keepId then return end
    See(keepId, killer, killerAlliance)
    See(keepId, victim, victimAlliance)
end

local kinds = {}        -- keepId -> alliance -> kind -> time
local function SiegeKind(name)
    name = P.Pixel(name)
    if name:find("BALLIST") or name:find("LANCER") then return "ballista" end
    if name:find("CATAPULT") or name:find("TREBUCHET") then return "catapult" end
    if name:find("OIL") then return "oil" end
    return "catapult"
end

local function OnAim()
    if not myKeep or not DoesUnitExist("reticleover") then return end
    if IsUnitPlayer("reticleover") then
        See(myKeep, GetUnitDisplayName("reticleover"), GetUnitAlliance("reticleover"))
    elseif IsUnitInspectableSiege("reticleover") then
        local alliance = GetUnitAlliance("reticleover")
        if not P.ALLIANCE[alliance] then return end
        kinds[myKeep] = kinds[myKeep] or {}
        kinds[myKeep][alliance] = kinds[myKeep][alliance] or {}
        kinds[myKeep][alliance][SiegeKind(GetUnitName("reticleover"))] = Now()
    end
end

local function FindMe()
    myKeep = placeToKeep[P.Pixel(GetPlayerActiveSubzoneName())]
    if not myKeep then return end
    See(myKeep, GetUnitDisplayName("player"), GetUnitAlliance("player"))
    for i = 1, GetGroupSize() do
        local unit = GetGroupUnitTagByIndex(i)
        if unit and IsUnitInGroupSupportRange(unit) then See(myKeep, GetUnitDisplayName(unit), GetUnitAlliance(unit)) end
    end
end

local function People(keepId)
    local counts, now = {}, Now()
    local list = seen[keepId]
    if list then
        for name, entry in pairs(list) do
            if now - entry.time > SEEN_SECONDS then
                list[name] = nil
            else
                counts[entry.alliance] = (counts[entry.alliance] or 0) + 1
            end
        end
    end
    local people, total = {}, 0
    for _, alliance in ipairs(P.ALLIANCE_ORDER) do
        if counts[alliance] then
            people[#people + 1] = { alliance = alliance, count = counts[alliance] }
            total = total + counts[alliance]
        end
    end
    return people, total
end

local KINDS = { "catapult", "ballista", "oil" }
local function Siege(keepId)
    local siege, total = {}, 0
    for _, alliance in ipairs(P.ALLIANCE_ORDER) do
        local count = GetNumSieges(keepId, BGQUERY_LOCAL, alliance)
        if count > 0 then
            total = total + count
            local known, icons = kinds[keepId] and kinds[keepId][alliance], {}
            for _, kind in ipairs(KINDS) do
                if known and known[kind] and Now() - known[kind] < SEEN_SECONDS then icons[#icons + 1] = kind end
            end
            if #icons == 0 then icons[1] = "catapult" end
            siege[#siege + 1] = { alliance = alliance, count = count, kinds = icons }
        elseif kinds[keepId] then
            kinds[keepId][alliance] = nil
        end
    end
    return siege, total
end

-- Live fight cards: where you are first, then flags moving, then the biggest fights
function P.BuildCards()
    P.cardsDirty = false
    local cards = {}
    if P.sv.showFights and P.sv.cards > 0 then
        for keepId, fight in pairs(fights) do
            local list = flags[keepId] or {}
            local live, moving
            for _, flag in ipairs(list) do
                if flag.live and (not live or flag.liveAt > live.liveAt) then live = flag end
                if flag.order then moving = true end
            end
            if not IsResource(keepId) or (P.sv.showResources and (live or keepId == myKeep)) then
                local siege, siegeTotal = Siege(keepId)
                local people, peopleTotal = People(keepId)
                local status, side = FlagStatus(keepId, fight)
                local card = {
                    keepId = keepId, name = P.KeepName(keepId), icon = KeepIcon(keepId), owner = owner[keepId],
                    status = status, side = side, flags = (moving or live) and list or {}, siege = siege, people = people,
                    score = (keepId == myKeep and 1000 or 0) + (live and 1000 or 0) + (moving and 300 or 0) + siegeTotal + peopleTotal,
                }
                if live then
                    local rival = live.attacker ~= live.holder and live.attacker or owner[keepId]
                    card.onFlag = { holding = live.holding, holdingAlliance = live.holder, against = live.against, againstAlliance = rival }
                end
                cards[#cards + 1] = card
            end
        end
        table.sort(cards, function(a, b)
            if a.score ~= b.score then return a.score > b.score end
            return a.keepId < b.keepId
        end)
    end
    P.cards = cards
    P.Redraw(false)
end

local function FindFlags()
    flags = {}
    for i = 1, GetNumObjectives() do
        local keepId, objectiveId, context = GetObjectiveIdsForIndex(i)
        if keepId ~= 0 and IsLocal(context) and GetObjectiveType(keepId, objectiveId, context) == OBJECTIVE_CAPTURE_AREA then
            flags[keepId] = flags[keepId] or {}
            table.insert(flags[keepId], { objectiveId = objectiveId, context = context, progress = 0, shown = 0 })
        end
    end
    for _, list in pairs(flags) do
        table.sort(list, function(a, b) return a.objectiveId < b.objectiveId end)
    end
end

-- Hammer energy ----------------------------------------------------------
-- Real numbers. The game gives them for you, and maybe for a group member or
-- the player you aim at. No answer means no bar, never a made-up one.
local holderUnit
local function IsHolder(unit, who)
    return DoesUnitExist(unit) and P.PlayerName(GetUnitDisplayName(unit)) == who
end

local function FindHolder(who)
    if GetLocalPlayerDaedricArtifactId() then return "player" end
    if holderUnit and holderUnit ~= "player" and IsHolder(holderUnit, who) then return holderUnit end
    for i = 1, GetGroupSize() do
        local unit = GetGroupUnitTagByIndex(i)
        if unit and IsHolder(unit, who) then return unit end
    end
    return IsHolder("reticleover", who) and "reticleover" or nil
end

local function ReadEnergy()
    local h, value = P.status.hammer, nil
    if P.sv.hammerEnergy and h and h.state == "held" then
        holderUnit = FindHolder(h.who)
        if holderUnit then
            local current, max = GetUnitPower(holderUnit, COMBAT_MECHANIC_FLAGS_DAEDRIC)
            if max and max > 0 then value = current / max end
        end
    end
    local bar = P.energyBar
    -- Swapping bars can make the game answer 0 for a moment. A sudden 0 only counts
    -- once it has stayed 0 for a second, so a swap can never empty or restart the bar.
    if value == 0 and bar.visible and bar.progress > 0.05 then
        bar.zeroAt = bar.zeroAt or Now()
        if Now() - bar.zeroAt < 1 then
            bar.time = Now()
            return
        end
    elseif value then
        bar.zeroAt = nil
    end
    if value then
        bar.time = Now()
        if value ~= bar.progress or not bar.visible then
            if not bar.visible then bar.shown = value end
            P.Aim(bar, value)
            bar.visible = true
            P.Redraw(false)
        end
    elseif bar.visible and (not h or h.state ~= "held" or Now() - bar.time > 5) then
        bar.visible = false
        P.Redraw(false)
    end
end

-- On and off -------------------------------------------------------------
local pollCount = 0
-- The game sends this the moment the energy changes, so the bar does not wait for the next check
local function OnEnergy(_, unit)
    if unit == "player" or unit == holderUnit then ReadEnergy() end
end

local function Poll()
    ReadEnergy()
    P.TickLife()
    for keepId in pairs(fights) do P.UpdateFlags(keepId) end
    pollCount = pollCount + 1
    if pollCount % 3 ~= 0 then
        if P.cardsDirty then P.BuildCards() end
        return
    end
    FindMe()
    CheckFights()
    ReadStatus()
    if next(fights) or #P.cards > 0 then P.BuildCards() end
    -- ages only need a refresh now and then
    if Now() - lastAgeDraw > 15 then
        lastAgeDraw = Now()
        P.Redraw(false)
    end
end

local EVENTS = {
    [EVENT_ALLIANCE_POINT_UPDATE] = OnAlliancePoints,
    [EVENT_KEEP_ALLIANCE_OWNER_CHANGED] = OnOwnerChanged,
    [EVENT_KEEP_UNDER_ATTACK_CHANGED] = OnUnderAttack,
    [EVENT_CAPTURE_AREA_STATUS] = OnFlagLive,
    [EVENT_PVP_KILL_FEED_DEATH] = OnKillFeed,
    [EVENT_RETICLE_TARGET_CHANGED] = OnAim,
    [EVENT_KEEP_GATE_STATE_CHANGED] = OnGate,
    [EVENT_ARTIFACT_CONTROL_STATE] = OnScroll,
    [EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_SPAWNED_BUT_NOT_REVEALED] = OnHammerSpawned,
    [EVENT_DAEDRIC_ARTIFACT_OBJECTIVE_STATE_CHANGED] = OnHammer,
    [EVENT_CORONATE_EMPEROR_NOTIFICATION] = OnCrowned,
    [EVENT_DEPOSE_EMPEROR_NOTIFICATION] = OnDeposed,
}

local function Start()
    quietUntil = Now() + 4
    owner, fights, seen, kinds, placeToKeep = {}, {}, {}, {}, {}
    for i = 1, GetNumKeeps() do
        local keepId, context = GetKeepKeysByIndex(i)
        if IsLocal(context) then
            owner[keepId] = GetKeepAlliance(keepId, context)
            placeToKeep[P.Pixel(GetKeepName(keepId))] = keepId
            if GetKeepUnderAttack(keepId, context) then StartFight(keepId, true) end
        end
    end
    FindObjectives()
    FindFlags()
    FindMe()
    P.statusSignature = nil
    ReadStatus()
    CheckHammerTimes()
    ReadStatus()
    P.BuildCards()
    if not P.active then
        P.active = true
        for event, handler in pairs(EVENTS) do EM:RegisterForEvent(NAME, event, handler) end
        EM:RegisterForEvent(NAME .. "Energy", EVENT_POWER_UPDATE, OnEnergy)
        EM:AddFilterForEvent(NAME .. "Energy", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_DAEDRIC)
        EM:RegisterForUpdate(NAME, POLL_MS, Poll)
    end
end

local function Stop()
    if not P.active then return end
    P.active = false
    for event in pairs(EVENTS) do EM:UnregisterForEvent(NAME, event) end
    EM:UnregisterForUpdate(NAME)
    EM:UnregisterForEvent(NAME .. "Energy", EVENT_POWER_UPDATE)
end

-- Outside Cyrodiil nothing runs at all
function P.CheckZone()
    local inCyrodiil = IsPlayerInAvAWorld() and not IsInImperialCity() and not IsActiveWorldBattleground()
    if P.sv.enabled and inCyrodiil then
        local current = GetCurrentCampaignId()
        if campaign and campaign ~= current then
            P.hammerSpawned = false
            P.Clear()
        end
        campaign = current
        Start()
    else
        Stop()
    end
    P.UpdateVisible()
end

function P.InitEvents()
    EM:RegisterForEvent(P.name, EVENT_PLAYER_ACTIVATED, P.CheckZone)
end
