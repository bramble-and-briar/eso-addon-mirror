-- Fury's Armory Toolset: Set up my bases: loading and saving armory slots, and clearing points. See Setup.lua.

local A = FurysArmory
local I = A.setupInner
local T, Clean, EVENTS, autoFailed, S, CooldownLeft = I.T, I.Clean, I.EVENTS, I.autoFailed, I.S, I.CooldownLeft
local ArmoryOpen, SlotName, SpentAttributes, SpentSkills = I.ArmoryOpen, I.SlotName, I.SpentAttributes, I.SpentSkills
local SpentChampion, SlotSpent = I.SpentChampion, I.SlotSpent

-- 7 s after the skill respec the game still answers "Attribute respec is currently on cooldown"; the
-- retry 7 s later worked, so the attributes wait 15 s.
local ATTR_GAP_MS = 15000
local PASSIVE_WAIT_MS = 4000   -- A.KeepArmoryFull copies the passives 3 s after a load
local restoreSlot, saveSlot, restoreTries = nil, nil, 0
local checkSlot   -- slot just saved as a base, read back for points

-- What the addon does by itself
local function ResultText(prefix, result)
    local text = GetString(prefix, result)
    if text == nil or text == "" then text = tostring(result) end
    return Clean(text)
end

local function Restore(b)
    if I.busy or not ArmoryOpen() or IsUnitInCombat("player") then return end
    if ZO_ARMORY_MANAGER:IsBuildOperationInProgress() or CooldownLeft() > 0 then return end
    I.busy, restoreSlot = "restore", b
    RestoreArmoryBuild(b)
    -- no answer at all: let go, so the next try can start
    zo_callLater(function()
        if I.busy == "restore" and restoreSlot == b then
            I.busy = nil
            local s = S()
            if s then s.passWait = nil end
            I.Refresh()
        end
    end, 15000)
end

local function OnRestored(_, result, b)
    if I.busy ~= "restore" or b ~= restoreSlot then return end
    I.busy = nil
    local s = S()
    if result == ARMORY_BUILD_RESTORE_RESULT_SUCCESS then
        restoreTries = 0
        s.cleared = nil   -- a load brings that build's points back
        -- the game's "Build Equipped" pop-up opens right after this event: close it
        local tries = 0
        local function Close()
            tries = tries + 1
            if not ZO_Dialogs_ReleaseDialog("ARMORY_BUILD_RESTORE_SUCCESS_DIALOG") and tries < 10 then
                zo_callLater(Close, 300)
            end
        end
        zo_callLater(Close, 300)
        if s.passWait == b then
            -- A.KeepArmoryFull copies the passives 3 s after the load
            zo_callLater(function()
                local now = S()
                if now then now.passDone[b], now.passWait = true, nil end
                I.Refresh()
            end, PASSIVE_WAIT_MS)
        end
    elseif (result == ARMORY_BUILD_RESTORE_RESULT_BUSY or result == ARMORY_BUILD_RESTORE_RESULT_COOLDOWN) and restoreTries < 4 then
        restoreTries = restoreTries + 1
        s.passWait = nil   -- tried again by itself once the gap is over
        -- the game's "Equip failed" pop-up opens right after this event: close it
        local tries = 0
        local function CloseFailed()
            tries = tries + 1
            if not ZO_Dialogs_ReleaseDialog("ARMORY_BUILD_RESTORE_FAILED_DIALOG") and tries < 10 then
                zo_callLater(CloseFailed, 300)
            end
        end
        CloseFailed()
        A.SV().lastRespecMs = GetGameTimeMilliseconds()   -- wait a full gap before trying again
    else
        restoreTries = 0
        s.passWait = nil
        autoFailed[b] = true
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_LOAD_FAIL), b, ResultText("SI_ARMORYBUILDRESTORERESULT", result)))
    end
    I.Refresh()
end

local function OnSaved(_, result, b)
    if I.busy ~= "save" or b ~= saveSlot then return end
    I.busy = nil
    local s = S()
    if result == ARMORY_BUILD_SAVE_RESULT_SUCCESS then
        for _, base in ipairs(s.plan or {}) do
            if base.slot == b and base.saving then base.made, base.saving = true, nil end
        end
        if s.early and s.early.slot == b and s.early.saving then s.early.made, s.early.saving = true, nil end
        -- Read the saved slot back; a base with points in it is not made
        if checkSlot == b then
            checkSlot = nil
            zo_callLater(function()
                local sk, at, cp = SlotSpent(b)
                if sk + at + cp > 0 then
                    for _, base in ipairs(s.plan or {}) do if base.slot == b then base.made = nil end end
                    if s.early and s.early.slot == b then s.early.made = nil end
                    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVED_NOT_CLEAR), b, sk, at, cp))
                    I.Refresh()
                end
            end, 1000)
        end
        local name = A.SuggestBuildName(b)
        -- The rename looks like the cause when the slot already had that name, so a slot keeps a name
        -- that is already right
        if Clean(GetArmoryBuildName(b)) ~= name and #{ IsValidArmoryBuildName(name) } == 0 then   -- no naming errors
            SetArmoryBuildName(b, name)
            -- The game's open list is not told about a new name (its own rename window redraws the
            -- list itself), so it is redrawn a moment later
            zo_callLater(function()
                if ARMORY_KEYBOARD_FRAGMENT:IsShowing() then ARMORY_KEYBOARD:RefreshBuilds() end
            end, 500)
        end
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVED_BASE), name, b))
    else
        for _, base in ipairs(s.plan or {}) do base.saving = nil end
        if s.early then s.early.saving = nil end
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_FAIL), ResultText("SI_ARMORYBUILDSAVERESULT", result)))
    end
    I.Refresh()
end

local function SaveBase(base)
    if I.busy then return end
    local s = S()
    local clear = not s.keep or (s.early == base)
    if not ArmoryOpen() then
        PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(GetString(SI_FURYSARMORY_SETUP_SAVE_NEED_ARMORY), "bad")
        return
    end
    T().Confirm(GetString(SI_FURYSARMORY_SETUP_TITLE),
        zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_ASK), base.slot, SlotName(base.slot)),
        zo_strformat(GetString(SI_FURYSARMORY_SETUP_SAVE_BTN), base.slot), function()
            if I.busy or not ArmoryOpen() then return end
            -- A base holds no gear, so every worn piece goes into the bag first
            local worn = {}
            for _, slot in ipairs(A.GEAR) do
                if GetItemLink(BAG_WORN, slot) ~= "" then worn[#worn + 1] = slot end
            end
            if #worn > GetNumBagFreeSlots(BAG_BACKPACK) then
                PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(zo_strformat(GetString(SI_FURYSARMORY_SETUP_GEAR_NO_ROOM), #worn), "bad")
                return
            end
            I.busy, saveSlot, base.saving = "save", base.slot, true
            local function Save()
                if not ArmoryOpen() then
                    I.busy, base.saving = nil, nil
                    PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(GetString(SI_FURYSARMORY_SETUP_SAVE_NEED_ARMORY), "bad")
                    I.Refresh()
                    return
                end
                -- Wait out the game's armory cooldown (a load just before starts it)
                local wait = GetArmoryOperationsCooldownRemaining()
                if wait > 0 then zo_callLater(Save, wait + 200) return end
                -- A base holds no points; nothing is saved while any are spent (unless you chose to
                -- keep them)
                if clear then
                    local sk, at, cp = SpentSkills(), SpentAttributes(), SpentChampion()
                    if sk + at + cp > 0 then
                        I.busy, base.saving = nil, nil
                        PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(zo_strformat(GetString(SI_FURYSARMORY_SETUP_NOT_CLEAR), sk, at, cp),
                            "bad")
                        I.Refresh()
                        return
                    end
                end
                checkSlot = clear and base.slot or nil
                SaveArmoryBuild(base.slot)
            end
            if #worn == 0 then
                Save()
            else
                T().Paced(worn, function(slot) RequestUnequipItem(BAG_WORN, slot) end, 250, function() zo_callLater(Save, 800) end)
            end
            zo_callLater(function()
                if I.busy == "save" and saveSlot == base.slot then
                    I.busy, base.saving = nil, nil
                    I.Refresh()
                end
            end, 15000 + #worn * 250 + GetArmoryOperationsCooldownRemaining())
        end)
end

-- Clearing points: skills (class lines back to your own), then attributes, then champion points.
local function Unlisten(event) EVENT_MANAGER:UnregisterForEvent(EVENTS .. "Clear", event) end
local function Listen(event, fn) EVENT_MANAGER:RegisterForEvent(EVENTS .. "Clear", event, fn) end

local function ClearFail(id, result)
    A.Msg(zo_strformat(GetString(id), result))
    I.job = nil
    I.busy = nil
    I.Refresh()
end

local function OwnClassLines()
    local typeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if not typeData then return end
    -- out first, so there is room for your own lines
    for _, line in typeData:SkillLineIterator() do
        if line.IsPlayerClassSkillLine and line:IsActive() and not line:IsPlayerClassSkillLine()
           and line.CanDeactivateForRespec and line:CanDeactivateForRespec() then
            line:DeactivateForRespec(true)
        end
    end
    for _, line in typeData:SkillLineIterator() do
        if line.IsPlayerClassSkillLine and line:IsPlayerClassSkillLine() and not line:IsActive()
           and line.CanActivateForRespec and line:CanActivateForRespec() then
            line:ActivateForRespec(true)
        end
    end
end

local function OnSkillStart()
    Unlisten(EVENT_START_SKILL_RESPEC)
    if not I.job or I.job.wait ~= "skillStart" then return end
    I.job.wait = "skillResult"
    zo_callLater(function()
        if not I.job or I.job.wait ~= "skillResult" then return end
        SKILL_POINT_ALLOCATION_MANAGER:ClearPointsOnAllSkillLines()
        OwnClassLines()
        local function Apply() SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges() end
        local cost = 0
        if SKILLS_AND_ACTION_BAR_MANAGER:DoPendingChangesIncurCost() then
            cost = GetSkillRespecCost(SKILLS_AND_ACTION_BAR_MANAGER:GetSkillPointAllocationMode())
        end
        if cost > 0 then
            T().Confirm(GetString(SI_FURYSARMORY_SKILL_RESPEC),
                zo_strformat(GetString(SI_FURYSARMORY_THIS_RESPEC_COSTS_GOLD_PAY_IT), LibFury.Num(cost)),
                GetString(SI_FURYSARMORY_PAY), Apply, function()
                    Unlisten(EVENT_SKILL_RESPEC_RESULT)
                    if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end
                    ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, GetString(SI_FURYSARMORY_SETUP_CANCELED))
                end)
        else
            Apply()
        end
    end, 300)
end

local function OnSkillResult(_, result)
    if not I.job or (I.job.wait ~= "skillStart" and I.job.wait ~= "skillResult") then return end
    Unlisten(EVENT_START_SKILL_RESPEC)
    Unlisten(EVENT_SKILL_RESPEC_RESULT)
    zo_callLater(function() if SCENE_MANAGER:IsShowing("skills") then SCENE_MANAGER:Hide("skills") end end, 300)
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        I.job.wait = nil
        I.job.skills = true
        I.ClearNext()
    elseif result == RESPEC_RESULT_ON_COOLDOWN_SKILLS and (I.job.tries or 0) < 3 then
        I.job.tries = (I.job.tries or 0) + 1
        I.job.wait = nil
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        I.ClearNext()
    else
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, ResultText("SI_RESPECRESULT", result))
    end
end

local function EndAttributeRespec()
    STATS.resetAddedPoints = true
    STATS:SetAttributePointAllocationMode(ATTRIBUTE_POINT_ALLOCATION_MODE_PURCHASE_ONLY)
    STATS:UpdateSpendablePoints()
    if SCENE_MANAGER:IsShowing("stats") then SCENE_MANAGER:Hide("stats") end
end

local function OnAttrStart(_, _, paymentType)
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    if not I.job or I.job.wait ~= "attrStart" then return end
    I.job.wait = "attrResult"
    zo_callLater(function()
        if not I.job or I.job.wait ~= "attrResult" then return end
        local d = {}
        for i, attr in ipairs(A.ATTRS) do d[i] = -GetAttributeSpentPoints(attr) end
        local function Send() SendAttributePointAllocationRequest(paymentType, d[1], d[2], d[3]) end
        local cost = GetAttributeRespecGoldCost()
        if paymentType == RESPEC_PAYMENT_TYPE_GOLD and cost > 0 then
            T().Confirm(GetString(SI_FURYSARMORY_CHANGE_ATTRIBUTES),
                zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_ASKS_GOLD_TO_MOVE), LibFury.Num(cost)),
                GetString(SI_FURYSARMORY_PAY), Send, function()
                    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
                    EndAttributeRespec()
                    ClearFail(SI_FURYSARMORY_SETUP_CLEAR_ATTR_FAIL, GetString(SI_FURYSARMORY_SETUP_CANCELED))
                end)
        else
            Send()
        end
    end, 300)
end

local function OnAttrResult(_, result)
    if not I.job or (I.job.wait ~= "attrStart" and I.job.wait ~= "attrResult") then return end
    Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
    Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
    zo_callLater(EndAttributeRespec, 300)
    if result == RESPEC_RESULT_SUCCESS then
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        I.job.wait = nil
        I.job.attr = true
        I.ClearNext()
    elseif result == RESPEC_RESULT_ON_COOLDOWN_ATTRIBUTES and (I.job.tries or 0) < 3 then
        I.job.tries = (I.job.tries or 0) + 1
        I.job.wait = nil
        A.SV().lastRespecMs = GetGameTimeMilliseconds()
        I.ClearNext()
    else
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_ATTR_FAIL, ResultText("SI_RESPECRESULT", result))
    end
end

local function OnChampionResult(_, result)
    if not I.job or I.job.wait ~= "cp" then return end
    Unlisten(EVENT_CHAMPION_PURCHASE_RESULT)
    if result == CHAMPION_PURCHASE_SUCCESS then
        I.job.wait = nil
        I.job.cp = true
        I.ClearNext()
    else
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_CP_FAIL, ResultText("SI_CHAMPIONPURCHASERESULT", result))
    end
end

local function SendChampionClear()
    PrepareChampionPurchaseRequest(true)
    for d = 1, GetNumChampionDisciplines() do
        for k = 1, GetNumChampionDisciplineSkills(d) do
            local id = GetChampionSkillId(d, k)
            if GetNumPointsSpentOnChampionSkill(id) > 0 then AddSkillToChampionPurchaseRequest(id, 0) end
        end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        if GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) ~= 0 then
            AddHotbarSlotToChampionPurchaseRequest(slot, 0)
        end
    end
    local expected = GetExpectedResultForChampionPurchaseRequest()
    if expected ~= CHAMPION_PURCHASE_SUCCESS then
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_CP_FAIL, ResultText("SI_CHAMPIONPURCHASERESULT", expected))
        return
    end
    I.job.wait = "cp"
    Listen(EVENT_CHAMPION_PURCHASE_RESULT, OnChampionResult)
    SendChampionPurchaseRequest()
end

function I.ClearNext()
    if not I.job then return end
    if IsUnitInCombat("player") then
        ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, GetString(SI_FURYSARMORY_LOAD_AFTER_THE_FIGHT))
        return
    end
    local wait = CooldownLeft()
    if not I.job.skills and SpentSkills() == 0 then I.job.skills = true end   -- already clear
    if not I.job.skills then
        if wait > 0 then
            I.job.waitUntil = GetGameTimeMilliseconds() + wait
            zo_callLater(function() I.ClearNext() end, wait + 100)
            I.Refresh()
            return
        end
        I.job.waitUntil = nil
        I.job.wait = "skillStart"
        Listen(EVENT_START_SKILL_RESPEC, OnSkillStart)
        Listen(EVENT_SKILL_RESPEC_RESULT, OnSkillResult)
        StartSkillRespecFromUI()
        local mine = I.job
        zo_callLater(function()
            if I.job == mine and I.job.wait == "skillStart" then
                Unlisten(EVENT_START_SKILL_RESPEC)
                Unlisten(EVENT_SKILL_RESPEC_RESULT)
                ClearFail(SI_FURYSARMORY_SETUP_CLEAR_SKILLS_FAIL, GetString(SI_FURYSARMORY_SETUP_NO_ANSWER))
            end
        end, 15000)
        I.Refresh()
    elseif not I.job.attr and SpentAttributes() > 0 then
        wait = CooldownLeft(ATTR_GAP_MS)
        if wait > 0 then
            I.job.waitUntil = GetGameTimeMilliseconds() + wait
            zo_callLater(function() I.ClearNext() end, wait + 100)
            I.Refresh()
            return
        end
        I.job.waitUntil = nil
        I.job.wait = "attrStart"
        Listen(EVENT_START_ATTRIBUTE_RESPEC, OnAttrStart)
        Listen(EVENT_ATTRIBUTE_RESPEC_RESULT, OnAttrResult)
        StartAttributeRespecFromUI()
        local mine = I.job
        zo_callLater(function()
            if I.job == mine and I.job.wait == "attrStart" then
                Unlisten(EVENT_START_ATTRIBUTE_RESPEC)
                Unlisten(EVENT_ATTRIBUTE_RESPEC_RESULT)
                EndAttributeRespec()
                ClearFail(SI_FURYSARMORY_SETUP_CLEAR_ATTR_FAIL, GetString(SI_FURYSARMORY_SETUP_NO_ANSWER))
            end
        end, 15000)
        I.Refresh()
    elseif not I.job.cp and SpentChampion() > 0 then
        SendChampionClear()
        I.Refresh()
    else
        I.job = nil
        I.busy = nil
        S().cleared = true
        S().freeSkill = GetAvailableSkillPoints()   -- fewer later = skill points spent again
        A.Msg(GetString(SI_FURYSARMORY_SETUP_CLEAR_DONE))
        I.Refresh()
    end
end

I.Restore, I.OnRestored, I.OnSaved, I.SaveBase = Restore, OnRestored, OnSaved, SaveBase
