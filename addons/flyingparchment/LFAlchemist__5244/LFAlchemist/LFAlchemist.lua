-- BSD Zero Clause License
--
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

local A, lib = LFAlchemist, LibLFCrafting
local NAME, skill = "LFAlchemist", CRAFTING_TYPE_ALCHEMY
local wm = WINDOW_MANAGER
local UI = lib.UI
local Place, Label, Panel, Icon = UI.Place, UI.Label, UI.Panel, UI.Icon
local Button, SetButton = UI.Button, UI.SetButton
local ShowButtonTooltip, ClearButtonTooltip = UI.ShowButtonTooltip, UI.ClearButtonTooltip
local gold, ivory, muted, warning = UI.gold, UI.ivory, UI.muted, UI.warning
local active, idle = UI.active, UI.idle
local HEIGHT = 690
local FILTER_BUTTON_WIDTH = 114
local FAVOURITE_TEXTURE = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local STOCK_ICON_SIZE = 18
local BANK_ICON = zo_iconFormat("EsoUI/Art/Tooltips/icon_bank.dds", STOCK_ICON_SIZE, STOCK_ICON_SIZE)
local BAG_ICON = zo_iconFormat("EsoUI/Art/Tooltips/icon_bag.dds", STOCK_ICON_SIZE, STOCK_ICON_SIZE)
local CP_ICON_SIZE = 14
local CP_ICON = zo_iconFormat(ZO_GetChampionPointsIconSmall(), CP_ICON_SIZE, CP_ICON_SIZE)
local LEVEL_ICON = zo_iconFormat(ZO_GetKeyboardDungeonDifficultyIcon(DUNGEON_DIFFICULTY_NORMAL), STOCK_ICON_SIZE, STOCK_ICON_SIZE)
local inactiveReagent = ZO_ColorDef:New(0.56, 0.55, 0.53)
local transparent = { 0, 0, 0, 0 }

-- stockControls doubles as the identity of a station visit. A pending
-- request can outlive that visit, so never reuse the table on re-entry.
local view, settings, dailyOptions, favourites, excluded
local stockControls, stockKeybinds, useDefaultUI, refreshPending
local removedFragments, removedRecipePanel = {}, false

-- Keep the selected result per tab, separate from the manual reagent
-- picks, the recipe within a result and the set of marked master writs.
local mode, poison, favouritesOnly = "effects", false, false
local filters, picks, selection, chosen = {}, {}, {}, {}
local focus, inventory, recipe, result, plan, review, pending, reviewing
local Refresh, ScheduleRefresh, ChangeMode, PerformAction, SelectRow, ShowAddon

local function AtStation()
    return not IsInGamepadPreferredMode() and ALCHEMY_SCENE:IsShowing()
        and GetCraftingInteractionType() == skill
end

-- Return the edit backdrop and its input. Use a flat backdrop for search
-- fields and the stock frame for numeric input.
local function Edit(parent, x, y, width, defaultText, flat)
    local backdrop

    if flat then
        backdrop = Panel(parent, x, y, width, 30, idle)
    else
        backdrop = Place(wm:CreateControlFromVirtual(nil, parent, "ZO_EditBackdrop"), parent, x, y, width, 30)
    end

    local control = wm:CreateControlFromVirtual(nil, backdrop, "ZO_DefaultEditForBackdrop")

    control:SetDefaultText(defaultText)
    control:SetHandler("OnEscape", function(edit) edit:LoseFocus() end)
    control:SetHandler("OnEnter", function(edit) edit:LoseFocus() end)

    return backdrop, control
end

-- Create a keyboard combo box and return both the control and its model.
-- Ordinary menus share a popup owned by this station.
local function Dropdown(parent, name, x, y, width, height)
    height = height or 28

    local control = Place(wm:CreateControlFromVirtual(NAME .. name, parent, "ZO_ComboBox"), parent, x, y, width, height)
    local combo = ZO_ComboBox_ObjectFromContainer(control)
    local backdrop = Panel(control, 0, 0, width, height, idle)

    control:GetNamedChild("BG"):SetHidden(true)
    combo:SetMouseOverCallbacks(function()
        backdrop:SetCenterColor(unpack(active))
    end, function()
        backdrop:SetCenterColor(unpack(idle))
    end)

    if not view.dropdown then
        -- Keep ordinary menus separate from ESO's shared keyboard popup.
        local popup = wm:CreateControlFromVirtual(NAME .. "DropdownPopup", GuiRoot, "ZO_ComboBoxDropdown_Keyboard_Template")

        popup:GetNamedChild("BG"):SetHidden(true)
        local popupBackdrop = Panel(popup, 0, 0, 0, 0, idle)

        popupBackdrop:ClearAnchors()
        popupBackdrop:SetAnchorFill()
        view.dropdown = popup.object
    end

    combo:SetDropdownObject(view.dropdown)
    combo:SetSortsItems(false)

    return { control = control, combo = combo }
end

-- Rebuild a menu by item ID. Restore its selection quietly so refreshing the
-- inventory never changes the saved choice.
local function Populate(drop, entries, selected, callback)
    local combo = drop.combo

    combo:HideDropdown()
    combo:ClearItems()
    local index = 1

    for i, item in ipairs(entries) do
        if item.id == selected then index = i end

        combo:AddItem(combo:CreateItemEntry(item.label, function() callback(item.id) end))
    end

    if #entries > 0 then combo:SelectItemByIndex(index, true) end
end

-- Zero disables crafting while the player clears or replaces the quantity.
local function Quantity()
    return math.floor(tonumber(view.quantity:GetText()) or 0)
end

local function WriteQuantity(value)
    view.settingQuantity = true
    view.quantity:SetText(tostring(value))
    view.settingQuantity = false
end

local function ClearReview()
    review, reviewing = nil, nil
    view.message:SetText("")
end

-- A target includes matching items in the backpack. Bank stock is shown
-- for reference but doesn't reduce the amount to make.
local function TopUp()
    return (mode == "effects" or mode == "reagents") and settings.quantityUnit == "target"
end

-- Convert through the requested output so switching between items and a
-- backpack target preserves the exact request, even for a partial batch.
local function RequestedItems(r)
    local amount = Quantity()

    if settings.quantityUnit == "batches" then return amount * r.yield end
    if TopUp() then return math.max(0, amount - (r.pack or 0)) end

    return amount
end

local function WriteItems(r, amount)
    if settings.quantityUnit == "batches" then
        WriteQuantity(math.ceil(amount / r.yield))
    elseif TopUp() then
        WriteQuantity(amount + (r.pack or 0))
    else
        WriteQuantity(amount)
    end
end

-- Return the required batches and any surplus. Round manual requests up
-- to reach the requested quantity, even when it isn't a multiple of yield.
local function ManualCount(r)
    if mode == "learn" then return 1, 0 end
    if TopUp() and not r.link then return 0, 0 end

    local amount = RequestedItems(r)
    local batches = math.ceil(amount / r.yield)

    return batches, batches * r.yield - amount
end

local function ChangeUnit(unit)
    if unit == settings.quantityUnit then return end

    local amount = result and Quantity() > 0 and RequestedItems(result)

    view.quantity:LoseFocus()
    ClearReview()
    settings.quantityUnit = unit

    if amount then WriteItems(result, amount) end

    Refresh(false)
end

-- Replace the scroll list entries, optionally resetting the scroll position.
local function ListData(list, entries, reset)
    local data = ZO_ScrollList_GetDataList(list)

    ZO_ClearNumericallyIndexedTable(data)

    for _, entry in ipairs(entries) do
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, entry)
    end

    ZO_ScrollList_Commit(list)

    if reset then
        ZO_ScrollList_ResetToTop(list)
    end
end

local effectIds = {}

for id in pairs(A.traits) do effectIds[#effectIds + 1] = id end

local positive = ZO_ColorDef:New(135 / 255, 220 / 255, 148 / 255)
local negative = ZO_ColorDef:New(1, 133 / 255, 128 / 255)

-- A positive potion trait on a poison can drain the target or help the
-- attacker. It doesn't give the target the potion's benefit.
local function EffectColour(id, isPoison)
    return (isPoison or A.IsBeneficial(id)) and positive or negative
end

local function BeneficialOnly()
    return not poison and settings.hideUnwantedEffects
end

-- Keep a conflicting requirement or exclusion available until it is cleared.
local function EffectVisible(id)
    return filters[id] ~= nil or not BeneficialOnly() or A.IsBeneficial(id)
end

-- Keep each group alphabetical and omit effects marked in the opposite menu.
local function EffectOptions(combo)
    local options = {}

    local function Append(value)
        for _, id in ipairs(effectIds) do
            if filters[id] == value then
                options[#options + 1] = { id = id, name = A.EffectName(id, poison), search = A.effectSearch[id] }
            end
        end
    end

    Append(combo == view.requireEffect.combo)
    Append(nil)

    return options
end

-- Return the glyph and colours for one effect in a search menu.
local function EffectMark(id)
    local value = filters[id]
    local colour = EffectColour(id, poison)

    if value == nil then return "", ivory, colour end

    return value and "+" or "−", value and gold or warning, colour
end

-- Take a snapshot on open so marking a row doesn't re-sort the menu.
local function CreateSearchDropdown(config)
    local prefix = NAME .. config.prefix
    local popup = wm:CreateTopLevelWindow(prefix .. "Dropdown")

    popup:SetHidden(true)
    popup:SetMouseEnabled(true)
    popup:SetClampedToScreen(true)
    popup:SetDrawTier(DT_HIGH)
    popup:SetDrawLevel(ZO_HIGH_TIER_KEYBOARD_COMBO_BOX_DROPDOWN)
    local width, height = 444, 28
    local bg = Panel(popup, 0, 0, width, 0, idle)

    bg:ClearAnchors()
    bg:SetAnchorFill(popup)
    local search = Panel(popup, 6, 6, width - 12, 32, { 0.069, 0.062, 0.055, 1 })

    Icon(search, 5, 5, 22, "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds")
    local input = Place(wm:CreateControl(nil, search, CT_CONTROL), search, 24, 0, width - 68, 32)
    local edit = wm:CreateControlFromVirtual(prefix .. "Search", input, "ZO_DefaultEditForBackdrop")

    edit:SetDefaultText("Search " .. config.noun)
    edit:SetMaxInputChars(100)
    local clear = Button(popup, width - 37, 7, 30, 30, "×", function()
        edit:SetText("")
        edit:TakeFocus()
    end)

    local empty = Label(popup, 14, 42, width - 28, height, "No matching " .. config.noun, nil, muted)
    local list = Place(wm:CreateControlFromVirtual(prefix .. "Results", popup, "ZO_ScrollList"),
        popup, 6, 42, width - 12, height)
    local dropdown = { control = popup, scrollControl = list }
    local options, matches, cursor, Filter

    local function Choose(match)
        local combo = dropdown.owner

        if not combo or not match then return end

        -- Keep the scroll position unless clearing a mark hides its row.
        cursor = match
        config.toggle(match, combo)

        if config.visible and not config.visible(match.id) then
            Filter()
        else
            ZO_ScrollList_RefreshVisible(list)
        end

        if not edit:HasFocus() then edit:TakeFocus() end
    end

    ZO_ScrollList_AddDataType(list, 1, NAME .. "ListRow", height, function(row, data)
        if not row.fill then
            row:SetHeight(height)
            local w = list:GetNamedChild("Contents"):GetWidth()

            row.fill = Panel(row, 0, 0, w, height, transparent)
            row.fill:SetEdgeColor(0, 0, 0, 0)
            row.label = Label(row, config.markLeft and 34 or 8, 0, w - 42, height)
            row.mark = Label(row, config.markLeft and 6 or w - 30, 0, 24, height)
            row.mark:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            row:SetHandler("OnMouseEnter", function() row.fill:SetCenterColor(unpack(active)) end)
            row:SetHandler("OnMouseExit", function()
                row.fill:SetCenterColor(unpack(row.match == cursor and active or transparent))
            end)

            row:SetHandler("OnMouseUp", function(_, button, inside)
                if button == MOUSE_BUTTON_INDEX_LEFT and inside then Choose(row.match) end
            end)
        end

        row.match = data
        row.fill:SetCenterColor(unpack(row.match == cursor and active or transparent))
        row.label:SetText(row.match.name)
        local mark, markColor, labelColor = config.mark(data.id)

        row.label:SetColor(labelColor:UnpackRGBA())
        row.mark:SetColor(markColor:UnpackRGBA())
        row.mark:SetText(mark)
    end)

    -- Rebuild only the popup rows, keeping the recipe list and the snapshot
    -- of available options intact.
    function Filter()
        if not dropdown.owner then return end

        local query = zo_strlower(edit:GetText()):match("^%s*(.-)%s*$")

        clear:SetHidden(edit:GetText() == "")
        matches, cursor = {}, nil

        for _, option in ipairs(options) do
            local search = option.search or zo_strlower(option.name)

            if (not config.visible or config.visible(option.id)) and search:find(query, 1, true) then
                matches[#matches + 1] = { name = option.name, id = option.id, position = #matches + 1 }
            end
        end

        cursor = matches[1]
        local h = math.min(9, math.max(1, #matches)) * height

        popup:SetDimensions(width, h + 48)
        list:SetHeight(h)
        empty:SetHidden(#matches > 0)
        ListData(list, matches, true)

        if cursor then ZO_ScrollList_ScrollDataIntoView(list, cursor.position, nil, true) end
    end

    local function Navigate(delta)
        if not cursor then return end

        cursor = matches[cursor.position + delta] or cursor
        ZO_ScrollList_ScrollDataIntoView(list, cursor.position, nil, true)
        ZO_ScrollList_RefreshVisible(list)
    end

    edit:SetHandler("OnTextChanged", Filter)
    edit:SetHandler("OnUpArrow", function() Navigate(-1) end)
    edit:SetHandler("OnDownArrow", function() Navigate(1) end)
    edit:SetHandler("OnEnter", function() Choose(cursor) end)
    edit:SetHandler("OnEscape", function()
        if dropdown.owner then dropdown.owner:HideDropdown() end
    end)

    function dropdown:IsOwnedByComboBox(combo) return self.owner == combo end
    function dropdown:IsHidden() return popup:IsHidden() end

    function dropdown:IsMouseOverControl()
        -- The combo asks on mouse-up. ESO drops edit focus on mouse-down
        -- over the scrollbar, so keep the navigation keys working there.
        if not MouseIsOver(popup) then return false end
        if not edit:HasFocus() then edit:TakeFocus() end

        return true
    end

    function dropdown:SetHidden(hide)
        popup:SetHidden(hide)

        if hide then
            self.owner, options, matches, cursor = nil, nil, nil, nil
            edit:LoseFocus()
            edit:SetText("")
        end
    end

    function dropdown:Show(combo)
        self.owner = combo
        options = config.options(combo)
        popup:SetScale(view.root:GetScale())
        popup:ClearAnchors()

        if combo == view.excludeEffect.combo then
            popup:SetAnchor(TOPRIGHT, combo:GetContainer(), BOTTOMRIGHT, 0, 1)
        else
            popup:SetAnchor(TOPLEFT, combo:GetContainer(), BOTTOMLEFT, 0, 1)
        end

        Filter()
        edit:TakeFocus()
    end

    return dropdown
end

local function ShowTooltip(control, link, details)
    if link and link ~= "" then
        InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
        ItemTooltip:SetLink(link)
        lib.MasterWrits.AddDetails(details, warning)
    end
end

local function ClearRowTooltip(control)
    if ItemTooltip:GetOwner() == control then ClearTooltip(ItemTooltip) end

    ClearButtonTooltip(control)
end

-- Accepted writs and discoveries have no item link. Include the full
-- subtitle and any additional blockers that didn't fit in the row.
local function ShowRowTooltip(row)
    local item = row.entry

    if item.link and item.link ~= "" then
        ShowTooltip(row, item.link, item.details)
    elseif item.subtitle or item.value or item.details then
        InitializeTooltip(InformationTooltip, row, TOPLEFT, 6, 0, TOPRIGHT)
        local text = item.name .. (item.subtitle and "\n" .. item.subtitle or "")
            .. (item.value and "\n" .. item.value or "")

        if item.details then
            for _, line in ipairs(item.details) do
                if not item.subtitle or not item.subtitle:find(line, 1, true) then
                    text = text .. "\n" .. line
                end
            end
        end

        SetTooltipText(InformationTooltip, text)
    end
end

local conflict = "|cb497d6"

local function ColouredTrait(id, isPoison)
    return EffectColour(id, isPoison):Colorize(A.EffectName(id, isPoison))
end

-- In the list, mark the particular effect with a longer duration. The
-- tooltip and the selected result have room for the full explanation.
local function EffectNames(formula, isPoison, markDuration)
    local names = {}

    for i, id in ipairs(formula.effects) do
        names[i] = ColouredTrait(id, isPoison)

        if markDuration and formula.extended then
            for _, extended in ipairs(formula.extended) do
                if extended == id then names[i] = names[i] .. " (longer)" end
            end
        end
    end

    return table.concat(names, " · ")
end

-- Names are needed for sorting. Defer stock, icons and formatted effects
-- until the scroll list actually displays the row.
local function PreviewRow(entry)
    local count = #entry.mixes
    local recipes = count .. (count == 1 and " recipe" or " recipes")

    if not entry.link then
        entry.details = { recipes }
        return
    end

    local link = entry.link
    local pack, bank = GetItemLinkStacks(link)
    local bankText, bagText = " " .. bank .. "  ", " " .. pack

    entry.value = BANK_ICON .. bankText .. BAG_ICON .. bagText
    entry.stockText = bankText .. bagText
    entry.icon = GetItemLinkInfo(link)
    entry.subtitle = EffectNames(entry.mixes[1].formula, entry.poison, true)
    entry.details = { entry.effectLabel, recipes, entry.duration }
end

-- Bind a recycled control to a result, order or ingredient. Detail rows
-- allow tooltips and chat links but cannot change the selection.
local function SetupRow(control, entry, detail, width, height)
    if entry.effectLabel and not entry.details then PreviewRow(entry) end

    if not control.title then
        control:SetHeight(height)
        control.fill = Panel(control, 0, 0, width, height - 1, transparent)
        control.fill:SetEdgeColor(0, 0, 0, 0)
        control.icon = Icon(control, 8, 7, 26)
        control.star = Icon(control, 42, 3, 18, FAVOURITE_TEXTURE)
        control.title = Label(control, 42, 0, width - 130, 22)
        control.sub = Label(control, 42, 20, width - 50, 18, "", "ZoFontGameSmall", muted)
        control.value = Label(control, 0, 0, 117, 22, "", "ZoFontGameSmall", muted)
        control.value:ClearAnchors()
        control.value:SetAnchor(TOPRIGHT, control, TOPRIGHT, -6, 0)
        control.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

        for _, label in ipairs({ control.title, control.sub, control.value }) do
            label:SetMaxLineCount(1)
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end

        control:SetHandler("OnMouseEnter", function(row)
            if not detail and not row.entry.noFreeSlot then row.fill:SetCenterColor(unpack(active)) end

            ShowRowTooltip(row)
        end)

        local function Leave(row)
            row.fill:SetCenterColor(unpack(row.entry and row.entry.marked and active or transparent))
            ClearRowTooltip(row)
        end

        control:SetHandler("OnMouseExit", Leave)
        control:SetHandler("OnEffectivelyHidden", Leave)
        control:SetHandler("OnMouseUp", function(row, button, inside)
            if not inside then return end

            if button == MOUSE_BUTTON_INDEX_RIGHT and row.entry.link then
                ZO_LinkHandler_InsertLink(row.entry.link)
            elseif button == MOUSE_BUTTON_INDEX_LEFT and not detail then
                SelectRow(row.entry)
            end
        end)
    end

    control.entry = entry

    -- A refresh can recycle the row under a stationary pointer.
    if ItemTooltip:GetOwner() == control or InformationTooltip:GetOwner() == control then
        ClearRowTooltip(control)
        ShowRowTooltip(control)
    end

    control:SetAlpha(entry.noFreeSlot and 0.48 or 1)
    control.fill:SetCenterColor(unpack(entry.marked and active or transparent))
    control.icon:SetHidden(not entry.icon)

    if entry.icon then control.icon:SetTexture(entry.icon) end

    control.star:SetHidden(not entry.favourite)
    local x = (entry.icon or entry.favourite) and 42 or 6
    local offset = entry.favourite and 22 or 0
    local valueWidth = 117

    if entry.stockText then
        local digits = math.ceil(control.value:GetStringWidth(entry.stockText) / GetUIGlobalScale())

        valueWidth = math.max(valueWidth, digits + 2 * STOCK_ICON_SIZE + 4)
    end

    control.value:SetWidth(valueWidth)
    local countWidth = entry.value and valueWidth + 3 or 0

    control.title:ClearAnchors()
    Place(control.title, control, x + offset, entry.subtitle and 0 or 8, width - x - offset - countWidth - 6, 22)
    local title = entry.name

    if (entry.product or title == entry.effectLabel) and title:find(" · ", 1, true) then
        title = title:gsub("Restore ", "")
    end

    control.title:SetText(title)
    local titleColor = entry.redundant and warning or entry.marked and gold or entry.noReaction and inactiveReagent or ivory

    control.title:SetColor(titleColor:UnpackRGBA())
    control.sub:ClearAnchors()
    Place(control.sub, control, x, 20, width - x - 6, 18)
    control.sub:SetText(entry.subtitle or "")
    control.value:SetText(entry.value or "")
    control.value:SetColor((entry.problem and warning or entry.ready and gold or muted):UnpackRGBA())
end

-- Anchor a list between a fixed top and a bottom margin so resizing the
-- station changes the number of visible rows.
local function CreateList(name, x, y, width, bottomMargin, detail)
    local list = wm:CreateControlFromVirtual(NAME .. name, view.content, "ZO_ScrollList")

    list:SetAnchor(TOPLEFT, view.root, TOPLEFT, x, y)
    list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, x, -bottomMargin)
    list:SetWidth(width)
    local contents = list:GetNamedChild("Contents")
    local rowHeight = 41

    ZO_ScrollList_AddDataType(list, 1, "LFAlchemistListRow", rowHeight, function(control, data)
        SetupRow(control, data, detail, contents:GetWidth(), rowHeight)
    end)

    ZO_ScrollList_AddCommitOnHeightChange(list)

    return list
end

-- Discard the current recipe choice and confirmation when an input changes.
-- Keep the tab's selected result if it still matches.
local function Reset()
    ClearReview()
    WriteQuantity(1)
    view.defaultQuantity = true
    recipe = nil
end

local function Busy()
    return pending or ZO_CraftingUtils_IsPerformingCraftProcess()
end

local function LearnChoice(item)
    -- Put the count first so a long name can't push it past the menu edge.
    return item.usable .. " × " .. item.name
end

-- The native combo uses one string for both the menu and the selection.
-- Align the level and the whole "× count" to their nearest column edge.
-- Shorten only the name when a long translation would hide the count.
local function SolventLabels(entries)
    local control = view.solvent.control
    local label = control:GetNamedChild("SelectedItemText")
    local scale = GetUIGlobalScale()
    local space = math.max(1, (label:GetStringWidth("0 0") - label:GetStringWidth("00")) / scale)
    local levelWidth = 0
    local right = control:GetWidth() - 36 -- Leave room for the dropdown arrow.

    for _, entry in ipairs(entries) do
        local s = entry.solvent
        local champion = s.cp and s.cp > 0

        entry.icon = champion and CP_ICON or LEVEL_ICON
        entry.iconWidth = champion and CP_ICON_SIZE or STOCK_ICON_SIZE
        entry.level = tostring(champion and s.cp or s.level)
        entry.width = entry.iconWidth + label:GetStringWidth(entry.level) / scale
        levelWidth = math.max(levelWidth, entry.width)
    end

    local function Padding(width)
        return string.rep(" ", math.floor(width / space + 0.5))
    end

    for _, entry in ipairs(entries) do
        local s = entry.solvent
        local stock = "× " .. s.carried
        local prefix = " " .. Padding(levelWidth - entry.width) .. entry.level .. " · "
        local width = right - entry.iconWidth - label:GetStringWidth(stock) / scale
        local name, text = s.name, prefix .. s.name

        while name ~= "" and label:GetStringWidth(text) / scale + 2 * space > width do
            -- Remove a whole UTF-8 character before adding the ellipsis.
            name = name:gsub(".[\128-\191]*$", "")
            text = prefix .. name .. "…"
        end

        local padding = Padding(width - label:GetStringWidth(text) / scale)

        entry.label = entry.icon .. text .. padding .. stock
    end
end

-- Populate the solvent menu and return the saved usable choice. Fall back to
-- the highest unlocked tier, or the lowest in Learn.
local function SelectSolvent()
    local field = poison and "oil" or "water"

    if mode == "learn" then field = "learn" .. field end

    local entries, base = {}, nil

    for _, s in ipairs(inventory.solvents) do
        if s.poison == poison and s.unlocked and s.usable > 0 then
            if not base or settings[field] == s.id or (mode == "learn" and settings[field] ~= base.id) then
                base = s
            end

            entries[#entries + 1] = { id = s.id, solvent = s }
        end
    end

    if base then
        SolventLabels(entries)
    else
        entries[1] = { label = "No usable solvent" }
    end

    Populate(view.solvent, entries, base and base.id, function(id)
        settings[field] = id
        Reset()
        Refresh(true)
    end)

    return base
end

local function SetEffect(id, value)
    if not id then return end

    filters[id] = value
    view.effectsDirty = true
    Reset()
    Refresh(true)
end

local function ToggleEffect(id, required)
    if filters[id] == required then
        SetEffect(id, nil)
    else
        SetEffect(id, required)
    end
end

local effectRowHeight = 32

-- Reuse the buttons on a line of applied filters. Each click must read the
-- effect ID currently bound to the button.
local function SetupEffectRow(row, items)
    row:SetHeight(effectRowHeight)
    row.buttons = row.buttons or {}

    for i, item in ipairs(items) do
        local button = row.buttons[i]

        if not button then
            button = Button(row, 0, 0, 1, 28, "", function() SetEffect(button.effectId, nil) end)
            button.label:SetFont("ZoFontGameSmall")
            row.buttons[i] = button
        end

        button.effectId = item.id
        button:ClearAnchors()
        Place(button, row, item.x, 0, item.width, 28)
        button.backdrop:SetWidth(item.width)
        button.label:SetWidth(item.width)
        button.label:SetText(item.text)
        button.label:SetColor((filters[item.id] and gold or warning):UnpackRGBA())
        button:SetHidden(false)
    end

    for i = #items + 1, #row.buttons do row.buttons[i]:SetHidden(true) end
end

-- Reserve space for the visible filter lines and move the list and buttons
-- together. Reagents also uses the space freed by the hidden menus.
local function LayoutEffects(lines)
    -- Leave room for the recipes even with a long list of exclusions.
    local shown = math.min(lines, 3)

    view.summary:SetHidden(shown > 0)
    view.effects:SetHidden(shown == 0)
    view.effects:SetHeight(math.max(1, shown) * effectRowHeight)
    local offset = math.max(0, shown - 1) * effectRowHeight

    if mode == "reagents" then offset = -38 end

    view.summary:ClearAnchors()
    view.summary:SetAnchor(TOPLEFT, view.mixer, TOPLEFT, 24, mode == "reagents" and 210 or 248)
    view.clear:ClearAnchors()
    view.clear:SetAnchor(TOPLEFT, view.mixer, TOPLEFT, 24, 289 + offset)
    view.favourites:ClearAnchors()
    view.favourites:SetAnchor(TOPLEFT, view.mixer, TOPLEFT, 172, 289 + offset)
    view.effectFilter:ClearAnchors()
    view.effectFilter:SetAnchor(TOPLEFT, view.mixer, TOPLEFT, 320, 289 + offset)
    view.list:ClearAnchors()
    view.list:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, 329 + offset)
    view.list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 24, -20)
end

-- Leave both choices in place and name the conflicting requirement.
-- Excluding an effect that the toggle already hides is harmless.
local function NoMatchesText()
    if BeneficialOnly() then
        for _, id in ipairs(effectIds) do
            if filters[id] and not A.IsBeneficial(id) then
                return string.format('"Beneficial only" hides %s. Remove the requirement or turn off the filter.',
                    A.traits[id])
            end
        end
    end

    return poison and "No matching poisons." or "No matching potions."
end

-- Rebuild both menus and the active filters in display order when
-- switching between potions and poisons. Selections stay keyed by ID.
local function RefreshEffectMenus()
    table.sort(effectIds, function(a, b) return A.EffectName(a, poison) < A.EffectName(b, poison) end)

    local function SetupEffects(drop, prompt, required)
        local entries = { { label = prompt } }

        for _, id in ipairs(effectIds) do
            entries[#entries + 1] = { id = id, label = A.EffectName(id, poison) }
        end

        Populate(drop, entries, nil, function(id) ToggleEffect(id, required) end)
    end

    SetupEffects(view.requireEffect, "Require effect…", true)
    SetupEffects(view.excludeEffect, "Exclude effect…", false)
    view.effectPoison = poison
    view.effectsDirty = true
end

-- Pack the active filters into scrollable rows using the actual label
-- widths.
local function EffectControls()
    if view.effectPoison ~= poison then RefreshEffectMenus() end

    SetButton(view.favourites, favouritesOnly, true)
    view.effectFilter:SetHidden(poison)
    SetButton(view.effectFilter, BeneficialOnly(), true)
    view.summary:SetText(BeneficialOnly() and "Beneficial effects only" or "All known effects")

    -- Inventory updates and recipe searches must leave an open menu alone.
    if not view.effectsDirty then return end

    view.effectsDirty = false
    local rows, x = {}, 0
    local available = view.effects:GetNamedChild("Contents"):GetWidth()

    for _, id in ipairs(effectIds) do
        local label = A.EffectName(id, poison)

        if filters[id] ~= nil then
            local text = (filters[id] and "+ " or "− ") .. label .. "  ×"
            local width = math.ceil(view.summary:GetStringWidth(text) / GetUIGlobalScale()) + 18

            if #rows == 0 or x + width > available then
                rows[#rows + 1], x = {}, 0
            end

            local row = rows[#rows]

            row[#row + 1] = { id = id, text = text, x = x, width = width }
            x = x + width + 6
        end
    end

    LayoutEffects(#rows)
    ListData(view.effects, rows, false)
end

local function SetTitle(name, subtitle, icon, link, duration)
    if link ~= view.titleLink then ClearRowTooltip(view.title) end

    view.title:SetText(name)
    view.titleLink = link
    view.titleIcon:SetHidden(not icon)

    if icon then view.titleIcon:SetTexture(icon) end

    -- With no result, the hint can use the duration line for a long name.
    local lines = mode == "reagents" and not result and 2 or 1

    view.subtitle:SetMaxLineCount(lines)
    view.subtitle:SetHeight(17 * lines)
    view.subtitle:SetText(subtitle or "")
    view.duration:SetText(duration or "")
    view.duration:SetHidden(not duration)
end

-- Move both headings and the list together. Reserve a row below the
-- title for the recipe selector or a warning when present.
local function LayoutIngredients(reserveRow)
    local heading = reserveRow and 259 or 220

    if view.headingY == heading then return end

    view.headingY = heading
    view.heading:ClearAnchors()
    view.heading:SetAnchor(TOPLEFT, view.content, TOPLEFT, 526, heading)
    view.countHeading:ClearAnchors()
    view.countHeading:SetAnchor(TOPLEFT, view.content, TOPLEFT, 776, heading)
    view.details:ClearAnchors()
    view.details:SetAnchor(TOPLEFT, view.root, TOPLEFT, 526, heading + 27)
    view.details:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 526, -142)
end

local function TraitKey(isPoison, comparing)
    local effects = isPoison and positive:Colorize("Poison effect")
        or positive:Colorize("Beneficial") .. " · " .. negative:Colorize("Harmful")

    return effects .. " · " .. (comparing and conflict .. "Conflict|r · Unrelated · " or "") .. "? Unknown"
end

-- Append the solvent and reagent costs for count batches. Group discoveries
-- on the reagent that teaches them.
local function Ingredients(rows, r, count)
    local discoveries = {}

    for _, item in ipairs(r.mix.learn) do
        local traits = discoveries[item.reagent] or { gold:Colorize("Learn") }

        traits[#traits + 1] = ColouredTrait(item.trait, r.base.poison)
        discoveries[item.reagent] = traits
    end

    local function Add(item)
        local traits = discoveries[item]
        local subtitle = item.protected > 0 and item.protected .. " protected" or nil

        if traits then
            if subtitle then traits[#traits + 1] = subtitle end

            subtitle = table.concat(traits, " · ")
        end

        rows[#rows + 1] = { name = item.name, icon = item.icon, link = item.link,
            value = count .. " / " .. item.usable, problem = count > item.usable,
            redundant = item.id == r.mix.redundant, subtitle = subtitle,
            details = traits and { subtitle } or nil }
    end

    Add(r.base)

    for _, item in ipairs(r.mix.ingredients) do Add(item) end
end

local exclusionPrompt = "Exclude from daily writs…"
local excludedRed = ZO_ColorDef:New(1, 0.52, 0.50)

-- A starting list for daily writs only. Prices vary by server and over time.
local defaultExclusions = {
    30152,  -- Violet Coprinus
    30164,  -- Columbine
    77581,  -- Torchbug Thorax
    77589,  -- Scrib Jelly
    77591,  -- Mudcrab Chitin
    139019, -- Powdered Mother of Pearl
    150671, -- Dragon Rheum
    150731, -- Dragon's Blood
    224357, -- Cultivated Cryptpods
    224358, -- Daedra-Blood Maggots
    224359, -- Fossilized Verminous Bones
    224360, -- Winter's Grave Tongue
}

-- Return daily choices with excluded reagents first, including any saved
-- exclusions missing from inventory.
local function ExclusionOptions()
    local options = {}

    for _, r in ipairs(inventory.reagents) do
        options[#options + 1] = r
    end

    -- Saved exclusions should still be removable after using the last one.
    for id in pairs(excluded) do
        if not inventory[id] then
            options[#options + 1] = { id = id, name = A.Name(A.BaseLink(id)) }
        end
    end

    table.sort(options, function(a, b)
        if excluded[a.id] ~= excluded[b.id] then return excluded[a.id] == true end

        return a.name < b.name
    end)

    return options
end

local function ExclusionMark(id)
    if excluded[id] then return "×", excludedRed, ivory end

    return "−", inactiveReagent, ivory
end

local function ToggleExclusion(match)
    local id = match.id

    excluded[id] = not excluded[id] or nil
    ClearReview()
    Refresh(false)
    view.message:SetText(match.name .. (excluded[id]
        and " excluded from daily writs." or " available for daily writs."))
end

-- Build the manual mixer rows, selected mix and reagent IDs. Keep selected
-- reagents visible through a search so they can always be removed.
local function Reagents(query)
    local rows, ids = {}, {}

    for id in pairs(picks) do
        if not inventory[id] or inventory[id].usable == 0 then picks[id] = nil end
    end

    -- Allow undiscovered matches to keep a reagent bright, but only
    -- mark individual traits that the character already knows.
    local selectedTraits, known = {}, {}

    for _, r in ipairs(inventory.reagents) do
        if picks[r.id] then
            ids[#ids + 1] = r.id

            for _, t in ipairs(r.traits) do
                selectedTraits[t] = true

                if r.known[t] then known[t] = (known[t] or 0) + 1 end
            end
        end
    end

    local formula = A.Formula(ids)
    local mix = A.Mix(inventory, formula)

    if mix then mix.redundant = A.RedundantReagent(formula) end

    local count, limit = #ids, inventory.third and 3 or 2
    local full = count >= limit

    for _, r in ipairs(inventory.reagents) do
        local labels = {}
        local noFreeSlot = full and not picks[r.id]
        local show = picks[r.id] or zo_strlower(r.name):find(query, 1, true)
        local reacts = count == 0 or picks[r.id] or #r.traits == 0

        for _, t in ipairs(r.traits) do
            local opposite = A.Opposite(t)
            local shared = selectedTraits[t] and not selectedTraits[opposite]

            if shared then reacts = true end

            local name = r.known[t] and A.EffectName(t, poison) or "?"

            show = show or (r.known[t] and A.effectSearch[t] or "?"):find(query, 1, true)

            if r.known[t] and not noFreeSlot then
                if known[opposite] then
                    name = conflict .. name .. "|r"
                elseif count == 0 or (shared and (known[t] or 0) > (picks[r.id] and 1 or 0)) then
                    name = ColouredTrait(t, poison)
                end
            end

            labels[#labels + 1] = name
        end

        if show then
            rows[#rows + 1] = { id = r.id, name = r.name, icon = r.icon, link = r.link,
                marked = picks[r.id], noFreeSlot = noFreeSlot, noReaction = not noFreeSlot and not reacts,
                subtitle = table.concat(labels, " · "),
                value = r.usable == 0 and "Protected" or tostring(r.usable),
                problem = r.usable == 0 or not A.data[r.id] }
        end
    end

    view.summary:SetText(count .. " / " .. limit .. " selected"
        .. (inventory.third and "" or " · Laboratory Use unlocks a third reagent"))
    view.traitKey:SetText(full and "Remove a reagent to change the mixture." or TraitKey(poison, count > 0))

    return rows, mix, ids
end

local function LearnSummary(count, missing, query)
    if missing > 0 then
        local text = missing .. (missing == 1 and " missing reagent" or " missing reagents")

        return count > 0 and ("Most new traits first · " .. text .. " below") or (text .. " with traits to learn")
    end

    if count > 0 then return "Most new traits first · One batch at a time" end
    if focus or query ~= "" then return "No discoveries match your filters." end

    for _, reagent in ipairs(inventory.reagents) do
        if #reagent.traits == 0 then return "No discoveries available." end

        for _, trait in ipairs(reagent.traits) do
            if not reagent.known[trait] then
                return "No new traits to learn with these reagents."
            end
        end
    end

    return "You've learnt all reagent traits."
end

-- Build Recipes or Learn rows and return the selected row if still visible.
-- Learn appends missing reagents after the craftable discoveries.
local function Results(query, base)
    local learn, rows, selected = mode == "learn", {}, nil
    local missing = learn and A.MissingDiscoveries(inventory)

    if learn then
        local options = { { label = "Any reagent" } }
        local found = inventory[focus]

        for _, r in ipairs(inventory.reagents) do
            options[#options + 1] = { id = r.id, label = LearnChoice(r) }
        end

        for _, r in ipairs(missing) do
            options[#options + 1] = { id = r.id, label = LearnChoice(r) }

            if focus == r.id then found = true end
        end

        if not found then focus = nil end

        Populate(view.focus, options, focus, function(id)
            focus = id
            Reset()
            Refresh(true)
        end)
    else
        EffectControls()
    end

    local results = A.Search(inventory, learn, filters, focus, query, base,
        { poison = poison, beneficialOnly = BeneficialOnly() })

    for i, row in ipairs(results) do
        if not learn then
            row.duration = A.Duration(row.mixes[1].formula, poison)

            if not row.duration and results[i + 1] and results[i + 1].effectLabel == row.effectLabel then
                row.duration = "Standard duration"
            end

            row.poison = poison

            if not row.link then
                row.subtitle = row.duration
                row.icon = base and base.icon
            end

            row.favKey = (poison and "poison:" or "potion:") .. row.key
            row.favourite = favourites[row.favKey]
        end

        if learn or not favouritesOnly or row.favourite then
            rows[#rows + 1] = row

            if chosen[mode] == row.key then selected = row end
        end
    end

    if learn then
        local count = #rows

        for _, r in ipairs(missing) do
            if (not focus or focus == r.id) and r.search:find(query, 1, true) then
                local row = { key = "missing:" .. r.id, missing = r, name = r.name, icon = r.icon, link = r.link,
                    value = "Missing", subtitle = r.unknown .. (r.unknown == 1 and " trait" or " traits") .. " to learn" }
                rows[#rows + 1] = row

                if chosen[mode] == row.key then selected = row end
            end
        end

        view.summary:SetText(LearnSummary(count, #rows - count, query))
    end

    if selected then selected.marked = true end

    return rows, selected
end

-- Explain an incomplete or cancelled manual mixture in the preview title and
-- subtitle.
local function ReagentHint(mix, count)
    if count < 2 then return "Choose reagents", "Select at least two different reagents." end

    if not mix or #mix.formula.effects > 0 then
        return "No usable combination", "Try a different combination."
    end

    local id, effect = A.RestoredEffect(mix.formula)

    if id then
        return "No active effects", "Remove " .. inventory[id].name .. " to restore " .. A.EffectName(effect, poison) .. "."
    end

    if count == 2 and inventory.third then
        return "No matching effects", "Try adding a third reagent."
    end

    return "No matching effects", "Remove a reagent and try a different combination."
end

local function ItemCount(r, count)
    return count .. (r.base.poison and " poison" or " potion") .. (count == 1 and "" or "s")
end

local function BatchCount(count)
    return count == 1 and "1 batch" or count .. " batches"
end

-- Return two separate lines for the footer. During confirmation only the
-- left half is available, so prioritise the calculation and any surplus.
local function MixerStatus(r, count, extra)
    if TopUp() and not r.link then return "Unknown result. Choose Batches to craft once." end

    if count < 1 then
        if TopUp() and Quantity() > 0 then return "Target reached · " .. r.pack .. " in backpack" end
        if settings.quantityUnit == "batches" then return "Enter at least one batch." end

        return "Enter a quantity."
    end

    if r.problem then return r.problem end

    local calculation = BatchCount(count) .. " × " .. ItemCount(r, r.yield)
    local surplus = extra > 0 and gold:Colorize(extra .. " extra") or ""
    local stock = ""

    if r.link then
        stock = tostring(r.pack)

        if TopUp() then stock = stock .. " → " .. (r.pack + count * r.yield) end

        stock = stock .. " in backpack"
    end

    if review then
        return calculation, extra > 0 and surplus or stock
    end

    if r.link then stock = stock .. " · " .. r.bank .. " in bank · " end
    if extra > 0 then calculation = calculation .. " · " .. surplus end

    return stock .. "Max " .. BatchCount(r.maximum), calculation
end

-- Refresh both panes for Recipes, Learn or Reagents and derive the craft
-- action from the selected recipe. Reset scrolling only on request.
local function DrawMixer(reset)
    local effects, manual, learn = mode == "effects", mode == "reagents", mode == "learn"
    local query = zo_strlower(view.search:GetText() or ""):match("^%s*(.-)%s*$")
    local base, rows, mix, ids, selected = SelectSolvent()

    SetButton(view.potion, not poison)
    SetButton(view.poison, poison)

    if not learn and view.unit.poison ~= poison then
        view.unit.poison = poison
        Populate(view.unit, {
            { id = "batches", label = "Batches" },
            { id = "items", label = poison and "Poisons" or "Potions" },
            { id = "target", label = "Top up to" },
        }, settings.quantityUnit, ChangeUnit)
    end

    if manual then
        rows, mix, ids = Reagents(query)
    else
        rows, selected = Results(query, base)

        if selected and not selected.missing then
            local choices = {}

            for _, m in ipairs(selected.mixes) do
                choices[#choices + 1] = { id = m.formula.key, label = m.name }

                if not mix or recipe == m.formula.key then mix = m end
            end

            if effects then
                Populate(view.recipe, choices, mix.formula.key, function(key)
                    Reset()
                    recipe = key
                    Refresh(false)
                end)
            end
        end
    end

    view.selected = selected
    local redundant = manual and mix and mix.redundant

    view.reagentWarning:SetHidden(not redundant)

    if redundant then
        view.reagentWarning:SetText(inventory[redundant].name .. " contributes no effects.")
    end

    view.recipe.control:SetHidden(not (effects and selected))
    view.edit:SetHidden(not (effects and selected))
    view.favourite:SetHidden(not (effects and selected))

    if effects and selected then
        SetButton(view.favourite, selected.favourite)
        view.favourite.icon:SetDesaturation(selected.favourite and 0 or 1)
        view.favourite.icon:SetAlpha(selected.favourite and 1 or 0.55)
        view.favourite.tooltipText = selected.favourite and "Remove from favourites" or "Add to favourites"

        if InformationTooltip:GetOwner() == view.favourite then ShowButtonTooltip(view.favourite) end
    end

    local details, status, count, extra, detail = {}, "", 0, 0

    result = A.Result(base, mix)
    view.mix = mix

    if result then
        local r = result

        if learn then
            r.maximum = math.min(r.maximum, 1)
        elseif view.defaultQuantity then
            WriteItems(r, r.yield)
            view.defaultQuantity = false
        end

        local effectsText = EffectNames(r.mix.formula, r.base.poison)
        local subtitle = r.link and effectsText or "Predicted effects · Craft once to check"
        local duration = selected and selected.duration or A.Duration(mix.formula, poison)

        SetTitle(r.link and r.name or effectsText, subtitle, r.icon, r.link, duration)

        count, extra = ManualCount(r)
        status, detail = MixerStatus(r, count, extra)
        Ingredients(details, r, count)
    elseif learn and selected and selected.missing then
        local item = selected.missing

        SetTitle(item.name, selected.subtitle, item.icon, item.link)
        details[1] = { name = item.name, icon = item.icon, link = item.link, subtitle = A.Label(item.traits, poison),
            value = "1 / 0", problem = true }
        status = "Get this reagent to see discovery recipes."
    else
        local title, hint

        if not base then status = "No usable solvent." end

        if #rows == 0 then
            title = learn and "No discoveries found" or "No matches"
        elseif manual then
            if not base and mix and #mix.formula.effects > 0 then
                title = A.Label(mix.formula.effects, poison)
            else
                title, hint = ReagentHint(mix, #ids)
            end
        else
            title = learn and "Choose a discovery" or "Choose a recipe"
        end

        if not manual then hint = status end

        SetTitle(title, hint)

        if manual then
            for _, id in ipairs(ids) do
                local item = inventory[id]

                details[#details + 1] = { name = item.name, icon = item.icon, link = item.link, redundant = id == redundant }
            end
        end
    end

    if mix and #mix.formula.cancelled > 0 then
        details[#details + 1] = { name = "Cancelled", subtitle = conflict .. A.Label(mix.formula.cancelled, poison) .. "|r",
            problem = true }
    end

    LayoutIngredients(effects or redundant)
    view.status:SetHeight(detail and 18 or 37)
    view.status:SetText(status)
    view.status:SetColor(muted:UnpackRGBA())
    view.statusDetail:SetText(detail or "")
    view.heading:SetHidden(#details == 0)
    view.heading:SetText("Ingredients")
    view.countHeading:SetHidden(#details == 0 or (manual and not result))
    local label = result and UI.CraftLabel(review, count * result.yield, poison and "poison" or "potion") or "Craft"

    UI.SetActionText(view.action, label, true)
    local enabled = result and count > 0 and count <= result.maximum and not Busy()

    SetButton(view.action, false, not not enabled)
    SetButton(view.max, false, result ~= nil and result.maximum > 0 and (not TopUp() or result.link ~= nil) and not Busy())
    view.noMatches:SetHidden(not effects or #rows > 0)

    if effects and #rows == 0 then view.noMatches:SetText(NoMatchesText()) end

    ListData(view.list, rows, reset)
    ListData(view.details, details, reset)
end

-- Expand master jobs into result rows followed by their ingredient costs.
local function WritRows(jobs)
    local details = {}

    for _, job in ipairs(jobs) do
        local r = job.result
        local name = r.name

        if job.orders and #job.orders > 1 then name = #job.orders .. " writs · " .. name end

        details[#details + 1] = { name = name, subtitle = EffectNames(r.mix.formula, r.base.poison),
            value = job.before .. " → " .. job.after, ready = true, icon = r.icon, link = r.link }
        Ingredients(details, r, job.count)
    end

    return details
end

local function SetWritTooltip(button, text)
    if button.tooltipText == text then return end

    button.tooltipText = text

    if InformationTooltip:GetOwner() == button then
        ClearButtonTooltip(button)

        if text then ShowButtonTooltip(button) end
    end
end

-- Each action keeps its own recipe and cost. Only the available stock
-- is shared, even when the larger batch needs a different reagent pair.
local function DailyAction(button, job, problem, empty, rows, seen)
    local enabled = job ~= nil and job.count > 0
    local summary, tooltip = problem or empty

    if enabled then
        local r, count = job.result, job.count

        summary = BatchCount(count) .. " · " .. ItemCount(r, job.after - job.before)
        local lines = { gold:Colorize(r.name), "In backpack: " .. job.before .. " → " .. job.after, "" }

        local function Add(item)
            lines[#lines + 1] = count .. " × " .. item.name

            if seen[item.id] then return end

            seen[item.id] = true
            rows[#rows + 1] = { name = item.name, icon = item.icon, link = item.link,
                value = tostring(item.usable), subtitle = item.protected > 0 and item.protected .. " protected" or nil }
        end

        Add(r.base)

        for _, item in ipairs(r.mix.ingredients) do Add(item) end

        tooltip = table.concat(lines, "\n")
    end

    button.summary:SetHeight(enabled and 22 or 42)
    button.summary:SetMaxLineCount(enabled and 1 or 2)
    button.summary:SetText(summary)
    button.summary:SetColor((enabled and gold or problem and warning or muted):UnpackRGBA())
    local ready = enabled and not Busy()

    SetWritTooltip(button, ready and tooltip or nil)
    SetButton(button, false, ready)
end

-- Draw the journal and both actions. Show each ingredient once even when the
-- two buttons would use different recipes.
local function DrawDaily(reset)
    local excludedCount = 0

    for _ in pairs(excluded) do excludedCount = excludedCount + 1 end

    local suffix = excludedCount > 0 and " (" .. excludedCount .. ")" or ""

    view.exclude.combo:SetSelectedItemText(exclusionPrompt .. suffix)
    plan = A.Daily(inventory, excluded)
    local check = plan.delivery
    local warningText = check and check.message

    view.deliveryWarning:SetHidden(not warningText)

    if warningText then view.deliveryWarning:SetText(warningText) end

    local top, minimum = plan.top, plan.minimum
    local job = minimum or top
    local r = job and job.result

    if warningText then
        local counts = check.plain and ("Backpack · " .. A.DeliveryCounts(check))

        SetTitle(check.status, counts, r and r.icon, r and r.link)
    elseif r then
        SetTitle(r.name, ItemCount(r, r.yield) .. " per batch · " .. r.pack .. " in backpack", r.icon, r.link,
            plan.ready and "Ready for delivery" or nil)
    else
        SetTitle("Daily writ", plan.ready and "Ready for delivery" or "Writ requirements")
    end

    LayoutIngredients(warningText)
    local rows, seen = {}, {}
    local full = top and top.before >= 100 and "Already have 100 or more" or "Another batch would take you over 100."

    DailyAction(view.action, minimum, not plan.ready and plan.problem,
        plan.ready and "" or "Nothing left to craft", rows, seen)
    DailyAction(view.topUp, top, plan.topProblem, top and full or "No top-up available", rows, seen)
    UI.DailyLabel(view.action, plan.ready, minimum and minimum.after - minimum.before)
    UI.DailyLabel(view.topUp, false, top and top.after - top.before, true)

    if reviewing then
        local job = review[1]
        local noun = job.result.base.poison and "poison" or "potion"

        UI.SetActionText(reviewing, UI.CraftLabel(true, job.after - job.before, noun), true)
    end

    view.heading:SetHidden(#rows == 0)
    view.heading:SetText(warningText and "Single-effect recipe" or "Ingredients")
    view.countHeading:SetHidden(#rows == 0)
    ListData(view.writList, plan.rows, reset)
    ListData(view.details, rows, reset)
    dailyOptions:Update(true)
    lib.Tracker.Refresh(skill)
end

-- Reconcile selected orders with current stock and show either the planned
-- batches or the materials missing from one possible allocation.
local function DrawMaster(reset)
    plan = A.Master(inventory, selection)
    selection = plan.selected
    SetTitle("Master writs", plan.title)
    LayoutIngredients(true)
    view.heading:SetHidden(#plan.jobs == 0 and not plan.shortages)
    view.heading:SetText(plan.shortages and "Missing materials" or "Results and ingredients")
    view.countHeading:SetHidden(true)
    local status = plan.problem

    if plan.shortages and status == "Not enough materials" then
        status = plan.alternatives and "Shortages for one recipe combination. Select fewer writs."
            or "Not enough materials for all selected writs. Select fewer writs."
    end

    view.status:SetText(status or string.format("%d selected · %d ready · %d blocked", plan.count, plan.ready, plan.blocked))
    view.status:SetColor((plan.problem and warning or muted):UnpackRGBA())
    UI.SetActionText(view.action, UI.CraftLabel(review, plan.count, "writ", "Craft selected"), true)
    SetButton(view.all, false, plan.count + plan.ready + plan.blocked < #plan.rows and not Busy())
    SetButton(view.none, false, plan.count > 0 and not Busy())
    ListData(view.writList, plan.rows, reset)
    ListData(view.details, plan.shortages or WritRows(plan.jobs), reset)
    SetButton(view.action, false, not Busy() and #plan.jobs > 0)
end

-- Redraw the active page from the cached inventory. Apply confirmation and
-- pending states after the page has set its normal buttons.
Refresh = function(reset)
    if not stockControls or view.previewController:IsActive() then return end
    if mode == "furniture" then return view.furniture:Refresh() end

    inventory = inventory or A.Inventory()

    if mode == "daily" then
        DrawDaily(reset)
    elseif mode == "master" then
        DrawMaster(reset)
    else
        DrawMixer(reset)
    end

    view.confirmation(reviewing, mode == "daily")
    view.statusDetail:SetWidth(view.status:GetWidth())

    if pending then
        local stopped = pending.request and pending.request:IsStopped()

        if mode == "daily" then view.action.summary:SetText("") end

        if pending.writ and pending.mode == mode then
            UI.StopButton(view.action, stopped)
        else
            UI.Working(view.action)
        end

        view.message:SetText(stopped and "Stopping after this step…" or "Crafting…")
    end
end

SelectRow = function(row)
    if pending or row.problem or row.ready or row.noFreeSlot then return end

    Reset()

    if mode == "reagents" then
        picks[row.id] = not picks[row.id] or nil
    elseif mode == "master" then
        lib.MasterWrits.Toggle(row, selection)
    elseif mode ~= "daily" then
        chosen[mode] = row.key
    end

    Refresh(false)
end

local function ReloadPage()
    inventory = nil
    ClearReview()
    Refresh(false)
end

-- Release just the request that completed. Inventory and journal changes can
-- arrive while the station is closed or another tab is showing.
local function Finish(action, message)
    if pending ~= action then return end

    pending = nil
    inventory = nil

    if action.mode == "daily" then lib.Tracker.Refresh(skill) end
    if not stockControls then return end

    if mode == "furniture" then
        view.furniture:Finish(message)
    else
        -- Keep a completed target visible instead of silently raising it by
        -- another batch when the new stock arrives.
        if action.mode == mode and TopUp() then
            ClearReview()
        else
            Reset()
        end

        Refresh(false)
        view.message:SetText(message)
    end
end

-- Compare a fresh plan to the unsubmitted suffix of the reviewed jobs.
local function SamePlan(before, after, first)
    if #before - first + 1 ~= #after then return false end

    for i, job in ipairs(after) do
        if A.Signature(before[first + i - 1]) ~= A.Signature(job) then return false end
    end

    return true
end

-- Hand a single job to the shared crafting channel. After verification,
-- replan the remaining master writs against fresh stock before advancing.
local function Submit(action, job)
    local function Current()
        return pending == action
    end

    local function Active()
        return stockControls == action.session and mode == action.mode and AtStation()
    end

    local function Done(message)
        Finish(action, message)
    end

    local function Advance(_, stopped)
        -- Stock is assigned in backpack order. A different copy of the
        -- same sealed writ may get the tick for the batch we just made.
        if job.orders then
            for _, key in ipairs(job.orders) do selection[key] = nil end
        end

        if stopped then return Done("Stopped.") end

        if action.index < #action.jobs then
            action.index = action.index + 1

            -- Stock rankings can change after each batch. Revalidate the
            -- exact recipes that were shown instead of picking new ones.
            local confirmed = {}

            for i = action.index, #action.jobs do
                local nextJob = action.jobs[i]

                for _, key in ipairs(nextJob.orders) do confirmed[key] = nextJob.result.key end
            end

            local nextPlan = A.Master(A.Inventory(), selection, confirmed)

            if not SamePlan(action.jobs, nextPlan.jobs, action.index) then
                return Done("Stock or orders changed. Review the remaining writs.")
            end

            return Submit(action, nextPlan.jobs[1])
        end

        local close = action.autoClose and action.autoClose() and Active()
            and GetJournalQuestId(job.questIndex) == job.questId and lib.Writs.CanDeliver(skill, job.questIndex)
        Done("Crafting finished.")

        if close then SCENE_MANAGER:ShowBaseScene() end
    end

    -- Keep ownership of the request when the station closes. Result
    -- events can arrive before either the bag or the journal has changed.
    action.request = A.channel:Begin({
        key = job.product or job.result.key,
        current = Current, active = Active, finish = Done, advance = Advance,
        verify = function()
            if not action.writ then return true end

            return A.Owned(job) >= job.after and A.Credited(job)
        end,
        timeoutMessage = "Check your inventory and writ before crafting again.",
    })

    if not action.request then return Done("Waiting for the last craft.") end

    view.message:SetText(string.format("Crafting %d of %d…", action.index, #action.jobs))

    if action.writ then
        UI.StopButton(view.action, false)
    else
        UI.Working(view.action)
    end

    SetButton(view.topUp, false, false)

    if action.mode == "daily" then
        SetWritTooltip(view.action, nil)
        SetWritTooltip(view.topUp, nil)
        view.action.summary:SetText("")
        UI.DailyLabel(view.topUp, false, plan.top and plan.top.after - plan.top.before, true)
        lib.Tracker.Refresh(skill)
    end

    A.Craft(job.result, job.count)
end

-- Return the jobs for the selected action, or an empty list if unavailable.
-- The top flag selects the optional daily top-up.
local function CurrentJobs(top)
    if mode == "master" then return plan.jobs end

    if mode == "daily" then
        local job = plan.minimum

        if top then job = plan.top end
        if job and job.count > 0 then
            return { job } end
    elseif result then
        local count = ManualCount(result)

        if count > 0 and count <= result.maximum then
            return { { result = result, count = count, before = TopUp() and result.pack or 0 } }
        end
    end

    return {}
end

-- Rebuild the plan on every click, including confirmation. Only automatic
-- daily crafting bypasses manual review.
PerformAction = function(top, automatic)
    if not stockControls or not AtStation() or mode == "furniture" then return end

    if pending then
        if pending.writ and mode == pending.mode then
            pending.request:Stop()
            Refresh(false)
        end

        return
    end

    if Busy() then return end

    local button = top and view.topUp or view.action

    if reviewing and reviewing ~= button then return end

    local shown = review or CurrentJobs(top)

    inventory = nil
    Refresh(false)

    if automatic and plan.delivery and plan.delivery.status and not plan.delivery.needsPlain then return end

    local jobs = CurrentJobs(top)

    if #jobs == 0 or not SamePlan(shown, jobs, 1) then
        ClearReview()
        Refresh(false)
        view.message:SetText("Check the ingredients and quantities again.")
        return
    end

    local link = jobs[1].result.link
    local quality = link and GetItemLinkDisplayQuality(link)

    if not automatic and not review and lib.NeedsConfirmation(jobs[1].count, quality, mode == "master") then
        review, reviewing = jobs, button
        Refresh(false)
        view.message:SetText("Check the quantities and ingredients, then confirm.")
        return
    end

    ClearReview()
    view.confirmation(nil, mode == "daily")
    pending = { jobs = jobs, mode = mode, session = stockControls, index = 1,
        writ = mode == "daily" or mode == "master", autoClose = dailyOptions:AutoClose(automatic) }
    Submit(pending, jobs[1])
end

-- Furniture uses the provisioner API. Hold the station busy until its result
-- event or timeout, independently of the alchemy channel.
local function BeginFurniture()
    local action = { mode = "furniture", session = stockControls }

    pending = action
    zo_callLater(function() Finish(action, "Check your inventory before crafting again.") end, 15000)
end

-- Close the previous page's menus and reset the selection for the next tab.
-- A tab change stops the queue after any submitted batch.
ChangeMode = function(nextMode)
    if pending and pending.writ and mode ~= nextMode then pending.request:Stop() end

    view.changing = true
    view.search:LoseFocus()
    view.quantity:LoseFocus()
    view.search:SetText("")

    for _, d in ipairs(view.dropdowns) do d.combo:HideDropdown() end

    if mode == "furniture" then view.furniture:Hide() end

    mode = nextMode
    view.search:SetDefaultText(mode == "effects" and "Search names, effects or reagents" or "Search effects or reagents")

    for key, tab in pairs(view.tabs) do SetButton(tab, key == mode) end

    plan, result, selection = nil, nil, {}
    Reset()
    view.changing = false
    local daily, master = mode == "daily", mode == "master"
    local mixer = not daily and not master and mode ~= "furniture"
    local normal = mixer and mode ~= "learn"

    view.content:SetHidden(mode == "furniture")
    view.mixer:SetHidden(not mixer)
    view.summary:SetHeight(mode == "reagents" and 18 or 37)
    view.traitKey:SetHidden(mode ~= "reagents")
    view.effectsDirty = true

    if mode ~= "effects" then LayoutEffects(0) end

    view.list:SetHidden(not mixer)
    view.writList:SetHidden(mixer)
    view.all:SetHidden(not master)
    view.none:SetHidden(not master)
    view.topUp:SetHidden(not daily)
    view.action.summary:SetHidden(not daily)
    view.topUp.summary:SetHidden(not daily)
    view.status:SetHidden(daily)
    view.status:SetHeight(37)
    view.statusDetail:SetHidden(not mixer)
    view.countHeading:SetText(daily and "Available" or "Needed / available")
    SetWritTooltip(view.action, nil)
    SetWritTooltip(view.topUp, nil)
    view.quantityBG:SetHidden(not normal)
    view.unit.control:SetHidden(not normal)
    view.max:SetHidden(not normal)
    view.clear:SetHidden(mode == "learn")
    view.focus.control:SetHidden(mode ~= "learn")
    view.requireEffect.control:SetHidden(mode ~= "effects")
    view.excludeEffect.control:SetHidden(mode ~= "effects")
    view.favourites:SetHidden(mode ~= "effects")
    view.effectFilter:SetHidden(mode ~= "effects")
    view.exclude.control:SetHidden(not daily)
    view.favourite:SetHidden(true)
    view.edit:SetHidden(true)
    view.recipe.control:SetHidden(true)
    view.reagentWarning:SetHidden(true)
    view.deliveryWarning:SetHidden(true)
    local bottom = dailyOptions:Show(daily)

    view.writList:ClearAnchors()
    view.writList:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, master and 173 or 184)
    view.writList:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 24, -22 - bottom)

    if mode == "furniture" then return view.furniture:Show(skill) end

    inventory = nil
    Refresh(true)
end

-- Remove only fragments present on entry, before ESO starts the scene fade.
local function HideStockFragments()
    for _, fragment in ipairs({ ALCHEMY_FRAGMENT, RIGHT_PANEL_BG_FRAGMENT }) do
        if ALCHEMY_SCENE:HasFragment(fragment) then
            removedFragments[fragment] = true
            ALCHEMY_SCENE:RemoveFragment(fragment)
        end
    end

    -- ESO embeds the provisioner temporarily when the stock recipe tab is selected.
    if ALCHEMY_SCENE:HasFragment(PROVISIONER_FRAGMENT) then
        ALCHEMY_SCENE:RemoveTemporaryFragment(PROVISIONER_FRAGMENT)
        removedRecipePanel = not ALCHEMY_SCENE:HasFragment(PROVISIONER_FRAGMENT)
    end
end

-- Restore permanent fragments on exit. Only put back the temporary recipe
-- panel when handing control back during the same visit.
local function RestoreStockFragments(whileAtStation)
    for fragment in pairs(removedFragments) do
        removedFragments[fragment] = nil
        ALCHEMY_SCENE:AddFragment(fragment)
    end

    if whileAtStation and removedRecipePanel then
        ALCHEMY_SCENE:AddTemporaryFragment(PROVISIONER_FRAGMENT)
    end

    removedRecipePanel = false
end

-- Coalesce event bursts for this station visit. Craft completion and preview
-- exit each take care of their own refresh.
ScheduleRefresh = function()
    if not stockControls or refreshPending then
        return
    end

    local session = stockControls

    refreshPending = true
    zo_callLater(function()
        if stockControls == session then
            refreshPending = false

            if view.previewController:IsActive() or pending then return end

            ReloadPage()
        end
    end, 100)
end

local inventoryBags = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }

local function WatchInventory(enable)
    -- Bag filters on the same event need separate registration namespaces.
    local events = { EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_INVENTORY_SLOT_LOCKED, EVENT_INVENTORY_SLOT_UNLOCKED }

    for _, bag in ipairs(inventoryBags) do
        local namespace = NAME .. "Bag" .. bag

        for _, event in ipairs(events) do
            if enable then
                EVENT_MANAGER:RegisterForEvent(namespace, event, ScheduleRefresh)
                EVENT_MANAGER:AddFilterForEvent(namespace, event, REGISTER_FILTER_BAG_ID, bag)
            else
                EVENT_MANAGER:UnregisterForEvent(namespace, event)
            end
        end
    end

    if enable then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, ScheduleRefresh)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE)
    end
end

-- Release the station UI and its inventory subscriptions. Restore visible
-- controls and keybinds only for an in-place handoff.
local function RestoreStock(whileAtStation)
    view.previewController:Close()
    view.furniture:Hide()
    useDefaultUI = whileAtStation

    if pending and pending.writ then pending.request:Stop() end

    view.root:SetHidden(true)
    view.back:SetHidden(not whileAtStation)

    if not stockControls then
        return
    end

    if whileAtStation then
        RestoreStockFragments(true)

        for _, control in ipairs(stockControls) do
            control:SetHidden(false)
        end

        for _, group in ipairs(stockKeybinds) do
            if not KEYBIND_STRIP:HasKeybindButtonGroup(group) then
                KEYBIND_STRIP:AddKeybindButtonGroup(group)
            end
        end
    end

    WatchInventory(false)
    refreshPending = false
    stockControls, stockKeybinds = nil, nil

    if mode == "daily" then lib.Tracker.Refresh(skill) end

    view.search:LoseFocus()
    view.quantity:LoseFocus()
    ClearTooltip(ItemTooltip)
    ClearButtonTooltip(view.action)
    ClearButtonTooltip(view.topUp)

    for _, drop in ipairs(view.dropdowns) do drop.combo:HideDropdown() end

    selection, picks, inventory, plan = {}, {}, nil, nil
    Reset()
end

-- Take over the keyboard station. Only a fresh visit may start an automatic
-- daily craft, even if the player switches interfaces several times.
ShowAddon = function(enteringStation)
    if stockControls or not AtStation() then return end

    HideStockFragments()
    local controls, keybinds = {}, {}

    for _, control in ipairs({ ALCHEMY.control, PROVISIONER.control }) do
        if not control:IsHidden() then
            controls[#controls + 1] = control
            control:SetHidden(true)
        end
    end

    -- The embedded recipe tab owns its shortcuts until its fade ends.
    for _, group in ipairs({ ALCHEMY.keybindStripDescriptor, PROVISIONER.mainKeybindStripDescriptor }) do
        if KEYBIND_STRIP:HasKeybindButtonGroup(group) then
            keybinds[#keybinds + 1] = group
            KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
        end
    end

    view.fit()
    stockControls, stockKeybinds, useDefaultUI = controls, keybinds, false
    WatchInventory(true)
    view.back:SetHidden(true)
    view.root:SetHidden(false)
    local open, automatic = dailyOptions:Entry(enteringStation)
    local daily = open and lib.DailyWrits.Find(skill, true)

    ChangeMode(daily and "daily" or (open and mode == "daily" and "effects" or mode))

    if daily and automatic and not Busy() and plan.delivery and (not plan.delivery.status or plan.delivery.needsPlain) then
        local top = dailyOptions:Get(skill, "topUpDaily") and not plan.holiday

        if plan.delivery.needsPlain and (not plan.top or plan.top.count == 0) then top = false end

        if #CurrentJobs(top) > 0 then
            PerformAction(top, true)
        elseif plan.ready and (not top or (plan.top and plan.top.count == 0)) then
            local close = dailyOptions:AutoClose(true)

            if close and close() then SCENE_MANAGER:ShowBaseScene() end
        end
    end
end

local function MixerControls(content)
    local panel = wm:CreateControl(nil, content, CT_CONTROL)

    panel:SetAnchorFill(content)
    view.mixer = panel

    local function Type(value)
        poison = value
        Reset()
        Refresh(true)
    end

    local rowY, rowHeight = 136, 30

    view.potion = Button(panel, 24, rowY, 77, rowHeight, "Potions", function() Type(false) end)
    view.poison = Button(panel, 107, rowY, 77, rowHeight, "Poisons", function() Type(true) end)
    view.solvent = Dropdown(panel, "Solvent", 192, rowY, 276, rowHeight)
    view.solvent.combo:SetFont("ZoFontGame")
    local _, search = Edit(panel, 24, 174, 444, "Search effects or reagents", true)

    view.search = search
    search:SetMaxInputChars(100)
    search:SetHandler("OnTextChanged", function()
        if view.changing or not stockControls then return end

        Reset()
        Refresh(true)
    end)

    view.requireEffect = Dropdown(panel, "Require", 24, 213, 215)
    view.excludeEffect = Dropdown(panel, "Exclude", 246, 213, 222)
    local effectDropdown = CreateSearchDropdown({
        prefix = "Effect", noun = "effects", options = EffectOptions, mark = EffectMark, visible = EffectVisible,
        toggle = function(match, combo) ToggleEffect(match.id, combo == view.requireEffect.combo) end,
    })

    view.requireEffect.combo:SetDropdownObject(effectDropdown)
    view.excludeEffect.combo:SetDropdownObject(effectDropdown)
    view.focus = Dropdown(panel, "Focus", 24, 213, 444)
    view.exclude = Dropdown(content, "DailyExclusions", 24, 138, 444)
    view.exclude.combo:SetDropdownObject(CreateSearchDropdown({
        prefix = "Exclusion", noun = "reagents", options = ExclusionOptions, mark = ExclusionMark,
        markLeft = true, toggle = ToggleExclusion,
    }))
    view.exclude.combo:AddItem(view.exclude.combo:CreateItemEntry(exclusionPrompt))
    view.effects = Place(wm:CreateControlFromVirtual(NAME .. "ActiveEffects", panel, "ZO_ScrollList"),
        panel, 24, 251, 458, effectRowHeight)
    ZO_ScrollList_AddDataType(view.effects, 1, NAME .. "ListRow", effectRowHeight, SetupEffectRow)
    view.summary = Label(panel, 24, 248, 444, 37, "", "ZoFontGameSmall", muted)
    view.summary:SetMaxLineCount(2)
    view.summary:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    view.traitKey = Label(panel, 24, 229, 444, 18, "", "ZoFontGameSmall", muted)
    view.clear = Button(panel, 24, 289, 142, 30, "Clear", function()
        if mode == "reagents" then
            picks = {}
        else
            filters, view.effectsDirty = {}, true
        end

        search:SetText("")
        Reset()
        Refresh(true)
    end)

    view.favourites = Button(panel, 172, 289, 142, 30, "Favourites", function()
        favouritesOnly = not favouritesOnly
        Reset()
        Refresh(true)
    end)

    view.effectFilter = Button(panel, 320, 289, 148, 30, "Beneficial only", function()
        settings.hideUnwantedEffects = not settings.hideUnwantedEffects
        Reset()
        Refresh(true)
    end, nil, "Hide recipes with any effects shown in red.")

    view.list = CreateList("Results", 24, 329, 458, 20, false)
    view.noMatches = Label(view.list, 6, 4, 432, 54, "", "ZoFontGame", muted)
    view.noMatches:SetHidden(true)
    view.recipe = Dropdown(content, "Recipe", 526, 220, 302)
    view.reagentWarning = Label(content, 526, 218, 444, 36, "", "ZoFontGame", warning)
    view.reagentWarning:SetHidden(true)
    view.edit = Button(content, 835, 219, 135, 30, "Edit reagents", function()
        if not view.mix then return end

        picks = {}

        for _, id in ipairs(view.mix.formula.ids) do picks[id] = true end

        ChangeMode("reagents")
    end)

    view.dropdowns = { view.recipe, view.solvent, view.requireEffect, view.excludeEffect, view.focus, view.exclude }
end

local function CreateView()
    view = UI.StationFrame({
        name = NAME, settings = settings, minHeight = HEIGHT, title = "Alchemy",
        stock = ALCHEMY, backWidth = 158,
        onReturn = ShowAddon, onDefault = function() RestoreStock(true) end,
    })

    local root = view.root

    local tabs = {
        { "effects", "Recipes", "EsoUI/Art/Crafting/alchemy_tabIcon_solvent_up.dds" },
        { "reagents", "Reagents", "EsoUI/Art/Crafting/alchemy_tabIcon_reagent_up.dds", 126 },
        { "learn", "Learn", "EsoUI/Art/Crafting/smithing_tabIcon_research_up.dds" },
    }
    local tabX = 24

    for _, info in ipairs(tabs) do
        local width = info[4] or FILTER_BUTTON_WIDTH

        view.tabs[info[1]] = Button(root, tabX, 80, width, 32, info[2], function()
            ChangeMode(info[1])
        end, info[3])

        view.tabs[info[1]].texturePath = info[3]
        tabX = tabX + width + 6
    end

    UI.CraftingTabs(root, view.tabs, ChangeMode, {
        furniture = "furniture", daily = "daily", master = "master",
    })

    view.content = wm:CreateControl(nil, root, CT_CONTROL)
    view.content:SetAnchorFill(root)
    local content = view.content

    local function ReturnToFurniture()
        root:SetHidden(false)
        ReloadPage()
    end

    view.previewController = lib.Preview.Create({
        name = NAME, scene = ALCHEMY_SCENE,
        active = function()
            return stockControls and mode == "furniture" and not pending and AtStation()
        end,
        closed = ReturnToFurniture,
        failed = function()
            ReturnToFurniture()
            view.furniture:PreviewFailed()
        end,
    })
    view.furniture = lib.Furniture.Create({
        parent = view.root, name = NAME,
        preview = view.previewController, favourites = favourites,
        keyPrefix = "furniture:", locked = A.Locked,
        active = function()
            return stockControls and mode == "furniture" and AtStation()
        end,
        pending = function() return pending end,
        begin = BeginFurniture,
    })
    MixerControls(content)
    dailyOptions:Create(content, NAME, {
        width = 450, margin = 18, active = function() return stockControls and mode == "daily" end,
        showTooltip = ShowButtonTooltip, clearTooltip = ClearButtonTooltip,
    })
    view.writList = CreateList("Orders", 24, 180, 458, 20, false)
    view.all, view.none = UI.SelectionButtons(content, 24, UI.selectionTop, function()
        selection = plan.available
        ClearReview()
        Refresh(false)
    end, function()
        selection = {}
        ClearReview()
        Refresh(false)
    end)

    view.titleIcon = Icon(content, 526, 144, 38)
    view.title = Label(content, 575, 132, 328, 52, "", "ZoFontWinH3")
    view.title:SetMaxLineCount(2)
    view.title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    view.title:SetMouseEnabled(true)
    view.title:SetHandler("OnMouseEnter", function(control) ShowTooltip(control, view.titleLink) end)
    view.title:SetHandler("OnMouseExit", ClearRowTooltip)
    view.title:SetHandler("OnEffectivelyHidden", ClearRowTooltip)
    view.title:SetHandler("OnMouseUp", function(_, button, inside)
        if inside and button == MOUSE_BUTTON_INDEX_RIGHT and view.titleLink then
            ZO_LinkHandler_InsertLink(view.titleLink)
        end
    end)

    -- Keep the effects on the same baseline when a third reagent adds duration.
    view.subtitle = Label(content, 526, 184, 442, 17, "", "ZoFontGameSmall", muted)
    view.duration = Label(content, 526, 201, 442, 17, "", "ZoFontGameSmall", muted)
    view.deliveryWarning = Label(content, 526, 202, 442, 52, "", "ZoFontGameSmall", warning)
    view.deliveryWarning:SetHidden(true)

    for _, line in ipairs({ view.subtitle, view.duration }) do
        line:SetMaxLineCount(1)
        line:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end

    view.favourite = Button(content, 925, 147, 44, 32, "", function()
        local key = view.selected.favKey

        favourites[key] = not favourites[key] or nil
        ClearReview()
        Refresh(false)
    end, nil, "Add to favourites")

    view.favourite.icon = Icon(view.favourite, 10, 4, 24, FAVOURITE_TEXTURE)
    view.heading = Label(content, 526, 259, 250, 23, "", "ZoFontGameSmall", gold)
    view.countHeading = Label(content, 776, 259, 180, 23, "Needed / available", "ZoFontGameSmall", gold)
    view.countHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.details = CreateList("Details", 526, 286, 451, 142, true)
    local footer = UI.Footer(content, view.root)

    view.status = Label(footer, 0, 0, 440, 37, "", "ZoFontGameSmall", muted)
    view.status:SetMaxLineCount(2)

    -- ESO can strip the newline between the stock and batch counts.
    -- Give the second line its own row, including during confirmation.
    view.statusDetail = Label(footer, 0, 19, 440, 18, "", "ZoFontGameSmall", muted)
    view.statusDetail:SetMaxLineCount(1)
    view.quantityBG, view.quantity = Edit(footer, 0, 49, 50, "1")
    view.quantity:SetTextType(TEXT_TYPE_NUMERIC)
    view.quantity:SetMaxInputChars(5)
    view.quantity:SetHandler("OnTextChanged", function()
        if not view.settingQuantity and stockControls then
            view.defaultQuantity = false
            ClearReview()
            Refresh(false)
        end
    end)

    view.unit = Dropdown(footer, "QuantityUnit", 53, 50, 99)
    view.unit.combo:SetFont("ZoFontGameSmall")
    view.dropdowns[#view.dropdowns + 1] = view.unit

    view.max = Button(footer, 155, 49, 39, 30, "Max", function()
        if result then
            WriteItems(result, result.maximum * result.yield)
            ClearReview()
            Refresh(false)
        end
    end)

    view.max.label:SetFont("ZoFontGameSmall")

    local function Cancel()
        ClearReview()
        Refresh(false)
    end

    local actionWidth = UI.actionWidth

    view.cancel = Button(footer, 202, 45, actionWidth, UI.actionHeight, "Cancel", Cancel)
    view.action = UI.CraftButton(footer, { onClick = function() PerformAction(false) end })
    view.topUp = UI.CraftButton(footer, { x = 0, width = 194, text = "Top up stacks",
        onClick = function() PerformAction(true) end })
    view.confirmation = UI.DailyConfirmation(footer, {
        action = view.action, cancel = view.cancel, topUp = view.topUp, status = view.status, onCancel = Cancel,
    })
    view.message = Label(footer, 0, 89, 442, 30, "", "ZoFontGameSmall", gold)
    WriteQuantity(1)
end

-- Merge legacy character lists once per account. Preserve deliberate
-- removals on subsequent loads and keep the original profiles intact.
local function LoadAccountLists()
    local account = ZO_SavedVars:NewAccountWide(NAME .. "SavedVariables", 1, nil, {})

    favourites, excluded = {}, {}
    local haveExclusions = false

    local function Merge(profile)
        if type(profile.favourites) == "table" then
            for key, value in pairs(profile.favourites) do
                if type(key) == "string" and value == true then favourites[key] = true end
            end
        end

        if type(profile.excluded) == "table" then
            for id, value in pairs(profile.excluded) do
                if A.data[id] and value == true then excluded[id] = true end
            end

            -- An initialised list can be deliberately empty.
            if profile == account or profile.dailyExclusionsInitialised == true then haveExclusions = true end
        end
    end

    Merge(account)

    if account.listsMerged ~= true then
        -- Include characters that haven't logged in since the update.
        -- Leave their original lists intact, but never re-import a removal.
        local profiles = LFAlchemistSavedVariables.Default[GetDisplayName()]

        for key, profile in pairs(profiles) do
            if key ~= "$AccountWide" and type(profile) == "table" then Merge(profile) end
        end
    end

    if not haveExclusions then
        for _, id in ipairs(defaultExclusions) do excluded[id] = true end
    end

    account.favourites, account.excluded = favourites, excluded
    account.listsMerged = true
end

-- Validate the current character's preferences, then register the shared
-- writ handlers and optional settings panel.
local function LoadSettings()
    settings = ZO_SavedVars:NewCharacterIdSettings(NAME .. "SavedVariables", 1, nil,
        { position = {}, height = HEIGHT, markCompleted = true })
    LoadAccountLists()

    if type(settings.position) ~= "table" then settings.position = {} end

    for _, field in ipairs({ "water", "oil", "learnwater", "learnoil" }) do
        local id = settings[field]

        if type(id) ~= "number" or id <= 0 or id > 2147483647 or id % 1 ~= 0 then settings[field] = nil end
    end

    for _, axis in ipairs({ "x", "y" }) do
        local n = settings.position[axis]

        if type(n) ~= "number" or not (math.abs(n) < 100000) then settings.position[axis] = nil end
    end

    if type(settings.height) ~= "number" or not (settings.height >= HEIGHT and settings.height < 100000) then
        settings.height = HEIGHT
    end

    if type(settings.markCompleted) ~= "boolean" then settings.markCompleted = true end
    settings.hideUnwantedEffects = settings.hideUnwantedEffects == true

    if settings.quantityUnit ~= "items" and settings.quantityUnit ~= "target" then
        settings.quantityUnit = "batches"
    end

    local topUp = {
        label = "Keep full stacks", key = "topUpDaily", requires = 2, action = "craft",
        tooltip = "Automatically top up potions and poisons to 100 in your backpack. "
            .. "You may end up with slightly fewer than 100 because each craft makes a fixed number of items. "
            .. "For example, if you make 16 poisons at a time, you'll end up with 96 from an empty stack.",
    }

    -- The HUD queries the station for busy and missing-materials flags.
    -- Keep this read-only because drawing the daily tab refreshes the HUD.
    local function StationStatus()
        if not stockControls or mode ~= "daily" or not plan then return false, false end

        return pending ~= nil, not plan.ready and plan.index ~= nil and plan.problem ~= nil
    end

    dailyOptions = lib.DailyWrits.Options({ settings = settings, skill = skill, extras = { topUp } })
    dailyOptions:Register(skill, {
        station = StationStatus,
        requirement = A.DailyRequirement,
        deliveryCheck = A.CheckDelivery,
    })

    settings.reorderWritPotions = settings.reorderWritPotions == true
    local updateOrder = A.WatchWritPotions(settings.reorderWritPotions, ScheduleRefresh)

    settings.debugHandIns = settings.debugHandIns == true
    local debugHandIns = A.DebugHandIns(settings.debugHandIns)
    local markers = A.Markers(settings)

    lib.DailyWrits.RegisterSettings(NAME, dailyOptions, {
        type = "checkbox", default = true,
        tooltip = "Show a green tick on sealed alchemy writs when you have enough matching potions or poisons.",
        getFunc = function() return settings.markCompleted end,
        setFunc = function(value)
            settings.markCompleted = value
            markers()
        end,
    }, {
        {
            type = "checkbox", name = "Reorder writ potions", default = false,
            tooltip = "Move matching CP 150 potion stacks in your backpack so the plain potion has the highest slot, "
                .. "even away from a station. Tests suggest this can help you avoid handing in the wrong potion, "
                .. "but there's no guarantee.",
            getFunc = function() return settings.reorderWritPotions end,
            setFunc = function(value)
                settings.reorderWritPotions = value == true
                updateOrder(settings.reorderWritPotions)
            end,
        },
        {
            type = "checkbox", name = "Debug alchemy hand-ins", default = false,
            tooltip = "Show a chat message if a daily writ uses a potion with more than one effect.",
            getFunc = function() return settings.debugHandIns end,
            setFunc = function(value)
                settings.debugHandIns = value == true
                debugHandIns(settings.debugHandIns)
            end,
        },
    })
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end

    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    LoadSettings()
    CreateView()
    local opening

    ALCHEMY_SCENE:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING and AtStation() then
            HideStockFragments()
        elseif state == SCENE_SHOWN then
            local token = {}

            opening = token
            zo_callLater(function()
                if opening == token and not useDefaultUI then ShowAddon(true) end
            end, 0)
        elseif state == SCENE_HIDING then
            opening = nil
            RestoreStock(false)
        elseif state == SCENE_HIDDEN then
            RestoreStockFragments(false)
        end
    end)

    SLASH_COMMANDS["/lfalchemist"] = function()
        if stockControls then
            RestoreStock(true)
        elseif AtStation() then
            ShowAddon(false)
        else
            d("LFAlchemist: Open an alchemy station in keyboard mode.")
        end
    end

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, view.fit)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        if not ALCHEMY_SCENE:IsShowing() then return end

        if IsInGamepadPreferredMode() then
            if stockControls then
                RestoreStock(true)
                useDefaultUI = false
            else
                RestoreStockFragments(true)
            end

            view.back:SetHidden(true)
        elseif useDefaultUI then
            view.back:SetHidden(false)
        else
            ShowAddon(false)
        end
    end)

    local function RecipeLearned()
        view.furniture:Invalidate()

        if mode == "furniture" then ScheduleRefresh() end
    end

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RECIPE_LEARNED, RecipeLearned)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_MULTIPLE_RECIPES_LEARNED, RecipeLearned)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_TRAIT_LEARNED, ScheduleRefresh)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_NON_COMBAT_BONUS_CHANGED, ScheduleRefresh)

    local function QuestChanged()
        if mode == "daily" or mode == "master" then ScheduleRefresh() end
    end

    for _, event in ipairs({ EVENT_QUEST_ADDED, EVENT_QUEST_REMOVED, EVENT_QUEST_ADVANCED,
        EVENT_QUEST_CONDITION_COUNTER_CHANGED, EVENT_QUEST_LIST_UPDATED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, QuestChanged)
    end

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function(_, trade)
        if pending and pending.mode == "furniture" and (trade == skill or trade == CRAFTING_TYPE_PROVISIONING) then
            Finish(pending, "Crafting finished.")
        elseif trade ~= skill or not A.channel:Complete() then
            ScheduleRefresh()
        end
    end)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, reason)
        local message = GetString("SI_TRADESKILLRESULT", reason)

        if pending and pending.mode == "furniture" then
            Finish(pending, message)
        else
            A.channel:Fail(message)
        end
    end)

    local function UpdateAction()
        if not stockControls or view.previewController:IsActive() then return end

        if mode == "furniture" then
            view.furniture:UpdateAction()
        elseif not pending then
            Refresh(false)
        end
    end

    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", UpdateAction)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", function()
        if stockControls then zo_callLater(UpdateAction, 0) end
    end)
end)
