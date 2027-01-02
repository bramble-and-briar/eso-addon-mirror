-- Build Swap Wheel: putting a saved build on.
-- Gear moves take time to reach the server, so a swap is a short job that checks what is really
-- worn several times a second, asks for whatever is still wrong, and stops itself when finished.
local BSW = BuildSwapWheel

local TICK_MS = 50
local GEAR_MS = 150          -- time between looks at what is worn
local SHEATHE_MS = 800
local RETRY_MS = 1000        -- wait this long before asking for the same slot again
local MAX_TRIES = 4
local MAX_PER_TICK = 7
local NOT_FOUND_TICKS = 6    -- an item in transit can be invisible for a moment

local JOB = BSW.name .. "Job"
local FOOD = BSW.name .. "Food"
local RESPEC = BSW.name .. "Respec"
local STARS = BSW.name .. "Stars"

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

local IS_WEAPON = {
    [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true,
    [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true,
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

    -- Weapons swap more reliably when they are put away. Everything else need not wait for that.
    if not job.isCompanion and not job.weaponsFrom then
        for slot in pairs(needed) do
            if IS_WEAPON[slot] then
                job.weaponsFrom = Now()
                if not ArePlayerWeaponsSheathed() then
                    TogglePlayerWield()
                    job.weaponsFrom = Now() + SHEATHE_MS
                end
                break
            end
        end
    end
    local holdWeapons = job.weaponsFrom and Now() < job.weaponsFrom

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
            if holdWeapons and IS_WEAPON[slot] then
                -- wait until they are put away
            elseif mainSlot and needed[mainSlot] then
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
                    -- The game may refuse gear during the respec cast, so those tries do not count.
                    local tries = (job.tries[slot] or 0) + (job.respec == "casting" and 0 or 1)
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
local BUY_REPLY_MS = 2000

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

-- Every skill the build has a point in: a list of { skill, key }, where key is the morph or passive rank.
-- Skills in lines that are not active now are left out.
local function WantedSkills(build)
    local wanted, seen = {}, {}
    local function Add(skill, key, slotted)
        if skill and key and not seen[skill] and skill:GetSkillLineData():IsActive() then
            seen[skill] = true
            wanted[#wanted + 1] = { skill = skill, key = key, slotted = slotted }
        end
    end
    local function AddLine(id, skills)
        local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
        if line then
            for index, key in pairs(skills) do Add(line:GetSkillDataByIndex(index), key) end
        end
    end
    -- What is on the bars comes first, in case there are not enough points for everything. This also covers
    -- builds saved before version 0.1.4, which know their bars but not their other points.
    for _, bar in pairs(build.bars) do
        for _, saved in pairs(bar) do
            local progression = saved.id ~= 0 and not saved.scribed and SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(saved.id)
            if progression then Add(progression:GetSkillData(), progression:GetSkillProgressionKey(), true) end
        end
    end
    for id, saved in pairs(build.lines or {}) do AddLine(id, saved.skills) end
    for id, skills in pairs(build.points or {}) do AddLine(id, skills) end
    return wanted
end

-- How many points a skill still needs, and whether it has the other morph (only a respec can change that).
local function PointsFor(skill, key)
    if not skill:MeetsLinePurchaseRequirement() then return 0, false end
    local points = skill:GetPointAllocator()
    local isBought, current, need = points:IsPurchased(), points:GetSkillProgressionKey(), 0
    if skill:IsPassive() then
        local have, reachable = isBought and current or 0, 1
        while reachable < key and skill:GetRankData(reachable + 1):MeetsUnlockRequirement() do reachable = reachable + 1 end
        need = math.max(reachable - have, 0)
    else
        if not isBought then need = 1 end
        if key ~= MORPH_SLOT_BASE and skill:IsAtMorph() then
            if not isBought or current == MORPH_SLOT_BASE then
                need = need + 1
            elseif current ~= key then
                return 0, true
            end
        end
    end
    return need * skill:GetSkillPointCostMultiplier(), false
end

-- Returns the points still needed in total, the slotted skills whose morph must be changed (nil if none).
-- A different morph on a skill that is on neither bar does nothing, so that alone is not worth a respec.
-- The third result is the points needed by what has an effect: slotted skills and passives.
local function CountNeed(build)
    local need, remorphed, needNow = 0, nil, 0
    for _, entry in ipairs(WantedSkills(build)) do
        local points, remorph = PointsFor(entry.skill, entry.key)
        need = need + points
        if entry.slotted or entry.skill:IsPassive() then needNow = needNow + points end
        if remorph and entry.slotted then
            remorphed = remorphed or {}
            remorphed[#remorphed + 1] = entry
        end
    end
    return need, remorphed, needNow
end

local function Available() return SKILL_POINT_ALLOCATION_MANAGER:GetAvailableSkillPoints() end
local function Recount() SKILL_POINT_ALLOCATION_MANAGER:UpdateAvailableSkillPoints() end

-- Skills with points in them that the build did not have when it was saved. Crafting is never included.
local function UnusedSkills(build)
    local unused = {}
    if not build.points then return unused end   -- an older save, so there is no telling
    local wanted = {}
    for _, entry in ipairs(WantedSkills(build)) do wanted[entry.skill] = true end
    for _, passives in ipairs({ false, true }) do
        for _, line in ipairs(BSW.OtherLines()) do
            for index = 1, line:GetNumSkills() do
                local skill = line:GetSkillDataByIndex(index)
                if skill:IsPassive() == passives and not wanted[skill] and not skill:IsCraftedAbility()
                    and not skill:IsAutoGrant() and skill:IsPurchased() then
                    unused[#unused + 1] = skill
                end
            end
        end
    end
    return unused
end

local QUIET = true   -- no sound, and no automatic slotting, for each point

local function SpendPoints(build)
    for _, entry in ipairs(WantedSkills(build)) do
        local points, key = entry.skill:GetPointAllocator(), entry.key
        if not points:IsPurchased() and points:Purchase(QUIET) then Recount() end
        if points:IsPurchased() then
            if entry.skill:IsPassive() then
                while points:GetSkillProgressionKey() < key and points:IncreaseRank(QUIET) do Recount() end
            elseif key ~= MORPH_SLOT_BASE and points:GetSkillProgressionKey() ~= key and points:Morph(key, QUIET) then
                Recount()
            end
        end
    end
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
    local build = job.build
    if IsRespecOpen() then return EndLineStep() end
    local missing = build.lines and select(2, CompareLines(build.lines)) or {}
    local need, remorph, needNow = CountNeed(build)
    -- "shortOfPoints": a respec has already been tried for this save, and there still were not enough.
    local mustFree = needNow > Available() and not build.shortOfPoints and #UnusedSkills(build) > 0
    if not (#missing > 0 or remorph or mustFree) then
        if need > 0 and Available() > 0 then
            -- Spending free points needs no respec, so there is no cast.
            SpendPoints(build)
            job.respec = "buying"
            job.respecUntil = Now() + BUY_REPLY_MS
            job.needAfter = CountNeed(build)
            SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges()
            return
        end
        return EndLineStep()
    end
    if IsCurrentCampaignVengeanceRuleset() or IsRaidInProgress() then
        return EndLineStep("the game does not allow changing skill lines here")
    end
    if GetSkillRespecCost(SKILL_POINT_ALLOCATION_MODE_FULL) > 0 then
        return EndLineStep("changing skill lines would cost gold, so it was skipped")
    end
    EVENT_MANAGER:RegisterForEvent(RESPEC, EVENT_START_SKILL_RESPEC, function()
        if job and job.respec == "casting" then
            job.respec = "open"
            job.castMs = Now() - job.castFrom
        end
    end)
    EVENT_MANAGER:RegisterForEvent(RESPEC, EVENT_SKILL_RESPEC_RESULT, function(_, result)
        if job then job.respecResult = result end
    end)
    -- Shown in the settings, so it is clear which difference between two builds costs the time.
    local why = {}
    for _, id in ipairs(missing) do why[#why + 1] = build.lines[id].name .. " was not active" end
    for _, entry in ipairs(remorph or {}) do
        why[#why + 1] = zo_strformat("<<1>> had to become <<2>>", entry.skill:GetCurrentProgressionData():GetName(),
            entry.skill:GetProgressionData(entry.key):GetName())
    end
    if mustFree then why[#why + 1] = "there were too few free skill points" end
    job.castWhy = table.concat(why, ", ")
    job.respec = "casting"
    job.respecResult = nil
    job.castFrom = Now()
    job.respecUntil = Now() + RESPEC_CAST_TIME_MS + RESPEC_REPLY_MS
    BSW.Say("Changing skills, stand still: " .. job.castWhy)
    StartSkillRespecFromUI()
end

local function ApplyLines()
    local build = job.build
    if build.lines then
        local extra, missing = CompareLines(build.lines)
        for _, id in ipairs(missing) do
            local line = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
            if not line or not line:CanActivateForRespec() then
                LeaveRespec()
                return EndLineStep(build.lines[id].name .. " cannot be used on this character now")
            end
        end
        if #missing > 0 then
            SKILLS_DATA_MANAGER:DeactivateClassMasterySkillLinesForRespec()
            for _, line in ipairs(extra) do line:DeactivateForRespec(QUIET) end
            for _, id in ipairs(missing) do SKILLS_DATA_MANAGER:GetSkillLineDataById(id):ActivateForRespec() end
            job.linesChanged = true
        end
    end
    local need = CountNeed(build)
    if need > Available() then
        for _, skill in ipairs(UnusedSkills(build)) do
            if Available() >= need then break end
            if skill:GetPointAllocator():Clear(QUIET) then
                if not skill:IsPassive() then ACTION_BAR_ASSIGNMENT_MANAGER:ClearAllSlotsWithSkill(skill) end
                Recount()
            end
        end
    end
    SpendPoints(build)
    job.needAfter = CountNeed(build)
    job.respec = "sent"
    job.respecResult = nil
    job.respecUntil = Now() + RESPEC_REPLY_MS
    SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges()
end

-- The server's answer is only believed once the lines are active and their skills have arrived too.
local function HasArrived()
    local build = job.build
    if build.lines and #select(2, CompareLines(build.lines)) > 0 then return false end
    local need, remorph = CountNeed(build)
    return need <= job.needAfter and not remorph
end

-- One step of a respec that is under way.
local function RespecStep()
    if job.respec == "buying" then
        if HasArrived() or Now() > job.respecUntil then EndLineStep() end
        return
    end
    local result = job.respecResult
    if result and result ~= RESPEC_RESULT_SUCCESS then
        if job.respec == "casting" and result == RESPEC_RESULT_CAST_CANCELED and job.gearDuringCast and not job.recast then
            -- Changing gear may have broken the cast. Cast once more without it, and remember that if it was not movement.
            job.recast = true
            if not IsPlayerMoving() then BSW.sv.gearBreaksCast = true end
            job.respec, job.respecResult = nil, nil
            return
        end
        LeaveRespec()
        return EndLineStep("skills not changed: " .. GetString("SI_RESPECRESULT", result))
    end
    if Now() > job.respecUntil then
        LeaveRespec()
        return EndLineStep("the game did not change the skills")
    end
    if job.respec == "open" then
        if SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeAllowSkillLineRespec() then ApplyLines() end
    elseif job.respec == "sent" and result and not IsRespecOpen() then
        if SCENE_MANAGER:IsShowing("gamepad_skills_root") then SCENE_MANAGER:ShowBaseScene() end
        if HasArrived() then
            LeaveRespec()
            job.respecAt = Now()
            job.build.shortOfPoints = select(3, CountNeed(job.build)) > Available() or nil
            EndLineStep()
            if job.linesChanged and job.build.mastery then Problem("choose your Class Mastery passives again") end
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
-- Uses the same requests as the champion menu. Normally only slotted stars change, and free points are spent on
-- stars the build had points in. Points are only taken out of stars by a full redistribution, which costs gold, so
-- the player must turn that on. The spent total is compared before and after, and if it ever drops further than the
-- build asked for, star switching turns itself off.

local STAR_TICK_MS = 250
local STAR_WAIT_MS = 40000   -- the game allows champion bar changes every 30 s
local STAR_REPLY_MS = 5000
local STAR_AFTER_RESPEC_MS = 2000   -- never send the two kinds of change to the game close together
local WATCH_MS = 5000

local starJob

-- The Champion menu keeps its own copy of the points and does not notice changes made while it is closed, so it
-- would show the old points, and even offer to confirm them. This makes it read them again, as the game itself does
-- after an armory build.
local function RefreshChampionMenu()
    if CHAMPION_PERKS and CHAMPION_PERKS.ClearUnsavedChanges then CHAMPION_PERKS:ClearUnsavedChanges() end
end

function BSW.StarsPending() return starJob ~= nil end

local function StopStars()
    starJob = nil
    EVENT_MANAGER:UnregisterForUpdate(STARS)
end

-- "expected" is the spent total there should be at the end. It is lower than before only if the build itself has less spent.
local function WatchChampionPoints(before, expected)
    zo_callLater(function()
        local after = BSW.SpentChampionPoints()
        BSW.sv.championCheck = { before = before, after = after }
        if after < math.min(before, expected or before) then
            BSW.sv.championStars = false
            BSW.sv.championLost = BSW.sv.championBackup
            StopStars()
            BSW.Say(string.format("Spent champion points went from %d to %d. Star switching is now off. You can put them back in this add-on's settings.", before, after), true)
        end
    end, WATCH_MS)
end

-- Spends free champion points again the way they were before a switch lost them. Only ever adds points.
function BSW.RestoreChampionPoints()
    local lost, added = BSW.sv.championLost, 0
    if not lost then return end
    PrepareChampionPurchaseRequest(false)
    for star, points in pairs(lost) do
        if points > GetNumPointsSpentOnChampionSkill(star) then
            AddSkillToChampionPurchaseRequest(star, points)
            added = added + 1
        end
    end
    if added == 0 then
        BSW.sv.championLost = nil
        BSW.Say("Your champion points are already back")
        return
    end
    local result = GetExpectedResultForChampionPurchaseRequest()
    if result == CHAMPION_PURCHASE_SUCCESS then
        SendChampionPurchaseRequest()
        BSW.Say("Champion points sent. Check them in the Champion menu.")
    else
        BSW.Say("Champion points: " .. GetString("SI_CHAMPIONPURCHASERESULT", result), true)
    end
end

-- What has to change in the points: { [star] = points }, the total there will be, and whether anything must be taken out.
local function ComparePoints(saved)
    local changes, total, mustRefund = {}, 0, false
    for _, points in pairs(saved) do total = total + points end
    for tree = 1, GetNumChampionDisciplines() do
        local missing = 0
        for index = 1, GetNumChampionDisciplineSkills(tree) do
            local star = GetChampionSkillId(tree, index)
            local short = (saved[star] or 0) - GetNumPointsSpentOnChampionSkill(star)
            if short > 0 then
                changes[star] = saved[star]
                missing = missing + short
            end
        end
        if missing > GetNumUnspentChampionPoints(GetChampionDisciplineId(tree)) then mustRefund = true end
    end
    return changes, total, mustRefund
end

-- Compares the slotted stars with the saved ones. Their order within a tree makes no difference, so it is ignored.
-- "points" holds stars that are about to get points. Returns { [slot] = star to put there } and the names of the
-- saved stars that have no points in them.
local function CompareStars(saved, points)
    local current, changes, unspent = BSW.ReadChampionBar(), {}, {}
    local isSlotted, isWanted, open = {}, {}, {}
    for _, star in pairs(current) do isSlotted[star] = true end
    for _, star in pairs(saved) do isWanted[star] = star ~= 0 end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    -- Slots that may be filled, by tree: empty ones are used before stars the build does not have.
    for _, empty in ipairs({ true, false }) do
        for slot = first, last do
            local star = current[slot] or 0
            if (star == 0) == empty and not isWanted[star] then
                local tree = GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION)
                open[tree] = open[tree] or {}
                table.insert(open[tree], slot)
            end
        end
    end
    for slot = first, last do
        local star = saved[slot] or 0
        if star ~= 0 and not isSlotted[star] then
            if GetNumPointsSpentOnChampionSkill(star) == 0 and not (points and points[star]) then
                unspent[#unspent + 1] = zo_strformat("<<1>>", GetChampionSkillName(star))
            else
                local slots = open[GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION)]
                if slots and slots[1] then changes[table.remove(slots, 1)] = star end
            end
        end
    end
    return changes, unspent
end

-- Sends one request. Returns its expected result; nothing has been sent unless that is CHAMPION_PURCHASE_SUCCESS.
local function SendStars(isRespec, points, slots)
    PrepareChampionPurchaseRequest(isRespec)
    for star, amount in pairs(points) do AddSkillToChampionPurchaseRequest(star, amount) end
    for slot, star in pairs(slots) do AddHotbarSlotToChampionPurchaseRequest(slot, star) end
    local result = GetExpectedResultForChampionPurchaseRequest()
    if result == CHAMPION_PURCHASE_SUCCESS then SendChampionPurchaseRequest() end
    return result
end

local function MustWait(result)
    return result == CHAMPION_PURCHASE_CHAMPION_BAR_ON_COOLDOWN or result == CHAMPION_PURCHASE_IN_COMBAT
end

-- A full redistribution: every star gets exactly the points saved with the build, and the others get none.
-- Stars that lose their points leave the bar with them.
local function RedistributionFor(build)
    local points, slots = {}, {}
    local current = BSW.ReadChampionPoints()
    for star in pairs(current) do
        if not build.champion[star] then points[star] = 0 end
    end
    for star, amount in pairs(build.champion) do
        if current[star] ~= amount then points[star] = amount end
    end
    local isWanted = {}
    for _, star in pairs(build.stars) do isWanted[star] = true end
    for slot, star in pairs(BSW.ReadChampionBar()) do
        local wanted = build.stars[slot] or 0
        -- A slot saved empty is only emptied if its star loses its points or moves to another slot.
        local mustLeave = not build.champion[star] or isWanted[star]
        if wanted ~= star and (wanted ~= 0 or mustLeave) then slots[slot] = wanted end
    end
    return points, slots
end

-- One try. "this.paid" is set once gold may have been spent, so that it is never asked for twice in a switch.
-- Returns "done", "sent", "wait" or a problem.
local function TryStars(this)
    local build = this.build
    local points, total, mustRefund = {}, nil, false
    if build.champion then points, total, mustRefund = ComparePoints(build.champion) end
    local slots = CompareStars(build.stars, not mustRefund and points or nil)
    if not next(points) and not next(slots) then return "done" end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return "wait" end
    if CHAMPION_PERKS_SCENE and CHAMPION_PERKS_SCENE:IsShowing() then return "wait" end

    local before = BSW.SpentChampionPoints()
    local result
    if next(points) and not mustRefund then
        -- Free points are enough, as far as can be told: nothing is taken out and it costs nothing.
        result = SendStars(false, points, slots)
        if result == CHAMPION_PURCHASE_SUCCESS then
            WatchChampionPoints(before)
            return "sent"
        elseif MustWait(result) then
            return "wait"
        end
    end
    if next(points) and BSW.sv.championRespec and not this.paid then
        local cost = GetChampionRespecCost()
        if GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) < cost then
            return "redistributing champion points costs " .. cost .. " gold"
        end
        result = SendStars(true, RedistributionFor(build))
        if result == CHAMPION_PURCHASE_SUCCESS then
            this.paid = true
            WatchChampionPoints(before, total)
            return "sent"
        end
        return MustWait(result) and "wait" or GetString("SI_CHAMPIONPURCHASERESULT", result)
    end
    -- Only the stars that already have points in them.
    slots = CompareStars(build.stars)
    if not next(slots) then return this.paid and "the game did not redistribute the points" or "done" end
    result = SendStars(false, {}, slots)
    if result == CHAMPION_PURCHASE_SUCCESS then
        WatchChampionPoints(before)
        return "sent"
    end
    return MustWait(result) and "wait" or GetString("SI_CHAMPIONPURCHASERESULT", result)
end

-- What to tell the player about saved stars that will stay empty of points, if any.
local function StarProblem(build)
    local points, mustRefund = nil, false
    if build.champion then
        local _
        points, _, mustRefund = ComparePoints(build.champion)
        if mustRefund and BSW.sv.championRespec then return nil end
    end
    local _, unspent = CompareStars(build.stars, not mustRefund and points or nil)
    if #unspent == 0 then return nil end
    local text = "no champion points in " .. unspent[1]
    if #unspent > 1 then text = text .. " and " .. (#unspent - 1) .. " more" end
    if not mustRefund then return text .. ". Spend them once, then save this build again" end
    return text .. ". Redistributing them costs " .. GetChampionRespecCost() .. " gold and is off in the settings"
end

local function StarStep()
    local build = job.build
    if not build.stars or not IsChampionSystemUnlocked() then return end
    local problem = StarProblem(build)
    if problem then Problem(problem) end
    local this = { build = build, name = build.name, waited = 0, notBefore = job.respecAt and job.respecAt + STAR_AFTER_RESPEC_MS or 0 }
    local outcome = job.respecAt and "wait" or TryStars(this)
    if outcome == "done" then return end
    if outcome ~= "wait" and outcome ~= "sent" then
        Problem("champion stars: " .. outcome)
        return
    end
    this.later = outcome == "wait"
    this.wasSent = outcome == "sent"
    this.sentAt = this.wasSent and Now() or nil
    job.starsLater = this.later
    -- Stays until the stars are really slotted, and asks again if the game did not accept it.
    starJob = this
    EVENT_MANAGER:RegisterForUpdate(STARS, STAR_TICK_MS, function()
        if starJob ~= this then return StopStars() end
        if Now() < this.notBefore then return end
        local result = "wait"
        if this.sentAt and Now() - this.sentAt < STAR_REPLY_MS then
            -- Waiting for the answer: done as soon as everything asked for is there.
            local missing = build.champion and next((ComparePoints(build.champion)))
            if not missing and not next((CompareStars(build.stars))) then result = "done" end
        else
            result = TryStars(this)
            if result == "sent" then
                this.sentAt, this.wasSent = Now(), true
            end
        end
        if result == "done" then
            StopStars()
            RefreshChampionMenu()
            if this.wasSent then BSW.Say(this.name .. ": champion points set") end
        elseif result ~= "wait" and result ~= "sent" then
            StopStars()
            BSW.Say("Champion stars: " .. result, true)
        elseif not IsUnitInCombat("player") then
            this.waited = this.waited + STAR_TICK_MS
            if this.waited > STAR_WAIT_MS then
                StopStars()
                BSW.Say(this.name .. ": champion stars could not be set", true)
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
    BSW.sv.last = { total = Now() - job.startedAt, cast = job.castMs or 0, why = job.castWhy }
    local problems = job.problems
    if job.bagFull and #job.lost > 0 then problems[#problems + 1] = "backpack is full" end
    if #job.lost > 0 then
        local shown = job.lost[1]
        if #job.lost > 1 then shown = shown .. " and " .. (#job.lost - 1) .. " more" end
        problems[#problems + 1] = "missing " .. shown
    end
    local championBefore, starsLater = job.championBefore, job.starsLater
    StopJob()
    if #problems > 0 then
        BSW.Say(text .. ", but " .. table.concat(problems, "; "), true)
    elseif starsLater then
        BSW.Say(text .. ". Champion stars follow in a moment.")
    else
        BSW.Say(text)
    end
    if championBefore then WatchChampionPoints(championBefore) end
end

local function InCompanionMenu()
    return GetInteractionType() == INTERACTION_COMPANION_MENU
end

local function Tick()
    if not job then return StopJob() end
    if job.isCompanion then
        if BSW.CompanionId() ~= job.build.companionId then return StopJob() end
        if not InCompanionMenu() then
            pendingCompanion = job.build
            StopJob()
            BSW.Say("Talk to your companion again to finish the swap")
            return
        end
    end
    if job.respec then RespecStep() end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then
        if not job.toldWaiting then
            job.toldWaiting = true
            BSW.Say(job.build.name .. " will go on after combat")
        end
        return
    end
    if IsBlockActive() then return end

    local sv = BSW.sv
    -- The skill change goes first because the game's cast takes longest. Gear changes while it runs.
    if not job.isCompanion and sv.skills and sv.lines and not job.linesDone and not job.respec then StartRespec() end
    local holdGear = job.respec == "casting" and (sv.gearBreaksCast or job.recast)
    if sv.gear and not job.gearDone and not holdGear and Now() >= (job.gearNext or 0) then
        job.gearSince = job.gearSince or Now()
        job.gearNext = Now() + GEAR_MS
        local isCasting = job.respec == "casting"
        if GearStep() then
            job.gearDone = true
        elseif isCasting then
            job.gearDuringCast = true
        elseif Now() - job.gearSince > 15000 then
            job.gearDone = true
            Problem("some gear did not change")
        end
    end
    if job.respec or (sv.gear and not job.gearDone) then return end
    if sv.gear and not job.isCompanion then PoisonStep() end
    if sv.skills then SkillStep() end
    if not job.isCompanion then
        if sv.quickslots then QuickslotStep() end
        if sv.championStars then StarStep() end
        local mundus = BSW.ReadMundus()
        if sv.mundus and job.build.mundus and job.build.mundus ~= "" and job.build.mundus ~= mundus then
            Problem("this build was saved with " .. job.build.mundus .. " as its mundus stone")
        end
        if sv.food then FoodStep() end
    end
    Finish()
end

local function StartJob(build, isCompanion)
    StopJob()
    if not isCompanion then
        StopStars()
        if not BSW.sv.championLost then BSW.sv.championBackup = BSW.ReadChampionPoints() end
    end
    job = {
        build = build,
        isCompanion = isCompanion,
        startedAt = Now(),
        championBefore = not isCompanion and BSW.SpentChampionPoints() or nil,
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
    EVENT_MANAGER:RegisterForEvent(BSW.name .. "Champion", EVENT_CHAMPION_PURCHASE_RESULT, function()
        if starJob then RefreshChampionMenu() end
    end)
    EVENT_MANAGER:RegisterForEvent(BSW.name .. "Companion", EVENT_OPEN_COMPANION_MENU, function()
        local build = pendingCompanion
        pendingCompanion = nil
        if build and build.companionId == BSW.CompanionId() then StartJob(build, true) end
    end)
end
