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
local nowBtn, travelBtn, bankerBtn
-- 2026.12.17.05 (Albert: "when it gets to that step on the checklist, I want the store brought up
-- to the cure"): the Crown Store opens once per load, searched for the cure. Addons can't buy or
-- claim there: you press the button yourself.
local storeBtn, cureShown
-- 2026.12.17.18 (Albert: "the store kills the checklist window"): the Crown Store is its own
-- screen; the checklist waits while it is up and comes back when it closes
local open = false
local startGear   -- the gear you had on when the checklist opened (2026.12.18.07)
local backSkipBtn
local function InStore() return SCENE_MANAGER:IsShowing("market") end
-- 2026.12.17.08 (Albert: "check for armory assistant ... an option to auto summon it and put a
-- button to summon it on that part of the checklist like banker")
local helperBtn, helperCalled

-- Your armory assistant (an assistant collectible that names the armory), or nil.
function A.ArmoryHelperOwned()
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
    local why = A.AssistantBlocked(id)
    if why then
        if not quiet then ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, "Can't call your assistant here: " .. why) end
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
local CURE_SEARCH = "vampire/werewolf cure"   -- 2026.12.17.06 (Albert): the product's own name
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
    { key = "armory",     name = "Armory" },
    { key = "curse",      name = "Curse" },
    { key = "mundus",     name = "Mundus" },
    { key = "champion",   name = "Champion points" },
    { key = "skills",     name = "Skills and bars" },
    { key = "gear",       name = "Gear" },
    { key = "attributes", name = "Attributes" },
    { key = "role",       name = "Role" },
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
        st.armory = { state = "done", how = "Any base: a shared build goes on the base you are on. Recommended: "
            .. A.BaseText(target) .. (made and (" (armory build " .. made.name .. ")") or "") .. ", the base it was made on." }
    elseif baseOk then
        st.armory = { state = "done", how = "You are on its base: " .. A.BaseText(target) .. "." }
        -- 2026.12.17.15: say so when the base holds more than curse and mundus
        local extra = slot and A.ArmoryExtrasText(slot)
        if extra then st.armory.how = st.armory.how .. " " .. extra end
    elseif slot then
        st.armorySlot = slot.slot   -- 2026.12.17.02: for Auto load the base at the armory
        local extra = A.ArmoryExtrasText(slot)
        st.armory = { state = "todo", how = zo_strformat("Load armory build <<1>> (slot <<2>>) at an armory station or your armory assistant. It sets curse and mundus in one go.", slot.name, slot.slot)
            .. (extra and (" " .. extra) or " It also gives your champion points back unspent, so this variation gets its stars for free.") }
    elseif mundusSlot then
        st.armorySlot = mundusSlot.slot
        st.armory = { state = "todo", how = zo_strformat("Load armory build <<1>> (slot <<2>>) at an armory station or your armory assistant for its mundus. The free Crown Store cure then takes the curse off.", mundusSlot.name, mundusSlot.slot) }
    else
        st.armory = { state = "skip", how = "None of your armory builds holds this base. Bases shows which one to save it in; for now, curse and mundus below." }
    end

    -- curse: getting one from the armory is far easier than getting bitten again
    if mundusSlot then
        st.curse = { state = "todo", how = "Clean: after the armory build, the Crown Store's Vampire/Werewolf Cure (free)." }
    elseif curseOk then
        st.curse = { state = "done", how = "You are " .. A.CurseName(live.curse) .. "." }
        -- 2026.12.17.21 (Albert: it "did finish the rest of the work with the store open"): the
        -- load waits for the Crown Store to close, and says so
        if cureShown and not started and InStore() then
            st.curse.how = st.curse.how .. " Close the Crown Store (Esc or Alt) to go on."
        end
    elseif slot then
        st.curse = { state = "todo", how = A.CurseName(target.curse) .. ": comes with the armory build." }
    elseif target.curse == CURSE_TYPE_NONE then
        st.cure = true
        st.curse = { state = "todo", how = "Crown Store: Vampire/Werewolf Cure (free). The store opens to it: claim it there, then this ticks itself." }
    else
        st.curse = { state = "todo", how = "Needs " .. A.CurseName(target.curse) .. ". Save it in an armory build once (Bases shows which), then the armory swaps it for you." }
    end

    -- mundus
    st.travel = false
    -- 2026.12.16.01/.02 (EH3, SB6): a build from ESO-Hub or another character names the mundus it
    -- was made with; a reminder only, never in the way of the load
    if target.hubMundus and not target.anyBase and A.MundusText(live.mundus) ~= A.MundusText(target.hubMundus) then
        st.mundus = { state = "skip", how = "This build was made with " .. A.MundusText(target.hubMundus) .. ". Visit that stone if you want it; yours stays as it is." }
    elseif free then
        st.mundus = { state = "done", how = "Any base: you have " .. A.MundusText(live.mundus) .. "." }
    elseif #(target.mundus or {}) == 0 then
        st.mundus = { state = "skip", how = "Saved with no mundus." }
    elseif mundusOk then
        st.mundus = { state = "done", how = "You have " .. stones .. "." }
    elseif slot or mundusSlot then
        st.mundus = { state = "todo", how = stones .. ": comes with the armory build." }
    else
        st.mundus = { state = "todo", how = "Visit the " .. stones .. " mundus stone" .. (#target.mundus > 1 and "s" or "") .. ". Most guild halls have mundus stones." }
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
                lines[#lines + 1] = zo_strformat("<<1>>: <<2>> points are on stars this variation doesn't use.", t.name, t.stuck)
            else
                lines[#lines + 1] = zo_strformat("<<1>>: needs <<2>>, you have <<3>> in all. Not enough champion points: the load spends what it can.", t.name, t.full, t.total)
            end
        end
        if cp.reset then
            st.cpWait = true
            -- 2026.12.17.02: auto load only a build saved with no points spent (that is what frees them)
            if slot and A.ArmoryCpSpent(slot.slot) == 0 then st.cpSlot = slot.slot end
            local where = slot and ("armory build " .. slot.name .. " (slot " .. slot.slot .. ")") or "your base"
            local zero = slot and A.ArmoryCpSpent(slot.slot) == 0
            lines[#lines + 1] = "Load " .. where .. " at the armory (free) to get them back, then this starts by itself."
                .. ((slot and not zero) and " That build has points spent: save it with none spent first." or "")
                .. " Or press Load the rest now."
        end
        st.champion = { state = "todo", how = table.concat(lines, " ") }
    elseif not IsChampionSystemUnlocked() then
        st.champion = { state = "skip", how = "No champion points yet: nothing to do." }
    elseif A.CpKey(target) == A.CpKey(live) and A.CpSpentOk(target) then
        st.champion = { state = "done", how = "Champion points and bar match." }
    else
        local need = A.StarsNeeded({ target })
        if #need.stars == 0 and A.CpSpentOk(target) then
            st.champion = { state = "todo", how = "Bar swap (free): every star on it is bought. Starts by itself." }
        elseif #need.stars == 0 or need.fits then
            st.champion = { state = "todo", how = "Free: your unspent points go on the stars this variation uses, then the bar. Starts by itself." }
        else
            st.champion = { state = "todo", how = A.StarsAdvice(need) }
        end
    end

    -- skills and bars: a respec only when it uses something you haven't bought
    local respec = A.NeedsRespec(target, live)
    if A.SkillsMatch(target, live) and A.BarsMatch(target, live) then
        st.skills = { state = "done", how = "Skills, morphs and both bars match." }
    elseif respec then
        st.skills = { state = "todo", how = "Free respec, starts by itself. Afterwards the game waits about 7 seconds before the next respec." }
    else
        st.skills = { state = "todo", how = "Bars only: no respec, instant. Everything it uses is already bought." }
    end

    -- 2026.12.17.16 (Albert: "check the skill point and the champion points first"): a respec
    -- gives exactly the variation's skills, so only a variation bigger than all your points is short
    if respec then
        local fit = A.SkillFit(target)
        if fit.short > 0 then
            st.skills.how = zo_strformat("Needs about <<1>> skill points, you have <<2>> in all: the load buys what it can.", fit.need, fit.total)
        end
    end

    -- gear
    -- gear (2026.12.15.35: with Gear storage on, the bank and storage chests count too)
    st.banker = false
    if A.GearMatch(target, live) then
        st.gear = { state = "done", how = "Gear matches." }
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
            st.gear = { state = "done", how = "On, with a near match (another enchant or quality): " .. table.concat(near, ", ") .. "." }
        elseif open > 0 then
            st.gear = { state = "todo", how = zo_strformat("<<1>> out of the bank and <<2>> on by <<3>><<4>>.",
                open == 1 and "1 piece comes" or (open .. " pieces come"), open == 1 and "goes" or "go", open == 1 and "itself" or "themselves",
                back and "; the last variation's gear goes back in" or "") }
        elseif bank > 0 then
            st.gear = { state = "todo", how = zo_strformat("<<1>> in your bank or a chest. Open it and <<2>> by <<3>><<4>>. Gear in your bag is put on now.",
                bank == 1 and "1 piece is" or (bank .. " pieces are"), bank == 1 and "it comes out" or "they come out", bank == 1 and "itself" or "themselves",
                back and ", and the gear you take off goes back in" or "") }
            st.banker = not IsBankOpen() and A.BankerOwned() ~= nil
        elseif #missing > 0 then
            st.gear = { state = "todo", how = (storage and "Not found in your bag or bank: " or "Not in your bag: ") .. table.concat(missing, ", ") .. "." }
        else
            st.gear = { state = "todo", how = "Goes on by itself, while the game's respec wait runs." }
        end
    end
    -- 2026.12.18.07 (Albert: "do stop the process and offer a Open your bank or a skip option for
    -- putting stuff back"): after the load, gear you took off that waits for the bank holds the
    -- Gear step until it is in the bank or skipped
    if finished and st.gear.state == "done" and A.StorageOn() and A.Storage().putBack then
        local n = A.BackWaiting()
        if n > 0 then
            st.gear = { state = "todo", how = zo_strformat("<<1>> you took off <<2>> back into your bank. Open your bank (a banker or your banker assistant) and <<3>> in by <<4>>, or Skip to leave <<5>> in your bag.",
                n == 1 and "1 piece" or (n .. " pieces"), n == 1 and "goes" or "go", n == 1 and "it goes" or "they go",
                n == 1 and "itself" or "themselves", n == 1 and "it" or "them") }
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
        st.attributes = { state = "done", how = "Not saved in this build: yours stay as they are." }
    elseif A.AttrKey(target) == A.AttrKey(live) then
        st.attributes = { state = "done", how = "Attributes match." }
    elseif addAll and add <= GetAttributeUnspentPoints() then
        -- 2026.12.17.12: only adding points is plain spending, no respec and no wait
        st.attributes = { state = "todo", how = "Spends your unspent points: no respec, no wait." }
    elseif respec then
        st.attributes = { state = "todo", how = "Free respec, about 7 seconds after the skill respec. Starts by itself." }
    else
        st.attributes = { state = "todo", how = "Free respec, starts by itself." }
    end

    -- role (2026.12.15.58)
    if not target.role then
        st.role = { state = "skip", how = "No role saved. Pick one for it in the Fury's Armory Toolset window, or press Update." }
    elseif GetSelectedLFGRole() == target.role then
        st.role = { state = "done", how = "You are " .. A.RoleName(target.role) .. "." }
    elseif CanUpdateSelectedLFGRole() then
        st.role = { state = "todo", how = A.RoleName(target.role) .. ": set by itself at the end." }
    else
        st.role = { state = "todo", how = A.RoleName(target.role) .. ": the game won't change it right now (in a queue?). Set it in the Group window after." }
    end

    -- 2026.12.17.04: what you skipped for this load
    if skip.base then
        for _, key in ipairs({ "armory", "curse", "mundus" }) do
            st[key] = { state = "skip", byYou = true, how = "Skipped: it loads on the base you are on, " .. A.BaseText(live) .. "." }
        end
        st.travel, st.armorySlot, st.cure = false, nil, false
    end
    for _, key in ipairs({ "champion", "gear", "attributes", "role" }) do
        if skip[key] then st[key] = { state = "skip", byYou = true, how = "Skipped: left as you have it." } end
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
        local b = T().Button("FurysArmoryChecklistSkip" .. i, win, "Skip", function()
            if started or finished then return end
            skip[what] = not skip[what] or nil
            A.RefreshChecklist(true)
        end, what == "base"
            and "Skips the base (armory, curse and mundus) for this load: it loads on the base you are on. Click again to undo."
            or "Skips this step for this load: it stays as you have it. Click again to undo.")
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
    -- all of them. 120 is still under the game's tooltips and menus (140 and up), and hover tips
    -- and confirm pop-ups draw on a higher layer.
    win:SetHandler("OnEffectivelyShown", nil, "FuryOnTop")
    win:SetHandler("OnMouseDown", nil, "FuryOnTop")
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLevel(120)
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
    travelBtn = T().Button("FurysArmoryChecklistTravel", win, "Travel to nUber Guild Hall", function()
        HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER)
    end, "Travels to Fury's guild hall. It has every mundus stone.")
    travelBtn:SetWidth(220)
    travelBtn:SetAnchor(TOPRIGHT, rows.mundus.box, TOPLEFT, RIGHT, -4)
    travelBtn:SetHidden(true)
    -- 2026.12.15.35 (Gear storage): your banker assistant when gear waits in the bank, and how far
    -- a run of bank moves is ("3 of 5" with a bar) on the Gear row
    helperBtn = T().Button("FurysArmoryChecklistHelper", win, "Summon armory assistant", function() SummonHelper() end,
        "Calls your armory assistant. Talk to it to load the armory build this step names.")
    helperBtn:SetWidth(220)
    helperBtn:SetAnchor(TOPRIGHT, rows.armory.box, TOPLEFT, RIGHT - 110 - 8, -4)   -- left of Skip base
    helperBtn:SetHidden(true)
    storeBtn = T().Button("FurysArmoryChecklistStore", win, "Open Crown Store", function()
        ShowMarketAndSearch(CURE_SEARCH, MARKET_OPEN_OPERATION_DIRECT)
    end, "Opens the Crown Store searched for the cure (free). Claim it there; the step ticks itself.")
    storeBtn:SetWidth(180)
    storeBtn:SetAnchor(TOPRIGHT, rows.curse.box, TOPLEFT, RIGHT, -4)
    storeBtn:SetHidden(true)
    bankerBtn = T().Button("FurysArmoryChecklistBanker", win, "Summon banker assistant", function() A.SummonBanker() end,
        "Calls your banker assistant. Talk to it to open your bank, and a pop-up asks to take the gear out.")
    bankerBtn:SetWidth(220)
    bankerBtn:SetAnchor(TOPRIGHT, rows.gear.box, TOPLEFT, RIGHT - 90 - 8, -4)   -- left of Skip
    bankerBtn:SetHidden(true)
    -- 2026.12.18.07: Skip for gear waiting to go back into the bank (after the load)
    backSkipBtn = T().Button("FurysArmoryChecklistBackSkip", win, "Skip", function()
        A.SkipBack()
        A.RefreshChecklist(true)
    end, "Leaves the gear you took off in your bag. Nothing is put back.")
    backSkipBtn:SetWidth(90)
    backSkipBtn:SetAnchor(TOPRIGHT, rows.gear.box, TOPLEFT, RIGHT, -4)
    backSkipBtn:SetHidden(true)
    gearCount = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistGearCount", win, CT_LABEL)
    gearCount:SetFont(T().FONT_BODY)
    gearCount:SetColor(T().WARN:UnpackRGBA())
    gearCount:SetAnchor(TOPRIGHT, rows.gear.box, TOPLEFT, RIGHT - 2, -2)
    gearBar = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistGearBar", win, CT_TEXTURE)
    gearBar:SetDimensions(BAR_W, 6)
    gearBar:SetColor(0.133, 0.118, 0.267, 1)
    gearBar:SetAnchor(RIGHT, gearCount, LEFT, -8, 0)
    gearFill = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistGearFill", win, CT_TEXTURE)
    gearFill:SetDimensions(0, 6)
    gearFill:SetColor(T().WARN:UnpackRGBA())
    gearFill:SetAnchor(LEFT, gearBar, LEFT, 0, 0)
    gearFill:SetDrawLevel(1)
    nowBtn = T().Button("FurysArmoryChecklistNow", win, "Load the rest now", function()
        if targetId and not A.IsLoading() then
            A.Load(targetId, skip, startGear)
            started = A.IsLoading() or finished
        end
    end, "Loads everything after the base now, without waiting for the base or a free champion point reset at the armory. What doesn't fit is named.")
    nowBtn:SetWidth(180)
    nowBtn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local stop = T().Button("FurysArmoryChecklistStop", win, "Close", function() A.HideChecklist() end,
        "Closes the checklist. A load already running carries on.")
    stop:SetWidth(110)
    stop:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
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

local st, lastLook, lastSigns, lastSignsAt = nil, 0, nil, 0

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
    for _, step in ipairs(STEPS) do
        local r, s = rows[step.key], st[step.key]
        local state, how = s.state, s.how
        local running = load and load.step == step.key
        if running then
            state = "run"
            how = "Working on it now."
            if load.waitText and load.waitUntil then
                local left = zo_max(0, load.waitUntil - GetGameTimeMilliseconds())
                if left > 0 then how = zo_strformat("<<1>> (<<2>> s)", load.waitText, math.ceil(left / 1000)) end
            end
        end
        if notes[step.key] and #notes[step.key] > 0 then
            how = table.concat(notes[step.key], " ")
            if state == "done" then state = "todo" end
        end
        if state ~= "done" and state ~= "skip" then all = false end
        local isLit = false
        if not lit and (state == "run" or (state == "todo" and not load)) then isLit, lit = true, true end
        r.box:SetTexture(state == "done" and CHECKED or UNCHECKED)
        r.box:SetAlpha(state == "skip" and 0.35 or 1)
        r.how:SetText((state == "skip" and not s.byYou) and ("Not needed. " .. how) or how)
        local color = state == "done" and T().GOOD or (isLit and T().WARN or (state == "skip" and T().MUTED or T().TEXT))
        r.name:SetColor(color:UnpackRGBA())
        r.num:SetColor(color:UnpackRGBA())
        r.how:SetColor((isLit and T().WARN or T().MUTED):UnpackRGBA())
    end
    travelBtn:SetHidden(not st.travel)
    storeBtn:SetHidden(not st.cure)
    helperBtn:SetHidden(not st.helper or started or finished)
    for what, b in pairs(skipBtns) do
        b:SetHidden(started or finished)
        b:SetText(skip[what] and (what == "base" and "Undo skip" or "Undo") or (what == "base" and "Skip base" or "Skip"))
    end
    local progress = load and load.step == "gear" and load.progress
    bankerBtn:SetHidden(not st.banker or load ~= nil)
    backSkipBtn:SetHidden(not st.putBack or load ~= nil)
    gearCount:SetHidden(not progress)
    gearBar:SetHidden(not progress)
    gearFill:SetHidden(not progress)
    if progress then
        gearCount:SetText(progress)
        gearFill:SetWidth(BAR_W * zo_clamp(load.progressAt, 0, 1))
    end
    nowBtn:SetHidden((st.baseOk and not st.cpWait) or started)
    local title = win:GetNamedChild("Title")
    if finished then
        title:SetText(all and (var.name .. " is on") or ("Loaded " .. var.name))
    else
        title:SetText("Loading " .. var.name)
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
        -- 2026.12.17.05: the cure step is up: the store opens to it once
        if st.cure and not cureShown and not started and not IsUnitInCombat("player") then
            cureShown = true
            ShowMarketAndSearch(CURE_SEARCH, MARKET_OPEN_OPERATION_DIRECT)
        end
        win:GetNamedChild("Target"):SetText("Base: " .. A.BaseText(var.snap) .. ". You are on " .. A.BaseText(live) .. ".")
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
    skip, cureShown, helperCalled, open = {}, false, false, true
    -- 2026.12.18.07 (Albert: Werewolf DPS gear set to Keep in Bank stayed in the bag after loading
    -- a tank on another base): the armory restore for the base swaps your gear before the load
    -- starts, so the gear you had on is read now, while it is still on.
    startGear = A.WornGear()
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

local autoSlot
local AUTO_EVENT = A.name .. "AutoBase"

local function OnArmoryShown(_, newState)
    if newState ~= SCENE_FRAGMENT_SHOWN then return end
    local slot = A.ArmoryWant()
    if not slot or ZO_ARMORY_MANAGER:IsBuildOperationInProgress() or IsUnitInCombat("player") then return end
    autoSlot = slot
    local var = A.Var(targetId)
    A.Msg(zo_strformat("Loading armory build <<1>> for <<2>>.", GetArmoryBuildName(slot), var and var.name or ""))
    RestoreArmoryBuild(slot)
end

local function OnRestored(_, result, buildIndex)
    if buildIndex ~= autoSlot then return end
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
