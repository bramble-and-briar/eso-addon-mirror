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
local wm = WINDOW_MANAGER
local WIDTH, HEIGHT = 1000, 690
local DEFAULT_OFFSET_X = 240
local LIST_WIDTH, DETAIL_WIDTH = 458, 430
local FAVOURITE_TEXTURE = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local transparent = { 0, 0, 0, 0 }
local gold = ZO_ColorDef:New(0.92, 0.73, 0.45)
local ivory = ZO_ColorDef:New(0.95, 0.91, 0.84)
local muted = ZO_ColorDef:New(0.75, 0.70, 0.64)
local warning = ZO_ColorDef:New(1, 0.63, 0.51)
local active = { 0.24, 0.18, 0.11, 1 }
local idle = { 0.11, 0.10, 0.08, 1 }

local craftFill = { 0.34, 0.20, 0.065, 1 }
local craftHover = { 0.48, 0.29, 0.08, 1 }

local view, settings, session, selected, pending
local filter = { mode = "Cook" }
local removed = {}
local RefreshList

local function Place(control, parent, x, y, width, height)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, height)
    return control
end

local function Label(parent, x, y, width, height, text, font, color)
    local control = Place(wm:CreateControl(nil, parent, CT_LABEL), parent, x, y, width, height)
    control:SetFont(font or "ZoFontGame")
    control:SetColor((color or ivory):UnpackRGBA())
    control:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    control:SetText(text or "")
    return control
end

local function Panel(parent, x, y, width, height, fill)
    local control = Place(wm:CreateControl(nil, parent, CT_BACKDROP), parent, x, y, width, height)
    control:SetDrawLayer(DL_BACKGROUND)
    control:SetCenterColor(unpack(fill))
    control:SetEdgeColor(0.30, 0.24, 0.18, 1)
    control:SetMouseEnabled(false)
    return control
end

local function Icon(parent, x, y, size, texture)
    local control = Place(wm:CreateControl(nil, parent, CT_TEXTURE), parent, x, y, size, size)
    control:SetMouseEnabled(false)
    if texture then
        control:SetTexture(texture)
    end
    return control
end

local function SetButton(button, isActive, isEnabled)
    button.selected = isActive
    button:SetEnabled(isEnabled ~= false)
    button:SetAlpha(isEnabled == false and 0.48 or 1)
    button.backdrop:SetCenterColor(unpack(button.craft and craftFill or isActive and active or idle))
    button.label:SetColor((isActive and not button.craft and gold or ivory):UnpackRGBA())
end

local function ShowButtonTooltip(button)
    InitializeTooltip(InformationTooltip, button, BOTTOMRIGHT, 0, -8, TOPRIGHT)
    SetTooltipText(InformationTooltip, button.tooltipText)
end

local function ClearButtonTooltip(button)
    if InformationTooltip:GetOwner() == button then
        ClearTooltip(InformationTooltip)
    end
end

local function Button(parent, x, y, width, height, text, onClick, texture, tooltipText)
    local control = Place(wm:CreateControl(nil, parent, CT_BUTTON), parent, x, y, width, height)
    control:SetMouseEnabled(true)
    control.backdrop = Panel(control, 0, 0, width, height, idle)
    local offset = texture and 32 or 0
    if texture then
        Icon(control, 6, (height - 22) / 2, 22, texture)
    end
    control.label = Label(control, offset, 0, width - offset, height, text)
    control.label:SetHorizontalAlignment(texture and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER)
    control.tooltipText = tooltipText
    control:SetHandler("OnClicked", onClick)
    control:SetHandler("OnMouseEnter", function()
        local state = control:GetState()
        if state ~= BSTATE_DISABLED and state ~= BSTATE_DISABLED_PRESSED then
            control.backdrop:SetCenterColor(unpack(control.craft and craftHover or active))
            if tooltipText then
                ShowButtonTooltip(control)
            end
        end
    end)
    control:SetHandler("OnMouseExit", function()
        control.backdrop:SetCenterColor(unpack(control.craft and craftFill or control.selected and active or idle))
        if tooltipText then
            ClearButtonTooltip(control)
        end
    end)
    if tooltipText then
        control:SetHandler("OnEffectivelyHidden", ClearButtonTooltip)
    end
    return control
end

local function CraftButton(parent, x, y, width, height, onClick)
    local button = Button(parent, x, y, width, height, "Craft", onClick,
        "EsoUI/Art/Crafting/smithing_tabIcon_creation_up.dds")
    button.craft = true
    button.backdrop:SetEdgeColor(gold:UnpackRGBA())
    button.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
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
    return combo
end

local function Populate(combo, labels, onSelect)
    combo:ClearItems()
    for i, text in ipairs(labels) do
        combo:AddItem(combo:CreateItemEntry(text, function() onSelect(i, text) end))
    end
    combo:SelectItemByIndex(1, true)
end

local function Quantity()
    return math.max(1, math.floor(tonumber(view.quantity:GetText()) or 1))
end

local function WriteQuantity(value)
    view.settingQuantity = true
    view.quantity:SetText(tostring(value))
    view.settingQuantity = false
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
    end
end

local function FitWindowToScreen()
    local width, height = GuiRoot:GetDimensions()
    local availableHeight = math.max(1, height - 108)
    local scale = math.min(1, math.max(1, width - 32) / WIDTH, availableHeight / HEIGHT)
    local maxHeight = math.max(HEIGHT, availableHeight / scale)
    view.root:SetScale(scale)
    view.root:SetDimensionConstraints(WIDTH, HEIGHT, WIDTH, maxHeight)
    view.root:SetHeight(math.max(HEIGHT, math.min(settings.height or HEIGHT, maxHeight)))
    local position = settings.position
    view.root:ClearAnchors()
    view.root:SetAnchor(CENTER, GuiRoot, CENTER, position.x or math.min(DEFAULT_OFFSET_X, width * 0.14), position.y or 0)
end

local function SaveWindowPosition(root)
    local x, y = root:GetCenter()
    local centerX, centerY = GuiRoot:GetCenter()
    settings.position.x, settings.position.y = x - centerX, y - centerY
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
        if row.fill then row.fill:SetCenterColor(unpack(row.data == selected and active or transparent)) end
        ClearItem(row)
    end)
    control:SetHandler("OnEffectivelyHidden", ClearItem)
    control:SetHandler("OnMouseUp", function(row, button, inside)
        if not inside or not row.link then return end
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            ZO_LinkHandler_InsertLink(row.link)
        elseif button == MOUSE_BUTTON_INDEX_LEFT and row.data and row.data.key and filter.mode ~= "Writs" then
            selected = row.data
            WriteQuantity(1)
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

local function SetupRow(row, entry, detail, width, height)
    if not row.fill then
        row:SetHeight(height)
        row.fill = Panel(row, 0, 0, width, height - 1, transparent)
        row.fill:SetEdgeColor(0, 0, 0, 0)
        row.icon = Icon(row, 6, (height - 28) / 2, 28)
        row.nameLabel = SingleLine(row, 42, 0, width - (detail and 178 or 112), detail and height or 24)
        row.value = SingleLine(row, width - 134, 0, 126, detail and height or 24, "", "ZoFontGameSmall")
        row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        if not detail then
            row.star = Icon(row, 42, 3, 18, FAVOURITE_TEXTURE)
            row.subtitle = SingleLine(row, 42, 22, width - 46, 20, "", "ZoFontGameSmall", muted)
        end
        LinkHandlers(row)
    end
    row.data, row.link = entry, entry.link
    row.fill:SetCenterColor(unpack(entry == selected and active or transparent))
    row.icon:SetTexture(entry.icon)
    local writ = filter.mode == "Writs"
    if row.star then
        local starred = entry.favourite and not writ
        local inset = starred and 22 or 0
        row.star:SetHidden(not starred)
        row.nameLabel:ClearAnchors()
        Place(row.nameLabel, row, 42 + inset, 0, width - 112 - inset, 24)
    end
    row.nameLabel:SetText(entry.name)
    row.nameLabel:SetColor((entry.quality and GetItemQualityColor(entry.quality) or ivory):UnpackRGBA())
    if entry.after then
        row.value:SetText(string.format("%d  /  %d", entry.owned, entry.after))
        row.value:SetColor((entry.after > entry.owned and gold or muted):UnpackRGBA())
    elseif detail then
        row.value:SetText(entry.needed .. "  /  " .. entry.owned)
        row.value:SetColor((entry.owned < entry.needed and warning or muted):UnpackRGBA())
    elseif writ then
        local a = entry.amounts
        row.value:SetText(a and tostring(a.owned) or "")
        row.value:SetColor(muted:UnpackRGBA())
        local batch = a and a[filter.kind]
        if not batch then
            row.subtitle:SetText("Quantity unavailable")
        elseif batch.count == 0 then
            row.subtitle:SetText(filter.kind == "writ" and "Requirement met" or "Already stocked")
        else
            row.subtitle:SetText(string.format("Make %d  ·  %d %s", batch.items, batch.count,
                batch.count == 1 and "craft" or "crafts"))
        end
    else
        row.value:SetText(entry.maximum > 0 and tostring(entry.maximum) or "—")
        row.value:SetColor((entry.maximum > 0 and gold or muted):UnpackRGBA())
        local prefix = entry.writ and "Writ · " or ""
        if not entry.furniture then prefix = prefix .. entry.levelText .. " · " end
        row.subtitle:SetText(prefix .. (entry.summary ~= "" and entry.summary or entry.category))
    end
end

local function CreateList(name, x, y, width, bottom, detail)
    local list = wm:CreateControlFromVirtual(NAME .. name, view.root, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, view.root, TOPLEFT, x, y)
    if bottom then
        list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, x, -bottom)
    else
        list:SetHeight(102)
    end
    list:SetWidth(width)
    local contents = list:GetNamedChild("Contents")
    local height = detail and 34 or 46
    ZO_ScrollList_AddDataType(list, 1, NAME .. "ListRow", height, function(row, entry)
        SetupRow(row, entry, detail, contents:GetWidth(), height)
    end)
    ZO_ScrollList_AddCommitOnHeightChange(list)
    return list
end

local function RefreshDetail()
    local e = selected
    view.preview:SetHidden(not (e and e.furniture))
    view.countHeading:SetHidden(not e)
    view.title.link = e and e.link
    view.title:SetText(e and e.name or "No recipe selected")
    view.title:SetColor((e and GetItemQualityColor(e.quality) or ivory):UnpackRGBA())
    view.icon:SetHidden(not e)
    view.star:SetHidden(not e)
    view.quantityBG:SetHidden(not e)
    view.quantityLabel:SetHidden(not e)
    view.max:SetHidden(not e)
    view.action:SetHidden(not e)
    if not e then
        for _, label in ipairs({ view.info, view.description, view.owned, view.status, view.heading, view.yield }) do
            label:SetText("")
        end
        ListData(view.details, {}, true)
        return
    end
    view.icon:SetTexture(e.icon)
    view.star.icon:SetDesaturation(e.favourite and 0 or 1)
    view.star.icon:SetAlpha(e.favourite and 1 or 0.55)
    view.star.tooltipText = e.favourite and "Remove from favourites" or "Add to favourites"
    SetButton(view.star, e.favourite)
    if InformationTooltip:GetOwner() == view.star then ShowButtonTooltip(view.star) end
    view.info:SetText(e.furniture and e.category or (e.kind .. " · " .. e.category .. " · " .. e.levelText))
    local backpack, bank = GetItemLinkStacks(e.link)
    view.owned:SetText(string.format("Owned     %d in backpack     %d in bank", backpack, bank))
    local crafts = Quantity()
    local items = GetRecipeResultQuantity(e.list, e.index, crafts)
    local ingredients, lowest, limiting = {}, math.huge
    for i, ingredient in ipairs(e.ingredients) do
        local owned = GetCurrentRecipeIngredientCount(e.list, e.index, i)
        local possible = math.floor(owned / ingredient.needed)
        if possible < lowest then lowest, limiting = possible, ingredient.name end
        ingredients[i] = {
            name = ingredient.name, icon = ingredient.icon, link = ingredient.link,
            needed = crafts * ingredient.needed, owned = owned,
        }
    end
    ListData(view.details, ingredients, false)
    view.heading:SetText("Ingredients")
    local status = e.problem
    if e.maximum > 0 then
        status = "Up to " .. e.maximum .. " crafts"
        if lowest == e.maximum then status = status .. " · Limited by " .. limiting end
        if crafts > e.maximum then status = "Too many crafts. " .. status end
    end
    local cost = GetCostToCraftProvisionerItem(e.list, e.index, crafts)
    if cost > 0 then status = status .. " · " .. cost .. " gold" end
    view.status:SetText(status)
    view.status:SetColor((crafts > e.maximum and warning or muted):UnpackRGBA())
    view.yield:SetText("Makes " .. items)
    view.action.label:SetText("Craft " .. items)
    SetButton(view.max, false, e.maximum > 0)
    SetButton(view.action, true, crafts <= e.maximum and not pending and not ZO_CraftingUtils_IsPerformingCraftProcess())
    view.description:SetText(e.description)
end

local function UpdateFilters()
    for mode, button in pairs(view.tabs) do SetButton(button, filter.mode == mode) end
    for kind, button in pairs(view.kinds) do SetButton(button, filter.kind == kind) end
    for key, button in pairs(view.effects) do SetButton(button, filter.effects[key]) end
    for key, button in pairs(view.flags) do SetButton(button, filter[key]) end
    for name, button in pairs(view.sort) do SetButton(button, settings.sort == name) end
end

local function ReviewWrit(visible, reset)
    local topUp = filter.kind == "topUp"
    local writ = session.writ
    local plan = catalogue.WritPlan(writ, visible, filter.kind)
    local ready = not pending and not ZO_CraftingUtils_IsPerformingCraftProcess()
    local done = not plan.problem and plan.total == 0
    view.writName:SetText(not writ and "Provisioning writs"
        or writ.master and "Master Provisioning Writ" or "Daily Provisioning Writ")
    SetButton(view.requirements, not topUp, not pending)
    SetButton(view.topUp, topUp, not pending)
    view.reviewTitle:SetText(topUp and "Top up stacks" or "Writ requirements")
    view.reviewHint:SetText(topUp and "Bring each item to at least 200 across your backpack and bank."
        or "Make the fewest whole batches needed to finish this writ.")
    ListData(view.results, plan.results, reset)
    ListData(view.details, plan.ingredients, reset)
    view.heading:SetText(#plan.ingredients > 0 and "Ingredients" or "")
    view.countHeading:SetHidden(#plan.ingredients == 0)
    local summary = string.format("%d %s  ·  %d %s", plan.crafts, plan.crafts == 1 and "craft" or "crafts",
        plan.total, plan.total == 1 and "item" or "items")
    if done then
        summary = topUp and "You have at least 200 of each item." or "All required items are ready."
    end
    view.status:SetText(plan.problem or summary)
    view.status:SetColor((plan.problem and warning or gold):UnpackRGBA())
    local label = "Craft writ"
    if topUp then
        label = plan.total > 0 and string.format("Craft %d %s", plan.total, plan.total == 1 and "item" or "items")
            or (done and "Already stocked" or "Craft items")
    elseif done then
        label = "Writ complete"
    end
    view.writAction.label:SetText(label)
    view.writAction.plan = not plan.problem and not done and plan or nil
    SetButton(view.writAction, true, ready and view.writAction.plan ~= nil)
end

RefreshList = function(reset)
    if not session or view.resetting then return end
    UpdateFilters()
    local visible, choice = {}, nil
    filter.search = zo_strlower(view.search:GetText())
    for _, entry in ipairs(session.entries) do
        entry.favourite = settings.favourites[entry.key]
        if catalogue.Matches(entry, filter) then
            visible[#visible + 1] = entry
            if selected and selected.key == entry.key then choice = entry end
        end
    end
    local writ = filter.mode == "Writs"
    catalogue.Sort(visible, writ and "Name" or settings.sort)
    session.visible = visible
    choice = choice or visible[1]
    if not writ and (not choice or not selected or choice.key ~= selected.key) then
        WriteQuantity(1)
        ZO_ScrollList_ResetToTop(view.details)
    end
    selected = not writ and choice or nil
    ListData(view.list, visible, reset)
    view.listHeader:SetText("Recipes (" .. #visible .. ")")
    view.empty:SetHidden(#visible > 0)
    view.empty:SetText(filter.mode == "Writs" and "No matching known recipes for this writ." or "No matches. Try clearing the filters.")
    view.message:SetText(pending and "Crafting…" or session.message or "")
    if writ then ReviewWrit(visible, reset) else RefreshDetail() end
end

local function RefreshRecipes(rebuild)
    if rebuild then
        local previousCategory = filter.category
        local categories
        session.entries, categories = catalogue.Build()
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
    session.writ = catalogue.SelectedWrit()
    if filter.mode == "Writs" and (not previous or not session.writ or previous.id ~= session.writ.id) then
        filter.kind = "writ"
        session.message = nil
    end
    local missing = {}
    for id in pairs(PROVISIONER.questRecipes) do missing[id] = true end
    for _, entry in ipairs(session.entries) do
        entry.writ = PROVISIONER.questRecipes[entry.id]
        entry.amounts = nil
        local remaining = session.writ and session.writ.remaining[entry.id]
        if remaining and not entry.furniture then
            entry.amounts = catalogue.WritAmounts(entry, remaining)
        end
        missing[entry.id] = nil
        catalogue.Refresh(entry)
    end
    local names = {}
    for id in pairs(missing) do
        local station, list, index = GetRecipeInfoFromItemId(id)
        if station == CRAFTING_TYPE_PROVISIONING and list and index then
            local _, name = GetRecipeInfo(list, index)
            names[#names + 1] = zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
        end
    end
    view.missing:SetText(#names > 0 and "Unknown recipe · " .. table.concat(names, ", ") or "")
    RefreshList(false)
end

local function ScheduleRefresh()
    local current = session
    if not current or current.preview or current.scheduled then return end
    current.scheduled = true
    zo_callLater(function()
        if session == current then
            current.scheduled = false
            if current.preview then return end
            RefreshRecipes(current.rebuild)
            current.rebuild = false
        end
    end, 100)
end

local function Invalidate()
    if session then
        session.rebuild = true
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
        WriteQuantity(1)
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

local function Submit(e, count, plan)
    local action = { id = e.id, plan = plan }
    session.message = nil
    pending = action
    SetButton(view.action, true, false)
    SetButton(view.writAction, true, false)
    SetButton(view.requirements, filter.kind == "writ", false)
    SetButton(view.topUp, filter.kind == "topUp", false)
    view.message:SetText("Crafting…")
    zo_callLater(function()
        if pending == action then FinishCraft("Check your inventory for the result.") end
    end, 15000)
    CraftProvisionerItem(e.list, e.index, count)
end

local function Craft()
    if not session or filter.mode == "Writs" or session.preview or not selected or pending or not CanShow()
        or ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    local count = Quantity()
    if not CanCraft(selected, count) then
        RefreshList(false)
        view.message:SetText("Check ingredients and quantity.")
        return
    end
    Submit(selected, count)
end

local function CheckJob(plan, job, writ)
    local entry = job.entry
    if not writ or writ.id ~= plan.questId or not writ.remaining[entry.id] then return false end
    local amounts = catalogue.WritAmounts(entry, writ.remaining[entry.id])
    return amounts and amounts[plan.kind].count == job.count and amounts[plan.kind].items == job.items
        and CanCraft(entry, job.count)
end

local function CraftWrit(button)
    local plan = button.plan
    if not plan or pending or not session or filter.mode ~= "Writs" or plan.kind ~= filter.kind or not CanShow()
        or ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    local writ = catalogue.SelectedWrit()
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
    plan.index = 1
    local first = plan.jobs[1]
    Submit(first.entry, first.count, plan)
end

-- Completion can precede the end of the crafting animation. Keep the first
-- action pending until ESO is idle, so its timeout also bounds the wait.
local function ContinueWrit(action)
    if pending ~= action then return end
    if not action.plan or not CanShow() or filter.mode ~= "Writs" then
        FinishCraft("Writ crafting stopped.")
    elseif ZO_CraftingUtils_IsPerformingCraftProcess() then
        zo_callLater(function() ContinueWrit(action) end, 100)
    else
        local plan = action.plan
        local job = plan.jobs[plan.index]
        if CheckJob(plan, job, catalogue.SelectedWrit()) then
            Submit(job.entry, job.count, plan)
        else
            FinishCraft("Writ or inventory changed. Check the remaining recipe.")
        end
    end
end

local function OnCraftCompleted(_, skill)
    if skill ~= CRAFTING_TYPE_PROVISIONING then return end
    local action = pending
    local plan = action and action.plan
    if not plan then
        FinishCraft("Crafting finished.")
        return
    end
    if action.completed then return end
    local link = GetNumLastCraftingResultItemsAndPenalty() > 0 and GetLastCraftingResultItemLink(1, LINK_STYLE_DEFAULT)
    if not link or link == "" or GetItemLinkItemId(link) ~= action.id then
        FinishCraft("Unexpected craft result. Check your inventory.")
        return
    end
    action.completed = true
    plan.index = plan.index + 1
    if not plan.jobs[plan.index] then
        FinishCraft("Crafting finished.")
    else
        ScheduleRefresh()
        zo_callLater(function() ContinueWrit(action) end, 100)
    end
end

local function ChangeMode(mode)
    if mode == "Writs" and pending and pending.plan then return end
    view.resetting = true
    if pending and pending.plan then
        if pending.completed then
            FinishCraft("Writ crafting stopped.")
        else
            pending.plan = nil
        end
    end
    session.message = nil
    local writ = mode == "Writs"
    filter = { mode = mode, kind = writ and "writ" or "All", effects = {} }
    selected = nil
    WriteQuantity(1)
    view.search:SetText("")
    view.search:SetDefaultText(mode == "Furniture" and "Search furniture or materials" or "Search recipes or ingredients")
    view.cook:SetHidden(mode ~= "Cook")
    view.searchBG:SetHidden(writ)
    view.clear:SetHidden(writ)
    view.options:SetHidden(writ)
    view.writBar:SetHidden(not writ)
    view.review:SetHidden(not writ)
    view.results:SetHidden(not writ)
    view.writAction:SetHidden(not writ)
    view.writAction.plan = nil
    for _, control in ipairs({ view.title, view.info, view.description, view.owned, view.yield }) do
        control:SetHidden(writ)
    end
    if writ then
        view.search:LoseFocus()
        view.quantity:LoseFocus()
        for _, control in ipairs({ view.icon, view.star, view.preview, view.quantityBG,
            view.quantityLabel, view.max, view.action }) do control:SetHidden(true) end
    end
    local y = mode == "Cook" and 342 or (writ and 222 or 178)
    view.options:ClearAnchors()
    view.options:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, y)
    view.list:ClearAnchors()
    view.list:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, y + 56)
    view.list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 24, -20)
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

local function ToggleCamera()
    ITEM_PREVIEW_KEYBOARD:ToggleInteractionCameraPreview(FRAME_TARGET_CRAFTING_FRAGMENT,
        FRAME_PLAYER_ON_SCENE_HIDDEN_FRAGMENT, CRAFTING_PREVIEW_OPTIONS_FRAGMENT)
end

local function EndPreview()
    if not session or not session.preview then return end
    session.preview = false
    view.endPreview:SetHidden(true)
    if ITEM_PREVIEW_KEYBOARD:IsInteractionCameraPreviewEnabled() then
        PROVISIONER:EndRecipePreview()
        ToggleCamera()
    end
end

local function StartPreview()
    if not session or not selected or not selected.furniture or pending
        or ZO_CraftingUtils_IsPerformingCraftProcess() or not CanShow()
        or ITEM_PREVIEW_KEYBOARD:IsInteractionCameraPreviewEnabled() then return end
    ToggleCamera()
    if ITEM_PREVIEW_KEYBOARD:IsInteractionCameraPreviewEnabled() then
        session.preview = true
        PROVISIONER:PreviewRecipe(selected.recipe)
        view.root:SetHidden(true)
        view.endPreview:SetHidden(false)
    end
end

local function Close()
    EndPreview()
    session, selected, pending = nil, nil, nil
    view.writAction.plan = nil
    ListData(view.results, {}, true)
    view.search:LoseFocus()
    view.quantity:LoseFocus()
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

local function ShowAddon()
    if session then return end
    if not CanShow() then
        RestoreFragments()
        return
    end
    HideStock()
    view.back:SetHidden(true)
    FitWindowToScreen()
    session = { entries = {} }
    view.resetting = true
    RefreshRecipes(true)
    ChangeMode("Cook")
    view.root:SetHidden(false)
end

local function CreateView()
    local root = wm:CreateTopLevelWindow(NAME .. "Window")
    root:SetDimensions(WIDTH, HEIGHT)
    root:SetResizeHandleSize(14)
    root:SetMovable(true)
    root:SetClampedToScreen(true)
    root:SetDrawTier(DT_MEDIUM)
    root:SetMouseEnabled(true)
    root:SetHidden(true)
    view = { root = root, tabs = {}, kinds = {}, effects = {}, flags = {}, sort = {} }
    FitWindowToScreen()
    root:SetHandler("OnMoveStop", SaveWindowPosition)
    root:SetHandler("OnResizeStop", function()
        settings.height = root:GetDesiredHeight()
        SaveWindowPosition(root)
    end)
    local background = Panel(root, 0, 0, WIDTH, HEIGHT, { 0.10, 0.087, 0.073, 1 })
    background:ClearAnchors()
    background:SetAnchorFill(root)
    local detailBackground = Panel(root, 504, 122, 495, HEIGHT - 123, { 0.069, 0.062, 0.055, 1 })
    detailBackground:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 504, -1)
    local resizeGrip = Panel(root, 0, 0, 34, 2, idle)
    resizeGrip:SetCenterColor(0.42, 0.35, 0.28, 1)
    resizeGrip:ClearAnchors()
    resizeGrip:SetAnchor(BOTTOM, root, BOTTOM, 0, -6)
    local header = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 0, 0, 816, 76)
    header:SetMouseEnabled(true)
    header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            root:StartMoving()
        end
    end)
    header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            root:StopMovingOrResizing()
        end
    end)
    Label(header, 24, 12, 300, 22, "LFProvisioner", "ZoFontGameSmall", gold)
    Label(header, 24, 34, 300, 38, "Provisioning", "ZoFontWinH2")
    view.back = Button(PROVISIONER.control, 0, 0, 166, 32, "Use LFProvisioner", ShowAddon)
    view.back:ClearAnchors()
    view.back:SetAnchor(RIGHT, PROVISIONER.activeTab, LEFT, -16, 0)
    view.back:SetHidden(true)
    Button(root, 827, 26, 149, 32, "Use default UI", RestoreStock)
    for i, tab in ipairs({ "Cook", "Writs", "Furniture" }) do
        view.tabs[tab] = Button(root, 24 + (i - 1) * 155, 80, 148, 32, tab, function() ChangeMode(tab) end)
    end
    view.searchBG, view.search = Edit(root, 24, 136, 354, "Search recipes or ingredients", true)
    view.search:SetHandler("OnTextChanged", function() RefreshList(true) end)
    view.clear = Button(root, 384, 136, 98, 30, "Clear all", function() ChangeMode(filter.mode) end)

    local bar = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 134, LIST_WIDTH, 144)
    view.writBar = bar
    view.writName = Label(bar, 0, 0, LIST_WIDTH, 34, "", "ZoFontWinH3", ivory)
    local function SwitchReview(kind)
        if not session or pending or filter.mode ~= "Writs" then return end
        filter.kind = kind
        session.message = nil
        RefreshList(true)
    end
    view.requirements = Button(bar, 0, 44, 224, 32, "Writ requirements", function() SwitchReview("writ") end)
    view.topUp = Button(bar, 234, 44, 224, 32, "Top up stacks", function() SwitchReview("topUp") end)
    view.missing = Label(bar, 0, 78, LIST_WIDTH, 42, "", "ZoFontGameSmall", warning)
    view.missing:SetMaxLineCount(2)
    Label(bar, 0, 120, 210, 20, "Recipe", "ZoFontGameSmall", muted)
    Label(bar, 320, 120, 114, 20, "Owned", "ZoFontGameSmall", muted):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    local review = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 526, 134, 443, 220)
    view.review = review
    view.reviewTitle = Label(review, 0, 0, 443, 34, "", "ZoFontWinH3", gold)
    view.reviewHint = Label(review, 0, 38, 443, 52, "")
    Label(review, 0, 94, 222, 24, "Results", "ZoFontGameSmall", gold)
    Label(review, 224, 94, 182, 24, "Now  /  After", "ZoFontGameSmall", gold):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.results = CreateList("Results", 526, 254, DETAIL_WIDTH, nil, true)

    local cook = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 176, 458, 164)
    view.cook = cook
    for i, kind in ipairs({ "All", "Food", "Drink" }) do
        view.kinds[kind] = Button(cook, (i - 1) * 75, 0, 70, 28, kind, function()
            filter.kind = kind
            filter.category = nil
            view.category:SelectItemByIndex(1, true)
            RefreshList(true)
        end)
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
    end
    local function Flag(parent, x, y, width, key, label, hint)
        view.flags[key] = Button(parent, x, y, width, 26, label, function()
            filter[key] = not filter[key]
            RefreshList(true)
        end, nil, hint)
    end
    Flag(cook, 0, 105, 152, "exact", "Exact effects only", "Exclude other maximum and recovery bonuses")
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
    Populate(view.quality, { "Any quality", "Normal", "Fine", "Superior", "Epic", "Legendary" }, function(i)
        filter.quality = i > 1 and i - 1 or nil
        RefreshList(true)
    end)
    local options = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 342, 458, 56)
    view.options = options
    Flag(options, 0, 0, 104, "favourites", "Favourites")
    Flag(options, 110, 0, 104, "craftable", "Craftable")
    Label(options, 230, 0, 62, 26, "Sort by", "ZoFontGameSmall", muted)
    for i, name in ipairs({ "Name", "Level" }) do
        view.sort[name] = Button(options, 292 + (i - 1) * 85, 0, 81, 26, name, function()
            settings.sort = name
            RefreshList(true)
        end)
    end
    view.listHeader = Label(options, 0, 32, 200, 20, "", "ZoFontGameSmall", muted)
    Label(options, 320, 32, 114, 20, "Crafts", "ZoFontGameSmall", muted):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.list = CreateList("Recipes", 24, 398, LIST_WIDTH, 20, false)
    view.empty = Label(view.list, 4, 4, 420, 48, "", nil, muted)

    view.icon = Icon(root, 526, 144, 38)
    view.title = Label(root, 575, 132, 340, 60, "", "ZoFontWinH3")
    view.title:SetMaxLineCount(2)
    LinkHandlers(view.title)
    view.star = Button(root, 925, 147, 44, 32, "", function()
        if selected then
            settings.favourites[selected.key] = not selected.favourite or nil
            RefreshList(false)
        end
    end, nil, "Toggle favourite")
    view.star.icon = Icon(view.star, 10, 4, 24, FAVOURITE_TEXTURE)
    view.preview = Button(root, 832, 80, 137, 32, "Preview", StartPreview)
    view.endPreview = Button(GuiRoot, 0, 0, 166, 32, "End preview", function()
        EndPreview()
        if session then
            view.root:SetHidden(false)
            ScheduleRefresh()
        end
    end)
    view.endPreview:ClearAnchors()
    view.endPreview:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -94)
    view.endPreview:SetHidden(true)
    view.info = SingleLine(root, 526, 194, 443, 26, "", nil, gold)
    view.description = Label(root, 526, 224, 443, 104, "")
    view.description:SetMaxLineCount(5)
    view.description:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    view.owned = Label(root, 526, 334, 443, 24, "", nil, muted)
    view.heading = Label(root, 526, 365, 222, 24, "", "ZoFontGameSmall", gold)
    view.countHeading = Label(root, 750, 365, 182, 24, "Required  /  Owned", "ZoFontGameSmall", gold)
    view.countHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.details = CreateList("Details", 526, 391, DETAIL_WIDTH, 136, true)
    local footer = wm:CreateControl(nil, root, CT_CONTROL)
    footer:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 526, -16)
    footer:SetDimensions(443, 114)
    view.status = Label(footer, 0, 0, 443, 40, "", "ZoFontGameSmall", muted)
    view.status:SetMaxLineCount(2)
    view.quantityLabel = Label(footer, 0, 48, 58, 30, "Crafts")
    view.quantityBG, view.quantity = Edit(footer, 59, 48, 61, "1")
    view.quantity:SetTextType(TEXT_TYPE_NUMERIC)
    view.quantity:SetMaxInputChars(5)
    view.quantity:SetHandler("OnTextChanged", function()
        if not view.settingQuantity and session and filter.mode ~= "Writs" then RefreshDetail() end
    end)
    view.quantity:SetHandler("OnFocusLost", function() WriteQuantity(Quantity()) end)
    view.max = Button(footer, 126, 48, 55, 30, "Max", function()
        if selected then
            WriteQuantity(selected.maximum)
            RefreshDetail()
        end
    end)
    view.yield = Label(footer, 188, 48, 105, 30, "", nil, gold)
    view.action = CraftButton(footer, 296, 46, 147, 34, Craft)
    view.writAction = CraftButton(footer, 219, 42, 224, 38, CraftWrit)
    view.message = SingleLine(footer, 0, 83, 443, 25, "", "ZoFontGameSmall", gold)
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
    if settings.sort ~= "Level" and settings.sort ~= "Name" then settings.sort = "Name" end
    if type(settings.favourites) ~= "table" then settings.favourites = {} end
    for key, value in pairs(settings.favourites) do
        if type(key) ~= "string" or not key:match("^%d+$") or value ~= true then
            settings.favourites[key] = nil
        end
    end
end

local function RegisterCallbacks()
    PROVISIONER_SCENE:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            if CanShow() then HideStock() end
        elseif state == SCENE_SHOWN then
            -- Other station addons may still be handling the interaction.
            zo_callLater(function()
                if PROVISIONER_SCENE:IsShowing() then ShowAddon() end
            end, 0)
        elseif state == SCENE_HIDING then
            Close()
        elseif state == SCENE_HIDDEN then
            RestoreFragments()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, FitWindowToScreen)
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
    for _, event in ipairs({ EVENT_RECIPE_LEARNED, EVENT_MULTIPLE_RECIPES_LEARNED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, Invalidate)
    end
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", function()
        if session then
            SetButton(view.action, true, false)
            SetButton(view.writAction, true, false)
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", ScheduleRefresh)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, OnCraftCompleted)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_CRAFT_COMPLETED, REGISTER_FILTER_IS_IN_GAMEPAD_PREFERRED_MODE, false)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, result)
        if pending then FinishCraft(GetString("SI_TRADESKILLRESULT", result)) end
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    LoadSettings()
    CreateView()
    RegisterCallbacks()
end)
