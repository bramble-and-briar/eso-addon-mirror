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

local NAME = "LFDeconstructor"
local catalogue = LFDeconstructionV1
local wm = WINDOW_MANAGER
local WIDTH, HEIGHT = 1000, 690
local ITEM_HEIGHT, SELECTION_HEIGHT = 43, 56
local DEFAULT_OFFSET_X = 240
local BANK_ICON = zo_iconFormat("EsoUI/Art/Tooltips/icon_bank.dds", 18, 18) .. " "
local transparent = { 0, 0, 0, 0 }
local gold = ZO_ColorDef:New(0.92, 0.73, 0.45)
local ivory = ZO_ColorDef:New(0.95, 0.91, 0.84)
local muted = ZO_ColorDef:New(0.75, 0.70, 0.64)
local warning = ZO_ColorDef:New(1, 0.63, 0.51)
local active = { 0.24, 0.18, 0.11, 1 }
local idle = { 0.11, 0.10, 0.08, 1 }

local craftFill = { 0.34, 0.20, 0.065, 1 }
local craftHover = { 0.48, 0.29, 0.08, 1 }
local craftsByTab = {
    all = ZO_UNIVERSAL_DECONSTRUCTION_CRAFTING_TYPES,
    weapons = { CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_WOODWORKING },
    armor = { CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_BLACKSMITHING },
}
local glyphTypes = {
    [ITEMTYPE_GLYPH_ARMOR] = "Armour",
    [ITEMTYPE_GLYPH_WEAPON] = "Weapon",
    [ITEMTYPE_GLYPH_JEWELRY] = "Jewellery",
}

local scene = UNIVERSAL_DECONSTRUCTION_KEYBOARD_SCENE
local stock = UNIVERSAL_DECONSTRUCTION
local settings, view, session, hidden
local RefreshSelection, ShowAddon, RestoreStock, WatchBank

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

local function SearchBox(parent)
    local backdrop = Panel(parent, 24, 136, 354, 30, idle)
    local control = wm:CreateControlFromVirtual(nil, backdrop, "ZO_DefaultEditForBackdrop")
    control:SetDefaultText("Search items or sets")
    control:SetHandler("OnEscape", function(edit) edit:LoseFocus() end)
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

local function SingleLine(...)
    local label = Label(...)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return label
end

local function CanShow()
    return scene:IsShowing() and not IsInGamepadPreferredMode()
        and GetCraftingInteractionMode() == CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION
end

local function Toggle(item)
    if not session or session.pending then return end
    local selected = session.selected
    if selected[item.key] then
        selected[item.key] = nil
    elseif catalogue.Fits(#session.plan + 1, session.quantity + item.count) then
        selected[item.key] = item
    else
        session.review = false
        RefreshSelection("That would exceed the limit for one batch.")
        return
    end
    session.review = false
    RefreshSelection()
end

local function SetupRow(row, item, detail, width, height)
    if not row.fill then
        row:SetHeight(height)
        row.fill = Panel(row, 0, 0, width, height - 1, transparent)
        row.fill:SetEdgeColor(0, 0, 0, 0)
        row.icon = Icon(row, detail and 4 or 33, (height - 32) / 2, 32)
        if detail then
            row.nameLabel = SingleLine(row, 46, 4, width - 82, 24)
            row.subtitle = SingleLine(row, 46, 28, width - 82, 22, "", "ZoFontGameSmall", muted)
            Label(row, width - 28, 0, 28, height, "×", "ZoFontWinH3", muted)
        else
            row.check = Icon(row, 3, (height - 24) / 2, 24)
            row.nameLabel = SingleLine(row, 72, 0, width - 78, 22)
            row.subtitle = SingleLine(row, 72, 20, width - 215, 22, "", "ZoFontGameSmall", muted)
            row.trait = SingleLine(row, width - 114, 20, 108, 22, "", "ZoFontGameSmall")
            row.trait:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            row.info = Icon(row, width - 138, 21, 20)
        end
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
    row.chosen = not detail and session.selected[item.key] ~= nil
    row.fill:SetCenterColor(unpack(row.chosen and active or transparent))
    row.icon:SetTexture(item.icon)
    local bank = item.bag ~= BAG_BACKPACK
    local count = item.count > 1 and ("×" .. item.count .. "  ") or ""
    row.nameLabel:SetText((bank and not detail and BANK_ICON or "") .. count .. item.name)
    row.nameLabel:SetColor(GetItemQualityColor(item.quality):UnpackRGBA())
    local glyph = item.category == "enchantments"
    local icon = not glyph and ZO_GetPlatformTraitInformationIcon(item.info)
    if detail then
        local subtitle = item.subtitle
        if not glyph then
            local trait = item.trait
            if icon and (item.intricate or item.info == ITEM_TRAIT_INFORMATION_ORNATE) then
                trait = zo_iconFormat(icon, 18, 18) .. " " .. trait
            end
            subtitle = GetString("SI_TRADESKILLTYPE", item.skill) .. " · " .. trait
        end
        row.subtitle:SetText((bank and BANK_ICON or "") .. subtitle)
        row.subtitle:SetColor((bank and gold or muted):UnpackRGBA())
    else
        row.check:SetTexture(row.chosen and "EsoUI/Art/Buttons/checkbox_checked.dds"
            or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
        row.subtitle:SetText(item.subtitle)
        row.trait:SetHidden(glyph)
        row.trait:SetText(item.trait)
        row.trait:SetColor((item.intricate and gold or ivory):UnpackRGBA())
        row.info:SetHidden(not icon)
        if icon then row.info:SetTexture(icon) end
    end
end

local function AnchorList(list, x, y, bottom)
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, view.root, TOPLEFT, x, y)
    list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, x, -bottom)
end

local function CreateList(name, x, y, width, bottom, detail)
    local list = wm:CreateControlFromVirtual(NAME .. name, view.root, "ZO_ScrollList")
    AnchorList(list, x, y, bottom)
    list:SetWidth(width)
    local contents = list:GetNamedChild("Contents")
    local height = detail and SELECTION_HEIGHT or ITEM_HEIGHT
    ZO_ScrollList_AddDataType(list, 1, NAME .. "ListRow", height, function(row, entry)
        SetupRow(row, entry.item, detail, contents:GetWidth(), height)
    end)
    ZO_ScrollList_AddCommitOnHeightChange(list)
    return list
end

local function ItemCount(n)
    return n .. (n == 1 and " item" or " items")
end

local function LayoutReview(review)
    if view.review == review then return end
    view.review = review
    -- Reserve one extra button row only while confirming. Keep Cancel
    -- directly over Deconstruct so a double click cannot submit a batch.
    local bottom = review and 112 or 66
    view.message:ClearAnchors()
    view.message:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 526, -bottom)
    AnchorList(view.selection, 526, 236, bottom + view.message:GetHeight() + 8)
    view.action:SetHidden(review)
    view.confirm:SetHidden(not review)
    view.cancel:SetHidden(not review)
end

-- Selection changes only need to repaint the rows on screen. Replace the
-- full item list only when the inventory or filters have changed.
RefreshSelection = function(message, newItems, reset)
    if not session then return end
    local visible = newItems or session.visible
    local selected, plan, quantity, banked, limit = catalogue.Selection(visible, session.selected)
    session.selected, session.plan, session.quantity = selected, plan, quantity
    session.visible, session.limit = visible, limit
    view.total:SetText(ItemCount(quantity))
    view.source:SetText(banked > 0 and (banked .. " from bank") or "Backpack only")
    view.source:SetColor((banked > 0 and gold or muted):UnpackRGBA())
    local busy = session.pending or ZO_CraftingUtils_IsPerformingCraftProcess()
    local review = session.review
    LayoutReview(review)
    if newItems then
        ListData(view.list, visible, reset)
    else
        ZO_ScrollList_RefreshVisible(view.list)
    end
    ListData(view.selection, plan, reset)
    view.all.label:SetText(limit < #visible and ("Select first " .. limit .. " of " .. #visible)
        or ("Select all visible (" .. limit .. ")"))
    SetButton(view.all, false, not busy and limit > 0)
    SetButton(view.clear, false, not busy and quantity > 0)
    SetButton(view.default, false, not busy)
    view.action.label:SetText(quantity > 0 and "Deconstruct " .. ItemCount(quantity) or "Deconstruct")
    view.confirm.label:SetText("Confirm " .. ItemCount(quantity))
    SetButton(view.action, false, not busy and quantity > 0)
    SetButton(view.confirm, false, not busy and quantity > 0)
    view.message:SetColor(((review or message) and warning or muted):UnpackRGBA())
    view.message:SetText(session.pending and "Deconstructing…" or message
        or (review and (quantity == 1 and "This item will be destroyed." or "These " .. quantity .. " items will be destroyed"))
        or (quantity > 0 and "Deconstruction destroys the selected items.")
        or "Select items on the left to review them here.")
end

local function Refresh(reset, message)
    local filter = session.filter
    local items = filter.includeCrafted and session.items or session.looted
    local criteria = filter
    if filter.tab == "enchantments" then
        -- Keep the equipment filters intact while their controls are hidden.
        criteria = { tab = filter.tab, search = filter.search, quality = filter.quality }
    end
    local visible, intricate, ornate = catalogue.Filter(items, criteria)
    for key, tab in pairs(view.tabs) do SetButton(tab, filter.tab == key) end
    view.intricate.label:SetText("Intricate (" .. intricate .. ")")
    view.ornate.label:SetText("Ornate (" .. ornate .. ")")
    SetButton(view.intricate, filter.quick == ITEM_TRAIT_INFORMATION_INTRICATE)
    SetButton(view.ornate, filter.quick == ITEM_TRAIT_INFORMATION_ORNATE)
    SetButton(view.crafted, filter.includeCrafted)
    SetButton(view.bank, settings.bank)
    view.count:SetText(ItemCount(#visible))
    view.empty:SetHidden(#visible > 0)
    RefreshSelection(message, visible, reset)
end

local function ChangeFilter()
    session.review = false
    Refresh(true)
end

local function RestoreScroll(list, before, after, height, offset)
    -- A bank scan creates new item tables. Match by unique ID, even when
    -- several glyphs have the same name and link.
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

local function ToggleFilter()
    local visible, plan = session.visible, session.plan
    local left = ZO_ScrollList_GetScrollValue(view.list)
    local right = ZO_ScrollList_GetScrollValue(view.selection)
    session.review = false
    Refresh()
    RestoreScroll(view.list, visible, session.visible, ITEM_HEIGHT, left)
    RestoreScroll(view.selection, plan, session.plan, SELECTION_HEIGHT, right)
end

local function Scan()
    -- This scan covers any notifications already waiting for a refresh.
    -- A stale callback could otherwise erase a failure or cancel a new review.
    session.queued = nil
    local items, ornate, looted = {}, {}, {}
    local traits, seen = {}, {}
    local current = session.filter.trait
    if current then seen[current] = true end
    -- Keep the shared catalogue's order within each group.
    for _, item in ipairs(catalogue.Scan(settings.bank)) do
        local kind = item.category == "enchantments" and glyphTypes[GetItemType(item.bag, item.slot)]
            or GetString("SI_TRADESKILLTYPE", item.skill)
        item.crafted = IsItemLinkCrafted(item.link)
        item.subtitle = kind .. (item.crafted and " · Crafted" or " · Looted")
        local group = item.info == ITEM_TRAIT_INFORMATION_ORNATE and ornate or items
        group[#group + 1] = item
        seen[item.trait] = true
    end
    for _, item in ipairs(ornate) do items[#items + 1] = item end
    for _, item in ipairs(items) do
        if not item.crafted then looted[#looted + 1] = item end
    end
    session.items, session.looted = items, looted
    for trait in pairs(seen) do traits[#traits + 1] = trait end
    table.sort(traits)
    table.insert(traits, 1, "Any trait")
    Populate(view.trait, traits, function(i, trait)
        if not session then return end
        session.filter.quick = nil
        session.filter.trait = i > 1 and trait or nil
        ChangeFilter()
    end)
    for i, trait in ipairs(traits) do
        if trait == current then view.trait:SelectItemByIndex(i, true) end
    end
end

local function SetCrafts(filter, crafts)
    view.skillControl:SetHidden(not crafts)
    -- Only apply the last chosen craft on tabs that offer it.
    filter.skill = nil
    if not crafts then return end
    local labels, selected = { "All crafts" }, 1
    for _, skill in ipairs(crafts) do
        labels[#labels + 1] = GetString("SI_TRADESKILLTYPE", skill)
        if skill == filter.preferredSkill then
            filter.skill, selected = skill, #labels
        end
    end
    Populate(view.skill, labels, function(index)
        if not session then return end
        filter.skill = crafts[index - 1]
        filter.preferredSkill = filter.skill
        ChangeFilter()
    end, selected)
end

local function SetTab(tab)
    session.filter.tab = tab
    local glyphs = tab == "enchantments"
    local crafts = craftsByTab[tab]
    for _, combo in ipairs({ view.trait, view.quality, view.skill }) do combo:HideDropdown() end
    SetCrafts(session.filter, crafts)
    view.traitControl:SetHidden(glyphs)
    view.traitHeader:SetHidden(glyphs)
    view.intricate:SetHidden(glyphs)
    view.ornate:SetHidden(glyphs)
    view.traitControl:SetWidth(crafts and 141 or 226)
    view.qualityControl:ClearAnchors()
    if glyphs then
        Place(view.qualityControl, view.root, 24, 174, 242, 28)
    elseif crafts then
        Place(view.qualityControl, view.root, 171, 174, 126, 28)
    else
        Place(view.qualityControl, view.root, 256, 174, 226, 28)
    end
    local offset = glyphs and 37 or 0
    view.crafted:ClearAnchors()
    view.crafted:SetAnchor(TOPLEFT, view.root, TOPLEFT, 272, 211 - offset)
    view.bank:ClearAnchors()
    view.bank:SetAnchor(TOPLEFT, view.root, TOPLEFT, 382, 211 - offset)
    view.count:ClearAnchors()
    view.count:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, 245 - offset)
    AnchorList(view.list, 24, 273 - offset, 76)
end

local function ResetFilters()
    session.filter = { search = "" }
    SetTab("all")
    view.search:SetText("")
    for _, combo in ipairs({ view.quality, view.trait }) do combo:SelectItemByIndex(1, true) end
    ChangeFilter()
end

local function Finish(message)
    if not session or not session.pending then return end
    session.pending, session.review, session.selected = false, false, {}
    Scan()
    Refresh(false, message)
end

local function Deconstruct(confirm)
    if not session or not CanShow() or session.pending or #session.plan == 0
        or ZO_CraftingUtils_IsPerformingCraftProcess() or confirm ~= session.review then return end
    if not catalogue.Validate(session.plan, settings.bank) then
        session.review, session.selected = false, {}
        Scan()
        Refresh(false, "Inventory or protection changed. Select the items again.")
        return
    end
    if not confirm and catalogue.NeedsConfirmation(session.plan, session.quantity) then
        session.review = true
        RefreshSelection()
        return
    end
    session.pending, session.review = true, false
    if not catalogue.Send(session.plan) then
        Finish("Could not submit the selection. Nothing else will be sent.")
    else
        RefreshSelection()
    end
end

local function QuickFilter(info)
    session.filter.quick = session.filter.quick ~= info and info or nil
    session.filter.trait = nil
    view.trait:SelectItemByIndex(1, true)
    ToggleFilter()
end

local function SelectAll()
    if not session or session.pending then return end
    session.review, session.selected = false, {}
    for i = 1, session.limit do
        local item = session.visible[i]
        session.selected[item.key] = item
    end
    RefreshSelection(session.limit < #session.visible and "One batch selected. Review the remaining items afterwards." or nil)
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
    view = { root = root, tabs = {} }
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
    Label(header, 24, 12, 300, 22, "LFDeconstructor", "ZoFontGameSmall", gold)
    Label(header, 24, 34, 300, 38, "Deconstruction", "ZoFontWinH2")
    view.back = Button(stock.control, 0, 0, 192, 32, "Use LFDeconstructor", ShowAddon)
    view.back:ClearAnchors()
    view.back:SetAnchor(RIGHT, stock.modeBarLabel, LEFT, -16, 0)
    view.back:SetHidden(true)
    view.default = Button(root, 827, 26, 149, 32, "Use default UI", RestoreStock)
    local x = 24
    for _, tab in ipairs({
        { "all", "All", 80 }, { "weapons", "Weapons", 127 }, { "armor", "Armour", 117 },
        { "jewelry", "Jewellery", 131 }, { "enchantments", "Glyphs", 110 },
    }) do
        local key, label, width = unpack(tab)
        view.tabs[key] = Button(root, x, 80, width, 32, label, function()
            SetTab(key)
            ChangeFilter()
        end, ZO_GetUniversalDeconstructionFilterType(key).iconUp)
        x = x + width + 7
    end

    view.search = SearchBox(root)
    view.search:SetMaxInputChars(100)
    view.search:SetHandler("OnTextChanged", function(edit)
        if not session then return end
        local search = zo_strlower(edit:GetText())
        if session.filter.search ~= search then
            session.filter.search = search
            ChangeFilter()
        end
    end)
    Button(root, 384, 136, 98, 30, "Reset", ResetFilters)
    view.trait, view.traitControl = Dropdown(root, "Trait")
    view.quality, view.qualityControl = Dropdown(root, "Quality")
    view.skill, view.skillControl = Dropdown(root, "Craft")
    Place(view.traitControl, root, 24, 174, 141, 28)
    Place(view.skillControl, root, 303, 174, 179, 28)
    local qualities = { ITEM_DISPLAY_QUALITY_NORMAL, ITEM_DISPLAY_QUALITY_MAGIC, ITEM_DISPLAY_QUALITY_ARCANE,
        ITEM_DISPLAY_QUALITY_ARTIFACT, ITEM_DISPLAY_QUALITY_LEGENDARY }
    local labels = { "Any quality" }
    for i, label in ipairs({ "Normal", "Fine", "Superior", "Epic", "Legendary" }) do
        labels[i + 1] = GetItemQualityColor(qualities[i]):Colorize(label)
    end
    Populate(view.quality, labels, function(index)
        if not session then return end
        session.filter.quality = qualities[index - 1]
        ChangeFilter()
    end)
    view.intricate = Button(root, 24, 211, 122, 29, "Intricate", function()
        QuickFilter(ITEM_TRAIT_INFORMATION_INTRICATE)
    end, ZO_GetPlatformTraitInformationIcon(ITEM_TRAIT_INFORMATION_INTRICATE))
    view.ornate = Button(root, 152, 211, 114, 29, "Ornate", function()
        QuickFilter(ITEM_TRAIT_INFORMATION_ORNATE)
    end, ZO_GetPlatformTraitInformationIcon(ITEM_TRAIT_INFORMATION_ORNATE))
    view.crafted = Button(root, 272, 211, 104, 29, "Show crafted", function()
        session.filter.includeCrafted = not session.filter.includeCrafted
        ToggleFilter()
    end, nil, "Include crafted items in the list and bulk selection")
    view.bank = Button(root, 382, 211, 100, 29, "Include bank", function()
        settings.bank = not settings.bank
        WatchBank(settings.bank)
        Scan()
        ToggleFilter()
    end, nil, "Include items from the bank in the list and bulk selection")
    for _, button in ipairs({ view.intricate, view.ornate, view.crafted, view.bank }) do
        button.label:SetFont("ZoFontGameSmall")
    end
    view.count = Label(root, 24, 245, 300, 24, "", "ZoFontGameSmall", muted)
    view.traitHeader = Label(root, 356, 245, 104, 24, "Trait", "ZoFontGameSmall", muted)
    view.traitHeader:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.list = CreateList("Items", 24, 273, 458, 76, false)
    view.empty = Label(view.list, 0, 0, 420, 48, "No matching items available for deconstruction.", nil, muted)
    Label(root, 526, 136, 450, 26, "Selected for deconstruction", "ZoFontGame", gold)
    view.total = Label(root, 526, 163, 448, 36, "", "ZoFontWinH2")
    view.source = Label(root, 526, 201, 448, 24, "", nil, muted)
    view.selection = CreateList("Selection", 526, 236, 450, 120, true)

    local footer = wm:CreateControl(nil, root, CT_CONTROL)
    footer:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 24, -24)
    footer:SetDimensions(952, 88)
    view.all = Button(footer, 0, 48, 237, 40, "", SelectAll)
    view.clear = Button(footer, 245, 48, 213, 40, "Clear selection", function()
        session.selected, session.review = {}, false
        RefreshSelection()
    end)
    view.message = Label(root, 526, 0, 450, 46, "", nil, muted)
    view.message:SetMaxLineCount(2)
    view.action = Button(footer, 502, 48, 450, 40, "Deconstruct", function() Deconstruct(false) end)
    view.confirm = Button(footer, 502, 2, 450, 40, "", function() Deconstruct(true) end)
    view.cancel = Button(footer, 502, 48, 450, 40, "Cancel", function()
        session.review = false
        RefreshSelection()
    end)
    for _, button in ipairs({ view.action, view.confirm }) do
        button.craft = true
        button.backdrop:SetEdgeColor(gold:UnpackRGBA())
    end
end

local function ScheduleRefresh()
    if not session or session.queued or session.pending then return end
    local function RunRefresh()
        if not session or session.queued ~= RunRefresh then return end
        session.queued = nil
        if session.pending then return end
        local previous, review = #session.plan, session.review
        session.review = false
        Scan()
        Refresh(false, review and "Inventory changed. Check the selection again." or nil)
        if previous ~= #session.plan then
            -- Cancel sits over Deconstruct. Never turn a click meant for
            -- Cancel into immediate destruction of the one remaining item.
            session.selected = {}
            RefreshSelection("Inventory changed. Select the items again.")
        end
    end
    session.queued = RunRefresh
    zo_callLater(RunRefresh, 100)
end

local function WatchBag(bag, enable)
    local namespace = NAME .. "Bag" .. bag
    for _, event in ipairs({ EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_INVENTORY_SLOT_LOCKED, EVENT_INVENTORY_SLOT_UNLOCKED }) do
        if enable then
            EVENT_MANAGER:RegisterForEvent(namespace, event, ScheduleRefresh)
            EVENT_MANAGER:AddFilterForEvent(namespace, event, REGISTER_FILTER_BAG_ID, bag)
        else
            EVENT_MANAGER:UnregisterForEvent(namespace, event)
        end
    end
end

WatchBank = function(enable)
    WatchBag(BAG_BANK, enable)
    WatchBag(BAG_SUBSCRIBER_BANK, enable)
end

local function WatchInventory(enable)
    WatchBag(BAG_BACKPACK, enable)
    if settings.bank then WatchBank(enable) end
    if enable then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, ScheduleRefresh)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE)
    end
end

-- Leave the universal scene and its panel in place so ESO's OnShown,
-- skill bars, crafting results and other addons still see the interaction.
local function HideStock()
    if hidden then return end
    local panel = stock.deconstructionPanel
    -- The gold divider and tab bar are siblings in ZO_CraftingModeMenu.
    local modeMenu = stock.control:GetNamedChild("ModeMenu") or stock.modeBar
    hidden = { controls = {} }
    for _, control in ipairs({ modeMenu, panel.inventory.control, panel.slotContainer }) do
        if not control:IsControlHidden() then
            hidden.controls[#hidden.controls + 1] = control
            control:SetHidden(true)
        end
    end
    if scene:HasFragment(RIGHT_PANEL_BG_FRAGMENT) then
        hidden.background = true
        scene:RemoveFragment(RIGHT_PANEL_BG_FRAGMENT)
    end
    if KEYBIND_STRIP:HasKeybindButtonGroup(stock.keybindStripDescriptor) then
        hidden.keybinds = true
        KEYBIND_STRIP:RemoveKeybindButtonGroup(stock.keybindStripDescriptor)
    end
end

local function Close()
    if session then
        session = nil
        WatchInventory(false)
        view.search:LoseFocus()
        for _, combo in ipairs({ view.trait, view.skill, view.quality }) do combo:HideDropdown() end
        view.root:SetHidden(true)
        ListData(view.list, {}, true)
        ListData(view.selection, {}, true)
    end
    view.back:SetHidden(true)
end

RestoreStock = function()
    Close()
    if not hidden then return end
    for _, control in ipairs(hidden.controls) do control:SetHidden(false) end
    if hidden.background and not scene:HasFragment(RIGHT_PANEL_BG_FRAGMENT) then
        scene:AddFragment(RIGHT_PANEL_BG_FRAGMENT)
    end
    if scene:IsShowing() then
        if hidden.keybinds and not KEYBIND_STRIP:HasKeybindButtonGroup(stock.keybindStripDescriptor) then
            KEYBIND_STRIP:AddKeybindButtonGroup(stock.keybindStripDescriptor)
        end
        stock.deconstructionPanel.inventory:PerformFullRefresh()
        view.back:SetHidden(not CanShow())
    end
    hidden = nil
end

ShowAddon = function()
    if session or not CanShow() then return end
    HideStock()
    stock.deconstructionPanel:ClearSelections()
    view.back:SetHidden(true)
    FitWindowToScreen()
    session = { filter = {}, selected = {}, review = false }
    Scan()
    ResetFilters()
    WatchInventory(true)
    view.root:SetHidden(false)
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
    if type(settings.bank) ~= "boolean" then settings.bank = false end
end

local function RegisterCallbacks()
    scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            if CanShow() then HideStock() end
        elseif state == SCENE_SHOWN then
            if CanShow() then ShowAddon() else RestoreStock() end
        elseif state == SCENE_HIDING then
            Close()
        elseif state == SCENE_HIDDEN then
            RestoreStock()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, FitWindowToScreen)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        if IsInGamepadPreferredMode() then
            RestoreStock()
        elseif CanShow() then
            ShowAddon()
        end
    end)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", ScheduleRefresh)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function() Finish() end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_CRAFT_COMPLETED, REGISTER_FILTER_IS_IN_GAMEPAD_PREFERRED_MODE, false)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, result)
        if session and session.pending then Finish(GetString("SI_TRADESKILLRESULT", result)) end
    end)
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    LoadSettings()
    CreateView()
    RegisterCallbacks()
end)
