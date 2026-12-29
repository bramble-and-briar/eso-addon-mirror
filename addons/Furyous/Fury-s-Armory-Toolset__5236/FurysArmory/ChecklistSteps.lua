-- Fury's Armory Toolset: the load checklist's steps: what each one still needs, and how it says so. See Checklist.lua.

local A = FurysArmory
A.checklistInner = {}   -- what the checklist files share
local I = A.checklistInner

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- What each step shows: state = "done", "skip" (not needed) or "todo", and how to do it.
local function MissingSlotNames(list)
    local slots = {}
    for _, r in ipairs(list) do
        if r.missing then slots[#slots + 1] = A.SlotName(r.e) end
    end
    return slots
end

local function StepArmory(target, now, st, free, slot, baseOk, mundusSlot)
    -- armory: the first two slots are free, so the base lives there when it can
    if free then
        -- The base it was made on, as a recommendation
        local made = target.curse ~= nil and A.ArmorySlotFor(target)
        st.armory = { state = "done",
            how = zo_strformat(GetString(SI_FURYSARMORY_ANY_BASE_A_SHARED_BUILD_GOES_ON), tostring(A.BaseText(target)),
                tostring((made and (zo_strformat(GetString(SI_FURYSARMORY_ARMORY_BUILD_3), tostring(made.name))) or ""))) }
    elseif baseOk then
        st.armory = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_ON_ITS_BASE_2), tostring(A.BaseText(target))) }
        -- Say so when the base holds more than curse and mundus
        local extra = slot and A.ArmoryExtrasText(slot)
        if extra then st.armory.how = st.armory.how .. " " .. extra end
        -- On the right curse and mundus, but no armory slot holds them, so the next load would cost a
        -- champion point respec. Offer to save it as a new base.
        if not slot and not free and now.skip.base ~= true and not target.anyBase and #(target.mundus or {}) > 0 then
            -- An empty slot, or one holding a full build (with a confirm); every slot a base =
            -- reminder
            local newSlot, full, kind = A.NewBaseSlot()
            if newSlot then
                st.newBase = true
                local id = kind == "base" and SI_FURYSARMORY_NEWBASE_STEP_ON_BASE or full and SI_FURYSARMORY_NEWBASE_STEP_ON_FULL
                    or SI_FURYSARMORY_NEWBASE_STEP_ON
                local text = GetString(id)
                st.armory = { state = "todo", how = zo_strformat(text, A.BaseText(target), newSlot) }
            else
                st.armory.how = st.armory.how .. " " .. zo_strformat(GetString(SI_FURYSARMORY_NEWBASE_NO_ROOM), A.MundusText(target.mundus))
            end
        end
    elseif slot then
        st.armorySlot = slot.slot   -- for Auto load the base at the armory
        local extra = A.ArmoryExtrasText(slot)
        st.armory = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_AT_AN), slot.name, slot.slot)
            .. (extra and (" " .. extra) or GetString(SI_FURYSARMORY_IT_ALSO_GIVES_YOUR_CHAMPION_POINTS)) }
    elseif mundusSlot then
        st.armorySlot = mundusSlot.slot
        st.armory = { state = "todo",
            how = zo_strformat(GetString(SI_FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_AT_AN_2), mundusSlot.name, mundusSlot.slot) }
    else
        st.armory = { state = "skip", how = GetString(SI_FURYSARMORY_NONE_OF_YOUR_ARMORY_BUILDS_HOLDS) }
        -- A slot that can take this base: offer to save it there
        local newSlot, full, kind = nil, false, nil
        if not target.anyBase and #(target.mundus or {}) > 0 then newSlot, full, kind = A.NewBaseSlot() end
        if newSlot then
            st.newBase = true
            local id = SI_FURYSARMORY_NEWBASE_STEP
            if kind == "base" then
                id = SI_FURYSARMORY_NEWBASE_STEP_BASE
            elseif full then
                id = SI_FURYSARMORY_NEWBASE_STEP_FULL
            end
            local text = GetString(id)
            st.armory = { state = "todo", how = zo_strformat(text, A.BaseText(target), newSlot) }
        end
    end
end

local function StepCurse(target, live, now, st, slot, curseOk, mundusSlot)
    -- curse: getting one from the armory is far easier than getting bitten again
    if mundusSlot then
        st.curse = { state = "todo", how = GetString(SI_FURYSARMORY_CLEAN_AFTER_THE_ARMORY_BUILD_THE) }
    elseif curseOk then
        st.curse = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_2), tostring(A.CurseName(live.curse))) }
        -- The load waits for the Crown Store to close, and says so
        if now.cureShown and not now.started and I.InStore() then
            st.curse.how = zo_strformat(GetString(SI_FURYSARMORY_CLOSE_THE_CROWN_STORE_ESC_OR_ALT), tostring(st.curse.how))
        end
    elseif slot then
        st.curse = { state = "todo",
            how = zo_strformat(GetString(SI_FURYSARMORY_COMES_WITH_THE_ARMORY_BUILD_2), tostring(A.CurseName(target.curse))) }
    elseif target.curse == CURSE_TYPE_NONE then
        st.cure = true
        st.curse = { state = "todo", how = GetString(SI_FURYSARMORY_CROWN_STORE_VAMPIRE_WEREWOLF_CURE_FREE) }
    else
        st.curse = { state = "todo",
            how = zo_strformat(GetString(SI_FURYSARMORY_NEEDS_SAVE_IT_IN_AN_ARMORY_BUILD), tostring(A.CurseName(target.curse))) }
    end
end

-- The mundus stone.
local function StepMundus(target, live, st, free, slot, stones, mundusOk, mundusSlot)
    -- mundus
    st.travel = false
    -- A build from ESO-Hub or another character names the mundus it was made with: a reminder only,
    -- never in the way of the load, and only for a build saved on another stone.
    if target.hubMundus and not target.anyBase and A.MundusText(target.mundus) ~= A.MundusText(target.hubMundus)
        and A.MundusText(live.mundus) ~= A.MundusText(target.hubMundus) then
        st.mundus = { state = "skip",
            how = zo_strformat(GetString(SI_FURYSARMORY_THIS_BUILD_WAS_MADE_WITH_VISIT_THAT), tostring(A.MundusText(target.hubMundus))) }
    elseif free then
        st.mundus = { state = "done",
            how = zo_strformat(GetString(SI_FURYSARMORY_ANY_BASE_YOU_HAVE_2), tostring(A.MundusText(live.mundus))) }
    elseif #(target.mundus or {}) == 0 then
        st.mundus = { state = "skip", how = GetString(SI_FURYSARMORY_SAVED_WITH_NO_MUNDUS) }
    elseif mundusOk then
        st.mundus = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_HAVE_3), tostring(stones)) }
    elseif slot or mundusSlot then
        st.mundus = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_COMES_WITH_THE_ARMORY_BUILD_2), tostring(stones)) }
    else
        st.mundus = { state = "todo",
            how = ((#target.mundus > 1)
                and zo_strformat(GetString(SI_FURYSARMORY_VISIT_THE_MUNDUS_STONES_MOST_GUILD_HALLS), tostring(stones))
                or zo_strformat(GetString(SI_FURYSARMORY_VISIT_THE_MUNDUS_STONE_MOST_GUILD_HALLS), tostring(stones))) }
        st.travel = true
        if not A.HallHere() then
            st.mundus.how = st.mundus.how .. " " .. GetString(SI_FURYSARMORY_HALL_NA_ONLY)
        end
    end
end

-- Champion points.
local function StepChampion(target, live, st, baseOk)
    -- champion points
    -- With the base right, a tree short of points because they
    -- sit on stars this variation doesn't use waits for a free armory load (or Load the rest now)
    local cp = baseOk and A.CpCheck(target) or { short = false }
    st.cpWait = false
    if cp.short then
        local lines, slot = {}, A.ArmorySlotFor(target) or A.ArmorySlotFor(live)
        for _, t in ipairs(cp.trees) do
            if t.reset then
                lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_POINTS_ARE_ON_STARS_THIS_VARIATION), t.name, t.stuck)
            else
                lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_NEEDS_YOU_HAVE_IN_ALL_NOT), t.name, t.full, t.total)
            end
        end
        if cp.reset then
            st.cpWait = true
            -- Auto load only a build saved with no points spent (that is what frees them)
            if slot and A.ArmoryCpSpent(slot.slot) == 0 then st.cpSlot = slot.slot end
            local where = slot and (zo_strformat(GetString(SI_FURYSARMORY_ARMORY_BUILD_SLOT), tostring(slot.name), tostring(slot.slot)))
                or GetString(SI_FURYSARMORY_YOUR_BASE)
            local zero = slot and A.ArmoryCpSpent(slot.slot) == 0
            lines[#lines + 1] = (((slot and not zero))
                and zo_strformat(GetString(SI_FURYSARMORY_LOAD_AT_THE_ARMORY_FREE_TO_GET), tostring(where))
                or zo_strformat(GetString(SI_FURYSARMORY_LOAD_AT_THE_ARMORY_FREE_TO_GET_2), tostring(where)))
        end
        st.champion = { state = "todo", how = table.concat(lines, " ") }
    elseif not IsChampionSystemUnlocked() then
        st.champion = { state = "skip", how = GetString(SI_FURYSARMORY_NO_CHAMPION_POINTS_YET_NOTHING_TO) }
    elseif A.CpKey(target) == A.CpKey(live) and A.CpSpentOk(target) then
        st.champion = { state = "done", how = GetString(SI_FURYSARMORY_CHAMPION_POINTS_AND_BAR_MATCH) }
    else
        local need = A.StarsNeeded({ target })
        if #need.stars == 0 and A.CpSpentOk(target) then
            st.champion = { state = "todo", how = GetString(SI_FURYSARMORY_BAR_SWAP_FREE_EVERY_STAR_ON) }
        elseif #need.stars == 0 or need.fits then
            st.champion = { state = "todo", how = GetString(SI_FURYSARMORY_FREE_YOUR_UNSPENT_POINTS_GO_ON) }
        else
            st.champion = { state = "todo", how = A.StarsAdvice(need) }
        end
    end
end

local function StepSkills(target, live, st, respec)
    if A.SkillsMatch(target, live) and A.BarsMatch(target, live) then
        st.skills = { state = "done", how = GetString(SI_FURYSARMORY_SKILLS_MORPHS_AND_BOTH_BARS_MATCH) }
    elseif respec then
        st.skills = { state = "todo", how = GetString(SI_FURYSARMORY_FREE_RESPEC_STARTS_BY_ITSELF_AFTERWARDS) }
    else
        st.skills = { state = "todo", how = GetString(SI_FURYSARMORY_BARS_ONLY_NO_RESPEC_INSTANT_EVERYTHING) }
    end

    -- A respec gives exactly the variation's skills, so only a variation bigger than all your points
    -- is short
    if respec then
        local fit = A.SkillFit(target)
        if fit.short > 0 then
            st.skills.how = zo_strformat(GetString(SI_FURYSARMORY_NEEDS_ABOUT_SKILL_POINTS_YOU_HAVE), fit.need, fit.total)
        end
    end
end

local function StepScribe(target, st)
    -- Scribed skills whose scripts differ are a step of their own, so the checklist stays open until
    -- they are rescribed at an altar (Scribe.lua does it there)
    local needs = A.ScribeNeeds(target)
    if #needs == 0 then
        st.scribe = { state = "done", how = GetString(SI_FURYSARMORY_SCRIBE_STEP_OK) }
    else
        local can, cant = {}, {}
        for _, e in ipairs(needs) do
            if e.why then
                cant[#cant + 1] = e.name .. ": " .. e.why
            else
                can[#can + 1] = e.name .. " (" .. A.ScriptText(e.scripts) .. ")"
            end
        end
        if #can > 0 then
            st.scribe = { state = "todo",
                how = zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_STEP_TODO), table.concat(can, "; "), A.ScribeCost(needs)) }
            st.scribeAltar = true
        else
            st.scribe = { state = "skip", byYou = true, how = table.concat(cant, "; ") }
        end
    end
end

local function StepGear(target, live, st)
    -- gear gear (with Gear storage on, the bank and storage chests count too)
    st.banker = false
    if A.GearMatch(target, live) then
        st.gear = { state = "done", how = GetString(SI_FURYSARMORY_GEAR_MATCHES) }
    else
        local storage = A.StorageOn()
        local open, bank, near, missing, left = 0, 0, {}, {}, 0
        for _, p in ipairs(A.GearPlan(target)) do
            if p.src == "open" then open = open + 1
            elseif p.src == "bank" or p.src == "chest" then bank = bank + 1
            elseif p.src == "missing" then missing[#missing + 1] = Clean(GetItemLinkName(p.g.link))
            elseif p.src == "worn" and p.near then near[#near + 1] = Clean(GetItemLinkName(p.g.link)) end
            if p.src ~= "worn" then left = left + 1 end
        end
        local back = storage and A.Storage().putBack
        if left == 0 then
            st.gear = { state = "done",
                how = zo_strformat(GetString(SI_FURYSARMORY_ON_WITH_A_NEAR_MATCH_ANOTHER_ENCHANT), table.concat(near, ", ")) }
        elseif open > 0 then
            st.gear = { state = "todo",
                how = ((open == 1)
                    and zo_strformat(GetString(SI_FURYSARMORY_1_PIECE_COMES_OUT_OF_THE_BANK), back
                        and (GetString(SI_FURYSARMORY_THE_LAST_VARIATION_S_GEAR_GOES)) or "")
                    or zo_strformat(GetString(SI_FURYSARMORY_OUT_OF_THE_BANK_AND_GO_ON),
                        (zo_strformat(GetString(SI_FURYSARMORY_PIECES_COME_2), tostring(open))), back
                        and (GetString(SI_FURYSARMORY_THE_LAST_VARIATION_S_GEAR_GOES)) or "")) }
        elseif bank > 0 then
            st.gear = { state = "todo",
                how = ((bank == 1)
                    and zo_strformat(GetString(SI_FURYSARMORY_1_PIECE_IS_IN_YOUR_BANK_OR), back
                        and (GetString(SI_FURYSARMORY_AND_THE_GEAR_YOU_TAKE_OFF)) or "")
                    or zo_strformat(GetString(SI_FURYSARMORY_IN_YOUR_BANK_OR_A_CHEST_OPEN),
                        (zo_strformat(GetString(SI_FURYSARMORY_PIECES_ARE_2), tostring(bank))), back
                        and (GetString(SI_FURYSARMORY_AND_THE_GEAR_YOU_TAKE_OFF)) or "")) }
            st.banker = not IsBankOpen() and A.BankerOwned() ~= nil
        elseif #missing > 0 then
            st.gear = { state = "todo",
                how = ((storage) and zo_strformat(GetString(SI_FURYSARMORY_NOT_FOUND_IN_YOUR_BAG_OR_BANK), table.concat(missing, ", "))
                    or zo_strformat(GetString(SI_FURYSARMORY_NOT_IN_YOUR_BAG_3), table.concat(missing, ", "))) }
        else
            st.gear = { state = "todo", how = GetString(SI_FURYSARMORY_GOES_ON_BY_ITSELF_WHILE_THE) }
        end
    end
end

local function StepGearList(target, now, st)
    -- A
    -- Missing gear list button; an imported build's slots with no piece at all hold the step
    st.gearList = nil
    if not now.skip.gear then
        local list, notFound = A.GearToMake(target)
        if #list > 0 then st.gearList = list end
        if notFound > 0 and target.hubGear and st.gear.state == "done" then
            local slots = MissingSlotNames(list)
            st.gear = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_GEAR_LIST_STEP), table.concat(slots, ", ")) }
        end
        -- How many of the missing pieces a Transmute Station can reconstruct
        local station = 0
        for _, r in ipairs(list) do if r.station then station = station + 1 end end
        if station > 0 then
            local add = station == 1 and GetString(SI_FURYSARMORY_GEAR_STEP_REBUILD_1)
                or zo_strformat(GetString(SI_FURYSARMORY_GEAR_STEP_REBUILD_N), station)
            if not A.TransmuteOn() then add = add .. " " .. GetString(SI_FURYSARMORY_GEAR_HOW_TURN_ON) end
            st.gear.how = st.gear.how .. " " .. add
        end
        -- Pieces of crafted sets can be queued for crafting
        st.craftN = A.CraftableCount(list)
        if st.craftN > 0 and not now.crafted then
            local add = st.craftN == 1 and GetString(SI_FURYSARMORY_GEAR_STEP_CRAFT_1)
                or zo_strformat(GetString(SI_FURYSARMORY_GEAR_STEP_CRAFT_N), st.craftN)
            st.gear.how = st.gear.how .. " " .. add
        end
    end
end

local function StepPutBack(now, st)
    -- After the load, gear you took off that waits for the bank holds the Gear step until it is in the
    -- bank or skipped
    if now.finished and st.gear.state == "done" and A.StorageOn() and A.Storage().putBack then
        local n = A.BackWaiting()
        if n > 0 then
            st.gear = { state = "todo",
                how = ((n == 1) and GetString(SI_FURYSARMORY_1_PIECE_YOU_TOOK_OFF_GOES_BACK)
                    or zo_strformat(GetString(SI_FURYSARMORY_YOU_TOOK_OFF_GO_BACK_INTO_YOUR),
                        (zo_strformat(GetString(SI_FURYSARMORY_PIECES_5), tostring(n))))) }
            st.banker = not IsBankOpen() and A.BankerOwned() ~= nil
            st.putBack = true
        end
    end
end

-- Attributes.
local function StepAttributes(target, live, st, respec)
    -- attributes
    local add, addAll = 0, true
    for i, attr in ipairs(A.ATTRS) do
        local d = ((target.attr or {})[i] or 0) - GetAttributeSpentPoints(attr)
        if d < 0 then addAll = false end
        add = add + zo_max(d, 0)
    end
    if target.noAttr then
        -- A build from Account Sync saved no attributes
        st.attributes = { state = "done", how = GetString(SI_FURYSARMORY_NOT_SAVED_IN_THIS_BUILD_YOURS) }
    elseif A.AttrKey(target) == A.AttrKey(live) then
        st.attributes = { state = "done", how = GetString(SI_FURYSARMORY_ATTRIBUTES_MATCH) }
    elseif addAll and add <= GetAttributeUnspentPoints() then
        -- Only adding points is plain spending, no respec and no wait
        st.attributes = { state = "todo", how = GetString(SI_FURYSARMORY_SPENDS_YOUR_UNSPENT_POINTS_NO_RESPEC) }
    elseif respec then
        st.attributes = { state = "todo", how = GetString(SI_FURYSARMORY_FREE_RESPEC_ABOUT_7_SECONDS_AFTER) }
    else
        st.attributes = { state = "todo", how = GetString(SI_FURYSARMORY_FREE_RESPEC_STARTS_BY_ITSELF) }
    end
end

-- The group role.
local function StepRole(target, st)
    -- role
    if not target.role then
        st.role = { state = "skip", how = GetString(SI_FURYSARMORY_NO_ROLE_SAVED_PICK_ONE_FOR) }
    elseif GetSelectedLFGRole() == target.role then
        st.role = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_2), tostring(A.RoleName(target.role))) }
    elseif CanUpdateSelectedLFGRole() then
        st.role = { state = "todo",
            how = zo_strformat(GetString(SI_FURYSARMORY_SET_BY_ITSELF_AT_THE_END_2), tostring(A.RoleName(target.role))) }
    else
        st.role = { state = "todo",
            how = zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_WONT_CHANGE_IT_RIGHT_NOW), tostring(A.RoleName(target.role))) }
    end
end

local function StepsSkipped(live, now, st)
    -- What you skipped for this load
    if now.skip.base then
        for _, key in ipairs({ "armory", "curse", "mundus" }) do
            st[key] = { state = "skip", byYou = true,
                how = zo_strformat(GetString(SI_FURYSARMORY_SKIPPED_IT_LOADS_ON_THE_BASE_YOU), tostring(A.BaseText(live))) }
        end
        st.travel, st.armorySlot, st.cure = false, nil, false
    end
    for _, key in ipairs({ "champion", "gear", "attributes", "role" }) do
        if now.skip[key] then
            st[key] = { state = "skip", byYou = true, how = GetString(SI_FURYSARMORY_SKIPPED_LEFT_AS_YOU_HAVE_IT) }
        end
    end
    if now.skip.champion then st.cpWait, st.cpSlot = false, nil end
    if now.skip.gear then st.banker = false end
end

local function Evaluate(target, live, now)
    local st = {}
    -- A shared build waits for the base it was made on, like your own variations (Skip base loads it
    -- on the base you are on). Only one saved with no base goes on any base.
    local free = target.anyBase and target.curse == nil
    local slot = not free and A.ArmorySlotFor(target) or nil
    -- A shared build goes on whatever base you are on
    local curseOk = free or live.curse == target.curse
    local stones = A.MundusText(target.mundus)
    local mundusOk = free or #(target.mundus or {}) == 0 or A.MundusText(live.mundus) == stones
    local baseOk = (curseOk and mundusOk) or now.skip.base == true
    st.baseOk = baseOk
    -- Clean base, no Clean slot, mundus wrong: a cursed slot with the mundus, then cure
    local mundusSlot = not free and not slot and not mundusOk and not baseOk and A.ArmoryMundusSlotFor(target) or nil
    StepArmory(target, now, st, free, slot, baseOk, mundusSlot)
    StepCurse(target, live, now, st, slot, curseOk, mundusSlot)
    StepMundus(target, live, st, free, slot, stones, mundusOk, mundusSlot)
    StepChampion(target, live, st, baseOk)

    -- skills and bars: a respec only when it uses something you haven't bought
    local respec = A.NeedsRespec(target, live)
    StepSkills(target, live, st, respec)
    StepScribe(target, st)
    StepGear(target, live, st)
    StepGearList(target, now, st)
    StepPutBack(now, st)
    StepAttributes(target, live, st, respec)
    StepRole(target, st)
    StepsSkipped(live, now, st)
    return st
end

I.Evaluate = Evaluate
