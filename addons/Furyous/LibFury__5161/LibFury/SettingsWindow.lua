-- The settings window: an addon's whole settings page in a Fury window, with a menu on the left. Made from the
-- option list LibAddonMenu shows, so both change the same saved values. This file makes the window and opens it;
-- SettingsWords, Rows, Page, Menu and Walk hold what is in it.

local L = LibFury
local Inner = L.inner
local S = Inner.Settings
local Select = S.Select
local WINDOW_W, WINDOW_H, MENU_W, PAD = S.WINDOW_W, S.WINDOW_H, S.MENU_W, S.PAD

-- After a change: the page and the menu say it, and so does the game's settings page.
local function Changed(W)
    local sw, opts = W.sw, W.opts
    for _, refresh in ipairs(sw.current and sw.current.refresh or {}) do refresh() end
    for _, row in ipairs(sw.rows) do row.Refresh() end
    if opts.panel and opts.panel.controlsToRefresh then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", opts.panel)
    end
end

-- The pages: a walkthrough's steps, or the boxes of the option list.
local function FillEntries(W, options)
    local sw, opts = W.sw, W.opts
    if W.walk then
        sw.entries = {}
        if opts.video and opts.video ~= "" then S.AddVideo(opts.steps, opts.video) end
        if not opts.plain then S.AddSite(opts.steps, W.T) end
        for index, step in ipairs(opts.steps) do
            sw.entries[index] = { title = S.Value(step.title), note = S.Value(step.note), intro = step.intro,
                                  idea = S.Value(step.idea), controls = step.controls or {}, words = "" }
        end
        return
    end
    sw.entries = S.Entries(options, opts)
    if opts.kinds then S.AddKinds(sw.entries, opts) end
    -- 3 or more group headings = Jump to links (JumpTo in SettingsMenu.lua)
    local groups = 0
    for _, entry in ipairs(sw.entries) do
        if entry.group then
            groups = groups + 1
            sw.firstGroup = sw.firstGroup or entry
        end
    end
    sw.jump = groups >= 3
end

-- Opens the page you were on last time (the first one the first time).
local function SelectSaved(W)
    local T, sw = W.T, W.sw
    local wanted = T.saved and T.saved.furySettingsPage
    local chosen
    for _, entry in ipairs(sw.entries) do
        if not entry.group then
            chosen = chosen or entry
            if entry.title == wanted then chosen = entry end
        end
    end
    if chosen then Select(W, chosen) end
end

local function MakeWindow(W)
    local T, sw, name = W.T, W.sw, W.name
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    W.win = win
    win:SetDimensions(W.windowW, WINDOW_H)
    win:SetDrawTier(T.WINDOW_TIER)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local pos = T.saved and T.saved.furySettingsPos
    if pos then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos[1], pos[2])
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    win:SetHandler("OnMoveStop", function(self)
        if T.saved then T.saved.furySettingsPos = { self:GetLeft(), self:GetTop() } end
    end)
    win:SetHandler("OnHide", function()
        T.HideTip()
        if W.opts.onHide then W.opts.onHide() end   -- an addon that asks something after a change
    end)

    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetEdgeTexture("", 1, 1, 2)
    local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() sw:Hide() end)
    return close
end

-- The title bar: Start here, the settings gear, and the other Fury addons, one click each.
local function AddTitleBar(W, close)
    local T, sw, win, opts = W.T, W.sw, W.win, W.opts
    T.SetTitle(win, opts.title or W.MENU_NAME, opts.version or "")
    local start, gear
    if opts.start then
        -- Start = true makes Start here open this window's first page (the
        -- Overview), with the search box cleared so the whole menu shows.
        local onStart = opts.start
        if onStart == true then
            onStart = function()
                if W.search and W.search:GetText() ~= "" then W.search:SetText("") end
                if sw.entries[1] then Select(W, sw.entries[1]) end
            end
        end
        start = T.StartButton(win, onStart, opts.startTip or GetString(SI_LIBFURY_WHAT_EACH_FEATURE_DOES_IN_PLAIN))
    end
    if opts.gear then
        gear = T.Gear(win, close, opts.gear, opts.gearTip or GetString(SI_GAME_MENU_SETTINGS))
    end
    L:NotMain(win)   -- a settings or Start here window is a helper window
    T.TitleIcons(win, gear or close, start)
end

-- Above the menu, the drop-down that switches to another Fury addon's settings. Returns where the next thing
-- goes.
local function AddSwitch(W, top)
    local T, sw, win, name = W.T, W.sw, W.win, W.name
    local others = 0
    for _, entry in ipairs(L.all) do
        if entry.settings then others = others + 1 end
    end
    if others < 2 then return top end
    local switch = T.AddonSwitch(name .. "Switch", win, function() sw:Hide() end, MENU_W)
    switch:SetAnchor(TOPLEFT, W.frame, TOPLEFT, PAD, top)
    ZO_PostHookHandler(win, "OnEffectivelyShown", function() switch.Fill() end)
    return top + 28 + 8
end

local function Build(W, noPage)
    local T, sw = W.T, W.sw
    local close = MakeWindow(W)
    local win, name = W.win, W.name
    T.Window(win)
    -- Drag the top or bottom edge to make the window taller. The pages are laid out for its
    -- width, so the width stays.
    sw.resize = T.Resizable(win, {
        minW = W.windowW, minH = WINDOW_H, sides = "height",
        get = function() return T.saved and T.saved.furySettingsSize end,
        save = function(w, h) if T.saved then T.saved.furySettingsSize = { w = w, h = h } end end,
        moved = function() if T.saved then T.saved.furySettingsPos = { win:GetLeft(), win:GetTop() } end end,
    })
    sw.resize:Fit()
    T.CloseTip(close)
    AddTitleBar(W, close)
    W.frame = S.AddFrame(W, 46 + 14)
    local top = AddSwitch(W, 46 + 14)
    S.AddMenu(W, S.AddJumpRow(W, S.AddSearch(W, top)))

    -- The line between the menu and the page.
    local split = T.Rect(name .. "Split", win, T.EDGE, DL_BACKGROUND, 2)
    split:SetAlpha(0.7)
    split:SetAnchor(TOPLEFT, W.frame, TOPLEFT, PAD + MENU_W + PAD / 2, top)
    split:SetAnchor(BOTTOMLEFT, W.frame, BOTTOMLEFT, PAD + MENU_W + PAD / 2, -PAD)
    split:SetWidth(1)

    -- Right: the page of the entry you picked.
    W.body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
    W.body:SetAnchor(TOPLEFT, W.frame, TOPLEFT, PAD * 2 + MENU_W, top)
    W.body:SetAnchor(BOTTOMRIGHT, W.frame, BOTTOMRIGHT, -PAD, -PAD)
    W.bodyChild = W.body:GetNamedChild("ScrollChild")
    W.bodyTop = top
    sw.holder = WINDOW_MANAGER:CreateControl(name .. "Holder", win, CT_CONTROL)
    sw.holder:SetHidden(true)
    if W.opts.kinds then S.AddCard(W, top) end

    SCENE_MANAGER:RegisterTopLevel(win, false)
    S.Filter(W)
    if not noPage then SelectSaved(W) end
end

-- title (optional): the page to open on, by its name in the menu.
local function ShowSettings(W, title)
    local T, sw = W.T, W.sw
    if sw.noteOpen then sw.noteOpen() end   -- notes the opening (L.Prebuild)
    if not W.win then
        Build(W)
    elseif W.win:IsHidden() then
        sw.resize:Fit()
    end
    if not sw.current then SelectSaved(W) end   -- made ahead without its page (sw:Prebuild)
    for _, entry in ipairs(title and sw.entries or {}) do
        if entry.title == title and not entry.group and sw.selected ~= entry then Select(W, entry) end
    end
    local win = W.win
    SCENE_MANAGER:ShowTopLevel(win)
    T.OnTop(win)
    -- Settings may have changed on the game's settings page or by a key since last time.
    if sw.current then for _, refresh in ipairs(sw.current.refresh) do refresh() end end
    for _, row in ipairs(sw.rows) do row.Refresh() end
    -- Draw the menu again once the window is on screen.
    zo_callLater(function()
        if win and not win:IsHidden() then
            for _, row in ipairs(sw.rows) do row.Refresh() end
        end
    end, 50)
end

-- The walkthrough opens on the step asked for (step 1 by default: a new player goes on where they stopped).
local function ShowWalk(W, step)
    local T, sw = W.T, W.sw
    if not W.win then S.BuildWalk(W) end
    sw.away = nil
    local win = W.win
    SCENE_MANAGER:ShowTopLevel(win)
    T.OnTop(win)   -- also when it was already open behind another window
    local open = W.opts.dots and T.OpenGuide()
    S.GoTo(W, open and (step or 1) == 1 and open.step or step or 1)
end

local function AddMethods(W)
    local sw = W.sw
    local function IsOpen() return W.win ~= nil and not W.win:IsHidden() end

    function sw:Show(step)
        if W.walk then ShowWalk(W, step) else ShowSettings(W, step) end
    end

    function sw:Hide()
        if W.win then SCENE_MANAGER:HideTopLevel(W.win) end
    end

    -- Redraws the step you are on (after a change made outside the walkthrough).
    function sw:Refresh()
        if IsOpen() then Changed(W) end
    end

    function sw:Toggle()
        if IsOpen() then sw:Hide() else sw:Show() end
    end

    -- An addon whose main window is its settings window can have it made ahead of time, hidden,
    -- once you stand idle after login (L.Prebuild).
    function sw:Prebuild()
        if W.walk then return end
        -- The window and its page are two steps (it was 0.28 s in one). Only when this character
        -- opened it in the last 7 days.
        sw.noteOpen = L.Prebuild({
            function() if not W.win then Build(W, true) end end,
            function() if W.win and not sw.current then SelectSaved(W) end end,
        }, W.ADDON_NAME .. ".settings")
    end

    function sw:IsShown()
        return IsOpen()
    end
end

Inner.AddPart(function(T, K)
    function T.SettingsWindow(options, opts)
        opts = opts or {}
        local walk = opts.steps ~= nil   -- a first-time walkthrough
        local sw = { pages = {}, rows = {}, cards = {} }
        -- W = this window for the Settings files; sw = the same window for the addon that asked for it.
        local W = { T = T, sw = sw, opts = opts, walk = walk, count = 0, dots = {}, ADDON_NAME = K.ADDON_NAME,
            MENU_NAME = K.MENU_NAME, name = K.ADDON_NAME .. (opts.name or (walk and "FuryWalk" or "FurySettings")),
            width = walk and (S.GUIDE_W - 2 * PAD - 28) or (WINDOW_W - MENU_W - 3 * PAD - 28),   -- 28: the scroll bar
            windowW = opts.kinds and S.KINDS_W or WINDOW_W }   -- wider with kinds of help: their card is on the right
        function W.Changed() Changed(W) end
        FillEntries(W, options)
        AddMethods(W)
        return sw
    end
end)
