-- Fury's DPS Toolset - the DPS Toolset window (/fdps, the Command Center icon). Start here and
-- the settings gear sit in the title bar. Five tabs, the same shape as Fury's other role toolsets:
--   Overview      (refreshes once a second while open) your group role and step, what your bars
--                 hold, which parts are on, your last fight and card
--   Setup check   (Setup.lua) read when the tab opens or on Check again
--   Fights        (Fights.lua) saved fights, one at a time, with their two sheets
--   Test          (Test.lua) the DPS Qualification test
--   Learn         (Learn.lua)

local DT = FurysDPSToolset

local NAME = "FurysDPSToolset_Page"
local TICK = 1000
local win
local looping = false
local tab = "overview"
local tabs, buttons = {}, {}

local function RoleName()
    local role = IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") or GetSelectedLFGRole()
    if not role or role == LFG_ROLE_INVALID then return "-" end
    return GetString("SI_LFGROLE", role)
end

local function FillOverview(L, line)
    local T = DT.Theme
    local sv = DT.SV()
    L.Add(GetString(SI_FURYSDPSTOOLSET_PAGE_YOU), "title")
    L.Add(string.format(line, GetString(SI_LIBFURY_W_GROUP_ROLE), RoleName()))
    local stepName
    for _, step in ipairs(DT.STEPS) do
        if step.key == sv.step then stepName = step.name end
    end
    if stepName then
        L.Add(string.format(line, GetString(SI_FURYSDPSTOOLSET_WHERE_ARE_YOU), stepName))
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_PAGE_NO_STEP), "sub")
    end
    if sv.heavyBuild then L.Add(GetString(SI_FURYSDPSTOOLSET_HEAVY_BUILD), "sub") end

    L.Add(GetString(SI_FURYSDPSTOOLSET_SETUP_BARS), "title")
    local sk = DT.Skills.Cached()
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_PAGE_BARS), #sk.rows, sk.line and 1 or 0, sk.ults))
    if sk.ults > 0 then L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_SKILLS_ULT_COST), sk.ultCost), "sub") end

    L.Add(GetString(SI_FURYSDPSTOOLSET_PAGE_PARTS), "title")
    local parts = {
        { sv.alertsOn, SI_FURYSDPSTOOLSET_ALERTS }, { sv.fightsOn, SI_FURYSDPSTOOLSET_FIGHTS },
        { sv.rhythmOn, SI_FURYSDPSTOOLSET_RHYTHM }, { sv.keepOn, SI_FURYSDPSTOOLSET_KEEP_TITLE },
    }
    for _, part in ipairs(parts) do
        L.Add(string.format(line, GetString(part[2]), GetString(part[1] and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)),
            part[1] and "good" or "sub")
    end

    L.Add(GetString(SI_FURYSDPSTOOLSET_PAGE_LAST_FIGHT), "title")
    local rec = DT.Fight.Last() or sv.fights[1]
    if rec then
        L.Add(DT.Report.Head(rec), "sub")
        for _, l in ipairs(DT.Report.Lines(rec)) do L.Add(l.text, l.ok and "good" or "warn") end
    else
        L.Add(GetString(sv.fightsOn and SI_FURYSDPSTOOLSET_NO_FIGHTS_YET or SI_FURYSDPSTOOLSET_FIGHTS_OFF), "sub")
    end

    L.Add(GetString(SI_FURYSDPSTOOLSET_DPS_TEST), "title")
    local card = sv.cards[1]
    if card then
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LEVEL), DT.Test.TIERS[card.tier] or "", card.number or 0), "good")
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), T.Num(zo_round(card.dps))) .. " · " .. T.DateTime(card.time), "sub")
    else
        L.Add(GetString(SI_FURYSDPSTOOLSET_PAGE_NO_CARD), "sub")
    end
end

local function Fill()
    if not win or win:IsHidden() then return end
    local L = DT.Lines(win)
    local line = GetString(SI_FURYSDPSTOOLSET_PAGE_LINE)
    if tab == "setup" then
        DT.Setup.Fill(L, line)
    elseif tab == "fights" then
        DT.Fights.Fill(L)
    elseif tab == "test" then
        DT.Test.Fill(L)
    elseif tab == "learn" then
        DT.Learn.Fill(L)
    else
        FillOverview(L, line)
    end
    L.Done()
    -- buttons that need something to act on
    local fight, index = DT.Fights.Shown()
    buttons.older:SetEnabled(index < DT.Fights.Count())
    buttons.newer:SetEnabled(index > 1)
    buttons.fightOne:SetEnabled(fight ~= nil)
    buttons.fightTwo:SetEnabled(fight ~= nil)
    buttons.start:SetEnabled(DT.Test.CanStart())
    local last = DT.Test.LastRecord()
    buttons.testOne:SetEnabled(last ~= nil)
    buttons.testTwo:SetEnabled(last ~= nil)
end

-- Overview refreshes once a second; the Test tab too (its checks change as you move or group).
local function Tick()
    if tab == "overview" or tab == "test" then Fill() end
end

local function StopLoop()
    if looping then
        looping = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
end

local function StartLoop()
    if not looping then
        looping = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Tick)
    end
end

local function Build()
    local T = DT.Theme
    win = DT.NewWindow(NAME, 820, 760, DT.title, 64)
    local title = win:GetNamedChild("Title")
    T.SetTitle(win, DT.title, DT.version)
    local close = win:GetNamedChild("Close")
    local start = T.StartButton(win, function() DT.ShowWalkthrough() end, GetString(SI_FURYSDPSTOOLSET_START_HERE_TIP), title)
    local gear = T.Gear(win, close, DT.OpenSettings, GetString(SI_FURYSDPSTOOLSET_SETTINGS_TIP))
    T.TitleIcons(win, gear, start)

    -- Tabs under the title bar; the page scrolls below them.
    local TABS = { { "overview", SI_FURYSDPSTOOLSET_TAB_OVERVIEW }, { "setup", SI_FURYSDPSTOOLSET_TAB_SETUP }, { "fights", SI_FURYSDPSTOOLSET_FIGHTS },
        { "test", SI_FURYSDPSTOOLSET_TAB_TEST }, { "learn", SI_FURYSDPSTOOLSET_TAB_LEARN } }
    local previous
    for _, t in ipairs(TABS) do
        local key = t[1]
        local button = T.Tab(NAME .. "Tab" .. key, win)
        button:SetText(GetString(t[2]))
        button:SetDimensions(button:GetLabelControl():GetTextWidth() + 24, 30)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, 6, 0)
        else
            button:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 56)
        end
        button:SetHandler("OnClicked", function() DT.PageTab(key) end)
        tabs[key] = button
        previous = button
    end
    T.TabLine(NAME .. "TabLine", tabs.overview)
    local body = win:GetNamedChild("Body")
    body:ClearAnchors()
    body:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 98)
    body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -64)
    -- 2026.12.22 (Albert: "resizable like Tank is"): drag the top or bottom edge to make the window
    -- taller, so more shows without scrolling. Never shorter than before; the height is remembered.
    T.Resizable(win, {
        minW = 820, minH = 760, sides = "height",
        get = function() return DT.SV().pageSize end,
        save = function(w, h) DT.SV().pageSize = { w = w, h = h } end,
    }):Fit()

    -- Bottom buttons, a row per tab. { key, tab, text, tip, width, onClick }
    local ROWS = {
        { "fights", "overview", SI_FURYSDPSTOOLSET_FIGHTS, SI_FURYSDPSTOOLSET_FIGHTS_TIP, 130, function() DT.PageTab("fights") end },
        { "cards", "overview", SI_FURYSDPSTOOLSET_MY_CARDS, SI_FURYSDPSTOOLSET_MY_CARDS_TIP, 130, function() DT.Test.ShowLastCard() end },
        { "move", "overview", SI_FURYSDPSTOOLSET_MOVE_BOXES, SI_FURYSDPSTOOLSET_MOVE_BOXES_TIP, 170, function() DT.Theme.StartMoving() end },
        { "again", "setup", SI_FURYSDPSTOOLSET_SETUP_AGAIN, SI_FURYSDPSTOOLSET_SETUP_AGAIN_TIP, 150, function() Fill() end },
        { "copy", "setup", SI_FURYSDPSTOOLSET_COPY_AS_TEXT, SI_FURYSDPSTOOLSET_COPY_AS_TEXT_TIP, 150, function()
            DT.ShowText(GetString(SI_FURYSDPSTOOLSET_TAB_SETUP), GetString(SI_FURYSDPSTOOLSET_COPY_HINT), DT.Setup.Text(), true)
        end },
        { "older", "fights", SI_FURYSDPSTOOLSET_OLDER, SI_FURYSDPSTOOLSET_OLDER_FIGHT_TIP, 100, function() DT.Fights.Step(1) end },
        { "newer", "fights", SI_FURYSDPSTOOLSET_NEWER, SI_FURYSDPSTOOLSET_NEWER_FIGHT_TIP, 100, function() DT.Fights.Step(-1) end },
        { "fightOne", "fights", SI_FURYSDPSTOOLSET_SHEET_1_SHORT, SI_FURYSDPSTOOLSET_SHEET_1_TIP, 100, function() DT.Sheets.Show(DT.Fights.Shown(), 1) end },
        { "fightTwo", "fights", SI_FURYSDPSTOOLSET_SHEET_2_SHORT, SI_FURYSDPSTOOLSET_SHEET_2_TIP, 100, function() DT.Sheets.Show(DT.Fights.Shown(), 2) end },
        { "start", "test", SI_FURYSDPSTOOLSET_START_TEST, SI_FURYSDPSTOOLSET_START_TEST_TIP, 170, function() DT.Test.Start() end },
        { "testCards", "test", SI_FURYSDPSTOOLSET_MY_CARDS, SI_FURYSDPSTOOLSET_MY_CARDS_TIP, 130, function() DT.Test.ShowLastCard() end },
        { "testOne", "test", SI_FURYSDPSTOOLSET_SHEET_1_SHORT, SI_FURYSDPSTOOLSET_SHEET_1_TIP, 100, function() DT.Sheets.Show(DT.Test.LastRecord(), 1) end },
        { "testTwo", "test", SI_FURYSDPSTOOLSET_SHEET_2_SHORT, SI_FURYSDPSTOOLSET_SHEET_2_TIP, 100, function() DT.Sheets.Show(DT.Test.LastRecord(), 2) end },
    }
    local lastOf = {}
    for _, r in ipairs(ROWS) do
        local button = T.Button(NAME .. "B" .. r[1], win, GetString(r[3]), r[6], GetString(r[4]))
        button:SetDimensions(r[5], 30)
        if lastOf[r[2]] then
            button:SetAnchor(LEFT, lastOf[r[2]], RIGHT, 10, 0)
        else
            button:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
        end
        lastOf[r[2]] = button
        button.pageTab = r[2]
        buttons[r[1]] = button
    end

    -- 2026.12.21.09: under a name of their own. Without a name these replaced the handler that
    -- T.TitleIcons (above) uses to draw the jump icons, so the title bar never got them.
    win:SetHandler("OnEffectivelyShown", function() DT.PageTab(tab); StartLoop() end, NAME)
    win:SetHandler("OnEffectivelyHidden", StopLoop, NAME)
    -- 2026.12.21.04: with another Fury role toolset installed, a row of role tabs on top.
    LibFury.Roles.Row(T, win, "dps")
end

-- Switch the window to a tab: overview, setup, fights, test or learn.
function DT.PageTab(key)
    tab = key
    for k, button in pairs(tabs) do DT.Theme.TabActive(button, k == key) end
    for _, button in pairs(buttons) do button:SetHidden(button.pageTab ~= key) end
    Fill()
    ZO_Scroll_ResetToTop(win:GetNamedChild("Body"))
end

-- The window is made ahead of time, once you stand idle after login. It stays hidden until opened.
-- 2026.12.23.01 (full review B1): made ahead only when this character opened it in the last 7
-- days (LibFury 2026.12.23.03; an older LibFury makes it ahead every time). noteOpen() notes the opening.
local noteOpen = LibFury.Prebuild({ function() if not win then Build() end end }, "FurysDPSToolset.page")

function DT.ShowPage(key)
    noteOpen()
    if not win then Build() end
    if key then tab = key end
    if win:IsHidden() then
        DT.ShowWindow(win)   -- OnEffectivelyShown switches to the tab
    else
        DT.PageTab(tab)
        DT.Theme.OnTop(win)
    end
end

function DT.HidePage()
    if win then SCENE_MANAGER:HideTopLevel(win) end
end

function DT.TogglePage()
    if win and not win:IsHidden() then DT.HidePage() else DT.ShowStart() end
end

function DT.RefreshPage() Fill() end
function DT.PageWindow() return win end
