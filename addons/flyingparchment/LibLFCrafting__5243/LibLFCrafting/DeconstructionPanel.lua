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

local catalogue = LibLFCrafting.Deconstruction
local ROW_HEIGHT = 48

-- Return a panel under window using name as a control prefix. Supply
-- the same host callbacks as Extraction.Create plus
-- host.cancelRefresh() to discard a queued inventory scan
-- and host.flushRefresh() to run it before review. Optional host.reset()
-- switches the assistant back to All. The host owns result events.
-- Set fitButtonCaptions to shrink filter labels only when space is tight.
function catalogue.Create(host)
    local window, name = host.parent, host.name
    local protection = LibLFCrafting.FCOIS(name)
    local ui = LibLFCrafting.UI.PanelStyle(host.ui)
    local wm = WINDOW_MANAGER
    local NAME = name .. "Deconstruct"
    local Place, Panel, Button, SetButton, Label, Icon = ui.Place, ui.Panel, ui.Button, ui.SetButton, ui.Label, ui.Icon
    local idle, active, muted, gold, warning = ui.idle, ui.active, ui.muted, ui.gold, ui.warning
    local transparent = { 0, 0, 0, 0 }

    local content = wm:CreateControl(NAME .. "Panel", window, CT_CONTROL)
    content:SetAnchorFill(window)
    content:SetHidden(true)

    local view, panel = {}, {}
    local station, filter, shown
    local items, looted, visible, selected, plan
    local quantity, limit, review
    local RefreshSelection

    local BANK_ICON = zo_iconFormat("EsoUI/Art/Tooltips/icon_bank.dds", 18, 18) .. " "
    local craftsByTab = {
        all = ZO_UNIVERSAL_DECONSTRUCTION_CRAFTING_TYPES,
        weapons = { CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_WOODWORKING },
        armor = { CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_BLACKSMITHING },
    }

    local glyphTypes = {
        [ITEMTYPE_GLYPH_ARMOR] = "Armor",
        [ITEMTYPE_GLYPH_WEAPON] = "Weapon",
        [ITEMTYPE_GLYPH_JEWELRY] = "Jewelry",
    }

    local function SearchBox(parent)
        local backdrop = Panel(parent, 24, 134, 352, 30, idle)
        local control = wm:CreateControlFromVirtual(nil, backdrop, "ZO_DefaultEditForBackdrop")
        control:SetDefaultText("Search items or sets")
        control:SetHandler("OnEscape", function(edit) edit:SetText("") edit:LoseFocus() end)
        control:SetHandler("OnEnter", function(edit) edit:LoseFocus() end)

        return control
    end

    local function Dropdown(parent, name)
        local control = wm:CreateControlFromVirtual(NAME .. name, parent, "ZO_ComboBox")
        local combo = ZO_ComboBox_ObjectFromContainer(control)
        local backdrop = Panel(control, 0, 0, 0, 0, idle)
        backdrop:ClearAnchors()
        backdrop:SetAnchorFill()
        control:GetNamedChild("BG"):SetHidden(true)

        combo:SetMouseOverCallbacks(function()
            backdrop:SetCenterColor(unpack(active))
        end, function()
            backdrop:SetCenterColor(unpack(idle))
        end)

        if not view.dropdown then
            -- The filters use this popup instead of ESO's shared keyboard popup.
            local popup = wm:CreateControlFromVirtual(NAME .. "DropdownPopup", GuiRoot, "ZO_ComboBoxDropdown_Keyboard_Template")
            popup:GetNamedChild("BG"):SetHidden(true)

            local popupBackdrop = Panel(popup, 0, 0, 0, 0, idle)
            popupBackdrop:ClearAnchors()
            popupBackdrop:SetAnchorFill()
            view.dropdown = popup.object
        end

        combo:SetDropdownObject(view.dropdown)
        combo:SetSortsItems(false)

        return combo, control
    end

    local function Populate(combo, labels, onSelect, selected)
        combo:ClearItems()

        for i, text in ipairs(labels) do
            combo:AddItem(combo:CreateItemEntry(text, function() onSelect(i, text) end))
        end

        combo:SelectItemByIndex(selected or 1, true)
    end

    local function ListData(list, entries, reset)
        local data = ZO_ScrollList_GetDataList(list)
        ZO_ClearNumericallyIndexedTable(data)

        for _, entry in ipairs(entries) do
            data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, { item = entry })
        end

        ZO_ScrollList_Commit(list)

        if reset then
            ZO_ScrollList_ResetToTop(list)
        end
    end

    local function ShowTooltip(control, link)
        if link and link ~= "" then
            InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
            ItemTooltip:SetLink(link)
        end
    end

    local function ClearItem(control)
        if ItemTooltip:GetOwner() == control then ClearTooltip(ItemTooltip) end
    end

    local function SingleLine(...)
        local label = Label(...)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

        return label
    end

    local function Editable()
        return shown and host.active() and not host.pending()
    end

    -- Toggle the whole stack if it fits, invalidating any earlier review.
    local function Toggle(item)
        if not Editable() then return end

        review = false

        if selected[item.key] then
            selected[item.key] = nil
        elseif catalogue.Fits(#plan + 1, quantity + item.count) then
            selected[item.key] = item
        else
            RefreshSelection("That would exceed the limit for one batch.")
            return
        end

        RefreshSelection()
    end

    -- Build controls once. Handlers read row.item because ESO recycles rows.
    local function SetupRow(row, item, width)
        if not row.fill then
            row:SetHeight(ROW_HEIGHT)
            row.fill = Panel(row, 0, 0, width, ROW_HEIGHT - 1, transparent)
            row.fill:SetEdgeColor(0, 0, 0, 0)
            row.icon = Icon(row, 24, 7, 34)
            row.check = Icon(row, 1, 13, 22)
            row.nameLabel = SingleLine(row, 64, 1, width - 70, 24)
            row.subtitle = SingleLine(row, 64, 24, width - 206, 21, "", "ZoFontGameSmall", muted)
            row.trait = SingleLine(row, width - 114, 24, 108, 21, "", "ZoFontGameSmall")
            row.trait:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            row.info = Icon(row, width - 138, 24, 20)

            row:SetHandler("OnMouseEnter", function(control)
                control.fill:SetCenterColor(unpack(active))
                ShowTooltip(control, control.item.link)
            end)

            row:SetHandler("OnMouseExit", function(control)
                control.fill:SetCenterColor(unpack(control.chosen and active or transparent))
                ClearItem(control)
            end)

            row:SetHandler("OnEffectivelyHidden", ClearItem)

            row:SetHandler("OnMouseUp", function(control, button, inside)
                if not inside then return end

                if button == MOUSE_BUTTON_INDEX_LEFT then
                    Toggle(control.item)
                elseif button == MOUSE_BUTTON_INDEX_RIGHT then
                    ZO_LinkHandler_InsertLink(control.item.link)
                end
            end)
        end

        if row.item ~= item then ClearItem(row) end

        row.item = item
        row.chosen = selected[item.key] ~= nil
        row.fill:SetCenterColor(unpack(row.chosen and active or transparent))
        row.check:SetTexture(row.chosen and "EsoUI/Art/Buttons/checkbox_checked.dds"
            or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
        row.icon:SetTexture(item.icon)

        local bank = item.bag ~= BAG_BACKPACK
        local count = item.count > 1 and ("×" .. item.count .. "  ") or ""

        row.nameLabel:SetText((bank and not station and BANK_ICON or "") .. count .. item.name)
        row.nameLabel:SetColor(GetItemQualityColor(item.quality):UnpackRGBA())
        row.subtitle:SetText(item.subtitle)
        row.subtitle:SetColor((bank and gold or muted):UnpackRGBA())
        row.trait:SetHidden(item.category == "enchantments")
        row.trait:SetText(item.trait)
        row.trait:SetColor(((item.intricate or row.chosen) and gold or muted):UnpackRGBA())

        local icon = item.info and item.category ~= "enchantments" and ZO_GetPlatformTraitInformationIcon(item.info)
        row.info:SetHidden(not icon)

        if icon then row.info:SetTexture(icon) end
    end

    local function AnchorList(list, x, y, bottom)
        list:ClearAnchors()
        list:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
        list:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, x, -bottom)
    end

    local function CreateList(suffix, x, y, width, bottom)
        local list = wm:CreateControlFromVirtual(NAME .. suffix, content, "ZO_ScrollList")

        AnchorList(list, x, y, bottom)
        list:SetWidth(width)

        local contents = list:GetNamedChild("Contents")

        ZO_ScrollList_AddDataType(list, 1, name .. "ListRow", ROW_HEIGHT, function(row, entry)
            SetupRow(row, entry.item, contents:GetWidth())
        end)

        ZO_ScrollList_AddCommitOnHeightChange(list)

        return list
    end

    local function ItemCount(n)
        return n .. (n == 1 and " item" or " items")
    end

    local function LayoutReview()
        if view.review == review then return end

        view.review = review

        -- Reserve one extra button row only while confirming. Keep Cancel
        -- directly over Deconstruct so a double click cannot submit a batch.
        local bottom = review and 112 or 66

        view.message:ClearAnchors()
        view.message:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 526, -bottom)
        AnchorList(view.selection, 526, 206, bottom + view.message:GetHeight() + 8)
        view.action:SetHidden(review)
        view.confirm:SetHidden(not review)
        view.cancel:SetHidden(not review)
    end

    -- Update action availability immediately when another craft starts.
    function panel:UpdateAction()
        if not shown then return end

        local pending = host.pending()
        local busy = pending or ZO_CraftingUtils_IsPerformingCraftProcess()

        SetButton(view.all, false, not busy and limit > 0)
        SetButton(view.clear, false, not busy and quantity > 0)
        SetButton(view.action, false, not busy and quantity > 0)
        SetButton(view.confirm, false, not busy and quantity > 0)

        if pending then ui.Working(view.action) end
    end

    -- Repaint the visible checkboxes without rebuilding the catalogue.
    RefreshSelection = function(message, newItems, reset)
        visible = newItems or visible
        local result = catalogue.Selection(visible, selected)
        local banked = result.banked

        selected, plan = result.selected, result.plan
        quantity, limit = result.quantity, result.limit
        view.subtitle:SetText(ItemCount(quantity) .. (banked > 0 and " · " .. banked .. " from bank" or " · Backpack only"))

        local pending = host.pending()
        local enabled = not pending

        if view.enabled ~= enabled then
            view.enabled = enabled
            view.search:SetEditEnabled(enabled)

            for _, combo in ipairs({ view.trait, view.quality, view.scope }) do combo:SetEnabled(enabled) end

            for _, button in ipairs({ view.reset, view.intricate, view.ornate, view.crafted, view.bank }) do
                SetButton(button, button.selected, enabled)
            end
        end

        LayoutReview()

        if newItems then
            ListData(view.list, visible, reset)
        else
            ZO_ScrollList_RefreshVisible(view.list)
        end

        ListData(view.selection, plan, reset)
        view.all.label:SetText(ui.SelectVisibleLabel(limit, #visible))

        local count = ItemCount(quantity)

        ui.SetActionText(view.action, quantity > 0 and "Deconstruct " .. count or "Deconstruct", true)
        ui.SetActionText(view.confirm, "Confirm " .. count, true)
        panel:UpdateAction()

        view.message:SetColor(((review or message) and warning or muted):UnpackRGBA())
        view.message:SetText(pending and "Deconstructing…" or message
            or (review and (quantity == 1 and "This item will be destroyed." or "These " .. quantity .. " items will be destroyed"))
            or (quantity > 0 and "Deconstruction destroys the selected items.")
            or "Select items on the left to review them here.")
    end

    -- Reapply filters to the current scan. Pass reset to scroll both lists
    -- to the top and message to override the selection hint.
    local function Refresh(reset, message)
        local result = catalogue.Filter(filter.includeCrafted and items or looted, filter)

        view.intricate.label:SetText("Intricate (" .. result.intricate .. ")")
        view.ornate.label:SetText("Ornate (" .. result.ornate .. ")")
        SetButton(view.intricate, filter.quick == ITEM_TRAIT_INFORMATION_INTRICATE)
        SetButton(view.ornate, filter.quick == ITEM_TRAIT_INFORMATION_ORNATE)
        SetButton(view.crafted, filter.includeCrafted)
        SetButton(view.bank, host.bank())
        view.empty:SetHidden(#result.visible > 0)
        RefreshSelection(message, result.visible, reset)
    end

    local function ChangeFilter()
        review = false
        Refresh(true)
    end

    local function RestoreScroll(list, before, after, height, offset)
        -- A bank scan creates new item tables, even for identical links.
        -- Follow the same item or the nearest surviving neighbour by ID.
        local positions = {}

        for i, item in ipairs(after) do positions[item.id] = i end

        local top = math.floor(offset / height) + 1
        local target = 0

        for distance = 0, math.max(top - 1, #before - top) do
            local below, above = before[top + distance], before[top - distance]
            local index = (below and positions[below.id]) or (above and positions[above.id])

            if index then
                target = (index - 1) * height + offset % height
                break
            end
        end

        -- ScrollRelative otherwise measures from the end of a running animation.
        if list.animationTarget then list.timeline:Stop() end

        ZO_ScrollList_ScrollRelative(list, target - ZO_ScrollList_GetScrollValue(list), nil, true)
    end

    -- Keep both lists near their current items when toggling a quick filter.
    local function ToggleFilter()
        local before, batch = visible, plan
        local left = ZO_ScrollList_GetScrollValue(view.list)
        local right = ZO_ScrollList_GetScrollValue(view.selection)

        review = false
        Refresh()
        RestoreScroll(view.list, before, visible, ROW_HEIGHT, left)
        RestoreScroll(view.selection, batch, plan, ROW_HEIGHT, right)
    end

    -- Keep the chosen trait in the dropdown even if its last item disappears.
    local function UpdateTraits()
        local traits, seen = {}, {}

        if filter.trait then seen[filter.trait] = true end

        for _, item in ipairs(filter.includeCrafted and items or looted) do seen[item.trait] = true end
        for trait in pairs(seen) do traits[#traits + 1] = trait end

        table.sort(traits)
        table.insert(traits, 1, "Any trait")

        Populate(view.trait, traits, function(i, trait)
            if not Editable() then return end

            filter.quick = nil
            filter.trait = i > 1 and trait or nil
            ChangeFilter()
        end)

        for i, trait in ipairs(traits) do
            if trait == filter.trait then view.trait:SelectItemByIndex(i, true) end
        end
    end

    -- Replace any pending scan and build the looted subset for the crafted toggle.
    local function Scan()
        host.cancelRefresh()
        items, looted = catalogue.Scan(host.bank(), station, protection), {}

        for _, item in ipairs(items) do
            local kind

            if station then
                kind = (item.bag == BAG_BACKPACK and "Backpack" or "Bank") .. " · " .. GetString("SI_ITEMQUALITY", item.quality)
            elseif item.category == "enchantments" then
                kind = glyphTypes[GetItemType(item.bag, item.slot)]
            else
                kind = GetString("SI_TRADESKILLTYPE", item.skill)
            end

            item.crafted = IsItemLinkCrafted(item.link)
            item.subtitle = kind .. (item.crafted and " · Crafted" or " · Looted")

            if not item.crafted then looted[#looted + 1] = item end
        end

        UpdateTraits()
    end

    -- Choose a type or craft dropdown for this tab and restore the preferred
    -- craft when the assistant offers it.
    local function SetScope(tab)
        local types = station == CRAFTING_TYPE_BLACKSMITHING or station == CRAFTING_TYPE_WOODWORKING
        local crafts = not station and craftsByTab[tab]
        filter.tab, filter.skill = tab, nil

        local third = types or crafts

        view.scopeControl:SetHidden(not third)
        view.scopeLabel:SetHidden(not third)

        local width = crafts and 141 or types and 146 or 223
        local left = 24 + width + 8

        view.traitControl:SetWidth(width)
        view.qualityControl:ClearAnchors()
        view.qualityLabel:ClearAnchors()
        Place(view.qualityControl, content, left, 192, crafts and 122 or width, 28)
        Place(view.qualityLabel, content, left, 172, crafts and 122 or width, 20)

        if third then
            local x = crafts and 303 or 332

            view.scopeControl:ClearAnchors()
            view.scopeLabel:ClearAnchors()
            Place(view.scopeControl, content, x, 192, 480 - x, 28)
            Place(view.scopeLabel, content, x, 172, 480 - x, 20)
        end

        if types then
            view.scopeLabel:SetText("Type")

            local ids = { "all", "weapons", "armor" }

            Populate(view.scope, { "All", "Weapons", "Armor" }, function(i)
                if not Editable() then return end

                filter.tab = ids[i]
                ChangeFilter()
            end)
        elseif crafts then
            view.scopeLabel:SetText("Craft")

            local labels, index = { "All crafts" }, 1

            for _, skill in ipairs(crafts) do
                labels[#labels + 1] = GetString("SI_TRADESKILLTYPE", skill)

                if skill == filter.preferredSkill then filter.skill, index = skill, #labels end
            end

            Populate(view.scope, labels, function(i)
                if not Editable() then return end

                filter.skill = crafts[i - 1]
                filter.preferredSkill = filter.skill
                ChangeFilter()
            end, index)
        end
    end

    local function ResetFilters()
        if not Editable() then return end

        filter = { search = "" }
        view.search:SetText("")
        view.quality:SelectItemByIndex(1, true)
        Scan()
        SetScope("all")

        if host.reset then host.reset() end

        ChangeFilter()
    end

    -- Forward inventory changes here. A rescan cancels review and drops
    -- the whole selection if any selected stack disappeared or changed.
    function panel:Refresh()
        if not shown or host.pending() then return end

        local previous, reviewing = #plan, review

        review = false
        Scan()
        Refresh(false, reviewing and "Inventory changed. Check the selection again." or nil)

        if previous ~= #plan then
            -- Cancel sits over Deconstruct. Never turn a click meant for
            -- Cancel into immediate destruction of the one remaining item.
            selected = {}
            RefreshSelection("Inventory changed. Select the items again.")
        end
    end

    -- Clear the host's pending flag first, then pass the result or failure
    -- message here to clear the selection and rescan.
    function panel:Finish(message)
        if not shown then return end

        review, selected = false, {}
        Scan()
        Refresh(false, message)
    end

    -- Accept only the button appropriate to the current review state.
    -- Recheck eligibility on both clicks before submitting the whole plan.
    local function Deconstruct(confirm)
        if not Editable() or #plan == 0 or ZO_CraftingUtils_IsPerformingCraftProcess() or confirm ~= review then return end

        if not catalogue.Validate(plan, host.bank(), station, protection) then
            panel:Finish("Inventory or protection changed. Select the items again.")
            return
        end

        if not confirm and catalogue.NeedsConfirmation(plan) then
            -- Validate only checks the selected slots. Apply any other
            -- inventory changes before opening the new review.
            host.flushRefresh()

            if #plan == 0 then return end

            review = true
            RefreshSelection()
            return
        end

        review = false
        host.begin()
        RefreshSelection()

        if not catalogue.Send(plan, host.bank(), station, protection) and host.pending() then
            host.failed("Could not submit the selection. Nothing else will be sent.")
        end
    end

    -- The intricate and ornate toggles replace the specific trait filter.
    local function QuickFilter(info)
        if not Editable() then return end

        filter.quick = filter.quick ~= info and info or nil
        filter.trait = nil
        view.trait:SelectItemByIndex(1, true)
        ToggleFilter()
    end

    -- Select only the visible prefix that will fit a single request.
    local function SelectAll()
        if not Editable() then return end

        review, selected = false, {}

        for i = 1, limit do
            local item = visible[i]
            selected[item.key] = item
        end

        RefreshSelection(limit < #visible and "One batch selected. Review the remaining items afterwards." or nil)
    end

    view.search = SearchBox(content)
    view.search:SetMaxInputChars(100)

    view.search:SetHandler("OnTextChanged", function(edit)
        if not Editable() then return end

        local search = zo_strlower(edit:GetText())

        if filter.search ~= search then
            filter.search = search
            ChangeFilter()
        end
    end)

    view.reset = Button(content, 382, 134, 98, 30, "Reset", ResetFilters)
    view.trait, view.traitControl = Dropdown(content, "Trait")
    view.quality, view.qualityControl = Dropdown(content, "Quality")
    view.scope, view.scopeControl = Dropdown(content, "Scope")
    SingleLine(content, 24, 172, 146, 20, "Trait", "ZoFontGameSmall", muted)
    view.qualityLabel = SingleLine(content, 178, 172, 146, 20, "Quality", "ZoFontGameSmall", muted)
    view.scopeLabel = SingleLine(content, 332, 172, 146, 20, "", "ZoFontGameSmall", muted)
    Place(view.traitControl, content, 24, 192, 146, 28)

    local qualities = { ITEM_DISPLAY_QUALITY_NORMAL, ITEM_DISPLAY_QUALITY_MAGIC, ITEM_DISPLAY_QUALITY_ARCANE,
        ITEM_DISPLAY_QUALITY_ARTIFACT, ITEM_DISPLAY_QUALITY_LEGENDARY }
    local labels = { "Any quality" }

    for i, label in ipairs({ "Normal", "Fine", "Superior", "Epic", "Legendary" }) do
        labels[i + 1] = GetItemQualityColor(qualities[i]):Colorize(label)
    end

    Populate(view.quality, labels, function(index)
        if not Editable() then return end

        filter.quality = qualities[index - 1]
        ChangeFilter()
    end)

    view.intricate = Button(content, 24, 229, 122, 29, "Intricate", function()
        QuickFilter(ITEM_TRAIT_INFORMATION_INTRICATE)
    end, ZO_GetPlatformTraitInformationIcon(ITEM_TRAIT_INFORMATION_INTRICATE))

    view.ornate = Button(content, 152, 229, 114, 29, "Ornate", function()
        QuickFilter(ITEM_TRAIT_INFORMATION_ORNATE)
    end, ZO_GetPlatformTraitInformationIcon(ITEM_TRAIT_INFORMATION_ORNATE))

    view.crafted = Button(content, 272, 229, 104, 29, "Show crafted", function()
        if not Editable() then return end

        filter.includeCrafted = not filter.includeCrafted
        UpdateTraits()
        ToggleFilter()
    end, nil, "Include crafted items in the list and bulk selection")

    view.bank = Button(content, 382, 229, 98, 29, "Include bank", function()
        if not Editable() then return end

        host.setBank(not host.bank())
        Scan()
        ToggleFilter()
    end, nil, "Include items from the bank in the list and bulk selection")

    for _, button in ipairs({ view.intricate, view.ornate, view.crafted, view.bank }) do
        if host.fitButtonCaptions then ui.FitButtonCaption(button)
        else button.label:SetFont("ZoFontGameSmall") end
    end

    view.list = CreateList("Items", 24, 304, 458, 22)
    view.empty = Label(view.list, 0, 0, 420, 48, "No matching items available for deconstruction.", nil, muted)
    SingleLine(content, 526, 133, 450, 35, "Selected for deconstruction", "ZoFontWinH2")
    view.subtitle = SingleLine(content, 526, 169, 450, 28, "", nil, gold)
    view.selection = CreateList("Selection", 526, 206, 450, 120)

    local selection = wm:CreateControl(nil, content, CT_CONTROL)
    selection:SetAnchor(TOPLEFT, window, TOPLEFT, 24, 266)
    selection:SetDimensions(458, 30)

    view.all, view.clear = ui.SelectionButtons(selection, 0, 0, SelectAll, function()
        if not Editable() then return end

        selected, review = {}, false
        RefreshSelection()
    end, 458, ui.SelectVisibleLabel(0, 0))

    local footer = wm:CreateControl(nil, content, CT_CONTROL)
    footer:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 526, -24)
    footer:SetDimensions(450, 88)
    view.message = Label(content, 526, 0, 450, 46, "", nil, muted)
    view.message:SetMaxLineCount(2)
    local function destructiveButton(y, text, confirm)
        return ui.CraftButton(footer, {
            button = Button, x = 0, y = y, width = 450, text = text, texture = ui.deconstructIcon,
            onClick = function() Deconstruct(confirm) end,
        })
    end

    view.action = destructiveButton(48, "Deconstruct", false)
    view.confirm = destructiveButton(2, "", true)
    view.cancel = Button(footer, 0, 48, 450, ui.actionHeight, "Cancel", function()
        if not Editable() then return end

        review = false
        RefreshSelection()
    end)

    local function CloseMenus()
        view.search:LoseFocus()

        for _, combo in ipairs({ view.trait, view.quality, view.scope }) do combo:HideDropdown() end
    end

    -- Call Show("all", skill) at a station. At the assistant pass just "all",
    -- "weapons", "armor" or "jewelry". Switch tabs without Hide to retain
    -- filters and any selections still visible.
    function panel:Show(tab, skill)
        CloseMenus()
        station, review = skill, false

        if not shown then
            filter = filter or { search = "" }
            selected, plan = {}, {}
            Scan()
        end

        shown = true
        SetScope(tab)
        Refresh(true)
        content:SetHidden(false)
    end

    -- Clear the selection. Pass true on station exit to reset filters too.
    function panel:Hide(reset)
        shown = false
        content:SetHidden(true)
        CloseMenus()

        if reset then
            filter = nil
            view.search:SetText("")
            view.quality:SelectItemByIndex(1, true)
        end

        items, looted, visible, selected, plan = nil, nil, nil, nil, nil
        ListData(view.list, {}, true)
        ListData(view.selection, {}, true)
    end

    protection:Watch(window, function()
        if not shown or host.pending() then return end

        review, selected, plan = false, {}, {}
        panel:Refresh()
    end)

    return panel
end
