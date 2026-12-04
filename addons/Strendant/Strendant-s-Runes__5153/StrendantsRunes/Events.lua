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
    local frag = COMPASS_FRAME_FRAGMENT
    for _, sc in ipairs({ HUD_SCENE, HUD_UI_SCENE }) do
        if frag and sc then
            if want then pcall(sc.RemoveFragment, sc, frag) else pcall(sc.AddFragment, sc, frag) end
        end
    end
    local c = ZO_CompassFrame
    if c and c.SetHidden then
        if want then c:SetHidden(true)
        elseif not frag then c:SetHidden(false) end
    end
end
function R.InvalidateCaches() alertCache = {}; cache = nil; I.SlotsChanged(); R.ApplyGameCompass() end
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

local RESULT_CC = {}
local function MapResult(name, kind) local v = _G[name]; if v ~= nil then RESULT_CC[v] = kind end end
MapResult("ACTION_RESULT_STUNNED", "stun")
MapResult("ACTION_RESULT_FEARED", "fear")
MapResult("ACTION_RESULT_CHARMED", "charm")
MapResult("ACTION_RESULT_LEVITATED", "pull")
MapResult("ACTION_RESULT_KNOCKBACK", "knockback")
MapResult("ACTION_RESULT_ROOTED", "immobilize")
MapResult("ACTION_RESULT_SNARED", "snare")
MapResult("ACTION_RESULT_OFFBALANCE", "offbalance")
MapResult("ACTION_RESULT_DISORIENTED", "disorient")
MapResult("ACTION_RESULT_SILENCED", "silence")
local BREAK_FREE_ID = 16565

-- 3.20: a hit you blocked: the block rune shakes (by the hit's size against your max health)
-- and throws sparks. I.blockHit.seq counts the hits, Update reacts to new ones.
local BLOCKED = {}
if ACTION_RESULT_BLOCKED then BLOCKED[ACTION_RESULT_BLOCKED] = true end
if ACTION_RESULT_BLOCKED_DAMAGE then BLOCKED[ACTION_RESULT_BLOCKED_DAMAGE] = true end
local blockHit = { seq = 0, k = 0 }
I.blockHit = blockHit
local PT_HP = POWERTYPE_HEALTH or COMBAT_MECHANIC_FLAGS_HEALTH

-- combat events that hit the player (filtered by the game: target = player, no errors)
local function OnHit(_, result, _, abilityName, _, _, _, sourceType, _, _, hitValue, _, _, _, _, _, abilityId)
    if BLOCKED[result] and Cache().block then
        local _, max, eff = GetUnitPower("player", PT_HP)
        local m = (eff and eff > 0) and eff or max or 0
        local v = type(hitValue) == "number" and hitValue or 0
        blockHit.k = m > 0 and Clamp(v / (m * 0.05), 0.3, 1) or 0.6
        blockHit.seq = blockHit.seq + 1
    end
    local kind = RESULT_CC[result]
    if kind then
        local ms = (type(hitValue) == "number" and hitValue >= 300 and hitValue <= 30000) and hitValue or 3000
        CcStart(kind, GetGameTimeMilliseconds() + ms)
    end
    if not abilityId or sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then return end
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
local function OnOwn(_, _, _, abilityName, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
    if abilityId == ROLL_DODGE_ID or abilityName == "Roll Dodge" then
        st.dodgeUntil = GetGameTimeMilliseconds() + DODGE_MS
        return
    elseif abilityId == BREAK_FREE_ID or abilityName == "Break Free" then
        for _, k in ipairs(HARD_CC) do CcEnd(k) end
        return
    end
    if not abilityId then return end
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
    if catch.untilT > 0 and abilityId > 0 and not catch.seen["hit:" .. abilityId] then
        local lname = Lower(abilityName)
        if not lname:find("attack", 1, true) and not I.FindSlot(abilityId) then I.Caught("hit", abilityId, abilityName) end
    end
end

local STATUS_CC = {}
local function MapStatus(name, kind) local v = _G[name]; if v ~= nil then STATUS_CC[v] = kind end end
MapStatus("STATUS_EFFECT_TYPE_STUN", "stun")
MapStatus("STATUS_EFFECT_TYPE_FEAR", "fear")
MapStatus("STATUS_EFFECT_TYPE_CHARM", "charm")
MapStatus("STATUS_EFFECT_TYPE_LEVITATE", "pull")
MapStatus("STATUS_EFFECT_TYPE_KNOCKBACK", "knockback")
MapStatus("STATUS_EFFECT_TYPE_ROOT", "immobilize")
MapStatus("STATUS_EFFECT_TYPE_SNARE", "snare")
MapStatus("STATUS_EFFECT_TYPE_DISORIENT", "disorient")
MapStatus("STATUS_EFFECT_TYPE_SILENCE", "silence")

-- effects on the player (filtered to unit tag = player): crowd control and off balance
local function OnSelfEffect(_, changeType, _, effectName, _, _, endTime, _, _, _, _, _, statusType)
    if not Cache().cc then return end
    local kind = STATUS_CC[statusType]
    if not kind then
        local lname = Lower(effectName)
        if lname:find("off balance", 1, true) and not lname:find("immun", 1, true) then kind = "offbalance" end
    end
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
    if #runes == 0 then return end
    local okC, cat = pcall(GetActiveHotbarCategory)
    local ok, id = pcall(GetSlotBoundId, slot, okC and cat or HOTBAR_CATEGORY_PRIMARY)
    if not ok or not id then return end
    local now = GetGameTimeMilliseconds()
    for _, rune in ipairs(runes) do
        if rune.abilityId == id then RT(rune).castAt = now end
    end
end

-- effects the player applied (filtered to source = player): tracks DoTs on enemies
local function OnPlayerEffect(_, changeType, _, effectName, unitTag, beginTime, endTime, _, _, _, _, _, _, _, unitId, abilityId)
    if unitTag == "player" then return end
    local runes = Cache().dot
    if #runes == 0 then return end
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
I.OnHit, I.OnOwn, I.OnSelfEffect, I.OnStunned, I.OnSlotUsed, I.OnPlayerEffect = OnHit, OnOwn, OnSelfEffect, OnStunned, OnSlotUsed, OnPlayerEffect
