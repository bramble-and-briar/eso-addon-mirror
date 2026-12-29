-- Fury's Addon Checker: the window (/fchecker). The View drop-down picks what it shows. Each view is a file of its
-- own (ViewStart.lua, ViewCode.lua, ViewErrors.lua, ViewMeasure.lua, ViewSpeed.lua, ViewLoad.lua, ViewSession.lua): it adds itself
-- with C.AddView and is made the first time it is shown, in its own part of the top row (view.bar) and its own page
-- under it (view.page).

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeChecker_Window"
C.PAD = 20
C.BAR_Y = 58

local win, viewDrop
local views, order = {}, {}

-- view = { id =, label = the key of its name in the texts, build = function(view), refresh = function(view),
-- layout = function(view) (optional: after the window changed size) }. view.win is the window.
function C.AddView(view)
    views[view.id] = view
    order[#order + 1] = view
end

-- A label in the window's font and colors.
function C.Label(name, parent, font, color)
    local T = C.Theme
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(T.Font(font or T.FONT_BODY))
    T.Paint(label, color or T.TEXT)
    return label
end

local function Current()
    return views[C.SV().view] or views.start
end

-- The top row: the View drop-down, then the view's `left` controls; `right` ones from the right edge.
function C.LayoutBar(view, left, right)
    local all = { viewDrop }
    for _, control in ipairs(left) do all[#all + 1] = control end
    C.Theme.LayoutBar(view.bar, all, right)
end

local function FillViewDrop(current)
    local T = C.Theme
    local choices = {}
    for _, view in ipairs(order) do choices[#choices + 1] = { id = view.id, label = S[view.label] } end
    T.SortChoices(choices, "start")
    T.SetDrop(viewDrop, { prefix = S.VIEW_PREFIX, choices = choices, value = current.id, allId = false,
        tip = S.VIEW_TIP, onPick = function(id) C.SV().view = id C.Refresh() end })
end

local function ShowView(current)
    for _, view in ipairs(order) do
        if view.bar then
            view.bar:SetHidden(view ~= current)
            view.page:SetHidden(view ~= current)
        end
    end
    if not current.bar then
        local id = string.upper(string.sub(current.id, 1, 1)) .. string.sub(current.id, 2)
        current.win = win
        current.bar = WINDOW_MANAGER:CreateControl(NAME .. id .. "Bar", win.furyBar, CT_CONTROL)
        current.bar:SetAnchorFill(win.furyBar)
        current.page = WINDOW_MANAGER:CreateControl(NAME .. id .. "Page", win, CT_CONTROL)
        current.page:SetAnchorFill(win)
        current.build(current)
    end
    FillViewDrop(current)
    current.refresh(current)
end

function C.Refresh()
    if not win or win:IsHidden() then return end
    ShowView(Current())
end

-- Redraws the window only when it shows that view now.
function C.RefreshView(id)
    if win and not win:IsHidden() and Current().id == id then C.Refresh() end
end

local function Layout()
    local view = Current()
    if view.bar and view.layout then view.layout(view) end
end

local function Build()
    local T = C.Theme
    win = WINDOW_MANAGER:CreateControlFromVirtual(NAME, GuiRoot, "FurysQualityOfLifeChecker_WindowTemplate")
    T.Window(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    T.SetTitle(win, C.title, C.version)
    local close = win:GetNamedChild("Close")
    T.CloseTip(close)
    local start = T.StartButton(win, C.ShowGuide, S.START_TIP)
    T.TitleIcons(win, close, start)
    local bar = WINDOW_MANAGER:CreateControl(NAME .. "Bar", win, CT_CONTROL)
    bar:SetAnchor(TOPLEFT, win, TOPLEFT, C.PAD, C.BAR_Y)
    bar:SetAnchor(TOPRIGHT, win, TOPRIGHT, -C.PAD, C.BAR_Y)
    bar:SetHeight(30)
    win.furyBar = bar
    viewDrop = T.DropDown(NAME .. "View", bar)
    T.KeepSize(win, { onSize = Layout })
end

-- Showing
function C.ShowWindow()
    if not win then Build() end
    if win:IsHidden() then SCENE_MANAGER:ShowTopLevel(win) end
    C.Theme.OnTop(win)
    C.Refresh()
end

-- Opens the window on one view.
function C.ShowView(id)
    if views[id] then C.SV().view = id end
    C.ShowWindow()
end

function C.HideWindow()
    if win then SCENE_MANAGER:HideTopLevel(win) end
end

function C.ToggleWindow()
    if win and not win:IsHidden() then C.HideWindow() else C.ShowWindow() end
end

local guide

function C.ShowGuide()
    guide = guide or WINDOW_MANAGER:CreateControlFromVirtual("FurysQualityOfLifeChecker_StartHere", GuiRoot,
        "FurysQualityOfLifeChecker_StartHereTemplate")
    C.Theme.StartPage(guide, S.GUIDE_INTRO, {
        { title = S.GUIDE_GET_TITLE, lines = { S.GUIDE_GET_1, S.GUIDE_GET_2 } },
        { title = S.GUIDE_READ_TITLE, lines = { S.GUIDE_READ_1, S.GUIDE_READ_2, S.GUIDE_READ_3 } },
        { title = S.GUIDE_MEASURE_TITLE,
          lines = { S.GUIDE_MEASURE_1, S.GUIDE_MEASURE_2, S.GUIDE_MEASURE_3, S.GUIDE_MEASURE_4, S.GUIDE_MEASURE_5 } },
        { title = S.GUIDE_LIMITS_TITLE, lines = { S.GUIDE_LIMITS_1, S.GUIDE_LIMITS_2 } },
    })
end
