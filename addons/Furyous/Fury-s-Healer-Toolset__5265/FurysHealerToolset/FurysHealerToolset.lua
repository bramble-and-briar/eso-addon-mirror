-- Fury's Healer Toolset
-- Tools for healers, each one a switch on the settings page. Nothing runs until you turn it on.
--
--   Skills.lua     what your slotted skills and worn sets give: heals over time, buffs, debuffs,
--                  synergies (read from the game's own skill and set text)
--   Fight.lua      one reader for the fight: your casts and heals, overheal, group health, deaths
--   Alerts.lua     a box of alerts: low health, cleanse, dead, running dry, buff dropping, heavy hits
--   Keep.lua       what you keep up this fight, and the overheal trackers
--   Grid.lua       who in the group has which group buff
--   Resources.lua  your magicka, stamina and ultimate, and the horn
--   Summary.lua    the fight summary with the death review
--   Test.lua       the Healer Qualification test and card
--   Settings.lua   the settings page

FurysHealerToolset = {}
local HT = FurysHealerToolset

HT.name    = "FurysHealerToolset"
HT.title   = "Fury's Healer Toolset"
HT.version = "2026.12.20.10"

local defaults = {
    welcomed = false,
    alphaPending = true,        -- the Alpha test pop-up shows once, before Start here
    walkthroughPending = true,  -- Start here opens over the window the first time it opens
    moving = false,             -- the boxes can be dragged (never saved on: see OnAddOnLoaded)
    namesAs = "account",        -- players by "account" (@name) or "character"

    -- Alerts
    alertsOn = false,
    alertLow = true,            -- low health
    lowSelf = 35, lowTank = 50, lowOther = 40,   -- % of max health
    alertCleanse = true,        -- a group member has a harmful effect you can cleanse
    cleanseNeedSkill = true,    -- only when you have a cleanse slotted
    alertDead = true,           -- a group member is dead
    alertDry = true,            -- your magicka or stamina is low
    dryPct = 20,
    alertDrop = true,           -- one of your buffs or heals over time is about to drop
    alertRange = true,          -- how many group members are out of your heal range
    heavySelf = false,          -- heavy hit coming at you
    heavyGroup = false,         -- heavy hit coming at a group member
    heavyMinMs = 1000,          -- shortest cast time that counts as a heavy hit
    heavySound = false,
    heavySoundKey = "DUEL_BOUNDARY_WARNING",
    alertsHealerOnly = false,   -- only while your group role is Healer
    alertsScale = 100,
    alertsX = 0, alertsY = -260,

    -- What you keep up
    keepOn = false,
    keepCombatOnly = true,
    keepHealerOnly = false,
    keepHots = true, keepBuffs = true, keepDebuffs = true, keepSynergies = true, keepSets = true,
    ohVerve = false, ohCure = false, ohMaelstrom = false, ohOverflow = false,   -- overheal trackers
    keepScale = 100,
    keepX = 420, keepY = 60,

    -- Group buffs
    gridOn = false,
    gridCols = {},              -- key = true for a column turned on (empty at first: the defaults)
    gridHealerOnly = false,
    gridScale = 100,
    gridX = 420, gridY = -200,

    -- Resources
    resOn = false,
    resCombatOnly = false,
    resHealerOnly = false,
    resScale = 100,
    resX = -420, resY = 200,

    -- Fight summary
    summaryOn = false,          -- keep fights for the summary
    summaryOpen = false,        -- open the summary after a fight
    summaryBossOnly = true,
    summaryHealerOnly = false,  -- keep fights only while your group role is Healer
    summaryMinSeconds = 20,
    fights = {},                -- newest first, up to 10

    -- Test
    cards = {},                 -- Healer Qualification Cards, newest first
    cardCount = 0,
}
HT.defaults = defaults

local sv
function HT.SV() return sv end

function HT.Msg(text) HT.Theme.Chat(text) end

------------------------------------------------------------------------------
-- Names of players: @account (the default) or character, from a unit tag.
------------------------------------------------------------------------------
function HT.Who(tag)
    if sv.namesAs == "character" then return zo_strformat("<<1>>", GetUnitName(tag)) end
    local account = GetUnitDisplayName(tag)
    if account == "" then return zo_strformat("<<1>>", GetUnitName(tag)) end
    return account
end

-- The group's tags, or just "player" when you are alone.
local SOLO = { "player" }
function HT.GroupTags()
    local n = GetGroupSize()
    if n == 0 then return SOLO end
    local tags = {}
    for i = 1, n do tags[i] = GetGroupUnitTagByIndex(i) end
    return tags
end

function HT.IsTank(tag)
    return GetGroupMemberSelectedRole(tag) == LFG_ROLE_TANK
end

------------------------------------------------------------------------------
-- Boxes on the game screen (alerts, keep up, group buffs, resources). One way of making them:
-- a top-level window with the shared floating look (LibFury T.Hud), placed from the middle of
-- the screen, dragged while "Move my windows" is on, only on the game screen (never in menus).
------------------------------------------------------------------------------
function HT.Label(name, parent, size, color, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(HT.Theme.Font("$(ANTIQUE_FONT)|" .. (size or 16) .. "|soft-shadow-thin"))
    label:SetColor((color or HT.Theme.TEXT):UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

-- A bar: a dim back and a fill. bar.Set(share, color)
function HT.Bar(name, parent, w, h)
    local T = HT.Theme
    local bar = {}
    bar.back = T.Rect(name .. "Back", parent, T.STRIPE, DL_CONTROLS, 1)
    bar.back:SetDimensions(w, h)
    bar.fill = T.Rect(name .. "Fill", parent, T.GOOD, DL_CONTROLS, 2)
    bar.fill:SetHeight(h)
    bar.fill:SetAnchor(TOPLEFT, bar.back, TOPLEFT, 0, 0)
    bar.w = w
    function bar.Set(share, color)
        share = zo_clamp(share or 0, 0, 1)
        bar.fill:SetWidth(math.max(1, zo_round(bar.w * share)))
        bar.fill:SetHidden(share <= 0)
        if color then T.Paint(bar.fill, color) end
    end
    function bar.SetHidden(hidden)
        bar.back:SetHidden(hidden)
        bar.fill:SetHidden(hidden)
    end
    return bar
end

function HT.MakeBox(name, xKey, yKey, scaleKey)
    local T = HT.Theme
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
-- Windows (fight summary, test, card): the Fury window look (LibFury T.Window), a title, a close
-- button, Esc closes it. HT.Lines(win) fills a scrolling body with lines of text.
------------------------------------------------------------------------------
function HT.NewWindow(name, w, h, title, scroll)
    local T = HT.Theme
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(w, h)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local label = HT.Label(name .. "Title", win, 26, T.TEXT)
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

function HT.ShowWindow(win)
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
    HT.Theme.OnTop(win)
end

-- Lines in a window's scrolling body. kind: "title" (blue heading), "sub" (grey), "good", "bad",
-- or nil (plain).
local LINE_LOOK = { title = "BLUE", sub = "SUB", good = "GOOD", bad = "BAD", warn = "WARN" }
function HT.Lines(win)
    local T = HT.Theme
    local prefix = win:GetName() .. "Line"
    local index, previous = 0, nil
    local lines = {}
    function lines.Add(text, kind, gap)
        index = index + 1
        local label = WINDOW_MANAGER:GetControlByName(prefix .. index)
            or WINDOW_MANAGER:CreateControl(prefix .. index, win.child, CT_LABEL)
        label:SetWidth(win.lineWidth)
        label:SetFont(kind == "title" and T.Font(T.FONT_SECTION) or T.Font("$(ANTIQUE_FONT)|18|soft-shadow-thin"))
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
    function lines.Done()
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
local REFRESH = {}   -- every box's refresh, filled by the box files
function HT.OnRefresh(fn) REFRESH[#REFRESH + 1] = fn end
function HT.RefreshAll()
    for _, fn in ipairs(REFRESH) do fn() end
end

function HT.SetMoving(on)
    sv.moving = on
    HT.RefreshAll()
end

-- Your group role is Healer (picked in the group finder; in a group, the role the group sees).
function HT.IsHealerRole()
    if GetSelectedLFGRole() == LFG_ROLE_HEAL then return true end
    return IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") == LFG_ROLE_HEAL
end

-- A box's "Only when my group role is Healer" switch lets it show (true when the switch is off).
function HT.RoleOk(field)
    return not HT.SV()[field] or HT.IsHealerRole()
end

function HT.ResetPlaces()
    for _, key in ipairs({ "alertsX", "alertsY", "keepX", "keepY", "gridX", "gridY", "resX", "resY" }) do
        sv[key] = defaults[key]
    end
    HT.RefreshAll()
    HT.Msg(GetString(FURYSHEALERTOOLSET_BOXES_ARE_BACK_IN_THEIR_FIRST_PLACES))
end

------------------------------------------------------------------------------
-- Where are you as a healer? Three steps, picked in Start here and the settings. A step only turns
-- things ON (it never turns off what you picked yourself); a later step has everything earlier.
------------------------------------------------------------------------------
HT.STEPS = {
    { key = "start",   name = GetString(FURYSHEALERTOOLSET_STEP_STARTING_OUT),
      text = GetString(FURYSHEALERTOOLSET_STEP_STARTING_OUT_TEXT),
      on = { "alertsOn", "heavySelf", "keepOn", "resOn", "summaryOn", "summaryOpen" } },
    { key = "dungeon", name = GetString(FURYSHEALERTOOLSET_STEP_DUNGEONS),
      text = GetString(FURYSHEALERTOOLSET_STEP_DUNGEONS_TEXT),
      on = { "gridOn" } },
    { key = "trial",   name = GetString(FURYSHEALERTOOLSET_STEP_TRIALS),
      text = GetString(FURYSHEALERTOOLSET_STEP_TRIALS_TEXT),
      on = { "heavyGroup" } },
}

function HT.PickStep(index)
    local step = HT.STEPS[index]
    if not step then return end
    HT.Theme.Confirm(step.name, string.format(GetString(FURYSHEALERTOOLSET_STEP_CONFIRM), step.name),
        GetString(FURYSHEALERTOOLSET_TURN_THEM_ON),
        function()
            for i = 1, index do
                for _, key in ipairs(HT.STEPS[i].on) do sv[key] = true end
            end
            sv.step = step.key
            HT.RefreshAll()
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", HT.settingsPanel)
            HT.Msg(string.format(GetString(FURYSHEALERTOOLSET_STEP_DONE), step.name))
        end)
end

------------------------------------------------------------------------------
-- What each part does: one page on how the addon works (LibFury T.StartPage), /fheal guide. The same
-- sections are the Overview of the Healer Toolset window.
-- Start here itself is the walkthrough in Walkthrough.lua.
------------------------------------------------------------------------------
HT.START_SECTIONS = {
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_1_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_1_A), GetString(FURYSHEALERTOOLSET_GUIDE_1_B), GetString(FURYSHEALERTOOLSET_GUIDE_1_C) } },
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_2_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_2_A), GetString(FURYSHEALERTOOLSET_GUIDE_2_B), GetString(FURYSHEALERTOOLSET_GUIDE_2_C) } },
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_3_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_3_A), GetString(FURYSHEALERTOOLSET_GUIDE_3_B), GetString(FURYSHEALERTOOLSET_GUIDE_3_C) } },
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_4_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_4_A), GetString(FURYSHEALERTOOLSET_GUIDE_4_B) } },
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_5_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_5_A) } },
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_6_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_6_A), GetString(FURYSHEALERTOOLSET_GUIDE_6_B), GetString(FURYSHEALERTOOLSET_GUIDE_6_C) } },
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_7_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_7_A), GetString(FURYSHEALERTOOLSET_GUIDE_7_B) } },
    { title = GetString(FURYSHEALERTOOLSET_GUIDE_8_TITLE), lines = {
        GetString(FURYSHEALERTOOLSET_GUIDE_8_A) } },
}

local startReady = false
function HT.ShowGuide()
    local win = FurysHealerToolset_StartHere
    local T = HT.Theme
    T.StartPage(win, GetString(FURYSHEALERTOOLSET_GUIDE_INTRO), HT.START_SECTIONS)
    if not startReady then
        startReady = true
        T.SetTitle(win, HT.title, HT.version)
        local gear = T.Gear(win, win:GetNamedChild("Close"), HT.OpenSettings, GetString(FURYSHEALERTOOLSET_SETTINGS_TIP))
        T.TitleIcons(win, gear)
    end
end

-- The Healer Toolset window (/fheal, the Command Center icon): the healer page (Page.lua), like
-- Tank Toolset's tank page. The first time it opens, the Start here walkthrough opens over it.
function HT.ShowStart()
    HT.HideGuide()
    HT.ShowPage()
    if HT.SV().alphaPending then
        HT.ShowAlpha()
    elseif HT.SV().walkthroughPending then
        HT.ShowWalkthrough()
    end
end

-- Alpha test (Albert): once, before Start here, a short note that the addon is still being built
-- and asks healers for feedback, with a button to the comments. Start here follows either way.
HT.COMMENTS_URL = "https://github.com/AlbertHoffpauir/Furyshealertoolset/issues"
function HT.ShowAlpha()
    HT.SV().alphaPending = nil
    local function Next()
        if HT.SV().walkthroughPending then HT.ShowWalkthrough() end
    end
    HT.Theme.Confirm(GetString(FURYSHEALERTOOLSET_ALPHA_TITLE), GetString(FURYSHEALERTOOLSET_ALPHA_TEXT),
        GetString(FURYSHEALERTOOLSET_ALPHA_OPEN),
        function() RequestOpenUnsafeURL(HT.COMMENTS_URL) Next() end, Next)
end

function HT.HideGuide()
    SCENE_MANAGER:HideTopLevel(FurysHealerToolset_StartHere)
end

------------------------------------------------------------------------------
-- Slash commands: /furyheal, and /fheal when no other addon has it.
------------------------------------------------------------------------------
local function Help()
    HT.Msg(string.format(GetString(FURYSHEALERTOOLSET_HELP_TITLE), HT.title, HT.version))
    for _, id in ipairs({ FURYSHEALERTOOLSET_HELP_MAIN, FURYSHEALERTOOLSET_HELP_GUIDE, FURYSHEALERTOOLSET_HELP_PAGE, FURYSHEALERTOOLSET_HELP_SETTINGS, FURYSHEALERTOOLSET_HELP_FIGHT,
        FURYSHEALERTOOLSET_HELP_TEST, FURYSHEALERTOOLSET_HELP_CARD, FURYSHEALERTOOLSET_HELP_VERIFY,
        FURYSHEALERTOOLSET_HELP_MOVE, FURYSHEALERTOOLSET_HELP_SKILLS, FURYSHEALERTOOLSET_HELP_DEBUG }) do
        HT.Msg(GetString(id))
    end
end

local function Slash(args)
    local first, rest = string.match(args or "", "^%s*(%S*)%s*(.-)%s*$")
    local cmd = zo_strlower(first or "")
    if cmd == "verify" then
        HT.Test.Verify(rest)
    elseif cmd == "" then
        HT.ShowStart()
    elseif cmd == "start" then
        HT.ShowWalkthrough()
    elseif cmd == "guide" then
        HT.ShowGuide()
    elseif cmd == "settings" then
        HT.OpenSettings()
    elseif cmd == "fight" or cmd == "summary" then
        HT.ShowSummary()
    elseif cmd == "test" then
        HT.Test.ShowTest()
    elseif cmd == "card" then
        HT.Test.ShowLastCard()
    elseif cmd == "move" then
        if HT.Theme.IsMoving() then HT.Theme.StopMoving() else HT.Theme.StartMoving() end
    elseif cmd == "skills" then
        HT.PrintSkills()
    elseif cmd == "debug" then
        HT.ToggleDebug()
    else
        Help()
    end
end

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(HT.name, EVENT_PLAYER_ACTIVATED)
    HT.Theme.Welcome(sv, "welcomed", GetString(FURYSHEALERTOOLSET_WELCOME))
end

local function OnAddOnLoaded(_, name)
    if name ~= HT.name then return end
    EVENT_MANAGER:UnregisterForEvent(HT.name, EVENT_ADD_ON_LOADED)
    sv = HT.Theme.SavedVars("FurysHealerToolset_SV")
    for key, value in pairs(defaults) do
        if sv[key] == nil then
            if type(value) == "table" then sv[key] = {} else sv[key] = value end
        end
    end
    sv.moving = false
    HT.Theme.AddMover(HT.SetMoving)

    HT.InitSettings()
    HT.RefreshAll()

    HT.Theme.Slash(Slash, "/furyheal", "/fheal")
    EVENT_MANAGER:RegisterForEvent(HT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(HT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
