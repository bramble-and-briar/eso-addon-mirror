-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

LibLFCrafting = { Crafting = {}, Deconstruction = {}, Writs = {}, Rewards = {}, Tracker = {}, Progress = {} }

local ui = {}
LibLFCrafting.UI = ui

ui.craftFill = { 0.34, 0.20, 0.065, 1 }
ui.craftHover = { 0.48, 0.29, 0.08, 1 }

ui.deconstructIcon = "EsoUI/Art/Crafting/enchantment_tabIcon_deconstruction_up.dds"

ui.actionWidth, ui.actionHeight = 241, 38

local gold = ZO_ColorDef:New(0.92, 0.73, 0.45)
local ivory = ZO_ColorDef:New(0.95, 0.91, 0.84)
local muted = ZO_ColorDef:New(0.75, 0.70, 0.64)
local warning = ZO_ColorDef:New(1, 0.63, 0.51)
local active = { 0.24, 0.18, 0.11, 1 }
local idle = { 0.11, 0.10, 0.08, 1 }
local stationFill = { 0.10, 0.087, 0.073, 1 }
local tabTop, contentTop = 80, 122
local tabEdge = { 0.58, 0.43, 0.25, 1 }
local tabFills = {
    active = stationFill,
    idle = { 0.064, 0.055, 0.046, 1 },
    hover = { 0.17, 0.135, 0.09, 1 },
}

local function Place(control, parent, x, y, width, height)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, height)
    return control
end

local function Label(parent, x, y, width, height, text, font, colour)
    local control = Place(WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL), parent, x, y, width, height)
    control:SetFont(font or "ZoFontGame")
    control:SetColor((colour or ivory):UnpackRGBA())
    control:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    control:SetText(text or "")
    return control
end

local function Panel(parent, x, y, width, height, fill)
    local control = Place(WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP), parent, x, y, width, height)
    control:SetDrawLayer(DL_BACKGROUND)
    control:SetCenterColor(unpack(fill))
    control:SetEdgeColor(0.30, 0.24, 0.18, 1)
    control:SetMouseEnabled(false)
    return control
end

local function Icon(parent, x, y, size, texture)
    local control = Place(WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE), parent, x, y, size, size)
    control:SetMouseEnabled(false)

    if texture then control:SetTexture(texture) end

    return control
end

local function UpdateButtonFill(button)
    local hovered = button.hovered
    local fill

    if button.fills then
        local fills = button.fills
        fill = button.selected and fills.active or hovered and fills.hover or fills.idle
    else
        fill = (hovered or button.selected) and active or idle
    end

    button.backdrop:SetCenterColor(unpack(fill))
end

-- Raise the selected face without moving the hit area under the pointer.
local function SetTabSelected(tab, selected)
    local inset = selected and 0 or 6
    local face = tab.backdrop

    face:ClearAnchors()
    face:SetAnchor(TOPLEFT, tab, TOPLEFT, 0, inset)
    face:SetHeight(contentTop - tabTop - inset)
    if selected then
        face:SetEdgeColor(unpack(tabEdge))
    else
        face:SetEdgeColor(0.25, 0.21, 0.16, 1)
    end

    tab.label:ClearAnchors()
    tab.label:SetAnchor(CENTER, tab, CENTER, 0, inset / 2)
    tab.tabJoin:SetHidden(not selected)
end

-- Shrink captions only when they exceed the available width at the current UI scale.
local function FitCaption(label, text, available)
    label:SetScale(1)
    local width = math.ceil(label:GetStringWidth(text) / GetUIGlobalScale())

    label:SetWidth(math.max(available, width))

    if width > available then label:SetScale(available / width) end
end

-- A different pane can reuse a button with the same text but less space.
local function RefreshCaption(button)
    local text, width = button.label:GetText(), button:GetWidth()
    if text == button.captionText and width == button.captionWidth then return end

    button.captionText, button.captionWidth = text, width
    FitCaption(button.label, text, width - 2 * (button.captionInset or 4))
end

local function SetButton(button, isActive, isEnabled)
    if button.craft then return ui.SetCraftEnabled(button, isEnabled) end
    if button.tabJoin and button.selected ~= isActive then SetTabSelected(button, isActive) end
    button.selected = isActive

    if button.captionWidth then RefreshCaption(button) end

    if isEnabled == false then
        button.hovered = false
        if button.summary and InformationTooltip:GetOwner() == button then ClearTooltip(InformationTooltip) end
    end

    button:SetEnabled(isEnabled ~= false)
    button:SetAlpha(isEnabled == false and 0.48 or 1)
    UpdateButtonFill(button)
    button.label:SetColor((isActive and gold or ivory):UnpackRGBA())
end

local function ShowButtonTooltip(button)
    InitializeTooltip(InformationTooltip, button, BOTTOMRIGHT, 0, button.summary and -32 or -8, TOPRIGHT)
    SetTooltipText(InformationTooltip, button.tooltipText)
end

local function ClearButtonTooltip(button)
    if InformationTooltip:GetOwner() == button then
        ClearTooltip(InformationTooltip)
    end
end

-- Centre the caption on the entire button, independently of its icon.
local function CentreCaption(button)
    local label = button.label

    label:ClearAnchors()
    label:SetAnchor(CENTER, button, CENTER, 0, 0)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)
end

-- Fit a button's caption now and on subsequent SetButton calls.
function ui.FitButtonCaption(button)
    CentreCaption(button)
    RefreshCaption(button)
end

local function Button(parent, x, y, width, height, text, onClick, texture, tooltipText)
    local control = Place(WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON), parent, x, y, width, height)
    control:SetMouseEnabled(true)
    control.backdrop = Panel(control, 0, 0, width, height, idle)
    control.label = Label(control, 0, 0, width, height, text)

    if texture then
        -- Reserve the icon width on both sides of tab and glyph filter
        -- captions so the text stays centred on the whole button.
        local inset, size, gap = 4, 18, 2

        control.captionIcon = Icon(control, inset, (height - size) / 2, size, texture)
        control.captionInset = inset + size + gap
        CentreCaption(control)
        FitCaption(control.label, text, width - 2 * control.captionInset)
    else
        control.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    end

    control.tooltipText = tooltipText
    control:SetHandler("OnClicked", onClick)
    control:SetHandler("OnMouseEnter", function()
        local state = control:GetState()
        if state ~= BSTATE_DISABLED and state ~= BSTATE_DISABLED_PRESSED then
            control.hovered = true
            UpdateButtonFill(control)
            if control.tooltipText then ShowButtonTooltip(control) end
        end
    end)

    local function OnExit()
        if control.hovered then
            control.hovered = false
            UpdateButtonFill(control)
        end
        ClearButtonTooltip(control)
    end

    control:SetHandler("OnMouseExit", OnExit)
    control:SetHandler("OnEffectivelyHidden", OnExit)
    return control
end

ui.Place = Place
ui.Label = Label
ui.Panel = Panel
ui.Icon = Icon
ui.SetButton = SetButton
ui.ShowButtonTooltip = ShowButtonTooltip
ui.ClearButtonTooltip = ClearButtonTooltip
ui.Button = Button
ui.gold = gold
ui.ivory = ivory
ui.muted = muted
ui.warning = warning
ui.active = active
ui.idle = idle

-- Fit the station window and retain the player’s preferred height on smaller screens.
function ui.FitWindow(root, settings, minWidth, minHeight)
    local width, height = GuiRoot:GetDimensions()
    local availableHeight = math.max(1, height - 108)
    local scale = math.min(1, math.max(1, width - 32) / minWidth, availableHeight / minHeight)
    local maxHeight = math.max(minHeight, availableHeight / scale)
    root:SetScale(scale)
    root:SetDimensionConstraints(minWidth, minHeight, minWidth, maxHeight)
    root:SetHeight(math.max(minHeight, math.min(settings.height or minHeight, maxHeight)))

    local position = settings.position
    root:ClearAnchors()
    root:SetAnchor(CENTER, GuiRoot, CENTER, position.x or math.min(240, width * 0.14), position.y or 0)
end

function ui.SaveWindowPosition(root, position)
    local x, y = root:GetCenter()
    local centreX, centreY = GuiRoot:GetCenter()
    position.x, position.y = x - centreX, y - centreY
end

-- Leave mouse input with the window's native resize handle. Draw the
-- arrow in strips so it doesn't need a particular font or texture.
local function ResizeArrow(root)
    local wm = WINDOW_MANAGER
    local transparent = { 0, 0, 0, 0 }
    local arrow = wm:CreateControl(nil, root, CT_CONTROL)
    local bronze = ZO_ColorDef:New(0.57, 0.45, 0.31)
    local hovered

    arrow:SetDimensions(28, 14)
    arrow:SetAnchor(BOTTOM, root, BOTTOM, 0, 0)
    arrow:SetMouseEnabled(false)
    arrow.tooltipText = "Drag to resize"

    local strips = { Panel(arrow, 13, 1, 2, 12, transparent) }

    for i = 1, 3 do
        local x, width = 13 - i, 2 + 2 * i

        strips[#strips + 1] = Panel(arrow, x, 1 + i, width, 1, transparent)
        strips[#strips + 1] = Panel(arrow, x, 12 - i, width, 1, transparent)
    end

    local function Highlight(active)
        if hovered == active then return end

        hovered = active
        local colour = active and gold or bronze

        for _, strip in ipairs(strips) do
            strip:SetCenterColor(colour:UnpackRGBA())
            strip:SetEdgeColor(colour:UnpackRGBA())
        end

        if active then ShowButtonTooltip(arrow) else ClearButtonTooltip(arrow) end
    end

    Highlight(false)
    arrow:SetHandler("OnUpdate", function()
        Highlight(MouseIsOver(arrow) and wm:GetMouseOverControl() == root)
    end)
    arrow:SetHandler("OnEffectivelyHidden", function() Highlight(false) end)
end

local function MakeDraggable(root, header)
    header:SetMouseEnabled(true)
    header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            root:StartMoving()
        end
    end)

    header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            root:StopMovingOrResizing()
        end
    end)
end

-- Build a keyboard station window and return the initial view for its
-- tabs and content. Each host owns its settings, stock UI transitions
-- and screen resize registration. Call view.fit when reopening the station.
function ui.StationFrame(options)
    local name, settings = options.name, options.settings
    local width, height = 1000, options.minHeight
    local root = WINDOW_MANAGER:CreateTopLevelWindow(name .. "Window")

    local function Fit()
        ui.FitWindow(root, settings, width, height)
    end

    local function SavePosition()
        ui.SaveWindowPosition(root, settings.position)
    end

    root:SetDimensions(width, height)
    root:SetResizeHandleSize(14)
    root:SetMovable(true)
    root:SetClampedToScreen(true)
    root:SetDrawTier(DT_MEDIUM)
    root:SetMouseEnabled(true)
    root:SetHidden(true)
    Fit()
    root:SetHandler("OnMoveStop", SavePosition)
    root:SetHandler("OnResizeStop", function()
        settings.height = root:GetDesiredHeight()
        SavePosition()
    end)

    local background = Panel(root, 0, 0, width, height, stationFill)

    background:ClearAnchors()
    background:SetAnchorFill(root)

    -- Share the outer frame's right and bottom edges. Only the top and
    -- left edges of the detail pane draw dividers inside the window.
    local x, y = 504, contentTop
    local detail = Panel(root, x, y, width - x, height - y, { 0.069, 0.062, 0.055, 1 })

    detail:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, x, 0)
    ResizeArrow(root)

    local header = Place(WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL), root, 0, 0, 816, 76)

    MakeDraggable(root, header)

    -- Gear stations set a longer, localised skill name on each visit.
    local skill = Label(header, 24, 23, 600, 38, options.title, "ZoFontWinH2")

    -- Keep the station-entry argument nil for older hosts. The second
    -- argument distinguishes a manual return from an input mode change.
    local stock = options.stock
    local back = Button(stock.control, 0, 0, options.backWidth, 32, "Use " .. name, function()
        options.onReturn(nil, true)
    end)

    back:ClearAnchors()

    -- Provisioning calls its mode bar "tabs". Its right edge stays put as
    -- the title changes. Leave room for quest pins above the mode icons.
    local bar = stock.modeBar or stock.tabs
    if bar and (not options.backAnchor or options.backAnchor == stock.activeTab) then
        back:SetAnchor(BOTTOMRIGHT, bar, TOPRIGHT, 0, -16)
        back:SetClampedToScreen(true)
    else
        back:SetAnchor(RIGHT, options.backAnchor or stock.modeBarLabel, LEFT, -16, 0)
    end

    back:SetHidden(true)

    local default = Button(root, 827, 26, 149, 32, "Use default UI", function() options.onDefault() end)

    return { root = root, tabs = {}, fit = Fit, skill = skill, back = back, default = default }
end

-- Call once after adding all station buttons to view.tabs. Draw the divider
-- over both panes and cover it only inside the selected tab's side edges.
function ui.StyleTabs(view)
    local width = view.root:GetDimensions()
    local divider = Panel(view.root, 1, contentTop - 1, width - 2, 2, tabEdge)

    divider:SetEdgeColor(unpack(tabEdge))
    divider:SetDrawLevel(2)

    for _, tab in pairs(view.tabs) do
        local tabWidth = tab:GetDimensions()
        local height = contentTop - tabTop

        tab:SetHeight(height)
        tab.fills = tabFills
        tab.backdrop:SetDrawLevel(1)
        tab.tabJoin = Panel(tab, 1, height - 2, tabWidth - 2, 4, stationFill)
        tab.tabJoin:SetEdgeColor(unpack(stationFill))
        tab.tabJoin:SetDrawLevel(3)

        if tab.captionIcon then
            -- The raised backdrop can cover textures on the background layer.
            tab.captionIcon:SetDrawLayer(DL_CONTROLS)
            tab.captionIcon:ClearAnchors()
            tab.captionIcon:SetAnchor(LEFT, tab.backdrop, LEFT, 4, 0)
        end

        SetTabSelected(tab, tab.selected)
        UpdateButtonFill(tab)
    end
end

-- Override only the factories or colours a particular host needs.
function ui.PanelStyle(overrides)
    if not overrides then return ui end

    return setmetatable({}, {
        __index = function(_, key) return overrides[key] or ui[key] end,
    })
end

-- Keep the three common tabs at the right edge, independent of how many
-- station-specific tabs the host has. Each host supplies its own page IDs.
function ui.CraftingTabs(root, tabs, change, pages)
    local function Tab(key, x, width, text, texture)
        tabs[key] = Button(root, x, 80, width, 32, text, function() change(key) end, texture)
        tabs[key].texturePath = texture
    end

    Tab(pages.furniture, 596, 114, "Furniture", "EsoUI/Art/Crafting/provisioner_indexIcon_furnishings_up.dds")
    Tab(pages.daily, 716, 116, "Daily writs", "EsoUI/Art/Inventory/inventory_tabIcon_quest_up.dds")
    Tab(pages.master, 838, 138, "Master writs", "EsoUI/Art/TradingHouse/Tradinghouse_Master_Writ_Up.dds")
end

-- Align the main action, quantity and feedback across crafting stations.
function ui.Footer(parent, window)
    local footer = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    footer:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 526, -18)
    footer:SetDimensions(443, 119)
    return footer
end

-- The selection pair occupies the first 238 pixels of the toolbar.
function ui.WritSort(parent, changed, x)
    x = x or 245
    Label(parent, x, 0, 64, 30, "Sort by"):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local quality = Button(parent, x + 70, 0, 74, 30, "Quality", function() changed(false) end)
    local name = Button(parent, x + 143, 0, 68, 30, "Name", function() changed(true) end)
    return quality, name
end

-- Lay out {id, text} pairs after a fixed-width caption. Clicks call
-- changed(id). Return buttons by id so the host can update the selection.
function ui.SegmentedSelector(parent, caption, captionWidth, height, options, changed)
    local buttons = {}
    local fills = { idle = { 0, 0, 0, 0 }, active = active, hover = { 0.21, 0.155, 0.10, 1 } }
    local width = parent:GetWidth()
    local start = captionWidth + 6
    local x = start

    Panel(parent, 0, 0, width, height, idle)
    Label(parent, 0, 0, captionWidth, height, caption, nil, muted):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    for index, option in ipairs(options) do
        local id, text = unpack(option)
        -- Round the boundaries so adjoining buttons meet at whole pixels.
        local right = start + math.floor((width - start) * index / #options + 0.5)
        local segment = right - x
        local button = Button(parent, x, 0, segment, height, text, function() changed(id) end)

        button.fills = fills
        button.backdrop:SetEdgeColor(0, 0, 0, 0)
        button.backdrop:SetDrawLevel(1)
        CentreCaption(button)
        FitCaption(button.label, text, segment - 8)
        SetButton(button, false)
        buttons[id] = button

        if index > 1 then
            local divider = Panel(parent, x, 6, 1, height - 12, { 0.30, 0.24, 0.18, 1 })
            divider:SetDrawLevel(2)
        end

        x = right
    end

    return buttons
end

function ui.TypeSelector(parent, options, changed)
    return ui.SegmentedSelector(parent, "Type:", 48, 31, options, changed)
end

-- Use item types for glyphs, with zero for all types.
function ui.GlyphTypeSelector(parent, changed)
    return ui.TypeSelector(parent, {
        { 0, "All" }, { ITEMTYPE_GLYPH_ARMOR, "Armor" },
        { ITEMTYPE_GLYPH_WEAPON, "Weapon" }, { ITEMTYPE_GLYPH_JEWELRY, "Jewelry" },
    }, changed)
end

local stopFill, stopHover = { 0.32, 0.115, 0.09, 1 }, { 0.44, 0.16, 0.12, 1 }

-- Return whether a manual craft needs review. Count iterations, even if a
-- passive yields several items. Master writs and non-normal quality always
-- need confirmation. Omit quality for crafts without a quality tier.
function LibLFCrafting.NeedsConfirmation(crafts, quality, master)
    return master or crafts > 1 or (quality ~= nil and quality ~= ITEM_DISPLAY_QUALITY_NORMAL)
end

-- Return the action caption for an output count and singular noun.
-- A review changes Craft to Confirm. Use empty for a zero selection.
function ui.CraftLabel(review, count, noun, empty)
    if count <= 0 then return empty or "Craft" end

    return (review and "Confirm " or "Craft ") .. count .. " " .. noun .. (count == 1 and "" or "s")
end

local function Paint(button)
    local hover = button.hovered and button:GetState() ~= BSTATE_DISABLED
        and button:GetState() ~= BSTATE_DISABLED_PRESSED
    local fill = button.stop and (hover and stopHover or stopFill) or (hover and ui.craftHover or ui.craftFill)
    button.backdrop:SetCenterColor(unpack(fill))

    if button.stop then
        button.backdrop:SetEdgeColor(0.71, 0.37, 0.31, 1)
    else
        button.backdrop:SetEdgeColor(0.92, 0.73, 0.45, 1)
    end
end

-- Pass false to disable a CraftButton and clear its hover state and tooltip.
function ui.SetCraftEnabled(button, enabled)
    if enabled == false then
        button.hovered = false

        if button.summary and InformationTooltip:GetOwner() == button then ClearTooltip(InformationTooltip) end
    end

    button:SetEnabled(enabled ~= false)
    button:SetAlpha(enabled == false and 0.48 or 1)
    Paint(button)
end

-- Set the caption, icon visibility and optional stop colours on a CraftButton.
-- Keep the caption centred even when it has to shrink to clear the icon.
function ui.SetActionText(button, text, showIcon, stop)
    local label = button.label

    if button.craftIcon then
        button.stop = stop
        Paint(button)
        button.craftIcon:SetHidden(not showIcon)

        FitCaption(label, text, button:GetWidth() - (showIcon and 64 or 8))
    end

    label:SetText(text)
end

-- Disable the action while a single request is pending.
function ui.Working(button)
    ui.SetActionText(button, "Working…", false)
    ui.SetCraftEnabled(button, false)
end

-- Offer to stop after the current step, then disable the button once clicked.
function ui.StopButton(button, stopped)
    ui.SetActionText(button, stopped and "Stopping…" or "Stop after this step", false, true)
    ui.SetCraftEnabled(button, not stopped)
end

-- Return the writ or top-up caption with the output count when positive.
function ui.DailyText(count, topUp)
    local text = topUp and "Top up stacks" or "Craft writ"
    return count and count > 0 and (text .. " (" .. count .. ")") or text
end

-- Show the daily output count or disable the action for a completed writ.
-- The caller sets availability for an unfinished writ.
function ui.DailyLabel(button, complete, count, topUp)
    ui.SetActionText(button, complete and "Writ complete" or ui.DailyText(count, topUp), not complete)

    if complete then ui.SetCraftEnabled(button, false) end
end

-- Return a styled button using the host's create(parent, x, y, width,
-- height, text, onClick). The control must expose label and backdrop.
-- Pass deconstructIcon as the texture for extraction or deconstruction.
function ui.CraftButton(parent, options)
    local create = options.button or Button
    local text = options.text or "Craft"
    local button = create(parent, options.x or 202, options.y or 45,
        options.width or ui.actionWidth, ui.actionHeight, text, options.onClick)
    button.craft = true

    local enter, leave = button:GetHandler("OnMouseEnter"), button:GetHandler("OnMouseExit")

    button:SetHandler("OnMouseEnter", function(control)
        if enter then enter(control) end

        button.hovered = button:GetState() ~= BSTATE_DISABLED and button:GetState() ~= BSTATE_DISABLED_PRESSED
        Paint(button)
    end)

    local function Exit(control)
        if leave then leave(control) end

        button.hovered = false
        Paint(button)
    end

    button:SetHandler("OnMouseExit", Exit)
    button:SetHandler("OnEffectivelyHidden", Exit)

    local icon = WINDOW_MANAGER:CreateControl(nil, button, CT_TEXTURE)
    icon:SetDimensions(22, 22)
    icon:SetAnchor(LEFT, button, LEFT, 6, 0)
    icon:SetMouseEnabled(false)
    icon:SetTexture(options.texture or "EsoUI/Art/Crafting/smithing_tabIcon_creation_up.dds")
    button.craftIcon = icon

    CentreCaption(button)
    ui.SetActionText(button, text, true)

    return button
end

-- Place cancel over action at (x, y) in footer. Call the returned function
-- with the review to move action to reviewY, or nil to restore it. This
-- leaves Cancel under the pointer on a double click. The caller validates
-- the reviewed batch and may supply a status label to resize alongside it.
function ui.Confirmation(footer, action, cancel, x, y, reviewY, status)
    local width = status and status:GetWidth()
    local active = false
    cancel:SetHidden(true)

    return function(review)
        local show = not not review
        if active == show then return end

        active = show
        action:ClearAnchors()
        action:SetAnchor(TOPLEFT, footer, TOPLEFT, x, show and reviewY or y)
        cancel:SetHidden(not show)

        if status then status:SetWidth(show and x - 8 or width) end
    end
end

-- Add both output summaries and a second Cancel for topUp.
-- Call the returned function with the reviewed button (or nil) and whether
-- the daily tab is visible. Set the text on each button.summary.
function ui.DailyConfirmation(footer, options)
    local action, cancel, topUp, status = options.action, options.cancel, options.topUp, options.status
    for _, button in ipairs({ action, topUp }) do
        button.summary = Label(footer, 0, 0, button:GetWidth(), 22, "", "ZoFontGameSmall", gold)
        button.summary:ClearAnchors()
        button.summary:SetAnchor(BOTTOMLEFT, button, TOPLEFT, 0, -4)
        button.summary:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    end

    local y, reviewY = 45, 3
    local other = Button(footer, 0, y, topUp:GetWidth(), ui.actionHeight, "Cancel", options.onCancel)
    local right = ui.Confirmation(footer, action, cancel, 202, y, reviewY, status)
    local left = ui.Confirmation(footer, topUp, other, 0, y, reviewY)

    return function(review, daily)
        right(review and review ~= topUp)
        left(review == topUp)
        action.summary:SetHidden(not daily or review == action)
        topUp.summary:SetHidden(not daily or review == topUp)

        if daily and review then
            ui.SetCraftEnabled(review == topUp and action or topUp, false)
        end
    end
end

-- All stations put the selection pair just above the left list. Reserve
-- the right end of a master writ toolbar for the two sort buttons.
ui.selectionTop, ui.selectionWidth, ui.selectionGap = 134, 116, 6

-- Count visible rows, including groups of identical glyphs as one row.
-- Show how many rows fit when the first batch cannot include them all.
function ui.SelectVisibleLabel(limit, visible)
    if limit < visible then return "Select first " .. limit .. " of " .. visible end

    return "Select all visible (" .. visible .. ")"
end

-- Return the select and clear buttons in that order. The optional width
-- covers both buttons and their gap. The label overrides "Select all".
function ui.SelectionButtons(parent, x, y, selectAll, clear, width, label)
    local gap = ui.selectionGap
    local w = width and (width - gap) / 2 or ui.selectionWidth
    local first = Button(parent, x, y, w, 30, label or "Select all", selectAll)
    local second = Button(parent, x + w + gap, y, w, 30, "Clear selection", clear)

    if w <= ui.selectionWidth then
        for _, button in ipairs({ first, second }) do
            ui.FitButtonCaption(button)
        end
    end

    return first, second
end
