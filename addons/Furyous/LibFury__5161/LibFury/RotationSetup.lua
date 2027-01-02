-- The rotation bar: the window where your skills get their jobs. Three pages: every skill in one list
-- (RotationSkills.lua), the same skills by group to drag around (RotationGroups.lua), and your opener. This file has
-- the window, what the pages share, and the small pop-up that tells of new skills.

local L = LibFury
local RoleBox, Rot = L.RoleBox, L.Roles.Rotation
local Track = Rot.Track
local W = { pages = {}, page = "skills", wolf = false }     -- wolf = it shows the werewolf bar
Rot.Window = W

local NAME = "LibFury_Rotation"
local WIDTH, HEIGHT, PAGE_Y, PAD = 880, 700, 100, 20
local NEW_STAYS = 30000         -- ms until the pop-up about new skills closes by itself
local NEW_RETRY = 2000
local BARS_W = 220
W.NAME, W.WIDTH = NAME, WIDTH - 2 * PAD - 20

W.JOB = { dot = SI_LIBFURY_ROT_JOB_DOT, spam = SI_LIBFURY_ROT_JOB_SPAM, execute = SI_LIBFURY_ROT_JOB_EXECUTE,
    buff = SI_LIBFURY_ROT_JOB_BUFF, build = SI_LIBFURY_ROT_JOB_BUILD, charge = SI_LIBFURY_ROT_JOB_CHARGE, ult = SI_LIBFURY_ULTIMATE,
    toggle = SI_LIBFURY_ROT_JOB_TOGGLE, heal = SI_LIBFURY_ROT_JOB_HEAL, refill = SI_LIBFURY_ROT_JOB_REFILL,
    never = SI_LIBFURY_ROT_JOB_NEVER }
local WHY = { timer = SI_LIBFURY_ROT_WHY_TIMER, ultimate = SI_LIBFURY_ROT_WHY_ULTIMATE, charges = SI_LIBFURY_ROT_WHY_CHARGES,
    builds = SI_LIBFURY_ROT_WHY_BUILDS }

local function Say(id, ...) return string.format(GetString(id), ...) end
W.Say = Say

function W.JobName(job) return GetString(W.JOB[job]) end

-- Your skills in your order, with what you chose for each.
function W.Skills() return W.A.Rotation.Setup(W.wolf).skills end
function W.Saved() return Rot.SavedOf(W.A, W.wolf) end
-- Your damage per cast by skill, when the toolset counts it.
function W.Damage() return W.A.DamagePerCast and W.A.DamagePerCast() or {} end

function W.Changed(note)
    W.A.Rotation.Changed()
    W.note = note
    W.Redraw()
end

-- Gives a skill a job, or says why that can't be.
function W.SetJob(skill, job, before)
    local why = Rot.SetJob(W.Saved(), skill, job, before)
    if why then return W.Changed(Say(WHY[why], skill.name)) end
    W.Saved().fresh = W.Saved().fresh or {}
    W.Saved().fresh[skill.key] = nil
    W.Changed(Say(SI_LIBFURY_ROT_IS_IN, skill.name, W.JobName(job)))
end

-- The one choice a job has: { choices, value, onPick }, or nil for a job without one.
local FIELD = { execute = "rotExecute", charge = "rotCharges", ult = "rotUlt", heal = "rotHeal" }
local SECONDS = { 0, 4, 5, 6, 8, 10, 12, 15, 18, 20, 24, 30, 40, 60 }
local SHARES = { execute = { 0, 20, 25, 30, 33, 40, 50 }, heal = { 0, 20, 30, 40, 50, 60, 70 } }
local ZERO = { execute = SI_LIBFURY_ROT_EXE_TEXT, heal = SI_LIBFURY_ROT_HEAL_OFF, charge = SI_LIBFURY_ROT_CHARGES_FULL }
local MOST_CHARGES = 10

local function Numbers(list, zero, text)
    local choices = {}
    for i, n in ipairs(list) do
        choices[i] = { id = n, label = n == 0 and GetString(zero) or Say(text, n) }
    end
    return choices
end

local function ChargeNumbers(skill)
    local list = { 0 }
    for n = 1, math.min(skill.charge and skill.charge.most or 0, MOST_CHARGES) do list[#list + 1] = n end
    return list
end

-- Which resource, and under how many percent: "any30", "magicka20" ...
local POOLS = { { "any", SI_LIBFURY_ROT_REFILL_ANY }, { "magicka", SI_LIBFURY_ROT_REFILL_MAGICKA },
    { "stamina", SI_LIBFURY_ROT_REFILL_STAMINA } }
local function RefillChoices()
    local choices = {}
    for _, pool in ipairs(POOLS) do
        for percent = 20, 60, 10 do
            choices[#choices + 1] = { id = pool[1] .. percent, label = Say(pool[2], percent) }
        end
    end
    return choices
end

local function ChoicesOf(skill)
    local job = skill.job
    if job == "dot" or job == "buff" then
        return Numbers(SECONDS, SI_LIBFURY_ROT_TIME_GAME, SI_LIBFURY_ROT_TIME_OWN)
    end
    if job == "execute" then return Numbers(SHARES.execute, ZERO.execute, SI_LIBFURY_ROT_EXE_UNDER) end
    if job == "heal" then return Numbers(SHARES.heal, ZERO.heal, SI_LIBFURY_ROT_HEAL_UNDER) end
    if job == "charge" then return Numbers(ChargeNumbers(skill), ZERO.charge, SI_LIBFURY_ROT_CHARGES_AT) end
    if job ~= "ult" then return nil end
    if W.wolf then
        return { { id = "ready", label = GetString(SI_LIBFURY_ROT_ULT_READY) }, { id = "off", label = GetString(SI_LIBFURY_ROT_ULT_OFF) } }
    end
    return { { id = "ready", label = GetString(SI_LIBFURY_ROT_ULT_READY) }, { id = "250", label = Say(SI_LIBFURY_ROT_ULT_AT, 250) },
        { id = "500", label = Say(SI_LIBFURY_ROT_ULT_AT, 500) }, { id = "off", label = GetString(SI_LIBFURY_ROT_ULT_OFF) } }
end

function W.Choice(skill)
    if skill.job == "refill" then
        local saved = W.Saved()
        return { choices = RefillChoices(), value = saved.refill and saved.refill[skill.key] or Rot.REFILL, onPick = function(value)
            saved.refill = saved.refill or {}
            saved.refill[skill.key] = value
            W.Changed()
        end }
    end
    local choices = ChoicesOf(skill)
    if not choices then return nil end
    local field = FIELD[skill.job]
    if field then
        local sv, saved = W.A.SV(), W.Saved()
        return { choices = choices, value = Rot.Own(sv, saved, field), onPick = function(value)
            (saved.own or sv)[field] = value
            W.Changed()
        end }
    end
    return { choices = choices, value = W.Saved().seconds[skill.key] or 0, onPick = function(value)
        W.Saved().seconds[skill.key] = value > 0 and value or nil
        W.Changed()
    end }
end

-- Every other thing you can do with a skill, as a menu under a control.
function W.More(control, skill)
    local saved, key = W.Saved(), skill.key
    ClearMenu()
    local function Item(on, onText, offText, fn)
        AddMenuItem(GetString(on and onText or offText), fn)
    end
    if not Rot.NO_ALSO[skill.job] then
        Item(saved.also[key], SI_LIBFURY_ROT_ALSO_NO, SI_LIBFURY_ROT_ALSO_YES, function()
            Rot.SetAlso(saved, key, not saved.also[key])
            W.Changed()
        end)
    end
    if Rot.MayWait(saved, skill) then
        local on = saved.corpse ~= nil and saved.corpse[key] == true
        Item(on, SI_LIBFURY_ROT_CORPSE_NO, SI_LIBFURY_ROT_CORPSE_YES, function()
            Rot.SetCorpse(saved, key, not on)
            if on then return W.Changed() end
            W.Changed(GetString(SI_LIBFURY_ROT_CORPSE_NOTE))
        end)
    end
    if skill.job ~= "never" and skill.job ~= "heal" then
        AddMenuItem(GetString(SI_LIBFURY_ROT_OPENER_ADD), function() W.AddToOpener(skill) end)
    end
    Item(saved.free[key], SI_LIBFURY_ROT_FREE_NO, SI_LIBFURY_ROT_FREE_YES, function()
        saved.free[key] = not saved.free[key] or nil
        W.Changed()
    end)
    AddMenuItem(GetString(SI_LIBFURY_ROT_UP), function() W.Move(skill, -1) end)
    AddMenuItem(GetString(SI_LIBFURY_ROT_DOWN), function() W.Move(skill, 1) end)
    ShowMenu(control)
end

-- One place up or down among the skills on your bars; the order in a job decides who goes first.
function W.Move(skill, way)
    local list = W.Skills()
    local at = ZO_IndexOfElementInNumericallyIndexedTable(list, skill)
    local other = at and list[at + way]
    if not other then return end
    local order = W.Saved().order
    local a = ZO_IndexOfElementInNumericallyIndexedTable(order, skill.key)
    local b = ZO_IndexOfElementInNumericallyIndexedTable(order, other.key)
    order[a], order[b] = order[b], order[a]
    W.Changed()
end

function W.AddToOpener(skill)
    local opener = W.Saved().opener
    if #opener >= Rot.OPENER_MOST then return W.Changed(Say(SI_LIBFURY_ROT_OPENER_FULL, Rot.OPENER_MOST)) end
    opener[#opener + 1] = skill.key
    W.Changed(Say(SI_LIBFURY_ROT_OPENER_ADDED, skill.name, #opener))
end

local function WolfName() return GetString("SI_HOTBARCATEGORY", HOTBAR_CATEGORY_WEREWOLF) end

-- "Bar 1, Q" or "Werewolf, Q"
function W.PlaceName(skill)
    local bar = next(skill.where)
    if bar == HOTBAR_CATEGORY_WEREWOLF then return WolfName() .. ", " .. (Rot.KeyOf(skill, bar) or "-") end
    return Say(SI_LIBFURY_ROT_PLACE, bar == HOTBAR_CATEGORY_BACKUP and 2 or 1, Rot.KeyOf(skill, bar) or "-")
end

-- The window

local win, tabs, note, sort, preview, bars

-- Which bar the window shows. A preview that runs goes on with the other bar.
local function ShowBar(wolf)
    local D = W.A.Rotation
    W.wolf, W.note = wolf, nil
    if D.preview then
        D.TogglePreview()
        D.TogglePreview(wolf)
    end
    W.Redraw()
end

local function DrawBars()
    bars:SetHidden(not Rot.Wolf.Has())
    W.T.SetDrop(bars, { value = W.wolf and "wolf" or "two", min = BARS_W, tip = GetString(SI_LIBFURY_ROT_BARS_TIP),
        onPick = function(id) ShowBar(id == "wolf") end,
        choices = { { id = "two", label = GetString(SI_LIBFURY_ROT_BARS_TWO) }, { id = "wolf", label = WolfName() } } })
end

local function Buttons(T)
    bars = T.DropDown(NAME .. "Bars", win)
    bars:SetAnchor(TOPRIGHT, win, TOPRIGHT, -60, 14)
    preview = T.Button(NAME .. "Preview", win, GetString(SI_LIBFURY_ROT_PREVIEW), function()
        W.A.Rotation.TogglePreview(W.wolf)
        W.Redraw()
    end, GetString(SI_LIBFURY_ROT_PREVIEW_TIP), "main")
    preview:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, 58)
    sort = T.Button(NAME .. "Sort", win, GetString(SI_LIBFURY_ROT_SORT), function()
        Rot.SortBy(W.Saved(), W.Damage())
        W.Changed(GetString(SI_LIBFURY_ROT_SORTED))
    end, GetString(SI_LIBFURY_ROT_SORT_TIP))
    sort:SetAnchor(RIGHT, preview, LEFT, -8, 0)
    T.FitButton(preview, 120)
    T.FitButton(sort, 120)
end

local function Build(A)
    local T = A.Theme
    W.T, tabs = T, {}
    win = RoleBox.Window(T, NAME, WIDTH, HEIGHT, GetString(SI_LIBFURY_ROT_WINDOW))
    local previous
    for _, page in ipairs(W.pages) do
        local tab = T.Tab(NAME .. "Tab" .. page.key, win, { OnClicked = function()
            W.page = page.key
            W.Redraw()
        end })
        tab:SetText(GetString(page.name))
        tab:SetDimensions(tab:GetLabelControl():GetTextWidth() + 24, 30)
        if previous then
            tab:SetAnchor(LEFT, previous, RIGHT, 8, 0)
        else
            tab:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 58)
        end
        local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Page" .. page.key, win, "ZO_ScrollContainer")
        scroll:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, PAGE_Y)
        scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -44)
        page.scroll, page.child = scroll, scroll:GetNamedChild("ScrollChild")
        tabs[page.key], previous = tab, tab
    end
    note = RoleBox.Label(T, NAME .. "Note", win, 16, T.SUB)
    note:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -14)
    note:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -14)
    note:SetMaxLineCount(1)
    Buttons(T)
end

function W.Redraw()
    if not win or win:IsHidden() then return end
    W.wolf = W.wolf and Rot.Wolf.Has()
    DrawBars()
    for _, page in ipairs(W.pages) do
        local shown = page.key == W.page
        W.T.TabActive(tabs[page.key], shown)
        page.scroll:SetHidden(not shown)
        if shown then page.Draw(page.child) end
    end
    note:SetText(W.note or GetString(SI_LIBFURY_ROT_NOTE))
    sort:SetHidden(W.wolf or W.A.DamagePerCast == nil)
    preview:SetText(GetString(W.A.Rotation.preview and SI_LIBFURY_ROT_PREVIEW_STOP or SI_LIBFURY_ROT_PREVIEW))
end

-- The My skills window, nil until it was opened once.
function Rot.Shown() return win end

function Rot.Show(A)
    A.HideGuide()
    A.HidePage()
    W.A, W.note, W.wolf = A, nil, Track.IsWolf()
    if not win then Build(A) end
    RoleBox.Show(W.T, win)
    W.Redraw()
end

-- New skills on your bars

local pop, turn = nil, 0
local function ClosePop()
    turn = turn + 1
    if pop then pop.win:SetHidden(true) end
end

local function BuildPop(T)
    local name = NAME .. "New"
    pop = { win = T.PopupWindow(name, 340, 0) }
    pop.win:ClearAnchors()
    pop.win:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -24, 120)
    pop.text = RoleBox.Label(T, name .. "Text", pop.win, 17, T.TEXT)
    pop.text:SetWidth(312)
    pop.text:SetAnchor(TOPLEFT, pop.win, TOPLEFT, 14, 12)
    local keep = T.Button(name .. "Keep", pop.win, GetString(SI_LIBFURY_ROT_NEW_KEEP), ClosePop, GetString(SI_LIBFURY_ROT_NEW_KEEP_TIP))
    local open = T.Button(name .. "Open", pop.win, GetString(SI_LIBFURY_W_OPEN), function()
        ClosePop()
        Rot.Show(pop.A)
    end, GetString(SI_LIBFURY_ROT_OPEN_TIP), "main")
    T.FitButton(keep, 110)
    T.FitButton(open, 110)
    keep:SetAnchor(BOTTOMRIGHT, pop.win, BOTTOMRIGHT, -14, -12)
    open:SetAnchor(RIGHT, keep, LEFT, -8, 0)
end

local function ShowPop(A, text)
    if IsUnitInCombat("player") or not SCENE_MANAGER:IsShowingBaseScene() then
        zo_callLater(function() ShowPop(A, text) end, NEW_RETRY)
        return
    end
    if not pop then BuildPop(A.Theme) end
    pop.A = A
    pop.text:SetText(text)
    pop.win:SetHeight(pop.text:GetTextHeight() + 64)
    pop.win:SetHidden(false)
    turn = turn + 1
    local mine = turn
    zo_callLater(function()
        if mine == turn then ClosePop() end
    end, NEW_STAYS)
end

-- One pop-up for all of them. The jobs they got are a first guess and are marked until you look.
function Rot.TellNew(A, saved, fresh)
    saved.fresh = saved.fresh or {}
    for _, skill in ipairs(fresh) do saved.fresh[skill.key] = true end
    local first = fresh[1]
    if #fresh > 1 then return ShowPop(A, Say(SI_LIBFURY_ROT_NEW_MANY, #fresh)) end
    ShowPop(A, Say(SI_LIBFURY_ROT_NEW_ONE, first.name, W.JobName(saved.jobs[first.key])))
end
