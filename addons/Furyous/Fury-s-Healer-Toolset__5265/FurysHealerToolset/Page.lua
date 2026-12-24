-- Fury's Healer Toolset - the Healer Toolset window (/fheal, the Command Center icon), like Tank
-- Toolset's tank page. Start here and the settings gear sit in the title bar.
-- Six tabs: the five every Fury role toolset has, plus Trackers (2026.12.22.03):
--   Overview      (refreshes once a second while open) your group role and step, your stats, what
--                 your bars, passives and gear give, which parts are on, your last fight and card.
--                 Buttons at the bottom: Fight summary, My cards, Move my boxes.
--   Setup check   (Setup.lua) outcomes only: what your setup does, never what to use. Read when
--                 the tab opens or on Check again; Copy as text at the bottom.
--   Fights        (Summary.lua) your saved fights, one at a time, with Older and Newer.
--   Test          (Test.lua) the Healer test: what it needs, the levels, your last result.
--   Trackers      (Trackers.lua, 2026.12.22.03) your own trackers, picked from the effects of
--                 your last fight. Buttons: the box on or off, Move my boxes.
--   Learn         (Learn.lua) the growth path and the Why cards.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Page"
local TICK = 1000
local win
local looping = false
local tab = "overview"   -- the tab you are on: overview, setup, fights, test, trackers or learn
local tabs, tabButtons = {}, {}

local KIND = {
    hot = SI_FURYSHEALERTOOLSET_KIND_HOT, buff = SI_FURYSHEALERTOOLSET_KIND_BUFF, debuff = SI_FURYSHEALERTOOLSET_KIND_DEBUFF,
    synergy = SI_FURYSHEALERTOOLSET_KIND_SYNERGY, set = SI_FURYSHEALERTOOLSET_KIND_SET,
}

local STATS = {
    STAT_MAGICKA_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_SPELL_POWER, STAT_HEALING_DONE,
    STAT_STAMINA_MAX, STAT_STAMINA_REGEN_COMBAT,
}

local Clock = LibFury.Clock

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

local function RoleName()
    local role = IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") or GetSelectedLFGRole()
    if not role or role == LFG_ROLE_INVALID then return "-" end
    return GetString("SI_LFGROLE", role)
end

local function FillOverview(L, line)
    local T = HT.Theme
    local sv = HT.SV()

    -- You
    L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_YOU), "title")
    L.Add(string.format(line, GetString(SI_LIBFURY_W_GROUP_ROLE), RoleName()))
    local stepName
    for _, step in ipairs(HT.STEPS) do
        if step.key == sv.step then stepName = step.name end
    end
    if stepName then
        L.Add(string.format(line, GetString(SI_FURYSHEALERTOOLSET_WHERE_ARE_YOU), stepName))
    else
        L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_NO_STEP), "sub")
    end

    -- Your stats
    L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_STATS), "title")
    for _, stat in ipairs(STATS) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        if stat == STAT_HEALING_DONE then
            -- The plain stat reads 0; the character sheet's Healing Done is an advanced stat (a percent).
            local _, _, percent = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_HEALING_DONE)
            L.Add(string.format(line, name, zo_strformat(SI_STAT_VALUE_PERCENT, percent)))
        else
            L.Add(string.format(line, name, T.Num(GetPlayerStat(stat))))
        end
    end

    -- What you give
    L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_GIVES), "title")
    local _, current = HT.Fight.Current()
    -- out of a fight the bars are read again every 10 s, not on every one-second refresh
    local nowMs = GetFrameTimeMilliseconds()
    if not current and (not HT.pageScan or nowMs - HT.pageScanAt > 10000) then
        HT.pageScan, HT.pageScanAt = HT.Skills.Cached(), nowMs
    end
    local sk = current or HT.pageScan
    if #sk.rows == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    for _, row in ipairs(sk.rows) do
        L.Add(string.format(line, row.name, GetString(KIND[row.kind])))
    end

    -- Parts
    L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_PARTS), "title")
    local parts = {
        { sv.alertsOn, SI_FURYSHEALERTOOLSET_ALERTS }, { sv.keepOn, SI_FURYSHEALERTOOLSET_KEEP_TITLE },
        { sv.gridOn, SI_FURYSHEALERTOOLSET_GRID_TITLE }, { sv.resOn, SI_FURYSHEALERTOOLSET_HORN },
        { sv.trkOn, SI_FURYSHEALERTOOLSET_TRK_TITLE },
        { sv.summaryOn, SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY },
    }
    for _, part in ipairs(parts) do
        L.Add(string.format(line, GetString(part[2]), GetString(part[1] and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)),
            part[1] and "good" or "sub")
    end

    -- Last fight
    L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_LAST_FIGHT), "title")
    local f = sv.fights[1]
    if f then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_FIGHT_HEAD), f.boss or f.zone, Clock(f.ms), T.DateTime(f.time)), "sub")
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CPM_LINE), zo_round(f.cpm)))
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_HEALING_LINE), T.Short(f.healing), T.Short(f.hps)))
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)))
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_DEATHS_N), #f.deaths), #f.deaths > 0 and "bad" or nil)
    else
        L.Add(sv.summaryOn and GetString(SI_FURYSHEALERTOOLSET_NO_FIGHTS_YET) or GetString(SI_FURYSHEALERTOOLSET_SUMMARY_OFF), "sub")
    end

    -- Healer test
    L.Add(GetString(SI_FURYSHEALERTOOLSET_HEALER_TEST), "title")
    local card = sv.cards and sv.cards[1]
    if card then
        local tiers = { GetString(SI_LIBFURY_W_BASIC), GetString(SI_LIBFURY_W_ADVANCED), GetString(SI_LIBFURY_W_EXPERT) }
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_LEVEL), tiers[card.tier] or "", card.number or 0), "good")
        L.Add(T.DateTime(card.time), "sub")
    else
        L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_NO_CARD), "sub")
    end
end

local function Fill()
    local L = HT.Lines(win)
    local line = GetString(SI_FURYSHEALERTOOLSET_PAGE_LINE)
    if tab == "setup" then
        HT.Setup.Fill(L, line)
    elseif tab == "fights" then
        HT.Fights.Fill(L)
        local shown, count = HT.Fights.Shown(), HT.Fights.Count()
        win.prev:SetEnabled(shown < count)
        win.next:SetEnabled(shown > 1)
        local text = ""
        if count > 0 then text = string.format(GetString(SI_FURYSHEALERTOOLSET_FIGHT_N_OF), shown, count) end
        win.count:SetText(text)
    elseif tab == "test" then
        HT.Test.Fill(L)
        win.start:SetEnabled(HT.Test.CanStart())
    elseif tab == "trackers" then
        HT.Trk.Fill(L)
        win.trkBox:SetText(GetString(HT.SV().trkOn and SI_FURYSHEALERTOOLSET_TRK_BOX_TURN_OFF or SI_FURYSHEALERTOOLSET_TRK_BOX_TURN_ON))
    elseif tab == "learn" then
        HT.Learn.Fill(L)
    else
        FillOverview(L, line)
    end
    L.Done()
end

-- Overview and Test refresh once a second; the other tabs read when you open them.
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

local function Button(suffix, text, tip, onClick)
    local button = HT.Theme.Button(NAME .. suffix, win, text, onClick, tip)
    button:SetDimensions(150, 30)
    return button
end

local function Build()
    local T = HT.Theme
    win = HT.NewWindow(NAME, 780, 760, HT.title, 64)
    local title = win:GetNamedChild("Title")
    T.SetTitle(win, HT.title, HT.version)
    local close = win:GetNamedChild("Close")
    local start = T.StartButton(win, function() HT.ShowWalkthrough() end, GetString(SI_FURYSHEALERTOOLSET_START_HERE_TIP), title)
    local gear = T.Gear(win, close, HT.OpenSettings, GetString(SI_FURYSHEALERTOOLSET_SETTINGS_TIP))
    T.TitleIcons(win, gear, start)

    local summary = Button("Summary", GetString(SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY), GetString(SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP),
        function() HT.ShowSummary() end)
    summary:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local cards = Button("Cards", GetString(SI_FURYSHEALERTOOLSET_MY_CARDS), GetString(SI_FURYSHEALERTOOLSET_MY_CARDS_TIP),
        function() HT.Test.ShowLastCard() end)
    cards:SetAnchor(LEFT, summary, RIGHT, 10, 0)
    local move = Button("Move", GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES), GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES_TIP),
        function() HT.Theme.StartMoving() end)
    move:SetAnchor(LEFT, cards, RIGHT, 10, 0)

    -- Tabs under the title bar; the page scrolls below them.
    local TABS = { { "overview", SI_FURYSHEALERTOOLSET_TAB_OVERVIEW }, { "setup", SI_FURYSHEALERTOOLSET_TAB_SETUP },
        { "fights", SI_FURYSHEALERTOOLSET_FIGHT_SUMMARY }, { "test", SI_FURYSHEALERTOOLSET_TAB_TEST },
        { "trackers", SI_FURYSHEALERTOOLSET_TAB_TRACKERS },
        { "learn", SI_FURYSHEALERTOOLSET_TAB_LEARN } }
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
        button:SetHandler("OnClicked", function() HT.PageTab(key) end)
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
        minW = 780, minH = 760, sides = "height",
        get = function() return HT.SV().pageSize end,
        save = function(w, h) HT.SV().pageSize = { w = w, h = h } end,
    }):Fit()

    local again = Button("Again", GetString(SI_FURYSHEALERTOOLSET_SETUP_AGAIN), GetString(SI_FURYSHEALERTOOLSET_SETUP_AGAIN_TIP), Fill)
    again:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local copy = Button("Copy", GetString(SI_FURYSHEALERTOOLSET_SETUP_COPY), GetString(SI_FURYSHEALERTOOLSET_SETUP_COPY_TIP), function()
        HT.ShowText(GetString(SI_FURYSHEALERTOOLSET_TAB_SETUP), GetString(SI_FURYSHEALERTOOLSET_SETUP_COPY_HINT), HT.Setup.Text(), true)
    end)
    copy:SetAnchor(LEFT, again, RIGHT, 10, 0)

    -- Fights tab: Older, Newer and the place in the list
    win.prev = Button("Prev", GetString(SI_FURYSHEALERTOOLSET_OLDER), GetString(SI_FURYSHEALERTOOLSET_OLDER_TIP),
        function() HT.Fights.Step(1); Fill() end)
    win.prev:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    win.next = Button("Next", GetString(SI_FURYSHEALERTOOLSET_NEWER), GetString(SI_FURYSHEALERTOOLSET_NEWER_TIP),
        function() HT.Fights.Step(-1); Fill() end)
    win.next:SetAnchor(LEFT, win.prev, RIGHT, 10, 0)
    win.count = HT.Label(NAME .. "Count", win, 16, T.SUB, TEXT_ALIGN_RIGHT)
    win.count:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -24, -20)

    -- Test tab: Start the test and My cards
    win.start = Button("Start", GetString(SI_FURYSHEALERTOOLSET_START_TEST), GetString(SI_FURYSHEALERTOOLSET_START_TEST_TIP),
        function() HT.Test.Start() end)
    win.start:SetDimensions(200, 30)
    win.start:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local testCards = Button("TestCards", GetString(SI_FURYSHEALERTOOLSET_MY_CARDS), GetString(SI_FURYSHEALERTOOLSET_MY_CARDS_TIP),
        function() HT.Test.ShowLastCard() end)
    testCards:SetAnchor(LEFT, win.start, RIGHT, 10, 0)

    -- Trackers tab: the Your trackers box on or off, and Move my boxes
    win.trkBox = Button("TrkBox", "", GetString(SI_FURYSHEALERTOOLSET_TRK_BOX_TIP), function()
        local sv = HT.SV()
        sv.trkOn = not sv.trkOn
        HT.RefreshAll()
        Fill()
    end)
    win.trkBox:SetDimensions(200, 30)
    win.trkBox:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local trkMove = Button("TrkMove", GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES), GetString(SI_FURYSHEALERTOOLSET_MOVE_BOXES_TIP),
        function() HT.Theme.StartMoving() end)
    trkMove:SetAnchor(LEFT, win.trkBox, RIGHT, 10, 0)

    tabButtons = { overview = { summary, cards, move }, setup = { again, copy },
        fights = { win.prev, win.next, win.count }, test = { win.start, testCards }, trackers = { win.trkBox, trkMove }, learn = {} }

    -- 2026.12.21.15: under a name of their own. Without a name these replaced the handler that
    -- T.TitleIcons (above) uses to draw the jump icons, so the title bar never got them.
    win:SetHandler("OnEffectivelyShown", function() HT.PageTab(tab); StartLoop() end, NAME)
    win:SetHandler("OnEffectivelyHidden", StopLoop, NAME)
    -- 2026.12.21.11: with another Fury role toolset installed, a row of role tabs on top.
    LibFury.Roles.Row(T, win, "healer")
end

-- Switch the window to a tab: overview, setup, fights, test, trackers or learn.
function HT.PageTab(key)
    if not tabs[key] then key = "overview" end
    tab = key
    for k, button in pairs(tabs) do HT.Theme.TabActive(button, k == key) end
    for k, list in pairs(tabButtons) do
        for _, button in ipairs(list) do button:SetHidden(k ~= key) end
    end
    Fill()
    ZO_Scroll_ResetToTop(win:GetNamedChild("Body"))
end

-- 2026.12.21.07 (ESO Profiler: the first open took about 0.1 s): the window is made ahead of time,
-- once you stand idle after login (LibFury.Prebuild). It stays hidden until you open it.
-- 2026.12.23.01 (full review B1): made ahead only when this character opened it in the last 7
-- days (LibFury 2026.12.23.03; an older LibFury makes it ahead every time). noteOpen() notes the opening.
local noteOpen = LibFury.Prebuild({ function() if not win then Build() end end }, "FurysHealerToolset.page")

-- Opens the window, on the tab you name (overview, setup, fights, test, trackers, learn) or the one you were on.
function HT.ShowPage(key)
    noteOpen()
    if not win then Build() end
    if key then tab = key end
    if win:IsHidden() then HT.ShowWindow(win) else HT.PageTab(tab) end
end

function HT.HidePage()
    if win and not win:IsHidden() then SCENE_MANAGER:HideTopLevel(win) end
end

-- Draws the window again when it is open on the tab you name (after a fight or a test ends).
function HT.PageWindow() return win end
function HT.RefreshPage(key)
    if win and not win:IsHidden() and tab == key then Fill() end
end

-- Key: opens the window, or closes it when it is open.
function HT.TogglePage()
    if win and not win:IsHidden() then HT.HidePage() else HT.ShowStart() end
end
