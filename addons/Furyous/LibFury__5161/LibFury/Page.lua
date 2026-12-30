-- The window of a role toolset, the same in Fury's Tank, Healer and DPS Toolset: the tabs, the Overview, the
-- buttons at the bottom, the pin. What a toolset brings to it: docs/CODE-NOTES.md, "Toolset".

local L = LibFury
local Roles = L.Roles

local TICK = 1000
local WIDTH, HEIGHT, FOOT = 820, 760, 64      -- FOOT: room for the buttons under the page
local BUTTON_H, BUTTON_GAP, BUTTON_EDGE = 30, 10, 20

local TABS = {
    { "overview", SI_LIBFURY_TAB_OVERVIEW }, { "setup", SI_LIBFURY_TAB_SETUP }, { "fights", SI_LIBFURY_FIGHTS },
    { "test", SI_LIBFURY_W_TEST }, { "trackers", SI_LIBFURY_TAB_TRACKERS }, { "learn", SI_LIBFURY_TAB_LEARN },
}
-- The part of a toolset that fills each tab: A.Setup.Fill(lines, line) and so on.
local FILLS = { setup = "Setup", fights = "Fights", test = "Test", trackers = "Trk", learn = "Learn" }

local function MakeTab(T, name, win, text, onClick)
    local button = T.Tab(name, win)
    button:SetText(GetString(text))
    button:SetDimensions(button:GetLabelControl():GetTextWidth() + 24, 30)
    button:SetHandler("OnClicked", onClick)
    return button
end

-- The row of tabs under the title bar of a role window: { key = its button }.
function Roles.Tabs(T, win, onPick)
    local name, tabs, previous = win:GetName() .. "Tab", {}, nil
    for _, t in ipairs(TABS) do
        local key = t[1]
        local button = MakeTab(T, name .. key, win, t[2], function() onPick(key) end)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, 6, 0)
        else
            button:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 56)
        end
        tabs[key] = button
        previous = button
    end
    T.TabLine(name .. "Line", tabs.overview)
    return tabs
end

local function RoleName()
    local role = Roles.Selected()
    if not role or role == LFG_ROLE_INVALID then return "-" end
    return GetString("SI_LFGROLE", role)
end

-- You, the parts that are on, your last fight and your newest card.
local function Overview(A, o, def, lines, line)
    local sv = A.SV()
    lines.Add(GetString(SI_LIBFURY_PAGE_YOU), "title")
    lines.Add(string.format(line, GetString(SI_LIBFURY_W_GROUP_ROLE), RoleName()))
    local step = A.Step()
    if step then
        lines.Add(string.format(line, GetString(A.WALK.where), step.name))
    else
        lines.Add(GetString(SI_LIBFURY_PAGE_NO_STEP), "sub")
    end

    lines.Add(GetString(SI_LIBFURY_PARTS), "title")
    for _, part in ipairs(Roles.Parts()) do
        local on = sv[part[1]] == true
        local state = GetString(on and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)
        lines.Add(string.format(line, part[2], state), on and "good" or "sub")
    end

    lines.Add(GetString(SI_LIBFURY_LAST_FIGHT), "title")
    local rec = A.Fights.Newest()
    if rec then
        A.Fights.Head(lines, rec)
        A.Fights.Brief(lines, rec)
    else
        A.NoFights(lines)
    end

    lines.Add(GetString(o.test), "title")
    local card = (sv[o.cards] or {})[1]
    if not card then
        lines.Add(string.format(GetString(SI_LIBFURY_PAGE_NO_CARD), GetString(o.test)), "sub")
        return
    end
    A.Test.AddLevel(lines, card)
    lines.Add((def.card and def.card(card) .. " · " or "") .. A.Theme.DateTime(card.time or card.when), "sub")
end

-- The buttons every role window has, by tab: { tab, key, text, tip, width, onClick, whether it can be clicked, kind }.
local function SharedButtons(A, o, Fill)
    local function Cards() A.Test.ShowList() end
    local function Step(by)
        return function()
            A.Fights.Step(by)
            Fill()
        end
    end
    local function Copy()
        A.ShowText(GetString(SI_LIBFURY_TAB_SETUP), GetString(SI_LIBFURY_COPY_HINT), A.Check.Text(A.Setup.Fill), true)
    end
    return {
        { "overview", "Hud", SI_LIBFURY_BH_OPEN, SI_LIBFURY_BH_OPEN_TIP, 200, function() A.ShowBattleHud() end, nil, "main" },
        { "overview", "Fights", SI_LIBFURY_FIGHTS, o.fightsTip, 130, function() A.PageTab("fights") end },
        { "overview", "Cards", SI_LIBFURY_MY_CARDS, SI_LIBFURY_MY_CARDS_TIP, 130, Cards },
        { "overview", "Move", SI_LIBFURY_TOOL_MOVE, SI_LIBFURY_TOOL_MOVE_TIP, 210, function() A.Theme.StartMoving() end },
        { "setup", "Again", SI_LIBFURY_SETUP_AGAIN, SI_LIBFURY_SETUP_AGAIN_TIP, 150, Fill },
        { "setup", "Copy", SI_LIBFURY_COPY_AS_TEXT, SI_LIBFURY_SETUP_COPY_TIP, 150, Copy },
        { "fights", "Older", SI_LIBFURY_CARD_OLDER, SI_LIBFURY_OLDER_TIP, 100, Step(1),
            function() return A.Fights.Index() < A.Fights.Count() end },
        { "fights", "Newer", SI_LIBFURY_CARD_NEWER, SI_LIBFURY_NEWER_TIP, 100, Step(-1), function() return A.Fights.Index() > 1 end },
        { "test", "Start", SI_LIBFURY_START_TEST, SI_LIBFURY_START_TEST_TIP, 200, function() A.Test.Start() end,
            function() return A.Test.CanStart() end },
        { "test", "TestCards", SI_LIBFURY_MY_CARDS, SI_LIBFURY_MY_CARDS_TIP, 130, Cards },
    }
end

-- How much narrower the buttons of each tab have to be for its row to fit the window: { tab = share }.
local function RowShares(rows)
    local wide, shares = {}, {}
    for _, r in ipairs(rows) do wide[r[1]] = (wide[r[1]] or -BUTTON_GAP) + r[5] + BUTTON_GAP end
    for tab, width in pairs(wide) do shares[tab] = math.min(1, (WIDTH - 2 * BUTTON_EDGE) / width) end
    return shares
end

-- Makes them, a row per tab, and the tracker buttons. Returns { { button, tab, can }, ... }.
local function MakeButtons(A, win, rows)
    local buttons, lastOf, shares = {}, {}, RowShares(rows)
    for _, r in ipairs(rows) do
        local tab, tip = r[1], type(r[4]) == "string" and r[4] or GetString(r[4])
        local button = A.Theme.Button(win:GetName() .. r[2], win, GetString(r[3]), r[6], tip, r[8])
        button:SetDimensions(math.floor((r[5] + BUTTON_GAP) * shares[tab]) - BUTTON_GAP, BUTTON_H)
        if lastOf[tab] then
            button:SetAnchor(LEFT, lastOf[tab], RIGHT, BUTTON_GAP, 0)
        else
            button:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, BUTTON_EDGE, -16)
        end
        lastOf[tab] = button
        buttons[#buttons + 1] = { button, tab, r[7] }
    end
    local trackers, TrackerText = A.Trk.Buttons(win)
    for _, button in ipairs(trackers) do buttons[#buttons + 1] = { button, "trackers" } end
    return buttons, TrackerText
end

-- Pinned, the window stays on the game screen while you play, without the cursor, and is gone in menus. Otherwise
-- it is a window the game shows and Esc closes. Returns Show, Hide, Toggle (the button) and whether it is open.
local function Pinning(A)
    local win, button, shown
    A.defaults.pagePinned = false

    local function Place()
        local scene = SCENE_MANAGER:GetCurrentScene()
        win:SetHidden(not (shown and (scene == HUD_SCENE or scene == HUD_UI_SCENE)))
    end

    local function Show()
        shown = A.SV().pagePinned
        button:SetText(GetString(shown and SI_LIBFURY_UNPIN or SI_LIBFURY_PIN))
        if not shown then
            SCENE_MANAGER:RegisterTopLevel(win, false)
            return A.ShowWindow(win)
        end
        SCENE_MANAGER.topLevelWindows[win] = nil      -- so Esc leaves it alone
        Place()
        A.Theme.OnTop(win)
    end

    local function Hide()
        if shown then
            shown = false
            Place()
        elseif win and not win:IsHidden() then
            SCENE_MANAGER:HideTopLevel(win)
        end
    end

    local function Toggle()
        Hide()
        A.SV().pagePinned = not A.SV().pagePinned
        Show()
    end

    local function Init(window, gear)
        win = window
        button = A.Theme.Button(win:GetName() .. "Pin", win, GetString(SI_LIBFURY_PIN), Toggle, GetString(SI_LIBFURY_PIN_TIP))
        button:SetDimensions(90, 28)
        button:SetAnchor(RIGHT, gear, LEFT, -8, 0)
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(_, _, newState)
            if shown and newState == SCENE_SHOWN then Place() end
        end)
        return button
    end
    return { Init = Init, Show = Show, Hide = Hide, IsOpen = function() return shown or win ~= nil and not win:IsHidden() end }
end

-- def = { card(card) = a short text about a test card, or nothing, buttons = more rows for the bottom }.
-- Makes A.ShowPage(tab), A.PageTab(tab), A.HidePage(), A.TogglePage(), A.RefreshPage(tab).
function Roles.Page(A, def)
    local o, name = A.about, A.name .. "_Page"
    local pin = Pinning(A)
    local win, tabs, buttons, count, TrackerText
    local tab, top = "overview", nil         -- top: the tab that is not to be scrolled up again

    local function Fill()
        if not win or win:IsHidden() then return end
        local lines, line = A.Lines(win), GetString(SI_LIBFURY_PAGE_LINE)
        if tab == "overview" then Overview(A, o, def, lines, line) else A[FILLS[tab]].Fill(lines, line) end
        lines.Done()
        TrackerText()
        for _, b in ipairs(buttons) do
            if b[3] then b[1]:SetEnabled(b[3]() == true) end
        end
        local fights = tab == "fights" and A.Fights.Count() or 0
        count:SetText(fights > 0 and string.format(GetString(SI_LIBFURY_FIGHT_N_OF), A.Fights.Index(), fights) or "")
    end

    -- Overview, Test and a fight that goes on are drawn once a second; the other tabs when you open them.
    local Loop = L.Fight.Every(TICK, function()
        if tab == "overview" or tab == "test" or (tab == "fights" and A.Fights.Live()) then Fill() end
    end)

    local function Build()
        local T = A.Theme
        win = A.NewWindow(name, WIDTH, HEIGHT, A.title, FOOT)
        T.SetTitle(win, A.title, A.version)
        local startTip = string.format(GetString(SI_LIBFURY_START_HERE_TIP), A.title)
        local start = T.StartButton(win, function() A.ShowWalkthrough() end, startTip, win:GetNamedChild("Title"))
        local close = win:GetNamedChild("Close")
        close:SetHandler("OnClicked", pin.Hide)
        local gear = T.Gear(win, close, A.OpenSettings, GetString(SI_LIBFURY_TOOL_SETTINGS_TIP))
        T.TitleIcons(win, pin.Init(win, gear), start)
        tabs = Roles.Tabs(T, win, A.PageTab)
        local body = win:GetNamedChild("Body")
        body:ClearAnchors()
        body:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 98)
        body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -FOOT)
        -- Drag the top or bottom edge to make the window taller; the height is remembered.
        T.Resizable(win, { minW = WIDTH, minH = HEIGHT, sides = "height",
            get = function() return A.SV().pageSize end,
            save = function(w, h) A.SV().pageSize = { w = w, h = h } end }):Fit()

        local rows = SharedButtons(A, o, Fill)
        for _, row in ipairs(def.buttons or {}) do rows[#rows + 1] = row end
        buttons, TrackerText = MakeButtons(A, win, rows)
        count = A.Label(name .. "Count", win, 16, T.SUB, TEXT_ALIGN_RIGHT)
        count:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -24, -20)

        -- With a name of their own: T.TitleIcons has a handler for the same event.
        win:SetHandler("OnEffectivelyShown", function()
            A.PageTab(tab)
            Loop(true)
        end, name)
        win:SetHandler("OnEffectivelyHidden", function() Loop(false) end, name)
        Roles.Row(T, win, o.key)
    end

    function A.PageWindow() return win end
    function A.PageOn() return tab end

    function A.PageTab(key)
        tab = tabs[key] and key or "overview"
        for k, button in pairs(tabs) do A.Theme.TabActive(button, k == tab) end
        for _, b in ipairs(buttons) do b[1]:SetHidden(b[2] ~= tab) end
        Fill()
        if top ~= tab then ZO_Scroll_ResetToTop(win:GetNamedChild("Body")) end
        top = tab
    end

    -- Made ahead of time, once you stand idle after login; it stays hidden until you open it.
    local NoteOpen = L.Prebuild({ function() if not win then Build() end end }, A.name .. ".page")

    -- Opens the window, on the tab you name or the one you were on.
    function A.ShowPage(key)
        NoteOpen()
        if not win then Build() end
        tab, top = key or tab, nil
        if win:IsHidden() then
            pin.Show()             -- its OnEffectivelyShown goes to the tab
        else
            A.PageTab(tab)
            A.Theme.OnTop(win)
        end
    end

    function A.HidePage() pin.Hide() end
    function A.TogglePage()
        if pin.IsOpen() then A.HidePage() else A.ShowStart() end
    end

    -- Draws the window again when it is open; with a tab, only when it is on that one.
    function A.RefreshPage(key)
        if key == nil or key == tab then Fill() end
    end
end
