-- Fury's Armory Toolset: loading a variation, the attributes. See Load.lua.

local A = FurysArmory
local I = A.loadInner
local RESPEC_GAP_MS, COOLDOWN_TRIES, Note, Waiting, Later = I.RESPEC_GAP_MS, I.COOLDOWN_TRIES, I.Note, I.Waiting, I.Later
local Unlisten, Listen, SinceLast, RespecFailText = I.Unlisten, I.Listen, I.SinceLast, I.RespecFailText
local CooldownLeft = I.CooldownLeft

-- Step 2: attributes
local function Deltas(target)
    local d, any = {}, false
    for i, attr in ipairs(A.ATTRS) do
        d[i] = ((target.attr or {})[i] or 0) - GetAttributeSpentPoints(attr)
        if d[i] ~= 0 then any = true end
    end
    return d, any
end

-- When an attribute respec doesn't go through, the Character window stayed in respec mode, so closing
-- it asked to discard. It is put back to normal first, the way the game does it after a respec that
-- worked.
local function EndAttributeRespec()
    -- The Character window makes its attribute rows the first time it shows. Never shown this session,
    -- it is still in its normal mode and there is nothing to put back; touching it then threw a Lua
    -- error and left the load stuck.
    if not STATS.initialized then return end
    STATS.resetAddedPoints = true
    STATS:SetAttributePointAllocationMode(ATTRIBUTE_POINT_ALLOCATION_MODE_PURCHASE_ONLY)
    STATS:UpdateSpendablePoints()
    if SCENE_MANAGER:IsShowing("stats") then SCENE_MANAGER:Hide("stats") end
end

local function OnAttributeRespecStart(_, _, paymentType)
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    if not I.job or I.job.wait ~= "attrStart" then return end
    I.job.wait = "attrResult"
    Later(function()
        local d = Deltas(I.job.target)
        local mine = I.job   -- an answer that comes after this load was let go does nothing
        local function Send() if I.job == mine then SendAttributePointAllocationRequest(paymentType, d[1], d[2], d[3]) end end
        local cost = GetAttributeRespecGoldCost()
        if paymentType == RESPEC_PAYMENT_TYPE_GOLD and cost > 0 then
            A.Theme.Confirm(GetString(SI_FURYSARMORY_CHANGE_ATTRIBUTES),
                zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_ASKS_GOLD_TO_MOVE), LibFury.Num(cost)),
                GetString(SI_FURYSARMORY_PAY), Send, function()
                    if I.job ~= mine then return end
                    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
                    I.job.wait = nil
                    Note(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_YOU_KEPT_YOUR))
                    EndAttributeRespec()
                    I.Next()
                end)
        else
            Send()
        end
    end, 300)
end

local function OnAttributeRespecResult(_, result)
    if not I.job or (I.job.wait ~= "attrStart" and I.job.wait ~= "attrResult") then return end
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
    I.job.wait = nil
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        I.job.did[#I.job.did + 1] = "attributes"
    elseif (I.job.attrTries or 0) < (result == RESPEC_RESULT_ON_COOLDOWN_ATTRIBUTES and COOLDOWN_TRIES or 1) then
        -- again after a wait: a cooldown refusal up to three times, anything else once
        I.job.attrTries = (I.job.attrTries or 0) + 1
        EndAttributeRespec()
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT),
            zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_TURNED_DOWN_THE_ATTRIBUTE_CHANGE), tostring(RespecFailText(result))),
            RESPEC_GAP_MS)
        Later(function() if I.job then I.DoAttributes() end end, RESPEC_GAP_MS)
        return
    else
        Note(zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_2), tostring(RespecFailText(result)), tostring(SinceLast())))
    end
    Later(function()
        EndAttributeRespec()
        I.Next()
    end, 300)
end

function I.DoAttributes()
    local target = I.job.target
    local d, any = Deltas(target)
    if not any then I.Next() return end
    if not I.Settled(I.DoAttributes) then return end
    -- When it only adds unspent points, they are simply spent (the game's own PurchaseAttributes, like
    -- the Character window's Confirm): no respec, so no cooldown wait
    if d[1] >= 0 and d[2] >= 0 and d[3] >= 0 and d[1] + d[2] + d[3] <= GetAttributeUnspentPoints() then
        PurchaseAttributes(d[1], d[2], d[3])
        I.job.did[#I.job.did + 1] = "attributes"
        Later(I.Next, 200)
        return
    end
    -- Right after the skill respec the game refuses an attribute respec for a few seconds, so the load
    -- waits out the gap first
    local wait = CooldownLeft()
    if wait > 0 and not I.job.attrWaited then
        I.job.attrWaited = true
        Waiting(GetString(SI_FURYSARMORY_PLEASE_WAIT), GetString(SI_FURYSARMORY_ATTRIBUTES_COME_NEXT_THE_GAME_ALLOWS), wait)
        Later(function() if I.job then I.DoAttributes() end end, wait)
        return
    end
    local want = 0
    for i = 1, 3 do want = want + ((target.attr or {})[i] or 0) end
    local have = GetAttributeUnspentPoints()
    for _, attr in ipairs(A.ATTRS) do have = have + GetAttributeSpentPoints(attr) end
    if want > have then
        Note(zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_THIS_VARIATION_HAS), want, have))
        I.Next()
        return
    end
    I.job.wait = "attrStart"
    Listen(EVENT_START_ATTRIBUTE_RESPEC, OnAttributeRespecStart)
    Listen(EVENT_ATTRIBUTE_RESPEC_RESULT, OnAttributeRespecResult)
    StartAttributeRespecFromUI()
    Later(function()
        if I.job and I.job.wait == "attrStart" then
            Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
            Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
            I.job.wait = nil
            Note(zo_strformat(GetString(SI_FURYSARMORY_ATTRIBUTES_NOT_CHANGED_THE_RESPEC_DID_NOT), tostring(SinceLast())))
            EndAttributeRespec()
            I.Next()
        end
    end, 15000)
end
