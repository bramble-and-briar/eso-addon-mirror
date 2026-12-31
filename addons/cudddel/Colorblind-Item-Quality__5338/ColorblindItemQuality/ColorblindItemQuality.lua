-- ColorblindItemQuality: own item quality colors and the quality as number or stars in item lists and tooltips

local ADDON_NAME = "ColorblindItemQuality"
local VERSION = "0.6.0"
local EM = EVENT_MANAGER

local QUALITY_MIN = ITEM_DISPLAY_QUALITY_TRASH             -- 0
local QUALITY_MAX = ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE   -- 6

local MODE_BOTH, MODE_NAME, MODE_NUMBER, MODE_ROMAN, MODE_STARS, MODE_OFF = "both", "name", "number", "roman", "stars", "off"
local POSITION_BEFORE, POSITION_AFTER = "before", "after"
local BADGE_RIGHT, BADGE_LEFT, BADGE_TOP = "right", "left", "top"

-- there is no Roman numeral for 0
local ROMAN = { [0] = "0", "I", "II", "III", "IV", "V", "VI" }

local STAR_TEXTURE = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local LIST_STAR_SIZE, TOOLTIP_STAR_SIZE = 14, 20

-- Only these qualities are changed by default, all others keep the color of the game
local DEFAULT_COLORS = {
    [ITEM_DISPLAY_QUALITY_ARTIFACT] = { 0, 0.50, 0.22 },      -- purple -> dark green
    [ITEM_DISPLAY_QUALITY_LEGENDARY] = { 1, 0.13, 0.13 },     -- gold -> red
}

local DEFAULTS = {
    recolor = true,
    tooltipMode = MODE_BOTH,
    tooltipFrame = true,
    badgeSide = BADGE_RIGHT,
    listStyle = MODE_ROMAN,
    listPosition = POSITION_AFTER,
    underline = {},     -- [quality] = true: item name is underlined in lists
    colors = DEFAULT_COLORS,
}

local sv

------------------------------------------------------------------------------------------------
-- Colors
------------------------------------------------------------------------------------------------

local GetOriginalInterfaceColor = GetInterfaceColor

local function GetCustomColor(quality)
    return sv.recolor and sv.colors[quality] or nil
end

local function GetQualityRGB(quality)
    local color = GetCustomColor(quality)
    if color then
        return color[1], color[2], color[3]
    end
    local r, g, b = GetOriginalInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, quality)
    return r, g, b
end

-- The game caches one color object per quality. Changing these objects also updates everyone who keeps a reference.
local function UpdateCachedColors()
    for quality = QUALITY_MIN, QUALITY_MAX do
        local r, g, b = GetQualityRGB(quality)
        GetItemQualityColor(quality):SetRGB(r, g, b)
        -- same offsets as in esoui/libraries/globals/defaultcolordefs.lua
        GetBrightItemQualityColor(quality):SetRGB(zo_saturate(r + 0.15), zo_saturate(g + 0.15), zo_saturate(b + 0.15))
        GetDimItemQualityColor(quality):SetRGB(zo_saturate(r - 0.25), zo_saturate(g - 0.25), zo_saturate(b - 0.25))
    end
end

local function HookColors()
    -- Inventory, bank, loot, stores, crafting, guild store and gamepad tooltips all read the colors here
    function GetInterfaceColor(colorType, field, ...)
        if colorType == INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS then
            local color = GetCustomColor(field)
            if color then
                return color[1], color[2], color[3], 1
            end
        end
        return GetOriginalInterfaceColor(colorType, field, ...)
    end
end

------------------------------------------------------------------------------------------------
-- Tooltips
------------------------------------------------------------------------------------------------

-- One star per quality level, so gray (0) has none
local function GetStars(quality, size)
    return string.rep(zo_iconFormatInheritColor(STAR_TEXTURE, size, size), quality)
end

local function GetQualityText(quality)
    local colorName = GetString("SI_COLORBLINDITEMQUALITY_COLOR", quality)
    if sv.tooltipMode == MODE_NAME then
        return colorName
    elseif sv.tooltipMode == MODE_NUMBER then
        return tostring(quality)
    elseif sv.tooltipMode == MODE_ROMAN then
        return ROMAN[quality]
    elseif sv.tooltipMode == MODE_STARS then
        return quality > 0 and GetStars(quality, TOOLTIP_STAR_SIZE) or "0"
    end
    return string.format("%s (%d)", colorName, quality)
end

-- The game client writes the item name into tooltips itself and addons cannot reach that text. So the quality
-- is shown right next to it instead: a colored frame around the tooltip and a badge docked to it.
local FRAME_THICKNESS = 4
local BADGE_HEIGHT, BADGE_PADDING = 32, 10
local BADGE_OFFSET_X = 40   -- the item icon (64 x 64) is centered on the top edge
local BADGE_INSET_Y = 6

local marks = {}    -- [tooltip] = { frame, badge, label }

local function HideMarks(tooltip)
    local mark = marks[tooltip]
    if mark then
        mark.frame:SetHidden(true)
        mark.badge:SetHidden(true)
    end
end

local function CreateBackdrop(tooltip, thickness, centerAlpha)
    local backdrop = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_BACKDROP)
    backdrop:SetExcludeFromResizeToFitExtents(true)     -- must not change the size of the tooltip
    backdrop:SetEdgeTexture("", 1, 1, thickness)
    backdrop:SetCenterColor(0, 0, 0, centerAlpha)
    backdrop:SetDrawLayer(DL_OVERLAY)
    return backdrop
end

-- Is there room for the badge beside the tooltip, on the screen and not on top of a comparison tooltip?
local function IsSideFree(tooltip, side, width)
    local left, right
    if side == BADGE_RIGHT then
        left = tooltip:GetRight()
        right = left + width
    else
        right = tooltip:GetLeft()
        left = right - width
    end
    if left < 0 or right > GuiRoot:GetWidth() then return false end
    for _, other in pairs({ ComparativeTooltip1, ComparativeTooltip2 }) do
        if not other:IsHidden() and left < other:GetRight() and right > other:GetLeft() then
            return false
        end
    end
    return true
end

-- Comparison tooltips stand close to the main tooltip and the edge of the screen and have the slot name in the
-- middle of their top edge. So their badge sits on the right end of the top edge, only as low as needed.
local function PlaceComparisonBadge(mark, tooltip)
    local y = zo_max(2, BADGE_HEIGHT - (tooltip:GetTop() or 0))
    if mark.y ~= y then
        mark.y = y
        mark.badge:ClearAnchors()
        mark.badge:SetAnchor(BOTTOMRIGHT, tooltip, TOPRIGHT, 0, y)
    end
end

-- The position of the tooltip is only known after its layout, so this is checked while the badge is visible.
local function PlaceBadge(mark, tooltip)
    if tooltip == ComparativeTooltip1 or tooltip == ComparativeTooltip2 then
        PlaceComparisonBadge(mark, tooltip)
        return
    end

    local top = tooltip:GetTop() or 0
    local side = sv.badgeSide
    if side ~= BADGE_TOP and not IsSideFree(tooltip, side, mark.width) then
        local otherSide = side == BADGE_RIGHT and BADGE_LEFT or BADGE_RIGHT
        side = IsSideFree(tooltip, otherSide, mark.width) and otherSide or BADGE_TOP
    end

    local point, relativePoint, x, y
    if side == BADGE_RIGHT then
        point, relativePoint, x, y = TOPLEFT, TOPRIGHT, 0, zo_max(0, -top)
    elseif side == BADGE_LEFT then
        point, relativePoint, x, y = TOPRIGHT, TOPLEFT, 0, zo_max(0, -top)
    elseif top < BADGE_HEIGHT then
        -- tall tooltips reach the edge of the screen, then the badge moves inside
        point, relativePoint, x, y = TOPLEFT, TOP, BADGE_OFFSET_X, BADGE_INSET_Y
    else
        point, relativePoint, x, y = BOTTOMLEFT, TOP, BADGE_OFFSET_X, 2
    end

    if mark.point ~= point or mark.relativePoint ~= relativePoint or mark.y ~= y then
        mark.point, mark.relativePoint, mark.y = point, relativePoint, y
        mark.badge:ClearAnchors()
        mark.badge:SetAnchor(point, tooltip, relativePoint, x, y)
    end
end

local function GetMarks(tooltip)
    local mark = marks[tooltip]
    if not mark then
        local frame = CreateBackdrop(tooltip, FRAME_THICKNESS, 0)
        frame:SetAnchorFill(tooltip)

        local badge = CreateBackdrop(tooltip, 2, 1)
        badge:SetHeight(BADGE_HEIGHT)

        local label = WINDOW_MANAGER:CreateControl(nil, badge, CT_LABEL)
        label:SetFont("ZoFontWinH2")
        label:SetDrawLayer(DL_OVERLAY)
        label:SetDrawLevel(1)
        label:SetAnchor(CENTER, badge, CENTER, 0, 0)

        mark = { frame = frame, badge = badge, label = label, width = 0 }
        marks[tooltip] = mark
        badge:SetHandler("OnUpdate", function() PlaceBadge(mark, tooltip) end)
    end
    return mark
end

local function ShowMarks(tooltip, quality, r, g, b)
    if not sv.tooltipFrame then return end
    local mark = GetMarks(tooltip)
    mark.frame:SetEdgeColor(r, g, b, 1)
    mark.frame:SetHidden(false)
    if sv.tooltipMode ~= MODE_OFF then
        mark.label:SetText(GetQualityText(quality))
        mark.label:SetColor(r, g, b, 1)
        mark.badge:SetEdgeColor(r, g, b, 1)
        mark.width = mark.label:GetTextWidth() + 2 * BADGE_PADDING
        mark.badge:SetWidth(mark.width)
        PlaceBadge(mark, tooltip)
        mark.badge:SetHidden(false)
    end
end

local function OnTooltipItem(tooltip, itemLink)
    HideMarks(tooltip)
    if not itemLink or itemLink == "" or GetLinkType(itemLink) ~= LINK_TYPE_ITEM then return end
    local quality = GetItemLinkDisplayQuality(itemLink)
    if not quality or quality < QUALITY_MIN or quality > QUALITY_MAX then return end

    local r, g, b = GetQualityRGB(quality)
    ShowMarks(tooltip, quality, r, g, b)
    if sv.tooltipMode ~= MODE_OFF then
        local text = zo_strformat(SI_COLORBLINDITEMQUALITY_LINE, GetQualityText(quality))
        tooltip:AddLine(text, "ZoFontWinH4", r, g, b, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
    end
end

-- The game fills the comparison tooltips (equipped items) itself. It only tells them the equipment slot, so this
-- is remembered and the item is looked up after both tooltips are complete.
local function HookComparisonTooltips()
    local equipped = {}     -- [tooltip] = { slot, bag }
    local tooltips = { ComparativeTooltip1, ComparativeTooltip2 }
    for _, tooltip in ipairs(tooltips) do
        ZO_PostHookHandler(tooltip, "OnAddGameData", function(self, gameDataType, equipSlot, actorCategory)
            if gameDataType == TOOLTIP_GAME_DATA_EQUIPPED_INFO then
                local isCompanion = actorCategory == GAMEPLAY_ACTOR_CATEGORY_COMPANION
                equipped[self] = { slot = equipSlot, bag = isCompanion and BAG_COMPANION_WORN or BAG_WORN }
            end
        end)
        ZO_PostHookHandler(tooltip, "OnCleared", function(self)
            equipped[self] = nil
            HideMarks(self)
        end)
    end
    ZO_PostHook(ItemTooltip, "ShowComparativeTooltips", function()
        for _, tooltip in ipairs(tooltips) do
            local item = equipped[tooltip]
            equipped[tooltip] = nil
            if item then
                OnTooltipItem(tooltip, GetItemLink(item.bag, item.slot))
            end
        end
    end)
end

local function HookTooltips()
    local cleared = {}
    local function hook(tooltip, method, getLink)
        if tooltip and tooltip[method] then
            if not cleared[tooltip] then
                -- the same tooltip is also used for things without a quality, e.g. sets or collectibles
                cleared[tooltip] = true
                ZO_PostHookHandler(tooltip, "OnCleared", HideMarks)
            end
            ZO_PostHook(tooltip, method, function(self, ...)
                OnTooltipItem(self, getLink(...))
            end)
        end
    end
    local function sameLink(itemLink) return itemLink end

    -- The link functions take the link style after their own parameters, so only the needed ones are passed on
    hook(PopupTooltip, "SetLink", sameLink)
    hook(ItemTooltip, "SetLink", sameLink)
    hook(ItemTooltip, "SetItemSetCollectionPieceLink", sameLink)
    hook(ItemTooltip, "SetBagItem", function(bagId, slotIndex) return GetItemLink(bagId, slotIndex) end)
    hook(ItemTooltip, "SetWornItem", function(equipSlot, bagId) return GetItemLink(bagId or BAG_WORN, equipSlot) end)
    hook(ItemTooltip, "SetLootItem", function(lootId) return GetLootItemLink(lootId) end)
    hook(ItemTooltip, "SetStoreItem", function(index) return GetStoreItemLink(index) end)
    hook(ItemTooltip, "SetBuybackItem", function(index) return GetBuybackItemLink(index) end)
    hook(ItemTooltip, "SetTradeItem", function(who, index) return GetTradeItemLink(who, index) end)
    hook(ItemTooltip, "SetAttachedMailItem", function(mailId, index) return GetAttachedItemLink(mailId, index) end)
    hook(ItemTooltip, "SetQuestReward", function(index) return GetQuestRewardItemLink(index) end)
    hook(ItemTooltip, "SetTradingHouseItem", function(index) return GetTradingHouseSearchResultItemLink(index) end)
    hook(ItemTooltip, "SetTradingHouseListing", function(index) return GetTradingHouseListingItemLink(index) end)
    hook(ItemTooltip, "SetGuildSpecificItem", function(index) return GetGuildSpecificItemLink(index) end)
    hook(ItemTooltip, "SetPlacedFurniture", function(furnitureId) return GetPlacedFurnitureLink(furnitureId) end)

    -- result previews at the crafting stations
    hook(ZO_SmithingTopLevelCreationPanelResultTooltip, "SetPendingSmithingItem",
        function(pattern, material, quantity, style, trait)
            return GetSmithingPatternResultLink(pattern, material, quantity, style, trait)
        end)
    hook(ZO_SmithingTopLevelImprovementPanelResultTooltip, "SetSmithingImprovementResult",
        function(bagId, slotIndex, craftingType) return GetSmithingImprovedItemLink(bagId, slotIndex, craftingType) end)
    hook(ZO_ProvisionerTopLevelTooltip, "SetProvisionerResultItem",
        function(listIndex, recipeIndex) return GetRecipeResultItemLink(listIndex, recipeIndex) end)
end

------------------------------------------------------------------------------------------------
-- Item lists (inventory, bank, stores, crafting, loot, ...)
------------------------------------------------------------------------------------------------

local hookedLists = {}                                  -- [list] = { [data type] = true }
local decorated = setmetatable({}, { __mode = "k" })    -- [name label] = { original = text, shown = text }

-- Quality of a list row, or nil if the row is not an item (quest item, currency, collectible, lead)
local function GetRowQuality(list, data)
    if type(data) ~= "table" or data.isQuest or data.questNameColor or data.questIndex then return end
    if data.entryType and data.entryType == STORE_ENTRY_TYPE_ANTIQUITY_LEAD then return end
    if type(data.filterData) == "table" and data.filterData[1] == ITEMFILTERTYPE_COLLECTIBLE then return end
    if LOOT_WINDOW and list == LOOT_WINDOW.list and data.itemType ~= LOOT_TYPE_ITEM then return end
    local quality = data.displayQuality or data.quality
    if type(quality) == "number" and quality >= QUALITY_MIN and quality <= QUALITY_MAX then
        return quality
    end
end

local function AddListMark(text, quality)
    local mark
    if sv.listStyle == MODE_ROMAN then
        mark = ROMAN[quality]
    elseif sv.listStyle == MODE_NUMBER then
        mark = tostring(quality)
    elseif sv.listStyle == MODE_STARS and quality > 0 then
        mark = GetStars(quality, LIST_STAR_SIZE)
    end
    if not mark then return text end

    mark = GetItemQualityColor(quality):Colorize(mark)
    if sv.listPosition == POSITION_BEFORE then
        return mark .. " " .. text
    end
    return text .. " " .. mark
end

-- Runs after the game has filled a row. Rows are reused, so everything is set again for every item.
local function DecorateRow(control, data, list)
    local label = control:GetNamedChild("Name")
    if not label or label:GetType() ~= CT_LABEL then return end

    local quality = GetRowQuality(list, data)
    local state = decorated[label]
    if not quality and not state then return end

    local text = label:GetText()
    if state and state.shown == text then
        text = state.original   -- the row still shows our own text (refresh after a settings change)
    end
    local shown = quality and AddListMark(text, quality) or text
    label:SetText(shown)
    label:SetUnderline(quality ~= nil and sv.underline[quality] == true)
    -- GetText is read back, because the label may return the text in another form than it was set
    decorated[label] = { original = text, shown = label:GetText() }
end

local function HookList(list)
    if not list or not list.dataTypes then return end
    local hooked = hookedLists[list] or {}
    hookedLists[list] = hooked
    for typeId, dataType in pairs(list.dataTypes) do
        if not hooked[typeId] and dataType.setupCallback then
            hooked[typeId] = true
            SecurePostHook(dataType, "setupCallback", function(control, data)
                DecorateRow(control, data, list)
            end)
        end
    end
end

-- Some lists are created when their window is opened for the first time, so this can run several times
local function HookLists()
    for inventoryType, inventory in pairs(PLAYER_INVENTORY.inventories) do
        if inventoryType ~= INVENTORY_QUEST_ITEM then
            HookList(inventory.listView)
        end
    end

    local function hookField(object, field) HookList(object and object[field]) end
    hookField(LOOT_WINDOW, "list")
    hookField(STORE_WINDOW, "list")
    hookField(BUY_BACK_WINDOW, "list")
    hookField(REPAIR_WINDOW, "list")
    hookField(QUICKSLOT_KEYBOARD, "list")
    hookField(COMPANION_EQUIPMENT_KEYBOARD, "list")
    hookField(TRADING_HOUSE, "searchResultsList")
    hookField(TRADING_HOUSE, "postedItemsList")

    local function hookStation(station) hookField(station and station.inventory, "list") end
    hookStation(ENCHANTING)
    hookStation(ALCHEMY)
    hookStation(SMITHING and SMITHING.refinementPanel)
    hookStation(SMITHING and SMITHING.deconstructionPanel)
    hookStation(SMITHING and SMITHING.improvementPanel)
    hookStation(UNIVERSAL_DECONSTRUCTION and UNIVERSAL_DECONSTRUCTION.deconstructionPanel)
    hookStation(PROVISIONER and PROVISIONER.filletPanel)
end

local function StartListHooks()
    HookLists()
    if QUICKSLOT_KEYBOARD then
        SecurePostHook(QUICKSLOT_KEYBOARD, "OnDeferredInitialize", HookLists)
    end
    if TRADING_HOUSE then
        SecurePostHook(TRADING_HOUSE, "RunInitialSetup", HookLists)
    end
end

-- Updates only our own marks. The setup functions of the game are not called from here, because rows
-- filled by addon code could block protected actions such as "Use".
local function RefreshLists()
    for list in pairs(hookedLists) do
        ZO_ScrollList_RefreshVisible(list, nil, DecorateRow)
    end
end

------------------------------------------------------------------------------------------------
-- Settings (LibAddonMenu-2.0 is optional)
------------------------------------------------------------------------------------------------

local function CreateSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end

    LAM:RegisterAddonPanel("ColorblindItemQuality_Settings", {
        type = "panel",
        name = "Colorblind Item Quality",
        author = "cudddel",
        version = VERSION,
        registerForRefresh = true,
    })

    local function recolorOff() return not sv.recolor end

    local options = {
        {
            type = "dropdown",
            name = GetString(SI_COLORBLINDITEMQUALITY_OPT_LIST),
            tooltip = GetString(SI_COLORBLINDITEMQUALITY_OPT_LIST_TT),
            choices = {
                GetString(SI_COLORBLINDITEMQUALITY_MODE_NUMBER),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_ROMAN),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_STARS),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_OFF),
            },
            choicesValues = { MODE_NUMBER, MODE_ROMAN, MODE_STARS, MODE_OFF },
            getFunc = function() return sv.listStyle end,
            setFunc = function(value)
                sv.listStyle = value
                RefreshLists()
            end,
            default = DEFAULTS.listStyle,
        },
        {
            type = "dropdown",
            name = GetString(SI_COLORBLINDITEMQUALITY_OPT_POSITION),
            tooltip = GetString(SI_COLORBLINDITEMQUALITY_OPT_POSITION_TT),
            choices = {
                GetString(SI_COLORBLINDITEMQUALITY_POSITION_AFTER),
                GetString(SI_COLORBLINDITEMQUALITY_POSITION_BEFORE),
            },
            choicesValues = { POSITION_AFTER, POSITION_BEFORE },
            getFunc = function() return sv.listPosition end,
            setFunc = function(value)
                sv.listPosition = value
                RefreshLists()
            end,
            disabled = function() return sv.listStyle == MODE_OFF end,
            default = DEFAULTS.listPosition,
        },
        {
            type = "dropdown",
            name = GetString(SI_COLORBLINDITEMQUALITY_OPT_MODE),
            choices = {
                GetString(SI_COLORBLINDITEMQUALITY_MODE_BOTH),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_NAME),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_NUMBER),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_ROMAN),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_STARS),
                GetString(SI_COLORBLINDITEMQUALITY_MODE_OFF),
            },
            choicesValues = { MODE_BOTH, MODE_NAME, MODE_NUMBER, MODE_ROMAN, MODE_STARS, MODE_OFF },
            getFunc = function() return sv.tooltipMode end,
            setFunc = function(value) sv.tooltipMode = value end,
            default = DEFAULTS.tooltipMode,
        },
        {
            type = "checkbox",
            name = GetString(SI_COLORBLINDITEMQUALITY_OPT_FRAME),
            tooltip = GetString(SI_COLORBLINDITEMQUALITY_OPT_FRAME_TT),
            getFunc = function() return sv.tooltipFrame end,
            setFunc = function(value) sv.tooltipFrame = value end,
            default = DEFAULTS.tooltipFrame,
        },
        {
            type = "dropdown",
            name = GetString(SI_COLORBLINDITEMQUALITY_OPT_BADGE),
            tooltip = GetString(SI_COLORBLINDITEMQUALITY_OPT_BADGE_TT),
            choices = {
                GetString(SI_COLORBLINDITEMQUALITY_BADGE_RIGHT),
                GetString(SI_COLORBLINDITEMQUALITY_BADGE_LEFT),
                GetString(SI_COLORBLINDITEMQUALITY_BADGE_TOP),
            },
            choicesValues = { BADGE_RIGHT, BADGE_LEFT, BADGE_TOP },
            getFunc = function() return sv.badgeSide end,
            setFunc = function(value) sv.badgeSide = value end,
            disabled = function() return not sv.tooltipFrame or sv.tooltipMode == MODE_OFF end,
            default = DEFAULTS.badgeSide,
        },
        {
            type = "checkbox",
            name = GetString(SI_COLORBLINDITEMQUALITY_OPT_RECOLOR),
            tooltip = GetString(SI_COLORBLINDITEMQUALITY_OPT_RECOLOR_TT),
            getFunc = function() return sv.recolor end,
            setFunc = function(value)
                sv.recolor = value
                UpdateCachedColors()
            end,
            default = DEFAULTS.recolor,
        },
        { type = "header", name = GetString(SI_COLORBLINDITEMQUALITY_OPT_COLORS) },
    }

    for quality = QUALITY_MIN, QUALITY_MAX do
        options[#options + 1] = {
            type = "colorpicker",
            name = string.format("%d - %s (%s)", quality, GetString("SI_COLORBLINDITEMQUALITY_COLOR", quality),
                GetString("SI_ITEMDISPLAYQUALITY", quality)),
            getFunc = function() return GetQualityRGB(quality) end,
            setFunc = function(r, g, b)
                sv.colors[quality] = { r, g, b }
                UpdateCachedColors()
            end,
            disabled = recolorOff,
        }
    end

    options[#options + 1] = {
        type = "button",
        name = GetString(SI_COLORBLINDITEMQUALITY_OPT_RESET),
        tooltip = GetString(SI_COLORBLINDITEMQUALITY_OPT_RESET_TT),
        func = function()
            for quality = QUALITY_MIN, QUALITY_MAX do
                local color = DEFAULT_COLORS[quality]
                sv.colors[quality] = color and { unpack(color) } or nil
            end
            UpdateCachedColors()
        end,
        disabled = recolorOff,
    }

    options[#options + 1] = { type = "header", name = GetString(SI_COLORBLINDITEMQUALITY_OPT_UNDERLINE) }
    for quality = QUALITY_MIN, QUALITY_MAX do
        options[#options + 1] = {
            type = "checkbox",
            name = string.format("%d - %s", quality, GetString("SI_COLORBLINDITEMQUALITY_COLOR", quality)),
            tooltip = GetString(SI_COLORBLINDITEMQUALITY_OPT_UNDERLINE_TT),
            getFunc = function() return sv.underline[quality] == true end,
            setFunc = function(value)
                sv.underline[quality] = value
                RefreshLists()
            end,
            default = false,
        }
    end

    LAM:RegisterOptionControls("ColorblindItemQuality_Settings", options)
end

------------------------------------------------------------------------------------------------
-- Start
------------------------------------------------------------------------------------------------

-- Prints all qualities in their current colors
local function PrintColors()
    for quality = QUALITY_MIN, QUALITY_MAX do
        local text = string.format("%d - %s (%s)", quality, GetString("SI_COLORBLINDITEMQUALITY_COLOR", quality),
            GetString("SI_ITEMDISPLAYQUALITY", quality))
        CHAT_ROUTER:AddSystemMessage(GetItemQualityColor(quality):Colorize(text))
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EM:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- one profile per server, separate for every account (ZO_SavedVars adds GetDisplayName())
    sv = ZO_SavedVars:NewAccountWide("ColorblindItemQuality_Saved", 1, nil, DEFAULTS, GetWorldName())
    -- up to 0.3.0 the setting was called listMode; its default (number) is replaced by the new default
    if sv.listMode then
        if sv.listMode ~= MODE_NUMBER then
            sv.listStyle = sv.listMode
        end
        sv.listMode = nil
    end

    HookColors()
    UpdateCachedColors()
    HookTooltips()
    HookComparisonTooltips()
    CreateSettings()
    -- after all addons are loaded, so that the mark is added after changes by other addons
    EM:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        EM:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
        StartListHooks()
    end)
    SLASH_COMMANDS["/itemquality"] = PrintColors
end

EM:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
