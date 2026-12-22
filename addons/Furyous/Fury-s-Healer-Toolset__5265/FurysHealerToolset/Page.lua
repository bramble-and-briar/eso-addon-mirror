-- Fury's Healer Toolset - the Healer Toolset window (/fheal, the Command Center icon), like Tank
-- Toolset's tank page. Start here and the settings gear sit in the title bar.
-- Five tabs, the same five in every Fury role toolset:
--   Overview      (refreshes once a second while open) your group role and step, your stats, what
--                 your bars, passives and gear give, which parts are on, your last fight and card.
--                 Buttons at the bottom: Fight summary, My cards, Move my boxes.
--   Setup check   (Setup.lua) outcomes only: what your setup does, never what to use. Read when
--                 the tab opens or on Check again; Copy as text at the bottom.
--   Fights        (Summary.lua) your saved fights, one at a time, with Older and Newer.
--   Test          (Test.lua) the Healer test: what it needs, the levels, your last result.
--   Learn         (Learn.lua) the growth path and the Why cards.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Page"
local TICK = 1000
local win
local looping = false
local tab = "overview"   -- the tab you are on: overview, setup, fights, test or learn
local tabs, tabButtons = {}, {}

local KIND = {
    hot = FURYSHEALERTOOLSET_KIND_HOT, buff = FURYSHEALERTOOLSET_KIND_BUFF, debuff = FURYSHEALERTOOLSET_KIND_DEBUFF,
    synergy = FURYSHEALERTOOLSET_KIND_SYNERGY, set = FURYSHEALERTOOLSET_KIND_SET,
}

local STATS = {
    STAT_MAGICKA_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_SPELL_POWER, STAT_HEALING_DONE,
    STAT_STAMINA_MAX, STAT_STAMINA_REGEN_COMBAT,
}

local function Clock(ms)
    local s = math.floor(math.max(ms or 0, 0) / 1000)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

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
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_YOU), "title")
    L.Add(string.format(line, GetString(LIBFURY_W_GROUP_ROLE), RoleName()))
    local stepName
    for _, step in ipairs(HT.STEPS) do
        if step.key == sv.step then stepName = step.name end
    end
    if stepName then
        L.Add(string.format(line, GetString(FURYSHEALERTOOLSET_WHERE_ARE_YOU), stepName))
    else
        L.Add(GetString(FURYSHEALERTOOLSET_PAGE_NO_STEP), "sub")
    end

    -- Your stats
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_STATS), "title")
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
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_GIVES), "title")
    local _, current = HT.Fight.Current()
    -- out of a fight the bars are read again every 10 s, not on every one-second refresh
    local nowMs = GetFrameTimeMilliseconds()
    if not current and (not HT.pageScan or nowMs - HT.pageScanAt > 10000) then
        HT.pageScan, HT.pageScanAt = HT.Skills.Cached(), nowMs
    end
    local sk = current or HT.pageScan
    if #sk.rows == 0 then L.Add(GetString(FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    for _, row in ipairs(sk.rows) do
        L.Add(string.format(line, row.name, GetString(KIND[row.kind])))
    end

    -- Parts
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_PARTS), "title")
    local parts = {
        { sv.alertsOn, FURYSHEALERTOOLSET_ALERTS }, { sv.keepOn, FURYSHEALERTOOLSET_KEEP_TITLE },
        { sv.gridOn, FURYSHEALERTOOLSET_GRID_TITLE }, { sv.resOn, FURYSHEALERTOOLSET_HORN },
        { sv.summaryOn, FURYSHEALERTOOLSET_FIGHT_SUMMARY },
    }
    for _, part in ipairs(parts) do
        L.Add(string.format(line, GetString(part[2]), GetString(part[1] and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)),
            part[1] and "good" or "sub")
    end

    -- Last fight
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_LAST_FIGHT), "title")
    local f = sv.fights[1]
    if f then
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_FIGHT_HEAD), f.boss or f.zone, Clock(f.ms), T.DateTime(f.time)), "sub")
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_CPM_LINE), zo_round(f.cpm)))
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_HEALING_LINE), T.Short(f.healing), T.Short(f.hps)))
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)))
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_DEATHS_N), #f.deaths), #f.deaths > 0 and "bad" or nil)
    else
        L.Add(sv.summaryOn and GetString(FURYSHEALERTOOLSET_NO_FIGHTS_YET) or GetString(FURYSHEALERTOOLSET_SUMMARY_OFF), "sub")
    end

    -- Healer test
    L.Add(GetString(FURYSHEALERTOOLSET_HEALER_TEST), "title")
    local card = sv.cards and sv.cards[1]
    if card then
        local tiers = { GetString(LIBFURY_W_BASIC), GetString(LIBFURY_W_ADVANCED), GetString(LIBFURY_W_EXPERT) }
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_CARD_LEVEL), tiers[card.tier] or "", card.number or 0), "good")
        L.Add(T.DateTime(card.time), "sub")
    else
        L.Add(GetString(FURYSHEALERTOOLSET_PAGE_NO_CARD), "sub")
    end
end

local function Fill()
    local L = HT.Lines(win)
    local line = GetString(FURYSHEALERTOOLSET_PAGE_LINE)
    if tab == "setup" then
        HT.Setup.Fill(L, line)
    elseif tab == "fights" then
        HT.Fights.Fill(L)
        local shown, count = HT.Fights.Shown(), HT.Fights.Count()
        win.prev:SetEnabled(shown < count)
        win.next:SetEnabled(shown > 1)
        local text = ""
        if count > 0 then text = string.format(GetString(FURYSHEALERTOOLSET_FIGHT_N_OF), shown, count) end
        win.count:SetText(text)
    elseif tab == "test" then
        HT.Test.Fill(L)
        win.start:SetEnabled(HT.Test.CanStart())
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
    local start = T.StartButton(win, function() HT.ShowWalkthrough() end, GetString(FURYSHEALERTOOLSET_START_HERE_TIP), title)
    local gear = T.Gear(win, close, HT.OpenSettings, GetString(FURYSHEALERTOOLSET_SETTINGS_TIP))
    T.TitleIcons(win, gear, start)

    local summary = Button("Summary", GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY), GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP),
        function() HT.ShowSummary() end)
    summary:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local cards = Button("Cards", GetString(FURYSHEALERTOOLSET_MY_CARDS), GetString(FURYSHEALERTOOLSET_MY_CARDS_TIP),
        function() HT.Test.ShowLastCard() end)
    cards:SetAnchor(LEFT, summary, RIGHT, 10, 0)
    local move = Button("Move", GetString(FURYSHEALERTOOLSET_MOVE_BOXES), GetString(FURYSHEALERTOOLSET_MOVE_BOXES_TIP),
        function() HT.Theme.StartMoving() end)
    move:SetAnchor(LEFT, cards, RIGHT, 10, 0)

    -- Tabs under the title bar; the page scrolls below them.
    local TABS = { { "overview", FURYSHEALERTOOLSET_TAB_OVERVIEW }, { "setup", FURYSHEALERTOOLSET_TAB_SETUP },
        { "fights", FURYSHEALERTOOLSET_FIGHT_SUMMARY }, { "test", FURYSHEALERTOOLSET_TAB_TEST },
        { "learn", FURYSHEALERTOOLSET_TAB_LEARN } }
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

    local again = Button("Again", GetString(FURYSHEALERTOOLSET_SETUP_AGAIN), GetString(FURYSHEALERTOOLSET_SETUP_AGAIN_TIP), Fill)
    again:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local copy = Button("Copy", GetString(FURYSHEALERTOOLSET_SETUP_COPY), GetString(FURYSHEALERTOOLSET_SETUP_COPY_TIP), function()
        HT.ShowText(GetString(FURYSHEALERTOOLSET_TAB_SETUP), GetString(FURYSHEALERTOOLSET_SETUP_COPY_HINT), HT.Setup.Text(), true)
    end)
    copy:SetAnchor(LEFT, again, RIGHT, 10, 0)

    -- Fights tab: Older, Newer and the place in the list
    win.prev = Button("Prev", GetString(FURYSHEALERTOOLSET_OLDER), GetString(FURYSHEALERTOOLSET_OLDER_TIP),
        function() HT.Fights.Step(1); Fill() end)
    win.prev:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    win.next = Button("Next", GetString(FURYSHEALERTOOLSET_NEWER), GetString(FURYSHEALERTOOLSET_NEWER_TIP),
        function() HT.Fights.Step(-1); Fill() end)
    win.next:SetAnchor(LEFT, win.prev, RIGHT, 10, 0)
    win.count = HT.Label(NAME .. "Count", win, 16, T.SUB, TEXT_ALIGN_RIGHT)
    win.count:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -24, -20)

    -- Test tab: Start the test and My cards
    win.start = Button("Start", GetString(FURYSHEALERTOOLSET_START_TEST), GetString(FURYSHEALERTOOLSET_START_TEST_TIP),
        function() HT.Test.Start() end)
    win.start:SetDimensions(200, 30)
    win.start:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local testCards = Button("TestCards", GetString(FURYSHEALERTOOLSET_MY_CARDS), GetString(FURYSHEALERTOOLSET_MY_CARDS_TIP),
        function() HT.Test.ShowLastCard() end)
    testCards:SetAnchor(LEFT, win.start, RIGHT, 10, 0)

    tabButtons = { overview = { summary, cards, move }, setup = { again, copy },
        fights = { win.prev, win.next, win.count }, test = { win.start, testCards }, learn = {} }

    -- 2026.12.21.15: under a name of their own. Without a name these replaced the handler that
    -- T.TitleIcons (above) uses to draw the jump icons, so the title bar never got them.
    win:SetHandler("OnEffectivelyShown", function() HT.PageTab(tab); StartLoop() end, NAME)
    win:SetHandler("OnEffectivelyHidden", StopLoop, NAME)
    -- 2026.12.21.11: with another Fury role toolset installed, a row of role tabs on top.
    LibFury.Roles.Row(T, win, "healer")
end

-- Switch the window to a tab: overview, setup, fights, test or learn.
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
LibFury.Prebuild({ function() if not win then Build() end end })

-- Opens the window, on the tab you name (overview, setup, fights, test, learn) or the one you were on.
function HT.ShowPage(key)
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
