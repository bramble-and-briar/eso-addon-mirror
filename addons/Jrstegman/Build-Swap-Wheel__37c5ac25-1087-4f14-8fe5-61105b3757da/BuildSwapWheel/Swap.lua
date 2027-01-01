-- Build Swap Wheel: putting a saved build on.
-- Gear moves take time to reach the server, so a swap is a short job that checks what is really
-- worn every 0.2 s, asks for whatever is still wrong, and stops itself when finished.
local BSW = BuildSwapWheel

local TICK_MS = 200
local RETRY_MS = 1000        -- wait this long before asking for the same slot again
local MAX_TRIES = 4
local MAX_PER_TICK = 5
local NOT_FOUND_TICKS = 4    -- an item in transit can be invisible for a moment
local STAR_WAIT_MS = 40000   -- the game allows champion bar changes every 30 s

local JOB = BSW.name .. "Job"
local STARS = BSW.name .. "Stars"
local FOOD = BSW.name .. "Food"
local RESPEC = BSW.name .. "Respec"

local job, pendingCompanion

local function Now() return GetFrameTimeMilliseconds() end

function BSW.IsBusy() return job ~= nil end

local function StopJob()
    job = nil
    EVENT_MANAGER:UnregisterForUpdate(JOB)
    EVENT_MANAGER:UnregisterForEvent(RESPEC, EVENT_START_SKILL_RESPEC)
    EVENT_MANAGER:UnregisterForEvent(RESPEC, EVENT_SKILL_RESPEC_RESULT)
end

local function Problem(text)
    job.problems[#job.problems + 1] = text
end

---------------------------------------------------------------- gear

local function IsMythic(bag, slot)
    return GetItemDisplayQuality(bag, slot) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE
end

local MAIN_FOR_OFF = {
    [EQUIP_SLOT_OFF_HAND] = EQUIP_SLOT_MAIN_HAND,
    [EQUIP_SLOT_BACKUP_OFF] = EQUIP_SLOT_BACKUP_MAIN,
}

local function GiveUp(slot, name)
    job.skipped[slot] = true
    job.lost[#job.lost + 1] = name
end

-- Returns true if a request for this slot may go out now.
local function MayAsk(slot)
    local last = job.asked[slot]
    return not last or Now() - last >= RETRY_MS
end

local function Unequip(wornBag, slot)
    if not MayAsk(slot) then return false end
    if GetNumBagFreeSlots(BAG_BACKPACK) == 0 then
        job.bagFull = true
        return false
    end
    job.asked[slot] = Now()
    RequestUnequipItem(wornBag, slot)
    return true
end

-- Returns true when every saved item is on, or has been given up on.
local function GearStep()
    local wornBag, wanted = job.wornBag, job.build.gear
    local needed, neededIds, anyNeeded = {}, {}, false
    local wornAt, wornMythic = {}, nil

    for _, slot in ipairs(job.gearSlots) do
        local uid = BSW.ItemUid(wornBag, slot)
        if uid then
            wornAt[uid] = slot
            if IsMythic(wornBag, slot) then wornMythic = slot end
        end
        local item = wanted[slot]
        if item and uid ~= item.id and not job.skipped[slot] then
            needed[slot] = item
            neededIds[item.id] = true
            anyNeeded = true
        end
    end
    if not anyNeeded then return true end

    -- Weapons swap more reliably when they are put away.
    if not job.isCompanion and not job.sheathed then
        for slot in pairs(needed) do
            if slot == EQUIP_SLOT_MAIN_HAND or slot == EQUIP_SLOT_OFF_HAND
                or slot == EQUIP_SLOT_BACKUP_MAIN or slot == EQUIP_SLOT_BACKUP_OFF then
                job.sheathed = true
                if not ArePlayerWeaponsSheathed() then
                    TogglePlayerWield()
                    job.resumeAt = Now() + 800
                    return false
                end
                break
            end
        end
    end

    local inBag = {}
    for bagSlot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local uid = BSW.ItemUid(BAG_BACKPACK, bagSlot)
        if uid and neededIds[uid] then inBag[uid] = bagSlot end
    end

    local sent = 0
    for _, slot in ipairs(job.gearSlots) do
        local item = needed[slot]
        if item and sent < MAX_PER_TICK then
            local mainSlot = MAIN_FOR_OFF[slot]
            local bagSlot, otherSlot = inBag[item.id], wornAt[item.id]
            if mainSlot and needed[mainSlot] then
                -- wait: a two-handed weapon would push the off hand straight back out
            elseif otherSlot then
                -- worn in the wrong place (swapped rings or bars): take it off, then put it on next time round
                if Unequip(wornBag, otherSlot) then sent = sent + 1 end
            elseif bagSlot then
                job.unseen[slot] = nil
                if IsMythic(BAG_BACKPACK, bagSlot) and wornMythic and wornMythic ~= slot then
                    -- only one mythic can be worn at a time
                    if Unequip(wornBag, wornMythic) then sent = sent + 1 end
                elseif MayAsk(slot) then
                    local tries = (job.tries[slot] or 0) + 1
                    if tries > MAX_TRIES then
                        GiveUp(slot, item.name)
                    else
                        job.tries[slot] = tries
                        job.asked[slot] = Now()
                        RequestEquipItem(BAG_BACKPACK, bagSlot, wornBag, slot)
                        sent = sent + 1
                    end
                end
            else
                job.unseen[slot] = (job.unseen[slot] or 0) + 1
                if job.unseen[slot] >= NOT_FOUND_TICKS then GiveUp(slot, item.name) end
            end
        end
    end
    return false
end

local function FindByKey(key, itemId)
    local fallback
    for bagSlot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local id = GetItemId(BAG_BACKPACK, bagSlot)
        if id and id ~= 0 then
            if key and BSW.LinkKey(GetItemLink(BAG_BACKPACK, bagSlot)) == key then return bagSlot end
            if itemId and id == itemId then fallback = fallback or bagSlot end
        end
    end
    return fallback
end

local function PoisonStep()
    for _, slot in ipairs(BSW.POISON_SLOTS) do
        local key = job.build.poisons and job.build.poisons[slot]
        if key and key ~= BSW.LinkKey(GetItemLink(BAG_WORN, slot)) then
            local bagSlot = FindByKey(key)
            if bagSlot then
                RequestEquipItem(BAG_BACKPACK, bagSlot, BAG_WORN, slot)
            else
                job.lost[#job.lost + 1] = "poison"
            end
        end
    end
end

---------------------------------------------------------------- class skill lines (subclassing)
-- Lines are changed with the same respec the skills menu uses: a short cast, then the menu opens in
-- respec mode, the lines and points are set there, confirmed together, and the menu is closed again.

local RESPEC_REPLY_MS = 8000

local function IsRespecOpen()
    return SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeBatchSave()
end

-- Returns the active lines the build does not use, and the ids of the lines it still needs.
local function CompareLines(lines)
    local extra, missing, active = {}, {}, {}
    for i = 1, SKILLS_DATA_MANAGER:GetNumActiveClassSkillLines() do
        local line = SKILLS_DATA_MANAGER:GetActiveClassSkillLine(i)
        active[line:GetId()] = true
        if not lines[line:GetId()] then extra[#extra + 1] = line end
    end
    for id in pairs(lines) do
        if not active[id] then missing[#missing + 1] = id end
    end
    return extra, missing
end

-- True if a saved skill in an active line has lost its point or morph and can get it back now. This happens
-- when a line was switched by hand: the line is right, but the game has refunded everything in it.
local function ArePointsMissing(lines)
    for id, saved in pairs(lines) do
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
        if line and line:IsActive() then
            for index, key in pairs(saved.skills) do
                local skill = line:GetSkillDataByIndex(index)
                local points = skill and skill:GetPointAllocator()
                if points and not points:IsPurchased() then
                    if points:CanPurchase() then return true end
                elseif points and skill:IsPassive() then
                    if points:GetSkillProgressionKey() < key and points:CanIncreaseRank() then return true end
                elseif points and key ~= MORPH_SLOT_BASE and points:GetSkillProgressionKey() ~= key and skill:IsAtMorph() then
                    if points:GetSkillProgressionKey() ~= MORPH_SLOT_BASE or points:CanMorph() then return true end
                end
            end
        end
    end
    return false
end

local function RestorePoints(line, saved)
    local short = false
    local QUIET = true
    for _, passives in ipairs({ false, true }) do   -- abilities first, in case points run out
        for index = 1, line:GetNumSkills() do
            local key, skill = saved[index], line:GetSkillDataByIndex(index)
            if key and skill and skill:IsPassive() == passives then
                local points = skill:GetPointAllocator()
                local function Counted(changed)
                    if changed then SKILL_POINT_ALLOCATION_MANAGER:UpdateAvailableSkillPoints() end
                    return changed
                end
                if not points:IsPurchased() then Counted(points:Purchase(QUIET)) end
                if points:IsPurchased() then
                    if passives then
                        while points:GetSkillProgressionKey() < key and Counted(points:IncreaseRank(QUIET)) do end
                        if points:GetSkillProgressionKey() < key then short = true end
                    elseif key ~= MORPH_SLOT_BASE and points:GetSkillProgressionKey() ~= key then
                        if not Counted(points:Morph(key, QUIET)) then short = true end
                    end
                else
                    short = true
                end
            end
        end
    end
    return short
end

-- Undoes everything not yet confirmed, the way the menu does when you back out of a respec.
local function LeaveRespec()
    if IsRespecOpen() then
        SKILLS_DATA_MANAGER:RebuildSkillsData()
        ACTION_BAR_ASSIGNMENT_MANAGER:ResetPlayerHotbars()
        SKILLS_AND_ACTION_BAR_MANAGER:ResetInterface()
    end
    SCENE_MANAGER:ShowBaseScene()
end

local function EndLineStep(problem)
    job.linesDone, job.respec = true, nil
    if problem then Problem(problem) end
end

local function StartRespec()
    local _, missing = CompareLines(job.build.lines)
    if IsRespecOpen() or (#missing == 0 and not ArePointsMissing(job.build.lines)) then return EndLineStep() end
    if IsCurrentCampaignVengeanceRuleset() or IsRaidInProgress() then
        return EndLineStep("the game does not allow changing skill lines here")
    end
    if GetSkillRespecCost(SKILL_POINT_ALLOCATION_MODE_FULL) > 0 then
        return EndLineStep("changing skill lines would cost gold, so it was skipped")
    end
    EVENT_MANAGER:RegisterForEvent(RESPEC, EVENT_START_SKILL_RESPEC, function()
        if job and job.respec == "casting" then job.respec = "open" end
    end)
    EVENT_MANAGER:RegisterForEvent(RESPEC, EVENT_SKILL_RESPEC_RESULT, function(_, result)
        if job then job.respecResult = result end
    end)
    job.respec = "casting"
    job.respecUntil = Now() + RESPEC_CAST_TIME_MS + RESPEC_REPLY_MS
    BSW.Say("Changing skill lines, stand still")
    StartSkillRespecFromUI()
end

local function ApplyLines()
    local lines = job.build.lines
    local extra, missing = CompareLines(lines)
    for _, id in ipairs(missing) do
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
        if not line or not line:CanActivateForRespec() then
            LeaveRespec()
            return EndLineStep(lines[id].name .. " cannot be used on this character now")
        end
    end
    local QUIET = true
    SKILLS_DATA_MANAGER:DeactivateClassMasterySkillLinesForRespec()
    for _, line in ipairs(extra) do line:DeactivateForRespec(QUIET) end
    for _, id in ipairs(missing) do SKILLS_DATA_MANAGER:GetSkillLineDataById(id):ActivateForRespec() end
    for id, saved in pairs(lines) do
        if RestorePoints(SKILLS_DATA_MANAGER:GetSkillLineDataById(id), saved.skills) then job.pointsShort = true end
    end
    job.respec = "sent"
    job.respecResult = nil
    job.respecUntil = Now() + RESPEC_REPLY_MS
    SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges()
end

-- One step of a respec that is under way.
local function RespecStep()
    local result = job.respecResult
    if result and result ~= RESPEC_RESULT_SUCCESS then
        LeaveRespec()
        return EndLineStep("skill lines not changed: " .. GetString("SI_RESPECRESULT", result))
    end
    if Now() > job.respecUntil then
        LeaveRespec()
        return EndLineStep("the game did not change the skill lines")
    end
    if job.respec == "open" then
        if SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeAllowSkillLineRespec() then ApplyLines() end
    elseif job.respec == "sent" and result and not IsRespecOpen() then
        -- "Success" is only believed once the lines are active and their skills have arrived too.
        local _, missing = CompareLines(job.build.lines)
        local settled = Now() > job.respecUntil - RESPEC_REPLY_MS / 2
        if #missing == 0 and (settled or not ArePointsMissing(job.build.lines)) then
            LeaveRespec()
            EndLineStep(job.pointsShort and "some skill points could not be put back")
            if job.build.mastery then Problem("choose your Class Mastery passives again") end
        end
    end
end

---------------------------------------------------------------- skills

-- Returns the skill, or nil, the name of its skill line, and whether that line is active.
local function FindSkill(saved, isCompanion)
    if isCompanion then
        local skill = COMPANION_SKILLS_DATA_MANAGER:GetSkillDataByAbilityId(saved.id)
        if skill and skill:GetPointAllocator():IsPurchased() then return skill end
        return nil
    end
    local abilityId = saved.scribed and GetAbilityIdForCraftedAbilityId(saved.id) or saved.id
    local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
    local skill = progression and progression:GetSkillData()
    if not skill then return nil end
    local line = skill:GetSkillLineData()
    if not line:IsActive() then return nil, BSW.LineName(line), false end
    if skill:GetPointAllocator():IsPurchased() then return skill end
    return nil, BSW.LineName(line), true
end

local function SkillStep()
    if SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeBatchSave() then
        Problem("skills skipped, you are respeccing")
        return
    end
    local missing, inactive, unlearned = 0, {}, {}
    local first, last = GetAssignableAbilityBarStartAndEndSlots()
    for category, bar in pairs(job.build.bars) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(category)
        for slot = first, last do
            local saved = bar[slot]
            if saved and hotbar:GetExpectedSlotEditResult(slot) == HOT_BAR_RESULT_SUCCESS then
                if saved.id == 0 then
                    if not hotbar:GetSlotData(slot):IsEmpty() then hotbar:ClearSlot(slot) end
                else
                    local skill, line, isActive = FindSkill(saved, job.isCompanion)
                    if skill then
                        hotbar:AssignSkillToSlot(slot, skill)
                    elseif line and isActive then
                        unlearned[line] = (unlearned[line] or 0) + 1
                    elseif line then
                        if not inactive[line] then inactive[#inactive + 1] = line end
                        inactive[line] = true
                    else
                        missing = missing + 1
                    end
                end
            end
        end
    end
    if #inactive > 0 then
        local text = table.concat(inactive, " and ") .. " is not an active skill line"
        if not job.build.lines then text = text .. ". Set it up once, then save this build again" end
        Problem(text)
    end
    for line, count in pairs(unlearned) do Problem(count .. " skill(s) in " .. line .. " have no skill point") end
    if next(unlearned) and not job.isCompanion and not job.build.lines then
        Problem("set the build up once, then save it again")
    end
    if missing > 0 then Problem(missing .. " skill(s) not found") end
end

---------------------------------------------------------------- champion stars

local function StopStars() EVENT_MANAGER:UnregisterForUpdate(STARS) end

local function StarsMatch(stars)
    for slot, current in pairs(BSW.ReadChampionBar()) do
        if (stars[slot] or 0) ~= current then return false end
    end
    return true
end

-- Returns "done", "wait" or a problem.
local function TryStars(stars)
    if StarsMatch(stars) then return "done" end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return "wait" end
    if CHAMPION_PERKS_SCENE and CHAMPION_PERKS_SCENE:IsShowing() then return "wait" end
    -- "false": this only changes which stars are slotted. It never respecs points or costs gold.
    PrepareChampionPurchaseRequest(false)
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        local star = stars[slot] or 0
        if star ~= 0 and GetNumPointsSpentOnChampionSkill(star) == 0 then star = 0 end
        AddHotbarSlotToChampionPurchaseRequest(slot, star)
    end
    local result = GetExpectedResultForChampionPurchaseRequest()
    if result == CHAMPION_PURCHASE_SUCCESS then
        SendChampionPurchaseRequest()
        return "done"
    elseif result == CHAMPION_PURCHASE_CHAMPION_BAR_ON_COOLDOWN or result == CHAMPION_PURCHASE_IN_COMBAT then
        return "wait"
    end
    return GetString("SI_CHAMPIONPURCHASERESULT", result)
end

local function StarStep()
    StopStars()
    local stars = job.build.stars
    if not stars or not IsChampionSystemUnlocked() then return end
    local outcome = TryStars(stars)
    if outcome == "done" then return end
    if outcome ~= "wait" then
        Problem("champion stars: " .. outcome)
        return
    end
    job.starsLater = true
    local buildName, waited = job.build.name, 0
    EVENT_MANAGER:RegisterForUpdate(STARS, 1000, function()
        local later = TryStars(stars)
        if later == "done" then
            StopStars()
            BSW.Say(buildName .. ": champion stars set")
        elseif later ~= "wait" then
            StopStars()
            BSW.Say("Champion stars: " .. later, true)
        elseif not IsUnitInCombat("player") then
            waited = waited + 1000
            if waited > STAR_WAIT_MS then
                StopStars()
                BSW.Say(buildName .. ": champion stars could not be set", true)
            end
        end
    end)
end

---------------------------------------------------------------- quickslots and food

local function QuickslotStep()
    local category = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    for i, saved in pairs(job.build.quickslots or {}) do
        local current = BSW.ReadQuickslot(i)
        local same = current.type == saved.type
            and (saved.type == ACTION_TYPE_ITEM and current.key == saved.key
                or saved.type ~= ACTION_TYPE_ITEM and current.id == saved.id)
        if not same then
            if saved.type == ACTION_TYPE_NOTHING then
                CallSecureProtected("ClearSlot", i, category)
            elseif saved.type == ACTION_TYPE_ITEM then
                local bagSlot = FindByKey(saved.key, saved.id)
                if bagSlot then
                    CallSecureProtected("SelectSlotItem", BAG_BACKPACK, bagSlot, i, category)
                else
                    job.lost[#job.lost + 1] = saved.name or "quickslot item"
                end
            elseif saved.type ~= ACTION_TYPE_QUEST_ITEM then
                CallSecureProtected("SelectSlotSimpleAction", saved.type, saved.id, i, category)
            end
        end
    end
    if job.build.currentQuickslot then SetCurrentQuickslot(job.build.currentQuickslot) end
end

local FOOD_MIN_SECONDS = 20 * 60   -- food and drink buffs are long; this tells them from other effects
local FOOD_KEEP_SECONDS = 5 * 60   -- eat again when less than this is left

local function FoodActive(buffId)
    if not buffId then return false end
    for i = 1, GetNumBuffs("player") do
        local _, _, ending, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if abilityId == buffId then return ending - GetFrameTimeSeconds() > FOOD_KEEP_SECONDS end
    end
    return false
end

local function FoodStep()
    local food = job.build.food
    if not food or FoodActive(BSW.sv.foodBuffs[food.id]) then return end
    local bagSlot = FindByKey(food.key, food.id)
    if not bagSlot then
        job.lost[#job.lost + 1] = food.name
        return
    end
    -- Remember which buff this food gives, so the next swap does not waste one.
    EVENT_MANAGER:RegisterForEvent(FOOD, EVENT_EFFECT_CHANGED,
        function(_, change, _, _, _, beginTime, endTime, _, _, _, _, _, _, _, _, abilityId)
            if change ~= EFFECT_RESULT_FADED and endTime - beginTime >= FOOD_MIN_SECONDS then
                BSW.sv.foodBuffs[food.id] = abilityId
                EVENT_MANAGER:UnregisterForEvent(FOOD, EVENT_EFFECT_CHANGED)
            end
        end)
    EVENT_MANAGER:AddFilterForEvent(FOOD, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    zo_callLater(function() EVENT_MANAGER:UnregisterForEvent(FOOD, EVENT_EFFECT_CHANGED) end, 3000)
    if not CallSecureProtected("UseItem", BAG_BACKPACK, bagSlot) then Problem("could not eat " .. food.name) end
end

---------------------------------------------------------------- the job

local function Finish()
    local text = job.build.name .. " ready"
    local problems = job.problems
    if job.bagFull and #job.lost > 0 then problems[#problems + 1] = "backpack is full" end
    if #job.lost > 0 then
        local shown = job.lost[1]
        if #job.lost > 1 then shown = shown .. " and " .. (#job.lost - 1) .. " more" end
        problems[#problems + 1] = "missing " .. shown
    end
    local starsLater = job.starsLater
    StopJob()
    if #problems > 0 then
        BSW.Say(text .. ", but " .. table.concat(problems, "; "), true)
    elseif starsLater then
        BSW.Say(text .. ". Champion stars follow when their cooldown ends.")
    else
        BSW.Say(text)
    end
end

local function InCompanionMenu()
    return GetInteractionType() == INTERACTION_COMPANION_MENU
end

local function Tick()
    if not job then return StopJob() end
    if job.resumeAt and Now() < job.resumeAt then return end

    if job.isCompanion then
        if BSW.CompanionId() ~= job.build.companionId then return StopJob() end
        if not InCompanionMenu() then
            pendingCompanion = job.build
            StopJob()
            BSW.Say("Talk to your companion again to finish the swap")
            return
        end
    end
    if job.respec then return RespecStep() end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then
        if not job.toldWaiting then
            job.toldWaiting = true
            BSW.Say(job.build.name .. " will go on after combat")
        end
        return
    end
    if IsBlockActive() then return end

    local sv = BSW.sv
    -- First, because the cast needs you to stand still.
    if sv.skills and sv.lines and job.build.lines and not job.linesDone then return StartRespec() end
    if sv.gear and not job.gearDone then
        job.gearSince = job.gearSince or Now()
        if GearStep() then
            job.gearDone = true
        elseif Now() - job.gearSince > 12000 then
            job.gearDone = true
            Problem("some gear did not change")
        end
        return
    end
    if sv.gear and not job.isCompanion then PoisonStep() end
    if sv.skills then SkillStep() end
    if not job.isCompanion then
        if sv.quickslots then QuickslotStep() end
        if sv.champion then StarStep() end
        if sv.food then FoodStep() end
    end
    Finish()
end

local function StartJob(build, isCompanion)
    StopJob()
    if not isCompanion then StopStars() end
    job = {
        build = build,
        isCompanion = isCompanion,
        wornBag = isCompanion and BAG_COMPANION_WORN or BAG_WORN,
        gearSlots = isCompanion and BSW.COMPANION_GEAR or BSW.PLAYER_GEAR,
        asked = {}, tries = {}, unseen = {}, skipped = {}, lost = {}, problems = {},
    }
    EVENT_MANAGER:RegisterForUpdate(JOB, TICK_MS, Tick)
end

function BSW.Equip(kind, slot)
    local build = BSW.GetBuild(kind, slot)
    if not build then return end
    if job and job.respec then
        BSW.Say("Still changing skill lines", true)
        return
    end
    if kind == "player" then
        if IsPlayerInWerewolfForm() then
            BSW.Say("Leave werewolf form first", true)
            return
        end
        StartJob(build, false)
    elseif InCompanionMenu() then
        pendingCompanion = nil
        StartJob(build, true)
    else
        -- The game only lets companion gear and skills change while you are talking to them.
        pendingCompanion = build
        BSW.Say("Talk to your companion to put on " .. build.name)
    end
end

function BSW.InitSwap()
    EVENT_MANAGER:RegisterForEvent(BSW.name .. "Companion", EVENT_OPEN_COMPANION_MENU, function()
        local build = pendingCompanion
        pendingCompanion = nil
        if build and build.companionId == BSW.CompanionId() then StartJob(build, true) end
    end)
end
