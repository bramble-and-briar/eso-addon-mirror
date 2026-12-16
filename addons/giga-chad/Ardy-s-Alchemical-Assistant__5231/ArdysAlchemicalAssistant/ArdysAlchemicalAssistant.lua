-- Ardy's Alchemical Assistant
-- Effect finder for the alchemy station: pick up to 3 effects on the left and
-- every reagent without them is grayed out on the right.

local AA = ArdysAlchemicalAssistant

AA.name = "ArdysAlchemicalAssistant"
AA.version = "1.0.1"

local MAX_SELECTED = 3
local EFFECT_ROW_HEIGHT = 21
local EFFECT_HEADER_HEIGHT = 22
local REAGENT_ROW_HEIGHT = 80
local REAGENT_ROW_GAP = 4
local SOLVENT_ROW_PITCH = 37
local SOLVENT_HEADER_HEIGHT = 22
local SOLVENT_SECTION_GAP = 8
local PLACEHOLDER_ICON = "/esoui/art/icons/icon_missing.dds"
local REFRESH_UPDATE_NAME = "ArdysAlchemicalAssistantRefresh"
local WATCHED_BAGS = { BAG_BACKPACK, BAG_VIRTUAL }  -- the bags an alchemy station uses
local HARD_MAX_CRAFTS = 999

-- Colors (r, g, b)
local POSITIVE_COLOR = { 0.24, 0.55, 0.28 }  -- soft green
local NEGATIVE_COLOR = { 0.60, 0.22, 0.22 }  -- soft red
local NEUTRAL_COLOR  = { 0.30, 0.30, 0.30 }
local MULTI_COLOR    = { 0.95, 0.93, 0.86 }  -- frame for reagents with 2+ selected effects
local NONE_OWNED_COLOR = { 1.00, 0.20, 0.20 }  -- bright red "Owned: 0"
local POTION_COLOR   = { 0.45, 0.75, 1.00 }
local BUFF_TITLE_COLOR   = { 0.45, 0.85, 0.45 }
local DEBUFF_TITLE_COLOR = { 0.95, 0.40, 0.40 }
local POISON_COLOR   = { 0.55, 0.90, 0.35 }
-- One soft highlight for every selected effect
local SELECTED_COLOR = { 0.85, 0.82, 0.72 }
local SLOT_COLORS = { SELECTED_COLOR, SELECTED_COLOR, SELECTED_COLOR }

local DEFAULT_HINT = "Click up to 3 effects. Click a solvent or reagent to put it in (or take it out of) the station."

local defaults = {
    enabled = true,        -- open automatically at alchemy stations
    ownedOnly = false,     -- hide reagents you have none of
    matchAll = false,      -- false = gray out reagents with none of the effects; true = with not all of them
    scale = 1,
    left = nil,
    top = nil,
    cache = {},            -- [lowercase name] = { id = itemId, icon = texture } learned from your bags
}

AA.selectedSlots = {}  -- [1..3] = effect key
AA.flashUntil = 0
AA.litCount = 0
AA.effectRows = {}
AA.reagentRows = {}
AA.solventRows = {}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function SetBackdrop(backdrop, center, centerAlpha, edge, edgeAlpha)
    backdrop:SetCenterColor(center[1], center[2], center[3], centerAlpha)
    if edge then
        backdrop:SetEdgeColor(edge[1], edge[2], edge[3], edgeAlpha or 1)
    else
        backdrop:SetEdgeColor(0, 0, 0, 0)
    end
end

local function NormalizeName(name)
    if not name or name == "" then return nil end
    return zo_strlower(zo_strformat("<<1>>", name))
end

local function ItemLinkFromId(itemId)
    return string.format("|H1:item:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId)
end

local function ColorHex(c)
    return string.format("%02X%02X%02X", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end

local function Print(text)
    d("|c9B30FFArdy's Alchemical Assistant|r: " .. text)
end

---------------------------------------------------------------------------
-- Data setup
---------------------------------------------------------------------------
function AA:BuildLookups()
    self.effectByKey = {}
    self.effectByName = {}
    for index, effect in ipairs(self.EFFECTS) do
        effect.index = index
        self.effectByKey[effect.key] = effect
        self.effectByName[zo_strlower(effect.name)] = effect
    end

    self.reagentByName = {}
    for _, reagent in ipairs(self.REAGENTS) do
        reagent.normName = zo_strlower(reagent.name)
        reagent.count = 0
        reagent.matches = 0
        self.reagentByName[reagent.normName] = reagent
    end

    self.solventByName = {}
    for _, solvent in ipairs(self.SOLVENTS) do
        solvent.normName = zo_strlower(solvent.name)
        solvent.count = 0
        solvent.isSolvent = true
        self.solventByName[solvent.normName] = solvent
    end
end

-- Finds an icon (and an item link for the tooltip) for reagents you don't own.
function AA:ResolveIcons()
    for _, list in ipairs({ self.REAGENTS, self.SOLVENTS }) do
        self:ResolveIconsFor(list)
    end
end

function AA:ResolveIconsFor(list)
    for _, reagent in ipairs(list) do
        if not reagent.link then
            local cached = self.sv.cache[reagent.normName]
            local candidates = {}
            if cached and cached.id then candidates[#candidates + 1] = cached.id end
            if reagent.id then candidates[#candidates + 1] = reagent.id end

            for _, itemId in ipairs(candidates) do
                local link = ItemLinkFromId(itemId)
                if NormalizeName(GetItemLinkName(link)) == reagent.normName then
                    reagent.link = link
                    reagent.icon = reagent.icon or GetItemLinkIcon(link)
                    break
                end
            end

            if not reagent.icon and cached and cached.icon then
                reagent.icon = cached.icon
            end
        end
    end
end

-- A reagent the static list doesn't know (added in a future update).
-- Its effects come from whatever traits you've already discovered.
function AA:AddUnlistedReagent(bagId, slotIndex, normName)
    local link = GetItemLink(bagId, slotIndex)
    local effects = {}
    for traitIndex = 1, 4 do
        local key = false
        local _, traitName = GetItemLinkReagentTraitInfo(link, traitIndex)
        if traitName ~= "" then
            local effect = self.effectByName[zo_strlower(zo_strformat("<<1>>", traitName))]
            if effect then key = effect.key end
        end
        effects[traitIndex] = key
    end

    local reagent = {
        name = zo_strformat("<<1>>", GetItemName(bagId, slotIndex)),
        normName = normName,
        effects = effects,
        count = 0,
        matches = 0,
        link = link,
        unlisted = true,
    }
    table.insert(self.REAGENTS, reagent)
    self.reagentByName[normName] = reagent
    return reagent
end

---------------------------------------------------------------------------
-- Inventory (backpack + craft bag, the bags an alchemy station can use)
---------------------------------------------------------------------------
function AA:ScanInventory()
    for _, list in ipairs({ self.REAGENTS, self.SOLVENTS }) do
        for _, item in ipairs(list) do
            item.count = 0
            item.bagId = nil
            item.slotIndex = nil
        end
    end

    local function Consider(bagId, slotIndex)
        local itemType = GetItemType(bagId, slotIndex)
        local isReagent = itemType == ITEMTYPE_REAGENT
        if not (isReagent or itemType == ITEMTYPE_POTION_BASE or itemType == ITEMTYPE_POISON_BASE) then return end
        local normName = NormalizeName(GetItemName(bagId, slotIndex))
        if not normName then return end

        local reagent
        if isReagent then
            reagent = self.reagentByName[normName] or self:AddUnlistedReagent(bagId, slotIndex, normName)
        else
            reagent = self.solventByName[normName]
            if not reagent then return end
        end
        local stackCount = GetSlotStackSize(bagId, slotIndex)
        reagent.count = reagent.count + stackCount
        if not reagent.bagId then
            reagent.bagId = bagId
            reagent.slotIndex = slotIndex
        end

        if not reagent.learned then
            local icon = GetItemInfo(bagId, slotIndex)
            if icon and icon ~= "" then reagent.icon = icon end
            reagent.link = GetItemLink(bagId, slotIndex)
            self.sv.cache[normName] = { id = GetItemId(bagId, slotIndex), icon = reagent.icon }
            reagent.learned = true
        end
    end

    for slotIndex = 0, GetBagSize(BAG_BACKPACK) - 1 do
        Consider(BAG_BACKPACK, slotIndex)
    end

    local slotIndex = GetNextVirtualBagSlotId(nil)
    while slotIndex do
        Consider(BAG_VIRTUAL, slotIndex)
        slotIndex = GetNextVirtualBagSlotId(slotIndex)
    end
end

function AA:QueueRefresh()
    EVENT_MANAGER:UnregisterForUpdate(REFRESH_UPDATE_NAME)
    EVENT_MANAGER:RegisterForUpdate(REFRESH_UPDATE_NAME, 200, function()
        EVENT_MANAGER:UnregisterForUpdate(REFRESH_UPDATE_NAME)
        if self.window and not self.window:IsHidden() then
            self:ScanInventory()
            self:Refresh()
        end
    end)
end

---------------------------------------------------------------------------
-- Selection
---------------------------------------------------------------------------
function AA:GetSelectedSlotMap()
    local slotOf, count = {}, 0
    for slot = 1, MAX_SELECTED do
        local key = self.selectedSlots[slot]
        if key then
            slotOf[key] = slot
            count = count + 1
        end
    end
    return slotOf, count
end

function AA:ToggleEffect(key)
    for slot = 1, MAX_SELECTED do
        if self.selectedSlots[slot] == key then
            self.selectedSlots[slot] = nil
            PlaySound(SOUNDS.DEFAULT_CLICK)
            self:Refresh(true)
            return
        end
    end
    for slot = 1, MAX_SELECTED do
        if not self.selectedSlots[slot] then
            self.selectedSlots[slot] = key
            PlaySound(SOUNDS.DEFAULT_CLICK)
            self:Refresh(true)
            return
        end
    end
    PlaySound(SOUNDS.NEGATIVE_CLICK)
    self:FlashHint("You can pick up to 3 effects. Click a highlighted effect to clear it.")
end

function AA:ClearSelection()
    for slot = 1, MAX_SELECTED do self.selectedSlots[slot] = nil end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    self:Refresh(true)
end

---------------------------------------------------------------------------
-- Putting reagents into the station
---------------------------------------------------------------------------
function AA:ToggleReagentInStation(reagent)
    if reagent.count <= 0 or not reagent.bagId then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        self:FlashHint(string.format("You don't have any %s.", reagent.name))
        return
    end
    if not SCENE_MANAGER:IsShowing("alchemy") then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        self:FlashHint("Open an alchemy station to add reagents.")
        return
    end

    local bagId, slotIndex = reagent.bagId, reagent.slotIndex
    if ALCHEMY:IsItemAlreadySlottedToCraft(bagId, slotIndex) then
        ALCHEMY:RemoveItemFromCraft(bagId, slotIndex)
    else
        ALCHEMY:AddItemToCraft(bagId, slotIndex)
    end
end

---------------------------------------------------------------------------
-- Craft multiple: type a quantity instead of clicking the spinner
---------------------------------------------------------------------------
-- Most potions/poisons the slotted solvent and reagents allow, as the game
-- itself works it out (materials, bag space, and only 1 until you know the
-- result), capped at 999.
function AA:GetCraftMax()
    if not SCENE_MANAGER:IsShowing("alchemy") then return 0 end
    return zo_min(ALCHEMY:GetMultiCraftMaxIterations(), HARD_MAX_CRAFTS)
end

-- Clamp the typed quantity to 1..max. While typing, only the top is enforced
-- so the field can be cleared and retyped; "final" also fixes an empty field.
function AA:ClampQuantity(final)
    local edit = self.quantityEdit
    local text = edit:GetText()
    local digits = text:gsub("%D", "")
    local value = tonumber(digits)
    local top = zo_max(self.craftMax, 1)

    if value and value > top then
        value = top
    elseif final and (not value or value < 1) then
        value = 1
    end

    local newText = value and tostring(value) or digits
    if newText ~= text then
        self.settingQuantity = true
        edit:SetText(newText)
        self.settingQuantity = false
    end
end

function AA:UpdateCraftBox()
    local max = self:GetCraftMax()
    self.craftMax = max
    self:ClampQuantity(not self.quantityEdit:HasFocus())

    if max == 0 then
        self.craftMaxLabel:SetText(string.format("|c%sof 0|r", ColorHex(NONE_OWNED_COLOR)))
    elseif max == 1 and ALCHEMY:IsCraftable() and GetMaxIterationsPossibleForAlchemyItem(ALCHEMY:GetAllCraftingBagAndSlots()) > 1 then
        -- The game allows only 1 until you've learned what this combination makes
        self.craftMaxLabel:SetText("of 1 (new result)")
    else
        self.craftMaxLabel:SetText(string.format("of %d", max))
    end

    local busy = ZO_CraftingUtils_IsPerformingCraftProcess()
    self.craftButton:SetEnabled(max >= 1 and not busy)
    self.maxButton:SetEnabled(max > 1 and not busy)
end

function AA:CreateMultiple()
    self:ClampQuantity(true)
    self.quantityEdit:LoseFocus()

    local enabled, errorString = ALCHEMY:ShouldCraftButtonBeEnabled()
    if not enabled then
        PlaySound(SOUNDS.NEGATIVE_CLICK)
        if errorString then self:FlashHint(errorString) end
        return
    end
    -- Same path as the station's own Create button, including its confirmation for more than 1
    ZO_KeyboardCraftingUtils_RequestCraftingCreate(ALCHEMY, tonumber(self.quantityEdit:GetText()))
end

function AA:SetupCraftBox()
    local craft = self.window:GetNamedChild("Craft")
    self.quantityEdit = craft:GetNamedChild("BoxEdit")
    self.craftMaxLabel = craft:GetNamedChild("Max")
    self.craftButton = craft:GetNamedChild("Create")
    self.maxButton = craft:GetNamedChild("MaxButton")
    self.craftMax = 0

    craft:GetNamedChild("QuantityLabel"):SetColor(0.92, 0.92, 0.92, 1)
    self.craftMaxLabel:SetColor(0.8, 0.8, 0.8, 1)
    self.quantityEdit:SetText("1")
    self.craftButton:SetText("Create")
    self.maxButton:SetText("Max")

    self.quantityEdit:SetHandler("OnTextChanged", function()
        if not self.settingQuantity then self:ClampQuantity(false) end
    end)
    self.quantityEdit:SetHandler("OnEnter", function(edit) edit:LoseFocus() end)
    self.quantityEdit:SetHandler("OnEscape", function(edit) edit:LoseFocus() end)
    self.quantityEdit:SetHandler("OnFocusLost", function() self:ClampQuantity(true) end)

    self.maxButton:SetHandler("OnClicked", function()
        self.quantityEdit:SetText(tostring(zo_max(self.craftMax, 1)))
    end)
    self.craftButton:SetHandler("OnClicked", function() self:CreateMultiple() end)

    -- The station recalculates its own maximum whenever slots, inventory or a craft change
    ZO_PostHook(ALCHEMY, "UpdateMultiCraft", function()
        if not self.window:IsHidden() then self:UpdateCraftBox() end
    end)
end

---------------------------------------------------------------------------
-- Hint line
---------------------------------------------------------------------------
function AA:FlashHint(text)
    self.flashUntil = GetFrameTimeMilliseconds() + 2500
    self.hintLabel:SetColor(1, 0.45, 0.45, 1)
    self.hintLabel:SetText(text)
    zo_callLater(function()
        if GetFrameTimeMilliseconds() >= self.flashUntil then
            self:UpdateHint()
        end
    end, 2600)
end

function AA:UpdateHint()
    if GetFrameTimeMilliseconds() < self.flashUntil then return end
    self.hintLabel:SetColor(0.8, 0.8, 0.8, 1)

    local names = {}
    for slot = 1, MAX_SELECTED do
        local key = self.selectedSlots[slot]
        if key then
            local c = SLOT_COLORS[slot]
            local hex = ColorHex(c)
            names[#names + 1] = string.format("|c%s%s|r", hex, self.effectByKey[key].name)
        end
    end

    if #names == 0 then
        self.hintLabel:SetText(DEFAULT_HINT)
    else
        local word = self.sv.matchAll and "all of" or "any of"
        self.hintLabel:SetText(string.format("%d reagent(s) with %s: %s",
            self.litCount, word, table.concat(names, ", ")))
    end
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
function AA:ShowItemTooltip(row)
    local reagent = row.reagent or row.solvent
    if not reagent then return end
    InitializeTooltip(ItemTooltip, row, LEFT, 8, 0, RIGHT)
    if reagent.bagId then
        ItemTooltip:SetBagItem(reagent.bagId, reagent.slotIndex)
    elseif reagent.link then
        ItemTooltip:SetLink(reagent.link)
    else
        ClearTooltip(ItemTooltip)
    end
end

---------------------------------------------------------------------------
-- Row creation
---------------------------------------------------------------------------
function AA:CreateEffectRow(index, effect)
    local row = CreateControlFromVirtual("ArdysAlchemicalAssistantEffect" .. index, self.effectsPane, "ArdysAlchemicalAssistant_EffectRow")
    row.bg = row:GetNamedChild("BG")
    row.stripe = row:GetNamedChild("Stripe")
    row.nameLabel = row:GetNamedChild("Name")
    row.countLabel = row:GetNamedChild("Count")
    row.effect = effect
    row.nameLabel:SetText(effect.name)
    row.countLabel:SetColor(0.75, 0.75, 0.75, 1)
    row:SetAnchor(TOPLEFT, self.effectsPane, TOPLEFT, 0, EFFECT_HEADER_HEIGHT + (index - 1) * EFFECT_ROW_HEIGHT)

    row:SetHandler("OnMouseUp", function(control, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            self:ToggleEffect(control.effect.key)
        end
    end)
    row:SetHandler("OnMouseEnter", function(control)
        control.hovered = true
        self:StyleEffectRow(control)
    end)
    row:SetHandler("OnMouseExit", function(control)
        control.hovered = false
        self:StyleEffectRow(control)
    end)
    return row
end

function AA:GetReagentRow(index)
    local row = self.reagentRows[index]
    if row then return row end

    row = CreateControlFromVirtual("ArdysAlchemicalAssistantReagent" .. index, self.reagentsScrollChild, "ArdysAlchemicalAssistant_ReagentRow")
    row.bg = row:GetNamedChild("BG")
    row.icon = row:GetNamedChild("Icon")
    row.nameLabel = row:GetNamedChild("Name")
    row.countLabel = row:GetNamedChild("Count")
    row.badge = row:GetNamedChild("Badge")
    row.chips = {}
    for chipIndex = 1, 4 do
        local chip = row:GetNamedChild("Chip" .. chipIndex)
        chip.bg = chip:GetNamedChild("BG")
        chip.text = chip:GetNamedChild("Text")
        row.chips[chipIndex] = chip
    end

    row:SetHandler("OnMouseUp", function(control, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT and control.reagent then
            self:ToggleReagentInStation(control.reagent)
        end
    end)
    row:SetHandler("OnMouseEnter", function(control) self:ShowItemTooltip(control) end)
    row:SetHandler("OnMouseExit", function() ClearTooltip(ItemTooltip) end)

    self.reagentRows[index] = row
    return row
end

function AA:CreateSolventRows()
    local potionIndex, poisonIndex = 0, 0
    local poisonTop = SOLVENT_HEADER_HEIGHT + 9 * SOLVENT_ROW_PITCH + SOLVENT_SECTION_GAP

    local effectsHeader = self.effectsPane:GetNamedChild("Header")
    effectsHeader:SetText(string.format("|c%sBuffs|r / |c%sDebuffs|r", ColorHex(BUFF_TITLE_COLOR), ColorHex(DEBUFF_TITLE_COLOR)))
    self.window:GetNamedChild("ReagentsHeader"):SetColor(0.92, 0.92, 0.92, 1)

    self.solventsPane:GetNamedChild("PotionHeader"):SetColor(POTION_COLOR[1], POTION_COLOR[2], POTION_COLOR[3], 1)
    local poisonHeader = self.solventsPane:GetNamedChild("PoisonHeader")
    poisonHeader:SetColor(POISON_COLOR[1], POISON_COLOR[2], POISON_COLOR[3], 1)
    poisonHeader:ClearAnchors()
    poisonHeader:SetAnchor(TOPLEFT, self.solventsPane, TOPLEFT, 2, poisonTop)

    for index, solvent in ipairs(self.SOLVENTS) do
        local row = CreateControlFromVirtual("ArdysAlchemicalAssistantSolvent" .. index, self.solventsPane, "ArdysAlchemicalAssistant_SolventRow")
        row.bg = row:GetNamedChild("BG")
        row.icon = row:GetNamedChild("Icon")
        row.nameLabel = row:GetNamedChild("Name")
        row.detailLabel = row:GetNamedChild("Detail")
        row.solvent = solvent
        row.nameLabel:SetText(solvent.name)

        local top
        if solvent.kind == "poison" then
            top = poisonTop + SOLVENT_HEADER_HEIGHT + poisonIndex * SOLVENT_ROW_PITCH
            poisonIndex = poisonIndex + 1
        else
            top = SOLVENT_HEADER_HEIGHT + potionIndex * SOLVENT_ROW_PITCH
            potionIndex = potionIndex + 1
        end
        row:SetAnchor(TOPLEFT, self.solventsPane, TOPLEFT, 0, top)

        row:SetHandler("OnMouseUp", function(control, button, upInside)
            if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                self:ToggleReagentInStation(control.solvent)
            end
        end)
        row:SetHandler("OnMouseEnter", function(control)
            control.hovered = true
            self:StyleSolventRow(control)
            self:ShowItemTooltip(control)
        end)
        row:SetHandler("OnMouseExit", function(control)
            control.hovered = false
            self:StyleSolventRow(control)
            ClearTooltip(ItemTooltip)
        end)

        self.solventRows[index] = row
    end
end

---------------------------------------------------------------------------
-- Styling
---------------------------------------------------------------------------
function AA:StyleSolventRow(row)
    local solvent = row.solvent
    local kindColor = solvent.kind == "poison" and POISON_COLOR or POTION_COLOR
    local owned = solvent.count > 0
    local hidden = self.sv.ownedOnly and not owned

    row:SetHidden(hidden)
    row.icon:SetTexture(solvent.icon or PLACEHOLDER_ICON)
    row.icon:SetDesaturation(owned and 0 or 0.4)
    row.nameLabel:SetColor(0.92, 0.92, 0.92, 1)

    local countHex = owned and "CCCCCC" or ColorHex(NONE_OWNED_COLOR)
    row.detailLabel:SetText(string.format("|cAAAAAA%s|r   |c%sOwned: %d|r", solvent.level, countHex, solvent.count))

    SetBackdrop(row.bg, { 0.06, 0.06, 0.06 }, row.hovered and 0.95 or 0.7, kindColor, row.hovered and 0.9 or 0.35)
end

function AA:StyleEffectRow(row)
    local effect = row.effect
    local slotOf = self:GetSelectedSlotMap()
    local slot = slotOf[effect.key]
    local base = effect.positive and POSITIVE_COLOR or NEGATIVE_COLOR

    if slot then
        local c = SLOT_COLORS[slot]
        SetBackdrop(row.bg, base, 0.9, c, 1)
        row.stripe:SetColor(c[1], c[2], c[3], 1)
        row.stripe:SetHidden(false)
        row.nameLabel:SetColor(1, 1, 1, 1)
    else
        SetBackdrop(row.bg, base, row.hovered and 0.6 or 0.35, nil)
        row.stripe:SetHidden(true)
        row.nameLabel:SetColor(0.9, 0.9, 0.9, 1)
    end
end

function AA:StyleReagentRow(row, reagent, slotOf, hasSelection, lit, selectedCount)
    row.reagent = reagent
    row.icon:SetTexture(reagent.icon or PLACEHOLDER_ICON)
    row.nameLabel:SetText(reagent.name)

    row.countLabel:SetText(string.format("Owned: %d", reagent.count))
    if reagent.count > 0 then
        row.countLabel:SetColor(0.8, 0.8, 0.8, 1)
    else
        row.countLabel:SetColor(NONE_OWNED_COLOR[1], NONE_OWNED_COLOR[2], NONE_OWNED_COLOR[3], 1)
    end

    -- The four effect chips; selected effects light up in their slot color
    local matchedSlot
    for chipIndex = 1, 4 do
        local chip = row.chips[chipIndex]
        local key = reagent.effects[chipIndex]
        local effect = key and self.effectByKey[key]
        if effect then
            chip.text:SetText(effect.name)
            local slot = slotOf[key]
            if slot then
                local c = SLOT_COLORS[slot]
                SetBackdrop(chip.bg, c, 0.35, c, 0.9)
                chip.text:SetColor(1, 1, 1, 1)
                matchedSlot = slot
            else
                SetBackdrop(chip.bg, effect.positive and POSITIVE_COLOR or NEGATIVE_COLOR, 0.3, nil)
                chip.text:SetColor(0.85, 0.85, 0.85, 1)
            end
        else
            chip.text:SetText("?")
            SetBackdrop(chip.bg, NEUTRAL_COLOR, 0.3, nil)
            chip.text:SetColor(0.7, 0.7, 0.7, 1)
        end
    end

    -- Row frame: one match = that effect's color, two or more = bright frame + badge
    if hasSelection and reagent.matches >= 2 then
        SetBackdrop(row.bg, { 0.18, 0.15, 0.06 }, 0.92, MULTI_COLOR, 1)
        row.badge:SetText(string.format("%d of %d", reagent.matches, selectedCount))
        row.badge:SetColor(MULTI_COLOR[1], MULTI_COLOR[2], MULTI_COLOR[3], 1)
        row.badge:SetHidden(false)
    elseif hasSelection and reagent.matches == 1 then
        SetBackdrop(row.bg, { 0.08, 0.08, 0.08 }, 0.88, SLOT_COLORS[matchedSlot], 0.45)
        row.badge:SetHidden(true)
    else
        SetBackdrop(row.bg, { 0, 0, 0 }, 0.55, nil)
        row.badge:SetHidden(true)
    end

    if lit then
        row:SetAlpha(1)
        row.icon:SetDesaturation(reagent.count > 0 and 0 or 0.4)
    else
        row:SetAlpha(0.28)
        row.icon:SetDesaturation(1)
    end
end

function AA:UpdateButtons()
    self.ownedButton:SetText(self.sv.ownedOnly and "Show all" or "Owned only")
    self.modeButton:SetText(self.sv.matchAll and "Match: all" or "Match: any")
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
function AA:Refresh(scrollToTop)
    if not self.window then return end
    local slotOf, selectedCount = self:GetSelectedSlotMap()
    local hasSelection = selectedCount > 0
    local matchAll = self.sv.matchAll

    -- Left list: colors, selection and how many of your reagent types carry each effect
    local ownedPerEffect = {}
    for _, reagent in ipairs(self.REAGENTS) do
        if reagent.count > 0 then
            for _, key in ipairs(reagent.effects) do
                if key then ownedPerEffect[key] = (ownedPerEffect[key] or 0) + 1 end
            end
        end
    end
    for _, row in ipairs(self.effectRows) do
        self:StyleEffectRow(row)
        local owned = ownedPerEffect[row.effect.key] or 0
        row.countLabel:SetText(owned > 0 and tostring(owned) or "")
    end

    -- Middle column
    for _, row in ipairs(self.solventRows) do
        self:StyleSolventRow(row)
    end

    -- Right list
    local function IsLit(reagent)
        if not hasSelection then return true end
        if matchAll then return reagent.matches == selectedCount end
        return reagent.matches > 0
    end

    local entries, litCount = {}, 0
    for _, reagent in ipairs(self.REAGENTS) do
        local matches = 0
        for _, key in ipairs(reagent.effects) do
            if key and slotOf[key] then matches = matches + 1 end
        end
        reagent.matches = matches
        reagent.lit = IsLit(reagent)
        if not (self.sv.ownedOnly and reagent.count == 0) then
            entries[#entries + 1] = reagent
            if hasSelection and reagent.lit then litCount = litCount + 1 end
        end
    end
    self.litCount = litCount

    -- Matching reagents float to the top: most matches first, then ones you own
    table.sort(entries, function(a, b)
        if hasSelection then
            if a.lit ~= b.lit then return a.lit end
            if a.matches ~= b.matches then return a.matches > b.matches end
            local aOwned, bOwned = a.count > 0, b.count > 0
            if aOwned ~= bOwned then return aOwned end
        end
        return a.name < b.name
    end)

    for index, reagent in ipairs(entries) do
        local row = self:GetReagentRow(index)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, self.reagentsScrollChild, TOPLEFT, 0, (index - 1) * (REAGENT_ROW_HEIGHT + REAGENT_ROW_GAP))
        row:SetHidden(false)
        self:StyleReagentRow(row, reagent, slotOf, hasSelection, reagent.lit, selectedCount)
    end
    for index = #entries + 1, #self.reagentRows do
        local row = self.reagentRows[index]
        row.reagent = nil
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, self.reagentsScrollChild, TOPLEFT, 0, 0)
        row:SetHidden(true)
    end

    if scrollToTop then
        ZO_Scroll_ResetToTop(self.reagentsContainer)
    end

    self:UpdateButtons()
    self:UpdateHint()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
function AA:CreateUI()
    local window = ArdysAlchemicalAssistantWindow
    self.window = window
    self.hintLabel = window:GetNamedChild("Hint")
    self.effectsPane = window:GetNamedChild("Effects")
    self.solventsPane = window:GetNamedChild("Solvents")
    self.reagentsContainer = window:GetNamedChild("Reagents")
    self.reagentsScrollChild = GetControl(self.reagentsContainer, "ScrollChild")

    window:GetNamedChild("Title"):SetColor(0x9B / 255, 0x30 / 255, 0xFF / 255, 1)
    local versionLabel = window:GetNamedChild("Version")
    versionLabel:SetText("v" .. self.version)
    versionLabel:SetColor(1, 1, 1, 1)

    window:GetNamedChild("Close"):SetHandler("OnClicked", function() self:Hide() end)

    local clearButton = window:GetNamedChild("Clear")
    clearButton:SetText("Clear")
    clearButton:SetHandler("OnClicked", function() self:ClearSelection() end)

    self.modeButton = window:GetNamedChild("Mode")
    self.modeButton:SetHandler("OnClicked", function()
        self.sv.matchAll = not self.sv.matchAll
        PlaySound(SOUNDS.DEFAULT_CLICK)
        self:Refresh(true)
    end)

    self.ownedButton = window:GetNamedChild("Owned")
    self.ownedButton:SetHandler("OnClicked", function()
        self.sv.ownedOnly = not self.sv.ownedOnly
        PlaySound(SOUNDS.DEFAULT_CLICK)
        self:Refresh(true)
    end)

    for index, effect in ipairs(self.EFFECTS) do
        self.effectRows[index] = self:CreateEffectRow(index, effect)
    end
    self:CreateSolventRows()
    self:SetupCraftBox()

    self:ApplyPosition()
end

function AA:ApplyPosition()
    self.window:SetScale(self.sv.scale)
    if self.sv.left and self.sv.top then
        self.window:ClearAnchors()
        self.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.sv.left, self.sv.top)
    end
end

function AA:SavePosition()
    if not self.window then return end
    self.sv.left = self.window:GetLeft()
    self.sv.top = self.window:GetTop()
end

function AA:Show()
    if not self.iconsResolved then
        self:ResolveIcons()
        self.iconsResolved = true
    end
    self:ScanInventory()
    self:Refresh(true)
    self:UpdateCraftBox()
    self.window:SetHidden(false)
    EVENT_MANAGER:RegisterForEvent(self.name .. "CraftStarted", EVENT_CRAFT_STARTED, function() self:UpdateCraftBox() end)
    EVENT_MANAGER:RegisterForEvent(self.name .. "CraftCompleted", EVENT_CRAFT_COMPLETED, function() self:UpdateCraftBox() end)
    for _, bagId in ipairs(WATCHED_BAGS) do
        local namespace = self.name .. "Inventory" .. bagId
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function() self:QueueRefresh() end)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            REGISTER_FILTER_BAG_ID, bagId,
            REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    end
end

function AA:Hide()
    if not self.window then return end
    self.window:SetHidden(true)
    ClearTooltip(ItemTooltip)
    for _, bagId in ipairs(WATCHED_BAGS) do
        EVENT_MANAGER:UnregisterForEvent(self.name .. "Inventory" .. bagId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
    EVENT_MANAGER:UnregisterForEvent(self.name .. "CraftStarted", EVENT_CRAFT_STARTED)
    EVENT_MANAGER:UnregisterForEvent(self.name .. "CraftCompleted", EVENT_CRAFT_COMPLETED)
    EVENT_MANAGER:UnregisterForUpdate(REFRESH_UPDATE_NAME)
end

---------------------------------------------------------------------------
-- Opening with the alchemy station
---------------------------------------------------------------------------
function AA:HookStation()
    -- Keyboard alchemy scene (the gamepad UI uses a different scene)
    SCENE_MANAGER:GetScene("alchemy"):RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            if self.sv.enabled then self:Show() end
        elseif newState == SCENE_HIDDEN then
            self:Hide()
        end
    end)
end

---------------------------------------------------------------------------
-- /alch check: compare Data.lua with the game's own item data
---------------------------------------------------------------------------
function AA:RunCheck()
    self:ResolveIcons()
    self:ScanInventory()

    local problems, unverified, traitsChecked = {}, 0, 0

    -- Item ids: owned items are compared with the real id, the rest with the name the id points to
    for _, list in ipairs({ self.REAGENTS, self.SOLVENTS }) do
        for _, item in ipairs(list) do
            if not item.unlisted then
                if item.count > 0 then
                    local gameId = GetItemId(item.bagId, item.slotIndex)
                    if item.id and gameId ~= item.id then
                        problems[#problems + 1] = string.format("%s: Data.lua has id %d, the game uses %d (icon fixed automatically)", item.name, item.id, gameId)
                    end
                elseif not item.link then
                    unverified = unverified + 1
                end
            end
        end
    end

    for _, reagent in ipairs(self.REAGENTS) do
        if reagent.unlisted then
            problems[#problems + 1] = reagent.name .. ": in your bags but missing from Data.lua (shown using its known traits)"
        elseif reagent.link then
            for traitIndex = 1, 4 do
                local _, traitName = GetItemLinkReagentTraitInfo(reagent.link, traitIndex)
                if traitName ~= "" then
                    traitsChecked = traitsChecked + 1
                    local effect = self.effectByName[zo_strlower(zo_strformat("<<1>>", traitName))]
                    local inTable = false
                    for _, key in ipairs(reagent.effects) do
                        if effect and key == effect.key then inTable = true end
                    end
                    if not inTable then
                        problems[#problems + 1] = string.format("%s: the game lists \"%s\", Data.lua doesn't", reagent.name, zo_strformat("<<1>>", traitName))
                    end
                end
            end
        end
    end

    Print(string.format("Checked %d reagents and %d solvents (%d reagent effects compared with the game).",
        #self.REAGENTS, #self.SOLVENTS, traitsChecked))
    if unverified > 0 then
        Print(string.format("%d item(s) couldn't be looked up by id; they still show, possibly with a placeholder icon until you pick one up.", unverified))
    end
    if #problems == 0 then
        Print("|c66FF66Everything matches.|r")
    else
        for _, problem in ipairs(problems) do Print("|cFF6666" .. problem .. "|r") end
    end
end

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------
function AA:HandleSlash(args)
    local command, value = string.match(zo_strlower(args or ""), "^%s*(%S*)%s*(.-)%s*$")

    if command == "" then
        if self.window:IsHidden() then
            self:Show()
            -- Outside a station, bring up the mouse cursor so the list can be clicked
            if not SCENE_MANAGER:IsShowing("alchemy") then SCENE_MANAGER:SetInUIMode(true) end
        else
            self:Hide()
        end
    elseif command == "on" then
        self.sv.enabled = true
        Print("Opens automatically at alchemy stations.")
    elseif command == "off" then
        self.sv.enabled = false
        Print("Won't open at alchemy stations. Type /alch to open it yourself, /alch on to undo.")
    elseif command == "scale" then
        local scale = tonumber(value)
        if scale and scale >= 0.5 and scale <= 1.5 then
            self.sv.scale = scale
            self:ApplyPosition()
            Print(string.format("Scale set to %.2f.", scale))
        else
            Print("Use a scale from 0.5 to 1.5, for example /alch scale 0.85")
        end
    elseif command == "check" then
        self:RunCheck()
    elseif command == "reset" then
        self.sv.left, self.sv.top, self.sv.scale = nil, nil, 1
        self.window:ClearAnchors()
        self.window:SetAnchor(LEFT, GuiRoot, LEFT, 40, 0)
        self.window:SetScale(1)
        Print("Window position and scale reset.")
    else
        Print("/alch (open/close), /alch on, /alch off, /alch check, /alch scale 0.5-1.5, /alch reset  (/ardysalchemy works too)")
    end
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------
function AA:Initialize()
    -- Account wide (every character shares them), saved separately per server (NA / EU / PTS)
    self.sv = ZO_SavedVars:NewAccountWide("ArdysAlchemicalAssistant_SV", 1, nil, defaults, GetWorldName())

    self:BuildLookups()
    self:CreateUI()
    self:HookStation()

    local function Handler(args) self:HandleSlash(args) end
    SLASH_COMMANDS["/ardysalchemy"] = Handler
    if not SLASH_COMMANDS["/alch"] then  -- leave it alone if another add-on already uses it
        SLASH_COMMANDS["/alch"] = Handler
    end
end

EVENT_MANAGER:RegisterForEvent(AA.name, EVENT_ADD_ON_LOADED, function(_, addOnName)
    if addOnName ~= AA.name then return end
    EVENT_MANAGER:UnregisterForEvent(AA.name, EVENT_ADD_ON_LOADED)
    AA:Initialize()
end)
