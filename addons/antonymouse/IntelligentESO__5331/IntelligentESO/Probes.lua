-- Opt-in observations. Keep callback payloads separate from sampled state.
IntelligentESOProbes = {}
local probes = IntelligentESOProbes
local recorder = IntelligentESORecorder
local namespace = "IntelligentESO.Probes"
local registered = {}
local health = COMBAT_MECHANIC_FLAGS_HEALTH
local observeDeath
local lastTarget, presence, activeId, lastFocus
local selection, active
local motionKey, moving, lastMotion, lastPoll = namespace .. ".Motion"
local locationKey, lastLocation = namespace .. ".Location"

-- Raw world coordinates and a real zone ID, independent of the map the
-- player is browsing. Never infer an interior from a translated place name.
local coordinates = GetUnitRawWorldPosition or GetUnitWorldPosition
function probes.position()
    if not coordinates or not IsPlayerActivated() then return end
    local zone, x, y, z = coordinates("player")
    if not zone or zone<=0 then return end
    local parent = GetParentZoneId and GetParentZoneId(zone)
    local dungeon = IsUnitInDungeon and IsUnitInDungeon("player") or false
    local whole = dungeon or (parent and parent>0 and parent~=zone) or false
    if not whole and (not x or not y or not z or (x==0 and y==0 and z==0)) then return end
    return {zoneId=zone, x=x, y=y, z=z, wholeZone=whole, dungeon=dungeon, parentZoneId=parent}
end

local function pollLocation()
    if not active then return end
    local loc = probes.position()
    local old = lastLocation
    if not loc and not old then return end
    if old and loc and old.zoneId==loc.zoneId and old.wholeZone==loc.wholeZone
        and (loc.wholeZone or (old.x==loc.x and old.y==loc.y and old.z==loc.z)) then return end
    lastLocation = loc
    recorder.captureWith({position=loc or false}, "PROBE_LOCATION", 0)
end

local function quest(index)
    if type(index) ~= "number" or index < 1 or not IsValidQuestIndex(index) then return nil end
    local kind = GetJournalQuestType(index)
    local display = GetJournalQuestZoneDisplayType(index)
    local category
    if kind == QUEST_TYPE_GUILD then category = "guild"
    elseif kind == QUEST_TYPE_CRAFTING then category = "craft"
    elseif kind == QUEST_TYPE_MAIN_STORY then category = "main"
    elseif kind == QUEST_TYPE_COMPANION then category = "companion"
    elseif kind == QUEST_TYPE_DUNGEON then category = "dungeon"
    elseif display == ZONE_DISPLAY_TYPE_ZONE_STORY then category = "zone"
    else category = "other" end
    return {index = index, id = GetJournalQuestId(index), rawType = kind,
        zoneDisplay = display, category = category,
        isZoneStory = display == ZONE_DISPLAY_TYPE_ZONE_STORY}
end

local function readFocus()
    local found
    for i = 1, GetNumTracked() do
        local kind, a, b = GetTrackedByIndex(i)
        if kind == TRACK_TYPE_QUEST and GetTrackedIsAssisted(kind, a, b) then
            if found then return {status = "ambiguous"} end
            found = {index = a, param2 = b, quest = quest(a)}
            found.status = found.quest and "assisted" or "unresolved"
        end
    end
    return found or {status = "none"}
end

local function focus(baseline)
    local current, wall = readFocus(), GetTimeStamp()
    selection:observe(current, wall, baseline)
    current.observedAt = wall
    if selection.id and selection.id > 0 then current.selectedAt = selection.saved.selectedAt end
    return current
end

-- Some assisted changes produce no tracking callback. Maintain just the
-- selection clock outside a recording. The recorder still owns trace opt-in.
local function pollFocus()
    if not active then return end
    local current = focus()
    local old = lastFocus
    if old and current.status == old.status and current.index == old.index
        and current.param2 == old.param2
        and (current.quest and current.quest.id) == (old.quest and old.quest.id) then
        return
    end
    lastFocus = current
    recorder.captureWith({previousFocus = old, focus = current}, "PROBE_FOCUS_CHANGED", 0)
end

function probes.initialize(saved)
    saved.questFocus = saved.questFocus or {}
    selection = IntelligentESOQuests.new(saved.questFocus)
    active, lastFocus = false, nil
    EVENT_MANAGER:RegisterForUpdate(namespace .. ".Focus", 1000, pollFocus)
end

function probes.activate()
    moving, lastPoll = nil, nil
    active = true
    lastFocus = focus(true)
end

function probes.deactivate()
    active = false
end

local function playerHealth()
    local current, maximum, effective = GetUnitPower("player", health)
    return {current = current, maximum = maximum, effective = effective}
end

local function target()
    local tag = "reticleover"
    if not DoesUnitExist(tag) or IsUnitPlayer(tag) or IsUnitDead(tag) then return nil end
    local reaction = GetUnitReaction(tag)
    local disposition
    if reaction == UNIT_REACTION_HOSTILE then disposition = "hostile"
    elseif not IsUnitAttackable(tag) then return nil
    elseif reaction == UNIT_REACTION_NEUTRAL then disposition = "neutral"
    else disposition = "other_attackable" end
    local current, maximum, effective = GetUnitPower(tag, health)
    return {name = GetUnitName(tag), reaction = reaction, disposition = disposition,
        unitType = GetUnitType(tag),
        difficulty = GetUnitDifficulty(tag), current = current, maximum = maximum, effective = effective}
end

local function updatePresence(row)
    local id = row.state.companionId
    if row.event == "EVENT_COMPANION_DEACTIVATED" then id = 0
    elseif row.event == "EVENT_COMPANION_ACTIVATED" then id = row.args[1] end
    -- A state change can expose the new ID before its activation callback.
    if id ~= activeId then
        activeId = id
        presence = id ~= 0 and row.seq or nil
    end
end

-- Each presence token marks the first observed row of an interval in this run.
-- Original state fields are left intact even when callback arguments disagree.
function probes.enrich(row)
    local event = row.event
    local data = {}
    row.probe = data
    updatePresence(row)
    data.presence = presence
    if event == "EVENT_MOUNTED_STATE_CHANGED" then
        data.mounted = row.args[1]
        moving, lastPoll = nil, nil
    elseif event == "EVENT_ZONE_CHANGED" then
        data.zone = row.args[1] ~= "" and row.args[1] or row.state.zone
    end

    local sample = event == "PROBE_SNAPSHOT" or event == "EVENT_PLAYER_ACTIVATED"
    -- Character quest history is independent of the selected quest and of rapport.
    if sample or (event == "EVENT_QUEST_REMOVED" and row.args[1] == true) then
        data.completedQuests = {}
        if HasCompletedQuest then
            for name, id in pairs(IntelligentESORuleData.rules.questMilestones) do
                local ok, done = pcall(HasCompletedQuest, id)
                if ok and type(done) == "boolean" then data.completedQuests[name] = done end
            end
        end
    end
    if coordinates and (sample or event=="EVENT_ZONE_CHANGED" or event=="EVENT_COMPANION_ACTIVATED"
        or event=="EVENT_PLAYER_COMBAT_STATE" or event=="EVENT_ACTIVE_COMPANION_STATE_CHANGED") then
        lastLocation = probes.position()
        data.position = lastLocation or false
        if event=="EVENT_ZONE_CHANGED" then data.subZoneId=row.args[5] end
    end
    if sample or event == "EVENT_TRACKING_UPDATE" or event:sub(1, 12) == "EVENT_QUEST_" then
        data.focus = focus()
        lastFocus = data.focus
    end
    if event == "EVENT_QUEST_ADDED" or event == "EVENT_QUEST_ADVANCED"
        or event == "EVENT_QUEST_CONDITION_COUNTER_CHANGED" then
        data.eventQuest = quest(row.args[1])
    elseif event == "EVENT_QUEST_REMOVED" then
        -- The removed journal slot may already belong to another quest.
        data.removedId = row.args[6]
        data.completed = row.args[1]
    end

    if sample or event == "EVENT_PLAYER_COMBAT_STATE" or event == "EVENT_PLAYER_DEAD"
        or event == "EVENT_PLAYER_ALIVE" then
        data.inCombat = IsUnitInCombat("player")
        data.dead = IsUnitDead("player")
        data.health = playerHealth()
    end
    if sample or event == "EVENT_CHATTER_BEGIN" or event == "EVENT_CHATTER_END"
        or event == "EVENT_CONVERSATION_UPDATED" or event == "EVENT_SHOW_SUBTITLE"
        or event == "EVENT_SET_SUBTITLE" then
        data.interaction = GetInteractionType()
    end
    if sample then
        data.target = target()
        lastTarget = data.target and data.target.name
    end
end

function probes.finalize(row)
    local e = row.event
    if e == "PROBE_SNAPSHOT" or e == "EVENT_PLAYER_ACTIVATED" or e == "EVENT_PLAYER_COMBAT_STATE"
        or e == "EVENT_COMBAT_EVENT" or e == "EVENT_RETICLE_TARGET_CHANGED" then
        observeDeath(row)
    end
end

local function onReticle(code)
    local observation = target()
    if not observation and not lastTarget then return end
    lastTarget = observation and observation.name
    recorder.captureWith({target=observation, lost=not lastTarget}, "EVENT_RETICLE_TARGET_CHANGED", code)
end

local function onPower(code, tag, index, kind, value, maximum, effective)
    if tag == "player" and kind == health then
        recorder.capture("EVENT_POWER_UPDATE", code, tag, index, kind, value, maximum, effective)
    end
end

local function onCombat(code, result, isError, ability, graphic, slot, sourceName,
                        sourceType, targetName, targetType, value, power, damage,
                        log, sourceId, targetId, abilityId, overflow)
    -- Death notifications can refer to the
    -- same victim more than once and do not establish personal kill credit.
    local signal
    if result == ACTION_RESULT_KILLING_BLOW then signal = "killing_blow"
    elseif result == ACTION_RESULT_DIED then signal = "died"
    elseif result == ACTION_RESULT_DIED_XP then signal = "died_xp"
    elseif result == ACTION_RESULT_DIED_COMPANION_XP then signal = "died_companion_xp" end
    local seq = recorder.combat(result, isError, sourceType, targetType, value,
        sourceId, targetId, abilityId, signal)
    if not signal or isError then return end

    local source
    if sourceType == COMBAT_UNIT_TYPE_PLAYER then source = "player"
    elseif sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then source = "pet"
    elseif sourceType == COMBAT_UNIT_TYPE_PLAYER_COMPANION then source = "companion"
    elseif sourceType == COMBAT_UNIT_TYPE_GROUP then source = "group"
    else source = "other" end

    -- OTHER can include players. Keep the numeric identities, never combat names.
    local fields = {signal=signal, combatSeq=seq, source=source, targetId=targetId}
    if lastTarget then fields.sameReticleName = targetName == lastTarget end
    recorder.captureWith(fields, "EVENT_COMBAT_EVENT", code, result, isError, ability,
        graphic, slot, nil, sourceType, nil, targetType, value, power, damage, log,
        sourceId, targetId, abilityId, overflow)
end

local function subscribe(name, handler, result)
    local code = _G[name]
    if not code then return end
    local callback = handler or function(...) recorder.capture(name, ...) end
    -- Separate namespaces make the four result filters alternatives.
    local key = result and (namespace .. "." .. result) or namespace
    EVENT_MANAGER:RegisterForEvent(key, code, callback)
    if result then
        EVENT_MANAGER:AddFilterForEvent(key, code, REGISTER_FILTER_COMBAT_RESULT, result)
    end
    registered[#registered + 1] = {key = key, code = code}
end

-- Check motion once a second. Save only changes and checkpoints. A delayed
-- sampler cannot vouch for what happened during a loading screen or stall.
local function pollMotion()
    local now = GetGameTimeMilliseconds()
    local settings = IntelligentESORuleData.rules.situations
    if not active or not IsPlayerActivated() or not IsMounted() then
        moving, lastPoll = nil, nil
        return
    end
    local valid = not IsUnitDead("player") and not IsUnitInCombat("player")
        and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui"))
    local value
    if valid then value = IsPlayerMoving() end
    local gap = lastPoll and (now - lastPoll) % 4294967296 > settings.motionSampleSeconds * 2500
    lastPoll = now
    if type(value) ~= "boolean" then
        if moving ~= nil then recorder.captureWith({interrupted=true}, "PROBE_MOTION", 0) end
        moving = nil
    elseif gap or value ~= moving
        or (now - lastMotion) % 4294967296 >= settings.motionCheckpointSeconds * 1000 then
        recorder.captureWith({moving=value, interrupted=gap or moving == nil or nil}, "PROBE_MOTION", 0)
        moving, lastMotion = value, now
    end
end

function probes.start(combat)
    if coordinates then
        EVENT_MANAGER:RegisterForUpdate(locationKey, IntelligentESORuleData.rules.places.sampleSeconds*1000, pollLocation)
    end
    if IsPlayerMoving then
        local interval = IntelligentESORuleData.rules.situations.motionSampleSeconds
        EVENT_MANAGER:RegisterForUpdate(motionKey, interval * 1000, pollMotion)
    end
    if not active then probes.activate() end
    if combat then combat.deaths, observeDeath = IntelligentESODeaths.new() end
    for _, name in ipairs({
        "EVENT_PLAYER_COMBAT_STATE", "EVENT_PLAYER_DEAD", "EVENT_PLAYER_ALIVE",
        "EVENT_ACTIVE_COMPANION_STATE_CHANGED", "EVENT_TRACKING_UPDATE",
        "EVENT_QUEST_LIST_UPDATED", "EVENT_QUEST_COMPLETE",
        "EVENT_QUEST_CONDITION_COUNTER_CHANGED", "EVENT_CHATTER_BEGIN", "EVENT_CHATTER_END",
    }) do subscribe(name) end
    subscribe("EVENT_RETICLE_TARGET_CHANGED", onReticle)
    -- Record timing, channel and option counts without names or dialogue text.
    subscribe("EVENT_CONVERSATION_UPDATED", function(code, _, count)
        recorder.capture("EVENT_CONVERSATION_UPDATED", code, nil, count)
    end)
    subscribe("EVENT_SHOW_SUBTITLE", function(code, channel)
        recorder.capture("EVENT_SHOW_SUBTITLE", code, channel, nil, nil)
    end)
    subscribe("EVENT_SET_SUBTITLE", function(code, text)
        recorder.captureWith({hasText=text ~= nil and text ~= ""}, "EVENT_SET_SUBTITLE", code, nil)
    end)
    subscribe("EVENT_POWER_UPDATE", onPower)
    if combat and combat.mode == "full" then
        subscribe("EVENT_COMBAT_EVENT", onCombat)
    else
        for _, result in pairs({ACTION_RESULT_KILLING_BLOW, ACTION_RESULT_DIED,
            ACTION_RESULT_DIED_XP, ACTION_RESULT_DIED_COMPANION_XP}) do
            subscribe("EVENT_COMBAT_EVENT", onCombat, result)
        end
    end
    EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, health)
    recorder.capture("PROBE_SNAPSHOT", 0)
end

function probes.stop()
    if coordinates then EVENT_MANAGER:UnregisterForUpdate(locationKey) end
    lastLocation = nil
    if IsPlayerMoving then EVENT_MANAGER:UnregisterForUpdate(motionKey) end
    moving, lastPoll = nil, nil
    for _, event in ipairs(registered) do
        EVENT_MANAGER:UnregisterForEvent(event.key, event.code)
    end
    observeDeath = nil
    registered = {}
    activeId, presence, lastTarget = nil, nil, nil
end
