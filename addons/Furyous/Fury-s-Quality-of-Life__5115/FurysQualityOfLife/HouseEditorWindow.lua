-- Fury's Quality of Life - House editor, the window around its seven tabs and when it shows. The first
-- tab, How do I (what to press for the common jobs), is here; each other tab has a file of its own.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local S = QOL.SV
local Btn, Label = U.Btn, U.Label

local NAME, WIDTH = U.NAME, U.WIDTH
local HEIGHT, PAGE_TOP, PAGE_BOTTOM = 770, 150, -92
local HOW_H = 70                    -- one job on the How do I tab
local TAB_GAP, TAB_PAD = 4, 28      -- between tabs, and the room around a tab's name
local SCENES = { hud = true, hudui = true, housingEditorHud = true, housingEditorHudUI = true }

-- key, name, and the plain sentence under the tabs
local TABS = {
    { key = "how", name = SI_FURYSQUALITYOFLIFE_HE_TAB_HOW, about = SI_FURYSQUALITYOFLIFE_HE_ABOUT_HOW },
    { key = "item", name = SI_FURYSQUALITYOFLIFE_HE_TAB_ITEM, about = SI_FURYSQUALITYOFLIFE_HE_ABOUT_ITEM },
    { key = "group", name = SI_FURYSQUALITYOFLIFE_HE_TAB_GROUP, about = SI_FURYSQUALITYOFLIFE_HE_ABOUT_GROUP },
    { key = "layout", name = SI_FURYSQUALITYOFLIFE_HE_TAB_LAYOUT, about = SI_FURYSQUALITYOFLIFE_HE_ABOUT_LAYOUT },
    { key = "helpers", name = SI_FURYSQUALITYOFLIFE_HE_TAB_HELPERS, about = SI_FURYSQUALITYOFLIFE_HE_ABOUT_HELPERS },
    { key = "backups", name = SI_FURYSQUALITYOFLIFE_HE_TAB_BACKUPS, about = SI_FURYSQUALITYOFLIFE_HE_ABOUT_BACKUPS },
    { key = "copies", name = SI_FURYSQUALITYOFLIFE_HE_TAB_COPIES, about = SI_FURYSQUALITYOFLIFE_HE_ABOUT_COPIES },
}

-- How do I tab: the common jobs, each with the few steps it takes and a button that goes there
-- The window
-- How do I tab: the common jobs, each with the few steps it takes and a button that goes there
local HOW = {
    { "item", SI_FURYSQUALITYOFLIFE_HE_HOW_ITEM, SI_FURYSQUALITYOFLIFE_HE_HOW_ITEM_TEXT },
    { "group", SI_FURYSQUALITYOFLIFE_HE_HOW_GROUP, SI_FURYSQUALITYOFLIFE_HE_HOW_GROUP_TEXT },
    { "layout", SI_FURYSQUALITYOFLIFE_HE_HOW_LAYOUT, SI_FURYSQUALITYOFLIFE_HE_HOW_LAYOUT_TEXT },
    { "helpers", SI_FURYSQUALITYOFLIFE_HE_HOW_HELPERS, SI_FURYSQUALITYOFLIFE_HE_HOW_HELPERS_TEXT },
    { "backups", SI_FURYSQUALITYOFLIFE_HE_HOW_BACKUPS, SI_FURYSQUALITYOFLIFE_HE_HOW_BACKUPS_TEXT },
    { "copies", SI_FURYSQUALITYOFLIFE_HE_HOW_COPIES, SI_FURYSQUALITYOFLIFE_HE_HOW_COPIES_TEXT },
    { "strip", SI_FURYSQUALITYOFLIFE_HE_HOW_SMALL, SI_FURYSQUALITYOFLIFE_HE_HOW_SMALL_TEXT },
}

function U.makers.how(tab)
    local T = QOL.Theme
    local p = tab.control
    for i, how in ipairs(HOW) do
        local y = (i - 1) * HOW_H
        local button = Btn(NAME .. "How" .. i, p, Text(how[2]), Text(SI_FURYSQUALITYOFLIFE_HE_HOW_TIP), function()
            if how[1] == "strip" then U.SetStrip(true) else U.ShowTab(how[1]) end
        end)
        button:SetAnchor(TOPLEFT, p, TOPLEFT, 0, y)
        U.WideLabel(NAME .. "HowText" .. i, p, y + 32, T.FONT_SMALL, T.SUB, Text(how[3]))
    end
    local keys = Label(NAME .. "HowKeys", p, T.FONT_SMALL, T.MUTED, Text(SI_FURYSQUALITYOFLIFE_HE_HOW_KEYS))
    keys:SetAnchor(BOTTOMLEFT, p, BOTTOMLEFT, 0, 0)
    keys:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, 0, 0)
end

-- What shows in the window
function U.Fill()
    if not U.win or U.win.top:IsHidden() then return end
    local tab = U.win.tabs[U.win.current]
    if tab and tab.Fill then tab.Fill() end
    U.win.undo:SetEnabled(#HE.undo > 0)
    U.win.redo:SetEnabled(#HE.redo > 0)
    U.win.stop:SetHidden(not HE.Busy())
end

function U.ShowTab(key)
    if U.win.current and key ~= U.win.current then
        if HE.Marks.HasPreview() then U.Status("") end
        HE.Marks.Preview(nil)
    end
    if key == "layout" or key == "copies" then U.bagsStale = true end
    U.win.current = key
    S().heTab = key
    U.win.about:SetText(Text(U.win.tabs[key].about))
    for _, t in ipairs(TABS) do
        U.win.tabs[t.key].control:SetHidden(t.key ~= key)
        QOL.Theme.TabActive(U.win.tabs[t.key].button, t.key == key)
    end
    U.Fill()
end

-- Making the window
local function MakeFrame()
    local T = QOL.Theme
    local top = U.TopWindow(NAME, WIDTH, HEIGHT, "heX", "heY", LEFT, 60, 0)
    U.win.top = top
    local title = Label(NAME .. "Title", top, T.FONT_TITLE, T.TEXT)
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 12)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Close", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", U.Close)
    T.CloseTip(close)
    T.Window(top)
    T.SetTitle(top, Text(SI_FURYSQUALITYOFLIFE_HE_TITLE), QOL.version)
    T.NotMain(top)
    T.TitleIcons(top, close)
    return top
end

local function MakeTabBar(top)
    local bar = WINDOW_MANAGER:CreateControl(NAME .. "Tabs", top, CT_CONTROL)
    bar:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 58)
    bar:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 58)
    bar:SetHeight(32)
    return bar
end

-- A tab's button, right of the last one, and its empty page
local function MakeTab(t, bar, top, last)
    local button = QOL.Theme.Tab(NAME .. "Tab" .. t.key, bar, { OnClicked = function() U.ShowTab(t.key) end })
    button:SetText(Text(t.name))
    if last then
        button:SetAnchor(LEFT, last, RIGHT, TAB_GAP, 0)
    else
        button:SetAnchor(LEFT, bar, LEFT, 0, 0)
    end
    local control = WINDOW_MANAGER:CreateControl(NAME .. "Page" .. t.key, top, CT_CONTROL)
    control:SetAnchor(TOPLEFT, top, TOPLEFT, 20, PAGE_TOP)
    control:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -20, PAGE_BOTTOM)
    U.win.tabs[t.key] = { button = button, control = control, about = t.about }
    return button
end

local function MakeTabs(top)
    local T = QOL.Theme
    local bar = MakeTabBar(top)
    local last
    local textWidth = 0
    for _, t in ipairs(TABS) do
        last = MakeTab(t, bar, top, last)
        textWidth = textWidth + last:GetLabelControl():GetTextWidth()
    end
    -- the room around each name shrinks when long names would push the last tab out of the window
    local pad = math.min(TAB_PAD, zo_floor((WIDTH - 40 - TAB_GAP * (#TABS - 1) - textWidth) / #TABS))
    for _, t in ipairs(TABS) do
        local button = U.win.tabs[t.key].button
        button:SetDimensions(button:GetLabelControl():GetTextWidth() + pad, 32)
    end
    T.TabLine(NAME .. "TabLine", bar)
    U.win.about = Label(NAME .. "About", top, T.FONT_SMALL, T.MUTED)
    U.win.about:SetAnchor(TOPLEFT, top, TOPLEFT, 20, 100)
    U.win.about:SetAnchor(TOPRIGHT, top, TOPRIGHT, -20, 100)
end

-- The bottom: what is happening, Undo, Redo, Stop
local function MakeBottom(top)
    local T = QOL.Theme
    U.win.status = Label(NAME .. "Status", top, T.FONT_BODY, T.WARN)
    U.win.status:SetAnchor(BOTTOMLEFT, top, BOTTOMLEFT, 20, -56)
    U.win.status:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -20, -56)
    U.win.undo = Btn(NAME .. "Undo", top, Text(SI_FURYSQUALITYOFLIFE_HE_UNDO), Text(SI_FURYSQUALITYOFLIFE_HE_UNDO_TIP), U.Undo)
    U.win.redo = Btn(NAME .. "Redo", top, Text(SI_FURYSQUALITYOFLIFE_HE_REDO), Text(SI_FURYSQUALITYOFLIFE_HE_REDO_TIP), function()
        if not HE.Redo(U.Done) then U.Status(Text(SI_FURYSQUALITYOFLIFE_HE_NOTHING)) end
    end)
    U.win.stop = Btn(NAME .. "Stop", top, Text(SI_FURYSQUALITYOFLIFE_HE_STOP), Text(SI_FURYSQUALITYOFLIFE_HE_STOP_TIP), function()
        HE.Stop()
        U.Status(Text(SI_FURYSQUALITYOFLIFE_HE_STOPPED))
    end)
    U.win.undo:SetAnchor(BOTTOMLEFT, top, BOTTOMLEFT, 20, -16)
    U.win.redo:SetAnchor(LEFT, U.win.undo, RIGHT, 8, 0)
    U.win.stop:SetAnchor(LEFT, U.win.redo, RIGHT, 8, 0)
    U.win.stop:SetHidden(true)
    U.win.small = Btn(NAME .. "Small", top, Text(SI_FURYSQUALITYOFLIFE_HE_SMALL), Text(SI_FURYSQUALITYOFLIFE_HE_SMALL_TIP),
        function() U.SetStrip(true) end)
    U.win.small:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -20, -16)
end

function U.MakeWindow()
    if U.win then return end
    U.win = { tabs = {} }
    local top = MakeFrame()
    MakeTabs(top)
    MakeBottom(top)
    for _, t in ipairs(TABS) do U.makers[t.key](U.win.tabs[t.key]) end
    local first = S().heTab or "how"
    if not U.win.tabs[first] then first = "how" end
    U.ShowTab(first)
end

-- When it shows
local function SceneOK()
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene ~= nil and SCENES[scene:GetName()] == true
end

local function UpdateSmall(show)
    if show and not U.strip then U.MakeStrip() end
    if not U.strip then return end
    U.strip.top:SetHidden(not show)
    if show then U.strip.Fill() end
end

local function UpdateFull(show)
    if not U.win then return end
    local was = not U.win.top:IsHidden()
    U.win.top:SetHidden(not show)
    if show and not was then
        U.bagsStale = true
        U.Fill()
    end
    if not show and was then HE.Marks.Preview(nil) end
end

function U.UpdateShown()
    local show = U.wanted and U.houseOn and SceneOK()
    local small = S().heStrip == true
    UpdateSmall(show and small)
    UpdateFull(show and not small)
    if not show then QOL.Theme.HideTip() end
end

function U.Close()
    U.wanted, U.autoOpened = false, false
    U.UpdateShown()
end

-- The small window in place of this one, or this one again.
function U.SetStrip(on)
    S().heStrip = on
    if not on then U.MakeWindow() end
    U.UpdateShown()
end
