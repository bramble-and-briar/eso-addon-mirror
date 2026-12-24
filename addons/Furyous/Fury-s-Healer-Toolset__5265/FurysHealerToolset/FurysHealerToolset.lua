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
HT.version = "2026.12.23.05"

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
    alertsCombatOnly = false, alertsStay = false,
    alertsScale = 100,
    alertsX = 0, alertsY = -260,

    -- What you keep up
    keepOn = false,
    keepCombatOnly = true, keepStay = false,   -- Stay: after a fight the box stays until the next one
    keepHealerOnly = false,
    keepHots = true, keepBuffs = true, keepDebuffs = true, keepSynergies = true, keepSets = true,
    keepLapse = false, keepCasting = false, keepPotion = false, keepSynTaken = false,
    ohVerve = false, ohCure = false, ohMaelstrom = false, ohOverflow = false,   -- overheal trackers
    keepScale = 100,
    keepX = 420, keepY = 60,

    -- Group buffs
    gridOn = false,
    gridCols = {},              -- key = true for a column turned on (empty at first: the defaults)
    gridHealerOnly = false,
    gridCombatOnly = false, gridStay = false,
    gridOnlyMissing = false,   -- show only the members missing a buff (or out of range)
    gridScale = 100,
    gridX = 420, gridY = -200,

    -- Enemy debuffs
    debOn = false,
    debHealerOnly = false,
    debCombatOnly = false, debStay = false,
    debScale = 100,
    debX = -420, debY = -200,

    -- Your trackers (2026.12.22.03): effects you pick on the Trackers tab
    trkOn = false,
    trkCombatOnly = false, trkStay = false,
    trkHealerOnly = false,
    trkScale = 100,
    trkX = 0, trkY = 200,
    trackers = {},              -- { side = "self"/"group"/"enemy", name, icon, missing, mine, sound, combat }
                                -- trkSeen: the effects of the last fight (Trackers.lua), nil at first

    -- Set timers
    setsOn = false,
    setsCombatOnly = false, setsStay = false,
    setsHealerOnly = false,
    setsScale = 100,
    setsX = -420, setsY = 40,

    -- Resources
    resOn = false,
    resCombatOnly = false, resStay = false,
    resHealerOnly = false,
    resScale = 100,
    resX = -420, resY = 200,

    -- Fight summary
    summaryOn = false,          -- keep fights for the summary
    summaryOpen = false,        -- open the summary after a fight
    summaryBossOnly = true,
    summaryHealerOnly = false,  -- keep fights only while your group role is Healer
    summaryMinSeconds = 20,
    encounterLog = false,
    -- More facts (information only), one switch per line: fight summary lines, and xMundus in Setup check
    xBurst = false, xFirst = false, xOffBalance = false, xEnchant = false, xReach = false,
    xSpike = false, xUlt = false, xBig = false, xStacks = false, xArmor = false, xMundus = false,       -- turn the game's encounter log on in group dungeons and trials
    fights = {},                -- newest first, up to 10

    -- Test
    cards = {},                 -- Healer Qualification Cards, newest first
    cardCount = 0,
}
HT.defaults = defaults

-- More facts (information only): the fight summary's switches, one per line.
HT.X_REPORT = { "xBurst", "xFirst", "xOffBalance", "xEnchant", "xReach", "xSpike", "xUlt", "xBig", "xStacks", "xArmor" }
function HT.AnyFacts()
    local sv = HT.SV()
    for _, key in ipairs(HT.X_REPORT) do
        if sv[key] then return true end
    end
    return false
end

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
local LINE_LOOK = { title = "BLUE", sub = "SUB", good = "GOOD", bad = "BAD", warn = "WARN", link = "BLUE" }
function HT.Lines(win)
    local T = HT.Theme
    local prefix = win:GetName() .. "Line"
    local index, previous = 0, nil
    local lines = {}
    win.extras = win.extras or {}
    win.lineRun = (win.lineRun or 0) + 1
    lines.win = win
    -- A control of your own (a row of buttons) as the next line.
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
    -- url: the line is a link (Look it up): a click opens it after the game's own confirm.
    function lines.Add(text, kind, gap, url)
        index = index + 1
        local label = WINDOW_MANAGER:GetControlByName(prefix .. index)
            or WINDOW_MANAGER:CreateControl(prefix .. index, win.child, CT_LABEL)
        label:SetWidth(win.lineWidth)
        label:SetFont(kind == "title" and T.Font(T.FONT_SECTION) or T.Font(LibFury.FONT_18))
        T.Paint(label, T[LINE_LOOK[url and "link" or kind] or "TEXT"])
        label:SetText(text)
        label.furyUrl = url
        if url and not label.furyLinkReady then
            label.furyLinkReady = true
            label:SetHandler("OnMouseUp", function(self, button, upInside)
                if upInside and button == MOUSE_BUTTON_INDEX_LEFT and self.furyUrl then RequestOpenUnsafeURL(self.furyUrl) end
            end, "FurysHealerToolset_LookUp")
        end
        label:SetMouseEnabled(url ~= nil)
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
local REFRESH = {}   -- every box's refresh, filled by the box files
function HT.OnRefresh(fn) REFRESH[#REFRESH + 1] = fn end
function HT.RefreshAll()
    for _, fn in ipairs(REFRESH) do fn() end
end

-- 2026.12.22.04 (Albert Q243 A4, the freeze at login): at load the boxes are made one per step
-- right after the load instead of all in the load itself. (Made the first time a box shows would
-- move it to the start of a fight for boxes that show only in combat.)
local refreshTask
function HT.RefreshInSteps()
    refreshTask = refreshTask or LibAsync:Create(HT.name .. "FirstRefresh")
    local i = 0
    refreshTask:Call(function()
        i = i + 1
        local fn = REFRESH[i]
        if not fn then return false end
        fn()
        return true
    end)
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
-- 2026.12.21.11: with "Follow my group role" on (two or more Fury role toolsets installed), every
-- box follows your role, whatever its own switch says.
function HT.RoleOk(field)
    if LibFury.Roles.Follow() then return HT.IsHealerRole() end
    return not HT.SV()[field] or HT.IsHealerRole()
end
LibFury.Roles.Register("healer", {
    show = function() HT.ShowPage() end,
    hide = function() HT.HidePage() end,
    refresh = function() HT.RefreshAll() end,
    -- One fight, every side: this toolset's lines about a saved fight, for the other toolsets.
    fight = function(from, to) return HT.Fights.Side(from, to) end,
    open = function(from, to) return HT.Fights.Open(from, to) end,
    -- The newest card of the account that is logged in, for "Your cards in every role".
    card = function()
        local me = GetDisplayName()
        for _, card in ipairs(HT.SV().cards) do
            if card.account == me then return { tier = card.tier, time = card.time, code = card.code, verify = "/fheal verify" } end
        end
    end,
    check = function(code, account) return HT.Test.CheckText(code, account) end,
})

-- The same four "when it shows" switches on every box (as in Tank and DPS Toolset): Only in
-- combat, Only when my group role is Healer, Stay up after a fight, and the size. key is the
-- box's prefix in the saved settings (alerts, keep, grid, deb, sets, res).
local hadFight = false
function HT.WhenOk(key)
    local s = HT.SV()
    if not HT.RoleOk(key .. "HealerOnly") then return false end
    if not s[key .. "CombatOnly"] or IsUnitInCombat("player") then return true end
    return s[key .. "Stay"] and hadFight
end
function HT.NoteFightEnded() hadFight = true end

function HT.ResetPlaces()
    for _, key in ipairs({ "alertsX", "alertsY", "keepX", "keepY", "gridX", "gridY", "resX", "resY", "debX", "debY", "setsX", "setsY", "trkX", "trkY" }) do
        sv[key] = defaults[key]
    end
    HT.RefreshAll()
    HT.Msg(GetString(SI_FURYSHEALERTOOLSET_BOXES_ARE_BACK_IN_THEIR_FIRST_PLACES))
end

------------------------------------------------------------------------------
-- Where are you as a healer? Three steps, picked in Start here and the settings. A step turns nothing
-- on (2026.12.21.10): its switches say (suggested) in Start here, and a later step has everything
-- in the steps before it.
------------------------------------------------------------------------------
HT.STEPS = {
    { key = "start",   name = GetString(SI_FURYSHEALERTOOLSET_STEP_STARTING_OUT),
      text = GetString(SI_FURYSHEALERTOOLSET_STEP_STARTING_OUT_TEXT),
      on = { "alertsOn", "heavySelf", "keepOn", "keepLapse", "resOn", "summaryOn", "summaryOpen" } },
    { key = "dungeon", name = GetString(SI_FURYSHEALERTOOLSET_STEP_DUNGEONS),
      text = GetString(SI_FURYSHEALERTOOLSET_STEP_DUNGEONS_TEXT),
      on = { "gridOn", "debOn", "keepCasting" } },
    { key = "trial",   name = GetString(SI_LIBFURY_W_TRIALS),
      text = GetString(SI_FURYSHEALERTOOLSET_STEP_TRIALS_TEXT),
      on = { "heavyGroup", "setsOn", "keepPotion", "keepSynTaken", "trkOn" } },
}

function HT.PickStep(index)
    local step = HT.STEPS[index]
    if not step then return end
    -- 2026.12.21 (Albert): picking a step turns nothing on. Start here marks that step's switches
    -- with (suggested), and every switch is your own click.
    sv.step = step.key
    HT.RefreshPage("overview")
    HT.RefreshPage("learn")
    HT.Msg(string.format(GetString(SI_FURYSHEALERTOOLSET_STEP_DONE), step.name))
end

-- True when the step you picked (or an earlier one) suggests this switch. Before you pick, the
-- first step's switches are the suggested ones.
function HT.StepSuggests(field)
    for _, step in ipairs(HT.STEPS) do
        for _, key in ipairs(step.on) do
            if key == field then return true end
        end
        if step.key == sv.step or not sv.step then return false end
    end
    return false
end

-- True when any step suggests this switch.
function HT.InAStep(field)
    for _, step in ipairs(HT.STEPS) do
        for _, key in ipairs(step.on) do
            if key == field then return true end
        end
    end
    return false
end

------------------------------------------------------------------------------
-- What each part does: one page on how the addon works (LibFury T.StartPage), /fheal guide. The same
-- sections are the Overview of the Healer Toolset window.
-- Start here itself is the walkthrough in Walkthrough.lua.
------------------------------------------------------------------------------
HT.START_SECTIONS = {
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_1_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_1_A), GetString(SI_FURYSHEALERTOOLSET_GUIDE_1_B), GetString(SI_FURYSHEALERTOOLSET_GUIDE_1_C) } },
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_2_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_2_A), GetString(SI_FURYSHEALERTOOLSET_GUIDE_2_B), GetString(SI_FURYSHEALERTOOLSET_GUIDE_2_C) } },
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_3_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_3_A), GetString(SI_FURYSHEALERTOOLSET_GUIDE_3_B), GetString(SI_FURYSHEALERTOOLSET_GUIDE_3_C) } },
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_4_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_4_A), GetString(SI_FURYSHEALERTOOLSET_GUIDE_4_B) } },
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_5_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_5_A) } },
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_6_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_6_A), GetString(SI_FURYSHEALERTOOLSET_GUIDE_6_B), GetString(SI_FURYSHEALERTOOLSET_GUIDE_6_C) } },
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_7_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_7_A), GetString(SI_FURYSHEALERTOOLSET_GUIDE_7_B) } },
    { title = GetString(SI_FURYSHEALERTOOLSET_GUIDE_8_TITLE), lines = {
        GetString(SI_FURYSHEALERTOOLSET_GUIDE_8_A) } },
}

local startReady = false
function HT.ShowGuide()
    local win = FurysHealerToolset_StartHere
    local T = HT.Theme
    T.StartPage(win, GetString(SI_FURYSHEALERTOOLSET_GUIDE_INTRO), HT.START_SECTIONS)
    if not startReady then
        startReady = true
        T.SetTitle(win, HT.title, HT.version)
        local gear = T.Gear(win, win:GetNamedChild("Close"), HT.OpenSettings, GetString(SI_FURYSHEALERTOOLSET_SETTINGS_TIP))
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
HT.COMMENTS_URL = "https://www.esoui.com/downloads/info5265-FurysHealerToolset.html#comments"
function HT.ShowAlpha()
    HT.SV().alphaPending = false   -- false, not nil: the start-up loop refills a nil with the default
    local function Next()
        if HT.SV().walkthroughPending then HT.ShowWalkthrough() end
    end
    HT.Theme.Confirm(GetString(SI_FURYSHEALERTOOLSET_ALPHA_TITLE), GetString(SI_FURYSHEALERTOOLSET_ALPHA_TEXT),
        GetString(SI_FURYSHEALERTOOLSET_ALPHA_OPEN),
        function() RequestOpenUnsafeURL(HT.COMMENTS_URL) Next() end, Next)
end

function HT.HideGuide()
    SCENE_MANAGER:HideTopLevel(FurysHealerToolset_StartHere)
end

------------------------------------------------------------------------------
-- Slash commands: /furyheal, and /fheal when no other addon has it.
------------------------------------------------------------------------------
local function Help()
    HT.Msg(string.format(GetString(SI_LIBFURY_W_N_VN_COMMANDS_2), HT.title, HT.version))
    for _, id in ipairs({ SI_FURYSHEALERTOOLSET_HELP_MAIN, SI_FURYSHEALERTOOLSET_HELP_GUIDE, SI_FURYSHEALERTOOLSET_HELP_PAGE, SI_FURYSHEALERTOOLSET_HELP_SETTINGS, SI_FURYSHEALERTOOLSET_HELP_FIGHT,
        SI_FURYSHEALERTOOLSET_HELP_TEST, SI_FURYSHEALERTOOLSET_HELP_TRACKERS, SI_FURYSHEALERTOOLSET_HELP_CARD, SI_FURYSHEALERTOOLSET_HELP_VERIFY,
        SI_FURYSHEALERTOOLSET_HELP_MOVE, SI_FURYSHEALERTOOLSET_HELP_SKILLS, SI_FURYSHEALERTOOLSET_HELP_IDS, SI_FURYSHEALERTOOLSET_HELP_DEBUG }) do
        HT.Msg(GetString(id))
    end
end

-- /fheal move and the Move my boxes key: starts dragging the boxes, or ends it.
function HT.ToggleMove()
    if HT.Theme.IsMoving() then HT.Theme.StopMoving() else HT.Theme.StartMoving() end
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
    elseif cmd == "fight" or cmd == "fights" or cmd == "summary" then
        HT.ShowSummary()
    elseif cmd == "test" then
        HT.Test.ShowTest()
    elseif cmd == "trackers" then
        HT.ShowPage("trackers")
    elseif cmd == "card" then
        HT.Test.ShowLastCard()
    elseif cmd == "move" then
        HT.ToggleMove()
    elseif cmd == "skills" then
        HT.PrintSkills()
    elseif cmd == "ids" then
        HT.CheckEffectIds()
    elseif cmd == "debug" then
        HT.ToggleDebug()
    elseif HT.Theme.SlashWord(cmd) then
        return
    else
        Help()
    end
end

------------------------------------------------------------------------------
-- Encounter log: with the switch on, the game's encounter log turns on in group dungeons and
-- trials (for players who upload their logs) and back off when you leave, if this turned it on.
------------------------------------------------------------------------------
-- sv.logByUs remembers (over /reloadui) that this turned the log on.
local function LogOff()
    if sv.logByUs then
        sv.logByUs = nil
        if IsEncounterLogEnabled() then
            SetEncounterLogEnabled(false)
            HT.Msg(GetString(SI_FURYSHEALERTOOLSET_ENCLOG_OFF))
        end
    end
end

-- 2026.12.21.08: the log is turned on once per dungeon or trial you enter (the zone is
-- remembered), so turning it off yourself inside sticks until you leave; it was turned on again on
-- every settings refresh and every loading screen.
local logListening, logZone = nil, nil   -- nil: the first refresh always acts
local function EncounterLog()
    if not sv.encounterLog then return end
    -- A group dungeon (it has a difficulty) or a trial; not delves or public dungeons.
    local instance = GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE or IsPlayerInRaid()
    if instance then
        local zone = GetZoneId(GetUnitZoneIndex("player"))
        if zone == logZone then return end
        logZone = zone
        if not IsEncounterLogEnabled() then
            SetEncounterLogEnabled(true)
            sv.logByUs = true
            HT.Msg(GetString(SI_FURYSHEALERTOOLSET_ENCLOG_ON))
        end
    else
        logZone = nil
        LogOff()
    end
end

-- Listen for zone changes only while the switch is on; turning it on acts right away, turning it
-- off turns the log back off if this turned it on. Only when the switch changes, not on every refresh.
HT.OnRefresh(function()
    local on = sv.encounterLog == true
    if on == logListening then return end
    logListening = on
    if on then
        EVENT_MANAGER:RegisterForEvent(HT.name .. "Log", EVENT_PLAYER_ACTIVATED, EncounterLog)
        EncounterLog()
    else
        EVENT_MANAGER:UnregisterForEvent(HT.name .. "Log", EVENT_PLAYER_ACTIVATED)
        logZone = nil
        LogOff()
    end
end)

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(HT.name, EVENT_PLAYER_ACTIVATED)
    HT.Theme.Welcome(sv, "welcomed", GetString(SI_FURYSHEALERTOOLSET_WELCOME))
    -- 2026.12.21.04 (Command Center review B1): the "Before the pull" tile in Fury's Command Center
    -- (an optional addon), shared with Tank Toolset through LibFury: food, mundus, empty skill and
    -- champion slots, only while you queue or are grouped in a dungeon or trial.
    if FurysCommandCenter then LibFury.Ready:Tile(FurysCommandCenter, HT.Theme.MENU_NAME) end
end

local function OnAddOnLoaded(_, name)
    if name ~= HT.name then return end
    EVENT_MANAGER:UnregisterForEvent(HT.name, EVENT_ADD_ON_LOADED)
    -- "All characters" or "This character only" (LibFury.Characters). Cards stay shared.
    sv, HT.chars = LibFury.Characters(HT.Theme, HT.Theme.SavedVars("FurysHealerToolset_SV"),
        { title = HT.title, keep = { "cards" }, panel = function() return HT.settingsPanel end })
    for key, value in pairs(defaults) do
        if sv[key] == nil then
            if type(value) == "table" then sv[key] = {} else sv[key] = value end
        end
    end
    sv.moving = false
    HT.Theme.AddMover(HT.SetMoving)

    HT.InitSettings()
    HT.RefreshInSteps()

    HT.Theme.Slash(Slash, "/furyheal", "/fheal")
    EVENT_MANAGER:RegisterForEvent(HT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(HT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
