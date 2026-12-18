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

local NAME = "LFProvisioner"
local catalogue = LFProvisioner
local master = catalogue.master
local wm = WINDOW_MANAGER
local UI = LibLFCrafting.UI
local Place, Label, Panel, Icon = UI.Place, UI.Label, UI.Panel, UI.Icon
local Button, SetButton = UI.Button, UI.SetButton
local ShowButtonTooltip, ClearButtonTooltip = UI.ShowButtonTooltip, UI.ClearButtonTooltip
local gold, ivory, muted, warning = UI.gold, UI.ivory, UI.muted, UI.warning
local active, idle = UI.active, UI.idle
local HEIGHT = 690
local LIST_WIDTH, DETAIL_WIDTH = 458, 430
local COOK_TOP, COOK_HEIGHT = 176, 132
local COOK_OPTIONS_TOP = COOK_TOP + COOK_HEIGHT + 7
local RESULT_TOP, DETAIL_ROW, DETAIL_GAP, FOOTER_HEIGHT = 254, 34, 35, 142
local dailyOptions
local topUpOption = {
    label = "Keep full stacks", key = "topUpDaily", requires = 2, action = "craft",
    tooltip = "Automatically top up one stack of each writ item in your backpack. "
        .. "LFProvisioner only makes whole batches that fit. If you have 33 and make four at a time, you'll end up with 97. "
        .. "For holiday quests, automatic crafting always makes the minimum.",
}
local DEFAULT_RESULTS = 3 * DETAIL_ROW
local FAVOURITE_TEXTURE = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local BANK_ICON = zo_iconFormat("EsoUI/Art/Tooltips/icon_bank.dds", 18, 18)
local BAG_ICON = zo_iconFormat("EsoUI/Art/Tooltips/icon_bag.dds", 18, 18)
local quantityUnits = { "batches", "items", "target" }
local transparent = { 0, 0, 0, 0 }

local effectFills = {
    H = { idle = { 0.18, 0.09, 0.08, 1 }, hover = { 0.29, 0.11, 0.10, 1 }, active = { 0.49, 0.15, 0.13, 1 } },
    M = { idle = { 0.08, 0.11, 0.18, 1 }, hover = { 0.10, 0.17, 0.30, 1 }, active = { 0.14, 0.26, 0.50, 1 } },
    S = { idle = { 0.08, 0.15, 0.09, 1 }, hover = { 0.10, 0.23, 0.12, 1 }, active = { 0.14, 0.38, 0.18, 1 } },
}

local view, settings, session, selected, pending
local filter = { mode = "Cook" }
local removed = {}
local RefreshList, ScheduleRefresh
-- Daily and accepted master writs share a craft channel but keep
-- separate submissions across tabs and station visits.
local dailyRequests = LibLFCrafting.Crafting.Requests(master.channel)
local masterRequests = master.requests

local function AutoTopUp(writ)
    return writ and writ.questType == QUEST_TYPE_CRAFTING and dailyOptions:Get(CRAFTING_TYPE_PROVISIONING, "topUpDaily")
end

local function DailyStationStatus()
    if not session or filter.mode ~= "Daily writs" then return end
    if pending and pending.plan and pending.plan.daily then return true, false end
    local _, autoCraft = dailyOptions:Entry(true)
    if autoCraft and AutoTopUp(session.writ) then return false, session.stockShort end
    return false, session.minimumShort
end

local function RefreshTracker()
    LibLFCrafting.Tracker.Refresh(CRAFTING_TYPE_PROVISIONING)
end

local function WritMode()
    return filter.mode == "Daily writs" or filter.mode == "Master writs"
end

local function MasterMode()
    return filter.mode == "Master writs"
end

local function SelectWrits(selection, byName, reset)
    if not session or pending or not MasterMode() then return end
    session.review, session.message = nil, nil
    session.selection, session.byName = selection, byName
    RefreshList(reset, session.plan.rows)
end

local function CraftButton(parent, x, y, width, onClick)
    local button = UI.CraftButton(parent, { x = x, y = y, width = width, onClick = onClick })
    SetButton(button, true, false)
    return button
end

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

local function Dropdown(parent, name, x, y, width)
    local control = Place(wm:CreateControlFromVirtual(NAME .. name, parent, "ZO_ComboBox"), parent, x, y, width, 28)
    local combo = ZO_ComboBox_ObjectFromContainer(control)
    local backdrop = Panel(control, 0, 0, width, 28, idle)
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

local function Populate(combo, labels, onSelect, selectedIndex)
    combo:ClearItems()
    for i, text in ipairs(labels) do
        combo:AddItem(combo:CreateItemEntry(text, function() onSelect(i, text) end))
    end
    combo:SelectItemByIndex(selectedIndex or 1, true)
end

local function Quantity()
    return math.max(0, math.floor(tonumber(view.quantity:GetText()) or 0))
end

local function WriteQuantity(value)
    view.settingQuantity = true
    view.quantity:SetText(tostring(value))
    view.settingQuantity = false
end

-- Express one batch or the maximum in the character's chosen unit.
local function WriteBatches(entry, count)
    local unit = settings.quantityUnit
    local amount = count

    if unit ~= "batches" then
        amount = GetRecipeResultQuantity(entry.list, entry.index, count)
        if unit == "target" then amount = amount + GetItemLinkStacks(entry.link) end
    end

    WriteQuantity(amount)
end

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

local function ShowTooltip(control, link)
    if link and link ~= "" then
        InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
        ItemTooltip:SetLink(link)
        LibLFCrafting.MasterWrits.AddDetails(control.data and control.data.details, warning)
    end
end

local function ClearItem(control)
    if ItemTooltip:GetOwner() == control then ClearTooltip(ItemTooltip) end
end

local function LinkHandlers(control)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter", function(row)
        if row.fill then row.fill:SetCenterColor(unpack(active)) end
        ShowTooltip(row, row.link)
    end)
    control:SetHandler("OnMouseExit", function(row)
        if row.fill then row.fill:SetCenterColor(unpack((row.data == selected or row.data and row.data.marked) and active or transparent)) end
        ClearItem(row)
    end)
    control:SetHandler("OnEffectivelyHidden", ClearItem)
    control:SetHandler("OnMouseUp", function(row, button, inside)
        if not inside or not row.link then return end
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            ZO_LinkHandler_InsertLink(row.link)
        elseif button == MOUSE_BUTTON_INDEX_LEFT and MasterMode() and session and not pending then
            local entry = row.data
            if entry and entry.key and not entry.ready and not entry.problem then
                LibLFCrafting.MasterWrits.Toggle(entry, session.selection)
                SelectWrits(session.selection, session.byName, false)
            end
        elseif button == MOUSE_BUTTON_INDEX_LEFT and row.data and row.data.key and not WritMode() then
            selected = row.data
            WriteBatches(selected, 1)
            RefreshList(false)
        end
    end)
end

local function SingleLine(...)
    local label = Label(...)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return label
end

-- Use the same right-aligned columns as LFAlchemist. The stock label
-- anchors the other two columns for both the heading and each row.
local STOCK_WIDTH, TOP_UP_WIDTH, WRIT_WIDTH = 84, 62, 44

local function DailyCosts(parent, stock, height, heading)
    local function Column(offset, width, title)
        local label = SingleLine(parent, 0, 0, width, height, heading and title or "",
            "ZoFontGameSmall", heading and gold or muted)

        label:ClearAnchors()
        label:SetAnchor(TOPRIGHT, stock, TOPRIGHT, -offset, 0)
        label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        return label
    end

    return Column(STOCK_WIDTH + TOP_UP_WIDTH, WRIT_WIDTH, "Writ"),
        Column(STOCK_WIDTH, TOP_UP_WIDTH, "Top-up")
end

local function SetDailyCost(label, needed, available)
    label:SetText(needed and tostring(needed) or "–")
    label:SetColor((needed and needed > available and warning or muted):UnpackRGBA())
end

local function SetupRow(row, entry, detail, width, height)
    if not row.fill then
        row:SetHeight(height)
        row.fill = Panel(row, 0, 0, width, height - 1, transparent)
        row.fill:SetEdgeColor(0, 0, 0, 0)
        row.icon = Icon(row, 6, (height - 28) / 2, 28)
        row.nameLabel = SingleLine(row, 42, 0, width - (detail and 178 or 112), detail and height or 24)
        row.value = SingleLine(row, width - 134, 0, 126, detail and height or 24, "", "ZoFontGameSmall")
        row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        if detail then
            row.value:ClearAnchors()
            row.value:SetAnchor(TOPRIGHT, row, TOPRIGHT, -8, 0)
        else
            row.check = Icon(row, 1, 12, 22)
            row.star = Icon(row, 42, 3, 18, FAVOURITE_TEXTURE)
            row.subtitle = SingleLine(row, 42, 22, width - 46, 20, "", "ZoFontGameSmall", muted)
        end
        LinkHandlers(row)
    end
    -- Progress redraws keep a stationary pointer's tooltip. A recycled
    -- control must never show another writ's link or shortage details.
    if row.link ~= entry.link or (row.data and row.data.key ~= entry.key) then
        ClearItem(row)
    elseif ItemTooltip:GetOwner() == row and row.data and row.data.details ~= entry.details then
        row.data = entry
        ShowTooltip(row, entry.link)
    end
    row.data, row.link = entry, entry.link
    row.fill:SetCenterColor(unpack((entry == selected or entry.marked) and active or transparent))
    row.icon:SetTexture(entry.icon)
    local writ = WritMode()
    if row.star then
        local starred = entry.favourite and not writ
        local sealed = MasterMode()
        local left = (sealed or starred) and 64 or 42
        row.star:SetHidden(not starred)
        row.check:SetHidden(not sealed or entry.problem ~= nil or entry.ready == true)
        row.check:SetTexture(entry.marked and "EsoUI/Art/Buttons/checkbox_checked.dds"
            or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
        row.icon:ClearAnchors()
        row.icon:SetAnchor(TOPLEFT, row, TOPLEFT, sealed and 28 or 6, (height - 28) / 2)
        local valueWidth = 56
        if sealed then
            local value = entry.active and "Crafting…" or entry.ready and "Items ready" or entry.problem or "Can craft"
            row.value:SetText(value)
            row.value:SetColor((entry.problem and warning or entry.ready and gold or muted):UnpackRGBA())
            -- GetStringWidth reports pixels, anchors use UI units.
            valueWidth = math.ceil(row.value:GetStringWidth(value) / GetUIGlobalScale()) + 2
            row.subtitle:SetText(entry.subtitle or "")
        end
        local labelHeight = sealed and not entry.subtitle and height or 24
        row.value:ClearAnchors()
        Place(row.value, row, width - valueWidth - 8, 0, valueWidth, labelHeight)
        row.nameLabel:ClearAnchors()
        Place(row.nameLabel, row, left, 0, width - left - valueWidth - 14, labelHeight)
        row.subtitle:ClearAnchors()
        Place(row.subtitle, row, sealed and left or 42, 22, width - (sealed and left or 42) - 4, 20)
    end
    row.nameLabel:SetText(entry.name)
    row.nameLabel:SetColor((entry.quality and GetItemQualityColor(entry.quality) or ivory):UnpackRGBA())

    if entry.writCost or entry.topUpCost then
        if not row.writCost then
            row.writCost, row.topUpCost = DailyCosts(row, row.value, height)
        end
        row.value:SetWidth(STOCK_WIDTH)
        row.nameLabel:SetWidth(width - 56 - STOCK_WIDTH - TOP_UP_WIDTH - WRIT_WIDTH)
        SetDailyCost(row.writCost, entry.writCost, entry.owned)
        SetDailyCost(row.topUpCost, entry.topUpCost, entry.owned)
        row.value:SetText(tostring(entry.owned))
        row.value:SetColor(muted:UnpackRGBA())
        return
    elseif row.writCost then
        row.value:SetWidth(126)
        row.nameLabel:SetWidth(width - 178)
        row.writCost:SetText("")
        row.topUpCost:SetText("")
    end

    if entry.outputs then
        row.value:SetText(entry.outputs)
        row.value:SetColor(gold:UnpackRGBA())
    elseif entry.after then
        row.value:SetText(string.format("%d  /  %d", entry.owned, entry.after))
        row.value:SetColor((entry.after > entry.owned and gold or muted):UnpackRGBA())
    elseif detail then
        row.value:SetText(entry.needed .. " / " .. entry.owned)
        row.value:SetColor((entry.owned < entry.needed and warning or muted):UnpackRGBA())
    elseif MasterMode() then
        return
    elseif writ then
        local a = entry.amounts
        row.value:SetText(a and tostring(a.owned) or "")
        row.value:SetColor(muted:UnpackRGBA())
        if not a then
            row.subtitle:SetText("Quantity unavailable")
        elseif a.remaining == 0 then
            row.subtitle:SetText("Requirement met")
        else
            row.subtitle:SetText("Writ needs " .. a.remaining .. " more")
        end
    else
        row.value:SetText(entry.maximum > 0 and tostring(entry.maximum) or "—")
        row.value:SetColor((entry.maximum > 0 and gold or muted):UnpackRGBA())
        local prefix = entry.writ and "Writ · " or ""
        if entry.kind then prefix = prefix .. entry.levelText .. " · " end
        row.subtitle:SetText(prefix .. (entry.summary ~= "" and entry.summary or entry.category))
    end
end

local function CreateList(name, x, y, width, bottom, detail)
    local list = wm:CreateControlFromVirtual(NAME .. name, view.content, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, view.root, TOPLEFT, x, y)
    if bottom then
        list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, x, -bottom)
    else
        list:SetHeight(DEFAULT_RESULTS)
    end
    list:SetWidth(width)
    local contents = list:GetNamedChild("Contents")
    local height = detail and DETAIL_ROW or 46
    ZO_ScrollList_AddDataType(list, 1, NAME .. "ListRow", height, function(row, entry)
        SetupRow(row, entry, detail, contents:GetWidth(), height)
    end)
    ZO_ScrollList_AddCommitOnHeightChange(list)
    return list
end

-- Keep the requested output separate from the whole batches ESO makes.
-- Only finished items in the backpack count towards a target.
local function CookPlan(e)
    local unit, quantity = settings.quantityUnit, Quantity()
    local backpack, bank = GetItemLinkStacks(e.link)
    local yield = GetRecipeResultQuantity(e.list, e.index, 1)
    local before = unit == "target" and backpack or 0
    local requested = unit == "batches" and quantity * yield or math.max(0, quantity - before)
    local count = yield > 0 and math.ceil(requested / yield) or 0
    local items = count * yield

    return {
        backpack = backpack, bank = bank, yield = yield, count = count, items = items,
        quantity = quantity, requested = requested, extra = items - requested,
        signature = table.concat({ e.key, unit, quantity, before, count, items, e.quality, e.maximum }, ":"),
    }
end

local function BatchCount(count)
    return count == 1 and "1 batch" or count .. " batches"
end

-- Confirmation leaves just the left side of the footer for the calculation.
local function CookStatus(e, plan, limiting)
    if plan.yield <= 0 then return "Quantity unavailable" end
    if plan.count == 0 then
        if settings.quantityUnit == "target" and plan.quantity > 0 then
            return "Target reached · " .. plan.backpack .. " in backpack"
        end
        return settings.quantityUnit == "batches" and "Enter at least one batch." or "Enter a quantity."
    end
    if e.maximum == 0 then return e.problem end

    local calculation = BatchCount(plan.count) .. " × " .. plan.yield .. (plan.yield == 1 and " item" or " items")
    local extra = plan.extra > 0 and gold:Colorize(plan.extra .. " extra") or ""
    local cost = GetCostToCraftProvisionerItem(e.list, e.index, plan.count)
    local price = cost > 0 and cost .. " gold" or ""

    if session.cookReview then
        if extra ~= "" and price ~= "" then extra = extra .. " · " end
        return calculation, extra .. price
    end

    local status = "Max " .. BatchCount(e.maximum)
    if plan.count > e.maximum then status = "Too many batches. " .. status end
    if limiting then status = status .. " · Limited by " .. limiting end
    if cost > 0 then status = status .. " · " .. price end
    if extra ~= "" then calculation = calculation .. " · " .. extra end
    return status, calculation
end

local function StockCount(count)
    return count == 0 and "|c8888880|r" or tostring(count)
end

local function RefreshDetail()
    local e = selected
    view.countHeading:SetHidden(not e)
    view.title.link = e and e.link
    view.title:SetText(e and e.name or "No recipe selected")
    view.title:SetColor((e and GetItemQualityColor(e.quality) or ivory):UnpackRGBA())
    view.icon:SetHidden(not e)
    view.star:SetHidden(not e)
    view.quantityBG:SetHidden(not e)
    view.unitControl:SetHidden(not e)
    view.max:SetHidden(not e)
    view.action:SetHidden(not e)
    if not e then
        session.cookReview, session.cookPreview = nil, nil
        view.unit:HideDropdown()
        view.calculation:SetHidden(true)
        view.cookConfirmation(false)
        for _, label in ipairs({ view.info, view.description, view.owned, view.status, view.heading }) do
            label:SetText("")
        end
        ListData(view.details, {}, true)
        return
    end
    view.icon:SetTexture(e.icon)
    view.star.icon:SetDesaturation(e.favourite and 0 or 1)
    view.star.icon:SetAlpha(e.favourite and 1 or 0.55)
    view.star.tooltipText = e.favourite and "Remove from favorites" or "Add to favorites"
    SetButton(view.star, e.favourite)
    if InformationTooltip:GetOwner() == view.star then ShowButtonTooltip(view.star) end
    view.info:SetText(e.kind and (e.kind .. " · " .. e.category .. " · " .. e.levelText) or e.category)
    local plan = CookPlan(e)
    session.cookPreview = plan
    local stock = BANK_ICON .. " " .. StockCount(plan.bank) .. "  " .. BAG_ICON .. " " .. StockCount(plan.backpack)
    if settings.quantityUnit == "target" and plan.items > 0 then
        stock = stock .. " → " .. (plan.backpack + plan.items)
    end
    view.owned:SetText(stock)
    local ingredients, lowest, limiting = {}, math.huge
    for i, ingredient in ipairs(e.ingredients) do
        local owned = GetCurrentRecipeIngredientCount(e.list, e.index, i)
        local possible = math.floor(owned / ingredient.needed)
        if possible < lowest then lowest, limiting = possible, ingredient.name end
        ingredients[i] = {
            name = ingredient.name, icon = ingredient.icon, link = ingredient.link,
            needed = plan.count * ingredient.needed, owned = owned,
        }
    end
    ListData(view.details, ingredients, false)
    view.heading:SetText("Ingredients")
    if session.cookReview ~= plan.signature then session.cookReview = nil end
    view.cookConfirmation(session.cookReview)
    local status, calculation = CookStatus(e, plan, lowest == e.maximum and limiting)
    view.status:SetHeight(calculation and 18 or 37)
    view.status:SetText(status)
    view.status:SetColor((plan.count > e.maximum and warning or muted):UnpackRGBA())
    view.calculation:SetHidden(not calculation)
    view.calculation:SetWidth(view.status:GetWidth())
    view.calculation:SetText(calculation or "")
    UI.SetActionText(view.action, UI.CraftLabel(session.cookReview, plan.items, "item"), true)
    local ready = not pending and not ZO_CraftingUtils_IsPerformingCraftProcess()
    SetButton(view.max, false, ready and plan.yield > 0 and e.maximum > 0)
    SetButton(view.action, true, ready and plan.count > 0 and plan.count <= e.maximum)
    if pending then UI.Working(view.action) end
    view.description:SetText(e.description)
end

local function UpdateFilters()
    for mode, button in pairs(view.tabs) do SetButton(button, filter.mode == mode) end
    for kind, button in pairs(view.kinds) do SetButton(button, filter.kind == kind) end
    for key, button in pairs(view.effects) do SetButton(button, filter.effects[key]) end
    for key, button in pairs(view.flags) do SetButton(button, filter[key]) end
    for name, button in pairs(view.sort) do SetButton(button, settings.sort == name) end
end

-- Share the available height between the two scrolling lists. Give any
-- space a short results list doesn't need back to the ingredients.
local function LayoutResults()
    local height = DEFAULT_RESULTS
    if session and MasterMode() and session.plan then
        local space = view.root:GetHeight() - RESULT_TOP - DETAIL_GAP - FOOTER_HEIGHT
        local rows = math.floor(space / (2 * DETAIL_ROW) + 0.5)
        height = math.max(height, math.min(rows, #session.plan.results) * DETAIL_ROW)
    end
    if view.results:GetHeight() == height then return end
    view.results:SetHeight(height)
    local top = RESULT_TOP + height + DETAIL_GAP
    view.heading:ClearAnchors()
    view.heading:SetAnchor(TOPLEFT, view.root, TOPLEFT, 526, top - 26)
    view.details:ClearAnchors()
    view.details:SetAnchor(TOPLEFT, view.root, TOPLEFT, 526, top)
    view.details:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 526, -FOOTER_HEIGHT)
end

-- A completed writ can still show results even when neither action
-- needs ingredients. Keep each table's headings with its own rows.
local function ShowWritTables(results, ingredients, reset)
    view.resultsTitle:SetHidden(#results == 0)
    view.resultHeading:SetHidden(#results == 0)
    view.results:SetHidden(#results == 0)
    ListData(view.results, results, reset)

    view.heading:SetText(#ingredients > 0 and "Ingredients" or "")
    view.countHeading:SetHidden(#ingredients == 0)
    view.details:SetHidden(#ingredients == 0)
    ListData(view.details, ingredients, reset)
end

local function ReviewTotals(plan, reset)
    ShowWritTables(plan.results, plan.ingredients, reset)
    local summary = string.format("%d %s  ·  %d %s", plan.crafts, plan.crafts == 1 and "craft" or "crafts",
        plan.total, plan.total == 1 and "item" or "items")
    return summary
end

local function ReviewMaster(reset, cached)
    local batch = pending and pending.plan
    local p = batch and batch.master and batch.current
        or master.Plan(session.entries, session.selection, session.byName, cached)
    session.selection, session.plan = p.selected, p
    LayoutResults()
    if session.review and (p.problem or not master.SameJobs(session.review, p.jobs)) then
        session.review = nil
        session.message = "Writs changed. Review the selection."
    end

    local selectable = #p.rows - p.ready - p.blocked
    view.selectAll.label:SetText("Select all (" .. selectable .. ")")
    SetButton(view.selectAll, false, not pending and p.count < selectable)
    SetButton(view.clearSelection, false, not pending and p.count > 0)
    SetButton(view.byQuality, not session.byName, not pending)
    SetButton(view.byName, session.byName, not pending)
    view.empty:SetText("No active quest or sealed provisioning writs.")
    view.empty:SetHidden(#p.rows > 0)
    ListData(view.list, p.rows, reset)
    view.reviewTitle:SetText(p.title)
    view.reviewHint:SetText(string.format("%d selected · %d ready · %d blocked", p.count, p.ready, p.blocked))
    view.space:SetText(string.format("Backpack slots · %d free · %d needed", p.free, p.slots))
    view.space:SetColor((p.slots > p.free and warning or muted):UnpackRGBA())
    local summary = ReviewTotals(p, reset)
    view.status:SetText(p.problem or (p.count > 0 and summary or ""))
    view.status:SetColor((p.problem and warning or gold):UnpackRGBA())
    view.confirmation(session.review and view.writAction, false)
    UI.SetActionText(view.writAction,
        UI.CraftLabel(session.review, p.count, "writ", "Craft selected"), true)
    view.writAction:SetHidden(batch and batch.master or false)
    view.stop:SetHidden(not (batch and batch.master))
    SetButton(view.writAction, true, not pending and not p.problem and p.count > 0
        and not ZO_CraftingUtils_IsPerformingCraftProcess())
    if batch and batch.master then
        local stopped = (pending.request or batch.sequence):IsStopped()
        UI.StopButton(view.stop, stopped)
        view.message:SetText(stopped and "Stopping after this step…" or
            string.format("%d of %d ready · Crafting %s", batch.finished, batch.count, p.jobs[1].entry.name))
    else
        view.message:SetText(session.message or "")
    end
end

-- Each quest needs its own minimum, but top-ups share the same stack.
local waitingForStock
local function WritJobPending(plan, id)
    return plan.requests:Pending(id, plan.questIndex) or (plan.kind == "topUp" and waitingForStock and waitingForStock[id])
end

local function WritTooltip(plan)
    local lines = { "In backpack" }
    for _, job in ipairs(plan.jobs) do
        lines[#lines + 1] = job.entry.name .. " · " .. job.before .. " → " .. (job.before + job.items)
    end
    lines[#lines + 1] = "\nIngredients"
    for _, item in ipairs(plan.ingredients) do
        lines[#lines + 1] = item.needed .. " × " .. item.name
    end
    return table.concat(lines, "\n")
end

local function WritAction(button, visible, kind, ready)
    local plan = catalogue.WritPlan(session.writ, visible, kind)
    plan.requests = dailyRequests
    if plan.questId then
        local keys = { plan.kind, plan.questId, plan.questIndex }
        plan.confirm = LibLFCrafting.NeedsConfirmation(plan.crafts)
        for _, job in ipairs(plan.jobs) do
            keys[#keys + 1] = table.concat({ job.entry.id, job.count, job.items, job.before, job.remaining }, ":")
            if LibLFCrafting.NeedsConfirmation(job.count, job.entry.quality) then plan.confirm = true end
        end
        plan.signature = table.concat(keys, "|")
    end
    if not pending then
        for _, job in ipairs(plan.jobs) do
            if WritJobPending(plan, job.entry.id) then
                plan.problem = "Waiting for the writ or inventory to update."
            end
        end
    end
    button.plan = not plan.problem and plan.total > 0 and plan or nil
    local summary = plan.problem
    if not session.writ then
        summary = ""
    elseif button.plan then
        summary = plan.crafts .. (plan.crafts == 1 and " craft" or " crafts") .. " · "
            .. plan.total .. (plan.total == 1 and " item" or " items")
    elseif plan.short then
        for _, item in ipairs(plan.ingredients) do
            if item.needed > item.owned then
                summary = "Not enough " .. item.name .. ". " .. item.needed .. " needed · " .. item.owned .. " available"
                break
            end
        end
    elseif not summary then
        if kind == "writ" then summary = ""
        elseif #plan.results == 0 then summary = "No recipes to top up"
        else summary = "Stack already full" end
    end
    button.summary:SetHeight(button.plan and 22 or 40)
    button.summary:SetMaxLineCount(button.plan and 1 or 2)
    button.summary:SetText(summary)
    button.summary:SetColor((plan.problem and warning or button.plan and gold or muted):UnpackRGBA())
    local enabled = ready and button.plan ~= nil
    SetButton(button, true, enabled)
    local text = enabled and WritTooltip(plan) or nil
    if text ~= button.tooltipText then
        button.tooltipText = text
        if text and InformationTooltip:GetOwner() == button then
            ClearButtonTooltip(button)
            ShowButtonTooltip(button)
        end
    end
    return plan
end

local function DailyAction()
    local plan = pending and pending.plan
    local sequence = plan and plan.daily and plan.sequence
    view.writAction:SetHidden(not not sequence)
    view.writAction.summary:SetHidden(not not sequence or (session.dailyReview ~= nil and session.dailyReview.kind == "writ"))
    view.stop:SetHidden(not sequence)
    if sequence then sequence:Draw(view.stop, view.message) end
end

local function ReviewWrit(visible, reset)
    local writ = session.writ
    local ready = not pending and not ZO_CraftingUtils_IsPerformingCraftProcess()
    local minimum = WritAction(view.writAction, visible, "writ", ready)
    local stock = WritAction(view.topUp, visible, "topUp", ready)
    local review = session.dailyReview
    local button = review and (review.kind == "topUp" and view.topUp or view.writAction)
    if review and (not button.plan or review.signature ~= button.plan.signature) then
        session.dailyReview, button = nil, nil
    end
    view.confirmation(button, true)
    UI.DailyLabel(view.writAction, writ and writ.ready, minimum.total)
    UI.DailyLabel(view.topUp, false, stock.total, true)
    if button then
        UI.SetActionText(button, UI.CraftLabel(true, button.plan.total, "item"), true)
    end
    view.writName:SetText(not writ and "No active provisioning writ"
        or writ.questType == QUEST_TYPE_HOLIDAY_EVENT and "Holiday Provisioning Quest" or "Daily Provisioning Writ")
    view.recipeHeading:SetHidden(#visible == 0)
    view.ownedHeading:SetHidden(#visible == 0)
    if filter.mode == "Daily writs" then
        DailyAction()
        -- The HUD follows the current setting independently of the preview.
        session.minimumShort, session.stockShort = minimum.short, stock.short
        RefreshTracker()
    end
    view.review:SetHidden(not writ)
    view.reviewTitle:SetText("Writ requirements")
    view.reviewHint:SetText("Hover over either crafting button to see which ingredients it uses and how many of each.")
    -- Both plans visit the same recipes in display order, even when a
    -- completed recipe needs no more crafts for one of the actions.
    for i, row in ipairs(stock.results) do
        row.outputs = (row.after - row.owned) .. "  /  " .. (minimum.results[i].after - row.owned)
    end
    -- Plans already total shared ingredients. Merge only their display
    -- rows, including costs unique to either action.
    local rows, byId = {}, {}
    for _, plan in ipairs({ stock, minimum }) do
        for _, item in ipairs(plan.ingredients) do
            local id = GetItemLinkItemId(item.link)
            local row = byId[id]
            if not row then
                row = { name = item.name, link = item.link, icon = item.icon, owned = item.owned }
                byId[id] = row
                rows[#rows + 1] = row
            end
            row[plan.kind .. "Cost"] = item.needed
        end
    end
    ShowWritTables(stock.results, rows, reset)
    if writ and writ.ready and not next(writ.remaining) then
        view.empty:SetText("Ready for delivery. No recipe details available.")
    end
end

RefreshList = function(reset, cached)
    if not session or view.resetting then return end
    UpdateFilters()
    if MasterMode() then return ReviewMaster(reset, cached) end
    local visible, choice = {}, nil
    filter.search = zo_strlower(view.search:GetText())
    for _, entry in ipairs(session.candidates) do
        entry.favourite = settings.favourites[entry.key]
        if catalogue.Matches(entry, filter) then
            visible[#visible + 1] = entry
            if selected and selected.key == entry.key then choice = entry end
        end
    end
    local writ = WritMode()
    catalogue.Sort(visible, writ and "Name" or settings.sort)
    session.visible = visible
    choice = choice or visible[1]
    if not writ and (not choice or not selected or choice.key ~= selected.key) then
        if choice then WriteBatches(choice, 1) end
        ZO_ScrollList_ResetToTop(view.details)
    end
    selected = not writ and choice or nil
    ListData(view.list, visible, reset)
    view.listHeader:SetText("Recipes (" .. #visible .. ")")
    view.empty:SetHidden(#visible > 0 or (writ and not session.writ))
    view.empty:SetText(writ and "No matching known recipes for this writ." or "No matches. Try clearing the filters.")
    view.message:SetText(pending and "Crafting…" or session.message or "")
    if writ then ReviewWrit(visible, reset) else RefreshDetail() end
end

-- The journal can credit a minimum craft before its portions arrive.
-- Conversely, a player may use some of the portions before credit arrives.
-- Remember both observations independently, even away from the fire.
local stockKey = NAME .. "Stock"
local function CheckStock(event, bag, slot)
    local id
    if event == EVENT_INVENTORY_SINGLE_SLOT_UPDATE then
        id = GetItemId(bag, slot)
        if not waitingForStock or not waitingForStock[id] then return end
    end
    -- Rebuild the watch list from the surviving requests. A failure,
    -- timeout or quest replacement can remove the last one.
    local needed
    local function Observe(_, key, request)
        if not request.arrived and (not id or id == key) then
            local backpack = GetItemLinkStacks(request.link)
            request.arrived = backpack >= request.after
        end
        if not request.arrived then
            needed = needed or {}
            needed[key] = true
        end
        return request.arrived and request.journalReady
    end
    dailyRequests:Check(nil, Observe)
    masterRequests:Check(nil, Observe)
    if needed and not waitingForStock then
        EVENT_MANAGER:RegisterForEvent(stockKey, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, CheckStock)
        EVENT_MANAGER:AddFilterForEvent(stockKey, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:RegisterForEvent(stockKey, EVENT_INVENTORY_FULL_UPDATE, CheckStock)
    elseif waitingForStock and not needed then
        EVENT_MANAGER:UnregisterForEvent(stockKey, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(stockKey, EVENT_INVENTORY_FULL_UPDATE)
    end
    waitingForStock = needed
    if event and session and WritMode() then ScheduleRefresh() end
end

local function Credit(writ, id, request)
    if not writ then return false end
    local remaining = writ.remaining[id]
    if not remaining or remaining <= request.remaining then request.journalReady = true end
    return request.journalReady and request.arrived
end

local function CheckSubmitted(writ)
    local requests = writ.master and masterRequests or dailyRequests
    requests:Check(writ.index, function(_, id, request) return Credit(writ, id, request) end)
    if waitingForStock then CheckStock() end
end

local function DailyCredit(index, id, request)
    return Credit(catalogue.DailyProgress(index), id, request)
end

local function MasterCredit(index, id, request)
    return Credit(catalogue.AcceptedProgress(index), id, request)
end

local function JournalChanged(requests, index, credited)
    requests:QuestChanged(index, credited)
end

local function WritRecipes(writ, byResult)
    local candidates, missing = {}, {}
    if not writ then return candidates, missing end
    -- Credited results (zero remaining) still participate in top-ups.
    for id, remaining in pairs(writ.remaining) do
        local recipes = byResult[id]
        if recipes then
            for _, entry in ipairs(recipes) do
                if entry.kind then
                    entry.amounts = catalogue.WritAmounts(entry, remaining)
                    candidates[#candidates + 1] = entry
                end
            end
        else
            local station, list, index = GetRecipeInfoFromItemId(id)
            if station == CRAFTING_TYPE_PROVISIONING and list and index then
                local _, name = GetRecipeInfo(list, index)
                missing[#missing + 1] = zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
            end
        end
    end
    return candidates, missing
end

local function RefreshRecipes(rebuild)
    if rebuild then
        local previousCategory = filter.category
        local categories
        session.entries, categories, session.byResult = catalogue.Build()
        table.insert(categories, 1, "All categories")
        Populate(view.category, categories, function(i, name)
            filter.category = i > 1 and name or nil
            RefreshList(true)
        end)
        filter.category = nil
        for i, category in ipairs(categories) do
            if i > 1 and category == previousCategory then
                filter.category = category
                view.category:SelectItemByIndex(i, true)
            end
        end
    end
    local previous = session.writ
    session.writ = nil
    if MasterMode() then
        masterRequests:Check(nil, MasterCredit)
        if waitingForStock then CheckStock() end
    end
    if filter.mode == "Daily writs" then session.writ = catalogue.JournalWrit(false) end
    if session.writ then CheckSubmitted(session.writ) end
    if WritMode() and not MasterMode() and (not previous or not session.writ or previous.id ~= session.writ.id) then
        session.message = nil
    end
    if MasterMode() then return RefreshList(false) end
    local names
    if WritMode() then
        session.candidates, names = WritRecipes(session.writ, session.byResult)
    else
        session.candidates, names = session.entries, {}
    end
    for _, entry in ipairs(session.candidates) do
        entry.writ = PROVISIONER.questRecipes[entry.id]
        catalogue.Refresh(entry)
    end
    view.missing:SetText(#names > 0 and "Unknown recipe · " .. table.concat(names, ", ") or "")
    RefreshList(false)
end

ScheduleRefresh = function()
    local current = session
    if not current or view.previewController:IsActive() or current.scheduled then return end
    current.scheduled = true
    zo_callLater(function()
        if session == current then
            current.scheduled = false
            if view.previewController:IsActive() then return end
            if filter.mode == "Furniture" then return view.furniture:Refresh() end
            RefreshRecipes(current.rebuild)
            current.rebuild = false
        end
    end, 100)
end

local function Invalidate()
    if session then
        session.rebuild = true
        view.furniture:Invalidate()
        ScheduleRefresh()
    end
end

local function CanShow()
    return PROVISIONER_SCENE:IsShowing() and GetCraftingInteractionType() == CRAFTING_TYPE_PROVISIONING
        and not IsInGamepadPreferredMode()
        and (not CraftStoreFixed_Cook or CraftStoreFixed_Cook:IsHidden())
end

local function FinishCraft(message)
    if pending and session then
        pending = nil
        if filter.mode == "Furniture" then return view.furniture:Finish(message) end
        if filter.mode == "Daily writs" then
            DailyAction()
            RefreshTracker()
        end
        -- Keep the requested backpack target when the finished items arrive.
        if filter.mode == "Cook" and selected and settings.quantityUnit ~= "target" then
            WriteBatches(selected, 1)
        end
        session.message = message
        view.message:SetText(message)
        SetButton(view.action, true, false)
    end
    ScheduleRefresh()
end

local function CanCraft(e, count)
    local known, _, _, _, _, _, station, id = GetRecipeInfo(e.list, e.index)
    if not known or station ~= CRAFTING_TYPE_PROVISIONING or id ~= e.id then
        Invalidate()
        return false
    end
    catalogue.Refresh(e)
    return count > 0 and count <= e.maximum
end

local ContinueMaster

-- A late result for another recipe must not release a detached request.
local function MatchesRecipe(id)
    local link = GetNumLastCraftingResultItemsAndPenalty() > 0 and GetLastCraftingResultItemLink(1, LINK_STYLE_DEFAULT)
    if link and link ~= "" and GetItemLinkItemId(link) == id then return true end

    return false, "Unexpected craft result. Check your inventory."
end

local function BeginRequest(e, plan)
    local action = { id = e.id, plan = plan }
    session.message = nil
    pending = action
    local function Expire(unanswered)
        if unanswered then
            CheckStock()
            ScheduleRefresh()
        end
        -- Switching tabs can detach the plan while the station still
        -- waits for the result of this particular request.
        if pending == action and not action.plan then FinishCraft("Check your inventory for the result.") end
    end
    local current = plan and plan.master and plan.current.jobs[1]
    if current and current.questIndex then
        -- Accepted orders can receive inventory and journal credit in
        -- either order. Keep tracking both even after leaving the fire.
        plan.questIndex, plan.requests = current.questIndex, masterRequests
        plan.sequence = LibLFCrafting.Crafting.Sequence({
            matches = MatchesRecipe,
            count = 1, questIndex = current.questIndex, questId = current.questId,
            current = function() return pending == action and action.plan == plan end,
            active = function() return MasterMode() and CanShow() end,
            -- A mixed batch also has to produce the reviewed number of
            -- eligible portions before we can start the next sealed order.
            verify = current.mixed and function()
                masterRequests:Check(current.questIndex, MasterCredit)
                if waitingForStock then CheckStock() end
                return not masterRequests:Pending(e.id, current.questIndex)
                    and master.Owned(e.id) == current.before + current.items
            end,
            finish = function(message)
                if message then return FinishCraft(message) end
                ContinueMaster(plan, false)
            end,
        })
        if not masterRequests:Begin(plan.sequence, { key = e.id, expire = Expire, data = {
            link = e.link, after = current.backpack + current.items, remaining = 0,
        } }) then
            FinishCraft("Waiting for the previous batch.")
            return false
        end
        CheckStock()
    elseif current then
        plan.questIndex, plan.requests, plan.sequence = nil, nil, nil
        local job = current
        local expected = job.before + job.items
        action.request = master.channel:Begin({
            key = e.id, matches = MatchesRecipe,
            current = function() return pending == action end,
            active = function() return MasterMode() and CanShow() end,
            verify = function() return master.Owned(action.id) == expected end,
            advance = function(_, stopped) ContinueMaster(plan, stopped) end,
            finish = FinishCraft, refresh = ScheduleRefresh,
        })
        if not action.request then
            FinishCraft("Waiting for the previous batch.")
            return false
        end
    elseif plan and plan.sequence then
        local job = plan.jobs[plan.sequence:Step() + 1]
        -- A top-up may fit fewer portions than the journal needs.
        local started = plan.requests:Begin(plan.sequence, { key = e.id, expire = Expire, data = {
            link = e.link, after = job.before + job.items,
            remaining = math.max(0, job.remaining - job.items),
            journalReady = job.remaining == 0,
        } })
        if not started then
            FinishCraft("Waiting for the writ or inventory to update.")
            return false
        end
        CheckStock()
        if plan.daily then RefreshTracker() end
    else
        zo_callLater(function()
            if pending == action then FinishCraft("Check your inventory for the result.") end
        end, 15000)
    end
    UI.Working(view.action)
    SetButton(view.writAction, true, false)
    SetButton(view.topUp, true, false)
    if plan and plan.master then
        for _, order in ipairs(plan.current.jobs[1].orders) do order.active = true end
        RefreshList(false)
    elseif plan and plan.daily then
        DailyAction()
    else
        view.message:SetText("Crafting…")
    end
end

local function Submit(e, count, plan)
    if BeginRequest(e, plan) == false then return end
    CraftProvisionerItem(e.list, e.index, count)
end

local function CraftMaster()
    if not session or pending or not CanShow() or ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    local previous, review = session.plan, session.review
    RefreshList(false)
    local p = session.plan
    if p.problem or p.count == 0 or not master.SameJobs(previous.jobs, p.jobs) then
        session.review = nil
        session.message = "Writs changed. Review the selection."
        RefreshList(false, p.rows)
        return
    end
    if not review then
        session.review, session.message = p.jobs, nil
        RefreshList(false, p.rows)
        return
    end
    if not session.review then return end
    session.review = nil
    local job = p.jobs[1]
    Submit(job.entry, job.count, { master = true, current = p, count = p.count, finished = 0 })
end

ContinueMaster = function(batch, stopped)
    local jobs = batch.current.jobs
    local job = jobs[1]
    for _, order in ipairs(job.orders) do session.selection[order.key] = nil end
    batch.finished = batch.finished + #job.orders
    if batch.finished == batch.count then return FinishCraft("Crafting finished.") end
    if stopped then return FinishCraft(string.format("Stopped after %d of %d.", batch.finished, batch.count)) end
    local p = master.Plan(session.entries, session.selection, session.byName)
    if p.problem or not master.SameJobs(jobs, p.jobs, 1) then
        return FinishCraft("Writs or ingredients changed. Check your backpack.")
    end
    batch.current = p
    Submit(p.jobs[1].entry, p.jobs[1].count, batch)
end

local function Craft()
    if not session or filter.mode ~= "Cook" or view.previewController:IsActive() or not selected or pending or not CanShow()
        or ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    local shown = session.cookPreview
    if not shown or not CanCraft(selected, shown.count) then
        RefreshList(false)
        view.message:SetText("Check ingredients and quantity.")
        return
    end

    -- A stock change can alter the surplus without changing the batch count.
    local plan = CookPlan(selected)
    if plan.signature ~= shown.signature then
        RefreshDetail()
        view.message:SetText("Check the ingredients and quantities again.")
        return
    end
    if session.cookReview ~= plan.signature and LibLFCrafting.NeedsConfirmation(plan.count, selected.quality) then
        session.cookReview = plan.signature
        RefreshDetail()
        return
    end
    session.cookReview = nil
    view.cookConfirmation(false)
    Submit(selected, plan.count)
end

local function CheckJob(plan, job, writ)
    local entry = job.entry
    if not writ or writ.id ~= plan.questId or writ.index ~= plan.questIndex
        or writ.remaining[entry.id] ~= job.remaining or WritJobPending(plan, entry.id) then return false end
    local amounts = catalogue.WritAmounts(entry, writ.remaining[entry.id])
    if not amounts or amounts.owned ~= job.before then return false end
    return amounts[plan.kind].count == job.count and amounts[plan.kind].items == job.items
        and CanCraft(entry, job.count)
end

local function CraftWrit(button, automatic)
    local plan = button.plan
    if not plan or pending or not session or not WritMode() or MasterMode() or not CanShow()
        or ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    local writ = catalogue.JournalWrit(false)
    if automatic then
        if not plan.daily or not writ then return end
        if plan.kind == "topUp" then
            if not AutoTopUp(writ) then return end
        elseif writ.ready then return end
    end
    for _, job in ipairs(plan.jobs) do
        if not CheckJob(plan, job, writ) then
            session.message = "Writ or inventory changed. Check the updated quantities."
            ScheduleRefresh()
            return
        end
    end
    -- Recheck pooled ingredients as well as the per-recipe limits above.
    if catalogue.WritPlan(writ, session.visible, plan.kind).problem then
        ScheduleRefresh()
        return
    end
    if not automatic and plan.confirm and not session.dailyReview then
        session.dailyReview = plan
        RefreshList(false)
        return
    end
    if session.dailyReview and session.dailyReview.signature ~= plan.signature then return end
    session.dailyReview = nil
    view.confirmation(nil, true)
    UI.DailyLabel(view.writAction, writ.ready, view.writAction.plan and view.writAction.plan.total)
    UI.DailyLabel(view.topUp, false, view.topUp.plan and view.topUp.plan.total, true)
    local currentSession = session
    local sequence
    sequence = LibLFCrafting.Crafting.Sequence({
        matches = MatchesRecipe,
        count = #plan.jobs, questIndex = plan.questIndex, questId = plan.questId,
        current = function() return pending and pending.plan == plan and plan.sequence == sequence end,
        active = function() return session == currentSession and CanShow() and WritMode() and not MasterMode() end,
        autoClose = dailyOptions:AutoClose(automatic and plan.daily),
        advance = function(index)
            local job = plan.jobs[index]
            if CheckJob(plan, job, catalogue.JournalWrit(false)) then
                Submit(job.entry, job.count, plan)
            else
                FinishCraft("Writ or inventory changed. Check the remaining recipe.")
            end
        end,
        finish = function(message) FinishCraft(message or "Crafting finished.") end,
    })
    plan.sequence = sequence
    local first = plan.jobs[1]
    Submit(first.entry, first.count, plan)
end

local function OnCraftCompleted(_, skill)
    if skill ~= CRAFTING_TYPE_PROVISIONING then
        -- A different trade cannot answer our outstanding recipe.
        if pending and pending.plan then FinishCraft("Another craft started. Check your backpack.") end
        return
    end
    local action = pending
    local handled = master.channel:Complete()
    if waitingForStock then CheckStock() end
    if pending ~= action then return end

    if not action or not action.plan then
        FinishCraft("Crafting finished.")
    elseif handled then
        action.completed = true
        ScheduleRefresh()
    end
end

-- Only watch bag changes that the recipe manager may miss while the
-- sealed list is open. Ingredients use its normal RecipeDataUpdated event.
local function WatchBackpack(enable)
    local key = NAME .. "Station"
    if view.watching == enable then return end
    view.watching = enable
    if enable then
        EVENT_MANAGER:RegisterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, ScheduleRefresh)
        EVENT_MANAGER:AddFilterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:RegisterForEvent(key, EVENT_INVENTORY_FULL_UPDATE, ScheduleRefresh)
    else
        EVENT_MANAGER:UnregisterForEvent(key, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(key, EVENT_INVENTORY_FULL_UPDATE)
    end
end

local function ChangeMode(mode)
    if not session or (mode == filter.mode and pending and pending.plan) then return end
    view.furniture:Hide()
    local leavingDaily = filter.mode == "Daily writs" and mode ~= filter.mode
    view.resetting = true
    if pending and pending.plan then
        if pending.request or pending.completed then
            FinishCraft("Writ crafting stopped.")
        else
            pending.plan = nil
        end
    end
    session.message = nil
    session.selection, session.review, session.plan, session.byName = {}, nil, nil, false
    filter = { mode = mode, effects = {} }
    if leavingDaily then RefreshTracker() end
    local writ = WritMode()
    filter.kind = "All"
    WatchBackpack(MasterMode())
    local daily = mode == "Daily writs"
    view.masterBar:SetHidden(not MasterMode())
    view.space:SetHidden(not MasterMode())
    view.reviewHint:SetHeight(MasterMode() and 26 or 52)
    session.cookReview, session.cookPreview, session.dailyReview = nil, nil, nil
    view.unit:HideDropdown()
    view.calculation:SetHidden(true)
    view.status:SetHeight(37)
    view.cookConfirmation(false)
    view.confirmation(false)
    local compare = writ and not MasterMode()
    view.status:SetHidden(compare)
    view.resultHeading:SetText(compare and "Top up  /  Craft writ" or "Now  /  After")
    view.countHeading:SetText(compare and "Available" or "Needed / available")
    view.countHeading:SetWidth(compare and STOCK_WIDTH or 182)
    view.writHeading:SetHidden(not compare)
    view.topUpHeading:SetHidden(not compare)
    for _, button in ipairs({ view.topUp, view.writAction }) do
        button.summary:SetHidden(not compare)
        button.tooltipText = nil
        ClearButtonTooltip(button)
    end
    view.stop:SetHidden(true)
    selected = nil
    view.search:SetText("")
    view.content:SetHidden(mode == "Furniture")
    if mode == "Furniture" then
        view.search:LoseFocus()
        view.quantity:LoseFocus()
        for _, combo in ipairs({ view.category, view.level, view.quality }) do combo:HideDropdown() end
        UpdateFilters()
        view.resetting = false
        return view.furniture:Show(CRAFTING_TYPE_PROVISIONING)
    end
    view.cook:SetHidden(mode ~= "Cook")
    view.searchBG:SetHidden(writ)
    view.clear:SetHidden(writ)
    view.options:SetHidden(writ)
    view.writBar:SetHidden(not writ or MasterMode())
    view.review:SetHidden(not writ)
    if not writ then
        view.results:SetHidden(true)
        view.details:SetHidden(false)
    end
    LayoutResults()
    view.writAction:SetHidden(not writ)
    view.topUp:SetHidden(not writ or MasterMode())
    view.writAction.plan, view.topUp.plan = nil, nil
    for _, control in ipairs({ view.title, view.info, view.description, view.owned }) do
        control:SetHidden(writ)
    end
    if writ then
        view.search:LoseFocus()
        view.quantity:LoseFocus()
        for _, control in ipairs({ view.icon, view.star, view.quantityBG,
            view.unitControl, view.max, view.action }) do control:SetHidden(true) end
    end
    local y = mode == "Cook" and COOK_OPTIONS_TOP or MasterMode() and 140 or 178
    view.options:ClearAnchors()
    view.options:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, y)
    view.list:ClearAnchors()
    view.list:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, y + 56)
    local bottom = 20 + dailyOptions:Show(daily)
    view.list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 24, -bottom)
    RefreshRecipes(session.rebuild)
    session.rebuild = false
    for _, combo in ipairs({ view.category, view.level, view.quality }) do
        combo:SelectItemByIndex(1, true)
    end
    view.resetting = false
    RefreshList(true)
end

-- Only remove fragments belonging to the standalone cooking scene. The same
-- provisioner control also hosts designs at every other crafting station.
local function HideStock()
    for _, fragment in ipairs({ PROVISIONER_FRAGMENT, RIGHT_PANEL_BG_FRAGMENT }) do
        if PROVISIONER_SCENE:HasFragment(fragment) then
            removed[fragment] = true
            PROVISIONER_SCENE:RemoveFragment(fragment)
        end
    end
end

local function RestoreFragments()
    for fragment in pairs(removed) do
        removed[fragment] = nil
        if not PROVISIONER_SCENE:HasFragment(fragment) then PROVISIONER_SCENE:AddFragment(fragment) end
    end
end

local function ReturnToFurniture()
    view.root:SetHidden(false)
    ScheduleRefresh()
end

local function Close()
    WatchBackpack(false)
    view.previewController:Close()
    view.furniture:Hide()
    ClearButtonTooltip(view.writAction)
    ClearButtonTooltip(view.topUp)
    session, selected, pending = nil, nil, nil
    if filter.mode == "Daily writs" then RefreshTracker() end
    view.writAction.plan, view.topUp.plan = nil, nil
    ListData(view.results, {}, true)
    view.search:LoseFocus()
    view.quantity:LoseFocus()
    view.unit:HideDropdown()
    view.root:SetHidden(true)
    view.back:SetHidden(true)
    ListData(view.list, {}, true)
    ListData(view.details, {}, true)
end

local function RestoreStock()
    if not session then return end
    Close()
    RestoreFragments()
    view.back:SetHidden(false)
end

local function ShowAddon(enteringStation, fromStock)
    if session then return end
    if not CanShow() then
        RestoreFragments()
        return
    end
    HideStock()
    view.back:SetHidden(true)
    view.fit()
    session = { entries = {}, rebuild = true }
    local open, craft = dailyOptions:Entry(enteringStation, fromStock)
    local writ = open and catalogue.JournalWrit(false)
    local automatic = writ and craft
    local topUp = automatic and AutoTopUp(writ)
    ChangeMode(writ and "Daily writs" or "Cook")
    view.root:SetHidden(false)
    -- Only try once on entry, never on refresh or a UI handoff.
    if automatic then CraftWrit(topUp and view.topUp or view.writAction, true) end
end

local function QuantityChanged()
    session.cookReview, session.message = nil, nil
    view.message:SetText("")
    RefreshDetail()
end

-- Preserve the requested output when converting between items and a
-- backpack target. Only switching to batches rounds up the input.
local function ChangeUnit(index)
    local unit = quantityUnits[index]
    if unit == settings.quantityUnit or not session or filter.mode ~= "Cook" then return end

    view.quantity:LoseFocus()
    if selected and Quantity() > 0 then
        local plan = CookPlan(selected)
        if unit == "batches" then WriteQuantity(plan.count)
        elseif unit == "target" then WriteQuantity(plan.requested + plan.backpack)
        else WriteQuantity(plan.requested) end
    end
    settings.quantityUnit = unit
    QuantityChanged()
end

local function CreateFooter(content)
    local footer = UI.Footer(content, content)
    view.status = Label(footer, 0, 0, 443, 37, "", "ZoFontGameSmall", muted)
    view.status:SetMaxLineCount(2)
    view.calculation = SingleLine(footer, 0, 19, 443, 18, "", "ZoFontGameSmall", muted)
    view.quantityBG, view.quantity = Edit(footer, 0, 49, 50, "1")
    view.quantity:SetTextType(TEXT_TYPE_NUMERIC)
    view.quantity:SetMaxInputChars(5)
    view.quantity:SetHandler("OnTextChanged", function()
        if not view.settingQuantity and session and filter.mode == "Cook" then QuantityChanged() end
    end)

    view.unit, view.unitControl = Dropdown(footer, "QuantityUnit", 52, 50, 101)
    view.unit:SetFont("ZoFontGameSmall")
    local selectedUnit
    for i, unit in ipairs(quantityUnits) do
        if settings.quantityUnit == unit then selectedUnit = i end
    end
    Populate(view.unit, { "Batches", "Items", "Top up to" }, ChangeUnit, selectedUnit)

    view.max = Button(footer, 155, 49, 39, 30, "Max", function()
        if selected and selected.maximum > 0 then
            WriteBatches(selected, selected.maximum)
            QuantityChanged()
        end
    end)
    view.max.label:SetFont("ZoFontGameSmall")
    local width, height = UI.actionWidth, UI.actionHeight
    view.action = CraftButton(footer, 202, 45, width, Craft)
    local cancel = Button(footer, 202, 45, width, height, "Cancel", function()
        session.cookReview = nil
        RefreshDetail()
    end)
    view.cookConfirmation = UI.Confirmation(footer, view.action, cancel, 202, 45, 3, view.status)
    view.writAction = CraftButton(footer, 202, 45, width, function(button)
        if MasterMode() then CraftMaster() else CraftWrit(button) end
    end)
    view.topUp = CraftButton(footer, 0, 45, 194, function(button) CraftWrit(button) end)
    UI.SetActionText(view.topUp, "Top up stacks", true)
    local function Cancel()
        if MasterMode() then return SelectWrits(session.selection, session.byName, false) end
        session.dailyReview = nil
        RefreshList(false)
    end
    view.cancel = Button(footer, 202, 45, width, height, "Cancel", Cancel)
    view.confirmation = UI.DailyConfirmation(footer, {
        action = view.writAction, cancel = view.cancel, topUp = view.topUp, status = view.status, onCancel = Cancel,
    })
    view.stop = CraftButton(footer, 202, 45, width, function()
        if pending and pending.plan and pending.plan.daily then
            pending.plan.sequence:Stop()
            DailyAction()
        elseif pending and pending.plan and pending.plan.master then
            local request = pending.request or pending.plan.sequence
            request:Stop()
            UI.StopButton(view.stop, true)
            view.message:SetText("Stopping after this step…")
        end
    end)
    view.message = SingleLine(footer, 0, 89, 443, 25, "", "ZoFontGameSmall", gold)
end

-- Fill the rest of the toolbar with the sort selector.
local function SortSelector(parent, x, height, options, changed)
    local sort = Place(wm:CreateControl(nil, parent, CT_CONTROL), parent, x, 0, LIST_WIDTH - x, height)
    return UI.SegmentedSelector(sort, "Sort by:", 64, height, options, changed)
end

local function CreateView()
    view = UI.StationFrame({
        name = NAME, settings = settings, minHeight = HEIGHT, title = "Provisioning",
        stock = PROVISIONER, backWidth = 166, backAnchor = PROVISIONER.activeTab,
        onReturn = ShowAddon, onDefault = RestoreStock,
    })
    view.effects, view.flags = {}, {}

    local root = view.root

    if catalogue.foodBuff then catalogue.foodBuff:Watch(root, Invalidate) end

    view.tabs.Cook = Button(root, 24, 80, 148, 32, "Cook", function()
        ChangeMode("Cook")
    end, "EsoUI/Art/Inventory/inventory_tabIcon_Craftbag_provisioning_up.dds")
    UI.CraftingTabs(root, view.tabs, ChangeMode, {
        furniture = "Furniture", daily = "Daily writs", master = "Master writs",
    })

    if UI.StyleTabs then UI.StyleTabs(view) end

    local content = wm:CreateControl(nil, root, CT_CONTROL)
    content:SetAnchorFill(root)
    view.content = content
    view.searchBG, view.search = Edit(content, 24, 136, 354, "Search recipes or ingredients", true)
    view.search:SetHandler("OnTextChanged", function() RefreshList(true) end)
    view.clear = Button(content, 384, 136, 98, 30, "Clear all", function() ChangeMode(filter.mode) end)

    dailyOptions:Create(content, NAME, {
        width = LIST_WIDTH, margin = 20, firstIndex = 1,
        active = function() return session and filter.mode == "Daily writs" and CanShow() end,
        showTooltip = ShowButtonTooltip, clearTooltip = ClearButtonTooltip,
    })
    local bar = Place(wm:CreateControl(nil, content, CT_CONTROL), content, 24, 134, LIST_WIDTH, 100)
    view.writBar = bar
    view.writName = Label(bar, 0, 0, LIST_WIDTH, 34, "", "ZoFontWinH3", ivory)
    view.missing = Label(bar, 0, 34, LIST_WIDTH, 42, "", "ZoFontGameSmall", warning)
    view.missing:SetMaxLineCount(2)
    view.recipeHeading = Label(bar, 0, 76, 210, 20, "Recipe", "ZoFontGameSmall", muted)
    view.ownedHeading = Label(bar, 320, 76, 114, 20, "Owned", "ZoFontGameSmall", muted)
    view.ownedHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    local tools = Place(wm:CreateControl(nil, content, CT_CONTROL), content, 24, UI.selectionTop, LIST_WIDTH, 60)
    view.masterBar = tools
    view.selectAll, view.clearSelection = UI.SelectionButtons(tools, 0, 0, function()
        SelectWrits(session.plan.available, session.byName, false)
    end, function()
        SelectWrits({}, session.byName, false)
    end)

    local function SelectWritSort(byName)
        SelectWrits(session.selection, byName, true)
    end

    if UI.SegmentedSelector then
        local x = 2 * (UI.selectionWidth + UI.selectionGap)
        local buttons = SortSelector(tools, x, 30, { { false, "Quality" }, { true, "Name" } }, SelectWritSort)
        view.byQuality, view.byName = buttons[false], buttons[true]
    else
        view.byQuality, view.byName = UI.WritSort(tools, SelectWritSort)
    end

    Label(tools, 0, 38, 220, 20, "Master writ", "ZoFontGameSmall", muted)
    Label(tools, 320, 38, 114, 20, "Status", "ZoFontGameSmall", muted):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    local review = Place(wm:CreateControl(nil, content, CT_CONTROL), content, 526, 134, 443, 220)
    view.review = review
    view.reviewTitle = Label(review, 0, 0, 443, 34, "", "ZoFontWinH3", gold)
    view.reviewHint = Label(review, 0, 38, 443, 52, "")
    view.space = SingleLine(review, 0, 64, 443, 26, "", nil, muted)
    view.resultsTitle = Label(review, 0, 94, 222, 24, "Results", "ZoFontGameSmall", gold)
    view.resultHeading = Label(review, 224, 94, 182, 24, "Now  /  After", "ZoFontGameSmall", gold)
    view.resultHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.results = CreateList("Results", 526, RESULT_TOP, DETAIL_WIDTH, nil, true)

    local cook = Place(wm:CreateControl(nil, content, CT_CONTROL), content, 24, COOK_TOP, LIST_WIDTH, COOK_HEIGHT)
    view.cook = cook

    local function SelectKind(kind)
        filter.kind = kind
        filter.category = nil
        view.category:SelectItemByIndex(1, true)
        RefreshList(true)
    end

    if UI.SegmentedSelector then
        local types = Place(wm:CreateControl(nil, cook, CT_CONTROL), cook, 0, 0, 220, 28)
        view.kinds = UI.SegmentedSelector(types, "Type:", 48, 28, {
            { "All", "All" }, { "Food", "Food" }, { "Drink", "Drink" },
        }, SelectKind)
    else
        view.kinds = {}
        for i, kind in ipairs({ "All", "Food", "Drink" }) do
            view.kinds[kind] = Button(cook, (i - 1) * 75, 0, 70, 28, kind, function() SelectKind(kind) end)
        end
    end

    view.category = Dropdown(cook, "Category", 226, 0, 232)
    Label(cook, 0, 37, 98, 28, "Maximum", nil, gold)
    Label(cook, 0, 69, 98, 28, "Recovery", nil, gold)
    for i, effect in ipairs(catalogue.effects) do
        local key = effect[1]
        view.effects[key] = Button(cook, 100 + (i - 1) % 3 * 121, i <= 3 and 37 or 69, 116, 28,
            effect[2], function()
                filter.effects[key] = not filter.effects[key] or nil
                RefreshList(true)
            end, nil, "Require " .. effect[3])
        view.effects[key].fills = effectFills[string.upper(key)]
    end
    local function Flag(parent, x, y, width, height, key, label, hint)
        view.flags[key] = Button(parent, x, y, width, height, label, function()
            filter[key] = not filter[key]
            RefreshList(true)
        end, nil, hint)
    end
    Flag(cook, 0, 104, 152, 28, "exact", "Exact effects only", "Exclude other maximum and recovery bonuses")
    view.level = Dropdown(cook, "Level", 158, 104, 138)
    local levels = { 1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60, 100, 150, 200, 210 }
    local labels = { "Any level" }
    for _, level in ipairs(levels) do
        labels[#labels + 1] = level > 50 and "Up to CP " .. (level - 50) or "Up to Lv " .. level
    end
    Populate(view.level, labels, function(i)
        filter.level = levels[i - 1]
        RefreshList(true)
    end)
    view.quality = Dropdown(cook, "Quality", 302, 104, 156)
    local qualities = { "Any quality" }
    for quality, name in ipairs({ "Normal", "Fine", "Superior", "Epic", "Legendary" }) do
        qualities[quality + 1] = GetItemQualityColor(quality):Colorize(name)
    end
    Populate(view.quality, qualities, function(i)
        filter.quality = i > 1 and i - 1 or nil
        RefreshList(true)
    end)
    local options = Place(wm:CreateControl(nil, content, CT_CONTROL), content, 24, COOK_OPTIONS_TOP, LIST_WIDTH, 56)
    view.options = options
    Flag(options, 0, 0, 104, 26, "favourites", "Favorites")
    Flag(options, 110, 0, 104, 26, "craftable", "Craftable")

    local function SelectSort(name)
        settings.sort = name
        RefreshList(true)
    end

    if UI.SegmentedSelector then
        view.sort = SortSelector(options, 220, 26, { { "Name", "Name" }, { "Level", "Level" } }, SelectSort)
    else
        view.sort = {}
        Label(options, 230, 0, 62, 26, "Sort by", "ZoFontGameSmall", muted)
        for i, name in ipairs({ "Name", "Level" }) do
            view.sort[name] = Button(options, 292 + (i - 1) * 85, 0, 81, 26, name, function() SelectSort(name) end)
        end
    end

    view.listHeader = Label(options, 0, 32, 200, 20, "", "ZoFontGameSmall", muted)
    Label(options, 320, 32, 114, 20, "Crafts", "ZoFontGameSmall", muted):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.list = CreateList("Recipes", 24, COOK_OPTIONS_TOP + 56, LIST_WIDTH, 20, false)
    view.empty = Label(view.list, 4, 4, 420, 48, "", nil, muted)

    view.icon = Icon(content, 526, 144, 38)
    view.title = Label(content, 575, 132, 340, 60, "", "ZoFontWinH3")
    view.title:SetMaxLineCount(2)
    LinkHandlers(view.title)
    view.star = Button(content, 925, 147, 44, 32, "", function()
        if selected then
            settings.favourites[selected.key] = not selected.favourite or nil
            RefreshList(false)
        end
    end, nil, "Toggle favorite")
    view.star.icon = Icon(view.star, 10, 4, 24, FAVOURITE_TEXTURE)
    view.info = SingleLine(content, 526, 194, 443, 26, "", nil, gold)
    view.description = Label(content, 526, 224, 443, 104, "")
    view.description:SetMaxLineCount(5)
    view.description:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    view.owned = Label(content, 526, 334, 443, 24, "")
    local detailTop = RESULT_TOP + DEFAULT_RESULTS + DETAIL_GAP
    view.heading = Label(content, 526, detailTop - 26, 200, 24, "", "ZoFontGameSmall", gold)
    view.details = CreateList("Details", 526, detailTop, DETAIL_WIDTH, FOOTER_HEIGHT, true)
    view.countHeading = Label(content, 0, 0, 182, 24, "Needed / available", "ZoFontGameSmall", gold)
    view.countHeading:ClearAnchors()
    view.countHeading:SetAnchor(TOPRIGHT, view.details:GetNamedChild("Contents"), TOPRIGHT, -8, -26)
    view.countHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.writHeading, view.topUpHeading = DailyCosts(view.countHeading, view.countHeading, 24, true)
    root:SetHandler("OnRectHeightChanged", LayoutResults)
    CreateFooter(content)
    view.previewController = LibLFCrafting.Preview.Create({
        name = NAME, scene = PROVISIONER_SCENE,
        active = function() return session and filter.mode == "Furniture" and not pending and CanShow() end,
        closed = ReturnToFurniture,
        failed = function()
            view.furniture:PreviewFailed()
            ReturnToFurniture()
        end,
    })
    view.furniture = LibLFCrafting.Furniture.Create({
        parent = view.root, name = NAME,
        preview = view.previewController, favourites = settings.favourites,
        active = function() return session and filter.mode == "Furniture" and CanShow() end,
        pending = function() return pending end,
        begin = function(entry) BeginRequest(entry) end,
    })
end

local function LoadSettings()
    settings = ZO_SavedVars:NewCharacterIdSettings(NAME .. "SavedVariables", 1, nil, {})
    if type(settings.height) ~= "number" or not (settings.height >= HEIGHT and settings.height < math.huge) then
        settings.height = HEIGHT
    end
    if type(settings.position) ~= "table" then settings.position = {} end
    for _, axis in ipairs({ "x", "y" }) do
        local value = settings.position[axis]
        if type(value) ~= "number" or not (math.abs(value) < math.huge) then settings.position[axis] = nil end
    end
    dailyOptions = LibLFCrafting.DailyWrits.Options({
        settings = settings, skill = CRAFTING_TYPE_PROVISIONING, extras = { topUpOption },
    })
    if type(settings.markCompleted) ~= "boolean" then settings.markCompleted = true end
    if settings.sort ~= "Level" and settings.sort ~= "Name" then settings.sort = "Name" end
    if settings.quantityUnit ~= "items" and settings.quantityUnit ~= "target" then settings.quantityUnit = "batches" end
    if type(settings.favourites) ~= "table" then settings.favourites = {} end
    for key, value in pairs(settings.favourites) do
        if type(key) ~= "string" or not key:match("^%d+$") or value ~= true then
            settings.favourites[key] = nil
        end
    end
end

local function RegisterSettings()
    local apply = master.InitializeInventoryMarkers(settings)
    LibLFCrafting.DailyWrits.RegisterSettings(NAME, dailyOptions, {
        type = "checkbox", default = true,
        tooltip = "Show a green tick when you have enough food or drink left for a sealed writ after covering accepted writs.",
        getFunc = function() return settings.markCompleted end,
        setFunc = function(value)
            settings.markCompleted = value
            apply()
        end,
    })
end

local function RegisterCallbacks()
    LibLFCrafting.MasterWrits.RegisterResultFilter(NAME, function(link)
        return pending and pending.plan and pending.plan.master and CanShow()
            and GetItemLinkItemId(link) == pending.id
    end)
    PROVISIONER_SCENE:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            if CanShow() then HideStock() end
        elseif state == SCENE_SHOWN then
            -- Other station addons may still be handling the interaction.
            zo_callLater(function()
                if PROVISIONER_SCENE:IsShowing() then ShowAddon(true) end
            end, 0)
        elseif state == SCENE_HIDING then
            Close()
        elseif state == SCENE_HIDDEN then
            RestoreFragments()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, view.fit)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        if IsInGamepadPreferredMode() then
            Close()
            RestoreFragments()
        elseif CanShow() then
            ShowAddon()
        end
    end)
    -- Reuse the game's inventory invalidation rather than subscribe to all slots.
    PROVISIONER_MANAGER:RegisterCallback("RecipeDataUpdated", ScheduleRefresh)
    CRAFT_ADVISOR_MANAGER:RegisterCallback("QuestInformationUpdated", ScheduleRefresh)
    local function QuestChanged(_, index)
        JournalChanged(dailyRequests, index, DailyCredit)
        JournalChanged(masterRequests, index, MasterCredit)
        if waitingForStock then CheckStock() end
        if session and (filter.mode == "Master writs"
            or (filter.mode == "Daily writs" and (not index or not session.writ or session.writ.index == index))) then
            ScheduleRefresh()
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_CONDITION_COUNTER_CHANGED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_ADVANCED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_ADDED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_LIST_UPDATED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_REMOVED, function(_, _, index)
        dailyRequests:Remove(index)
        masterRequests:Remove(index)
        if waitingForStock then CheckStock() end
        if pending and pending.plan and pending.plan.questIndex == index then
            FinishCraft("Writ crafting stopped.")
        end
        if WritMode() then ScheduleRefresh() end
    end)
    for _, event in ipairs({ EVENT_RECIPE_LEARNED, EVENT_MULTIPLE_RECIPES_LEARNED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, Invalidate)
    end
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", function()
        if session then
            SetButton(view.action, true, false)
            view.furniture:UpdateAction()
            SetButton(view.writAction, true, false)
            SetButton(view.topUp, true, false)
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", ScheduleRefresh)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, OnCraftCompleted)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_CRAFT_COMPLETED, REGISTER_FILTER_IS_IN_GAMEPAD_PREFERRED_MODE, false)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, result)
        local message = GetString("SI_TRADESKILLRESULT", result)
        master.channel:Fail(message)
        if waitingForStock then CheckStock() end
        if pending and not pending.request then FinishCraft(message) end
        ScheduleRefresh()
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    LoadSettings()
    dailyOptions:Register(CRAFTING_TYPE_PROVISIONING, {
        station = DailyStationStatus, requirement = catalogue.WritRequirement,
    })
    CreateView()
    RegisterSettings()
    RegisterCallbacks()
end)
