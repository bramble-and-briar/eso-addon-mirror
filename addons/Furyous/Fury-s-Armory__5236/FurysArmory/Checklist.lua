-- Fury's Armory: the load checklist (2026.12.15.19, Albert: "you choose your variation and a check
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
local gearCount, gearBar, gearFill
local BAR_W = 110
local POLL = A.name .. "Checklist"
local CHECKED = "EsoUI/Art/Buttons/checkbox_checked.dds"
local UNCHECKED = "EsoUI/Art/Buttons/checkbox_unchecked.dds"
local ROW_TOP, ROW_H, WIDTH = 82, 58, 480
-- 2026.12.15.47: the full look (every skill, the bag, the bank) used to run every 2 seconds while
-- the window was open. Now it runs when a load step says so, when one of the cheap signs below
-- changes, and otherwise every 10 seconds as a safety net.
local CAPTURE_EVERY = 10
local GUILD_HALL_OWNER, GUILD_HALL_HOUSE = "@Furyous", 129   -- nUber Guild Hall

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
    local slot
    for _, b in ipairs(A.ArmoryBases()) do
        if A.SameBase(b, target) then slot = b break end
    end
    -- 2026.12.16.02 (SB6): a shared build goes on whatever base you are on
    local curseOk = target.anyBase or live.curse == target.curse
    local stones = A.MundusText(target.mundus)
    local mundusOk = target.anyBase or #(target.mundus or {}) == 0 or A.MundusText(live.mundus) == stones
    local baseOk = curseOk and mundusOk
    st.baseOk = baseOk

    -- armory: the first two slots are free, so the base lives there when it can
    if target.anyBase then
        st.armory = { state = "done", how = "Any base: a shared build goes on the base you are on." }
    elseif baseOk then
        st.armory = { state = "done", how = "You are on its base: " .. A.BaseText(target) .. "." }
    elseif slot then
        st.armory = { state = "todo", how = zo_strformat("Load armory build <<1>> (slot <<2>>) at an armory station or your armory assistant. It sets curse and mundus in one go.", slot.name, slot.slot)
            .. (A.ArmoryCpSpent(slot.slot) == 0 and " It also gives your champion points back unspent, so this variation gets its stars for free." or " Tip: save that build again with no champion points spent, so every variation gets its stars for free.") }
    else
        st.armory = { state = "skip", how = "None of your armory builds holds this base. Bases shows which one to save it in; for now, curse and mundus below." }
    end

    -- curse: getting one from the armory is far easier than getting bitten again
    if curseOk then
        st.curse = { state = "done", how = "You are " .. A.CurseName(live.curse) .. "." }
    elseif slot then
        st.curse = { state = "todo", how = A.CurseName(target.curse) .. ": comes with the armory build." }
    elseif target.curse == CURSE_TYPE_NONE then
        st.curse = { state = "todo", how = "Crown Store: " .. A.CurseName(live.curse) .. " Cure (free). Then this ticks itself." }
    else
        st.curse = { state = "todo", how = "Needs " .. A.CurseName(target.curse) .. ". Save it in an armory build once (Bases shows which), then the armory swaps it for you." }
    end

    -- mundus
    st.travel = false
    -- 2026.12.16.01/.02 (EH3, SB6): a build from ESO-Hub or another character names the mundus it
    -- was made with; a reminder only, never in the way of the load
    if target.hubMundus and A.MundusText(live.mundus) ~= A.MundusText(target.hubMundus) then
        st.mundus = { state = "skip", how = "This build was made with " .. A.MundusText(target.hubMundus) .. ". Visit that stone if you want it; yours stays as it is." }
    elseif target.anyBase then
        st.mundus = { state = "done", how = "Any base: you have " .. A.MundusText(live.mundus) .. "." }
    elseif #(target.mundus or {}) == 0 then
        st.mundus = { state = "skip", how = "Saved with no mundus." }
    elseif mundusOk then
        st.mundus = { state = "done", how = "You have " .. stones .. "." }
    elseif slot then
        st.mundus = { state = "todo", how = stones .. ": comes with the armory build." }
    else
        st.mundus = { state = "todo", how = "Visit the " .. stones .. " mundus stone" .. (#target.mundus > 1 and "s" or "") .. ". Most guild halls have mundus stones." }
        st.travel = true
    end

    -- champion points
    if not IsChampionSystemUnlocked() then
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
        st.skills = { state = "todo", how = "Free respec, starts by itself. Afterwards the game waits about 10 seconds before the next respec." }
    else
        st.skills = { state = "todo", how = "Bars only: no respec, instant. Everything it uses is already bought." }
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

    -- attributes
    if A.AttrKey(target) == A.AttrKey(live) then
        st.attributes = { state = "done", how = "Attributes match." }
    elseif respec then
        st.attributes = { state = "todo", how = "Free respec, about 10 seconds after the skill respec. Starts by itself." }
    else
        st.attributes = { state = "todo", how = "Free respec, starts by itself." }
    end

    -- role (2026.12.15.58)
    if not target.role then
        st.role = { state = "skip", how = "No role saved. Pick one for it in the Fury's Armory window, or press Update." }
    elseif GetSelectedLFGRole() == target.role then
        st.role = { state = "done", how = "You are " .. A.RoleName(target.role) .. "." }
    elseif CanUpdateSelectedLFGRole() then
        st.role = { state = "todo", how = A.RoleName(target.role) .. ": set by itself at the end." }
    else
        st.role = { state = "todo", how = A.RoleName(target.role) .. ": the game won't change it right now (in a queue?). Set it in the Group window after." }
    end
    return st
end

local function MakeRow(i, step)
    local y = ROW_TOP + (i - 1) * ROW_H
    local num = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistNum" .. i, win, CT_LABEL)
    num:SetFont(T().FONT_BODY)
    num:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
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
    how:SetMaxLineCount(2)
    how:SetMouseEnabled(true)
    -- the whole text on hover, for long gear lists and star advice
    how:SetHandler("OnMouseEnter", function(self)
        if self:WasTruncated() then T().ShowTip(self, self:GetText()) end
    end)
    how:SetHandler("OnMouseExit", function() T().HideTip() end)
    rows[step.key] = { num = num, box = box, name = name, how = how, y = y }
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
    travelBtn = T().Button("FurysArmoryChecklistTravel", win, "Travel to nUber Guild Hall", function()
        JumpToSpecificHouse(GUILD_HALL_OWNER, GUILD_HALL_HOUSE)
    end, "Travels to Fury's guild hall. It has every mundus stone.")
    travelBtn:SetWidth(220)
    travelBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, rows.mundus.y - 4)
    travelBtn:SetHidden(true)
    -- 2026.12.15.35 (Gear storage): your banker assistant when gear waits in the bank, and how far
    -- a run of bank moves is ("3 of 5" with a bar) on the Gear row
    bankerBtn = T().Button("FurysArmoryChecklistBanker", win, "Summon banker assistant", function() A.SummonBanker() end,
        "Calls your banker assistant. Talk to it to open your bank, and a pop-up asks to take the gear out.")
    bankerBtn:SetWidth(220)
    bankerBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, rows.gear.y - 4)
    bankerBtn:SetHidden(true)
    gearCount = WINDOW_MANAGER:CreateControl("FurysArmoryChecklistGearCount", win, CT_LABEL)
    gearCount:SetFont(T().FONT_BODY)
    gearCount:SetColor(T().WARN:UnpackRGBA())
    gearCount:SetAnchor(TOPRIGHT, win, TOPRIGHT, -18, rows.gear.y - 2)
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
            A.Load(targetId)
            started = A.IsLoading() or finished
        end
    end, "Loads everything after the base now, without waiting for it. Do the base after.")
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
    for _, e in ipairs(A.GEAR) do
        local id = GetItemUniqueId(BAG_WORN, e)
        parts[#parts + 1] = id and Id64ToString(id) or "-"
    end
    return table.concat(parts, "|")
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
        r.how:SetText(state == "skip" and ("Not needed. " .. how) or how)
        local color = state == "done" and T().GOOD or (isLit and T().WARN or (state == "skip" and T().MUTED or T().TEXT))
        r.name:SetColor(color:UnpackRGBA())
        r.num:SetColor(color:UnpackRGBA())
        r.how:SetColor((isLit and T().WARN or T().MUTED):UnpackRGBA())
    end
    travelBtn:SetHidden(not st.travel)
    local progress = load and load.step == "gear" and load.progress
    bankerBtn:SetHidden(not st.banker or load ~= nil)
    gearCount:SetHidden(not progress)
    gearBar:SetHidden(not progress)
    gearFill:SetHidden(not progress)
    if progress then
        gearCount:SetText(progress)
        gearFill:SetWidth(BAR_W * zo_clamp(load.progressAt, 0, 1))
    end
    nowBtn:SetHidden(st.baseOk or started)
    local title = win:GetNamedChild("Title")
    if finished then
        title:SetText(all and (var.name .. " is on") or ("Loaded " .. var.name))
    else
        title:SetText("Loading " .. var.name)
    end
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
        st = Evaluate(var.snap, live)
        lastLook = now
        win:GetNamedChild("Target"):SetText("Base: " .. A.BaseText(var.snap) .. ". You are on " .. A.BaseText(live) .. ".")
        -- the load starts by itself once the base is right
        if st.baseOk and not started and not finished and not A.IsLoading() and not IsUnitInCombat("player") then
            A.Load(targetId)
            started = A.IsLoading() or finished
            st = Evaluate(var.snap, A.Capture())
        end
    end
    local all = Draw()
    if finished and all and not closeAt then
        closeAt = now + 3
    elseif not all then
        closeAt = nil
    end
    if closeAt and now >= closeAt then A.HideChecklist() end
end

local function Tick() A.RefreshChecklist(false) end

-- The load is over: tick what took, keep any notes on their steps.
function A.ChecklistFinished(j)
    finished, lastNotes = true, j.stepNotes
    A.RefreshChecklist(true)
end

function A.HideChecklist()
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
    win:SetHidden(false)
    A.RefreshChecklist(true)
    EVENT_MANAGER:UnregisterForUpdate(POLL)
    EVENT_MANAGER:RegisterForUpdate(POLL, 250, Tick)
end
