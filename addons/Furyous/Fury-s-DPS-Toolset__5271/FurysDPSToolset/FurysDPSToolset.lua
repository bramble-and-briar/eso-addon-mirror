-- Fury's DPS Toolset
-- Tools for damage dealers, each one a switch on the settings page. Nothing runs until you turn
-- it on. It shows what you did with your own bars: it never names a skill or set to use.
--
--   Skills.lua     what your bars hold: effects to keep up, a finisher, your ultimates, your
--                  weapon enchants (read from the game's own skill and item text)
--   Fight.lua      one recorder for the fight: your casts, light attacks, damage, resources
--   Report.lua     the numbers of a recorded fight: the 6 play lines and "What to fix"
--   Boxes.lua      the boxes on the game screen: Rhythm, What you keep up, Alerts
--   Sheets.lua     the two sheets of a fight: Skill timings, Damage and stats
--   Fights.lua     saved fights
--   Test.lua       the DPS Qualification test on the trial dummy, and its card
--   Setup.lua      Setup check: your numbers, what your bars hold, ready to go
--   Learn.lua      what the numbers mean
--   Page.lua       the DPS Toolset window (/fdps)
--   Settings.lua, Walkthrough.lua   the settings page and Start here

FurysDPSToolset = {}
local DT = FurysDPSToolset

DT.name    = "FurysDPSToolset"
DT.title   = "Fury's DPS Toolset"
DT.version = "2026.12.23.04"

local defaults = {
    welcomed = false,
    alphaPending = true,        -- the Alpha test pop-up shows once, before Start here
    walkthroughPending = true,  -- Start here opens over the window the first time it opens
    moving = false,             -- the boxes can be dragged (never saved on: see OnAddOnLoaded)
    heavyBuild = false,         -- a heavy attack build: the light attack line is left out

    -- Rhythm
    rhythmOn = false,
    rhythmCombatOnly = true,
    rhythmDpsOnly = false,
    rhythmStay = false,         -- stays up after a fight until the next one
    rhythmScale = 100,
    rhythmX = -420, rhythmY = 60,

    -- What you keep up
    keepOn = false,
    keepCombatOnly = true,
    keepDpsOnly = false,
    keepStay = false,
    keepScale = 100,
    keepX = 420, keepY = 60,

    -- Alerts
    alertsOn = false,
    alertFinisher = true,       -- the enemy is under your finisher's line
    alertOff = true,            -- one of your effects is off
    alertUlt = true,            -- your ultimate is ready
    alertDry = true,            -- your main resource is low
    dryPct = 15,
    alertPotion = false,        -- your potion is ready again
    alertsCombatOnly = true,
    alertsDpsOnly = false,
    alertsStay = false,
    alertsScale = 100,
    alertsX = 0, alertsY = -260,

    -- Enemy debuffs and Set timers (2026.12.21.08: the boxes LibFury draws for every role toolset)
    debOn = false,
    debCombatOnly = false,
    debDpsOnly = false,
    debStay = false,
    debScale = 100,
    debX = -420, debY = -120,
    setsOn = false,
    setsCombatOnly = false,
    setsDpsOnly = false,
    setsStay = false,
    setsScale = 100,
    setsX = 420, setsY = -120,

    -- Fights
    fightsOn = false,           -- keep fights
    fightsOpen = false,         -- open the fight after it ends
    fightsBossOnly = true,
    bossDmgOnly = false,        -- in a fight with a boss, count only the damage on bosses
    fightsDpsOnly = false,
    fightsMinSeconds = 20,
    fights = {},                -- newest first: up to 10, plus the ones you keep (up to 20)

    -- Test
    cards = {},                 -- DPS Qualification Cards, newest first
    cardCount = 0,
}
DT.defaults = defaults

local sv
function DT.SV() return sv end

function DT.Msg(text) DT.Theme.Chat(text) end

DT.Clock = LibFury.Clock   -- 2026.12.23.04: one clock text for all role toolsets

function DT.Pct(share) return zo_round((share or 0) * 100) .. "%" end

-- Seconds with two decimals (weave times).
function DT.Sec(ms) return DT.Theme.Fmt("%.2f", (ms or 0) / 1000) end

------------------------------------------------------------------------------
-- Boxes on the game screen. One way of making them, the same as Fury's other role toolsets: a
-- top-level window with the shared floating look (LibFury T.Hud), placed from the middle of the
-- screen, dragged while "Move my windows" is on, only on the game screen (never in menus).
------------------------------------------------------------------------------
function DT.Label(name, parent, size, color, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(DT.Theme.Font("$(ANTIQUE_FONT)|" .. (size or 16) .. "|soft-shadow-thin"))
    label:SetColor((color or DT.Theme.TEXT):UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

-- A bar: a dim back, a fill and an aim tick. bar.Set(share, color, aim)
function DT.Bar(name, parent, w, h)
    local T = DT.Theme
    local bar = {}
    bar.back = T.Rect(name .. "Back", parent, T.STRIPE, DL_CONTROLS, 1)
    bar.back:SetDimensions(w, h)
    bar.fill = T.Rect(name .. "Fill", parent, T.GOOD, DL_CONTROLS, 2)
    bar.fill:SetHeight(h)
    bar.fill:SetAnchor(TOPLEFT, bar.back, TOPLEFT, 0, 0)
    bar.tick = T.Rect(name .. "Tick", parent, T.TEXT, DL_CONTROLS, 3)
    bar.tick:SetDimensions(2, h + 6)
    bar.tick:SetHidden(true)
    bar.w = w
    function bar.Set(share, color, aim)
        share = zo_clamp(share or 0, 0, 1)
        bar.fill:SetWidth(math.max(1, zo_round(bar.w * share)))
        bar.fill:SetHidden(share <= 0)
        if color then T.Paint(bar.fill, color) end
        bar.tick:SetHidden(aim == nil)
        if aim then
            bar.tick:ClearAnchors()
            bar.tick:SetAnchor(LEFT, bar.back, LEFT, zo_round(bar.w * aim), 0)
        end
    end
    return bar
end

function DT.MakeBox(name, xKey, yKey, scaleKey)
    local T = DT.Theme
    local b = {}
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetClampedToScreen(true)
    win:SetDimensions(200, 40)
    win:SetHandler("OnMoveStop", function(self)
        local x, y = self:GetCenter()
        local cx, cy = GuiRoot:GetCenter()
        sv[xKey], sv[yKey] = zo_round(x - cx), zo_round(y - cy)
    end)
    local box = WINDOW_MANAGER:CreateControl(name .. "Box", win, CT_CONTROL)
    box:SetAnchorFill(win)
    b.win, b.box = win, box
    b.hud = T.Hud(name, box)
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    function b.Place()
        win:SetScale((sv[scaleKey] or 100) / 100)
        win:ClearAnchors()
        win:SetAnchor(CENTER, GuiRoot, CENTER, sv[xKey], sv[yKey])
    end
    function b.Show(shown)
        local moving = sv.moving == true
        win:SetMouseEnabled(moving)
        win:SetMovable(moving)
        b.hud.Set(true, moving)
        box:SetHidden(not (shown or moving))
    end
    b.Place()
    return b
end

------------------------------------------------------------------------------
-- Windows: the Fury window look (LibFury T.Window), a title, a close button, Esc closes it.
-- DT.Lines(win) fills a scrolling body with lines of text.
------------------------------------------------------------------------------
function DT.NewWindow(name, w, h, title, scroll)
    local T = DT.Theme
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(w, h)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local label = DT.Label(name .. "Title", win, 26, T.TEXT)
    label:SetFont(T.Font(T.FONT_TITLE))
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
    label:SetText(title)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() SCENE_MANAGER:HideTopLevel(win) end)
    T.Window(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    if scroll then
        local body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
        body:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 62)
        body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -(scroll or 20))
        win.child = body:GetNamedChild("ScrollChild")
        win.lineWidth = w - 64
        win.lineCount = 0
    end
    return win
end

function DT.ShowWindow(win)
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
    DT.Theme.OnTop(win)
end

-- Lines in a window's scrolling body. kind: "title" (blue heading), "sub" (grey), "good", "bad",
-- "warn" or nil (plain).
local LINE_LOOK = { title = "BLUE", sub = "SUB", good = "GOOD", bad = "BAD", warn = "WARN" }
function DT.Lines(win)
    local T = DT.Theme
    local prefix = win:GetName() .. "Line"
    local index, previous = 0, nil
    local lines = {}
    win.extras = win.extras or {}
    win.lineRun = (win.lineRun or 0) + 1
    function lines.Add(text, kind, gap)
        index = index + 1
        local label = WINDOW_MANAGER:GetControlByName(prefix .. index)
            or WINDOW_MANAGER:CreateControl(prefix .. index, win.child, CT_LABEL)
        label:SetWidth(win.lineWidth)
        label:SetFont(kind == "title" and T.Font(T.FONT_SECTION) or T.Font(LibFury.FONT_18))
        T.Paint(label, T[LINE_LOOK[kind] or "TEXT"])
        label:SetText(text)
        label:SetHidden(false)
        label:ClearAnchors()
        if previous then
            label:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap or (kind == "title" and 16 or 4))
        else
            label:SetAnchor(TOPLEFT, win.child, TOPLEFT, 0, 0)
        end
        previous = label
    end
    -- A control of your own (a graph, a row of buttons) as the next line.
    function lines.Control(control, gap)
        control:SetHidden(false)
        control:ClearAnchors()
        if previous then
            control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap or 8)
        else
            control:SetAnchor(TOPLEFT, win.child, TOPLEFT, 0, 0)
        end
        previous = control
        win.extras[control] = index
        control.furyLineRun = win.lineRun
    end
    function lines.Done()
        for control in pairs(win.extras) do
            if control.furyLineRun ~= win.lineRun then control:SetHidden(true) end
        end
        for i = index + 1, win.lineCount do
            local label = WINDOW_MANAGER:GetControlByName(prefix .. i)
            if label then label:SetHidden(true) end
        end
        win.lineCount = math.max(win.lineCount, index)
    end
    return lines
end

------------------------------------------------------------------------------
-- Moving the boxes: the shared "Move my windows" screen of every Fury addon (LibFury).
------------------------------------------------------------------------------
local REFRESH = {}   -- every part's refresh, filled by the part's file
function DT.OnRefresh(fn) REFRESH[#REFRESH + 1] = fn end
function DT.RefreshAll()
    for _, fn in ipairs(REFRESH) do fn() end
end

-- 2026.12.22.02 (Albert Q247, the freeze at login, same as the Healer Toolset): at load the boxes
-- are made one per step right after the load instead of all in the load itself. (Made the first
-- time a box shows would move it to the start of a fight for boxes that show only in combat.)
local refreshTask
function DT.RefreshInSteps()
    refreshTask = refreshTask or LibAsync:Create(DT.name .. "FirstRefresh")
    local i = 0
    refreshTask:Call(function()
        i = i + 1
        local fn = REFRESH[i]
        if not fn then return false end
        fn()
        return true
    end)
end

function DT.SetMoving(on)
    sv.moving = on
    DT.RefreshAll()
end

-- Your group role is Damage (picked in the group finder; in a group, the role the group sees).
function DT.IsDpsRole()
    if GetSelectedLFGRole() == LFG_ROLE_DPS then return true end
    return IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") == LFG_ROLE_DPS
end

-- A box's "Only when my group role is Damage" switch lets it show (true when the switch is off).
-- 2026.12.21.04: with "Follow my group role" on (two or more Fury role toolsets installed), every
-- box follows your role, whatever its own switch says.
function DT.RoleOk(field)
    if LibFury.Roles.Follow() then return DT.IsDpsRole() end
    return not sv[field] or DT.IsDpsRole()
end
LibFury.Roles.Register("dps", {
    show = function() DT.ShowPage() end,
    hide = function() DT.HidePage() end,
    refresh = function() DT.RefreshAll() end,
    -- One fight, every side: this toolset's lines about a saved fight, for the other toolsets.
    fight = function(from, to) return DT.Fights.Side(from, to) end,
    open = function(from, to) return DT.Fights.Open(from, to) end,
    -- The newest card of the account that is logged in, for "Your cards in every role".
    card = function()
        local me = GetDisplayName()
        for _, card in ipairs(DT.SV().cards) do
            if card.account == me then return { tier = card.tier, time = card.time, code = card.code, verify = "/fdps verify" } end
        end
    end,
    check = function(code, account) return DT.Test.CheckText(code, account) end,
})

function DT.ResetPlaces()
    for _, key in ipairs({ "alertsX", "alertsY", "debX", "debY", "keepX", "keepY", "rhythmX", "rhythmY", "setsX", "setsY" }) do
        sv[key] = defaults[key]
    end
    DT.RefreshAll()
    DT.Msg(GetString(SI_FURYSDPSTOOLSET_BOXES_ARE_BACK))
end

------------------------------------------------------------------------------
-- Where are you as a damage dealer? Three steps, picked in Start here and the settings. A step
-- turns nothing on (2026.12.21.03): its switches say (suggested) in Start here, and a later step
-- has everything in the steps before it.
------------------------------------------------------------------------------
DT.STEPS = {
    { key = "start",   name = GetString(SI_FURYSDPSTOOLSET_STEP_STARTING_OUT),
      text = GetString(SI_FURYSDPSTOOLSET_STEP_STARTING_OUT_TEXT),
      on = { "rhythmOn", "fightsOn", "fightsOpen" } },
    { key = "dungeon", name = GetString(SI_FURYSDPSTOOLSET_STEP_DUNGEONS),
      text = GetString(SI_FURYSDPSTOOLSET_STEP_DUNGEONS_TEXT),
      on = { "keepOn", "alertsOn" } },
    { key = "trial",   name = GetString(SI_LIBFURY_W_TRIALS),
      text = GetString(SI_FURYSDPSTOOLSET_STEP_TRIALS_TEXT),
      on = { "alertPotion", "debOn", "setsOn" } },
}

function DT.PickStep(index)
    local step = DT.STEPS[index]
    if not step then return end
    -- 2026.12.21 (Albert): picking a step turns nothing on. Start here marks that step's switches
    -- with (suggested), and every switch is your own click.
    sv.step = step.key
    DT.RefreshPage()
    DT.Msg(string.format(GetString(SI_FURYSDPSTOOLSET_STEP_DONE), step.name))
end

-- True when the step you picked (or an earlier one) suggests this switch. Before you pick, the
-- first step's switches are the suggested ones.
function DT.StepSuggests(field)
    for _, step in ipairs(DT.STEPS) do
        for _, key in ipairs(step.on) do
            if key == field then return true end
        end
        if step.key == sv.step or not sv.step then return false end
    end
    return false
end

-- True when any step suggests this switch.
function DT.InAStep(field)
    for _, step in ipairs(DT.STEPS) do
        for _, key in ipairs(step.on) do
            if key == field then return true end
        end
    end
    return false
end

------------------------------------------------------------------------------
-- What each part does: one page on how the addon works (LibFury T.StartPage), /fdps guide.
-- Start here itself is the walkthrough in Walkthrough.lua.
------------------------------------------------------------------------------
DT.START_SECTIONS = {
    { title = GetString(SI_FURYSDPSTOOLSET_GUIDE_1_TITLE), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_1_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_1_B), GetString(SI_FURYSDPSTOOLSET_GUIDE_1_C) } },
    { title = GetString(SI_FURYSDPSTOOLSET_RHYTHM), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_2_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_2_B) } },
    { title = GetString(SI_FURYSDPSTOOLSET_KEEP_TITLE), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_3_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_3_B) } },
    { title = GetString(SI_FURYSDPSTOOLSET_ALERTS), lines = { GetString(SI_FURYSDPSTOOLSET_GUIDE_4_A) } },
    { title = GetString(SI_FURYSDPSTOOLSET_FIGHTS), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_5_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_5_B) } },
    { title = GetString(SI_FURYSDPSTOOLSET_DPS_TEST), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_6_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_6_B), GetString(SI_FURYSDPSTOOLSET_GUIDE_6_C) } },
    { title = GetString(SI_FURYSDPSTOOLSET_GUIDE_7_TITLE), lines = { GetString(SI_FURYSDPSTOOLSET_GUIDE_7_A) } },
}

local startReady = false
function DT.ShowGuide()
    local win = FurysDPSToolset_StartHere
    local T = DT.Theme
    T.StartPage(win, GetString(SI_FURYSDPSTOOLSET_GUIDE_INTRO), DT.START_SECTIONS)
    if not startReady then
        startReady = true
        T.SetTitle(win, DT.title, DT.version)
        local gear = T.Gear(win, win:GetNamedChild("Close"), DT.OpenSettings, GetString(SI_FURYSDPSTOOLSET_SETTINGS_TIP))
        T.TitleIcons(win, gear)
    end
end

function DT.HideGuide()
    SCENE_MANAGER:HideTopLevel(FurysDPSToolset_StartHere)
end

-- The DPS Toolset window (/fdps, the Command Center icon). The first time it opens, the Start
-- here walkthrough opens over it.
function DT.ShowStart()
    DT.HideGuide()
    DT.ShowPage()
    if sv.alphaPending then
        DT.ShowAlpha()
    elseif sv.walkthroughPending then
        DT.ShowWalkthrough()
    end
end

-- Alpha test (Albert 2026-12-21): once, before Start here, a short note that the addon is still
-- being built and asks damage dealers for feedback, with a button to the comments. Start here
-- follows either way. The same pop-up as Healer Toolset's.
DT.COMMENTS_URL = "https://www.esoui.com/downloads/info5271.html#comments"
function DT.ShowAlpha()
    sv.alphaPending = false   -- false, not nil: a nil is refilled with the default
    local function Next()
        if sv.walkthroughPending then DT.ShowWalkthrough() end
    end
    DT.Theme.Confirm(GetString(SI_FURYSDPSTOOLSET_ALPHA_TITLE), GetString(SI_FURYSDPSTOOLSET_ALPHA_TEXT),
        GetString(SI_FURYSDPSTOOLSET_ALPHA_OPEN),
        function() RequestOpenUnsafeURL(DT.COMMENTS_URL) Next() end, Next)
end

------------------------------------------------------------------------------
-- Slash commands: /furydps, and /fdps when no other addon has it. The same sub-commands as
-- Fury's other role toolsets.
------------------------------------------------------------------------------
local function Help()
    DT.Msg(string.format(GetString(SI_LIBFURY_W_N_VN_COMMANDS_2), DT.title, DT.version))
    for _, id in ipairs({ SI_FURYSDPSTOOLSET_HELP_MAIN, SI_FURYSDPSTOOLSET_HELP_START, SI_FURYSDPSTOOLSET_HELP_GUIDE,
        SI_FURYSDPSTOOLSET_HELP_SETTINGS, SI_FURYSDPSTOOLSET_HELP_FIGHT, SI_FURYSDPSTOOLSET_HELP_TEST, SI_FURYSDPSTOOLSET_HELP_CARD,
        SI_FURYSDPSTOOLSET_HELP_VERIFY, SI_FURYSDPSTOOLSET_HELP_MOVE, SI_FURYSDPSTOOLSET_HELP_SKILLS }) do
        DT.Msg(GetString(id))
    end
end

local function Slash(args)
    local first, rest = string.match(args or "", "^%s*(%S*)%s*(.-)%s*$")
    local cmd = zo_strlower(first or "")
    if cmd == "verify" then
        DT.Test.Verify(rest)
    elseif cmd == "" then
        DT.ShowStart()
    elseif cmd == "start" then
        DT.ShowWalkthrough()
    elseif cmd == "guide" then
        DT.ShowGuide()
    elseif cmd == "settings" then
        DT.OpenSettings()
    elseif cmd == "fight" or cmd == "fights" then
        DT.ShowPage("fights")
    elseif cmd == "test" then
        DT.ShowPage("test")
    elseif cmd == "card" then
        DT.Test.ShowLastCard()
    elseif cmd == "move" then
        if DT.Theme.IsMoving() then DT.Theme.StopMoving() else DT.Theme.StartMoving() end
    elseif cmd == "skills" then
        DT.PrintSkills()
    elseif DT.Theme.SlashWord(cmd) then
        return
    else
        Help()
    end
end

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(DT.name, EVENT_PLAYER_ACTIVATED)
    DT.Theme.Welcome(sv, "welcomed", GetString(SI_FURYSDPSTOOLSET_WELCOME))
    -- The "Before the pull" tile in Fury's Command Center (an optional addon), shared with the
    -- other role toolsets through LibFury.
    if FurysCommandCenter then LibFury.Ready:Tile(FurysCommandCenter, DT.Theme.MENU_NAME) end
end

local function OnAddOnLoaded(_, name)
    if name ~= DT.name then return end
    EVENT_MANAGER:UnregisterForEvent(DT.name, EVENT_ADD_ON_LOADED)
    -- "All characters" or "This character only" (LibFury.Characters). Cards stay shared.
    sv, DT.chars = LibFury.Characters(DT.Theme, DT.Theme.SavedVars("FurysDPSToolset_SV"),
        { title = DT.title, keep = { "cards" }, panel = function() return DT.settingsPanel end })
    for key, value in pairs(defaults) do
        if sv[key] == nil then
            if type(value) == "table" then sv[key] = {} else sv[key] = value end
        end
    end
    sv.moving = false
    DT.Theme.AddMover(DT.SetMoving)

    DT.InitSettings()
    DT.RefreshInSteps()

    DT.Theme.Slash(Slash, "/furydps", "/fdps")
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
