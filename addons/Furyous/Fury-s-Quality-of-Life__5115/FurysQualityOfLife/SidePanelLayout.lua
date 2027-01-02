-- Side panel: where the buttons sit, making the panel, what it listens to, and turning it on and off. See SidePanel.lua.

local QOL = FurysQualityOfLife
local I = QOL.sideInner
local PREFIX, SIZE, GAP, PAD, DIM, buttons, Bold = I.PREFIX, I.SIZE, I.GAP, I.PAD, I.DIM, I.buttons, I.Bold
local MakeButton, BackToGame, Picker, ASSISTANT, ToolsPage = I.MakeButton, I.BackToGame, I.Picker, I.ASSISTANT, I.ToolsPage
local OwnedTools, ClickTools, FeatureLines, FavList = I.OwnedTools, I.ClickTools, I.FeatureLines, I.FavList
local ClickEmotes, HookEmotes, PaintFly, MakeFlyMenu = I.ClickEmotes, I.HookEmotes, I.PaintFly, I.MakeFlyMenu
local PaintFlyMenu, PaintRole, ClickRole = I.PaintFlyMenu, I.PaintRole, I.ClickRole

local NAME = QOL.name .. "SidePanel"
local listening = false

-- The journal's companion icon (two figures) when none is out; the old one was the companion window's
-- Character tab icon, a bag.
local COMPANION = Picker(COLLECTIBLE_CATEGORY_TYPE_COMPANION, GetString(SI_COLLECTIBLECATEGORYTYPE27),
    "EsoUI/Art/Journal/journal_Quest_Companion.dds",
    GetString(SI_FURYSQUALITYOFLIFE_YOU_DON_T_HAVE_A_COMPANION))

-- Tools button: the tools you own from the game's Collections > Tools page (Antiquarian's Eye and the
-- like), A to Z with their own pictures. Pick one to use it; the game says why when one can't be used
-- (cooldown, wrong place).
local TOOLS_FALLBACK_ICON = "EsoUI/Art/Inventory/inventory_tabIcon_tool_up.dds"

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

-- QoL Features button: one menu of Quality of Life's own windows, A to Z, so nobody needs to know a
-- slash command. A window shows only while its feature is on. The combat log line says whether the log
-- is on now; picking it switches it.
local FEATURES_ICON = "FurysQualityOfLife/Art/Icon.dds"
local EDITOR_ICON = "EsoUI/Art/Housing/Keyboard/furniture_tabIcon_place_up.dds"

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

local function FlyTip()
    return Bold(GetString(SI_FURYSQUALITYOFLIFE_FLY)) .. "\n" .. GetString(SI_FURYSQUALITYOFLIFE_FLY_MENU_TIP)
end

local function ClickFly(entry)
    QOL.Theme.HideTip()
    if not I.flyMenu then MakeFlyMenu() end
    I.flyMenu.owner = entry.control
    I.flyMenu.box:SetHidden(not I.flyMenu.box:IsHidden())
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

local function RoleTip()
    local text = Bold(GetString(SI_FURYSQUALITYOFLIFE_GROUP_FINDER_ROLE_2))
        .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NOW_ROLE_CLICK_TO_PICK_ANOTHER), GetString("SI_LFGROLE", GetSelectedLFGRole()))
    if not CanUpdateSelectedLFGRole() then
        text = text .. GetString(SI_FURYSQUALITYOFLIFE_IT_CAN_T_BE_CHANGED_RIGHT)
    end
    return text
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
            entry.control:SetAnchor(TOP, I.piece.body, TOP, 0, PAD + shown * (SIZE + GAP))
            shown = shown + 1
        end
    end
    I.piece.win:SetDimensions(SIZE + 2 * PAD, PAD * 2 + shown * SIZE + (shown - 1) * GAP)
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
    -- check-ok timer-outlives-off: one wait of 300 ms that ends itself at its first tick
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Soon", 300, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Soon")
        PaintAll()
    end)
end

local function Make()
    I.piece = QOL.HudPiece(PREFIX, { x = "panelX", y = "panelY", move = "panelMove" }, { RIGHT, RIGHT, -18, -60 })
    I.piece.DragFrom(I.piece.body)
    local assistant = MakeButton(1, function(...) ASSISTANT.Click(...) end, function() return ASSISTANT.Tip() end)
    assistant.paint = ASSISTANT.Paint
    local companion = MakeButton(2, COMPANION.Click, COMPANION.Tip)
    companion.paint = COMPANION.Paint
    -- Buttons A to Z (Assistant, Companion, Difficulty, Emotes, Role, Tools)
    local difficulty = MakeButton(3, ClickDifficulty, DifficultyTip)
    difficulty.paint = PaintDifficulty
    local emotes = MakeButton(4, ClickEmotes, EmotesTip)
    emotes.paint = PaintEmotes
    I.emotesControl = emotes.control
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
    local back = QOL.Theme.Rect(PREFIX .. "Back", I.piece.body, QOL.Theme.PANEL, DL_BACKGROUND, 0)
    back:SetAnchorFill(I.piece.body)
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
        if I.piece then I.piece.Show(false) end
        return
    end
    if not I.piece then Make() end
    HookEmotes()
    I.piece.Place()
    I.piece.body:SetMouseEnabled(I.piece.Moving())
    PaintAll()
    I.piece.Show(true)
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
