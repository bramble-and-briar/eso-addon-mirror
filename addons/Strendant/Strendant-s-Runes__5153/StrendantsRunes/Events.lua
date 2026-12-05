-- Strendant's Runes - events: hits on you, your own skills, effects, crowd control, and the
-- per-profile lists of runes that the handlers need

local R = StrendantsRunes
local I = R.I
local Clamp, Lower, st, RT, EachRune = I.Clamp, I.Lower, I.st, I.RT, I.EachRune
local Matches, ProcKey, AlertListMatch = I.Matches, I.ProcKey, I.AlertListMatch
local HARD_CC, CcStart, CcEnd = I.HARD_CC, I.CcStart, I.CcEnd
local DODGE_MS = 650
local ROLL_DODGE_ID = 28549

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

-- Per-profile lists of runes that events need, rebuilt after any settings change,
-- so event handlers never walk all rings and never create closures.
local cache
local alertCache = {}
-- the game's compass bar: hidden when asked (P.hideGameCompass). Its fragment leaves the HUD scenes,
-- so the game does not bring it back; the boss bar is a control of its own and stays.
local compassHidden = nil
function R.ApplyGameCompass()
    local want = (R.P and R.P.hideGameCompass) and true or false
    if want == compassHidden then return end
    compassHidden = want
    for _, sc in ipairs({ HUD_SCENE, HUD_UI_SCENE }) do
        if want then sc:RemoveFragment(COMPASS_FRAME_FRAGMENT) else sc:AddFragment(COMPASS_FRAME_FRAGMENT) end
    end
    if want then ZO_CompassFrame:SetHidden(true) end
end
-- after any settings change: the lists below are rebuilt, events registered as the runes need,
-- and the drawing woken up (it sleeps while nothing can be seen)
function R.InvalidateCaches()
    alertCache = {}
    cache = nil
    I.SlotsChanged()
    R.ApplyGameCompass()
    if R.sv then I.UpdateEvents(); I.Wake() end
end
local function Cache()
    if cache then return cache end
    cache = { dot = {}, cooldown = {}, alert = {}, cc = false, block = false, res = {}, procHit = {} }
    EachRune(function(rune, ring)
        local k = rune.type
        if k == "dot" or k == "cooldown" or k == "alert" then
            local list = cache[k]
            list[#list + 1] = rune
        elseif k == "cc" then
            cache.cc = true
        elseif k == "block" then
            cache.block = true
        elseif k == "food" then
            cache.food = true
        elseif k == "proc" and rune.trigger == "hit" and rune.procId then
            local list = cache.procHit[rune.procId] or {}
            list[#list + 1] = rune
            cache.procHit[rune.procId] = list
        end
        -- the stamina / magicka rune a block rune copies: the first on an enabled ring
        if (k == "stamina" or k == "magicka") and (not cache.res[k] or (ring.enabled and not cache.res[k .. "On"])) then
            cache.res[k] = rune
            cache.res[k .. "On"] = ring.enabled or nil
        end
    end)
    return cache
end

local RESULT_CC = {
    [ACTION_RESULT_STUNNED] = "stun",
    [ACTION_RESULT_FEARED] = "fear",
    [ACTION_RESULT_CHARMED] = "charm",
    [ACTION_RESULT_LEVITATED] = "pull",
    [ACTION_RESULT_KNOCKBACK] = "knockback",
    [ACTION_RESULT_ROOTED] = "immobilize",
    [ACTION_RESULT_SNARED] = "snare",
    [ACTION_RESULT_OFFBALANCE] = "offbalance",
    [ACTION_RESULT_DISORIENTED] = "disorient",
    [ACTION_RESULT_SILENCED] = "silence",
}
local BREAK_FREE_ID = 16565

-- 3.20: a hit you blocked: the block rune shakes (by the hit's size against your max health)
-- and throws sparks. I.blockHit.seq counts the hits, Update reacts to new ones.
local BLOCKED = { [ACTION_RESULT_BLOCKED] = true, [ACTION_RESULT_BLOCKED_DAMAGE] = true }
local blockHit = { seq = 0, k = 0 }
I.blockHit = blockHit
local PT_HP = COMBAT_MECHANIC_FLAGS_HEALTH

-- combat events that hit the player (filtered by the game: target = player, no errors)
local function OnHit(_, result, _, abilityName, _, _, _, sourceType, _, _, hitValue, _, _, _, _, _, abilityId)
    if BLOCKED[result] and Cache().block then
        local _, max, eff = GetUnitPower("player", PT_HP)
        local m = (eff and eff > 0) and eff or max or 0
        blockHit.k = m > 0 and Clamp(hitValue / (m * 0.05), 0.3, 1) or 0.6
        blockHit.seq = blockHit.seq + 1
    end
    local kind = RESULT_CC[result]
    if kind then
        local ms = (hitValue >= 300 and hitValue <= 30000) and hitValue or 3000
        CcStart(kind, GetGameTimeMilliseconds() + ms)
    end
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then return end
    local alerts = Cache().alert
    if #alerts == 0 then return end
    local list = alertCache[abilityId]
    if not list then
        list = {}
        local lname = Lower(abilityName)
        for _, rune in ipairs(alerts) do
            if AlertListMatch(rune, lname, abilityId) then list[#list + 1] = rune end
        end
        alertCache[abilityId] = list
    end
    if #list > 0 then
        local now = GetGameTimeMilliseconds()
        for _, rune in ipairs(list) do RT(rune).alertUntil = now + (rune.secs or 5) * 1000 end
    end
end

-- the player's own combat events (filtered: source = player, no errors): roll dodge, break free
local catch = I.catch
-- light, heavy and weapon attacks (told by the slot type the game sends, in any language)
local WEAPON_ATTACK = { [ACTION_SLOT_TYPE_LIGHT_ATTACK] = true, [ACTION_SLOT_TYPE_HEAVY_ATTACK] = true,
                        [ACTION_SLOT_TYPE_WEAPON_ATTACK] = true }
local function OnOwn(_, _, _, abilityName, _, slotType, _, _, _, _, _, _, _, _, _, _, abilityId)
    if abilityId == ROLL_DODGE_ID then
        st.dodgeUntil = GetGameTimeMilliseconds() + DODGE_MS
        return
    elseif abilityId == BREAK_FREE_ID then
        for _, k in ipairs(HARD_CC) do CcEnd(k) end
        return
    end
    -- 3.20: proc runes lit by one of your hits (a set proc): from the first hit for rune.dur
    -- seconds; hits while it is lit do not restart it (a proc that ticks would never end)
    local list = Cache().procHit[abilityId]
    if list then
        local now = GetGameTimeMilliseconds()
        for _, rune in ipairs(list) do
            local t = RT(rune)
            if now >= (t.procUntil or 0) then t.procUntil = now + (rune.dur or R.PROC_DUR) * 1000 end
        end
    end
    -- catching: new ids of your own hits, without your slotted skills and light / heavy attacks
    if catch.untilT > 0 and abilityId > 0 and not catch.seen["hit:" .. abilityId]
        and not WEAPON_ATTACK[slotType] and not I.FindSlot(abilityId) then
        I.Caught("hit", abilityId, abilityName)
    end
end

-- (knockback, disorient and off balance have no status effect type: they come from combat results)
local STATUS_CC = {
    [STATUS_EFFECT_TYPE_STUN] = "stun",
    [STATUS_EFFECT_TYPE_FEAR] = "fear",
    [STATUS_EFFECT_TYPE_CHARM] = "charm",
    [STATUS_EFFECT_TYPE_LEVITATE] = "pull",
    [STATUS_EFFECT_TYPE_ROOT] = "immobilize",
    [STATUS_EFFECT_TYPE_SNARE] = "snare",
    [STATUS_EFFECT_TYPE_SILENCE] = "silence",
}

-- effects on the player (filtered to unit tag = player; registered only with a crowd control rune)
local function OnSelfEffect(_, changeType, _, _, _, _, endTime, _, _, _, _, _, statusType)
    local kind = STATUS_CC[statusType]
    if not kind then return end
    if changeType == EFFECT_RESULT_FADED then
        CcEnd(kind)
    else
        local now = GetGameTimeMilliseconds()
        local left = (endTime and endTime > 0) and (endTime - GetFrameTimeSeconds()) * 1000 or 3000
        CcStart(kind, now + Clamp(left, 300, 30000))
    end
end

local function OnStunned(_, stunned)
    if stunned then
        CcStart("stun", GetGameTimeMilliseconds() + 10000)
    else
        for _, k in ipairs(HARD_CC) do CcEnd(k) end
    end
end

-- a skill was used from the action bar: start manual cooldowns
local function OnSlotUsed(_, slot)
    local runes = Cache().cooldown
    local id = GetSlotBoundId(slot, GetActiveHotbarCategory())
    local now = GetGameTimeMilliseconds()
    for _, rune in ipairs(runes) do
        if rune.abilityId == id then RT(rune).castAt = now end
    end
end

-- effects the player applied (filtered to source = player; registered only with a DoT rune):
-- tracks DoTs on enemies. The game's filters cannot say "any unit but the player", so the
-- player's own buffs (also cast by the player) are left out here.
local function OnPlayerEffect(_, changeType, _, effectName, unitTag, beginTime, endTime, _, _, _, _, _, _, _, unitId, abilityId)
    if unitTag == "player" then return end
    local runes = Cache().dot
    local lname
    for _, rune in ipairs(runes) do
        local hit = rune.abilityId and rune.abilityId == abilityId
        if not hit then
            lname = lname or Lower(effectName)
            hit = Matches(ProcKey(rune), lname, abilityId)
        end
        if hit then
            local t = RT(rune)
            local key = tostring(unitId) .. ":" .. tostring(abilityId)
            if changeType == EFFECT_RESULT_FADED then
                t.dot[key] = nil
            else
                local nowS = GetFrameTimeSeconds()
                local b = (beginTime and beginTime > 0) and beginTime or nowS
                t.dot[key] = { b, (endTime and endTime > 0) and endTime or (nowS + 3600) }
            end
        end
    end
end

I.Cache = Cache

---------------------------------------------------------------------------
-- Events are registered only while something needs them, and unregistered when it no longer
-- does (after every settings change, and when "Catch a proc" starts or stops).
---------------------------------------------------------------------------
local em = EVENT_MANAGER
local registered = {}
local function Want(key, on, event, handler, ...)
    on = on and true or false
    if on == (registered[key] or false) then return end
    registered[key] = on
    local name = R.name .. key
    if on then
        em:RegisterForEvent(name, event, handler)
        if select("#", ...) > 0 then em:AddFilterForEvent(name, event, ...) end
    else
        em:UnregisterForEvent(name, event)
    end
end
local questWanted = false
local function AskQuest() I.AskQuestPositions() end
local QUEST_EVENTS = { EVENT_QUEST_ADDED, EVENT_QUEST_REMOVED, EVENT_QUEST_ADVANCED, EVENT_QUEST_CONDITION_COUNTER_CHANGED,
                       EVENT_QUEST_COMPLETE, EVENT_ZONE_CHANGED, EVENT_PLAYER_ACTIVATED }
function I.UpdateEvents()
    local P = R.P
    local c = Cache()
    local on = not P.off
    local alerts = #c.alert > 0
    local procHit = next(c.procHit) ~= nil
    local catching = I.catch.untilT > 0
    -- hits on you: a blocked hit (block rune), crowd control, PvP alerts
    Want("Hit", on and (c.block or c.cc or alerts), EVENT_COMBAT_EVENT, OnHit,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
    -- your own hits: roll dodge (hiding), break free (crowd control), set procs, catching
    Want("Own", (on and (P.hideDodge ~= false or c.cc or procHit)) or catching, EVENT_COMBAT_EVENT, OnOwn,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
    -- crowd control effects on you
    Want("Self", on and c.cc, EVENT_EFFECT_CHANGED, OnSelfEffect, REGISTER_FILTER_UNIT_TAG, "player")
    Want("Stun", on and c.cc, EVENT_PLAYER_STUNNED_STATE_CHANGED, OnStunned)
    -- manual cooldowns, DoTs on enemies
    Want("Used", on and #c.cooldown > 0, EVENT_ACTION_SLOT_ABILITY_USED, OnSlotUsed)
    Want("Eff", on and #c.dot > 0, EVENT_EFFECT_CHANGED, OnPlayerEffect,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    -- food check: the last food you ate (backpack changes, no durability or charge updates)
    Want("Bag", on and c.food, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, I.OnBagSlot,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    -- block rune: worn gear (Stormweaver's Cavort makes blocking cost magicka)
    Want("Worn", on and c.block, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, I.CheckGear,
        REGISTER_FILTER_BAG_ID, BAG_WORN, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    if on and c.block then I.CheckGear() end
    -- compass: quest positions
    local quest = ((on and P.compass) or next(R.questUsers) ~= nil) and true or false
    Want("QPos", quest, EVENT_QUEST_POSITION_REQUEST_COMPLETE, I.OnQuestPosition)
    for i, ev in ipairs(QUEST_EVENTS) do Want("Q" .. i, quest, ev, AskQuest) end
    if quest ~= questWanted then
        questWanted = quest
        if quest then
            CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", AskQuest)
            CALLBACK_MANAGER:RegisterCallback("QuestTrackerAssistStateChanged", AskQuest)
            AskQuest()
        else
            CALLBACK_MANAGER:UnregisterCallback("OnWorldMapChanged", AskQuest)
            CALLBACK_MANAGER:UnregisterCallback("QuestTrackerAssistStateChanged", AskQuest)
        end
    end
end
I.OnHit, I.OnOwn, I.OnSelfEffect, I.OnStunned, I.OnSlotUsed, I.OnPlayerEffect = OnHit, OnOwn, OnSelfEffect, OnStunned, OnSlotUsed, OnPlayerEffect
