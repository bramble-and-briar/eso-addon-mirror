-- Fury's Quality of Life - side panel (one Assistant and one Companion button, load fix, Tools button, Emotes button, buttons A to Z).
-- Idea from Bandits User Interface by secretrob and Hoft (credited on the ESOUI page and in the
-- README). Our own code.
-- A seventh, House lights, between Emotes and Role, only in a house where you may
-- change the lights. An eighth, QoL Features (a menu of this addon's windows).

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "SidePanel"
local PREFIX = "FurysQualityOfLife_SidePanel"

local SIZE = 31                  -- 30% smaller (was 44, gap 6, pad 7)
local GAP = 4
local PAD = 5
local DIM = 0.35
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER

local piece
local buttons = {}
local listening = false

local function Bold(text)
    return "|c" .. QOL.Theme.HEX.BLUE .. text .. "|r"
end

-- Buttons
-- With a parent the button belongs to a little menu: the menu places it, and it is not one of the bar's own.
local function MakeButton(index, onClick, tip, parent)
    local T = QOL.Theme
    local name = PREFIX .. "Button" .. index
    local button = WINDOW_MANAGER:CreateControl(name, parent or piece.body, CT_BUTTON)
    button:SetDimensions(SIZE, SIZE)   -- placed by Layout (a button can be hidden)
    local frame = T.Rect(name .. "Frame", button, T.EDGE, DL_BACKGROUND, 1)
    frame:SetAnchorFill(button)
    local back = T.Rect(name .. "Back", button, T.PANEL, DL_BACKGROUND, 2)
    back:SetAnchor(TOPLEFT, button, TOPLEFT, 1, 1)
    back:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -1, -1)
    local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", button, CT_TEXTURE)
    icon:SetAnchor(TOPLEFT, button, TOPLEFT, 3, 3)
    icon:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -3, -3)
    icon:SetDrawLevel(3)
    local entry = { control = button, frame = frame, icon = icon }
    button:SetHandler("OnMouseEnter", function(self)
        T.Paint(frame, T.VIOLET)
        T.ShowTip(self, tip(entry))
    end)
    button:SetHandler("OnMouseExit", function()
        T.Paint(frame, T.EDGE)
        T.HideTip()
    end)
    button:SetHandler("OnClicked", function(self)
        if piece.Moving() then return end
        onClick(entry, self)
    end)
    if parent then return entry end
    piece.DragFrom(button)
    buttons[#buttons + 1] = entry
    return entry
end

-- Assistant and Companion buttons: the icon of the one you have out; click for a menu of every one you
-- own (read from the game's collections, so new ones show up by themselves). Pick one to summon it;
-- picking the one that is out sends it away.
local function BackToGame()
    if QOL.IsMoving and QOL.IsMoving() then return end
    QOL.Theme.BackToGame()
end

local function Picker(categoryType, title, noneIcon, noneText)
    local picker = {}
    function picker.Out()
        if categoryType == COLLECTIBLE_CATEGORY_TYPE_COMPANION then
            if not (HasActiveCompanion() or HasPendingCompanion()) then return 0 end
            local id = GetCompanionCollectibleId(GetActiveCompanionDefId())
            if id ~= 0 then return id end
        end
        return GetActiveCollectibleByType(categoryType, PLAYER)
    end
    function picker.Owned()
        local list = {}
        for i = 1, GetTotalCollectiblesByCategoryType(categoryType) do
            local id = GetCollectibleIdFromType(categoryType, i)
            if id and id ~= 0 and IsCollectibleUnlocked(id) then
                list[#list + 1] = { id = id, name = zo_strformat("<<1>>", GetCollectibleName(id)) }
            end
        end
        table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z
        return list
    end
    function picker.Paint(entry)
        local out = picker.Out()
        if out ~= 0 then
            entry.icon:SetTexture(GetCollectibleIcon(out))
        else
            entry.icon:SetTexture(noneIcon)
        end
        entry.control:SetAlpha(#picker.Owned() > 0 and 1 or DIM)
    end
    function picker.Tip()
        local out = picker.Out()
        local text = Bold(title)
        if out ~= 0 then
            text = text .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_OUT_NOW_NAME), GetCollectibleName(out))
        else
            text = text .. GetString(SI_FURYSQUALITYOFLIFE_NONE_OUT)
        end
        if #picker.Owned() == 0 then return text .. "\n" .. noneText end
        return text .. GetString(SI_FURYSQUALITYOFLIFE_CLICK_TO_PICK_ONE_PICKING_THE)
    end
    function picker.Click(_, control)
        local list = picker.Owned()
        if #list == 0 then return end
        QOL.Theme.HideTip()
        local out = picker.Out()
        ClearMenu()
        for _, item in ipairs(list) do
            local label = zo_iconTextFormat(GetCollectibleIcon(item.id), 24, 24, item.name)
            if item.id == out then
                label = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NAME_SEND_AWAY), label)
            end
            AddMenuItem(label, function() UseCollectible(item.id, PLAYER); BackToGame() end)
        end
        ShowMenu(control)
    end
    return picker
end

-- Assistant button: the menu lists the KINDS you own (banker, merchant, ...). Picking a kind summons
-- your assistant of that kind (the one picked in the settings, else the first you own); picking the
-- kind that is out sends it away.
QOL.ASSISTANTS = {   -- A to Z
    { key = "armorer",   title = GetString(SI_FURYSQUALITYOFLIFE_ARMORER),   ids = { 9745, 10618, 11876, 13518 } },
    { key = "banker",    title = GetString(SI_FURYSQUALITYOFLIFE_BANKER),    ids = { 267, 6376, 8994, 9743, 11097, 12413 } },
    { key = "merchant",  title = GetString(SI_FURYSQUALITYOFLIFE_MERCHANT),  ids = { 301, 6378, 8995, 9744, 11059, 12414 } },
    { key = "ragpicker", title = GetString(SI_FURYSQUALITYOFLIFE_RAGPICKER_DECONSTRUCTION), ids = { 10184, 10617, 11877, 14018 } },
    { key = "smuggler",  title = GetString(SI_FURYSQUALITYOFLIFE_SMUGGLER_FENCE_AND_LAUNDER), ids = { 300, 14204 } },
}

local function OwnedOfKind(kind)
    local picked = QOL.SV()["panel_" .. kind.key]
    if picked and picked ~= 0 and IsCollectibleUnlocked(picked) then return picked end
    for _, id in ipairs(kind.ids) do
        if IsCollectibleUnlocked(id) then return id end
    end
    return nil
end

local ASSISTANT = Picker(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT, GetString(SI_FURYSQUALITYOFLIFE_ASSISTANT),
    "/esoui/art/icons/mapkey/mapkey_bank.dds",
    GetString(SI_FURYSQUALITYOFLIFE_YOU_DON_T_OWN_AN_ASSISTANT))

-- The menu: one line per kind you own, then any owned assistant that is in none of the kinds.
function ASSISTANT.Click(_, control)
    local known, lines = {}, {}
    for _, kind in ipairs(QOL.ASSISTANTS) do
        for _, id in ipairs(kind.ids) do known[id] = true end
        local id = OwnedOfKind(kind)
        if id then lines[#lines + 1] = { id = id, name = kind.title } end
    end
    for _, item in ipairs(ASSISTANT.Owned()) do
        if not known[item.id] then lines[#lines + 1] = item end
    end
    if #lines == 0 then return end
    table.sort(lines, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z
    QOL.Theme.HideTip()
    local out = ASSISTANT.Out()
    ClearMenu()
    for _, line in ipairs(lines) do
        local label = zo_iconTextFormat(GetCollectibleIcon(line.id), 24, 24, line.name)
        if line.id == out then
            label = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NAME_SEND_AWAY), label)
        end
        AddMenuItem(label, function() UseCollectible(line.id, PLAYER); BackToGame() end)
    end
    ShowMenu(control)
end

local assistantTip = ASSISTANT.Tip
function ASSISTANT.Tip()
    return assistantTip() .. GetString(SI_FURYSQUALITYOFLIFE_WHICH_BANKER_MERCHANT_AND_SO_ON)
end

-- The journal's companion icon (two figures) when none is out; the old one was the companion window's
-- Character tab icon, a bag.
local COMPANION = Picker(COLLECTIBLE_CATEGORY_TYPE_COMPANION, GetString(SI_COLLECTIBLECATEGORYTYPE27),
    "EsoUI/Art/Journal/journal_Quest_Companion.dds",
    GetString(SI_FURYSQUALITYOFLIFE_YOU_DON_T_HAVE_A_COMPANION))

-- Tools button: the tools you own from the game's Collections > Tools page (Antiquarian's Eye and the
-- like), A to Z with their own pictures. Pick one to use it; the game says why when one can't be used
-- (cooldown, wrong place).
local TOOLS_FALLBACK_ICON = "EsoUI/Art/Inventory/inventory_tabIcon_tool_up.dds"

local function ToolsPage()
    local index = GetCategoryInfoFromCollectibleId(GetAntiquityScryingToolCollectibleId())
    if not index then return nil end
    return ZO_COLLECTIBLE_DATA_MANAGER:GetCategoryDataByIndicies(index)
end

local function OwnedTools()
    local list = {}
    local page = ToolsPage()
    if not page then return list end
    for _, data in ipairs(page:GetAllCollectibleDataObjects({ ZO_CollectibleData.IsUnlocked })) do
        list[#list + 1] = { id = data:GetId(), name = data:GetFormattedName(), icon = data:GetIcon() }
    end
    table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z
    return list
end

local function PaintTools(entry)
    local page = ToolsPage()
    local pressed = page and select(2, page:GetKeyboardIcons())   -- the bright (selected) one
    entry.icon:SetTexture((pressed and pressed ~= "") and pressed or TOOLS_FALLBACK_ICON)
    entry.control:SetAlpha(#OwnedTools() > 0 and 1 or DIM)
end

local function ToolsTip()
    local text = Bold(GetString(SI_HOTBARCATEGORY14))
    if #OwnedTools() == 0 then
        return text .. GetString(SI_FURYSQUALITYOFLIFE_YOUR_TOOLS_FROM_COLLECTIONS_NONE_YET)
    end
    return text .. GetString(SI_FURYSQUALITYOFLIFE_YOUR_TOOLS_FROM_COLLECTIONS_CLICK_TO_PICK)
end

local function ClickTools(_, control)
    local list = OwnedTools()
    if #list == 0 then return end
    QOL.Theme.HideTip()
    ClearMenu()
    for _, item in ipairs(list) do
        AddMenuItem(zo_iconTextFormat(item.icon, 24, 24, item.name), function()
            UseCollectible(item.id, PLAYER)
            BackToGame()
        end)
    end
    ShowMenu(control)
end

-- QoL Features button: one menu of Quality of Life's own windows, A to Z, so nobody needs to know a
-- slash command. A window shows only while its feature is on. The combat log line says whether the log
-- is on now; picking it switches it.
local FEATURES_ICON = "FurysQualityOfLife/Art/Icon.dds"
local CHECKER_ICON = "EsoUI/Art/TradingHouse/tradinghouse_browse_tabIcon_up.dds"
local EDITOR_ICON = "EsoUI/Art/Housing/Keyboard/furniture_tabIcon_place_up.dds"

local function FeatureLines()
    local sv = QOL.SV()
    local onOff = GetString(IsEncounterLogEnabled() and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)
    local list = {
        { name = GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE), show = sv.autoInvite, run = QOL.ToggleAutoInvite },
        { name = GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG) .. " (" .. onOff .. ")", show = true,
          run = function() QOL.ToggleCombatLog(); BackToGame() end },
        { name = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), show = true, run = QOL.ToggleCraftOrder },
        { name = GetString(SI_FURYSQUALITYOFLIFE_GF_BOX), show = sv.gf, run = QOL.ToggleGroupFinder },
        { name = GetString(SI_FURYSQUALITYOFLIFE_HE_TITLE), show = sv.houseEditor and QOL.ToggleHouseEditor ~= nil,
          run = function() QOL.ToggleHouseEditor() end },
        { name = GetString(SI_FURYSQUALITYOFLIFE_LEADS), show = sv.leads, run = QOL.ToggleLeads },
        { name = GetString(SI_FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS), show = true, run = QOL.StartMoving },
        { name = QOL.title, show = true, run = QOL.ToggleStart },
        { name = GetString(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY), show = sv.runSummary, run = QOL.ToggleRunSummary },
        { name = GetString(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS), show = sv.surveys, run = QOL.ToggleSurveys },
    }
    local shown = {}
    for _, line in ipairs(list) do
        if line.show then shown[#shown + 1] = line end
    end
    table.sort(shown, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)   -- A to Z in every language
    return shown
end

local function PaintFeatures(entry)
    entry.icon:SetTexture(FEATURES_ICON)
end

local function FeaturesTip()
    local today, tomorrow = QOL.TodaysPledges(0), QOL.TodaysPledges(1)
    return Bold(GetString(SI_FURYSQUALITYOFLIFE_PANEL_FEATURES)) .. GetString(SI_FURYSQUALITYOFLIFE_PANEL_FEATURES_TIP)
        .. "\n\n" .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_TODAY_S_PLEDGES_MAJ_GLIRION_URGARLAG), today[1], today[2], today[3])
        .. "\n" .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_TOMORROW_MAJ_GLIRION_URGARLAG), tomorrow[1], tomorrow[2], tomorrow[3])
end

local function ClickFeatures(_, control)
    QOL.Theme.HideTip()
    ClearMenu()
    for _, line in ipairs(FeatureLines()) do
        AddMenuItem(line.name, function() line.run() end)
    end
    ShowMenu(control)
end

-- Emotes button: there are far too many emotes for one menu, so the menu holds only your favorites, A
-- to Z, then "All emotes..." which opens the game's own Emotes window (Help > Emotes, every emote by
-- category).
local EMOTES_ICON = "EsoUI/Art/Help/help_tabIcon_emotes_down.dds"
local emotesControl            -- the button, to know when the open menu is ours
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

local function PaintEmotes(entry)
    entry.icon:SetTexture(EMOTES_ICON)
end

local function EmotesTip()
    local text = Bold(GetString(SI_HOTBARCATEGORY11))
    local count = #FavList()
    if count == 0 then
        return text .. GetString(SI_FURYSQUALITYOFLIFE_NO_FAVORITES_YET_CLICK_THEN_ALL)
    end
    if count == 1 then return text .. GetString(SI_FURYSQUALITYOFLIFE_N1_FAVORITE_CLICK_TO_PICK_ONE) end
    return text .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_N_FAVORITES_CLICK_TO_PICK_ONE), tostring(count))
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
        if button ~= MOUSE_BUTTON_INDEX_RIGHT or not emotesControl or ZO_Menu.owner ~= emotesControl then
            return
        end
        local emoteId = emoteMenuLines[control.menuIndex]
        if not emoteId then return end
        Favs()[emoteId] = nil
        zo_callLater(function() ClickEmotes(nil, emotesControl) end, 50)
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

-- Housefly: only in a house where you may move furnishings. The first ride's own picture,
-- bright while you fly. Click: a little menu beside the button with start or stop, climb and sink
-- (each a toggle: click on, click off). Fly.lua does the work.
local FLY_COLLECTIBLE = 4664
local FLY_UP_ICON = "EsoUI/Art/Buttons/scrollbox_upArrow_up.dds"
local FLY_DOWN_ICON = "EsoUI/Art/Buttons/scrollbox_downArrow_up.dds"
local FLY_MENU_BUTTONS = 3
local FLY_MENU_FIRST = 11        -- button numbers 11 to 13
local flyMenu

local function PaintFly(entry)
    local T = QOL.Theme
    entry.icon:SetTexture(GetCollectibleIcon(FLY_COLLECTIBLE))
    entry.icon:SetColor((QOL.IsFlying() and T.TEXT or T.MUTED):UnpackRGBA())
end

local function FlyTip()
    return Bold(GetString(SI_FURYSQUALITYOFLIFE_FLY)) .. "\n" .. GetString(SI_FURYSQUALITYOFLIFE_FLY_MENU_TIP)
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
    local entry = MakeButton(index, Click, function() return GetString(tipId) end, flyMenu.box)
    entry.icon:SetTexture(icon)
    return entry
end

local function MakeFlyMenu()
    local T = QOL.Theme
    local box = WINDOW_MANAGER:CreateControl(PREFIX .. "FlyMenu", piece.body, CT_CONTROL)
    box:SetDimensions(FLY_MENU_BUTTONS * SIZE + (FLY_MENU_BUTTONS - 1) * GAP + 2 * PAD, SIZE + 2 * PAD)
    box:SetMouseEnabled(true)
    box:SetHidden(true)
    local back = T.Rect(PREFIX .. "FlyMenuBack", box, T.PANEL, DL_BACKGROUND, 0)
    back:SetAnchorFill(box)
    flyMenu = { box = box }
    flyMenu.toggle = MakeButton(FLY_MENU_FIRST, ClickFlyToggle, FlyToggleTip, box)
    flyMenu.up = FlyArrowButton(FLY_MENU_FIRST + 1, FLY_UP_ICON, SI_FURYSQUALITYOFLIFE_FLY_UP_TIP, QOL.FlyUpToggle)
    flyMenu.down = FlyArrowButton(FLY_MENU_FIRST + 2, FLY_DOWN_ICON, SI_FURYSQUALITYOFLIFE_FLY_DOWN_TIP, QOL.FlyDownToggle)
    for i, entry in ipairs({ flyMenu.toggle, flyMenu.up, flyMenu.down }) do
        entry.control:SetAnchor(LEFT, box, LEFT, PAD + (i - 1) * (SIZE + GAP), 0)
    end
end

-- Beside the Fly button, on the side that has room.
local function PlaceFlyMenu()
    local box = flyMenu.box
    box:ClearAnchors()
    if flyMenu.owner:GetLeft() < box:GetWidth() + PAD + GAP then
        box:SetAnchor(LEFT, flyMenu.owner, RIGHT, PAD + GAP, 0)
    else
        box:SetAnchor(RIGHT, flyMenu.owner, LEFT, -(PAD + GAP), 0)
    end
end

-- Start or stop is bright while you fly; climb and sink are dim until you do, and the one that is
-- on is violet. The menu goes with its button (leaving the house hides both).
local function PaintFlyMenu()
    if not flyMenu or flyMenu.box:IsHidden() then return end
    if flyMenu.owner:IsHidden() then
        flyMenu.box:SetHidden(true)
        return
    end
    PlaceFlyMenu()
    PaintFly(flyMenu.toggle)
    local alpha = QOL.IsFlying() and 1 or DIM
    local T = QOL.Theme
    local going = QOL.FlyGoing()
    flyMenu.up.control:SetAlpha(alpha)
    flyMenu.down.control:SetAlpha(alpha)
    flyMenu.up.icon:SetColor((going == "up" and T.VIOLET or T.TEXT):UnpackRGBA())
    flyMenu.down.icon:SetColor((going == "down" and T.VIOLET or T.TEXT):UnpackRGBA())
end

local function ClickFly(entry)
    QOL.Theme.HideTip()
    if not flyMenu then MakeFlyMenu() end
    flyMenu.owner = entry.control
    flyMenu.box:SetHidden(not flyMenu.box:IsHidden())
    PaintFlyMenu()
end

-- House lights: only in a house where you may change the lights. A light switch: lever up and bright
-- when every light is on, lever down and dim when any is off. Click: all on, or all off when they
-- already are (HouseLights.lua does the work).
local SWITCH_ON = "FurysQualityOfLife/Art/LightSwitchOn.dds"
local SWITCH_OFF = "FurysQualityOfLife/Art/LightSwitchOff.dds"

local function AllOn()
    local on, total = QOL.HouseLightsCount()
    return total > 0 and on == total, on, total
end

local function PaintHouse(entry)
    local T = QOL.Theme
    if AllOn() then
        entry.icon:SetTexture(SWITCH_ON)
        entry.icon:SetColor(T.VIOLET:UnpackRGBA())
    else
        entry.icon:SetTexture(SWITCH_OFF)
        entry.icon:SetColor(T.MUTED:UnpackRGBA())
    end
end

local function HouseTip()
    local all, on, total = AllOn()
    local text = Bold(GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS)) .. "\n"
        .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_N_OF_N_ON), on, total)
    if total == 0 then return text end
    if all then return text .. "\n" .. GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_CLICK_ALL_OFF) end
    return text .. "\n" .. GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_CLICK_ALL_ON)
end

local function ClickHouse()
    QOL.Theme.HideTip()
    QOL.HouseLights(not AllOn())
    BackToGame()
end

-- Group finder role: the role's own icon; click for a short menu.
local ROLES = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS }

local function PaintRole(entry)
    local role = GetSelectedLFGRole()
    entry.icon:SetTexture(ZO_GetKeyboardRoleIcon(role) or ZO_GetKeyboardRoleIcon(LFG_ROLE_DPS))
    entry.control:SetAlpha(CanUpdateSelectedLFGRole() and 1 or DIM)
end

local function RoleTip()
    local text = Bold(GetString(SI_FURYSQUALITYOFLIFE_GROUP_FINDER_ROLE_2))
        .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NOW_ROLE_CLICK_TO_PICK_ANOTHER), GetString("SI_LFGROLE", GetSelectedLFGRole()))
    if not CanUpdateSelectedLFGRole() then
        text = text .. GetString(SI_FURYSQUALITYOFLIFE_IT_CAN_T_BE_CHANGED_RIGHT)
    end
    return text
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

-- Normal or veteran: the game's own difficulty icon.
local function IsVeteran()
    return ZO_GetEffectiveDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN
end

local function CanSwitch()
    local can = CanPlayerChangeGroupDifficulty()
    return can and CanUnitGainChampionPoints("player")
end

local function PaintDifficulty(entry)
    entry.icon:SetTexture(ZO_GetKeyboardDungeonDifficultyIcon(ZO_GetEffectiveDungeonDifficulty()))
    entry.control:SetAlpha(CanSwitch() and 1 or DIM)
end

local function DifficultyTip()
    local now = IsVeteran() and (GetString(SI_DUNGEONDIFFICULTY2)) or GetString(SI_DUNGEONDIFFICULTY1)
    local other = IsVeteran() and (GetString(SI_DUNGEONDIFFICULTY1)) or GetString(SI_DUNGEONDIFFICULTY2)
    local text = Bold(GetString(SI_FURYSQUALITYOFLIFE_DUNGEON_DIFFICULTY))
        .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NOW_DIFFICULTY_CLICK_FOR_OTHER), now, other)
    if not CanUnitGainChampionPoints("player") then
        text = text .. GetString(SI_FURYSQUALITYOFLIFE_VETERAN_NEEDS_LEVEL_50)
    elseif not CanPlayerChangeGroupDifficulty() then
        text = text .. GetString(SI_FURYSQUALITYOFLIFE_ONLY_THE_GROUP_LEADER_CAN_CHANGE)
    end
    return text
end

local function ClickDifficulty(entry)
    if not CanSwitch() then return end
    SetVeteranDifficulty(not IsVeteran())
    PaintDifficulty(entry)
    BackToGame()
end

-- The panel
-- The shown buttons stack from the top with no gaps; the bar fits them.
local function Layout()
    local shown = 0
    for _, entry in ipairs(buttons) do
        local show = not entry.shown or entry.shown()
        entry.control:SetHidden(not show)
        if show then
            entry.control:ClearAnchors()
            entry.control:SetAnchor(TOP, piece.body, TOP, 0, PAD + shown * (SIZE + GAP))
            shown = shown + 1
        end
    end
    piece.win:SetDimensions(SIZE + 2 * PAD, PAD * 2 + shown * SIZE + (shown - 1) * GAP)
end

local function PaintAll()
    Layout()
    for _, entry in ipairs(buttons) do
        if not entry.control:IsHidden() then entry.paint(entry) end
    end
    PaintFlyMenu()
end

-- Many lights change at once during a run: paint once they settle.
local function PaintSoon()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Soon")
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Soon", 300, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Soon")
        PaintAll()
    end)
end

local function Make()
    piece = QOL.HudPiece(PREFIX, { x = "panelX", y = "panelY", move = "panelMove" }, { RIGHT, RIGHT, -18, -60 })
    piece.DragFrom(piece.body)
    local assistant = MakeButton(1, function(...) ASSISTANT.Click(...) end, function() return ASSISTANT.Tip() end)
    assistant.paint = ASSISTANT.Paint
    local companion = MakeButton(2, COMPANION.Click, COMPANION.Tip)
    companion.paint = COMPANION.Paint
    -- Buttons A to Z (Assistant, Companion, Difficulty, Emotes, Role, Tools)
    local difficulty = MakeButton(3, ClickDifficulty, DifficultyTip)
    difficulty.paint = PaintDifficulty
    local emotes = MakeButton(4, ClickEmotes, EmotesTip)
    emotes.paint = PaintEmotes
    emotesControl = emotes.control
    -- The addon checker (A to Z: Fury's QoL Addon Toolset), only while that addon is on
    local checker = FurysQualityOfLifeChecker
    if checker then
        local check = MakeButton(14, function() checker.ToggleWindow() end, function()
            return Bold(GetString(SI_FURYSQUALITYOFLIFE_CHECKER)) .. GetString(SI_FURYSQUALITYOFLIFE_CHECKER_PANEL_TIP)
        end)
        check.paint = function(entry) entry.icon:SetTexture(CHECKER_ICON) end
    end
    -- House editor, only in a house you own while the feature is on (A to Z: before House lights)
    local editor = MakeButton(9, function() QOL.ToggleHouseEditor() end,
        function() return Bold(GetString(SI_FURYSQUALITYOFLIFE_HE_TITLE)) .. GetString(SI_FURYSQUALITYOFLIFE_HE_PANEL_TIP) end)
    editor.paint = function(entry) entry.icon:SetTexture(EDITOR_ICON) end
    editor.shown = function() return QOL.HouseEditorButtonShown ~= nil and QOL.HouseEditorButtonShown() end
    -- House lights, only in a house where you may change the lights
    local house = MakeButton(5, ClickHouse, HouseTip)
    house.paint = PaintHouse
    house.shown = QOL.CanChangeHouseLights
    -- Housefly (A to Z: after House lights), only in a house where you may move furnishings
    local flying = MakeButton(10, ClickFly, FlyTip)
    flying.paint = PaintFly
    flying.shown = QOL.HE.CanEdit
    -- QoL Features, between House lights and Role (A to Z)
    local features = MakeButton(6, ClickFeatures, FeaturesTip)
    features.paint = PaintFeatures
    local role = MakeButton(7, ClickRole, RoleTip)
    role.paint = PaintRole
    local tools = MakeButton(8, ClickTools, ToolsTip)
    tools.paint = PaintTools
    -- a light back behind the buttons, so the bar reads as one piece
    local back = QOL.Theme.Rect(PREFIX .. "Back", piece.body, QOL.Theme.PANEL, DL_BACKGROUND, 0)
    back:SetAnchorFill(piece.body)
    back:SetAlpha(0.6)
end

-- No event fires when you change your role outside a group, so the call that changes it is watched
-- (once, the first time this turns on; it does nothing while off).
local roleHooked = false

local function Listen(on)
    if on == listening then return end
    listening = on
    local E = EVENT_MANAGER
    if on and not roleHooked then
        roleHooked = true
        SecurePostHook(_G, "UpdateSelectedLFGRole", function()
            if listening then PaintAll() end
        end)
    end
    if on then
        E:RegisterForEvent(NAME, EVENT_COLLECTIBLE_UPDATED, PaintAll)
        E:RegisterForEvent(NAME, EVENT_VETERAN_DIFFICULTY_CHANGED, PaintAll)
        E:RegisterForEvent(NAME, EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED, PaintAll)
        E:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED, PaintAll)
        E:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, PaintAll)
        E:RegisterForEvent(NAME, EVENT_LEADER_UPDATE, PaintAll)
        E:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, PaintAll)
        E:RegisterForEvent(NAME, EVENT_ACTIVE_COMPANION_STATE_CHANGED, PaintAll)
        ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnActivityFinderStatusUpdate", PaintAll)
        -- House lights
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_STATE_CHANGED, PaintSoon)
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED, PaintSoon)
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_REMOVED, PaintSoon)
        E:RegisterForEvent(NAME, EVENT_HOUSING_PLAYER_INFO_CHANGED, PaintSoon)
    else
        for _, event in ipairs({ EVENT_COLLECTIBLE_UPDATED, EVENT_VETERAN_DIFFICULTY_CHANGED,
            EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED, EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_GROUP_UPDATE,
            EVENT_LEADER_UPDATE, EVENT_PLAYER_ACTIVATED, EVENT_ACTIVE_COMPANION_STATE_CHANGED,
            EVENT_HOUSING_FURNITURE_STATE_CHANGED, EVENT_HOUSING_FURNITURE_PLACED,
            EVENT_HOUSING_FURNITURE_REMOVED, EVENT_HOUSING_PLAYER_INFO_CHANGED }) do
            E:UnregisterForEvent(NAME, event)
        end
        ZO_ACTIVITY_FINDER_ROOT_MANAGER:UnregisterCallback("OnActivityFinderStatusUpdate", PaintAll)
    end
end

function QOL.RefreshSidePanel()
    local sv = QOL.SV()
    Listen(sv.panelOn)
    if not sv.panelOn then
        if piece then piece.Show(false) end
        return
    end
    if not piece then Make() end
    HookEmotes()
    piece.Place()
    piece.body:SetMouseEnabled(piece.Moving())
    PaintAll()
    piece.Show(true)
end

function QOL.InitSidePanel()
    if QOL.SV().panelOn then QOL.RefreshSidePanel() end
end

-- The settings' "which one" lists: only the ones you own. The lists are shared tables, filled again
-- each time the settings open (the game only knows what you own after login). With one or none of a
-- kind, its list is greyed out: there is nothing to choose.
QOL.assistantChoices = {}
for _, kind in ipairs(QOL.ASSISTANTS) do
    QOL.assistantChoices[kind.key] = { names = { GetString(SI_FURYSQUALITYOFLIFE_FIRST_ONE_I_OWN) }, values = { 0 } }
end

function QOL.FillAssistantChoices()
    for _, kind in ipairs(QOL.ASSISTANTS) do
        local list = QOL.assistantChoices[kind.key]
        for i = #list.names, 2, -1 do list.names[i] = nil; list.values[i] = nil end
        local owned = {}
        for _, id in ipairs(kind.ids) do
            if IsCollectibleUnlocked(id) then
                owned[#owned + 1] = { id = id, name = zo_strformat("<<1>>", GetCollectibleName(id)) }
            end
        end
        -- "First one I own" stays on top, the rest A to Z
        table.sort(owned, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
        for _, item in ipairs(owned) do
            list.names[#list.names + 1] = item.name
            list.values[#list.values + 1] = item.id
        end
    end
end
