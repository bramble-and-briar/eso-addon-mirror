-- KGuildBankItems_UI.lua
-- HUD icon and settings panel (same look as the DDPositions panel).
KGuildBankItems = KGuildBankItems or {}
local KGBI = KGuildBankItems

KGBI.UI = KGBI.UI or {}
local UI = KGBI.UI

local WIDTH, PAD, TOP_H = 470, 16, 68
local INNER = WIDTH - 2 * PAD
local PANEL_ROWS = 5 -- a player can be in up to five guilds
local OPTIONS_H, GUILD_H, FOOTER_H = 92, 56, 40
local GOLD = { 0.77, 0.72, 0.55, 1 }
local BG = { 0.11, 0.11, 0.14, 0.95 }
local ICON_SIZE = 40
local ICON_UP   = "/esoui/art/mainmenu/menubar_inventory_up.dds"
local ICON_OVER = "/esoui/art/mainmenu/menubar_inventory_over.dds"
local ICON_DOWN = "/esoui/art/mainmenu/menubar_inventory_down.dds"

local panelOpen = false
local filling = false -- true while the panel writes saved text into the edit boxes

local function createBox(parent, color)
    local box = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    box:SetCenterColor(unpack(color))
    box:SetEdgeTexture("", 1, 1, 1, 0)
    box:SetEdgeColor(0, 0, 0, 0)
    return box
end

local function createBackdrop(parent, color)
    local bg = createBox(parent, color)
    bg:SetAnchorFill(parent)
    return bg
end

local function createDivider(parent)
    local divider = createBox(parent, GOLD)
    divider:SetDimensions(WIDTH - 24, 2)
    return divider
end

local function createLabel(parent, font, color, text)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(font)
    label:SetColor(unpack(color))
    label:SetText(text)
    return label
end

local function showTooltip(control, text)
    InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -5, TOP)
    SetTooltipText(InformationTooltip, text)
end

local function createCheck(window, name, y, text, getValue, setValue)
    local check = WINDOW_MANAGER:CreateControlFromVirtual(name, window, "ZO_CheckButton")
    check:SetAnchor(TOPLEFT, window, TOPLEFT, PAD + 2, y)
    ZO_CheckButton_SetLabelText(check, text)
    ZO_CheckButton_SetCheckState(check, getValue())
    ZO_CheckButton_SetToggleFunction(check, function(_, state)
        setValue(state)
        KGBI.OnSettingsChanged()
    end)
    return check
end

local function createGuildRow(parent, index)
    local wm = WINDOW_MANAGER
    local row = wm:CreateControl("KGuildBankItemsRow" .. index, parent, CT_CONTROL)
    row:SetDimensions(INNER, GUILD_H)
    row:SetAnchor(TOPLEFT, parent, TOPLEFT, PAD, TOP_H + OPTIONS_H + (index - 1) * GUILD_H)

    row.name = createLabel(row, "ZoFontGameBold", GOLD, "")
    row.name:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)

    local box = wm:CreateControlFromVirtual("$(parent)Box", row, "ZO_EditBackdrop")
    box:SetDimensions(INNER, 28)
    box:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 22)

    local edit = wm:CreateControlFromVirtual("$(parent)Edit", box, "ZO_DefaultEditForBackdrop")
    edit:SetMaxInputChars(1000)
    edit:SetHandler("OnTextChanged", function(control)
        if filling or not row.guildId then return end
        KGBI.sv.terms[row.guildId] = control:GetText()
        KGBI.OnSettingsChanged()
    end)
    edit:SetHandler("OnEnter", function(control) control:LoseFocus() end)
    edit:SetHandler("OnEscape", function(control) control:LoseFocus() end)
    row.edit = edit
    return row
end

function UI.Create()
    local wm = WINDOW_MANAGER
    local window = wm:CreateTopLevelWindow("KGuildBankItemsPanel")
    UI.window = window
    window:SetHidden(true)
    window:SetMovable(true)
    window:SetMouseEnabled(true)
    window:SetClampedToScreen(true)

    local pos = KGBI.sv.panelPosition or { x = 500, y = 250 }
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    window:SetHandler("OnMoveStop", function()
        KGBI.sv.panelPosition = { x = window:GetLeft(), y = window:GetTop() }
    end)
    createBackdrop(window, BG)

    local icon = wm:CreateControl(nil, window, CT_TEXTURE)
    icon:SetDimensions(35, 35)
    icon:SetAnchor(LEFT, window, TOPLEFT, 10, 30)
    icon:SetTexture(ICON_UP)

    local title = createLabel(window, "ZoFontWinH2", { 1, 1, 1, 1 }, "KGUILDBANKITEMS")
    title:SetAnchor(LEFT, icon, RIGHT, 6, 0)

    local close = wm:CreateControlFromVirtual("KGuildBankItemsPanelClose", window, "ZO_CloseButton")
    close:SetDimensions(28, 28)
    close:SetAnchor(TOPRIGHT, window, TOPRIGHT, -12, 16)
    close:SetHandler("OnClicked", function() UI.Toggle() end)
    close:SetHandler("OnMouseEnter", function(control) showTooltip(control, "Close panel") end)
    close:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)

    createDivider(window):SetAnchor(TOPLEFT, window, TOPLEFT, 12, 56)

    createCheck(window, "KGuildBankItemsSummary", TOP_H, "Show summary in chat",
        function() return KGBI.sv.showSummary end,
        function(value) KGBI.sv.showSummary = value end)
    createCheck(window, "KGuildBankItemsAllGuilds", TOP_H + 26, "Deposit to all guilds (auto switch)",
        function() return KGBI.sv.allGuilds end,
        function(value) KGBI.sv.allGuilds = value end)
    UI.iconCheck = createCheck(window, "KGuildBankItemsShowIcon", TOP_H + 52, "Show HUD icon",
        function() return KGBI.sv.showIcon end,
        function(value) UI.SetIconShown(value) end)

    UI.rows = {}
    for i = 1, PANEL_ROWS do
        UI.rows[i] = createGuildRow(window, i)
    end

    UI.hint = createLabel(window, "ZoFontGameSmall", { 0.7, 0.7, 0.7, 1 }, "")
    UI.hint:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, PAD, -12)
    createDivider(window):SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 12, -FOOTER_H)

    UI.fragment = ZO_HUDFadeSceneFragment:New(window, nil, 0)
    UI.fragment:SetConditional(function() return panelOpen end)
    HUD_SCENE:AddFragment(UI.fragment)
    HUD_UI_SCENE:AddFragment(UI.fragment)

    UI.CreateIcon()
end

-- Guilds can be joined or left at any time, so the rows are filled on each open
function UI.Refresh()
    if not UI.window then return end
    local numGuilds = math.min(GetNumGuilds(), PANEL_ROWS)

    filling = true
    for i = 1, PANEL_ROWS do
        local row = UI.rows[i]
        local guildId = i <= numGuilds and GetGuildId(i) or nil
        row.guildId = guildId
        row:SetHidden(not guildId)
        if guildId then
            row.name:SetText(GetGuildName(guildId))
            row.edit:SetText(KGBI.sv.terms[guildId] or "")
        end
    end
    filling = false

    UI.hint:SetText(numGuilds > 0
        and "Item names or part of them, separated by commas. Example: Design, Praxis"
        or "You are not in any guild.")
    UI.window:SetDimensions(WIDTH, TOP_H + OPTIONS_H + numGuilds * GUILD_H + FOOTER_H + 8)
end

local function releaseFocus()
    for i = 1, PANEL_ROWS do UI.rows[i].edit:LoseFocus() end
end

-- a row may now belong to another guild, so drop the text cursor first
function UI.OnGuildsChanged()
    if not panelOpen then return end
    releaseFocus()
    UI.Refresh()
end

function UI.Toggle()
    if not UI.window then return end
    if panelOpen then
        local wasShown = not UI.window:IsHidden()
        panelOpen = false
        releaseFocus()
        ClearTooltip(InformationTooltip)
        UI.fragment:Refresh()
        if wasShown then SCENE_MANAGER:SetInUIMode(false) end
    else
        if not (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()) then
            KGBI.Print("Close the current window first, then open the panel.")
            return
        end
        panelOpen = true
        UI.Refresh()
        UI.fragment:Refresh()
        SCENE_MANAGER:SetInUIMode(true)
    end
end

-- HUD icon -------------------------------------------------------------------

function UI.SetIconShown(shown)
    KGBI.sv.showIcon = shown
    UI.iconFragment:Refresh()
    if UI.iconCheck then ZO_CheckButton_SetCheckState(UI.iconCheck, shown) end
    if not shown then ClearTooltip(InformationTooltip) end
end

function UI.CreateIcon()
    local wm = WINDOW_MANAGER
    local win = wm:CreateTopLevelWindow("KGuildBankItemsIcon")
    win:SetDimensions(ICON_SIZE, ICON_SIZE)
    win:SetHidden(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetDrawTier(DT_MEDIUM)
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, KGBI.sv.iconX, KGBI.sv.iconY)

    local frame = createBackdrop(win, { 0, 0, 0, 0.55 })

    local tex = wm:CreateControl(nil, win, CT_TEXTURE)
    tex:SetTexture(ICON_UP)
    tex:SetDimensions(ICON_SIZE - 6, ICON_SIZE - 6)
    tex:SetAnchor(CENTER, win, CENTER, 0, 0)

    local function updateLock()
        win:SetMovable(not KGBI.sv.iconLocked)
        if KGBI.sv.iconLocked then
            frame:SetEdgeColor(0.5, 0.5, 0.5, 0.6)
        else
            frame:SetEdgeColor(1, 0.85, 0.3, 0.9)
        end
    end

    local function iconTooltip(control)
        showTooltip(control, string.format(
            "KGuildBankItems\nLeft-click: open/close panel\nRight-click: lock/unlock position (%s)\nDrag to move%s",
            KGBI.sv.iconLocked and "Locked" or "Unlocked",
            KGBI.sv.iconLocked and " (unlock first)" or ""))
    end

    local downX, downY
    win:SetHandler("OnMouseEnter", function(control)
        tex:SetTexture(ICON_OVER)
        iconTooltip(control)
    end)
    win:SetHandler("OnMouseExit", function()
        tex:SetTexture(ICON_UP)
        ClearTooltip(InformationTooltip)
    end)
    win:SetHandler("OnMouseDown", function(control)
        downX, downY = control:GetLeft(), control:GetTop()
        tex:SetTexture(ICON_DOWN)
        ClearTooltip(InformationTooltip)
    end)
    win:SetHandler("OnMoveStop", function(control)
        KGBI.sv.iconX, KGBI.sv.iconY = control:GetLeft(), control:GetTop()
    end)
    win:SetHandler("OnMouseUp", function(control, button, upInside)
        tex:SetTexture(upInside and ICON_OVER or ICON_UP)
        if not upInside then return end
        if button == MOUSE_BUTTON_INDEX_LEFT then
            local moved = downX and (math.abs(control:GetLeft() - downX) > 2 or math.abs(control:GetTop() - downY) > 2)
            if not moved then UI.Toggle() end
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            KGBI.sv.iconLocked = not KGBI.sv.iconLocked
            updateLock()
            iconTooltip(control)
        end
    end)
    updateLock()

    UI.iconFragment = ZO_HUDFadeSceneFragment:New(win, nil, 0)
    UI.iconFragment:SetConditional(function() return KGBI.sv.showIcon end)
    HUD_SCENE:AddFragment(UI.iconFragment)
    HUD_UI_SCENE:AddFragment(UI.iconFragment)
end
