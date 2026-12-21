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

local furniture = LibLFCrafting.Furniture
local star = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local transparent = { 0, 0, 0, 0 }

local function ListData(list, entries, reset)
    local data = ZO_ScrollList_GetDataList(list)
    ZO_ClearNumericallyIndexedTable(data)

    for _, entry in ipairs(entries) do
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, entry)
    end

    ZO_ScrollList_Commit(list)

    if reset then ZO_ScrollList_ResetToTop(list) end
end

-- Describe what prevents crafting or limits the maximum batch size.
local function LimitText(entry)
    if entry.maximum == 0 then return table.concat(entry.limits, " · ") end

    local text = "Can craft up to " .. entry.maximum

    if entry.limitReason and entry.limitReason == CRAFTING_RESULT_INVENTORY_FULL then
        return text .. " · Limited by backpack space"
    end

    for _, m in ipairs(entry.materials) do
        if math.floor(m.available / m.needed) == entry.maximum then
            return text .. " · Limited by " .. m.name
        end
    end

    if entry.limitReason and entry.limitReason ~= CRAFTING_RESULT_CRAFT_SUCCESS
        and entry.limitReason ~= CRAFTING_RESULT_NO_RESULT then
        local message = GetString("SI_TRADESKILLRESULT", entry.limitReason)

        if message ~= "" then return text .. " · " .. message end
    end

    local slots = GetNumBagFreeSlots(BAG_BACKPACK)
    return text .. string.format(" · ESO batch limit (%d free backpack %s)", slots, slots == 1 and "slot" or "slots")
end

-- Snapshot the quantity and usable counts for confirmation. The catalogue
-- keeps the recipe fixed but refreshes ingredient stock in place.
local function ReviewBatch(entry, count)
    local review = { entry = entry, count = count, maximum = entry.maximum, available = {} }

    for i, material in ipairs(entry.materials) do
        review.available[i] = material.available
    end

    return review
end

local function SameBatch(review, entry, count)
    if not review or review.entry ~= entry or review.count ~= count or review.maximum ~= entry.maximum then
        return false
    end

    for i, material in ipairs(entry.materials) do
        if review.available[i] ~= material.available then return false end
    end

    return true
end

local function ClearItem(control)
    if ItemTooltip:GetOwner() == control then ClearTooltip(ItemTooltip) end
end

local function ShowItem(control)
    if not control.data then return end

    InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
    ItemTooltip:SetLink(control.data.link)
end

-- Return a furnishing panel under window with name as its control prefix.
-- Optional ui overrides the shared control factories and colours.
-- The host supplies a Preview controller in preview, a writable favourites
-- table, active() and pending(). Mark the request pending in begin(entry).
-- Optional keyPrefix namespaces favourite keys and locked(bag, slot)
-- limits usable stock as in Furniture.Build.
-- Set fitButtonCaptions to fit the preview label at the normal font size.
function furniture.Create(host)
    local window, name = host.parent, host.name
    local ui = LibLFCrafting.UI.PanelStyle(host.ui)
    local wm, prefix = WINDOW_MANAGER, name .. "Furniture"
    local Place, Panel, Button, SetButton, Label, Icon = ui.Place, ui.Panel, ui.Button, ui.SetButton, ui.Label, ui.Icon
    local idle, active, muted, gold, warning = ui.idle, ui.active, ui.muted, ui.gold, ui.warning

    local root = wm:CreateControl(prefix .. "Panel", window, CT_CONTROL)
    root:SetAnchorFill(window)
    root:SetHidden(true)

    local view, panel = {}, {}
    local skill, entries, selected, filter, review, resetting, editing
    local Draw

    local function Line(parent, x, y, width, height, text, font, colour)
        local label = Label(parent, x, y, width, height, text, font, colour)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

        return label
    end

    -- Cancel review on a filter edit. Ignore callbacks while rebuilding menus.
    local function Change(reset)
        if resetting or not skill or host.preview:IsActive() then return end

        review = nil
        view.message:SetText("")

        if entries then
            Draw(reset)
        else
            panel:Refresh(reset)
        end
    end

    local function Dropdown(key, x, width)
        Line(root, x, 171, width, 20, key, "ZoFontGameSmall", muted)

        local control = Place(wm:CreateControlFromVirtual(prefix .. key, root, "ZO_ComboBox"), root, x, 191, width, 28)
        local combo = ZO_ComboBox_ObjectFromContainer(control)
        local backdrop = Panel(control, 0, 0, width, 28, idle)
        control:GetNamedChild("BG"):SetHidden(true)

        combo:SetMouseOverCallbacks(function()
            backdrop:SetCenterColor(unpack(active))
        end, function()
            backdrop:SetCenterColor(unpack(idle))
        end)

        if not view.dropdown then
            local popup = wm:CreateControlFromVirtual(prefix .. "Popup", GuiRoot, "ZO_ComboBoxDropdown_Keyboard_Template")
            popup:GetNamedChild("BG"):SetHidden(true)

            local bg = Panel(popup, 0, 0, 0, 0, idle)
            bg:ClearAnchors()
            bg:SetAnchorFill()
            view.dropdown = popup.object
        end

        combo:SetDropdownObject(view.dropdown)
        combo:SetSortsItems(false)

        return combo
    end

    -- Restore the current filter by value, falling back to All if it vanished.
    local function Populate(combo, key, all, values, labels)
        combo:HideDropdown()
        combo:ClearItems()

        local chosen = 1

        local function Option(label, value)
            combo:AddItem(combo:CreateItemEntry(label, function()
                filter[key] = value
                Change(true)
            end))
        end

        Option(all)

        for i, value in ipairs(values) do
            Option(labels and labels[i] or value, value)

            if filter[key] == value then chosen = i + 1 end
        end

        if chosen == 1 then filter[key] = nil end

        combo:SelectItemByIndex(chosen, true)
    end

    local function WriteQuantity(n)
        editing = true
        view.quantity:SetText(tostring(n))
        editing = false
    end

    local function Quantity()
        -- A falling limit must never turn a batch into a one-click craft.
        return math.max(1, math.floor(tonumber(view.quantity:GetText()) or 1))
    end

    -- Return a design list or, with detail set, a read-only ingredient list.
    local function CreateList(suffix, x, top, width, bottom, detail)
        local list = wm:CreateControlFromVirtual(prefix .. suffix, root, "ZO_ScrollList")
        list:SetAnchor(TOPLEFT, window, TOPLEFT, x, top)
        list:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, x, -bottom)
        list:SetWidth(width)

        local contents = list:GetNamedChild("Contents")
        local height = detail and 36 or 46

        ZO_ScrollList_AddDataType(list, 1, name .. "ListRow", height, function(row, entry)
            local w = contents:GetWidth()

            if not row.fill then
                row:SetHeight(height)
                row.fill = Panel(row, 0, 0, w, height - 1, transparent)
                row.fill:SetEdgeColor(0, 0, 0, 0)
                row.icon = Icon(row, 6, (height - 28) / 2, 28)
                row.nameLabel = Line(row, 42, 0, w - 180, detail and height or 24)

                if not detail then
                    row.star = Icon(row, 42, 3, 18, star)
                    row.subtitle = Line(row, 42, 22, w - 50, 20, "", "ZoFontGameSmall", muted)
                end

                local right = detail and 134 or 72

                row.value = Line(row, w - right, 0, right - 8, height, "", "ZoFontGameSmall", muted)
                row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

                row:SetHandler("OnMouseEnter", function(control)
                    control.fill:SetCenterColor(unpack(active))
                    ShowItem(control)
                end)

                row:SetHandler("OnMouseExit", function(control)
                    control.fill:SetCenterColor(unpack(control.highlight and active or transparent))
                    ClearItem(control)
                end)

                row:SetHandler("OnEffectivelyHidden", ClearItem)

                row:SetHandler("OnMouseUp", function(control, button, inside)
                    if not inside then return end

                    if button == MOUSE_BUTTON_INDEX_RIGHT then
                        ZO_LinkHandler_InsertLink(control.data.link)
                    elseif not detail and button == MOUSE_BUTTON_INDEX_LEFT and not host.pending() then
                        if control.data ~= selected then
                            selected = control.data
                            WriteQuantity(1)
                            ZO_ScrollList_ResetToTop(view.details)
                            Change(false)
                        end
                    end
                end)
            end

            if row.data ~= entry then ClearItem(row) end

            row.data = entry
            row.highlight = entry == selected
            row.fill:SetCenterColor(unpack(row.highlight and active or transparent))
            row.icon:SetTexture(entry.icon)
            row.nameLabel:SetText(entry.name)

            if detail then
                local needed = Quantity() * entry.needed

                row.value:SetText(needed .. " / " .. entry.available)
                row.value:SetColor((needed > entry.available and warning or muted):UnpackRGBA())
            else
                local left = entry.favourite and 64 or 42

                row.nameLabel:ClearAnchors()
                row.nameLabel:SetAnchor(TOPLEFT, row, TOPLEFT, left, 0)
                row.nameLabel:SetWidth(w - left - 76)
                row.nameLabel:SetColor(GetItemQualityColor(entry.quality):UnpackRGBA())
                row.star:SetHidden(not entry.favourite)
                row.subtitle:SetText(entry.category)
                row.value:SetText(tostring(entry.maximum))
            end
        end)

        ZO_ScrollList_AddCommitOnHeightChange(list)

        return list
    end

    -- Refresh action availability and caption after a crafting state change.
    function panel:UpdateAction()
        if not skill then return end

        view.confirmation(review)

        local busy = host.pending()
        local ready = not busy and not ZO_CraftingUtils_IsPerformingCraftProcess()
        SetButton(view.preview, false, ready)

        local craftable = ready and selected ~= nil and selected.maximum > 0
        local n = Quantity()

        SetButton(view.max, false, craftable)
        SetButton(view.action, true, craftable and n <= selected.maximum)

        if busy then return ui.Working(view.action) end

        local count = selected and selected.maximum > 0 and n or 0
        ui.SetActionText(view.action, ui.CraftLabel(review, count, "item"), true)
    end

    local function Detail(reset)
        if not view.quantity:HasFocus() then WriteQuantity(Quantity()) end

        for _, control in ipairs({ view.icon, view.title, view.subtitle, view.star, view.preview,
            view.requirements, view.owned, view.status, view.amount, view.action, view.heading, view.countHeading }) do
            control:SetHidden(not selected)
        end

        ListData(view.details, selected and selected.materials or {}, reset)

        if view.title.data ~= selected then ClearItem(view.title) end

        view.title.data = selected

        if not selected then return panel:UpdateAction() end

        view.title:SetText(selected.name)
        view.title:SetColor(GetItemQualityColor(selected.quality):UnpackRGBA())
        view.icon:SetTexture(selected.icon)
        view.subtitle:SetText(selected.category)
        view.requirements:SetText(selected.requirements)

        local backpack, bank = GetItemLinkStacks(selected.link)

        view.owned:SetText(string.format("Owned     %d in backpack     %d in bank", backpack, bank))
        view.star.icon:SetDesaturation(selected.favourite and 0 or 1)
        view.star.icon:SetAlpha(selected.favourite and 1 or 0.55)
        view.star.tooltipText = selected.favourite and "Remove from favorites" or "Add to favorites"
        SetButton(view.star, selected.favourite)

        if InformationTooltip:GetOwner() == view.star then
            InitializeTooltip(InformationTooltip, view.star, BOTTOMRIGHT, 0, -8, TOPRIGHT)
            SetTooltipText(InformationTooltip, view.star.tooltipText)
        end

        local shortage = Quantity() > selected.maximum
        local status = review and ("Can craft up to " .. selected.maximum) or LimitText(selected)

        if shortage and selected.maximum > 0 then
            status = status .. "\nChoose a smaller quantity or click Max."
        end

        view.status:SetText(status)
        view.status:SetColor((shortage and warning or muted):UnpackRGBA())
        panel:UpdateAction()
    end

    -- Reapply filters and reconcile the selected design and reviewed batch.
    -- Pass reset to scroll the lists back to the top.
    Draw = function(reset)
        local visible, choice = {}, nil

        filter.search = zo_strlower(view.search:GetText())

        for _, entry in ipairs(entries) do
            entry.favourite = host.favourites[entry.key] == true

            if furniture.Matches(entry, filter) then
                visible[#visible + 1] = entry

                if selected and selected.id == entry.id then choice = entry end
            end
        end

        -- Only a row click can select a new design.
        local changed = selected and selected.id ~= (choice and choice.id)

        if changed then
            WriteQuantity(1)
            view.message:SetText("")
        end

        selected = choice

        if review and not SameBatch(review, selected, Quantity()) then review = nil end

        SetButton(view.favourites, filter.favourites)
        SetButton(view.craftable, filter.craftable)
        view.empty:SetHidden(#visible > 0)
        view.hint:SetHidden(selected ~= nil or #visible == 0)
        view.header:SetText("Furnishings (" .. #visible .. ")")
        ListData(view.items, visible, reset)
        Detail(reset or changed)
    end

    -- On recipe learning, discard the catalogue and review. The next
    -- Refresh rebuilds the designs for the current station.
    function panel:Invalidate()
        entries = nil
        review = nil
    end

    -- Refresh after inventory or skill changes and on return from preview.
    -- Pass true to reset list positions. Calls during preview are ignored.
    function panel:Refresh(reset)
        if not skill or host.preview:IsActive() then return end

        if not entries then
            entries = furniture.Build(skill, host.locked)

            for _, entry in ipairs(entries) do entry.key = (host.keyPrefix or "") .. entry.id end

            Populate(view.category, "category", "All categories", entries.categories)
        end

        furniture.Refresh(entries)
        Draw(reset)
    end

    -- Clear the pending flag first, then pass the result message here to
    -- reset the quantity and refresh stock.
    function panel:Finish(message)
        if not skill then return end

        WriteQuantity(1)
        self:Refresh()
        view.message:SetText(message)
    end

    -- Enter the tab with the station's crafting type and no design selected.
    function panel:Show(station)
        self:Hide()
        skill, filter = station, {}
        resetting = true
        view.search:SetText("")
        WriteQuantity(1)
        view.message:SetText("")

        local qualities = { ITEM_DISPLAY_QUALITY_NORMAL, ITEM_DISPLAY_QUALITY_MAGIC, ITEM_DISPLAY_QUALITY_ARCANE,
            ITEM_DISPLAY_QUALITY_ARTIFACT, ITEM_DISPLAY_QUALITY_LEGENDARY }
        local labels = {}

        for i, label in ipairs({ "Normal", "Fine", "Superior", "Epic", "Legendary" }) do
            labels[i] = GetItemQualityColor(qualities[i]):Colorize(label)
        end

        Populate(view.quality, "quality", "Any quality", qualities, labels)
        resetting = false
        root:SetHidden(false)
        self:Refresh(true)
    end

    -- Discard the catalogue and selection on tab or station exit.
    function panel:Hide()
        if not skill then return end

        skill, entries, selected, review = nil, nil, nil, nil
        view.search:LoseFocus()
        view.quantity:LoseFocus()
        view.category:HideDropdown()
        view.quality:HideDropdown()
        view.preview:SetHidden(true)
        view.title.data = nil
        root:SetHidden(true)
        ListData(view.items, {}, true)
        ListData(view.details, {}, true)
    end

    -- Check the live recipe and quantity on each click. A changed batch
    -- that still needs confirmation must be reviewed again.
    local function Craft()
        if not selected or not host.active() or host.pending() or host.preview:IsActive()
            or ZO_CraftingUtils_IsPerformingCraftProcess() then return end

        local count = Quantity()
        if count > selected.maximum then return end

        if not entries or not furniture.Validate(entries, selected, count) then
            panel:Invalidate()
            panel:Refresh()
            view.message:SetText("Crafting availability changed. Check the selected recipe and quantity.")
            return
        end

        -- A click can precede the scheduled inventory refresh.
        if LibLFCrafting.NeedsConfirmation(count, selected.quality) and not SameBatch(review, selected, count) then
            view.message:SetText(review and "Availability changed. Check the updated batch." or "")
            review = ReviewBatch(selected, count)
            Detail()
            return
        end

        review = nil
        host.begin(selected)
        Detail()
        view.message:SetText("Crafting…")
        CraftProvisionerItem(selected.recipeList, selected.recipeIndex, count)
    end

    local searchBG = Panel(root, 24, 136, 354, 30, idle)

    view.search = wm:CreateControlFromVirtual(nil, searchBG, "ZO_DefaultEditForBackdrop")
    view.search:SetDefaultText("Search furniture or ingredients")
    view.search:SetMaxInputChars(100)
    view.search:SetHandler("OnTextChanged", function() Change(true) end)
    view.search:SetHandler("OnEnter", function(edit) edit:LoseFocus() end)
    view.search:SetHandler("OnEscape", function(edit) edit:SetText("") edit:LoseFocus() end)

    Button(root, 384, 136, 98, 30, "Clear all", function()
        resetting = true
        filter = {}
        view.search:SetText("")
        view.category:SelectItemByIndex(1, true)
        view.quality:SelectItemByIndex(1, true)
        resetting = false
        Change(true)
    end)

    view.category = Dropdown("Category", 24, 294)
    view.quality = Dropdown("Quality", 326, 156)

    view.favourites = Button(root, 24, 227, 104, 26, "Favorites", function()
        filter.favourites = not filter.favourites
        Change(true)
    end)

    view.craftable = Button(root, 134, 227, 104, 26, "Craftable", function()
        filter.craftable = not filter.craftable
        Change(true)
    end)

    view.header = Line(root, 24, 258, 300, 22, "", "ZoFontGameSmall", muted)
    Line(root, 350, 258, 108, 22, "Can craft", "ZoFontGameSmall", muted):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.items = CreateList("Items", 24, 282, 458, 20, false)
    view.empty = Label(view.items, 4, 4, 420, 40, "No matches.", nil, muted)
    view.hint = Label(root, 526, 136, 440, 32, "Select a furnishing to see its ingredients.", nil, muted)
    view.icon = Icon(root, 526, 130, 35)
    view.title = Line(root, 570, 130, 406, 35, "", "ZoFontWinH3")
    view.title:SetMouseEnabled(true)
    view.title:SetHandler("OnMouseEnter", ShowItem)
    view.title:SetHandler("OnMouseExit", ClearItem)
    view.title:SetHandler("OnEffectivelyHidden", ClearItem)

    view.title:SetHandler("OnMouseUp", function(control, button, inside)
        if inside and button == MOUSE_BUTTON_INDEX_RIGHT and control.data then ZO_LinkHandler_InsertLink(control.data.link) end
    end)

    view.star = Button(root, 932, 168, 44, 30, "", function()
        if not selected then return end

        host.favourites[selected.key] = not selected.favourite or nil
        Change(false)
    end, nil, "Add to favorites")

    view.star.icon = Icon(view.star, 10, 3, 24, star)
    view.subtitle = Line(root, 526, 169, 296, 28, "", nil, gold)

    view.preview = Button(root, 828, 168, 98, 30, "Preview", function()
        if not selected or host.pending() or not host.active() then return end

        review = nil
        view.message:SetText("")
        Detail()

        if host.preview:Show(selected.link) then window:SetHidden(true) end
    end)

    view.preview:SetHidden(true)
    if host.fitButtonCaptions then ui.FitButtonCaption(view.preview)
    else view.preview.label:SetFont("ZoFontGameSmall") end
    view.requirements = Label(root, 526, 201, 450, 44, "", "ZoFontGameSmall", muted)
    view.requirements:SetMaxLineCount(2)
    view.owned = Line(root, 526, 246, 450, 22, "", "ZoFontGameSmall", muted)
    view.heading = Line(root, 526, 273, 220, 22, "Ingredients", "ZoFontGameSmall", gold)
    view.countHeading = Line(root, 750, 273, 202, 22, "Needed / available", "ZoFontGameSmall", gold)
    view.countHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.details = CreateList("Details", 526, 297, 450, 142, true)

    local footer = ui.Footer(root, window)
    view.status = Label(footer, 0, 0, 443, 37, "", "ZoFontGameSmall", muted)
    view.status:SetMaxLineCount(2)
    view.amount = Place(wm:CreateControl(nil, footer, CT_CONTROL), footer, 0, 49, 204, 32)
    Line(view.amount, 0, 0, 58, 30, "Crafts")

    local bg = Panel(view.amount, 59, 0, 61, 30, idle)

    view.quantity = wm:CreateControlFromVirtual(nil, bg, "ZO_DefaultEditForBackdrop")
    view.quantity:SetDefaultText("1")
    view.quantity:SetTextType(TEXT_TYPE_NUMERIC)
    view.quantity:SetMaxInputChars(9)

    view.quantity:SetHandler("OnTextChanged", function()
        if editing or not selected then return end

        review = nil
        view.message:SetText("")
        Detail()
    end)

    view.quantity:SetHandler("OnEnter", function(edit) edit:LoseFocus() end)
    view.quantity:SetHandler("OnFocusLost", function() WriteQuantity(Quantity()) end)

    view.max = Button(view.amount, 125, 0, 57, 30, "Max", function()
        if not selected then return end

        review = nil
        view.message:SetText("")
        WriteQuantity(math.max(1, selected.maximum))
        Detail()
    end)

    view.action = ui.CraftButton(footer, { button = Button, onClick = Craft })

    view.cancel = Button(footer, 202, 45, ui.actionWidth, ui.actionHeight, "Cancel", function()
        review = nil
        view.message:SetText("")
        Detail()
    end)

    view.confirmation = ui.Confirmation(footer, view.action, view.cancel, 202, 45, 3, view.status)
    view.message = Line(footer, 0, 89, 450, 25, "", "ZoFontGameSmall", gold)

    -- Call from the preview host's failed callback to display the error.
    function panel:PreviewFailed()
        view.message:SetText("Preview unavailable.")
    end

    return panel
end
