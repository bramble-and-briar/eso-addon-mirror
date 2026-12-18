local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local TAB_TEMPLATE = P.TAB_TEMPLATE
local TAB_WIDTH = P.TAB_WIDTH
local TAB_HEIGHT = P.TAB_HEIGHT
local TAB_GAP = P.TAB_GAP
local TAB_BUTTON = P.TAB_BUTTON
local TAB_SIDE = P.TAB_SIDE
local TAB_FALLBACK_ICON = P.TAB_FALLBACK_ICON
local FRAME_WIDTH = P.FRAME_WIDTH
local ACCENT = P.ACCENT
local TAB_CORNER = P.TAB_CORNER
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local IsDisabled = P.IsDisabled
local SetBoxColors = P.SetBoxColors
local SetReleasable = P.SetReleasable
local ReleaseTexture = P.ReleaseTexture
local LiftContent = P.LiftContent
local DISABLED_ALPHA = P.DISABLED_ALPHA

--------------------------------------------------
-- Tabs
--------------------------------------------------
local TAB_ICON_SIZE = 46
local TAB_DIM       = 0.66
local TAB_FILL      = 0.07
local LABEL_GAP     = 6

S.tabs = S.tabs or {}
S.tabFirst = 1

local function TabHolder()
    return LibUser562_WindowRootFrameHeaderTabs
end

local function EnsureTab(index)
    local tab = S.tabs[index]
    if tab then return tab end
    local holder = TabHolder()
    local control = WINDOW_MANAGER:CreateControlFromVirtual(holder:GetName() .. "Tab" .. index, holder, TAB_TEMPLATE)
    control:SetDimensions(TAB_WIDTH, TAB_HEIGHT)
    tab = {
        control = control,
        bg = control:GetNamedChild("Bg"),
        icon = control:GetNamedChild("Icon"),
    }
    tab.icon:SetDimensions(TAB_ICON_SIZE, TAB_ICON_SIZE)
    tab.bg:SetCenterColor(0, 0, 0, 0)
    tab.bg:SetEdgeColor(0, 0, 0, 0)
    SetReleasable(tab.icon)
    LiftContent(control)
    S.tabs[index] = tab
    return tab
end

local function TabIcon(category)
    local texture = Resolve(category.icon)
    if type(texture) == "string" and texture ~= "" then return texture end
    local menuIcon = S.menu and Resolve(S.menu.menuIcon)
    if type(menuIcon) == "string" and menuIcon ~= "" then return menuIcon end
    return TAB_FALLBACK_ICON
end

local function SideReserve()
    local header = LibUser562_WindowRootFrameHeader
    local title = header:GetNamedChild("Title")
    local version = header:GetNamedChild("Version")
    local author = header:GetNamedChild("Author")
    local left = math.max(title:GetTextWidth() or 0, version:GetTextWidth() or 0)
    local right = author:GetTextWidth() or 0
    return math.max(left, right) + TAB_SIDE
end

local function MaxTabs()
    local avail = FRAME_WIDTH - SideReserve() * 2 - (TAB_BUTTON + TAB_GAP) * 2 + TAB_GAP
    local count = math.floor(avail / (TAB_WIDTH + TAB_GAP))
    if count < 1 then count = 1 end
    return count
end

function S.RefreshTabs()
    local holder = TabHolder()
    if not holder then return end
    local count = #S.categories
    local selected = S.categoryIndex
    local shown = math.min(count, MaxTabs())
    local first = S.tabFirst or 1
    if selected < first then first = selected end
    if selected > first + shown - 1 then first = selected - shown + 1 end
    if first > count - shown + 1 then first = count - shown + 1 end
    if first < 1 then first = 1 end
    S.tabFirst = first

    local step = TAB_WIDTH + TAB_GAP
    local width = TAB_BUTTON * 2 + TAB_GAP * 2 + shown * step - TAB_GAP
    holder:SetWidth(width)

    local lb = holder:GetNamedChild("LB")
    local rb = holder:GetNamedChild("RB")
    local many = count > 1
    lb:SetText(many and L:ButtonIcon("LB") or "")
    rb:SetText(many and L:ButtonIcon("RB") or "")

    local selectedTab
    for i = 1, math.max(count, #S.tabs) do
        local category = S.categories[i]
        if category and i >= first and i < first + shown then
            local tab = EnsureTab(i)
            local control = tab.control
            control:ClearAnchors()
            control:SetAnchor(LEFT, holder, LEFT, TAB_BUTTON + TAB_GAP + (i - first) * step, 0)
            local on = i == selected
            if on then
                SetBoxColors(tab.bg, TAB_CORNER, 1, 1, 1, TAB_FILL, ACCENT[1], ACCENT[2], ACCENT[3], 1)
                tab.icon:SetColor(1, 1, 1, 1)
                selectedTab = control
            else
                SetBoxColors(tab.bg, TAB_CORNER, 0, 0, 0, 0, 0, 0, 0, 0)
                tab.icon:SetColor(TAB_DIM, TAB_DIM, TAB_DIM, 1)
            end
            tab.icon:SetTexture(TabIcon(category))
            tab.icon:SetHidden(false)
            control:SetAlpha(IsDisabled(category) and DISABLED_ALPHA or 1)
            control:SetHidden(false)
        else
            local tab = S.tabs[i]
            if tab then
                ReleaseTexture(tab.icon)
                tab.control:SetHidden(true)
            end
        end
    end

    local label = LibUser562_WindowRootFrameHeaderTabName
    if S.fonts.tab then label:SetFont(S.fonts.tab) end
    local category = S.categories[selected]
    if selectedTab and category then
        label:SetText(ResolveText(category.name))
        label:ClearAnchors()
        if selected == first and first == 1 and shown > 1 then
            label:SetAnchor(TOPLEFT, selectedTab, BOTTOMLEFT, 0, LABEL_GAP)
        elseif selected == first + shown - 1 and first + shown - 1 == count and shown > 1 then
            label:SetAnchor(TOPRIGHT, selectedTab, BOTTOMRIGHT, 0, LABEL_GAP)
        else
            label:SetAnchor(TOP, selectedTab, BOTTOM, 0, LABEL_GAP)
        end
        label:SetHidden(false)
    else
        label:SetText("")
        label:SetHidden(true)
    end
end

function S.ReleaseTabs()
    for i = 1, #S.tabs do
        local tab = S.tabs[i]
        ReleaseTexture(tab.icon)
        tab.control:SetHidden(true)
    end
    S.tabFirst = 1
end

function S.SwitchCategory(delta)
    local count = #S.categories
    if count < 2 then return end
    local index = S.categoryIndex + delta
    if index < 1 then index = count elseif index > count then index = 1 end
    S.ResetToCategory(index)
    S.RefreshTabs()
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    S.RefreshAll()
end
