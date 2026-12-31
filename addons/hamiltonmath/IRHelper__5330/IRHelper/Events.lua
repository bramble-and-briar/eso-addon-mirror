local IRH = IRHelper
local EM = EVENT_MANAGER
local ZONE_ID = 1000 -- Asylum Sanctorium

local ID = {
    cone = 95545, bolts = 95585, gas = 99819, felmsJump = 99138,
    llothisSpawn = 58246, dormant = 99990, enrage = 101354,
    storm = 98535, fire = 98582, steam = 98683, jump = 98868, charges = 95482,
    protector = 64508, shield = 96010, boltHit = 95687,
}
IRH.ID = ID

local handles = {}
local watching, running = false, false
local units = {} -- unitId -> group tag, so cone and jump targets can be named

local function Debug(msg)
    if IRH.debug then d("[IRH] " .. msg) end
end

local function MiniByName(name)
    if not name or name == "" then return nil end
    if name:find("Llothis") then return "llothis" end
    if name:find("Felms") then return "felms" end
end

local function MiniById(unitId)
    for _, key in ipairs(IRH.MINI_KEYS) do
        if unitId ~= 0 and IRH.S.mini[key].unitId == unitId then return key end
    end
end

-- Identify a mini the first time we see it; also starts its enrage clock.
local function Learn(key, unitId, now)
    if not IRH.S.fighting or not key or not unitId or unitId == 0 then return end
    local m = IRH.S.mini[key]
    m.unitId = unitId
    if not m.seen then IRH.ActivateMini(key, now) end
end

---------------------------------------------------------------------------
-- Combat events
---------------------------------------------------------------------------
-- Returns a readable name, whether it is you, and the group tag if known
local function TargetName(targetId, targetName)
    local tag = units[targetId]
    if tag and DoesUnitExist(tag) then
        return GetUnitDisplayName(tag), AreUnitsEqual(tag, "player"), tag
    end
    local name = zo_strformat("<<1>>", targetName or "")
    if name == "" then return "unknown", false end
    for i = 1, GetGroupSize() do -- prefer the @name when we can match the character
        local member = GetGroupUnitTagByIndex(i)
        if member and zo_strformat("<<1>>", GetUnitName(member)) == name then
            return GetUnitDisplayName(member), AreUnitsEqual(member, "player"), member
        end
    end
    return name, name == zo_strformat("<<1>>", GetUnitName("player"))
end

local Combat = {}

Combat[ID.cone] = function(now, result, hitValue, targetName, targetId)
    if result ~= ACTION_RESULT_BEGIN or hitValue ~= 2000 then return end
    local S = IRH.S
    local name, onMe, tag = TargetName(targetId, targetName)
    S.coneUntil, S.coneOnMe = now + 5, onMe
    S.coneTarget = onMe and "YOU" or name
    if tag and not onMe then IRH.Markers.Cone(tag) end
    S.mini.llothis.next.cone = now + IRH.T.cone
end

Combat[ID.bolts] = function(now, result)
    local S = IRH.S
    if result == ACTION_RESULT_BEGIN then
        S.boltsUp, S.boltsAt, S.boltsSeen, S.lastBolt = true, now, 0, 0
        S.mini.llothis.next.bolts = now
    elseif result == ACTION_RESULT_EFFECT_FADED then
        if S.boltsUp then S.boltsUp, S.boltsEnded = false, now end
        if S.mini.llothis.active then S.mini.llothis.next.bolts = now + IRH.T.bolts end
    end
end

-- one bolt can raise several events at once, so group those within half a second
Combat[ID.boltHit] = function(now)
    local S = IRH.S
    if S.boltsUp and now - S.lastBolt > 0.5 then
        S.boltsSeen, S.lastBolt = S.boltsSeen + 1, now
    end
end

Combat[ID.gas] = function(now, result)
    if result ~= ACTION_RESULT_BEGIN then return end
    local m = IRH.S.mini.llothis
    IRH.S.gasUntil = now + 4
    m.next.gas = now + IRH.T.gas
    IRH.ClearSightings("llothis") -- he moved, old sightings are wrong
    PlaySound(SOUNDS.DUEL_START)
end

Combat[ID.felmsJump] = function(now, result, _, targetName, targetId, _, sourceId)
    if result ~= ACTION_RESULT_BEGIN then return end
    local name, onMe = TargetName(targetId, targetName)
    IRH.S.felmsUntil = now + 3
    IRH.S.felmsTarget = onMe and "YOU" or name
    if onMe then PlaySound(SOUNDS.DUEL_START) end
    Learn("felms", sourceId, now)
    local m = IRH.S.mini.felms
    m.jumps = (now - m.lastJump < 15) and m.jumps + 1 or 1
    m.lastJump, m.zone = now, nil
    -- three jumps about 2.9s apart, then the long cooldown
    m.next.jump = m.jumps < 3 and now + 2.9 or now + IRH.T.felmsJump
end

Combat[ID.llothisSpawn] = function(now, _, _, _, targetId)
    Learn("llothis", targetId, now)
end

local function OlmsCast(key, after)
    return function(now, result)
        if result ~= ACTION_RESULT_BEGIN then return end
        IRH.S.next[key] = now + IRH.T[key]
        if after then after(now) end
    end
end
Combat[ID.storm] = OlmsCast("storm", function(now) IRH.S.stormUntil = now + 6 end)
Combat[ID.steam] = OlmsCast("steam")
Combat[ID.charges] = OlmsCast("charges")
Combat[ID.fire] = function(now, result)
    if result ~= ACTION_RESULT_BEGIN then return end
    local S = IRH.S
    -- the three fires land within seconds of each other: react to the set once
    if now >= S.fireUntil and IRH.Shows("fire") then PlaySound(SOUNDS.DUEL_START) end
    S.fireUntil, S.next.fire = now + 6, now + IRH.T.fire
end
Combat[ID.jump] = function(now, result)
    if result == ACTION_RESULT_BEGIN then IRH.JumpSeen(now) end
end

-- 64508 only announces a protector. It can end while the protector is still
-- alive, so its fading is ignored: death or the shield dropping ends one.
local function ProtectorSeen(now, result, targetId)
    local S = IRH.S
    if result == ACTION_RESULT_EFFECT_GAINED and not S.protectors[targetId] then
        S.protectors[targetId] = now
        IRH.ClearSightings("protector")
        PlaySound(SOUNDS.DUEL_START)
    end
end

local function ProtectorDied(now, targetId)
    if not IRH.S.protectors[targetId] then return end
    IRH.S.protectors[targetId] = nil
    IRH.ClearSightings("protector")
    IRH.ProtectorGone(now)
end
Combat[ID.protector] = function(now, result, _, _, targetId) ProtectorSeen(now, result, targetId) end

local function OnCombat(_, result, _, _, _, _, sourceName, _, targetName, _, hitValue, _, _, _, sourceId, targetId, abilityId)
    local fn = Combat[abilityId]
    if not fn then return end
    Debug(string.format("combat %d %s r=%d v=%d", abilityId, GetAbilityName(abilityId), result, hitValue))
    fn(IRH.Now(), result, hitValue, targetName, targetId, sourceName, sourceId)
end

local function OnInterrupt(_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, targetId)
    if MiniById(targetId) == "llothis" then
        if IRH.S.boltsUp then IRH.S.boltsUp, IRH.S.boltsEnded = false, IRH.Now() end
        IRH.S.mini.llothis.next.bolts = IRH.Now() + IRH.T.bolts
    end
end

-- Felms has no spawn effect to watch, so match him by name (English client)
local function OnAnyCombat(_, result, _, _, _, _, sourceName, _, targetName, _, _, _, _, _, sourceId, targetId)
    local now = IRH.Now()
    if result == ACTION_RESULT_DIED or result == ACTION_RESULT_DIED_XP then ProtectorDied(now, targetId) end
    Learn(MiniByName(sourceName), sourceId, now)
    Learn(MiniByName(targetName), targetId, now)
end

---------------------------------------------------------------------------
-- Effects
---------------------------------------------------------------------------
local function OnEffect(_, changeType, _, _, _, _, _, _, _, _, _, _, _, unitName, unitId, abilityId)
    local now = IRH.Now()
    if abilityId == ID.shield then
        Debug("shield change " .. changeType .. " on " .. tostring(unitName))
        -- only Olms being shielded blocks boss damage
        if unitName and unitName:find("Olms") then
            local was = IRH.S.shield
            IRH.S.shield = changeType ~= EFFECT_RESULT_FADED
            if was and not IRH.S.shield then
                IRH.S.protectors = {}
                IRH.ClearSightings("protector")
                IRH.ProtectorGone(now)
            end
        end
        return
    end
    local key = MiniById(unitId) or MiniByName(unitName)
    if not key or not IRH.S.fighting then return end
    local m = IRH.S.mini[key]
    m.unitId = unitId
    if abilityId == ID.dormant then
        if changeType == EFFECT_RESULT_GAINED then
            IRH.DormantMini(key, now)
        elseif changeType == EFFECT_RESULT_FADED then
            IRH.ActivateMini(key, now)
        end
    elseif abilityId == ID.enrage then
        m.enraged = changeType ~= EFFECT_RESULT_FADED
        m.enragedAt = m.enraged and (m.enragedAt or IRH.Now()) or nil
    end
end

---------------------------------------------------------------------------
-- Tick
---------------------------------------------------------------------------
-- Put the group's target marker on Llothis whenever someone's crosshair finds him
-- without it (his jumps knock it off). Assigning the marker he already has would
-- remove it, so check first.
local lastMark, lastReport = 0, 0
local function MarkLlothis(now)
    if MiniByName(GetUnitName("reticleover")) ~= "llothis" then return end
    local marker = IRH.sv.marker
    local current = GetUnitTargetMarkerType("reticleover")
    local m = IRH.S.mini.llothis
    local why
    if marker == 0 then why = "marking is off"
    elseif m.seen and not m.active then why = "addon thinks he is down"
    elseif current == marker then why = "already marked"
    elseif now - lastMark < 1 then why = "waiting after last attempt"
    end
    if IRH.debug and (not why or now - lastReport >= 1) then
        lastReport = now
        d(string.format("[IRH] Llothis in crosshair: marker now %s, %s",
            tostring(current), why or ("placing " .. marker)))
    end
    if why then return end
    lastMark = now
    AssignTargetMarkerToReticleTarget(marker)
end

local function ReadReticle(now)
    MarkLlothis(now)
    local name = GetUnitName("reticleover")
    if not name or name == "" then return end
    local key = MiniByName(name)
    local kind
    if key then
        local m = IRH.S.mini[key]
        local hp, max = GetUnitPower("reticleover", POWERTYPE_HEALTH)
        if m.active and max > 0 then m.hp, m.maxHp = hp, max end
        if key == "llothis" and m.active then kind = "llothis" end
    elseif name:find("Protector") and not IsUnitDead("reticleover") then
        kind = "protector"
    end
    if not kind then return end
    local _, x, _, z = GetUnitRawWorldPosition("player")
    local h = GetPlayerCameraHeading()
    IRH.AddSighting(kind, "me", x, z, h, now)
    IRH.Share.SendSighting(kind, h, now)
end

local function GroupInCombat()
    if IsUnitInCombat("player") then return true end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitInCombat(tag) then return true end
    end
    return false
end

local function ReadBoss()
    if not (GetUnitName("boss1") or ""):find("Olms") then return nil end
    return GetUnitPower("boss1", POWERTYPE_HEALTH)
end

local Stop -- defined below
local idleSince
local function Tick()
    local now = IRH.Now()
    if IRH.testUntil then
        if now < IRH.testUntil then IRH.UI.Render(now) else Stop() end
        return
    end
    -- Being dead yourself does not end the pull, only the whole group dropping combat.
    local hp, max = ReadBoss()
    if hp and hp > 0 and GroupInCombat() then
        idleSince = nil
    else
        idleSince = idleSince or now
        if now - idleSince > 4 then Stop() end
        return
    end
    local S = IRH.S
    S.olms.hp, S.olms.max = hp, max
    IRH.SampleDPS(now)
    ReadReticle(now)
    for _, key in ipairs(IRH.MINI_KEYS) do -- in case the wake-up event is missed
        local m = S.mini[key]
        if m.seen and not m.active and now > m.returnAt + 2 then IRH.ActivateMini(key, m.returnAt) end
    end
    IRH.UI.SetHidden(false)
    IRH.UI.Render(now)
end

local function OnChat(_, channel, _, text)
    if channel == CHAT_CHANNEL_PARTY then IRH.ParseCall(text, IRH.Now()) end
end

---------------------------------------------------------------------------
-- Outside combat nothing runs except a light check, and only inside the trial.
---------------------------------------------------------------------------
local function Listen(name, event, fn, ...)
    local ns = IRH.name .. name
    EM:RegisterForEvent(ns, event, fn)
    if ... then EM:AddFilterForEvent(ns, event, ...) end
    handles[#handles + 1] = { ns, event }
end

local function OnGroupEffect(_, _, _, _, unitTag, _, _, _, _, _, _, _, _, _, unitId)
    units[unitId] = unitTag
end

local function Start()
    if running then return end
    running, idleSince = true, nil
    IRH.UI.HideWelcome()
    IRH.Markers.Hide()
    IRH.Reset()
    IRH.S.fighting = true
    for key, abilityId in pairs(ID) do
        if Combat[abilityId] then
            Listen("C" .. key, EVENT_COMBAT_EVENT, OnCombat, REGISTER_FILTER_ABILITY_ID, abilityId)
        end
    end
    Listen("Interrupt", EVENT_COMBAT_EVENT, OnInterrupt, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_INTERRUPT)
    Listen("Names", EVENT_COMBAT_EVENT, OnAnyCombat)
    for _, key in ipairs({ "dormant", "enrage", "shield" }) do
        Listen("E" .. key, EVENT_EFFECT_CHANGED, OnEffect, REGISTER_FILTER_ABILITY_ID, ID[key])
    end
    Listen("Group", EVENT_EFFECT_CHANGED, OnGroupEffect, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    -- mark the instant the crosshair lands on him, not at the next tick
    Listen("Aim", EVENT_RETICLE_TARGET_CHANGED, function()
        if not IRH.testUntil then MarkLlothis(IRH.Now()) end
    end)
    Listen("Chat", EVENT_CHAT_MESSAGE_CHANNEL, OnChat)
    EM:RegisterForUpdate(IRH.name .. "Tick", 200, Tick)
end

function Stop()
    if not running then return end
    running, IRH.testUntil = false, nil
    for _, h in ipairs(handles) do EM:UnregisterForEvent(h[1], h[2]) end
    handles = {}
    EM:UnregisterForUpdate(IRH.name .. "Tick")
    IRH.Reset()
    IRH.UI.Rest()
end

local function Watch()
    if running and not IRH.testUntil then return end
    local hp = ReadBoss()
    if hp and hp > 0 and GroupInCombat() then
        Stop() -- ends a preview if the real pull starts
        Start()
        Tick()
    end
end

local function OnTrialStarted()
    if not watching then return end
    IRH.UI.inTrial = true
    if not running then IRH.UI.ShowWelcome() end
end

local function OnTrialOver()
    IRH.UI.inTrial = false
    IRH.UI.HideWelcome()
    if not running then IRH.UI.Rest() end
end

local function CheckZone()
    local inTrial = GetZoneId(GetUnitZoneIndex("player")) == ZONE_ID
    -- Veteran: the panel waits for the trial timer (IsRaidInProgress covers a
    -- /reloadui). Normal has no timer, so it starts as you walk in.
    local normal = inTrial and GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_NORMAL
    IRH.UI.inTrial = inTrial and (normal or IsRaidInProgress())
    if inTrial and not running then IRH.UI.Rest() end
    if inTrial and not watching then
        watching = true
        if normal then IRH.UI.ShowWelcome() end
        EM:RegisterForUpdate(IRH.name .. "Watch", 500, Watch)
        EM:RegisterForEvent(IRH.name .. "Watch", EVENT_PLAYER_COMBAT_STATE, Watch)
    elseif not inTrial then
        if watching then
            watching = false
            EM:UnregisterForUpdate(IRH.name .. "Watch")
            EM:UnregisterForEvent(IRH.name .. "Watch", EVENT_PLAYER_COMBAT_STATE)
        end
        units = {}
        IRH.UI.HideWelcome()
        IRH.Markers.Hide()
        Stop()
        IRH.UI.Rest()
    end
end

---------------------------------------------------------------------------
-- Keybind callouts (they fill in party chat; you press Enter to send)
---------------------------------------------------------------------------
function IRH.CallProtector()
    local _, code = IRH.AimSpot()
    if not code then d("[IRH] No spot there. Aim at one of your six, or run /irh setspot.") return end
    StartChatInput("IRH protector " .. code, CHAT_CHANNEL_PARTY)
end

function IRH.ToggleMove()
    local unlock = not IRH.UI.unlocked
    IRH.UI.SetUnlocked(unlock)
    if unlock then d("[IRH] Panel unlocked: drag it with the mouse, then /irh lock.")
    else d("[IRH] Panel locked.") end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function Test()
    local now = IRH.Now()
    if IsUnitInCombat("player") then d("[IRH] The preview only runs out of combat.") return end
    Stop()
    Start()
    local S = IRH.S
    S.olms.max, S.olms.hp = 89263744, 89263744 * .82
    S.jumpUntil = IRH.Now() + 5
    S.dps.value = 400000
    IRH.ActivateMini("llothis", now - 100)
    IRH.ActivateMini("felms", now - 140)
    S.mini.llothis.next = { cone = now + 6, bolts = now + 3, gas = now + 11 }
    S.mini.felms.next = { jump = now + 9 }
    S.next = { storm = now + 14, steam = now + 8, charges = now + 5 }
    S.coneUntil, S.coneTarget = now + 30, "@ExampleTank"
    IRH.testUntil = now + 30
    IRH.UI.SetHidden(false)
end

IRH.Test = Test

local function Help()
    d("[IRH] /irh test | unlock | lock | split | join | timers | damage | cone | scale 1.2 | setspot ef/eb/ub/mb/xf/xb | resetspots | show | share | aim | flip")
    d("[IRH] /irh dps 450 (thousands, 0 = auto) | marker 1-8 (0 = off) | ding | toggle olms | opacity 60 | next 10 (or all) | welcome | debug")
end

local function Slash(text)
    local cmd, a, b = (text or ""):lower():match("^%s*(%S*)%s*(%S*)%s*(%S*)")
    local sv = IRH.sv
    if cmd == "test" then
        Test()
    elseif cmd == "unlock" then IRH.UI.SetUnlocked(true)
    elseif cmd == "lock" then IRH.UI.SetUnlocked(false)
    elseif cmd == "timers" then
        IRH.UI.SetTimers(sv.timers == false)
        d(sv.timers and "[IRH] Timers shown." or "[IRH] Timers hidden: priority target and alerts only.")
    elseif cmd == "damage" then
        sv.damage = sv.damage == false
        d(sv.damage and "[IRH] Group damage and Olms health shown." or "[IRH] Group damage and Olms health hidden.")
    elseif cmd == "cone" then
        sv.coneMarker = sv.coneMarker == false
        d(sv.coneMarker and "[IRH] CONE marker over teammates on." or "[IRH] CONE marker off.")
    elseif cmd == "split" then
        IRH.UI.SetSplit(true)
        d("[IRH] Alerts and timers are separate. /irh unlock to move them, /irh join to rejoin.")
    elseif cmd == "join" then
        IRH.UI.SetSplit(false)
        d("[IRH] Alerts and timers are one panel.")
    elseif cmd == "scale" and tonumber(a) then
        IRH.UI.SetScale(tonumber(a))
    elseif cmd == "setspot" and IRH.SPOT_NAMES[a] then
        local _, x, _, z = GetUnitRawWorldPosition("player")
        sv.spots[a] = { x = x, z = z }
        d("[IRH] Saved " .. IRH.SPOT_NAMES[a])
    elseif cmd == "toggle" then
        local key = a == "jumps" and "felmsJumps" or a
        if sv.show[key] == nil then
            d("[IRH] /irh toggle olms | protectors | llothis | felms | jumps | fire")
        else
            sv.show[key] = not sv.show[key]
            d("[IRH] " .. a .. (sv.show[key] and " shown" or " hidden"))
        end
    elseif cmd == "welcome" then IRH.UI.ShowWelcome()
    elseif cmd == "opacity" and tonumber(a) then IRH.UI.SetOpacity(tonumber(a))
    elseif cmd == "next" and (a == "all" or tonumber(a)) then
        sv.lookahead = a == "all" and 0 or math.max(3, math.min(20, math.floor(tonumber(a))))
        d("[IRH] Coming Up shows " .. (sv.lookahead == 0 and "everything" or "the next " .. sv.lookahead .. " seconds"))
    elseif cmd == "ding" then
        sv.ding = not sv.ding
        d("[IRH] Dings before Llothis channels: " .. (sv.ding and "on" or "off"))
    elseif cmd == "resetspots" then
        for key, s in pairs(IRH.defaults.spots) do sv.spots[key] = { x = s.x, z = s.z } end
        d("[IRH] Protector spots reset to the built-in ones")
    elseif cmd == "show" then IRH.Markers.Toggle()
    elseif cmd == "share" then IRH.Share.SendSpots()
    elseif cmd == "aim" then d("[IRH] Aiming at: " .. (IRH.AimSpot() or "nothing calibrated"))
    elseif cmd == "flip" then sv.flip = not sv.flip d("[IRH] Aim direction flipped")
    elseif cmd == "dps" and tonumber(a) then sv.dpsOverride = tonumber(a) * 1000 d("[IRH] dps " .. a .. "k")
    elseif cmd == "marker" and tonumber(a) and tonumber(a) >= 0 and tonumber(a) <= 8 then
        sv.marker = math.floor(tonumber(a)) d("[IRH] Llothis marker " .. sv.marker)
    elseif cmd == "debug" then IRH.debug = not IRH.debug d("[IRH] debug " .. tostring(IRH.debug))
    else Help() end
end

local function OnLoaded(_, addonName)
    if addonName ~= IRH.name then return end
    EM:UnregisterForEvent(IRH.name, EVENT_ADD_ON_LOADED)
    IRH.sv = ZO_SavedVars:NewAccountWide("IRHelperSV", 1, nil, IRH.defaults)
    IRH.UI.Init()
    IRH.Share.Init()
    IRH.Settings.Init()
    SLASH_COMMANDS["/irh"] = Slash
    EM:RegisterForEvent(IRH.name .. "Trial", EVENT_RAID_TRIAL_STARTED, OnTrialStarted)
    EM:RegisterForEvent(IRH.name .. "TrialDone", EVENT_RAID_TRIAL_COMPLETE, OnTrialOver)
    EM:RegisterForEvent(IRH.name .. "TrialFail", EVENT_RAID_TRIAL_FAILED, OnTrialOver)
    EM:RegisterForEvent(IRH.name, EVENT_PLAYER_ACTIVATED, CheckZone)
end

ZO_CreateStringId("SI_BINDING_NAME_IRH_MOVE", "Move panel (unlock / lock)")
ZO_CreateStringId("SI_BINDING_NAME_IRH_PROTECTOR", "Call protector (where I'm aiming)")
EM:RegisterForEvent(IRH.name, EVENT_ADD_ON_LOADED, OnLoaded)
