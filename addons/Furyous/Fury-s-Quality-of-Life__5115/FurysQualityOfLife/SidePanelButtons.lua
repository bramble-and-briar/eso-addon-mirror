-- Side panel: the Emotes, Fly, House lights, Role and Normal / Veteran buttons. See SidePanel.lua.

local QOL = FurysQualityOfLife
local I = QOL.sideInner
local PREFIX, SIZE, GAP, PAD, DIM, MakeButton, BackToGame = I.PREFIX, I.SIZE, I.GAP, I.PAD, I.DIM, I.MakeButton, I.BackToGame

-- I.emotesControl: the button, to know when the open menu is ours
local emoteMenuLines = {}      -- menu line -> emote id, for right-click

local function Favs()
    local sv = QOL.SV()
    sv.emoteFavs = sv.emoteFavs or {}
    return sv.emoteFavs
end

local function EmoteName(emoteIndex)
    local slash, _, _, displayName = GetEmoteInfo(emoteIndex)
    if displayName and displayName ~= "" then return zo_strformat("<<1>>", displayName) end
    return slash or ""
end

-- Favorites you can still use (an emote from a collectible you no longer have is left out).
local function FavList()
    local list = {}
    for emoteId in pairs(Favs()) do
        local index = GetEmoteIndex(emoteId)
        if index then
            local collectibleId = GetEmoteCollectibleId(index)
            if not collectibleId or IsCollectibleUnlocked(collectibleId) then
                list[#list + 1] = { id = emoteId, index = index, name = EmoteName(index) }
            end
        end
    end
    table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z
    return list
end

local function OpenEmotesWindow()
    MAIN_MENU_KEYBOARD:ShowScene("helpEmotes")
end

local function ClickEmotes(_, control)
    QOL.Theme.HideTip()
    ClearMenu()
    ZO_ClearTable(emoteMenuLines)
    local list = FavList()
    if #list == 0 then
        AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_TIP_RIGHT_CLICK_AN_EMOTE_IN), OpenEmotesWindow)
    end
    for _, item in ipairs(list) do
        emoteMenuLines[ZO_Menu.currentIndex] = item.id
        AddMenuItem(item.name, function() PlayEmoteByIndex(item.index); BackToGame() end)
    end
    AddMenuItem(GetString(SI_FURYSQUALITYOFLIFE_ALL_EMOTES), OpenEmotesWindow)
    ShowMenu(control)
end

local function ToggleFav(emoteId)
    local favs = Favs()
    if favs[emoteId] then favs[emoteId] = nil else favs[emoteId] = true end
end

-- Hooks, set once the first time the panel turns on. They do nothing while the panel is off.
local emoteHooked = false
local function HookEmotes()
    if emoteHooked then return end
    emoteHooked = true
    -- Our menu: right-click a favorite takes it off, then the menu opens again so you see it go.
    SecurePostHook(_G, "ZO_Menu_ClickItem", function(control, button)
        if button ~= MOUSE_BUTTON_INDEX_RIGHT or not I.emotesControl or ZO_Menu.owner ~= I.emotesControl then
            return
        end
        local emoteId = emoteMenuLines[control.menuIndex]
        if not emoteId then return end
        Favs()[emoteId] = nil
        zo_callLater(function() ClickEmotes(nil, I.emotesControl) end, 50)
    end)
    -- The game's Emotes window: one more line on its right-click menu.
    SecurePostHook(_G, "ZO_PlayerEmoteEntry_OnMouseUp", function(control, button, upInside)
        if button ~= MOUSE_BUTTON_INDEX_RIGHT or not upInside or not QOL.SV().panelOn then return end
        local data = control and control.data
        if not (data and data.emoteId) then return end
        local label = Favs()[data.emoteId] and (GetString(SI_FURYSQUALITYOFLIFE_REMOVE_FROM_SIDE_PANEL_FAVORITES))
            or GetString(SI_FURYSQUALITYOFLIFE_ADD_TO_SIDE_PANEL_FAVORITES)
        AddMenuItem(label, function() ToggleFav(data.emoteId) end)
        ShowMenu(control)
    end)
end

-- Housefly: only in a house where you may move furnishings. A winged house, violet
-- while you fly. Click: a little menu beside the button with start or stop, climb and sink
-- (each a toggle: click on, click off). Fly.lua does the work.
local FLY_ICON = "FurysQualityOfLife/Art/Housefly.dds"
local FLY_UP_ICON = "EsoUI/Art/Buttons/scrollbox_upArrow_up.dds"
local FLY_DOWN_ICON = "EsoUI/Art/Buttons/scrollbox_downArrow_up.dds"
local FLY_MENU_BUTTONS = 3
local FLY_MENU_FIRST = 11        -- button numbers 11 to 13

local function PaintFly(entry)
    local T = QOL.Theme
    entry.icon:SetTexture(FLY_ICON)
    entry.icon:SetColor((QOL.IsFlying() and T.VIOLET or T.TEXT):UnpackRGBA())
end

local function FlyToggleTip()
    if QOL.IsFlying() then return GetString(SI_FURYSQUALITYOFLIFE_FLY_CLICK_STOP) end
    return GetString(SI_FURYSQUALITYOFLIFE_FLY_CLICK_START)
end

local function ClickFlyToggle()
    QOL.Theme.HideTip()
    QOL.ToggleFly()
end

-- Climb and sink are toggles: a click turns one on, the next click turns it off.
local function FlyArrowButton(index, icon, tipId, toggle)
    local function Click()
        toggle()
        QOL.RefreshSidePanel()
    end
    local entry = MakeButton(index, Click, function() return GetString(tipId) end, I.flyMenu.box)
    entry.icon:SetTexture(icon)
    return entry
end

local function MakeFlyMenu()
    local T = QOL.Theme
    local box = WINDOW_MANAGER:CreateControl(PREFIX .. "FlyMenu", I.piece.body, CT_CONTROL)
    box:SetDimensions(FLY_MENU_BUTTONS * SIZE + (FLY_MENU_BUTTONS - 1) * GAP + 2 * PAD, SIZE + 2 * PAD)
    box:SetMouseEnabled(true)
    box:SetHidden(true)
    local back = T.Rect(PREFIX .. "FlyMenuBack", box, T.PANEL, DL_BACKGROUND, 0)
    back:SetAnchorFill(box)
    I.flyMenu = { box = box }
    I.flyMenu.toggle = MakeButton(FLY_MENU_FIRST, ClickFlyToggle, FlyToggleTip, box)
    I.flyMenu.up = FlyArrowButton(FLY_MENU_FIRST + 1, FLY_UP_ICON, SI_FURYSQUALITYOFLIFE_FLY_UP_TIP, QOL.FlyUpToggle)
    I.flyMenu.down = FlyArrowButton(FLY_MENU_FIRST + 2, FLY_DOWN_ICON, SI_FURYSQUALITYOFLIFE_FLY_DOWN_TIP, QOL.FlyDownToggle)
    for i, entry in ipairs({ I.flyMenu.toggle, I.flyMenu.up, I.flyMenu.down }) do
        entry.control:SetAnchor(LEFT, box, LEFT, PAD + (i - 1) * (SIZE + GAP), 0)
    end
end

-- Beside the Fly button, on the side that has room.
local function PlaceFlyMenu()
    local box = I.flyMenu.box
    box:ClearAnchors()
    if I.flyMenu.owner:GetLeft() < box:GetWidth() + PAD + GAP then
        box:SetAnchor(LEFT, I.flyMenu.owner, RIGHT, PAD + GAP, 0)
    else
        box:SetAnchor(RIGHT, I.flyMenu.owner, LEFT, -(PAD + GAP), 0)
    end
end

-- Start or stop is violet while you fly; climb and sink are dim until you do, and the one that is
-- on is violet. The menu goes with its button (leaving the house hides both).
local function PaintFlyMenu()
    if not I.flyMenu or I.flyMenu.box:IsHidden() then return end
    if I.flyMenu.owner:IsHidden() then
        I.flyMenu.box:SetHidden(true)
        return
    end
    PlaceFlyMenu()
    PaintFly(I.flyMenu.toggle)
    local alpha = QOL.IsFlying() and 1 or DIM
    local T = QOL.Theme
    local going = QOL.FlyGoing()
    I.flyMenu.up.control:SetAlpha(alpha)
    I.flyMenu.down.control:SetAlpha(alpha)
    I.flyMenu.up.icon:SetColor((going == "up" and T.VIOLET or T.TEXT):UnpackRGBA())
    I.flyMenu.down.icon:SetColor((going == "down" and T.VIOLET or T.TEXT):UnpackRGBA())
end

-- Group finder role: the role's own icon; click for a short menu.
local ROLES = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS }

local function PaintRole(entry)
    local role = GetSelectedLFGRole()
    entry.icon:SetTexture(ZO_GetKeyboardRoleIcon(role) or ZO_GetKeyboardRoleIcon(LFG_ROLE_DPS))
    entry.control:SetAlpha(CanUpdateSelectedLFGRole() and 1 or DIM)
end

local function ClickRole(entry, control)
    if not CanUpdateSelectedLFGRole() then return end
    QOL.Theme.HideTip()
    ClearMenu()
    for _, role in ipairs(ROLES) do
        local label = zo_iconTextFormat(ZO_GetKeyboardRoleIcon(role), 24, 24, GetString("SI_LFGROLE", role))
        AddMenuItem(label, function()
            UpdateSelectedLFGRole(role)
            PaintRole(entry)
            BackToGame()
        end)
    end
    ShowMenu(control)
end

I.FavList, I.ClickEmotes, I.HookEmotes, I.PaintFly, I.MakeFlyMenu = FavList, ClickEmotes, HookEmotes, PaintFly, MakeFlyMenu
I.PaintFlyMenu, I.PaintRole, I.ClickRole = PaintFlyMenu, PaintRole, ClickRole
