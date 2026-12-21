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

local extraction = {}
LibLFCrafting.Extraction = extraction

local FitsBatch = LibLFCrafting.Deconstruction.Fits

local function GlyphTypes()
    return {
        { id = 0, label = "All types", icon = "EsoUI/Art/Inventory/inventory_tabIcon_all_up.dds" },
        { id = ITEMTYPE_GLYPH_ARMOR, label = "Armor", icon = "EsoUI/Art/Inventory/inventory_tabIcon_armor_up.dds" },
        { id = ITEMTYPE_GLYPH_WEAPON, label = "Weapon", icon = "EsoUI/Art/Inventory/inventory_tabIcon_weapons_up.dds" },
        { id = ITEMTYPE_GLYPH_JEWELRY, label = "Jewelry", icon = "EsoUI/Art/Crafting/jewelry_tabIcon_icon_up.dds" },
    }
end

-- Return eligible glyphs grouped by link and source, with count and
-- locations for each group. Set bank to include both banks. The optional
-- eligible(bag, slot) applies station rules before protection checks.
function extraction.Scan(bank, eligible, protection)
    local typeLabels = {}

    for _, info in ipairs(GlyphTypes()) do typeLabels[info.id] = info.label end

    local groups, extractions = {}, {}
    local bags = bank and { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK } or { BAG_BACKPACK }
    local slots = SHARED_INVENTORY:GenerateFullSlotData(nil, unpack(bags))

    for _, entry in pairs(slots) do
        local bag, slot = entry.bagId, entry.slotIndex
        local itemType = GetItemType(bag, slot)

        if itemType ~= 0 and typeLabels[itemType] and (not eligible or eligible(bag, slot)) then
            local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
            local uid = GetItemUniqueId(bag, slot)
            local id = uid and Id64ToString(uid)
            local count = GetSlotStackSize(bag, slot)

            if count > 0 and id and id ~= "0" and not LibLFCrafting.Deconstruction.GlyphProtected(bag, slot, link, protection) then
                local banked = bag ~= BAG_BACKPACK
                local key = link .. (banked and ":bank" or ":backpack")
                local glyph = groups[key]

                if not glyph then
                    local crafted = IsItemLinkCrafted(link)
                    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))

                    glyph = {
                        key = key, name = name, link = link, icon = GetItemLinkInfo(link),
                        quality = GetItemDisplayQuality(bag, slot), type = itemType, count = 0,
                        crafted = crafted, banked = banked, locations = {},
                        search = zo_strlower(name .. " " .. typeLabels[itemType]),
                        subtitle = typeLabels[itemType] .. (crafted and " · Crafted" or " · Looted") .. (banked and " · Bank" or ""),
                    }
                    groups[key] = glyph
                    extractions[#extractions + 1] = glyph
                end

                glyph.count = glyph.count + count
                glyph.locations[#glyph.locations + 1] = { bag = bag, slot = slot, count = count, id = id }
            end
        end
    end

    for _, glyph in ipairs(extractions) do
        table.sort(glyph.locations, function(a, b)
            if a.bag == b.bag then
                return a.slot < b.slot
            end

            return a.bag < b.bag
        end)
    end

    table.sort(extractions, function(a, b)
        if a.name == b.name then return a.key < b.key end

        return a.name < b.name
    end)

    return extractions
end

-- An oversized group can be extracted on its own using the quantity field.
-- Count its slots in the same order as ExtractionPlan.
local function SingleGroupLimit(glyph)
    local total, slots = 0, 0

    for _, location in ipairs(glyph.locations) do
        if not FitsBatch(slots + 1, total + 1) then break end

        slots = slots + 1
        total = math.min(total + location.count, MAX_ITERATIONS_PER_DECONSTRUCTION)
    end

    return total, slots
end

-- Take complete groups in display order, stopping at the first that won't fit.
-- Without a selection this gives the first batch of visible glyphs.
local function ExtractionBatch(visibleEntries, selection)
    local batch, total, slots = {}, 0, 0

    for _, glyph in ipairs(visibleEntries) do
        if not selection or selection[glyph.key] then
            if not FitsBatch(slots + #glyph.locations, total + glyph.count) then
                if #batch == 0 then
                    total, slots = SingleGroupLimit(glyph)

                    if total > 0 then batch[1] = glyph end
                end

                break
            end

            batch[#batch + 1] = glyph
            total = total + glyph.count
            slots = slots + #glyph.locations
        end
    end

    return batch, total, slots
end

local function BatchKeys(batch)
    local keys = {}

    for _, glyph in ipairs(batch) do keys[glyph.key] = true end

    return keys
end

-- Return the slot plan and item count. Only a single selected group
-- uses the requested quantity. Multiple groups consume whole stacks.
local function ExtractionPlan(batch, total, quantity)
    local count = #batch == 1 and math.min(quantity, total) or total
    local plan = {}

    for _, glyph in ipairs(batch) do
        local remaining = #batch == 1 and count or glyph.count

        for _, location in ipairs(glyph.locations) do
            local quantity = math.min(location.count, remaining)

            plan[#plan + 1] = { key = glyph.key, location = location, quantity = quantity }
            remaining = remaining - quantity

            if remaining == 0 then
                break
            end
        end
    end

    return plan, count
end

-- A partial extraction still needs the same source stack and full count.
local function SameExtraction(before, after)
    if #before ~= #after then
        return false
    end

    for i, item in ipairs(after) do
        local old = before[i]
        local a, b = old.location, item.location

        if old.key ~= item.key or old.quantity ~= item.quantity
            or a.bag ~= b.bag or a.slot ~= b.slot or a.count ~= b.count or a.id ~= b.id then
            return false
        end
    end

    return true
end

local function RestoreScroll(list, before, after, height, offset)
    -- The same group can span different stacks after a rescan. Anchor to
    -- its source and link, or the nearest surviving group if it disappeared.
    local positions = {}

    for i, item in ipairs(after) do positions[item.key] = i end

    local top = math.floor(offset / height) + 1
    local target = 0

    for distance = 0, math.max(top - 1, #before - top) do
        local below, above = before[top + distance], before[top - distance]
        local index = (below and positions[below.key]) or (above and positions[above.key])

        if index then
            target = (index - 1) * height + offset % height
            break
        end
    end

    -- ScrollRelative otherwise measures from the end of a running animation.
    if list.animationTarget then list.timeline:Stop() end

    ZO_ScrollList_ScrollRelative(list, target - ZO_ScrollList_GetScrollValue(list), nil, true)
end

-- Return a glyph panel under window with control names prefixed by name.
-- Supply host.active(), pending(), bank(), setBank(value) and optionally
-- eligible(bag, slot) as for Scan. bank() reads the saved bank preference.
-- Mark the request pending in host.begin() before ESO can report a result.
-- Handle submission errors in host.failed(message).
-- Pass UI.GlyphTypeSelector as host.typeSelector for the segmented filter.
--
-- The shared ui factories take (parent, x, y, width, height) followed by
-- fill for Panel, text/font/colour for Label or text/onClick/texture for
-- Button. Place takes the control first and returns it. Icon takes
-- (parent, x, y, size, texture). SetButton(button, selected, enabled)
-- should delegate craft buttons to SetCraftEnabled. Supply idle and active
-- as RGBA arrays and muted and gold as colour objects.
function extraction.Create(host)
    local window, name = host.parent, host.name
    local protection = LibLFCrafting.FCOIS(name)
    local ui = LibLFCrafting.UI.PanelStyle(host.ui)
    local wm = WINDOW_MANAGER
    local NAME = name .. "Extract"
    local Place, Panel, Button, SetButton, Label, Icon = ui.Place, ui.Panel, ui.Button, ui.SetButton, ui.Label, ui.Icon
    local idle, active, muted, gold, transparent = ui.idle, ui.active, ui.muted, ui.gold, { 0, 0, 0, 0 }

    local root = wm:CreateControl(NAME .. "Panel", window, CT_CONTROL)
    root:SetAnchorFill(window)
    root:SetHidden(true)

    local view, panel = {}, {}
    local glyphType, quality, crafted = 0, nil, false
    local items, visible, checked, batch = {}, {}, {}, {}
    local limit, slots, review, shown = 0, 0, nil, false
    local Refresh, resetting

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

    local function Dropdown(parent, name, x, y, width, entries, selectedIndex, onSelect)
        local control = Place(wm:CreateControlFromVirtual(NAME .. name, parent, "ZO_ComboBox"), parent, x, y, width, 28)
        local combo = ZO_ComboBox_ObjectFromContainer(control)
        local backdrop = Panel(control, 0, 0, width, 28, idle)
        control:GetNamedChild("BG"):SetHidden(true)

        combo:SetMouseOverCallbacks(function()
            backdrop:SetCenterColor(unpack(active))
        end, function()
            backdrop:SetCenterColor(unpack(idle))
        end)

        do
            local popup = wm:CreateControlFromVirtual(NAME .. "DropdownPopup", GuiRoot, "ZO_ComboBoxDropdown_Keyboard_Template")
            popup:GetNamedChild("BG"):SetHidden(true)

            local popupBackdrop = Panel(popup, 0, 0, 0, 0, idle)
            popupBackdrop:ClearAnchors()
            popupBackdrop:SetAnchorFill()
            view.dropdown = popup.object
        end

        combo:SetDropdownObject(view.dropdown)
        combo:SetSortsItems(false)

        for i, text in ipairs(entries) do
            local entry = combo:CreateItemEntry(text, function() onSelect(i) end)
            combo:AddItem(entry)
        end

        combo:SelectItemByIndex(selectedIndex, true)

        return combo
    end

    local function Quantity()
        return math.max(1, math.floor(tonumber(view.quantity:GetText()) or 1))
    end

    local function WriteQuantity(value)
        view.settingQuantity = true
        view.quantity:SetText(tostring(value))
        view.settingQuantity = false
    end

    local function ClearReview()
        review = nil
        view.message:SetText("")
    end

    local function ListData(list, entries, reset)
        local data = ZO_ScrollList_GetDataList(list)
        ZO_ClearNumericallyIndexedTable(data)

        for _, entry in ipairs(entries) do
            -- ESO writes a dataEntry back-reference. Give the review its
            -- own row data so it cannot replace the inventory row's entry.
            if list == view.details then
                entry = { key = entry.key, name = entry.name, subtitle = entry.subtitle, link = entry.link,
                    icon = entry.icon, quality = entry.quality, count = entry.count }
            end

            data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, entry)
        end

        ZO_ScrollList_Commit(list)

        if reset then
            ZO_ScrollList_ResetToTop(list)
        end
    end

    -- Allow a partial group only when it is the sole selection.
    local function Toggle(glyph)
        if not shown or host.pending() then return end

        ClearReview()

        if checked[glyph.key] then
            checked[glyph.key] = nil
        elseif #batch > 0 and not FitsBatch(slots + #glyph.locations, limit + glyph.count) then
            Refresh()
            view.message:SetText("That would exceed the limit for one batch.")
            return
        else
            checked[glyph.key] = true
        end

        Refresh(false, true)
    end

    local function ClearItem(row)
        if ItemTooltip:GetOwner() == row then ClearTooltip(ItemTooltip) end
    end

    -- Both lists toggle the same group by key. Detail rows omit the checkbox.
    local function CreateList(suffix, x, y, width, bottom, height, detail)
        local list = wm:CreateControlFromVirtual(NAME .. suffix, root, "ZO_ScrollList")
        list:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
        list:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, x, -bottom)
        list:SetWidth(width)

        local contents = list:GetNamedChild("Contents")

        ZO_ScrollList_AddDataType(list, 1, name .. "ListRow", height, function(row, glyph)
            if not row.fill then
                local w, left = contents:GetWidth(), detail and 44 or 70

                row:SetHeight(height)
                row.fill = Panel(row, 0, 0, w, height - 1, transparent)
                row.fill:SetEdgeColor(0, 0, 0, 0)

                if not detail then row.checkbox = Icon(row, 8, 10, 20) end

                row.icon = Icon(row, left - 34, (height - 25) / 2, 25)
                row.nameLabel = Label(row, left, 0, w - left - 68, 22)
                row.subtitle = Label(row, left, 20, w - left - 68, 14, "", "ZoFontGameSmall", muted)

                for _, label in ipairs({ row.nameLabel, row.subtitle }) do
                    label:SetMaxLineCount(1)
                    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
                end

                row.value = Label(row, w - 60, 0, 52, height, "", "ZoFontGameSmall", muted)
                row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

                row:SetHandler("OnMouseEnter", function(control)
                    control.fill:SetCenterColor(unpack(active))
                    InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
                    ItemTooltip:SetLink(control.data.link)
                end)

                row:SetHandler("OnMouseExit", function(control)
                    control.fill:SetCenterColor(unpack(control.highlight and active or transparent))
                    ClearItem(control)
                end)

                row:SetHandler("OnEffectivelyHidden", ClearItem)

                row:SetHandler("OnMouseUp", function(control, button, inside)
                    if not inside then return end

                    if button == MOUSE_BUTTON_INDEX_LEFT then
                        Toggle(control.data)
                    elseif button == MOUSE_BUTTON_INDEX_RIGHT then
                        ZO_LinkHandler_InsertLink(control.data.link)
                    end
                end)
            end

            if row.data ~= glyph then ClearItem(row) end

            row.data = glyph
            row.highlight = not detail and checked[glyph.key]
            row.fill:SetCenterColor(unpack(row.highlight and active or transparent))

            if row.checkbox then
                row.checkbox:SetTexture(row.highlight and "EsoUI/Art/Buttons/checkbox_checked.dds"
                    or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
            end

            row.icon:SetTexture(glyph.icon)
            row.nameLabel:SetText(glyph.name)
            row.nameLabel:SetColor(GetItemQualityColor(glyph.quality):UnpackRGBA())
            row.subtitle:SetText(glyph.subtitle)
            row.value:SetText(tostring(detail and #batch == 1 and math.min(Quantity(), limit) or glyph.count))
        end)

        ZO_ScrollList_AddCommitOnHeightChange(list)

        return list
    end

    -- Update enabled controls after crafting state changes without rescanning.
    function panel:UpdateAction()
        if not shown then return end

        local busy = host.pending()

        SetButton(view.action, true, limit > 0 and not busy and not ZO_CraftingUtils_IsPerformingCraftProcess())
        SetButton(view.clear, false, #batch > 0 and not busy)
        SetButton(view.select, false, view.select.available and not busy)
        SetButton(view.max, false, limit > 0 and not busy)
        view.quantity:SetEditEnabled(not busy)
    end

    local function Detail()
        local single = #batch == 1
        local count = single and math.min(Quantity(), limit) or limit
        if single and not view.quantity:HasFocus() and Quantity() ~= count then WriteQuantity(count) end

        view.title:SetText(count > 0 and "Review extraction" or "Select glyphs to extract")
        view.subtitle:SetText(count > 0 and string.format("%d selected · %d glyphs", #batch, count)
            or "Choose individual stacks or select visible glyphs.")
        view.warning:SetText(count > 0 and "Extraction consumes these glyphs." or "")
        view.status:SetText(single and limit < batch[1].count and
            ("Batch limit · " .. limit .. " of " .. batch[1].count .. " glyphs") or "")
        view.quantityBG:SetHidden(not single)
        view.quantityLabel:SetHidden(not single)
        view.max:SetHidden(not single)
        view.confirmation(review)

        local label = count == 0 and "Extract" or string.format("%s %d", review and "Confirm extract" or "Extract", count)

        ui.SetActionText(view.action, label, true)
        panel:UpdateAction()

        if host.pending() then ui.Working(view.action) end
    end

    -- Refilter and trim the selection to one batch. Reset scroll positions
    -- and the single-group quantity independently.
    Refresh = function(reset, resetQuantity)
        local previous, selected = visible, batch
        local left = ZO_ScrollList_GetScrollValue(view.list)
        local right = ZO_ScrollList_GetScrollValue(view.details)
        local query = zo_strlower(view.search:GetText())
        visible = {}

        for _, glyph in ipairs(items) do
            if (glyphType == 0 or glyph.type == glyphType) and (not quality or glyph.quality == quality)
                and (crafted or not glyph.crafted) and glyph.search:find(query, 1, true) then
                visible[#visible + 1] = glyph
            end
        end

        batch, limit, slots = ExtractionBatch(visible, checked)
        checked = BatchKeys(batch)

        if resetQuantity or #batch ~= #selected then WriteQuantity(#batch == 1 and limit or 1) end

        local first = ExtractionBatch(visible)

        view.select.limited = #first < #visible
        view.select.label:SetText(ui.SelectVisibleLabel(#first, #visible))
        view.select.available = #first ~= #batch

        for _, glyph in ipairs(first) do
            if not checked[glyph.key] then view.select.available = true end
        end

        view.empty:SetHidden(#visible > 0)
        SetButton(view.bank, host.bank())
        SetButton(view.crafted, crafted)

        for id, button in pairs(view.types) do SetButton(button, glyphType == id) end

        Detail()
        ListData(view.list, visible, reset)
        ListData(view.details, batch, reset)

        if not reset then
            RestoreScroll(view.list, previous, visible, 41, left)
            RestoreScroll(view.details, selected, batch, 35, right)
        end
    end

    local function Scan()
        items = extraction.Scan(host.bank(), host.eligible, protection)
    end

    -- Rescan on inventory changes. Keep confirmation only if the same
    -- quantities would come from the same stacks.
    function panel:Refresh()
        if not shown then return end

        Scan()
        Refresh()

        if review and not SameExtraction(review, ExtractionPlan(batch, limit, Quantity())) then
            review = nil
            Detail()
            view.message:SetText("Inventory changed. Review the updated selection.")
        end
    end

    -- After clearing the pending request, show the result message. Pass
    -- true to clear the selection, otherwise recheck it against inventory.
    function panel:Finish(message, clear)
        if not shown then return end

        if clear then
            review, checked = nil, {}
        end

        self:Refresh()
        view.message:SetText(message or "")
    end

    -- Review a fresh slot plan or submit it if it still matches the last click.
    local function ReviewOrExtract()
        if not shown or not host.active() or host.pending() or ZO_CraftingUtils_IsPerformingCraftProcess() then return end

        -- Rescan even when the delayed inventory update hasn't fired yet.
        Scan()
        Refresh()

        local plan, count = ExtractionPlan(batch, limit, Quantity())

        if count == 0 or not FitsBatch(#plan, count) then
            review = nil
            Detail()
            view.message:SetText("Inventory changed. Select glyphs to extract.")
            return
        end

        if not (review and SameExtraction(review, plan)) then
            local changed = review ~= nil

            review = plan
            Detail()
            view.message:SetText(changed and "Inventory changed. Review the updated selection." or "")
            return
        end

        review = nil
        PrepareDeconstructMessage()

        for _, item in ipairs(plan) do
            local location = item.location

            if not AddItemToDeconstructMessage(location.bag, location.slot, item.quantity) then
                PrepareDeconstructMessage()
                Detail()
                view.message:SetText("ESO rejected a selected stack. Review the selection and try again.")
                return
            end
        end

        -- Install the host's pending request before ESO can deliver a result.
        host.begin()
        Detail()
        view.message:SetText("Extracting glyphs…")

        if not SendDeconstructMessage() and host.pending() then
            host.failed("ESO rejected the extraction request.")
        end
    end

    local function ChangeFilter()
        ClearReview()
        Refresh()
    end

    local function ResetFilters()
        resetting = true
        glyphType, quality, crafted = 0, nil, false
        view.quality:SelectItemByIndex(1, true)
        view.search:SetText("")
        resetting = false
    end

    local _, search = Edit(root, 24, 136, 336, "Search owned glyphs", true)

    view.search = search
    search:SetMaxInputChars(100)
    search:SetHandler("OnTextChanged", function() if shown and not resetting then ChangeFilter() end end)

    Button(root, 368, 136, 98, 30, "Reset", function()
        ClearReview()
        ResetFilters()
        Refresh(true)
    end)

    local types = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 173, 442, 31)

    local function SelectType(id)
        glyphType = id
        ChangeFilter()
    end

    if host.typeSelector then
        view.types = host.typeSelector(types, SelectType)
    else
        view.types = {}

        for index, glyph in ipairs(GlyphTypes()) do
            view.types[glyph.id] = Button(types, (index - 1) * 112, 0, 106, 31, glyph.label, function()
                SelectType(glyph.id)
            end, glyph.icon)
        end
    end

    local filters = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 214, 442, 66)
    local qualities = { ITEM_DISPLAY_QUALITY_NORMAL, ITEM_DISPLAY_QUALITY_MAGIC, ITEM_DISPLAY_QUALITY_ARCANE,
        ITEM_DISPLAY_QUALITY_ARTIFACT, ITEM_DISPLAY_QUALITY_LEGENDARY }
    local labels = { "Any quality" }

    for i, label in ipairs({ "Normal", "Fine", "Superior", "Epic", "Legendary" }) do
        labels[i + 1] = GetItemQualityColor(qualities[i]):Colorize(label)
    end

    view.quality = Dropdown(filters, "Quality", 0, 0, 151, labels, 1, function(index)
        quality = qualities[index - 1]
        ChangeFilter()
    end)

    view.crafted = Button(filters, 159, 0, 148, 28, "Show crafted", function()
        crafted = not crafted
        ChangeFilter()
    end)

    view.bank = Button(filters, 315, 0, 127, 28, "Include bank", function()
        host.setBank(not host.bank())
        Scan()
        ChangeFilter()
    end)

    view.select, view.clear = ui.SelectionButtons(filters, 0, 36, function()
        checked = BatchKeys(ExtractionBatch(visible))
        ClearReview()
        Refresh(false, true)

        if view.select.limited then
            view.message:SetText("One batch selected. Review the remaining glyphs afterwards.")
        end
    end, function()
        checked = {}
        ClearReview()
        Refresh(false, true)
    end, 442, ui.SelectVisibleLabel(0, 0))

    Label(root, 26, 285, 300, 18, "Glyph", "ZoFontGameSmall", muted)
    Label(root, 366, 285, 100, 18, "Available", "ZoFontGameSmall", muted):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.list = CreateList("Items", 24, 308, 458, 20, 41, false)
    view.empty = Label(view.list, 4, 4, 430, 32, "No matches.", nil, muted)
    view.title = Label(root, 526, 136, 442, 44, "", "ZoFontWinH3", gold)
    view.subtitle = Label(root, 526, 182, 442, 26, "", nil, muted)
    view.warning = Label(root, 526, 210, 442, 26, "")
    view.details = CreateList("Details", 526, 244, 450, 139, 35, true)

    local footer = ui.Footer(root, root)
    view.status = Label(footer, 0, 0, 440, 37, "", "ZoFontGameSmall", muted)
    view.quantityLabel = Label(footer, 0, 49, 68, 30, "Quantity", "ZoFontGameSmall", muted)
    view.quantityBG, view.quantity = Edit(footer, 67, 49, 53, "1")
    view.quantity:SetTextType(TEXT_TYPE_NUMERIC)
    view.quantity:SetMaxInputChars(5)

    view.quantity:SetHandler("OnTextChanged", function()
        if shown and not view.settingQuantity then
            ClearReview()
            Detail()
            ZO_ScrollList_RefreshVisible(view.details)
        end
    end)

    view.quantity:SetHandler("OnFocusLost", function() WriteQuantity(math.min(Quantity(), math.max(1, limit))) end)

    view.max = Button(footer, 125, 49, 57, 30, "Max", function()
        ClearReview()
        WriteQuantity(limit)
        Detail()
        ZO_ScrollList_RefreshVisible(view.details)
    end)

    view.cancel = Button(footer, 202, 45, ui.actionWidth, ui.actionHeight, "Cancel", function()
        ClearReview()
        Detail()
    end)

    view.action = ui.CraftButton(footer, {
        button = Button, text = "Extract", onClick = ReviewOrExtract, texture = ui.deconstructIcon,
    })
    view.confirmation = ui.Confirmation(footer, view.action, view.cancel, 202, 45, 3, view.status)
    view.message = Label(footer, 0, 85, 442, 34, "", "ZoFontGameSmall", gold)

    -- Scan on entry and reset both scroll positions and the quantity.
    function panel:Show()
        ClearReview()
        shown = true
        Scan()
        Refresh(true, true)
        root:SetHidden(false)
    end

    -- Clear the selection and search on tab changes. Pass true on station
    -- exit to reset the other filters as well.
    function panel:Hide(reset)
        shown = false
        root:SetHidden(true)
        view.quality:HideDropdown()
        view.search:LoseFocus()
        view.quantity:LoseFocus()

        if reset then
            ResetFilters()
        else
            view.search:SetText("")
        end

        ClearReview()
        items, visible, checked, batch = {}, {}, {}, {}
        limit, slots = 0, 0
        ListData(view.list, {}, true)
        ListData(view.details, {}, true)
    end

    protection:Watch(window, function()
        if shown and not host.pending() then panel:Finish("", true) end
    end)

    return panel
end
