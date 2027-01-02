-- Fury's Quality of Life - small look tweaks. The compass at the top gets a red frame and a soft
-- red glow while you are in combat. Tooltips, pop-up boxes, the frame rate meter and the list windows get a
-- dark back, so that what lies under them does not show through. The space line under the bag and the
-- fence's haggling bonus become short numbers. With a switch off, each has the game's own look.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "UiHud"
local FRAME_PARTS = { "Left", "Center", "Right" }
local RED = { 1, 0.25, 0.2 }
local PLAIN = { 1, 1, 1 }
local GLOW_OUT, GLOW_ALPHA = 14, 0.6
local Glow
local watching = false
local TOOLTIPS = { "ItemTooltip", "PopupTooltip", "InformationTooltip", "GameTooltip", "AbilityTooltip", "SkillTooltip",
    "ComparativeTooltip1", "ComparativeTooltip2" }
-- The frame's border art is this thick: the sheet ends under it.
local FRAME_INSET, METER_INSET = 12, 10
local PERCENT = 100
-- The game's window backgrounds behind the bag, the banks, stores, crafting and the other list windows.
local PANELS = { "ZO_SharedRightPanelBackground", "ZO_SharedRightBackground", "ZO_SharedStatsBackground",
    "ZO_SharedWideRightBackground", "ZO_SharedThinRightBackground" }
local PANEL_INSET = 0
-- The line with the free space and the gold sits below these two backgrounds: their sheet reaches under it.
local FOOTED = { ZO_SharedRightPanelBackground = 40, ZO_SharedRightBackground = 40 }
-- the game's art has a soft left edge, 39 wide, that is lighter than the back: the back covers it too
local SIDED = { ZO_SharedRightPanelBackground = 40 }
local backs = {}
-- The loot window: room above and below its list, a row's height, the game's own height and art.
local LOOT_TOP, LOOT_FOOT, LOOT_ROW, LOOT_ROWS_MAX = 40, 50, 52, 10
local LOOT_GAME_HEIGHT, LOOT_ART = 350, 512
-- the game's row type for an empty line
local LOOT_BLANK = 2
local LOOT_NAME, LOOT_NAME_SHORT, LOOT_VALUE_X = 250, 200, -25
local lootFit, lootHooked, lootWindow = false, false, nil
local dark, dialogsHooked = false, false
-- crafting scenes and the part of the game's window that is gone when another addon replaced it
local STATIONS = { provisioner = "ZO_ProvisionerTopLevel", enchanting = "ZO_EnchantingTopLevelInventory",
    alchemy = "ZO_AlchemyTopLevelInventory", smithing = "ZO_SmithingTopLevel" }
local STATION_WAIT, STATION_NAME = 250, QOL.name .. "UiStation"
local stationsWatched = false
local partsHidden = {}
local BAG_ICON, BANK_ICON = "EsoUI/Art/Tooltips/icon_bag.dds", "EsoUI/Art/Tooltips/icon_bank.dds"
local SPACE_ICON = 24
local short, shortHooked = false, false
local wrapped = {}

local function ColorCompass(inCombat)
    local color = inCombat and RED or PLAIN
    for _, part in ipairs(FRAME_PARTS) do
        local art = ZO_CompassFrame:GetNamedChild(part)
        if art then art:SetColor(color[1], color[2], color[3]) end
    end
    -- the soft glow around it is made with the first fight, not at login
    if not (inCombat or Glow) then return end
    Glow = Glow or QOL.Theme.Halo(QOL.name .. "Compass", ZO_CompassFrame, GLOW_OUT)
    Glow(inCombat and ZO_ColorDef:New(RED[1], RED[2], RED[3], GLOW_ALPHA) or nil)
end

local function OnCombatState(_, inCombat)
    ColorCompass(inCombat)
end

function QOL.RefreshUiCompass()
    local want = QOL.SV().uiCompassRed == true
    if want == watching then return end
    watching = want
    if want then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE)
    end
    ColorCompass(want and IsUnitInCombat("player"))
end

-- A black sheet in the lowest layer: it lies under the frame's own see-through art, or right on it.
local function Back(host, frame, inset, foot, side)
    local back = backs[host]
    if not back then
        back = WINDOW_MANAGER:CreateControl(host:GetName() .. "FuryBack", host, CT_TEXTURE)
        -- Taller lists stretches every other child of a window background: this one fills it by itself
        back.furyBack = true
        -- a tooltip sizes itself to what is in it: the sheet must not count, or the two chase each other
        back:SetExcludeFromResizeToFitExtents(true)
        back:SetDrawLayer(DL_BACKGROUND)
        back:SetAnchor(TOPLEFT, frame, TOPLEFT, inset - (side or 0), inset)
        back:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -inset, (foot or 0) - inset)
        backs[host] = back
    end
    back:SetColor(0, 0, 0, QOL.SV().uiDarkLevel / PERCENT)
    back:SetHidden(false)
end

local function FramedBack(host)
    local frame = host and host:GetNamedChild("BG")
    if frame then Back(host, frame, FRAME_INSET) end
end

-- A pop-up box is the game's shared one or a window of its own: it gets its back when it opens.
local function OnDialog(name)
    local info = ESO_Dialogs[name]
    if not dark or IsInGamepadPreferredMode() or type(info) ~= "table" then return end
    FramedBack(info.customControl and ZO_Eval(info.customControl) or ZO_Dialog1)
end

-- A crafting station whose game window another addon hides and replaces with a smaller one: the tall
-- window art and the dark sheet would stand alone behind it, so the panels' parts hide meanwhile.
local function ShowPanelPart(child, show)
    if show and partsHidden[child] then
        partsHidden[child] = nil
        child:SetHidden(false)
    elseif not show and not child:IsControlHidden() then
        partsHidden[child] = true
        child:SetHidden(true)
    end
end

-- Only a part this hid is shown again: one that was hidden before stays hidden.
local function ShowPanelParts(panel, show)
    local back = backs[panel]
    for i = 1, panel:GetNumChildren() do
        local child = panel:GetChild(i)
        -- the game can answer nil for a child inside its count
        if child and child ~= back then ShowPanelPart(child, show) end
    end
    if back then back:SetHidden(not (show and dark)) end
end

local function ShowPanelBacks(show)
    local sv = QOL.SV()
    -- with both switches off the game's look is left alone
    if not (show or sv.uiDarkBacks or sv.uiTallLists) then return end
    for _, name in ipairs(PANELS) do
        local panel = GetControl(name)
        if panel then ShowPanelParts(panel, show) end
    end
end

-- Looked at a few times a second while the station is open: the other addon hides the game's window
-- a moment after the station opens, and its own button can bring the game's window back.
local function OnStation(window, newState)
    if newState == SCENE_SHOWN then
        local shown = true
        EVENT_MANAGER:RegisterForUpdate(STATION_NAME, STATION_WAIT, function()
            local now = not window:IsHidden()
            if now == shown then return end
            shown = now
            ShowPanelBacks(now)
        end)
    elseif newState == SCENE_HIDDEN then
        EVENT_MANAGER:UnregisterForUpdate(STATION_NAME)
        ShowPanelBacks(true)
    end
end

function QOL.WatchStations()
    if stationsWatched then return end
    stationsWatched = true
    for sceneName, windowName in pairs(STATIONS) do
        local scene = SCENE_MANAGER:GetScene(sceneName)
        local window = GetControl(windowName)
        if scene and window then
            scene:RegisterCallback("StateChange", function(_, newState) OnStation(window, newState) end)
        end
    end
end

function QOL.RefreshUiDark()
    dark = QOL.SV().uiDarkBacks == true
    local level = QOL.SV().uiDarkLevel / PERCENT
    for _, back in pairs(backs) do
        back:SetHidden(not dark)
        back:SetColor(0, 0, 0, level)
    end
    if not dark then return end
    for _, name in ipairs(TOOLTIPS) do FramedBack(GetControl(name)) end
    Back(ZO_PerformanceMeters, ZO_PerformanceMeters, METER_INSET)
    for _, name in ipairs(PANELS) do
        local panel = GetControl(name)
        if panel then Back(panel, panel, PANEL_INSET, FOOTED[name], SIDED[name]) end
    end
    if dialogsHooked then return end
    dialogsHooked = true
    QOL.WatchStations()
    SecurePostHook("ZO_Dialogs_ShowDialog", OnDialog)
end

-- Short numbers under the bag and the banks: "(bag) 150 / 210" for the space line, "+10%" for the fence's
-- haggling bonus. Another addon may write the space line later than the game does, so the line's own
-- SetText is wrapped: whoever writes it, the words in front of the numbers become the icon.
local function ShortSpace(label, text)
    local used, all, rest = string.match(text or "", "(%d+)%s*/%s*(%d+)(.*)$")
    if not used then return text end
    local icon = string.find(label:GetName(), "Bank", 1, true) and BANK_ICON or BAG_ICON
    local color = string.match(text, "^|c%x%x%x%x%x%x") or ""
    return string.format("%s%s %s / %s%s", color, zo_iconFormat(icon, SPACE_ICON, SPACE_ICON), used, all, rest)
end

local function WrapSpace(label)
    if not label or wrapped[label] then return end
    wrapped[label] = true
    local SetText = label.SetText
    label.SetText = function(self, text)
        SetText(self, short and ShortSpace(self, text) or text)
    end
end

local function OnHaggling(_, skillLevel)
    local label = GetControl("ZO_PlayerInventoryInfoBar", "AltMoney")
    if short and label and skillLevel > 0 then label:SetText(string.format("+%d%%", skillLevel)) end
end

function QOL.RefreshUiShort()
    short = QOL.SV().uiShortFooter == true
    if not (short or shortHooked) then return end
    local inventories = PLAYER_INVENTORY.inventories or {}
    if not shortHooked then
        shortHooked = true
        for _, inventory in pairs(inventories) do
            WrapSpace(inventory.freeSlotsLabel)
            WrapSpace(inventory.altFreeSlotsLabel)
        end
        SecurePostHook(FENCE_KEYBOARD, "UpdateHagglingLabel", OnHaggling)
    end
    -- the game writes its text again, through the wrap above
    for inventoryType, inventory in pairs(inventories) do
        if inventory.freeSlotsLabel then PLAYER_INVENTORY:UpdateFreeSlots(inventoryType) end
    end
end

-- The game's loot window (Take All) is always five rows high and fills up with empty rows. With the
-- switch on the empty rows go, the window is as high as the loot (at most LOOT_ROWS_MAX rows) and
-- each row shows what its items sell for.
local function SizeLoot(window, height)
    window.control:SetHeight(height)
    local art = window.control:GetNamedChild("AlphaContainer"):GetNamedChild("BG")
    art:SetHeight(LOOT_ART * height / LOOT_GAME_HEIGHT)
end

local function FitLoot(window)
    if not (lootFit and window.list) then return end
    lootWindow = window
    local data = ZO_ScrollList_GetDataList(window.list)
    for i = #data, 1, -1 do
        if data[i].typeId == LOOT_BLANK then table.remove(data, i) end
    end
    local rows = zo_clamp(#data, 1, LOOT_ROWS_MAX)
    SizeLoot(window, LOOT_TOP + rows * LOOT_ROW + LOOT_FOOT)
    ZO_ScrollList_Commit(window.list)
end

local function ValueLabel(row)
    if row.furyValue then return row.furyValue end
    local label = WINDOW_MANAGER:CreateControl(row:GetName() .. "FuryValue", row, CT_LABEL)
    label:SetFont("ZoFontGameShadow")
    label:SetAnchor(RIGHT, row, RIGHT, LOOT_VALUE_X, 0)
    row.furyValue = label
    return label
end

local function ShowLootValue(_, row, data)
    if not (lootFit or row.furyValue) then return end
    local worth = (data.value or 0) * (data.count or 1)
    local shown = lootFit and worth > 0 and not data.currencyType
    local label = ValueLabel(row)
    label:SetHidden(not shown)
    label:SetText(shown and ZO_Currency_FormatKeyboard(CURT_MONEY, worth, ZO_CURRENCY_FORMAT_AMOUNT_ICON) or "")
    row:GetNamedChild("Name"):SetWidth(shown and LOOT_NAME_SHORT or LOOT_NAME)
end

-- the window is there at once: no slide in, no fade
local function NoLootSlide(fragment)
    if lootFit then fragment.animateShow = nil end
end

function QOL.RefreshUiLoot()
    local want = QOL.SV().uiLootFit == true
    if want == lootFit then return end
    lootFit = want
    if not lootHooked then
        lootHooked = true
        SecurePostHook(LOOT_WINDOW, "UpdateList", FitLoot)
        SecurePostHook(LOOT_WINDOW, "SetUpLootItem", ShowLootValue)
        SecurePostHook(LOOT_WINDOW_FRAGMENT, "AnimateNextShow", NoLootSlide)
    end
    -- the window is known once it has shown loot with the switch on; before that it has the game's size
    if lootWindow and not want then SizeLoot(lootWindow, LOOT_GAME_HEIGHT) end
end

function QOL.InitUiHud()
    local sv = QOL.SV()
    if sv.uiLootFit then QOL.RefreshUiLoot() end
    if sv.uiCompassRed then QOL.RefreshUiCompass() end
    if sv.uiDarkBacks then QOL.RefreshUiDark() end
    if sv.uiShortFooter then QOL.RefreshUiShort() end
end
