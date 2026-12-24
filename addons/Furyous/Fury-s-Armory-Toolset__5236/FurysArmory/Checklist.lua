-- Fury's Armory Toolset: the load checklist (2026.12.15.19, Albert: "you choose your variation and a check
-- list pops up with the steps needed filled in").
--   Every load opens it. One line per step in the order they happen: Armory, Curse, Mundus,
--   Champion points, Skills and bars, Gear, Attributes. Steps already done tick themselves; the
--   step to do (or the one running) is lit up with how to do it and, while the game makes you
--   wait, a countdown. With the right base the load starts at once; otherwise it starts by itself
--   as soon as the base ticks. It is its own small window, so it stays up at the armory station.
--   Closes 3 seconds after everything ticks; if something could not be done it stays open.
local A = FurysArmory
local T = function() return A.Theme end
local built, win, targetId
local started, finished, lastNotes, closeAt
local rows = {}
local nowBtn, travelBtn, bankerBtn, listBtn, newBaseBtn, craftBtn, cancelCraftBtn
local fixAsked = {}  -- 2026.12.21.30: the variation whose wrong enchants were asked about this session
local craftedFor   -- 2026.12.21.21: the variation whose missing crafted pieces were queued this session
-- 2026.12.21.05: declared up here, so the Missing gear list button reads it (it read a nil global)
local st, lastLook, lastSigns, lastSignsAt = nil, 0, nil, 0
-- 2026.12.17.05 (Albert: "when it gets to that step on the checklist, I want the store brought up
-- to the cure"): the Crown Store opens once per load, searched for the cure. Addons can't buy or
-- claim there: you press the button yourself.
local storeBtn, cureShown, scribeOffered
-- 2026.12.17.18 (Albert: "the store kills the checklist window"): the Crown Store is its own
-- screen; the checklist waits while it is up and comes back when it closes
local open = false
local startGear   -- the gear you had on when the checklist opened (2026.12.18.07)
local backSkipBtn
local function InStore() return SCENE_MANAGER:IsShowing("market") end
-- 2026.12.17.08 (Albert: "check for armory assistant ... an option to auto summon it and put a
-- button to summon it on that part of the checklist like banker")
local helperBtn, helperCalled
local bankerWait = false                     -- 2026.12.20.05: a recheck is already set
local bankerCalled, bankerTries = false, 0   -- 2026.12.19.03 (Albert: "let's get it to auto summon the banker too")

-- Your armory assistant (an assistant collectible that names the armory), or nil.
-- 2026.12.21.48: by id first, so it is found in every game language (the name only says "armory"
-- in English); the name check stays for assistants newer than this list.
local ARMORY_HELPERS = { 9745, 10618, 11876, 13518 }   -- Ghrasharog, Zuqoth, Drinweth, Voko
function A.ArmoryHelperOwned()
    for _, id in ipairs(ARMORY_HELPERS) do
        if IsCollectibleUnlocked(id) then return id end
    end
    for i = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT) do
        local id = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT, i)
        if IsCollectibleUnlocked(id) then
            local text = zo_strlower(GetCollectibleName(id) .. " " .. GetCollectibleDescription(id))
            if text:find("armory", 1, true) or text:find("armoury", 1, true) then return id end
        end
    end
end

-- 2026.12.18.06 (Albert: "will need a check to see if it is blocked, like in a house or in a
-- scored trial"): the game's own block reason, or nil when the assistant can be called here.
function A.AssistantBlocked(id)
    local reason = GetCollectibleBlockReason(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
    if reason ~= COLLECTIBLE_USAGE_BLOCK_REASON_NOT_BLOCKED then
        return zo_strformat(GetString("SI_COLLECTIBLEUSAGEBLOCKREASON", reason))
    end
end

-- Calls an assistant. quiet: say nothing when it is blocked (the auto summon tries again later).
-- Returns true when it was called or is already out.
function A.CallAssistant(id, quiet)
    if GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT, GAMEPLAY_ACTOR_CATEGORY_PLAYER) == id then return true end
    -- 2026.12.19.04 (Albert: "that collectable isn't ready yet" when the banker came right after
    -- the armory assistant): assistants share a short cooldown the block reason doesn't show, so
    -- wait it out and look again then
    local remaining = GetCollectibleCooldownAndDuration(id)
    if remaining and remaining > 0 then
        if quiet then
            zo_callLater(function() A.RefreshChecklist(true) end, remaining + 250)
        else
            PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(zo_strformat(GetString(SI_FURYSARMORY_YOUR_ASSISTANT_ISN_T_READY_YET), zo_ceil(remaining / 1000)), "bad")
        end
        return false
    end
    local why = A.AssistantBlocked(id)
    if why then
        if not quiet then PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(zo_strformat(GetString(SI_FURYSARMORY_CANT_CALL_YOUR_ASSISTANT_HERE), tostring(why)), "bad") end
        return false
    end
    UseCollectible(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
    return true
end

local function SummonHelper(quiet)
    local id = A.ArmoryHelperOwned()
    if not id then return false end
    return A.CallAssistant(id, quiet)
end
local CURE_SEARCH = GetString(SI_FURYSARMORY_VAMPIRE_WEREWOLF_CURE)   -- 2026.12.17.06 (Albert): the product's own name
-- 2026.12.17.04 (Albert: "add an option on the checklist to bypass things ... by default try to
-- use everything as was originally saved"): steps you skip for this load. base = Armory, Curse
-- and Mundus together (it loads on the base you are on). Skills can't be skipped.
local skip = {}
local skipBtns = {}
local SKIPPABLE = { armory = "base", champion = "champion", gear = "gear", attributes = "attributes", role = "role" }
local gearCount, gearBar, gearFill
local BAR_W = 110
local POLL = A.name .. "Checklist"
local CHECKED = "EsoUI/Art/Buttons/checkbox_checked.dds"
local UNCHECKED = "EsoUI/Art/Buttons/checkbox_unchecked.dds"
local ROW_TOP, ROW_H, WIDTH = 82, 58, 560
-- 2026.12.17.09 (Albert: "formatting issues"): the rows stack to fit their text (Layout), and the
-- buttons sit on the step's title line, measured from its box: RIGHT = the window's right edge
local ROW_GAP = 12
local RIGHT = WIDTH - 16 - 40
-- 2026.12.15.47: the full look (every skill, the bag, the bank) used to run every 2 seconds while
-- the window was open. Now it runs when a load step says so, when one of the cheap signs below
-- changes, and otherwise every 10 seconds as a safety net.
local CAPTURE_EVERY = 10
local GUILD_HALL_OWNER, GUILD_HALL_HOUSE = "@Furyous", 129   -- nUber Guild Hall
-- 2026.12.18.17 (Albert): visit the hall the way the game's own house link does. JumpToSpecificHouse
-- is for other people's houses; for your own the game uses RequestJumpToHouse. VisitHouse picks the right one.

local function Clean(text) return zo_strformat("<<1>>", text or "") end

local STEPS = {
    { key = "armory",     name = GetString(SI_ARMORY_TITLE) },
    { key = "curse",      name = GetString(SI_GAMEPAD_ARMORY_CURSE_HEADER) },
    { key = "mundus",     name = GetString(SI_STATS_MUNDUS_TITLE) },
    { key = "champion",   name = GetString(SI_FURYSARMORY_CHAMPION_POINTS_4) },
    { key = "skills",     name = GetString(SI_FURYSARMORY_SKILLS_AND_BARS) },
    { key = "scribe",     name = GetString(SI_SCRIBING_TITLE) },
    { key = "gear",       name = GetString(SI_LIBFURY_W_GEAR) },
    { key = "attributes", name = GetString(SI_STATS_ATTRIBUTES) },
    { key = "role",       name = GetString(SI_FURYSARMORY_ROLE_3) },
}

-- What each step shows: state = "done", "skip" (not needed) or "todo", and how to do it.
local function Evaluate(target, live)
    local st = {}
    -- 2026.12.17.04: a shared build waits for the base it was made on, like your own variations
    -- (Skip base loads it on the base you are on). Only one saved with no base goes on any base.
    local free = target.anyBase and target.curse == nil
    local slot = not free and A.ArmorySlotFor(target) or nil
    -- 2026.12.16.02 (SB6): a shared build goes on whatever base you are on
    local curseOk = free or live.curse == target.curse
    local stones = A.MundusText(target.mundus)
    local mundusOk = free or #(target.mundus or {}) == 0 or A.MundusText(live.mundus) == stones
    local baseOk = (curseOk and mundusOk) or skip.base == true
    st.baseOk = baseOk
    -- 2026.12.18.13: Clean base, no Clean slot, mundus wrong: a cursed slot with the mundus, then cure
    local mundusSlot = not free and not slot and not mundusOk and not baseOk and A.ArmoryMundusSlotFor(target) or nil

    -- armory: the first two slots are free, so the base lives there when it can
    if free then
        -- 2026.12.16.16 (AP1): the base it was made on, as a recommendation
        local made = target.curse ~= nil and A.ArmorySlotFor(target)
        st.armory = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_ANY_BASE_A_SHARED_BUILD_GOES_ON), tostring(A.BaseText(target)), tostring((made and (zo_strformat(GetString(SI_FURYSARMORY_ARMORY_BUILD_3), tostring(made.name))) or ""))) }
    elseif baseOk then
        st.armory = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_ON_ITS_BASE_2), tostring(A.BaseText(target))) }
        -- 2026.12.17.15: say so when the base holds more than curse and mundus
        local extra = slot and A.ArmoryExtrasText(slot)
        if extra then st.armory.how = st.armory.how .. " " .. extra end
        -- 2026.12.21.08 (Albert: "it shows that I am on it's base ... but I don't have that base in my
        -- game armory yet"): on the right curse and mundus, but no armory slot holds them, so the
        -- next load would cost a champion point respec. Offer to save it as a new base.
        if not slot and not free and skip.base ~= true and not target.anyBase and #(target.mundus or {}) > 0 then
            -- 2026.12.21.14 (Albert: "if there is no room for another base, don't offer to build it.
            -- just remind them to change their mundus"; "only slots with bases are protected"): an
            -- empty slot, or one holding a full build (with a confirm); every slot a base = reminder
            local newSlot, full, kind = A.NewBaseSlot()
            if newSlot then
                st.newBase = true
                local id = SI_FURYSARMORY_NEWBASE_STEP_ON
                if kind == "base" then id = SI_FURYSARMORY_NEWBASE_STEP_ON_BASE elseif full then id = SI_FURYSARMORY_NEWBASE_STEP_ON_FULL end
                local text = GetString(id)
                st.armory = { state = "todo", how = zo_strformat(text, A.BaseText(target), newSlot) }
            else
                st.armory.how = st.armory.how .. " " .. zo_strformat(GetString(SI_FURYSARMORY_NEWBASE_NO_ROOM), A.MundusText(target.mundus))
            end
        end
    elseif slot then
        st.armorySlot = slot.slot   -- 2026.12.17.02: for Auto load the base at the armory
        local extra = A.ArmoryExtrasText(slot)
        st.armory = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_AT_AN), slot.name, slot.slot)
            .. (extra and (" " .. extra) or GetString(SI_FURYSARMORY_IT_ALSO_GIVES_YOUR_CHAMPION_POINTS)) }
    elseif mundusSlot then
        st.armorySlot = mundusSlot.slot
        st.armory = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_LOAD_ARMORY_BUILD_SLOT_AT_AN_2), mundusSlot.name, mundusSlot.slot) }
    else
        st.armory = { state = "skip", how = GetString(SI_FURYSARMORY_NONE_OF_YOUR_ARMORY_BUILDS_HOLDS) }
        -- 2026.12.21.05: a slot that can take this base: offer to save it there
        local newSlot, full, kind = nil, false, nil
        if not target.anyBase and #(target.mundus or {}) > 0 then newSlot, full, kind = A.NewBaseSlot() end
        if newSlot then
            st.newBase = true
            local id = SI_FURYSARMORY_NEWBASE_STEP
            if kind == "base" then id = SI_FURYSARMORY_NEWBASE_STEP_BASE elseif full then id = SI_FURYSARMORY_NEWBASE_STEP_FULL end
            local text = GetString(id)
            st.armory = { state = "todo", how = zo_strformat(text, A.BaseText(target), newSlot) }
        end
    end

    -- curse: getting one from the armory is far easier than getting bitten again
    if mundusSlot then
        st.curse = { state = "todo", how = GetString(SI_FURYSARMORY_CLEAN_AFTER_THE_ARMORY_BUILD_THE) }
    elseif curseOk then
        st.curse = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_2), tostring(A.CurseName(live.curse))) }
        -- 2026.12.17.21 (Albert: it "did finish the rest of the work with the store open"): the
        -- load waits for the Crown Store to close, and says so
        if cureShown and not started and InStore() then
            st.curse.how = zo_strformat(GetString(SI_FURYSARMORY_CLOSE_THE_CROWN_STORE_ESC_OR_ALT), tostring(st.curse.how))
        end
    elseif slot then
        st.curse = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_COMES_WITH_THE_ARMORY_BUILD_2), tostring(A.CurseName(target.curse))) }
    elseif target.curse == CURSE_TYPE_NONE then
        st.cure = true
        st.curse = { state = "todo", how = GetString(SI_FURYSARMORY_CROWN_STORE_VAMPIRE_WEREWOLF_CURE_FREE) }
    else
        st.curse = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_NEEDS_SAVE_IT_IN_AN_ARMORY_BUILD), tostring(A.CurseName(target.curse))) }
    end

    -- mundus
    st.travel = false
    -- 2026.12.16.01/.02 (EH3, SB6): a build from ESO-Hub or another character names the mundus it
    -- was made with; a reminder only, never in the way of the load
    -- 2026.12.21.03: an import's base holds the build's mundus, so this reminder is only for one
    -- saved on another stone
    if target.hubMundus and not target.anyBase and A.MundusText(target.mundus) ~= A.MundusText(target.hubMundus)
        and A.MundusText(live.mundus) ~= A.MundusText(target.hubMundus) then
        st.mundus = { state = "skip", how = zo_strformat(GetString(SI_FURYSARMORY_THIS_BUILD_WAS_MADE_WITH_VISIT_THAT), tostring(A.MundusText(target.hubMundus))) }
    elseif free then
        st.mundus = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_ANY_BASE_YOU_HAVE_2), tostring(A.MundusText(live.mundus))) }
    elseif #(target.mundus or {}) == 0 then
        st.mundus = { state = "skip", how = GetString(SI_FURYSARMORY_SAVED_WITH_NO_MUNDUS) }
    elseif mundusOk then
        st.mundus = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_HAVE_3), tostring(stones)) }
    elseif slot or mundusSlot then
        st.mundus = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_COMES_WITH_THE_ARMORY_BUILD_2), tostring(stones)) }
    else
        st.mundus = { state = "todo", how = ((#target.mundus > 1) and zo_strformat(GetString(SI_FURYSARMORY_VISIT_THE_MUNDUS_STONES_MOST_GUILD_HALLS), tostring(stones)) or zo_strformat(GetString(SI_FURYSARMORY_VISIT_THE_MUNDUS_STONE_MOST_GUILD_HALLS), tostring(stones))) }
        st.travel = true
    end

    -- champion points
    -- 2026.12.16.16 (Albert, AP2-AP5): with the base right, a tree short of points because they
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
            -- 2026.12.17.02: auto load only a build saved with no points spent (that is what frees them)
            if slot and A.ArmoryCpSpent(slot.slot) == 0 then st.cpSlot = slot.slot end
            local where = slot and (zo_strformat(GetString(SI_FURYSARMORY_ARMORY_BUILD_SLOT), tostring(slot.name), tostring(slot.slot))) or GetString(SI_FURYSARMORY_YOUR_BASE)
            local zero = slot and A.ArmoryCpSpent(slot.slot) == 0
            lines[#lines + 1] = (((slot and not zero)) and zo_strformat(GetString(SI_FURYSARMORY_LOAD_AT_THE_ARMORY_FREE_TO_GET), tostring(where)) or zo_strformat(GetString(SI_FURYSARMORY_LOAD_AT_THE_ARMORY_FREE_TO_GET_2), tostring(where)))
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

    -- skills and bars: a respec only when it uses something you haven't bought
    local respec = A.NeedsRespec(target, live)
    if A.SkillsMatch(target, live) and A.BarsMatch(target, live) then
        st.skills = { state = "done", how = GetString(SI_FURYSARMORY_SKILLS_MORPHS_AND_BOTH_BARS_MATCH) }
    elseif respec then
        st.skills = { state = "todo", how = GetString(SI_FURYSARMORY_FREE_RESPEC_STARTS_BY_ITSELF_AFTERWARDS) }
    else
        st.skills = { state = "todo", how = GetString(SI_FURYSARMORY_BARS_ONLY_NO_RESPEC_INSTANT_EVERYTHING) }
    end

    -- 2026.12.17.16 (Albert: "check the skill point and the champion points first"): a respec
    -- gives exactly the variation's skills, so only a variation bigger than all your points is short
    if respec then
        local fit = A.SkillFit(target)
        if fit.short > 0 then
            st.skills.how = zo_strformat(GetString(SI_FURYSARMORY_NEEDS_ABOUT_SKILL_POINTS_YOU_HAVE), fit.need, fit.total)
        end
    end

    -- 2026.12.19.26 (Albert: "I loaded a build and then changed the scribed skill then I tried to
    -- reload it and nothing happened"): scribed skills whose scripts differ are a step of their own,
    -- so the checklist stays open until they are rescribed at an altar (Scribe.lua does it there)
    local needs = A.ScribeNeeds(target)
    if #needs == 0 then
        st.scribe = { state = "done", how = GetString(SI_FURYSARMORY_SCRIBE_STEP_OK) }
    else
        local can, cant = {}, {}
        for _, e in ipairs(needs) do
            if e.why then cant[#cant + 1] = e.name .. ": " .. e.why else can[#can + 1] = e.name .. " (" .. A.ScriptText(e.scripts) .. ")" end
        end
        if #can > 0 then
            st.scribe = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_SCRIBE_STEP_TODO), table.concat(can, "; "), A.ScribeCost(needs)) }
            st.scribeAltar = true
        else
            st.scribe = { state = "skip", byYou = true, how = table.concat(cant, "; ") }
        end
    end

    -- gear
    -- gear (2026.12.15.35: with Gear storage on, the bank and storage chests count too)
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
            st.gear = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_ON_WITH_A_NEAR_MATCH_ANOTHER_ENCHANT), table.concat(near, ", ")) }
        elseif open > 0 then
            st.gear = { state = "todo", how = ((open == 1) and zo_strformat(GetString(SI_FURYSARMORY_1_PIECE_COMES_OUT_OF_THE_BANK), back and (GetString(SI_FURYSARMORY_THE_LAST_VARIATION_S_GEAR_GOES)) or "") or zo_strformat(GetString(SI_FURYSARMORY_OUT_OF_THE_BANK_AND_GO_ON), (zo_strformat(GetString(SI_FURYSARMORY_PIECES_COME_2), tostring(open))), back and (GetString(SI_FURYSARMORY_THE_LAST_VARIATION_S_GEAR_GOES)) or "")) }
        elseif bank > 0 then
            st.gear = { state = "todo", how = ((bank == 1) and zo_strformat(GetString(SI_FURYSARMORY_1_PIECE_IS_IN_YOUR_BANK_OR), back and (GetString(SI_FURYSARMORY_AND_THE_GEAR_YOU_TAKE_OFF)) or "") or zo_strformat(GetString(SI_FURYSARMORY_IN_YOUR_BANK_OR_A_CHEST_OPEN), (zo_strformat(GetString(SI_FURYSARMORY_PIECES_ARE_2), tostring(bank))), back and (GetString(SI_FURYSARMORY_AND_THE_GEAR_YOU_TAKE_OFF)) or "")) }
            st.banker = not IsBankOpen() and A.BankerOwned() ~= nil
        elseif #missing > 0 then
            st.gear = { state = "todo", how = ((storage) and zo_strformat(GetString(SI_FURYSARMORY_NOT_FOUND_IN_YOUR_BAG_OR_BANK), table.concat(missing, ", ")) or zo_strformat(GetString(SI_FURYSARMORY_NOT_IN_YOUR_BAG_3), table.concat(missing, ", "))) }
        else
            st.gear = { state = "todo", how = GetString(SI_FURYSARMORY_GOES_ON_BY_ITSELF_WHILE_THE) }
        end
    end
    -- 2026.12.21.01 (Albert: a detailed list of gear that isn't found, to go and make it): a
    -- Missing gear list button; an imported build's slots with no piece at all hold the step
    st.gearList = nil
    if not skip.gear then
        local list, notFound = A.GearToMake(target)
        if #list > 0 then st.gearList = list end
        if notFound > 0 and target.hubGear and st.gear.state == "done" then
            local slots = {}
            for _, r in ipairs(list) do
                if r.missing then slots[#slots + 1] = A.SlotName(r.e) end
            end
            st.gear = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_GEAR_LIST_STEP), table.concat(slots, ", ")) }
        end
        -- 2026.12.21.17 (Albert: "no indication of how to build my missing gear"): how many of the
        -- missing pieces a Transmute Station can reconstruct
        local station = 0
        for _, r in ipairs(list) do if r.station then station = station + 1 end end
        if station > 0 then
            local add = station == 1 and GetString(SI_FURYSARMORY_GEAR_STEP_REBUILD_1) or zo_strformat(GetString(SI_FURYSARMORY_GEAR_STEP_REBUILD_N), station)
            if not A.TransmuteOn() then add = add .. " " .. GetString(SI_FURYSARMORY_GEAR_HOW_TURN_ON) end
            st.gear.how = st.gear.how .. " " .. add
        end
        -- 2026.12.21.21 (Albert: "I still want to build missing crafted sets"): pieces of crafted
        -- sets can be queued for crafting
        st.craftN = A.CraftableCount(list)
        if st.craftN > 0 and craftedFor ~= targetId then
            local add = st.craftN == 1 and GetString(SI_FURYSARMORY_GEAR_STEP_CRAFT_1) or zo_strformat(GetString(SI_FURYSARMORY_GEAR_STEP_CRAFT_N), st.craftN)
            st.gear.how = st.gear.how .. " " .. add
        end
    end
    -- 2026.12.18.07 (Albert: "do stop the process and offer a Open your bank or a skip option for
    -- putting stuff back"): after the load, gear you took off that waits for the bank holds the
    -- Gear step until it is in the bank or skipped
    if finished and st.gear.state == "done" and A.StorageOn() and A.Storage().putBack then
        local n = A.BackWaiting()
        if n > 0 then
            st.gear = { state = "todo", how = ((n == 1) and GetString(SI_FURYSARMORY_1_PIECE_YOU_TOOK_OFF_GOES_BACK) or zo_strformat(GetString(SI_FURYSARMORY_YOU_TOOK_OFF_GO_BACK_INTO_YOUR), (zo_strformat(GetString(SI_FURYSARMORY_PIECES_5), tostring(n))))) }
            st.banker = not IsBankOpen() and A.BankerOwned() ~= nil
            st.putBack = true
        end
    end

    -- attributes
    local add, addAll = 0, true
    for i, attr in ipairs(A.ATTRS) do
        local d = ((target.attr or {})[i] or 0) - GetAttributeSpentPoints(attr)
        if d < 0 then addAll = false end
        add = add + zo_max(d, 0)
    end
    if target.noAttr then
        -- 2026.12.17.22: a build from Account Sync saved no attributes
        st.attributes = { state = "done", how = GetString(SI_FURYSARMORY_NOT_SAVED_IN_THIS_BUILD_YOURS) }
    elseif A.AttrKey(target) == A.AttrKey(live) then
        st.attributes = { state = "done", how = GetString(SI_FURYSARMORY_ATTRIBUTES_MATCH) }
    elseif addAll and add <= GetAttributeUnspentPoints() then
        -- 2026.12.17.12: only adding points is plain spending, no respec and no wait
        st.attributes = { state = "todo", how = GetString(SI_FURYSARMORY_SPENDS_YOUR_UNSPENT_POINTS_NO_RESPEC) }
    elseif respec then
        st.attributes = { state = "todo", how = GetString(SI_FURYSARMORY_FREE_RESPEC_ABOUT_7_SECONDS_AFTER) }
    else
        st.attributes = { state = "todo", how = GetString(SI_FURYSARMORY_FREE_RESPEC_STARTS_BY_ITSELF) }
    end

    -- role (2026.12.15.58)
    if not target.role then
        st.role = { state = "skip", how = GetString(SI_FURYSARMORY_NO_ROLE_SAVED_PICK_ONE_FOR) }
    elseif GetSelectedLFGRole() == target.role then
        st.role = { state = "done", how = zo_strformat(GetString(SI_FURYSARMORY_YOU_ARE_2), tostring(A.RoleName(target.role))) }
    elseif CanUpdateSelectedLFGRole() then
        st.role = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_SET_BY_ITSELF_AT_THE_END_2), tostring(A.RoleName(target.role))) }
    else
        st.role = { state = "todo", how = zo_strformat(GetString(SI_FURYSARMORY_THE_GAME_WONT_CHANGE_IT_RIGHT_NOW), tostring(A.RoleName(target.role))) }
    end

    -- 2026.12.17.04: what you skipped for this load
    if skip.base then
        for _, key in ipairs({ "armory", "curse", "mundus" }) do
            st[key] = { state = "skip", byYou = true, how = zo_strformat(GetString(SI_FURYSARMORY_SKIPPED_IT_LOADS_ON_THE_BASE_YOU), tostring(A.BaseText(live))) }
        end
        st.travel, st.armorySlot, st.cure = false, nil, false
    end
    for _, key in ipairs({ "champion", "gear", "attributes", "role" }) do
        if skip[key] then st[key] = { state = "skip", byYou = true, how = GetString(SI_FURYSARMORY_SKIPPED_LEFT_AS_YOU_HAVE_IT) } end
    end
    if skip.champion then st.cpWait, st.cpSlot = false, nil end
    if skip.gear then st.banker = false end
    return st
end

local function MakeRow(i, step)
    local y = ROW_TOP + (i - 1) * ROW_H
    local num = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistNum" .. i, win, CT_LABEL)
    num:SetFont(T().FONT_BODY)
    num:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)   -- moved next to its box by Layout
    num:SetText(i .. ".")
    local box = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistBox" .. i, win, CT_TEXTURE)
    box:SetDimensions(24, 24)
    box:SetAnchor(TOPLEFT, win, TOPLEFT, 40, y)
    local name = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistName" .. i, win, CT_LABEL)
    name:SetFont(T().FONT_BODY)
    name:SetAnchor(TOPLEFT, box, TOPRIGHT, 8, -2)
    name:SetText(step.name)
    local how = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistHow" .. i, win, CT_LABEL)
    how:SetFont(T().FONT_SMALL)
    how:SetAnchor(TOPLEFT, name, BOTTOMLEFT, 0, 0)
    how:SetWidth(WIDTH - 72 - 18)
    how:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    how:SetMaxLineCount(3)
    how:SetMouseEnabled(true)
    -- the whole text on hover, for long gear lists and star advice
    how:SetHandler("OnMouseEnter", function(self)
        if self:WasTruncated() then T().ShowTip(self, self:GetText()) end
    end)
    how:SetHandler("OnMouseExit", function() T().HideTip() end)
    rows[step.key] = { num = num, box = box, name = name, how = how, y = y }
    -- 2026.12.17.04: Skip (or Undo skip) for this load, until the load starts
    local what = SKIPPABLE[step.key]
    if what then
        local b = T().Button("FurysArmoryChecklistSkip" .. i, win, GetString(SI_FURYSARMORY_SKIP), function()
            if started or finished then return end
            skip[what] = not skip[what] or nil
            A.RefreshChecklist(true)
        end, what == "base"
            and (GetString(SI_FURYSARMORY_SKIPS_THE_BASE_ARMORY_CURSE_AND))
            or GetString(SI_FURYSARMORY_SKIPS_THIS_STEP_FOR_THIS_LOAD))
        b:SetWidth(what == "base" and 110 or 90)
        b:SetAnchor(TOPRIGHT, box, TOPLEFT, RIGHT, -4)
        skipBtns[what] = b
    end
end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryChecklist
    T().Window(win)
    -- 2026.12.15.39 (Albert: "make the armory checklist always on top"): the checklist leaves the
    -- order the Fury windows keep among themselves (the one clicked last in front) and sits above
    -- all of them.
    -- 2026.12.23.01 (full review A10): it sat on the top layer, so Fury's own pop-ups and the
    -- game's pop-ups (one layer lower since LibFury 2026.12.16.01) opened underneath it and
    -- their buttons were covered. It now stays on the layer of the Fury windows, in front of
    -- all of them, and every pop-up draws over it.
    win:SetHandler("OnEffectivelyShown", nil, "FuryOnTop")
    win:SetHandler("OnMouseDown", nil, "FuryOnTop")
    win:SetDrawTier(T().WINDOW_TIER)
    win:SetDrawLevel(1000)
    T().CloseTip(win:GetNamedChild("Close"))
    for i, step in ipairs(STEPS) do MakeRow(i, step) end
    -- 2026.12.17.18: back on screen when the Crown Store closes, if the load is still open
    local market = SCENE_MANAGER:GetScene("market")
    if market then
        market:RegisterCallback("StateChange", function(_, newState)
            if newState ~= SCENE_HIDDEN or not open then return end
            win:SetHidden(false)
            A.RefreshChecklist(true)
        end)
    end
    travelBtn = T().Button("FurysArmoryChecklistTravel", win, GetString(SI_FURYSARMORY_TRAVEL_TO_NUBER_GUILD_HALL), function()
        HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER)
    end, GetString(SI_FURYSARMORY_TRAVELS_TO_FURY_S_GUILD_HALL))
    travelBtn:SetWidth(220)
    travelBtn:SetAnchor(TOPRIGHT, rows.mundus.box, TOPLEFT, RIGHT, -4)
    travelBtn:SetHidden(true)
    -- 2026.12.15.35 (Gear storage): your banker assistant when gear waits in the bank, and how far
    -- a run of bank moves is ("3 of 5" with a bar) on the Gear row
    helperBtn = T().Button("FurysArmoryChecklistHelper", win, GetString(SI_FURYSARMORY_SUMMON_ARMORY_ASSISTANT), function() SummonHelper() end,
        GetString(SI_FURYSARMORY_CALLS_YOUR_ARMORY_ASSISTANT_TALK_TO))
    helperBtn:SetWidth(220)
    helperBtn:SetAnchor(TOPRIGHT, rows.armory.box, TOPLEFT, RIGHT - 110 - 8, -4)   -- left of Skip base
    helperBtn:SetHidden(true)
    newBaseBtn = T().Button("FurysArmoryChecklistNewBase", win, GetString(SI_FURYSARMORY_NEWBASE_BTN), function()
        local var = targetId and A.Var(targetId)
        if var then A.SetupOneBase(var.snap.curse, var.snap.mundus, targetId) end
    end, GetString(SI_FURYSARMORY_NEWBASE_TIP))
    newBaseBtn:SetWidth(220)
    newBaseBtn:SetAnchor(TOPRIGHT, rows.armory.box, TOPLEFT, RIGHT - 110 - 8, -4)   -- left of Skip base
    newBaseBtn:SetHidden(true)
    storeBtn = T().Button("FurysArmoryChecklistStore", win, GetString(SI_FURYSARMORY_OPEN_CROWN_STORE), function()
        ShowMarketAndSearch(CURE_SEARCH, MARKET_OPEN_OPERATION_DIRECT)
    end, GetString(SI_FURYSARMORY_OPENS_THE_CROWN_STORE_SEARCHED_FOR))
    storeBtn:SetWidth(180)
    storeBtn:SetAnchor(TOPRIGHT, rows.curse.box, TOPLEFT, RIGHT, -4)
    storeBtn:SetHidden(true)
    bankerBtn = T().Button("FurysArmoryChecklistBanker", win, GetString(SI_FURYSARMORY_SUMMON_BANKER_ASSISTANT), function() A.SummonBanker() end,
        GetString(SI_FURYSARMORY_CALLS_YOUR_BANKER_ASSISTANT_TALK_TO))
    bankerBtn:SetWidth(220)
    bankerBtn:SetAnchor(TOPRIGHT, rows.gear.box, TOPLEFT, RIGHT - 90 - 8, -4)   -- left of Skip
    bankerBtn:SetHidden(true)
    listBtn = T().Button("FurysArmoryChecklistGearList", win, GetString(SI_FURYSARMORY_GEAR_LIST_BTN), function()
        local var = targetId and A.Var(targetId)
        if not (var and st and st.gearList) then return end
        A.ShowCopyText(zo_strformat(GetString(SI_FURYSARMORY_GEAR_LIST_TITLE), tostring(var.name)), GetString(SI_FURYSARMORY_GEAR_LIST_HINT), A.GearToMakeText(st.gearList), true)
    end, GetString(SI_FURYSARMORY_GEAR_LIST_TIP))
    listBtn:SetWidth(180)
    listBtn:SetHidden(true)
    craftBtn = T().Button("FurysArmoryChecklistCraft", win, GetString(SI_FURYSARMORY_CRAFT_BTN), function()
        if not (st and st.gearList) or craftedFor == targetId then return end
        -- 2026.12.21.48: the quality is picked and the materials shown before anything is queued
        local askId = targetId
        A.CraftAsk(craftBtn, st.gearList, function(made)
            if (made or 0) > 0 then craftedFor = askId end
            A.RefreshChecklist(true)
        end)
    end, GetString(SI_FURYSARMORY_CRAFT_TIP))
    craftBtn:SetWidth(220)
    craftBtn:SetHidden(true)
    cancelCraftBtn = T().Button("FurysArmoryChecklistCraftCancel", win, GetString(SI_FURYSARMORY_CRAFT_CANCEL_BTN), function()
        A.CancelCrafting()
        craftedFor = nil
        A.RefreshChecklist(true)
    end, GetString(SI_FURYSARMORY_CRAFT_CANCEL_TIP))
    cancelCraftBtn:SetWidth(220)
    cancelCraftBtn:SetHidden(true)
    -- 2026.12.18.07: Skip for gear waiting to go back into the bank (after the load)
    backSkipBtn = T().Button("FurysArmoryChecklistBackSkip", win, GetString(SI_FURYSARMORY_SKIP), function()
        A.SkipBack()
        A.RefreshChecklist(true)
    end, GetString(SI_FURYSARMORY_LEAVES_THE_GEAR_YOU_TOOK_OFF))
    backSkipBtn:SetWidth(90)
    backSkipBtn:SetAnchor(TOPRIGHT, rows.gear.box, TOPLEFT, RIGHT, -4)
    backSkipBtn:SetHidden(true)
    gearCount = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistGearCount", win, CT_LABEL)
    gearCount:SetFont(T().FONT_BODY)
    gearCount:SetColor(T().WARN:UnpackRGBA())
    gearCount:SetAnchor(TOPRIGHT, rows.gear.box, TOPLEFT, RIGHT - 2, -2)
    gearBar = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistGearBar", win, CT_TEXTURE)
    gearBar:SetDimensions(BAR_W, 6)
    gearBar:SetColor(T().HOVER:UnpackRGBA())   -- 2026.12.19: theme color (was 211D44)
    gearBar:SetAnchor(RIGHT, gearCount, LEFT, -8, 0)
    gearFill = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistGearFill", win, CT_TEXTURE)
    gearFill:SetDimensions(0, 6)
    gearFill:SetColor(T().WARN:UnpackRGBA())
    gearFill:SetAnchor(LEFT, gearBar, LEFT, 0, 0)
    gearFill:SetDrawLevel(1)
    nowBtn = T().Button("FurysArmoryChecklistNow", win, GetString(SI_FURYSARMORY_LOAD_THE_REST_NOW), function()
        if targetId and not A.IsLoading() then
            A.Load(targetId, skip, startGear)
            started = A.IsLoading() or finished
        end
    end, GetString(SI_FURYSARMORY_LOADS_EVERYTHING_AFTER_THE_BASE_NOW))
    nowBtn:SetWidth(180)
    nowBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local stop = T().Button("FurysArmoryChecklistStop", win, GetString(SI_FURYSARMORY_CLOSE), function() A.HideChecklist() end,
        GetString(SI_FURYSARMORY_CLOSES_THE_CHECKLIST_A_LOAD_ALREADY))
    stop:SetWidth(110)
    stop:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    -- 2026.12.21.02 (Albert's screenshot: it covered the Gear title next to the banker button):
    -- the Missing gear list button sits on the bottom line, left of Close
    listBtn:SetAnchor(BOTTOMRIGHT, stop, BOTTOMLEFT, -8, 0)
    craftBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)   -- where Load the rest now sits; never both
    cancelCraftBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    T().SkinAll(win)
    local spot = A.SV().checklistSpot
    if spot then
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    end
end

function A.ChecklistMoved()
    if win then A.SV().checklistSpot = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()) } end
end

function A.ChecklistShowing(id)
    return built and id ~= nil and targetId == id and not win:IsHidden()
end


-- Cheap to read, and they change with everything the window waits for you to do by hand: the
-- curse, the mundus, an armory load (skill points), the bank opening, and gear going on.
local function Signs()
    local parts = { GetPlayerCurseType(), table.concat(A.LiveMundus(), ","), GetAvailableSkillPoints(), GetSelectedLFGRole(), tostring(IsBankOpen()), tostring(A.IsLoading()) }
    -- 2026.12.16.16: unspent champion points, so a free armory load ticks the step at once
    if IsChampionSystemUnlocked() then
        for d = 1, GetNumChampionDisciplines() do parts[#parts + 1] = GetNumUnspentChampionPoints(GetChampionDisciplineId(d)) end
    end
    for _, e in ipairs(A.GEAR) do
        parts[#parts + 1] = Id64ToString(GetItemUniqueId(BAG_WORN, e))
    end
    return table.concat(parts, "|")
end

-- 2026.12.17.09: each row starts below the text of the one above; the window fits the last row
local function Layout()
    local y = ROW_TOP
    for _, step in ipairs(STEPS) do
        local r = rows[step.key]
        r.box:ClearAnchors()
        r.box:SetAnchor(TOPLEFT, win, TOPLEFT, 40, y)
        r.num:ClearAnchors()
        r.num:SetAnchor(TOPRIGHT, r.box, TOPLEFT, -4, -2)
        local textH = r.how:GetText() ~= "" and r.how:GetTextHeight() or 0
        y = y + 24 + textH + ROW_GAP
    end
    win:SetHeight(y + 60)
end

-- Draws the rows from the last look plus the running load (countdown, notes).
local function Draw()
    local var = targetId and A.Var(targetId)
    if not var or not st then return end
    local load = A.LoadState()
    if load and load.id ~= targetId then load = nil end
    local notes = (load and load.notes) or lastNotes or {}
    local lit = false
    local all = true
    local gaps = finished and not load and {} or nil
    for _, step in ipairs(STEPS) do
        local r, s = rows[step.key], st[step.key]
        local state, how = s.state, s.how
        local running = load and load.step == step.key
        if running then
            state = "run"
            how = GetString(SI_FURYSARMORY_WORKING_ON_IT_NOW)
            if load.waitText and load.waitUntil then
                local left = zo_max(0, load.waitUntil - GetGameTimeMilliseconds())
                if left > 0 then how = zo_strformat(GetString(SI_FURYSARMORY_S), load.waitText, math.ceil(left / 1000)) end
            end
        end
        if notes[step.key] and #notes[step.key] > 0 then
            how = table.concat(notes[step.key], " ")
            if state == "done" then state = "todo" end
        end
        if state ~= "done" and state ~= "skip" then all = false end
        -- 2026.12.21.34 (Albert, Command Center A1): what is left after the load, for its tile
        if gaps and (state == "todo" or (state == "skip" and s.byYou))
           and not (step.key == "gear" and st.putBack and not (notes.gear and #notes.gear > 0)) then
            gaps[#gaps + 1] = { key = step.key, name = step.name, how = how, skipped = state == "skip" }
        end
        local isLit = false
        if not lit and (state == "run" or (state == "todo" and not load)) then isLit, lit = true, true end
        r.box:SetTexture(state == "done" and CHECKED or UNCHECKED)
        r.box:SetAlpha(state == "skip" and 0.35 or 1)
        r.how:SetText((state == "skip" and not s.byYou) and (zo_strformat(GetString(SI_FURYSARMORY_NOT_NEEDED_2), tostring(how))) or how)
        local color = state == "done" and T().GOOD or (isLit and T().WARN or (state == "skip" and T().MUTED or T().TEXT))
        r.name:SetColor(color:UnpackRGBA())
        r.num:SetColor(color:UnpackRGBA())
        r.how:SetColor((isLit and T().WARN or T().MUTED):UnpackRGBA())
    end
    if gaps then A.SetGaps(targetId, var.name, gaps) end
    travelBtn:SetHidden(not st.travel)
    storeBtn:SetHidden(not st.cure)
    helperBtn:SetHidden(not st.helper or started or finished)
    newBaseBtn:SetHidden(not st.newBase or A.IsLoading())   -- 2026.12.21.12: "started" stays true once a load finished, so it hid the button
    for what, b in pairs(skipBtns) do
        b:SetHidden(started or finished)
        b:SetText(skip[what] and (what == "base" and (GetString(SI_FURYSARMORY_UNDO_SKIP)) or GetString(SI_FURYSARMORY_UNDO)) or (what == "base" and (GetString(SI_FURYSARMORY_SKIP_BASE)) or GetString(SI_FURYSARMORY_SKIP)))
    end
    local progress = load and load.step == "gear" and load.progress
    bankerBtn:SetHidden(not st.banker or load ~= nil)
    listBtn:SetHidden(not st.gearList or load ~= nil)
    backSkipBtn:SetHidden(not st.putBack or load ~= nil)
    gearCount:SetHidden(not progress)
    gearBar:SetHidden(not progress)
    gearFill:SetHidden(not progress)
    if progress then
        gearCount:SetText(progress)
        gearFill:SetWidth(BAR_W * zo_clamp(load.progressAt, 0, 1))
    end
    -- 2026.12.21.30 (Albert: "never asked me to update my enchantments"): once the load is done,
    -- worn pieces with another enchant than the build wants get one question per variation
    if finished and not load and not fixAsked[targetId] and st.gear and st.gear.state == "done" then
        fixAsked[targetId] = true   -- looked at once per variation per session
        local fixes = A.EnchantFixes(var.snap)
        if #fixes > 0 then
            local ask = #fixes == 1 and GetString(SI_FURYSARMORY_ENCHANT_FIX_ASK_1) or zo_strformat(GetString(SI_FURYSARMORY_ENCHANT_FIX_ASK_N), #fixes)
            local askId = targetId   -- 2026.12.21.48: the variation the question names, whatever is open at the click
            T().Confirm(GetString(SI_FURYSARMORY_ENCHANT_FIX_TITLE), ask .. "\n\n" .. A.EnchantFixText(fixes), GetString(SI_FURYSARMORY_ENCHANT_FIX_YES), function()
                local v = A.Var(askId) if v then A.FixEnchants(A.EnchantFixes(v.snap)) end
            end)
        end
    end
    nowBtn:SetHidden((st.baseOk and not st.cpWait) or started)
    craftBtn:SetHidden(not st.gearList or load ~= nil or (st.craftN or 0) == 0 or craftedFor == targetId or not nowBtn:IsHidden())
    cancelCraftBtn:SetHidden(craftedFor ~= targetId or A.CraftPending() == 0 or not nowBtn:IsHidden())
    local title = win:GetNamedChild("Title")
    if finished then
        title:SetText(all and (zo_strformat(GetString(SI_FURYSARMORY_IS_ON_2), tostring(var.name))) or (zo_strformat(GetString(SI_FURYSARMORY_LOADED_2), tostring(var.name))))
    else
        title:SetText(zo_strformat(GetString(SI_FURYSARMORY_LOADING_3), tostring(var.name)))
    end
    Layout()
    return all
end

-- fast = look at what you have on right now (a load step just changed something)
function A.RefreshChecklist(fast)
    if not built or win:IsHidden() then return end
    local var = targetId and A.Var(targetId)
    if not var then A.HideChecklist() return end
    local now = GetFrameTimeSeconds()
    -- the signs are read once a second, the countdown and bar draw four times a second
    local signs = lastSigns
    if fast or not signs or now - lastSignsAt >= 1 then signs, lastSignsAt = Signs(), now end
    if fast or not st or signs ~= lastSigns or now - lastLook >= CAPTURE_EVERY then
        lastSigns = signs
        local live = A.Capture()
        st = Evaluate(A.VarSnap(var), live)
        lastLook = now
        -- 2026.12.17.08: the armory step waits on an armory build: your armory assistant can help
        st.helper = st.armory.state == "todo" and st.armorySlot ~= nil and A.ArmoryHelperOwned() ~= nil
        if st.helper and A.SV().autoHelper and not helperCalled and not started and not IsUnitInCombat("player") then
            -- blocked (a house, a scored trial): try again on a later look
            helperCalled = SummonHelper(true)
        end
        -- 2026.12.19.03: gear waits on the bank (taking it out or putting it back): call the banker
        -- assistant once each time the Gear step starts waiting, but not while the armory step still
        -- wants the armory assistant (only one assistant can be out)
        -- 2026.12.19.06 (Albert: stuck at "Summon banker assistant", no banker): right after the
        -- armory the game can turn the call down without a word, so look again 4 s later and call
        -- once more if the banker isn't out (up to 5 calls per wait)
        if not st.banker then
            bankerCalled, bankerTries = false, 0
        -- 2026.12.20.05 (Albert: "it always fails on the first attempt"): the first call went out
        -- while you still stood at the armory and while the look and skill styles were going back
        -- on, one collectible at a time; the game refuses an assistant then. Wait until you have
        -- stepped away and those are done.
        elseif A.SV().autoBanker and finished and not A.IsLoading() and not SCENE_MANAGER:IsShowing("skills") and not IsUnitInCombat("player")
            and (GetInteractionType() ~= INTERACTION_NONE or A.LookBusy() or A.StyleBusyElsewhere()) then
            -- look again in a second (the checklist itself only looks every few seconds)
            if not bankerWait then
                bankerWait = true
                zo_callLater(function() bankerWait = false A.RefreshChecklist(true) end, 1000)
            end
        elseif A.SV().autoBanker and finished and not A.IsLoading() and not SCENE_MANAGER:IsShowing("skills") and not IsUnitInCombat("player") then
            -- 2026.12.19.07 (Albert: "trying to exit Skills and Bars without submitting the changes"):
            -- only once the load is over, never while its skills wait in the Skills window
            local id = A.BankerOwned()
            local out = id and GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT, GAMEPLAY_ACTOR_CATEGORY_PLAYER) == id
            local nowMs = GetGameTimeMilliseconds()
            if id and not out and bankerTries < 5 and (not bankerCalled or nowMs - bankerCalled >= 4000) then
                if A.CallAssistant(id, true) then
                    bankerCalled, bankerTries = nowMs, bankerTries + 1
                    zo_callLater(function() A.RefreshChecklist(true) end, 4100)
                end
            end
        end
        -- 2026.12.19.26: already standing at a scribing altar once the load is done: offer it now
        if st.scribeAltar and finished and not scribeOffered and GetCraftingInteractionType() == CRAFTING_TYPE_SCRIBING then
            scribeOffered = true
            A.ScribeOffer()
        end
        -- 2026.12.17.05: the cure step is up: the store opens to it once
        if st.cure and not cureShown and not started and not IsUnitInCombat("player") then
            cureShown = true
            ShowMarketAndSearch(CURE_SEARCH, MARKET_OPEN_OPERATION_DIRECT)
        end
        win:GetNamedChild("Target"):SetText(zo_strformat(GetString(SI_FURYSARMORY_BASE_YOU_ARE_ON), tostring(A.BaseText(var.snap)), tostring(A.BaseText(live))))
        -- the load starts by itself once the base is right
        if st.baseOk and not st.cpWait and not started and not finished and not InStore() and not A.IsLoading() and not IsUnitInCombat("player") then
            A.Load(targetId, skip, startGear)
            started = A.IsLoading() or finished
            st = Evaluate(A.VarSnap(var), A.Capture())
        end
    end
    local all = Draw()
    if finished and all and not closeAt then
        closeAt = now + 3
    elseif not all then
        closeAt = nil
    end
    if closeAt and now >= closeAt and not InStore() then A.HideChecklist() end
end

local function Tick() A.RefreshChecklist(false) end

-- The load is over: tick what took, keep any notes on their steps.
function A.ChecklistFinished(j)
    finished, lastNotes = true, j.stepNotes
    A.RefreshChecklist(true)
end

-- Is the checklist waiting on the bank to put gear back for the variation you are on? (2026.12.18.07)
function A.ChecklistWantsBank()
    return open and finished and st ~= nil and st.putBack == true and targetId == A.Char().current
end

function A.HideChecklist()
    open = false
    EVENT_MANAGER:UnregisterForUpdate(POLL)
    closeAt = nil
    if win then win:SetHidden(true) end
    T().HideTip()
end

-- Opens the checklist for a saved variation; the load starts from here.
function A.ShowChecklist(id)
    local var = A.Var(id)
    if not var then return end
    Build()
    targetId, started, finished, lastNotes, closeAt, st = id, false, false, nil, nil, nil
    skip, cureShown, helperCalled, bankerCalled, bankerTries, open = {}, false, false, false, 0, true
    scribeOffered = false
    -- 2026.12.18.07 (Albert: Werewolf DPS gear set to Keep in Bank stayed in the bag after loading
    -- a tank on another base): the armory restore for the base swaps your gear before the load
    -- starts, so the gear you had on is read now, while it is still on.
    startGear = A.WornGear()
    -- 2026.12.19.22 (Albert: "having both the Armory toolkit main window and the checklist while
    -- trying to open things like the mundus and the armory is too much"): the checklist is the only
    -- Fury's Armory Toolset window left open
    A.HideWalkthrough()
    A.walkBack = nil   -- 2026.12.21.57: a load is starting; Start here stays away
    A.HideSetup()
    A.CloseWindowKeepMouse()
    A.HideBankSide()
    A.HideSetWindows()
    A.HideCopy()
    A.HideHubImport()
    win:SetHidden(false)
    A.RefreshChecklist(true)
    EVENT_MANAGER:UnregisterForUpdate(POLL)
    EVENT_MANAGER:RegisterForUpdate(POLL, 250, Tick)
end

------------------------------------------------------------------------------
-- 2026.12.17.02 (Albert: "you open the armory and the addon picks and loads the correct base",
-- "make that an option", "after the base loads, clear the confirmation popup from the game too"):
-- Auto load the base at the armory. Off until turned on; off means no callback and no event.
-- It acts only while a load waits on its base (the checklist's Armory step, or champion points
-- waiting on a free armory load) and loads the armory build the checklist names.
------------------------------------------------------------------------------
-- The armory build a waiting load wants, or nil.
function A.ArmoryWant()
    if not built or win:IsHidden() or started or finished or not st then return nil end
    if st.armory and st.armory.state == "todo" and st.armorySlot then return st.armorySlot end
    if st.cpWait and st.cpSlot then return st.cpSlot end
end

function A.AutoBaseOn() return A.IsOn() and A.SV().autoBase == true end

local autoSlot, autoTries
local AUTO_EVENT = A.name .. "AutoBase"
-- 2026.12.19.02 (Albert: "You are busy" on the first armory open, fine after closing and opening it
-- again): right as the armory first opens the game is still busy with the interaction, so the load
-- waits a moment, and a "busy" answer is tried again by itself (the game's failed pop-up is closed).
local AUTO_WAIT_MS, AUTO_RETRY_MS, AUTO_TRIES = 800, 1000, 4

local function AutoRestore()
    if not ARMORY_KEYBOARD_FRAGMENT:IsShowing() or IsUnitInCombat("player") then autoSlot = nil return end
    local slot = A.ArmoryWant()
    if not slot then autoSlot = nil return end
    if ZO_ARMORY_MANAGER:IsBuildOperationInProgress() then
        zo_callLater(AutoRestore, AUTO_RETRY_MS)
        return
    end
    autoTries = autoTries + 1
    if autoTries == 1 then
        local var = A.Var(targetId)
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOADING_ARMORY_BUILD_FOR), GetArmoryBuildName(slot), var and var.name or ""))
    end
    autoSlot = slot
    RestoreArmoryBuild(slot)
end

local function OnArmoryShown(_, newState)
    if newState ~= SCENE_FRAGMENT_SHOWN or autoSlot then return end
    if not A.ArmoryWant() then return end
    autoSlot, autoTries = A.ArmoryWant(), 0
    zo_callLater(AutoRestore, AUTO_WAIT_MS)
end

local function OnRestored(_, result, buildIndex)
    if buildIndex ~= autoSlot then return end
    if result == ARMORY_BUILD_RESTORE_RESULT_BUSY and autoTries < AUTO_TRIES then
        -- the game shows its "Equip failed" pop-up from the same event: close it and try again
        ZO_Dialogs_ReleaseDialog("ARMORY_BUILD_RESTORE_FAILED_DIALOG")
        zo_callLater(function() ZO_Dialogs_ReleaseDialog("ARMORY_BUILD_RESTORE_FAILED_DIALOG") end, 100)
        zo_callLater(AutoRestore, AUTO_RETRY_MS)
        return
    end
    autoSlot = nil
    if result == ARMORY_BUILD_RESTORE_RESULT_SUCCESS then
        -- the game's "Build Equipped" pop-up opens right after this event (or after another pop-up
        -- in the queue): close it once it is up, looking for up to 3 seconds
        local tries = 0
        local function Close()
            tries = tries + 1
            if not ZO_Dialogs_ReleaseDialog("ARMORY_BUILD_RESTORE_SUCCESS_DIALOG") and tries < 10 then zo_callLater(Close, 300) end
        end
        zo_callLater(Close, 300)
    end
end

local autoListening = false
function A.AutoBaseListen()
    local on = A.AutoBaseOn()
    if on == autoListening then return end
    autoListening = on
    if on then
        ARMORY_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnArmoryShown)
        EVENT_MANAGER:RegisterForEvent(AUTO_EVENT, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnRestored)
    else
        ARMORY_KEYBOARD_FRAGMENT:UnregisterCallback("StateChange", OnArmoryShown)
        EVENT_MANAGER:UnregisterForEvent(AUTO_EVENT, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
        autoSlot = nil
    end
end

------------------------------------------------------------------------------
-- 2026.12.21.34 (Albert, Command Center review A1): "Build not fully on". After a load, the steps
-- you skipped or that couldn't be done are kept per character (c.gaps) for the Command Center's
-- tile, until a later load of that build is complete, another build is loaded, or you dismiss it.
------------------------------------------------------------------------------
function A.StepName(key)
    for _, step in ipairs(STEPS) do
        if step.key == key then return step.name end
    end
    return key
end

-- list = { { key, name, how, skipped } }; an empty list clears what was kept for that build.
function A.SetGaps(id, name, list)
    if not id then return end
    local c = A.Char()
    if #list == 0 then
        if c.gaps and c.gaps.id == id then c.gaps = nil end
        return
    end
    local sign = {}
    for _, g in ipairs(list) do sign[#sign + 1] = g.key .. "=" .. tostring(g.how) end
    sign = table.concat(sign, "|")
    if c.gaps and c.gaps.id == id and c.gaps.sign == sign then return end
    c.gaps = { id = id, name = name, at = os.time(), steps = list, sign = sign }
end

-- What is left of the build you are on, or nil.
function A.Gaps()
    local c = A.Char()
    local g = c.gaps
    if not g or c.current ~= g.id or not A.Var(g.id) then return nil end
    return g
end

function A.ForgetGaps()
    A.Char().gaps = nil
end
