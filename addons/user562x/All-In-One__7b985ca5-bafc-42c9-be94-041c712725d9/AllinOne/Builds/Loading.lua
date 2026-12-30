local ME = AllinOne
local Builds = ME.Builds
local Shared = Builds.share

--------------------------------------------------
-- Planning
--------------------------------------------------
local function TargetMap(build)
    local targets = {}
    local missing = 0
    for _, entry in ipairs(Shared.Skills(build)) do
        local skillData = Shared.FindSkill(entry)
        if skillData and not Shared.IsCrafted(skillData) then
            targets[skillData] = entry
        else
            missing = missing + 1
        end
    end
    return targets, missing
end

local function LinesDiffer(build)
    if build.clean or type(build.lines) ~= "table" or #build.lines == 0 then return false end
    local current = {}
    for _, id in ipairs(Shared.ClassLines()) do current[id] = true end
    for _, id in ipairs(build.lines) do
        if not current[id] then return true end
    end
    return false
end

local function NeedsSkillRespec(build, targets)
    if LinesDiffer(build) then return true end
    local needed = false
    Shared.EachSkill(function(skillData)
        if needed or Shared.IsCrafted(skillData) or not skillData:IsPurchased() then return end
        local entry = targets[skillData]
        if skillData:IsPassive() then
            local rank = skillData:GetCurrentRank() or 1
            local floor = skillData:IsAutoGrant() and 1 or 0
            local want = entry and (entry.r or 1) or floor
            if rank > want then needed = true end
        else
            local morph = skillData:GetCurrentMorphSlot()
            if not entry then
                if not skillData:IsAutoGrant() or morph ~= MORPH_SLOT_BASE then needed = true end
            elseif morph ~= MORPH_SLOT_BASE and entry.m ~= morph then
                needed = true
            end
        end
    end)
    return needed
end

local function SkillsMatch(targets)
    local match = true
    for skillData, entry in pairs(targets) do
        if not skillData:IsPurchased() then
            match = false
        elseif skillData:IsPassive() then
            if (skillData:GetCurrentRank() or 1) < (entry.r or 1) then match = false end
        elseif (entry.m or MORPH_SLOT_BASE) ~= skillData:GetCurrentMorphSlot() then
            match = false
        end
    end
    return match
end

local function NeedsAttributeRespec(build)
    local total, lower = 0, false
    for _, attribute in ipairs(Shared.ATTRIBUTES) do
        local want = build.attributes and build.attributes[attribute] or 0
        local have = GetAttributeSpentPoints(attribute) or 0
        if want < have then lower = true end
        total = total + want - have
    end
    return lower, total
end

local function AttributesMatch(build)
    for _, attribute in ipairs(Shared.ATTRIBUTES) do
        local want = build.attributes and build.attributes[attribute] or 0
        if (GetAttributeSpentPoints(attribute) or 0) ~= want then return false end
    end
    return true
end

--------------------------------------------------
-- Applying
--------------------------------------------------
local function BuySkills(targets, report)
    local batch = SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeBatchSave()
    local failed = 0
    for skillData, entry in pairs(targets) do
        local allocator = skillData:GetPointAllocator()
        local ok = true
        if allocator then
            if not allocator:IsPurchased() then
                ok = allocator:Purchase() == true
            end
            if ok and skillData:IsPassive() then
                local want = entry.r or 1
                local guard = 0
                while allocator:GetSkillProgressionKey() < want and guard < 10 do
                    guard = guard + 1
                    if not allocator:IncreaseRank() then ok = false break end
                end
            elseif ok and entry.m and entry.m ~= MORPH_SLOT_BASE and allocator:GetSkillProgressionKey() ~= entry.m then
                if batch or allocator:GetSkillProgressionKey() == MORPH_SLOT_BASE then
                    ok = allocator:Morph(entry.m) == true
                else
                    ok = false
                end
            end
        else
            ok = false
        end
        if not ok then failed = failed + 1 end
    end
    if report then report.skillsFailed = failed end
    return failed
end

local function SetBars(build, report)
    local first, last = Shared.SlotRange()
    local failed = 0
    for _, category in ipairs(Shared.BAR_CATEGORIES) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(category)
        local bar = build.bars and build.bars[category] or {}
        if hotbar then
            for slot = first, last do
                local entry = bar[slot]
                local skillData = entry and Shared.FindSkill(entry)
                if skillData then
                    local current = hotbar:GetSlotData(slot)
                    local same = current and current.EqualsSkillData and current:EqualsSkillData(skillData)
                    if not same then
                        if hotbar:GetExpectedSkillSlotResult(slot, skillData) == HOT_BAR_RESULT_SUCCESS then
                            hotbar:AssignSkillToSlot(slot, skillData)
                        else
                            failed = failed + 1
                        end
                    end
                elseif entry then
                    failed = failed + 1
                else
                    local current = hotbar:GetSlotData(slot)
                    local empty = not (current and current.GetPlayerSkillData and current:GetPlayerSkillData())
                    if not empty and hotbar:GetExpectedSlotEditResult(slot) == HOT_BAR_RESULT_SUCCESS then
                        hotbar:ClearSlot(slot)
                    end
                end
            end
        end
    end
    if report then report.barsFailed = failed end
    return failed
end

local function SwapLines(build, report)
    if build.clean or type(build.lines) ~= "table" or #build.lines == 0 then return end
    if not SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeAllowSkillLineRespec() then return end
    local manager = SKILL_LINE_ASSIGNMENT_MANAGER
    if not manager then return end
    manager:Reset()

    local wanted = {}
    for _, id in ipairs(build.lines) do wanted[id] = true end
    local current = {}
    for _, id in ipairs(Shared.ClassLines()) do current[id] = true end

    local toAdd, toRemove = {}, {}
    for id in pairs(wanted) do
        if not current[id] then
            local lineData = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
            if lineData and lineData.CanActivateForRespec and lineData:CanActivateForRespec() then
                toAdd[#toAdd + 1] = lineData
            elseif lineData then
                report.linesFailed[#report.linesFailed + 1] = Shared.LineName(lineData)
            end
        end
    end
    for id in pairs(current) do
        if not wanted[id] then
            local lineData = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
            if lineData then toRemove[#toRemove + 1] = lineData end
        end
    end

    local swaps = zo_min(#toAdd, #toRemove)
    for i = 1, swaps do
        manager:DeactivateSkillLine(toRemove[i])
        manager:ActivateSkillLine(toAdd[i])
    end
    for i = swaps + 1, #toAdd do
        report.linesFailed[#report.linesFailed + 1] = Shared.LineName(toAdd[i])
    end
end

--------------------------------------------------
-- Steps
--------------------------------------------------
local function ClearWaits()
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT)
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC)
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "AttrResult", EVENT_ATTRIBUTE_RESPEC_RESULT)
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "ChampionResult", EVENT_CHAMPION_PURCHASE_RESULT)
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Later")
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Pause")
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "WaitFor")
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "WaitFor", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
end

local function Later(ms, callback)
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Later")
    EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Later", ms, function()
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Later")
        callback()
    end)
end

local function Timeout(ms, callback)
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
    EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Timeout", ms, function()
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
        callback()
    end)
end

local function CloseMenus()
    if SCENE_MANAGER and SCENE_MANAGER.ShowBaseScene then SCENE_MANAGER:ShowBaseScene() end
end

local function EndRespec(interaction)
    if GetInteractionType and GetInteractionType() == interaction and EndInteraction then
        EndInteraction(interaction)
    end
end

local function ShowScreen(gamepadScene, keyboardScene)
    local name = IsInGamepadPreferredMode() and gamepadScene or keyboardScene
    if SCENE_MANAGER:IsShowing(name) then return end
    SCENE_MANAGER:Show(name)
end

local function CloseSessions()
    EndRespec(INTERACTION_SKILL_RESPEC)
    EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
    CloseMenus()
end

local RunAttributes
local RunChampion

local function Finish()
    ClearWaits()
    local state = Shared.loading
    Shared.loading = nil
    if not state then return end
    local build, report = state.build, state.report
    CloseSessions()

    local spent = (state.goldBefore or 0) - (GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0)
    local loaded = "Loaded |c" .. Shared.NAME_COLOR .. build.name .. "|r."
    if report.stopped then
        loaded = "Couldn't finish loading |c" .. Shared.NAME_COLOR .. build.name
            .. "|r because it was paused for too long. Load the build again to finish it."
    end
    if spent > 0 then loaded = loaded .. " Spent " .. ZO_CommaDelimitNumber(spent) .. " gold." end
    Shared.Say(loaded)
    if report.skillError then Shared.Say(report.skillError) end
    local skillsLost = (report.skillsFailed or 0) + (report.skillsMissing or 0) + (report.barsFailed or 0)
    if skillsLost > 0 then
        Shared.Say(Shared.Plural(skillsLost, "skill") .. " didn't load. Load the build again.")
    end
    if report.attributeError then Shared.Say(report.attributeError) end
    if report.championNoGold then
        Shared.Say("You need " .. ZO_CommaDelimitNumber(report.championNoGold)
            .. " gold for a champion point respec, so your champion points weren't changed.")
    elseif report.championError then
        Shared.Say("CP didn't load: " .. report.championError)
    end
    for _, link in ipairs(report.gearMissing or {}) do
        Shared.Say("Can't find " .. Shared.BracketLink(link) .. " in your bag.")
    end
    if report.bagFull then
        Shared.Say("Your bag is full, so some gear couldn't come off.")
    end
    if report.gearFailed and report.gearFailed > 0 then
        Shared.Say(Shared.Plural(report.gearFailed, "item") .. " didn't equip. Load the build again.")
    end
    for _, item in ipairs(report.quickMissing or {}) do
        Shared.Say("Can't find " .. Shared.BracketLink(item) .. " for your quickslot wheel.")
    end
    if report.quickFailed and report.quickFailed > 0 then
        Shared.Say(Shared.Plural(report.quickFailed, "quickslot") .. " didn't set.")
    end
    if build.clean then
        if #Shared.ReadMundus() > 0 then
            Shared.Say(ME:GameIcon("mundus") .. "Add-ons can't remove your mundus.")
        end
    else
        local stones = build.mundus or {}
        local have = {}
        for _, stone in ipairs(Shared.ReadMundus()) do have[stone] = true end
        local needed = {}
        for _, stone in ipairs(stones) do
            if not have[stone] then
                needed[#needed + 1] = ME:TipWarn(Shared.MundusName(stone))
            end
        end
        if #needed > 0 then
            Shared.Say(ME:GameIcon("mundus") .. "Mundus needed: " .. table.concat(needed, ", "))
        end
        local warned = {}
        for _, category in ipairs(Shared.BAR_CATEGORIES) do
            for _, entry in pairs(build.bars and build.bars[category] or {}) do
                local skillData = type(entry.sc) == "table" and Shared.FindSkill(entry)
                if skillData and Shared.IsCrafted(skillData) then
                    local craftedId = skillData:GetCraftedAbilityId()
                    local a, b, c = GetCraftedAbilityActiveScriptIds(craftedId)
                    local saved = entry.sc
                    if not warned[craftedId] and ((saved[1] or 0) ~= a or (saved[2] or 0) ~= b or (saved[3] or 0) ~= c) then
                        warned[craftedId] = true
                        local name = ZO_CachedStrFormat("<<C:1>>", GetCraftedAbilityDisplayName(craftedId))
                        Shared.Say(name .. " has different scripts than this build. Change them at a scribing altar.")
                    end
                end
            end
        end
    end
end

local PLACE_NAMES = {}
for key, text in pairs({
    INTERACTION_BANK         = "at the bank",
    INTERACTION_GUILDBANK    = "at the guild bank",
    INTERACTION_CRAFT        = "at a crafting station",
    INTERACTION_STORE        = "at a merchant",
    INTERACTION_VENDOR       = "at a merchant",
    INTERACTION_TRADINGHOUSE = "at a guild trader",
    INTERACTION_STABLE       = "at the stables",
    INTERACTION_DYE_STATION  = "at a dye station",
    INTERACTION_RETRAIT      = "at a transmute station",
    INTERACTION_ARMORY       = "at the armory",
    INTERACTION_MAIL         = "in your mail",
    INTERACTION_CONVERSATION = "talking to someone",
    INTERACTION_QUEST        = "talking to someone",
}) do
    local value = rawget(_G, key)
    if value then PLACE_NAMES[value] = text end
end

local function BusyReason()
    if IsUnitInCombat("player") then return "combat" end
    if IsUnitDead("player") or (IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating("player")) then
        return "dead"
    end
    local interaction = GetInteractionType and GetInteractionType() or INTERACTION_NONE
    if interaction ~= INTERACTION_NONE and interaction ~= INTERACTION_SKILL_RESPEC
        and interaction ~= INTERACTION_ATTRIBUTE_RESPEC then
        return "interact", interaction
    end
    return nil
end

local function PauseText(reason, interaction)
    if reason == "combat" then
        return "Loading paused while you're in combat. It will continue once combat ends."
    elseif reason == "dead" then
        return "Loading paused while you're dead. It will continue once you revive."
    end
    local place = PLACE_NAMES[interaction] or "interacting with something"
    return "Loading paused while you're " .. place .. ". It will continue once you close it."
end

local function WhenFree(step)
    local state = Shared.loading
    if not state then return end
    local reason, interaction = BusyReason()
    if not reason then
        state.pausedAt, state.pauseKey = nil, nil
        step()
        return
    end
    local now = GetFrameTimeMilliseconds()
    state.pausedAt = state.pausedAt or now
    local key = reason .. tostring(interaction or "")
    if state.pauseKey ~= key then
        state.pauseKey = key
        Shared.Say(PauseText(reason, interaction))
    end
    if now - state.pausedAt >= Shared.PAUSE_LIMIT_MS then
        state.report.stopped = true
        Finish()
        return
    end
    EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Pause", Shared.PAUSE_POLL_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Pause")
        WhenFree(step)
    end)
end

local function SkillFail(text)
    local state = Shared.loading
    if not state then return end
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT)
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
    state.report.skillError = text
    EndRespec(INTERACTION_SKILL_RESPEC)
    CloseMenus()
    Later(Shared.SESSION_MS, function() if Shared.loading then RunAttributes() end end)
end

local function AfterSkills()
    local state = Shared.loading
    if not state then return end
    BuySkills(state.targets, state.report)
    SetBars(state.build, state.report)
    if not state.skillRespecDone then
        Later(Shared.QUICK_MS, function() if Shared.loading then RunAttributes() end end)
        return
    end
    Later(Shared.STEP_MS, function()
        if not Shared.loading then return end
        EndRespec(INTERACTION_SKILL_RESPEC)
        CloseMenus()
        local wait = Shared.SESSION_MS
        if Shared.loading.skillRespecDone and NeedsAttributeRespec(Shared.loading.build) then
            Shared.Say("Respeccing your attributes in " .. Shared.ATTR_WAIT_S .. " seconds.")
            wait = Shared.ATTR_WAIT_S * 1000 - Shared.STEP_MS
        end
        Later(wait, function() if Shared.loading then RunAttributes() end end)
    end)
end

local function SendSkillRespec()
    local state = Shared.loading
    if not state then return end
    if SKILLS_AND_ACTION_BAR_MANAGER:GetSkillPointAllocationMode() ~= SKILL_POINT_ALLOCATION_MODE_FULL then
        SkillFail("Couldn't respec your skills. Load the build again to finish them.")
        return
    end

    SKILL_POINT_ALLOCATION_MANAGER:ClearPointsOnAllSkillLines()
    SwapLines(state.build, state.report)
    BuySkills(state.targets)
    SetBars(state.build)

    EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT, function(_, result)
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT)
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
        if not Shared.loading then return end
        if result == RESPEC_RESULT_SUCCESS then
            Shared.loading.skillRespecDone = true
            Later(Shared.STEP_MS, AfterSkills)
        elseif result == RESPEC_RESULT_IS_IN_COMBAT
            or (result == RESPEC_RESULT_CAST_CANCELED and (Shared.loading.skillCasts or 0) < Shared.MAX_CAST_RETRIES) then
            if result == RESPEC_RESULT_CAST_CANCELED then Shared.loading.skillCasts = (Shared.loading.skillCasts or 0) + 1 end
            EndRespec(INTERACTION_SKILL_RESPEC)
            Later(Shared.RETRY_MS, function() if Shared.loading then Builds:RunSkills() end end)
        elseif result == RESPEC_RESULT_ON_COOLDOWN_SKILLS then
            local now = GetFrameTimeMilliseconds()
            Shared.loading.skillFirstTry = Shared.loading.skillFirstTry or now
            if now - Shared.loading.skillFirstTry < Shared.GIVE_UP_MS then
                EndRespec(INTERACTION_SKILL_RESPEC)
                Later(Shared.RETRY_MS, function() if Shared.loading then Builds:RunSkills() end end)
            else
                SkillFail("Couldn't respec your skills. Load the build again to finish them.")
            end
        else
            SkillFail("Couldn't load your skills: " .. GetString("SI_RESPECRESULT", result))
        end
    end)
    Timeout(Shared.RESULT_WAIT_MS, function() SkillFail("Couldn't respec your skills. Load the build again to finish them.") end)
    SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges()
end

local function RunSkillsNow()
    local state = Shared.loading
    if not state then return end
    local targets, missing = TargetMap(state.build)
    state.targets = targets
    state.report.skillsMissing = missing

    if not NeedsSkillRespec(state.build, targets) then
        if SkillsMatch(targets) then
            SetBars(state.build, state.report)
            RunAttributes()
        else
            AfterSkills()
        end
        return
    end

    EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC, function()
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
        Later(200, SendSkillRespec)
    end)
    Timeout(Shared.START_WAIT_MS, function() SkillFail("Couldn't respec your skills. Load the build again to finish them.") end)
    if GetInteractionType and GetInteractionType() == INTERACTION_SKILL_RESPEC then
        SKILLS_AND_ACTION_BAR_MANAGER:SetSkillPointAllocationMode(SKILL_POINT_ALLOCATION_MODE_FULL)
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
        Later(200, SendSkillRespec)
    else
        ShowScreen("gamepad_skills_root", "skills")
        Later(Shared.SCREEN_MS, function() if Shared.loading then StartSkillRespecFromUI() end end)
    end
end

local function AttributeTargets(build, report)
    local available = GetAttributeUnspentPoints() or 0
    for _, attribute in ipairs(Shared.ATTRIBUTES) do
        available = available + (GetAttributeSpentPoints(attribute) or 0)
    end
    local targets = {}
    for _, attribute in ipairs(Shared.ATTRIBUTES) do
        local want = build.attributes and build.attributes[attribute] or 0
        if want > available then
            want = available
        end
        available = available - want
        targets[attribute] = want
    end
    return targets
end

local function AfterAttributes()
    if not Shared.loading then return end
    EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
    CloseMenus()
    Later(Shared.SESSION_MS, function() if Shared.loading then RunChampion() end end)
end

local function SendAttributeRespec()
    local state = Shared.loading
    if not state then return end
    local targets = AttributeTargets(state.build, state.report)
    local deltas = {}
    for i, attribute in ipairs(Shared.ATTRIBUTES) do
        deltas[i] = targets[attribute] - (GetAttributeSpentPoints(attribute) or 0)
    end

    EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "AttrResult", EVENT_ATTRIBUTE_RESPEC_RESULT, function(_, result)
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "AttrResult", EVENT_ATTRIBUTE_RESPEC_RESULT)
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
        if not Shared.loading then return end
        local now = GetFrameTimeMilliseconds()
        if result == RESPEC_RESULT_SUCCESS then
            Later(Shared.STEP_MS, AfterAttributes)
        elseif result == RESPEC_RESULT_IS_IN_COMBAT_ATTRIBUTE or result == RESPEC_RESULT_IS_IN_COMBAT
            or (result == RESPEC_RESULT_CAST_CANCELED and (Shared.loading.attrCasts or 0) < Shared.MAX_CAST_RETRIES) then
            if result == RESPEC_RESULT_CAST_CANCELED then Shared.loading.attrCasts = (Shared.loading.attrCasts or 0) + 1 end
            EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
            Later(Shared.RETRY_MS, function() if Shared.loading then RunAttributes() end end)
        elseif result == RESPEC_RESULT_ON_COOLDOWN_ATTRIBUTES then
            Shared.loading.attrFirstTry = Shared.loading.attrFirstTry or now
            EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
            if now - Shared.loading.attrFirstTry < Shared.GIVE_UP_MS then
                Later(Shared.RETRY_MS, function() if Shared.loading then RunAttributes() end end)
            else
                Shared.loading.report.attributeError = "Couldn't respec your attributes. Load the build again to finish them."
                AfterAttributes()
            end
        else
            Shared.loading.report.attributeError = "Couldn't load your attributes: " .. GetString("SI_RESPECRESULT", result)
            AfterAttributes()
        end
    end)
    Timeout(Shared.RESULT_WAIT_MS, function()
        if not Shared.loading then return end
        Shared.loading.report.attributeError = "Couldn't respec your attributes. Load the build again to finish them."
        AfterAttributes()
    end)
    SendAttributePointAllocationRequest(RESPEC_PAYMENT_TYPE_GOLD, deltas[1], deltas[2], deltas[3])
end

local function RunAttributesNow()
    local state = Shared.loading
    if not state then return end
    local build = state.build
    if AttributesMatch(build) then
        RunChampion()
        return
    end

    local lower = NeedsAttributeRespec(build)
    if not lower then
        local targets = AttributeTargets(build, state.report)
        local adds = {}
        for i, attribute in ipairs(Shared.ATTRIBUTES) do
            adds[i] = zo_max(0, targets[attribute] - (GetAttributeSpentPoints(attribute) or 0))
        end
        if adds[1] + adds[2] + adds[3] > 0 then PurchaseAttributes(adds[1], adds[2], adds[3]) end
        Later(Shared.QUICK_MS, function() if Shared.loading then RunChampion() end end)
        return
    end

    EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC, function()
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
        Later(200, SendAttributeRespec)
    end)
    Timeout(Shared.START_WAIT_MS, function()
        if not Shared.loading then return end
        Shared.loading.report.attributeError = "Couldn't respec your attributes. Load the build again to finish them."
        AfterAttributes()
    end)
    if GetInteractionType and GetInteractionType() == INTERACTION_ATTRIBUTE_RESPEC then
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
        Later(200, SendAttributeRespec)
    else
        ShowScreen("gamepad_stats_root", "stats")
        Later(Shared.SCREEN_MS, function() if Shared.loading then StartAttributeRespecFromUI() end end)
    end
end

--------------------------------------------------
-- Champion Points
--------------------------------------------------
local function ChampionTarget(build)
    if not IsChampionSystemUnlocked or not IsChampionSystemUnlocked() then return nil end
    local champion = build.champion
    if type(champion) ~= "table" then return nil end
    return champion.points or {}, champion.stars or {}
end

local function EachChampionSkill(callback)
    for disciplineIndex = 1, GetNumChampionDisciplines() do
        local disciplineId = GetChampionDisciplineId(disciplineIndex)
        for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
            local skillId = GetChampionSkillId(disciplineIndex, skillIndex)
            if skillId then callback(skillId, disciplineId) end
        end
    end
end

local function ChampionPlan(build)
    local points, stars = ChampionTarget(build)
    if not points then return false, false end
    local changed, respec = false, false
    local adding = {}
    EachChampionSkill(function(skillId, disciplineId)
        local have = GetNumPointsSpentOnChampionSkill(skillId) or 0
        local want = points[skillId] or 0
        if have > want then
            changed, respec = true, true
        elseif have < want then
            changed = true
            adding[disciplineId] = (adding[disciplineId] or 0) + want - have
        end
    end)
    for disciplineId, amount in pairs(adding) do
        if amount > (GetNumUnspentChampionPoints(disciplineId) or 0) then respec = true end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first or 1, last or 0 do
        local have = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) or 0
        if have ~= (stars[slot] or 0) then changed = true end
    end
    return changed, respec
end

local RunGear

local function ChampionDone()
    EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "ChampionResult", EVENT_CHAMPION_PURCHASE_RESULT)
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Timeout")
    local state = Shared.loading
    if not state then return end
    state.championPending = nil
    if not state.gearStarted then RunGear() end
end

local function RunChampionNow()
    local state = Shared.loading
    if not state then return end
    local build, report = state.build, state.report
    local changed, respec = ChampionPlan(build)
    if not changed then
        RunGear()
        return
    end
    if respec then
        local cost = GetChampionRespecCost and GetChampionRespecCost() or 0
        local gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0
        if gold < cost then
            report.championNoGold = cost
            RunGear()
            return
        end
    end
    local points, stars = ChampionTarget(build)

    PrepareChampionPurchaseRequest(respec)
    EachChampionSkill(function(skillId)
        local want = points[skillId] or 0
        local have = GetNumPointsSpentOnChampionSkill(skillId) or 0
        if respec or have < want then
            AddSkillToChampionPurchaseRequest(skillId, want)
        end
    end)
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first or 1, last or 0 do
        local want = stars[slot]
        if want and want ~= 0 then
            if WouldChampionSkillNodeBeUnlocked(want, points[want] or 0) then
                AddHotbarSlotToChampionPurchaseRequest(slot, want)
            else
                AddHotbarSlotToChampionPurchaseRequest(slot, nil)
                report.starsFailed = (report.starsFailed or 0) + 1
            end
        else
            AddHotbarSlotToChampionPurchaseRequest(slot, nil)
        end
    end

    local expected = GetExpectedResultForChampionPurchaseRequest()
    if expected == CHAMPION_PURCHASE_IN_COMBAT then
        Later(Shared.RETRY_MS, function() if Shared.loading then RunChampion() end end)
        return
    end
    if expected ~= CHAMPION_PURCHASE_SUCCESS then
        report.championError = GetString("SI_CHAMPIONPURCHASERESULT", expected)
        RunGear()
        return
    end

    EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "ChampionResult", EVENT_CHAMPION_PURCHASE_RESULT, function(_, result)
        if not Shared.loading then return end
        if result ~= CHAMPION_PURCHASE_SUCCESS then
            report.championError = GetString("SI_CHAMPIONPURCHASERESULT", result)
        end
        ChampionDone()
    end)
    Timeout(Shared.RESULT_WAIT_MS, function()
        if not Shared.loading then return end
        report.championError = "the game didn't answer"
        ChampionDone()
    end)
    state.championPending = true
    SendChampionPurchaseRequest()
    RunGear()
end

--------------------------------------------------
-- Gear
--------------------------------------------------
local GEAR_UNEQUIP_ORDER = {}
local GEAR_EQUIP_ORDER = {}
do
    for _, list in ipairs({ Shared.ARMOR_SLOTS, Shared.JEWELRY_SLOTS }) do
        for _, slot in ipairs(list) do GEAR_EQUIP_ORDER[#GEAR_EQUIP_ORDER + 1] = slot end
    end
    for _, slot in ipairs(Shared.WEAPON_SLOTS) do GEAR_EQUIP_ORDER[#GEAR_EQUIP_ORDER + 1] = slot end
    for _, slot in ipairs(Shared.WEAPON_SLOTS) do GEAR_UNEQUIP_ORDER[#GEAR_UNEQUIP_ORDER + 1] = slot end
    for _, list in ipairs({ Shared.ARMOR_SLOTS, Shared.JEWELRY_SLOTS }) do
        for _, slot in ipairs(list) do GEAR_UNEQUIP_ORDER[#GEAR_UNEQUIP_ORDER + 1] = slot end
    end
end

local POISON_SLOTS = { [EQUIP_SLOT_POISON] = true, [EQUIP_SLOT_BACKUP_POISON] = true }
local WEAPON_SLOT_SET = {}
for _, slot in ipairs(Shared.WEAPON_SLOTS) do WEAPON_SLOT_SET[slot] = true end

local function WornId(slot)
    if GetItemLink(BAG_WORN, slot) == "" then return nil end
    return Id64ToString(GetItemUniqueId(BAG_WORN, slot))
end

local function BagSlots(bagId)
    local size = GetBagSize and GetBagSize(bagId) or 0
    local index = -1
    return function()
        index = index + 1
        if index < size then return index end
    end
end

local function FindById(id)
    for _, bagId in ipairs({ BAG_WORN, BAG_BACKPACK }) do
        for slot in BagSlots(bagId) do
            if GetItemLink(bagId, slot) ~= "" and Id64ToString(GetItemUniqueId(bagId, slot)) == id then
                return bagId, slot
            end
        end
    end
    return nil
end

local function FindByItemId(link)
    local itemId = GetItemLinkItemId(link)
    local fallbackBag, fallbackSlot
    for slot in BagSlots(BAG_BACKPACK) do
        local other = GetItemLink(BAG_BACKPACK, slot)
        if other ~= "" and GetItemLinkItemId(other) == itemId then
            if other == link then return BAG_BACKPACK, slot end
            if not fallbackBag then fallbackBag, fallbackSlot = BAG_BACKPACK, slot end
        end
    end
    return fallbackBag, fallbackSlot
end

local function SlotMatches(slot, item)
    if not item then return GetItemLink(BAG_WORN, slot) == "" end
    if POISON_SLOTS[slot] then
        local worn = GetItemLink(BAG_WORN, slot)
        return worn ~= "" and GetItemLinkItemId(worn) == GetItemLinkItemId(item.link)
    end
    return WornId(slot) == item.id
end

local function IsMythic(link)
    return ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE ~= nil
        and GetItemLinkDisplayQuality(link) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE
end

local function SlotLocked(slot)
    return IsLockedWeaponSlot and IsLockedWeaponSlot(slot) == true
end

local FreeSlots = { list = {} }

function FreeSlots.Read()
    local list = {}
    for slot in BagSlots(BAG_BACKPACK) do
        if GetItemId(BAG_BACKPACK, slot) == 0 then list[#list + 1] = slot end
    end
    FreeSlots.list = list
end

function FreeSlots.Take()
    local list = FreeSlots.list
    while #list > 0 do
        local slot = table.remove(list, 1)
        if GetItemId(BAG_BACKPACK, slot) == 0 then return slot end
    end
    return nil
end

local function Unequip(slot, report)
    if GetItemLink(BAG_WORN, slot) == "" then return end
    local target = FreeSlots.Take()
    if not target then
        report.bagFull = true
        return
    end
    if not ME:CallGame("RequestMoveItem", BAG_WORN, slot, BAG_BACKPACK, target, 1) and RequestUnequipItem then
        RequestUnequipItem(BAG_WORN, slot)
    end
end

local function Equip(slot, item, report)
    if SlotMatches(slot, item) then return end
    local bagId, bagSlot = FindById(item.id)
    if bagId == BAG_WORN and bagSlot == slot then return end
    if not bagId and POISON_SLOTS[slot] then bagId, bagSlot = FindByItemId(item.link) end
    if not bagId then
        report.gearMissing[#report.gearMissing + 1] = item.link
        report.gearReported[slot] = true
        return
    end
    RequestEquipItem(bagId, bagSlot, BAG_WORN, slot)
end

local function GearActions(build, report)
    local actions = {}
    local gear = build.gear
    local changesWeapons = false
    local mythicOff = false
    for _, slot in ipairs(GEAR_UNEQUIP_ORDER) do
        if not SlotLocked(slot) and not gear[slot] and GetItemLink(BAG_WORN, slot) ~= "" then
            if WEAPON_SLOT_SET[slot] then changesWeapons = true end
            actions[#actions + 1] = { run = function() Unequip(slot, report) end }
        end
    end
    for slot, item in pairs(gear) do
        if item.link and IsMythic(item.link) then
            for _, other in ipairs(GEAR_EQUIP_ORDER) do
                local worn = GetItemLink(BAG_WORN, other)
                if other ~= slot and worn ~= "" and IsMythic(worn) and WornId(other) ~= item.id and gear[other] then
                    mythicOff = true
                    table.insert(actions, 1, { run = function() Unequip(other, report) end })
                end
            end
        end
    end
    for _, slot in ipairs(GEAR_EQUIP_ORDER) do
        local item = gear[slot]
        if item and item.link and not SlotLocked(slot) and not SlotMatches(slot, item) then
            local bagId, bagSlot = FindById(item.id)
            if WEAPON_SLOT_SET[slot] and bagId ~= BAG_WORN then changesWeapons = true end
            local action = { run = function() Equip(slot, item, report) end }
            if mythicOff and IsMythic(item.link) then
                action.waitUntil = function()
                    for _, other in ipairs(GEAR_EQUIP_ORDER) do
                        local worn = GetItemLink(BAG_WORN, other)
                        if worn ~= "" and IsMythic(worn) and WornId(other) ~= item.id then return false end
                    end
                    return true
                end
            end
            if slot == EQUIP_SLOT_BACKUP_MAIN and bagId == BAG_WORN and bagSlot == EQUIP_SLOT_MAIN_HAND then
                action.wait = Shared.GEAR_WAIT.swap
            end
            actions[#actions + 1] = action
        end
    end
    return actions, changesWeapons
end

local function GearFailures(build, report)
    local failed = 0
    for _, slot in ipairs(GEAR_EQUIP_ORDER) do
        if not SlotLocked(slot) and not report.gearReported[slot] then
            local item = build.gear[slot]
            if item and item.link and not SlotMatches(slot, item) then failed = failed + 1 end
        end
    end
    return failed
end

local function WaitFor(check, limit, done)
    local name = Shared.EVENT_NAME .. "WaitFor"
    local started = GetFrameTimeMilliseconds()
    local function Stop(ok)
        EVENT_MANAGER:UnregisterForUpdate(name)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        done(ok)
    end
    if check() then
        done(true)
        return
    end
    EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function()
        if Shared.loading and check() then Stop(true) end
    end)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForUpdate(name, Shared.CONFIRM_POLL_MS, function()
        if not Shared.loading then
            EVENT_MANAGER:UnregisterForUpdate(name)
            EVENT_MANAGER:UnregisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
            return
        end
        if check() then
            Stop(true)
        elseif GetFrameTimeMilliseconds() - started >= limit then
            Stop(false)
        end
    end)
end

local RunQuickslots

local function RunActions(actions, index, done)
    if not Shared.loading then return end
    if index > #actions then
        done()
        return
    end
    local action = actions[index]
    local function Step()
        if index == 1 then FreeSlots.Read() end
        action.run()
        Later(Shared.GEAR_STEP_MS, function() RunActions(actions, index + 1, done) end)
    end
    local function Go()
        if action.waitUntil then
            WaitFor(action.waitUntil, Shared.GEAR_WAIT.mythic, function() if Shared.loading then Step() end end)
        elseif (action.wait or 0) > 0 then
            Later(action.wait, Step)
        else
            Step()
        end
    end
    if index == 1 or BusyReason() then
        WhenFree(Go)
    else
        Go()
    end
end

local function GearPass(attempt)
    local state = Shared.loading
    if not state then return end
    local build, report = state.build, state.report
    local actions, changesWeapons = GearActions(build, report)
    if #actions == 0 then
        report.gearFailed = GearFailures(build, report)
        RunQuickslots()
        return
    end
    local function Confirmed()
        return GearFailures(build, report) == 0
    end
    local function Start()
        RunActions(actions, 1, function()
            WaitFor(Confirmed, Shared.CONFIRM_MS, function(ok)
                if not Shared.loading then return end
                if not ok and attempt < 2 then
                    GearPass(attempt + 1)
                else
                    report.gearFailed = GearFailures(build, report)
                    RunQuickslots()
                end
            end)
        end)
    end
    if changesWeapons and ArePlayerWeaponsSheathed and not ArePlayerWeaponsSheathed() and TogglePlayerWield then
        TogglePlayerWield()
        WaitFor(ArePlayerWeaponsSheathed, Shared.SHEATHE_LIMIT_MS, function() if Shared.loading then Start() end end)
    else
        Start()
    end
end

local function RunGearNow()
    local state = Shared.loading
    if not state or state.gearStarted then return end
    state.gearStarted = true
    if type(state.build.gear) ~= "table" then
        RunQuickslots()
        return
    end
    state.report.gearMissing = {}
    state.report.gearReported = {}
    GearPass(1)
end

--------------------------------------------------
-- Quickslots
--------------------------------------------------
local function QuickslotMatches(slot, entry)
    local slotType = GetSlotType(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or ACTION_TYPE_NOTHING
    if not entry then return slotType == ACTION_TYPE_NOTHING end
    if slotType ~= entry.t then return false end
    if entry.t == ACTION_TYPE_ITEM then
        local link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or ""
        return link ~= "" and GetItemLinkItemId(link) == GetItemLinkItemId(entry.link or "")
    end
    return (GetSlotBoundId(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or 0) == entry.id
end

local function RunQuickslotsNow()
    local state = Shared.loading
    if not state then return end
    local build, report = state.build, state.report
    local quickslots = build.quickslots
    if type(quickslots) ~= "table" then
        Finish()
        return
    end
    report.quickMissing = {}
    report.quickFailed = 0
    for slot = 1, ACTION_BAR_UTILITY_BAR_SIZE or 8 do
        local entry = quickslots[slot]
        if not QuickslotMatches(slot, entry) then
            local ok = true
            if not entry then
                ok = ME:CallGame("ClearSlot", slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
            elseif entry.t == ACTION_TYPE_ITEM then
                local bagId, bagSlot = FindByItemId(entry.link or "")
                if bagId then
                    ok = ME:CallGame("SelectSlotItem", bagId, bagSlot, slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
                else
                    report.quickMissing[#report.quickMissing + 1] = entry.link or entry.n
                end
            else
                ok = ME:CallGame("SelectSlotSimpleAction", entry.t, entry.id, slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
            end
            if not ok then report.quickFailed = report.quickFailed + 1 end
        end
    end
    local waited = 0
    local function FinishWhenReady()
        local current = Shared.loading
        if current and current.championPending and waited < Shared.RESULT_WAIT_MS then
            waited = waited + Shared.QUICK_MS
            Later(Shared.QUICK_MS, FinishWhenReady)
            return
        end
        Finish()
    end
    Later(Shared.QUICK_MS, FinishWhenReady)
end

--------------------------------------------------
-- Pausing
--------------------------------------------------
function Builds:RunSkills() WhenFree(RunSkillsNow) end
RunAttributes = function() WhenFree(RunAttributesNow) end
RunChampion = function() WhenFree(RunChampionNow) end
RunGear = function() WhenFree(RunGearNow) end
RunQuickslots = function() WhenFree(RunQuickslotsNow) end

--------------------------------------------------
-- Loading
--------------------------------------------------
local function BlockReason(build)
    if IsUnitInCombat("player") then return "You can't load a build in combat." end
    if IsUnitDead("player") then return "You can't load a build while dead." end
    if IsRaidInProgress and IsRaidInProgress()
        and (NeedsSkillRespec(build, (TargetMap(build))) or NeedsAttributeRespec(build)) then
        return "This build needs a skill or attribute respec, and that can't be done during a trial or arena run."
    end
    if IsCurrentCampaignVengeanceRuleset and IsCurrentCampaignVengeanceRuleset() then
        return "You can't load a build in a Vengeance campaign."
    end
    return nil
end

local function LoadingLine(build)
    local skillRespec = NeedsSkillRespec(build, (TargetMap(build)))
    local attributeRespec = NeedsAttributeRespec(build)
    if not skillRespec and not attributeRespec then return end
    local wait = (skillRespec and attributeRespec) and "up to 30 seconds" or "a few seconds"
    Shared.Say("Loading |c" .. Shared.NAME_COLOR .. build.name .. "|r. Takes " .. wait .. ".")
end

local function Begin(build)
    if not build.clean and not build.shared then Shared.CV().lastBuild = build.name end
    LoadingLine(build)
    Shared.loading = {
        build      = build,
        report     = { linesFailed = {} },
        goldBefore = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0,
    }
    CloseMenus()
    Later(Shared.QUICK_MS, function() if Shared.loading then Builds:RunSkills() end end)
end


function Builds:Load(build)
    if not Shared.IsOn() or type(build) ~= "table" then return end
    if Shared.loading then
        Shared.Say("Already loading a build. Wait for it to finish.")
        return
    end
    local reason = BlockReason(build)
    if reason then
        Shared.Say(reason)
        return
    end

    Begin(build)
end

local function BuildNames()
    local names = {}
    for _, build in ipairs(Shared.List()) do names[#names + 1] = "|c" .. Shared.NAME_COLOR .. build.name .. "|r" end
    names[#names + 1] = "|c" .. Shared.NAME_COLOR .. Shared.CLEAN_NAME .. "|r"
    return table.concat(names, ", ")
end

function Builds:LoadByName(name, command)
    if not Shared.IsOn() then
        Shared.Say("Builds is off on this character. Turn it on in the Builds page first.")
        return
    end
    name = Shared.Trim(name)
    if name == "" then
        Shared.Say("Your builds: " .. BuildNames() .. ". Type " .. command .. " and a name to load one.")
        return
    end
    local build = Shared.FindByName(name)
    if not build and name:lower() == Shared.CLEAN_NAME:lower() then build = Builds.clean end
    if not build then
        Shared.Say("You don't have a build called |c" .. Shared.NAME_COLOR .. name .. "|r. Your builds: " .. BuildNames() .. ".")
        return
    end
    self:Load(build)
end

--------------------------------------------------
-- Saving
--------------------------------------------------
function Builds:SaveNew(name)
    if not Shared.IsOn() then return end
    name = Shared.Trim(name)
    if name == "" then name = "Build " .. (#Shared.List() + 1) end
    if name:lower() == Shared.CLEAN_NAME:lower() or Shared.FindByName(name) then
        Shared.Say("You already have a build called |c" .. Shared.NAME_COLOR .. name .. "|r. Pick another name.")
        return
    end
    local builds = Shared.List()
    builds[#builds + 1] = Shared.Snapshot(name)
    Shared.CV().lastBuild = name
    Shared.Say("Saved |c" .. Shared.NAME_COLOR .. name .. "|r.")
    Shared.RefreshPanel()
end

function Builds:Overwrite(build)
    local index = Shared.IndexOf(build)
    if not index then return end
    local fresh = Shared.Snapshot(build.name)
    local savedKey, number = build.key, build.num
    for key in pairs(build) do build[key] = nil end
    for key, value in pairs(fresh) do build[key] = value end
    build.key = savedKey
    build.num = number
    Shared.CV().lastBuild = build.name
    Shared.Say("Saved |c" .. Shared.NAME_COLOR .. build.name .. "|r.")
    Shared.RefreshPanel()
end

function Builds:Rename(build, name)
    name = Shared.Trim(name)
    if name == "" or name == build.name then return end
    local other = Shared.FindByName(name)
    if name:lower() == Shared.CLEAN_NAME:lower() or (other and other ~= build) then
        Shared.Say("You already have a build called |c" .. Shared.NAME_COLOR .. name .. "|r. Pick another name.")
        return
    end
    build.name = name
    Shared.RefreshPanel()
end

function Builds:Delete(build)
    local index = Shared.IndexOf(build)
    if not index then return end
    table.remove(Shared.List(), index)
    Shared.Say("Deleted |c" .. Shared.NAME_COLOR .. build.name .. "|r.")
    local window = LibUser562 and LibUser562.window
    if window and window.PopPage then window.PopPage() end
    Shared.RefreshPanel()
end

--------------------------------------------------
-- Details
--------------------------------------------------
function Shared.RespecGold()
    local cost = GetChampionRespecCost and GetChampionRespecCost() or 0
    return ZO_CommaDelimitNumber(cost) .. " " .. ME:GameIcon("gold") .. "gold"
end

function Shared.BuildDetails(build)
    if build.clean then
        return "Resets you like a brand-new character, a full respec:\n" .. ME:Bullets({
                "Refunds all your skill, attribute and champion points",
                "Empties both bars and your quickslots",
                "Takes off all your gear",
            }) .. "\n\n" .. ME:TipWarn("A CP respec costs " .. Shared.RespecGold() .. ".")
            .. "\n\nAdd-ons can't change your " .. ME:GameIcon("mundus") .. "mundus stone, so change it yourself."
    end
    if build.saved then return "Saved: " .. GetDateStringFromTimestamp(build.saved) end
    return ""
end
