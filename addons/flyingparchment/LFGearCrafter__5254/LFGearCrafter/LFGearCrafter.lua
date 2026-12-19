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

local NAME = "LFGearCrafter"
local G = LFGearCrafter
local wm = WINDOW_MANAGER
local UI = LibLFCrafting.UI
local protection = LibLFCrafting.FCOIS and LibLFCrafting.FCOIS(NAME)
local Place, Label, Panel, Icon = UI.Place, UI.Label, UI.Panel, UI.Icon
local Button, SetButton = UI.Button, UI.SetButton
local ClearButtonTooltip = UI.ClearButtonTooltip
local gold, ivory, muted, warning = UI.gold, UI.ivory, UI.muted, UI.warning
local active, idle = UI.active, UI.idle
local HEIGHT = 690
local transparent = { 0, 0, 0, 0 }
local researching = ZO_ColorDef:New(0.58, 0.81, 0.91)
local refinable = { 0.12, 0.21, 0.15, 1 }

local craftFill = UI.craftFill

local scene = SMITHING_SCENE
local stock = SMITHING
local settings, view, session, hidden
local ShowAddon, RestoreStock, Switch, Activate, ScheduleRefresh

-- Create a labelled field's control and combo box. All ordinary fields share
-- a popup and keep the order supplied by the page.
local function Dropdown(parent, name, x, y, width)
    local control = Place(wm:CreateControlFromVirtual(NAME .. name, parent, "ZO_ComboBox"), parent, x, y, width, 28)
    local combo = ZO_ComboBox_ObjectFromContainer(control)
    local backdrop = Panel(control, 0, 0, width, 28, idle)

    backdrop:ClearAnchors()
    backdrop:SetAnchorFill(control)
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

    return { control = control, combo = combo }
end

-- Replace the list entries and scroll to the top if reset is true.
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

-- Show item details and shortages for the hovered row. An accepted writ has
-- no sealed item link, so use its journal description instead.
local function ShowTooltip(control)
    local link, details = control.entry.link, control.entry.details

    if link and link ~= "" then
        InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
        ItemTooltip:SetLink(link)
        LibLFCrafting.MasterWrits.AddDetails(details, warning)
    elseif control.entry.journal then
        local entry = control.entry
        local text = entry.name .. "\n" .. entry.sub

        if details then text = text .. "\n" .. table.concat(details, "\n") end

        InitializeTooltip(InformationTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
        SetTooltipText(InformationTooltip, text)
    end
end

local function ClearItem(control)
    if ItemTooltip:GetOwner() == control then ClearTooltip(ItemTooltip) end

    ClearButtonTooltip(control)
end

local function SingleLine(...)
    local label = Label(...)

    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    return label
end

local tabs = {
    { "Create",        94, "EsoUI/Art/Crafting/smithing_tabIcon_creation_up.dds" },
    { "Refine",        90, "EsoUI/Art/Crafting/smithing_tabIcon_refine_up.dds" },
    { "Deconstruct",  138, "EsoUI/Art/Crafting/enchantment_tabIcon_deconstruction_up.dds" },
    { "Upgrade",      108, "EsoUI/Art/Crafting/smithing_tabIcon_improve_up.dds" },
    { "Research",     112, "EsoUI/Art/Crafting/smithing_tabIcon_research_up.dds" },
}

local dailyOptions

local function CanShow()
    return scene:IsShowing() and not IsInGamepadPreferredMode()
        and ZO_Smithing_IsSmithingStation(GetCraftingInteractionType(), GetCraftingInteractionMode())
end

-- Check that a callback still belongs to the visible session, trade and
-- station mode.
function G.IsCurrent(s)
    return session == s and CanShow() and s.skill == GetCraftingInteractionType()
        and s.bench.grand == ZO_Smithing_IsConsolidatedStationCraftingMode()
end

-- Block input both before the deferred refresh and while the read-only
-- catalogue is still on screen after crafting stops.
local function CanChange(s)
    if not s or s.pending then return false end
    if s.tab ~= "Create" then return true end

    return not (s.page and s.page.busySet) and not ZO_CraftingUtils_IsPerformingCraftProcess()
end

-- Apply a user action to the current page, cancel any confirmation and
-- redraw. The reset flag controls whether the lists scroll back to the top.
local function Change(callback, reset, ...)
    local s = session

    if view.drawing or not callback or not CanChange(s) or not G.IsCurrent(s) then return end

    s.review, s.message = nil, nil
    callback(...)

    -- Only local UI changes can reuse the displayed catalogue. Events and
    -- both craft button presses build a fresh page from the current station.
    G.Refresh(s, reset, s.page)
end

local function Move(control, parent, x, y)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
end

local function RowBackground(entry)
    if entry.activeStep then return craftFill end
    if entry.mark or entry.editing then return active end

    return entry.refinable and refinable or transparent
end

-- Show quantity controls for a jewellery row and return the width they
-- occupy. Recycled rows may no longer need the controls.
local function DrawCopies(row, entry, width)
    if not entry.adjust or not session or session.pending then
        if row.copies then row.copies:SetHidden(true) end

        return 0
    end

    local copies = row.copies

    if not copies then
        copies = wm:CreateControl(nil, row, CT_CONTROL)
        copies:SetDimensions(108, 32)
        copies.minus = Button(copies, 0, 0, 32, 32, "−", function() Change(row.entry.adjust, false, -1) end)
        copies.count = SingleLine(copies, 32, 0, 44, 32)
        copies.count:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        copies.plus = Button(copies, 76, 0, 32, 32, "+", function() Change(row.entry.adjust, false, 1) end)
        row.copies = copies
    end

    Move(copies, row, width - copies:GetWidth() - 4, 8)
    copies:SetHidden(false)
    copies.count:SetText(tostring(entry.quantity))

    local enabled = CanChange(session)

    SetButton(copies.minus, false, enabled and entry.quantity > 0)
    SetButton(copies.plus, false, enabled and entry.quantity < entry.max)

    return copies:GetWidth()
end

-- Bind a recycled row to its new entry. Create the controls once, then
-- recompute their positions and visibility for the current list width.
local function SetupRow(row, entry, width)
    if not row.fill then
        row:SetHeight(48)
        row.fill = Panel(row, 0, 0, width, 47, transparent)
        row.fill:SetEdgeColor(0, 0, 0, 0)
        row.icon = Icon(row, 24, 7, 34)
        row.check = Icon(row, 1, 13, 22)
        row.nameLabel = SingleLine(row, 64, 1, width - 177, 24)
        row.value = SingleLine(row, width - 112, 1, 108, 24, "", "ZoFontGameSmall")
        row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        row.sub = SingleLine(row, 64, 24, width - 68, 21, "", "ZoFontGameSmall", muted)

        row:SetHandler("OnMouseEnter", function(control)
            if control.entry.click and CanChange(session) then
                control.fill:SetCenterColor(unpack(control.entry.editing == false and idle or active))
            end

            ShowTooltip(control)
        end)

        row:SetHandler("OnMouseExit", function(control)
            control.fill:SetCenterColor(unpack(RowBackground(control.entry)))
            ClearItem(control)
        end)

        row:SetHandler("OnEffectivelyHidden", ClearItem)

        row:SetHandler("OnMouseUp", function(control, button, inside)
            if not inside then return end

            local data = control.entry

            if button == MOUSE_BUTTON_INDEX_LEFT then
                Change(data.click, false)
            elseif button == MOUSE_BUTTON_INDEX_RIGHT and data.link then
                ZO_LinkHandler_InsertLink(data.link)
            end
        end)
    end

    if row.entry ~= entry then
        ClearItem(row)
        row.entry = entry
    end

    row.fill:SetCenterColor(unpack(RowBackground(entry)))

    local singleSelection = session and (session.tab == "Research" or session.tab == "Upgrade")

    row.check:SetHidden(singleSelection or entry.mark == nil)
    row.check:SetTexture(entry.mark and "EsoUI/Art/Buttons/checkbox_checked.dds" or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
    row.icon:SetHidden(not entry.icon)

    local inset = singleSelection and 4 or 24

    Move(row.icon, row, inset, 7)

    if entry.icon then row.icon:SetTexture(entry.icon) end

    local left = entry.icon and inset + 40 or 26
    local top = entry.sub and entry.sub ~= "" and 1 or 11
    local valueWidth = entry.batchText and 128 or (entry.activeStep and entry.status and 176 or 108)

    if entry.warn and entry.value then
        -- GetStringWidth returns pixels. Row dimensions are in UI units.
        valueWidth = math.max(valueWidth, math.ceil(row.value:GetStringWidth(entry.value) / GetUIGlobalScale()) + 4)
    end

    local valueLeft = width - valueWidth - 4

    Move(row.nameLabel, row, left, top)
    Move(row.value, row, valueLeft, entry.batchText and 1 or top)
    row.value:SetWidth(valueWidth)

    local copiesWidth = DrawCopies(row, entry, width)
    local reserved = (entry.value or entry.status) and valueWidth or copiesWidth

    row.nameLabel:SetWidth(width - left - reserved - 6)
    row.nameLabel:SetText(entry.name)
    row.nameLabel:SetColor((entry.quality and GetItemQualityColor(entry.quality) or ivory):UnpackRGBA())
    Move(row.sub, row, entry.batchText and valueLeft or inset + 40, 24)
    row.sub:SetWidth(entry.batchText and valueWidth or width - inset - 44 - copiesWidth)
    row.sub:SetHorizontalAlignment(entry.batchText and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
    row.sub:SetText(entry.batchText or entry.sub or "")

    local subColour = (entry.refinable or entry.activeStep or entry.available) and gold
        or entry.inProgress and researching or entry.warn and warning or muted

    row.sub:SetColor(subColour:UnpackRGBA())

    local value = entry.status or entry.value or ""

    if not entry.status and (entry.traitInfo == ITEM_TRAIT_INFORMATION_INTRICATE
        or entry.traitInfo == ITEM_TRAIT_INFORMATION_ORNATE) then
        local icon = ZO_GetPlatformTraitInformationIcon(entry.traitInfo)

        if icon then value = zo_iconFormat(icon, 18, 18) .. " " .. value end
    end

    row.value:SetText(value)

    local highlight = entry.gold or (entry.mark and not entry.batchText)

    row.value:SetColor((entry.warn and warning or highlight and gold or muted):UnpackRGBA())
end

local function List(name, width)
    local list = wm:CreateControlFromVirtual(NAME .. name, view.content, "ZO_ScrollList")

    list:SetWidth(width)
    list:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, 206)
    list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 24, -116)

    local contents = list:GetNamedChild("Contents")

    ZO_ScrollList_AddDataType(list, 1, NAME .. "ListRow", 48, function(row, data)
        SetupRow(row, data.item, contents:GetWidth())
    end)

    ZO_ScrollList_AddCommitOnHeightChange(list)

    return list
end

-- Position the list between the given top and bottom margins and load its rows.
local function DrawList(list, x, y, bottom, data, reset)
    Move(list, view.root, x, y)
    list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, x, -bottom)
    ListData(list, data, reset)
end

-- Let the combo box handle opening and outside clicks. Only filter its
-- popup so typing can't change the active bench or rebuild the craft plan.
local function CreateSearchDropdown(name, hint, emptyText, editor)
    local popup = wm:CreateTopLevelWindow(NAME .. name .. "Dropdown")

    popup:SetHidden(true)
    popup:SetMouseEnabled(true)
    popup:SetClampedToScreen(true)
    popup:SetDrawTier(DT_HIGH)
    popup:SetDrawLevel(ZO_HIGH_TIER_KEYBOARD_COMBO_BOX_DROPDOWN)

    local width, height = 454, editor and 44 or 28
    local bg = Panel(popup, 0, 0, width, 0, idle)

    bg:ClearAnchors()
    bg:SetAnchorFill(popup)

    local search = Panel(popup, 6, 6, width - 12, 32, { 0.069, 0.062, 0.055, 1 })

    Icon(search, 5, 5, 22, "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds")

    local input = Place(wm:CreateControl(nil, search, CT_CONTROL), search, 24, 0, width - 68, 32)
    local edit = wm:CreateControlFromVirtual(NAME .. name .. "Search", input, "ZO_DefaultEditForBackdrop")

    edit:SetDefaultText(hint)
    edit:SetMaxInputChars(100)

    local clear = Button(popup, width - 37, 7, 30, 30, "×", function()
        edit:SetText("")
        edit:TakeFocus()
    end)
    local empty = SingleLine(popup, 14, 42, width - 28, height, emptyText, nil, muted)
    local list = Place(wm:CreateControlFromVirtual(NAME .. name .. "Results", popup, "ZO_ScrollList"),
        popup, 6, 42, width - 12, height)
    local dropdown = { control = popup, scrollControl = list }
    local matches, cursor, restore, confirming

    local function ConfirmReset(confirm)
        confirming = confirm
        restore.label:SetText(confirm and "Confirm reset" or "Restore defaults")
    end

    if editor then
        local scope = Label(popup, 12, 0, 250, 30, "All characters · Daily writs only", "ZoFontGameSmall", muted)

        scope:ClearAnchors()
        scope:SetAnchor(BOTTOMLEFT, popup, BOTTOMLEFT, 12, -6)
        restore = Button(popup, 0, 0, 172, 30, "Restore defaults", function()
            if not confirming then return ConfirmReset(true) end

            ConfirmReset(false)
            Change(G.ResetDailyStyles, false)
        end)

        restore:ClearAnchors()
        restore:SetAnchor(BOTTOMRIGHT, popup, BOTTOMRIGHT, -6, -6)
    end

    -- The style editor stays open for multiple changes. A normal menu selects
    -- the original combo box index, even in filtered results.
    local function Choose(match)
        local combo = dropdown.owner

        if not combo or not match then return end

        if editor then
            cursor = match
            ConfirmReset(false)
            Change(G.ToggleDailyStyle, false, match.style.id)

            return
        end

        combo:HideDropdown()
        combo:SelectItemByIndex(match.index)
    end

    ZO_ScrollList_AddDataType(list, 1, NAME .. "ListRow", height, function(row, data)
        if not row.fill then
            row:SetHeight(height)

            local w = list:GetNamedChild("Contents"):GetWidth()

            row.fill = Panel(row, 0, 0, w, height, transparent)
            row.fill:SetEdgeColor(0, 0, 0, 0)

            if editor then
                row.check = Icon(row, 4, 10, 24)
                row.label = SingleLine(row, 32, 0, w - 132, 23)
                row.material = SingleLine(row, 32, 22, w - 224, 21, "", "ZoFontGameSmall")
                row.status = SingleLine(row, w - 190, 22, 184, 21, "", "ZoFontGameSmall", muted)
                row.stock = SingleLine(row, w - 98, 0, 92, 23)
                row.status:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
                row.stock:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            else
                row.label = SingleLine(row, 8, 0, w - 16, height)
            end

            row:SetHandler("OnMouseEnter", function() row.fill:SetCenterColor(unpack(active)) end)

            row:SetHandler("OnMouseExit", function()
                row.fill:SetCenterColor(unpack(row.match == cursor and active or transparent))
            end)

            row:SetHandler("OnMouseUp", function(_, button, inside)
                if button == MOUSE_BUTTON_INDEX_LEFT and inside then Choose(row.match) end
            end)
        end

        row.match = data.item
        row.fill:SetCenterColor(unpack(row.match == cursor and active or transparent))
        row.label:SetText(row.match.name)

        if editor then
            local style = row.match.style
            local colour = style.status and ZO_DISABLED_TEXT or ivory

            row.check:SetTexture(style.allowed and "EsoUI/Art/Buttons/checkbox_checked.dds"
                or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
            row.label:SetColor(colour:UnpackRGBA())
            row.material:SetText(style.material)
            row.material:SetColor((style.status and colour or muted):UnpackRGBA())
            row.status:SetText(style.status or "")
            row.stock:SetText("× " .. style.stock)
            row.stock:SetColor(colour:UnpackRGBA())
        else
            row.label:SetColor((row.match.selected and gold or ivory):UnpackRGBA())
        end
    end)

    -- Rebuild the visible matches and keyboard cursor without selecting a new
    -- value in the owning combo box.
    local function Filter()
        if not dropdown.owner then return end

        local query = zo_strlower(edit:GetText()):match("^%s*(.-)%s*$")

        clear:SetHidden(edit:GetText() == "")
        matches, cursor = {}, nil

        local selected = dropdown.owner:GetSelectedItemData()

        for i, item in ipairs(dropdown.items) do
            if zo_strlower(item.search or item.name):find(query, 1, true) then
                local match = { name = item.name, index = i, position = #matches + 1, selected = item == selected }

                if editor then match.style = item end

                matches[match.position] = match

                if match.selected and query == "" then cursor = match end
            end
        end

        cursor = cursor or matches[1]

        local h = math.min(editor and 6 or 9, math.max(1, #matches)) * height

        popup:SetDimensions(width, h + (editor and 84 or 48))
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
            self.owner, self.items, self.bench, matches, cursor = nil, nil, nil, nil, nil
            edit:LoseFocus()
            edit:SetText("")
        end
    end

    function dropdown:Show(combo, items)
        self.owner, self.items, self.bench = combo, items, session.bench

        if editor then
            ConfirmReset(false)
            self.items = G.DailyStyleChoices(session.page)
        end

        popup:SetScale(view.root:GetScale())
        popup:ClearAnchors()

        if self.alignRight then
            popup:SetAnchor(TOPRIGHT, combo:GetContainer(), BOTTOMRIGHT, 0, 1)
        else
            popup:SetAnchor(TOPLEFT, combo:GetContainer(), BOTTOMLEFT, 0, 1)
        end

        Filter()
        edit:TakeFocus()
    end

    return dropdown
end

-- Lay out the page's fields using the existing controls. Return the y
-- coordinate below the last row for the next section.
local function DrawFields(pool, fields, x, y, columns, width, readOnly)
    for i, box in ipairs(pool) do
        local field = fields[i]

        box.control:SetHidden(not field)
        box.label:SetHidden(not field)

        local combo = box.combo

        -- Inventory refreshes shouldn't interrupt typing into an open menu.
        local search = field and field.searchable and view.searchDropdowns[field.label]
        local browsing = not readOnly and search and search.owner == combo and search.bench == session.bench

        if not browsing then combo:HideDropdown() end

        if browsing and field.editor then
            combo:SetSelectedItemText(field.choices[1])
            G.DailyStyleChoices(session.page, search.items)
            ZO_ScrollList_RefreshVisible(search.scrollControl)
        elseif field and not browsing then
            if search then search.alignRight = i % columns == 0 end

            combo:SetDropdownObject(search or view.dropdown)

            local span = columns == 3 and (columns - #fields) or 0
            local left = x + ((i - 1) % columns + (i > 1 and span or 0)) * width
            local top = y + math.floor((i - 1) / columns) * 57

            box.control:SetWidth(width * (i == 1 and span + 1 or 1) - 8)
            Move(box.label, view.root, left, top)
            Move(box.control, view.root, left, top + 20)
            box.label:SetText(field.label)
            combo:ClearItems()

            local chosen = 1

            for index, text in ipairs(field.choices) do
                if text == field.value then chosen = index end

                combo:AddItem(combo:CreateItemEntry(text, function()
                    Change(field.change, true, text, index)
                end))
            end

            if #field.choices > 0 then combo:SelectItemByIndex(chosen, true) end

            combo:SetEnabled(not readOnly and (#field.choices > 1 or field.editor == true))
        end
    end

    return y + math.ceil(#fields / columns) * 57
end

-- Position the current page's buttons and return the top of the item list.
-- Refinement and master writs use the shared selection layout.
local function DrawTools(p, top)
    local n = #p.tools
    local selection = p.orders or p.refineStep
    local gap = UI.selectionGap

    if selection then top = UI.selectionTop end

    local width = selection and UI.selectionWidth or (456 + gap) / math.max(3, n) - gap

    view.writSort:SetHidden(not p.orders)

    if p.orders then
        Move(view.writSort, view.root, 269, top)
        SetButton(view.sortQuality, p.sort == "Quality")
        SetButton(view.sortName, p.sort == "Name")
    end

    for i, button in ipairs(view.tools) do
        local tool = p.tools[i]

        button:SetHidden(not tool)

        if tool then
            Move(button, view.root, 24 + (i - 1) * (width + gap), top)
            button:SetWidth(width)
            button.backdrop:SetWidth(width)

            if not UI.FitButtonCaption then
                button.label:SetWidth(width)
                button.label:SetFont(selection and "ZoFontGameSmall" or "ZoFontGame")
            end

            button.label:SetText(tool.name)
            button.click = tool.click
            SetButton(button, tool.active, not p.busySet and not tool.disabled)
        end
    end

    return n > 0 and top + (selection and 35 or 36) or top
end

local function ActionLabel(s, p)
    return s.review and p.confirm or p.action or "Craft"
end

-- Show active timers and the selected trait above the details pane. Return
-- the first free y coordinate.
local function DrawResearch(s, p)
    local top = 202
    local timers = p.timers or {}

    for i, text in ipairs(timers) do
        local label = view.timers[i] or SingleLine(view.content, 526, top, 450, 22, "", "ZoFontGameSmall", researching)

        view.timers[i] = label
        label:SetText(text)
        label:SetHidden(false)
        top = top + 22
    end

    for i = #timers + 1, #view.timers do view.timers[i]:SetHidden(true) end

    if #timers > 0 and not s.timerScheduled then
        s.timerScheduled = true

        zo_callLater(function()
            s.timerScheduled = nil

            if G.IsCurrent(s) and not s.pending then G.Refresh(s) end
        end, 60000)
    end

    view.backToTraits:SetHidden(not p.backToTraits)
    view.backToTraits.click = p.backToTraits
    view.traitHeading:SetHidden(not p.traitHeading)
    view.traitDescription:SetHidden(not p.traitHeading)

    if p.traitHeading then
        Move(view.traitHeading, view.root, 526, top)
        view.traitHeading:SetText(p.traitHeading)
        Move(view.traitDescription, view.root, 526, top + 26)
        view.traitDescription:SetText(p.traitDescription)
        top = top + 70
    end

    return top
end

function G.UpdateWritSpace(free, needed)
    view.writSpace:SetText("Backpack slots · " .. free .. " free · " .. needed .. " needed")
    view.writSpace:SetColor((needed > free and warning or muted):UnpackRGBA())
end

-- Apply the page to the shared controls. Ignore changes from text fields
-- while populating them and optionally reset both lists.
local function Draw(s, p, reset)
    view.drawing = true

    local reviewing = s.review ~= nil

    view.searchBG:SetHidden(not p.search)

    if p.search then
        view.search:SetDefaultText(p.search)

        if view.search:GetText() ~= s.search then view.search:SetText(s.search) end
    else
        view.search:LoseFocus()
    end

    local daily = s.tab == "Daily writs"
    local left = DrawFields(view.filters, p.filters, 24, p.search and 172 or 132,
        daily and 2 or 3, daily and 232 or 154, p.busySet)

    left = DrawTools(p, left)
    view.empty:SetHidden(#p.left > 0)
    Move(view.empty, view.root, 24, left + 10)
    view.empty:SetText(p.empty or (p.search and "No matches." or "No items available."))

    local bottom = 24 + dailyOptions:Show(daily)

    DrawList(view.items, 24, left + 4, bottom, p.left, reset)
    view.title:SetText(p.title or s.tab)
    view.subtitle:SetText(p.subtitle or "")
    view.subtitle:SetWidth((p.backToTraits or p.previewLinks) and 296 or 450)
    view.preview:SetHidden(not p.previewLinks)

    if p.previewLinks then SetButton(view.preview, false, true) end

    view.writSpace:SetHidden(not p.orders)

    if p.orders then G.UpdateWritSpace(p.freeSlots, p.total) end

    local top = DrawResearch(s, p)
    local right = DrawFields(view.options, p.options, 526, p.orders and 226 or top, 2, 226, p.busySet)
    local materials = next(p.costs) ~= nil

    view.materialHeading:SetHidden(not materials)

    if materials then
        Move(view.materialHeading, view.root, 526, right)
        right = right + 24
    end

    local message = p.problem or s.message or p.hint or ""
    local detailsBottom = reviewing and 188 or 142

    if p.hideAction and message == "" and not ZO_CraftingUtils_IsPerformingCraftProcess() then
        detailsBottom = 24
    end

    DrawList(view.details, 526, right + 4, detailsBottom, p.right, reset or p.resetDetails)
    view.amount:SetHidden(not p.amount)

    if p.amount then
        view.amountLabel:SetText(p.amount.label)
        view.quantity:SetEditEnabled(not p.busySet)
        SetButton(view.maximum, false, not p.busySet and p.amount.max > 0)
        view.quantity:SetText(tostring(p.amount.n))
    end

    -- ESO can drop the newline between a shortage and the copy limit.
    local limit = s.tab == "Create" and p.problem and p.hint

    view.copyLimit:SetHidden(not limit)

    if limit then view.copyLimit:SetText(limit) end

    view.message:SetHeight(limit and 22 or 45)
    view.message:SetMaxLineCount(limit and 1 or 2)
    view.message:SetText(message)
    view.message:SetColor((p.problem and warning or s.message and gold or muted):UnpackRGBA())
    view.action:SetHidden(p.hideAction == true)

    local creating = s.tab == "Create" or s.tab == "Master writs" or (daily and not p.complete)

    UI.SetActionText(view.action, ActionLabel(s, p), creating)
    SetButton(view.action, false, p.signature and not p.problem and not ZO_CraftingUtils_IsPerformingCraftProcess() or false)
    view.confirmation(reviewing)
    Move(view.message, view.footer, 0, reviewing and -46 or 0)
    view.drawing = false
end

-- Return a new page for the active tab. Pass the previous page only for local
-- changes that can reuse its catalogue.
local function Build(s, previous)
    local page = G.NewPage()

    G.pages[s.tab](s, page, previous)

    return page
end

-- Tell the shared writ tracker about the visible daily page for this trade.
-- The first result indicates work in progress and the second a shortage.
function G.DailyStationStatus(skill)
    local s = session

    if not s or s.skill ~= skill or s.tab ~= "Daily writs" or not s.page then return end
    if s.pending then return true, false end

    for _, material in ipairs(s.page.right) do
        if material.warn then return false, true end
    end
end

-- Redraw the current session unless a preview or queue owns the controls.
-- While another addon crafts, show a read-only catalogue.
function G.Refresh(s, reset, previous)
    if not G.IsCurrent(s) or s.pending or view.previewController:IsActive() then return end

    if s.tab == "Deconstruct" or s.tab == "Furniture" then
        local panel = s.tab == "Deconstruct" and view.gear or view.furniture

        panel:Refresh()
        LibLFCrafting.Tracker.Refresh(s.skill)

        return
    end

    if ZO_CraftingUtils_IsPerformingCraftProcess() then
        ScheduleRefresh()

        if s.tab == "Daily writs" or s.tab == "Create" then
            local build = s.tab == "Create" and G.BusyCreatePage or G.BusyDailyPage
            local p = build(s)

            if not p then return end

            s.review = nil
            s.page = p
            Draw(s, p, reset)

            if s.tab == "Daily writs" then LibLFCrafting.Tracker.Refresh(s.skill) end
        elseif not s.page then
            Draw(s, G.NewPage(), true)
        elseif s.page.hideAction and view.message:GetText() == "" then
            -- The completed research list was using the space for this message.
            Draw(s, s.page, false)
        end

        view.message:SetText("Crafting in progress…")
        SetButton(view.preview, false, false)
        SetButton(view.action, false, false)

        return
    end

    local p = Build(s, previous)

    if p.lines and s.page then
        p.resetDetails = s.page.line ~= s.line or s.page.trait ~= s.research
        reset = reset or s.page.allTraits ~= s.allTraits
    end

    if s.review and (s.review ~= p.signature or p.problem) then s.review = nil end

    s.page = p
    Draw(s, p, reset)
    LibLFCrafting.Tracker.Refresh(s.skill)
end

local function RefreshDailyMaterials(q)
    local rows, style = G.DailyMaterials(q)

    view.materialHeading:SetHidden(#rows == 0)
    ListData(view.details, rows, false)

    if style then view.filters[1].combo:SetSelectedItemText(style) end
end

local function RefreshMaterials(list)
    -- Keep the reviewed costs for the queue. Only prune the displayed rows.
    local data = ZO_ScrollList_GetDataList(list)
    local count = #data

    for i = count, 1, -1 do
        if data[i].data.item.n == 0 then table.remove(data, i) end
    end

    if #data < count then
        if #data == 0 then view.materialHeading:SetHidden(true) end

        ZO_ScrollList_Commit(list)
    else
        ZO_ScrollList_RefreshVisible(list)
    end
end

-- Show progress for the session's pending request without rebuilding the
-- reviewed plan or changing selection.
function G.Busy(s)
    SetButton(view.preview, false, false)

    local q = s.pending
    local p = q.page

    if q.daily and q.serial == 1 then
        for _, field in ipairs(view.filters) do field.combo:SetEnabled(false) end
    end

    if s.tab == "Create" and q.serial == 1 then view.filters[1].combo:SetEnabled(false) end

    view.confirmation(false)
    Move(view.message, view.footer, 0, 0)

    if p.send then
        view.message:SetText("Crafting in progress…")
    else
        view.amount:SetHidden(true)

        local progress = p.refineStep and G.RefineProgress(q) or G.SmithingProgress(q)

        if q.daily then
            q.daily:Draw(view.action, view.message, progress)
        else
            view.message:SetText(progress)
        end

        view.subtitle:SetText(p.subtitle)

        -- Keep the left list in place when the remaining materials change.
        if q.serial == 1 then
            ListData(view.items, p.left, false)
        else
            ZO_ScrollList_RefreshVisible(view.items)
        end

        if p.dailyTotal then
            RefreshDailyMaterials(q)
            LibLFCrafting.Tracker.Refresh(s.skill)
        elseif q.serial == 1 then
            ListData(view.details, p.right, false)
        else
            RefreshMaterials(view.details)
        end
    end

    if q.daily then return end

    if p.send then
        UI.Working(view.action)
    else
        UI.StopButton(view.action, q.stop)
    end
end

-- Handle the action button. A running queue can only be stopped. Otherwise
-- rebuild the plan and check its signature before confirming or submitting.
Activate = function()
    local s = session

    if not s or not G.IsCurrent(s) or view.previewController:IsActive() then return end

    if s.pending then
        if s.pending.daily then
            s.pending.daily:Stop()
            return s.pending.daily:Draw(view.action, view.message)
        end

        if s.pending.request then
            s.pending.request:Stop()
        else
            s.pending.stop = true
        end

        UI.StopButton(view.action, true)
        view.message:SetText("Stopping after this step…")

        return
    end

    if not s.page or not s.page.signature or ZO_CraftingUtils_IsPerformingCraftProcess() then return end

    local p = Build(s)

    if p.problem or not p.signature or p.signature ~= s.page.signature then
        s.review, s.message = nil, "Selection changed. Review it again."
        G.Refresh(s)
    elseif p.confirm and s.review ~= p.signature then
        -- Build just checked the current inventory for this review.
        s.scheduled = nil
        s.review, s.message = p.signature, nil
        s.page = p
        Draw(s, p)
    else
        G.Start(s, p)
    end
end

-- Apply the typed quantity or the current craftable maximum. Manual entry may
-- exceed the available materials so the review can show shortages.
local function SetAmount(maximum)
    local s = session

    if view.drawing or not CanChange(s) then return end

    -- Inventory changes can arrive just before the click, between redraws.
    if maximum and s.tab == "Create" and s.scheduled then G.Refresh(s) end

    local amount = s.page and s.page.amount

    if not amount or (maximum and amount.max == 0) then return end

    local n = maximum and amount.max or tonumber(view.quantity:GetText()) or amount.n
    local nextValue = math.max(1, math.min(math.floor(n), amount.inputMax or amount.max))

    if nextValue ~= amount.n then
        Change(amount.set, false, nextValue)
    else
        view.quantity:SetText(tostring(amount.n))
    end
end

local function CreateFields(name, n, width)
    local fields = {}

    for i = 1, n do
        local box = Dropdown(view.content, name .. i, 0, 0, width)

        box.label = SingleLine(view.content, 0, 0, width, 20, "", "ZoFontGameSmall", muted)
        fields[i] = box
    end

    return fields
end

-- Create the station window once. The tab callbacks read the current session
-- because the same controls survive station changes.
local function CreateView()
    view = UI.StationFrame({
        name = NAME, settings = settings, minHeight = HEIGHT,
        stock = stock, backWidth = 180,
        onReturn = ShowAddon, onDefault = RestoreStock,
    })

    if protection then
        protection:Watch(view.root, function()
            if not session or session.tab == "Deconstruct" then return end

            session.review = nil

            if session.pending then
                Activate() -- Stop after the current request.
            else
                G.Refresh(session)
            end
        end, true)
    end

    local root = view.root
    local x = 24

    for _, tab in ipairs(tabs) do
        local name, width, icon = unpack(tab)

        view.tabs[name] = Button(root, x, 80, width, 32, name, function() Switch(name) end, icon)
        x = x + width + 6
    end

    UI.CraftingTabs(root, view.tabs, Switch, {
        furniture = "Furniture", daily = "Daily writs", master = "Master writs",
    })

    if UI.StyleTabs then UI.StyleTabs(view) end

    view.gear = LibLFCrafting.Deconstruction.Create({
        parent = root, name = NAME, fitButtonCaptions = true,
        active = function() return session and session.tab == "Deconstruct" and G.IsCurrent(session) end,
        pending = function() return session and session.pending end,
        bank = function() return settings.bank end,
        setBank = function(value) settings.bank = value end,
        cancelRefresh = function() session.scheduled = nil end,
        flushRefresh = function()
            if session.scheduled then session.scheduled() end
        end,
        begin = function() G.BeginPanelRequest(session, view.gear) end,
        failed = function(message) G.Fail(session, message) end,
    })

    local content = wm:CreateControl(nil, root, CT_CONTROL)

    content:SetAnchorFill(root)
    view.content = content

    view.searchBG = Panel(content, 24, 134, 456, 30, idle)
    view.search = wm:CreateControlFromVirtual(nil, view.searchBG, "ZO_DefaultEditForBackdrop")
    view.search:SetMaxInputChars(100)

    view.search:SetHandler("OnEscape", function(edit)
        edit:SetText("")
        edit:LoseFocus()
    end)

    view.search:SetHandler("OnEnter", function(edit) edit:LoseFocus() end)

    view.search:SetHandler("OnTextChanged", function(edit)
        Change(function() session.search = zo_strlower(edit:GetText()) end, true)
    end)

    view.filters = CreateFields("Filter", 3, 148)
    view.options = CreateFields("Option", 4, 218)
    view.searchDropdowns = {
        Set = CreateSearchDropdown("Set", "Search unlocked sets", "No matching sets"),
        Style = CreateSearchDropdown("Style", "Search styles", "No matching styles"),
        ["Allowed styles"] = CreateSearchDropdown("AllowedStyles", "Search styles or materials", "No matching styles", true),
    }

    view.tools = {}

    local function ClickTool(control) Change(control.click, false) end

    for i = 1, 4 do
        view.tools[i] = Button(content, 0, 0, 148, 30, "", ClickTool)

        if UI.FitButtonCaption then UI.FitButtonCaption(view.tools[i]) end
    end

    local function SelectWritSort(order)
        if session and session.page and session.page.orders and session.page.sort ~= order then
            Change(function() session.sort = order end, true)
        end
    end

    view.writSort = Place(wm:CreateControl(nil, content, CT_CONTROL), root, 269, UI.selectionTop, 211, 30)
    view.sortQuality, view.sortName = UI.WritSort(view.writSort, function(byName)
        SelectWritSort(byName and "Name" or "Quality")
    end, 0)

    view.items, view.details = List("Items", 458), List("Details", 450)
    view.materialHeading = SingleLine(content, 526, 0, 220, 23, "Materials", "ZoFontGameSmall", gold)

    local right = view.details:GetNamedChild("Contents"):GetWidth() - 4
    local counts = SingleLine(view.materialHeading, right - 180, 0, 180, 23, "Needed / available", "ZoFontGameSmall", gold)

    counts:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    dailyOptions:Create(content, NAME, {
        width = view.items:GetWidth(), margin = 24,
        active = function() return session and session.tab == "Daily writs" and G.IsCurrent(session) end,
    })

    view.empty = Label(content, 24, 200, 445, 42, "", nil, muted)
    view.title = SingleLine(content, 526, 133, 450, 35, "", "ZoFontWinH2")
    view.subtitle = SingleLine(content, 526, 169, 450, 28, "", nil, gold)

    local function ReturnFromPreview()
        root:SetHidden(false)
        G.Refresh(session)
    end

    view.previewController = LibLFCrafting.Preview.Create({
        name = NAME, scene = scene,
        active = function()
            return session and (session.tab == "Furniture" or session.page and session.page.previewLinks)
                and not session.pending and G.IsCurrent(session)
        end,
        closed = ReturnFromPreview,
        failed = function()
            ReturnFromPreview()

            if session.tab == "Furniture" then
                view.furniture:PreviewFailed()
            else
                view.message:SetText("Preview unavailable.")
            end
        end,
    })

    view.preview = Button(content, 828, 168, 148, 30, "Preview", function()
        local page = session and session.page

        if page and page.previewLinks and view.previewController:Show(unpack(page.previewLinks)) then
            root:SetHidden(true)
        end
    end)

    if UI.FitButtonCaption then UI.FitButtonCaption(view.preview) end

    view.furniture = LibLFCrafting.Furniture.Create({
        parent = view.root, name = NAME, fitButtonCaptions = true,
        preview = view.previewController, favourites = settings.favourites,
        active = function() return session and session.tab == "Furniture" and G.IsCurrent(session) end,
        pending = function() return session and session.pending end,
        begin = function() G.BeginPanelRequest(session, view.furniture) end,
    })

    view.timers = {}
    view.backToTraits = Button(content, 828, 168, 148, 30, "Back to traits", function(control)
        Change(control.click, false)
    end)

    if UI.FitButtonCaption then UI.FitButtonCaption(view.backToTraits) end

    view.traitHeading = SingleLine(content, 526, 202, 450, 26, "")
    view.traitDescription = Label(content, 526, 228, 450, 42, "", "ZoFontGameSmall", muted)
    view.traitDescription:SetMaxLineCount(2)
    view.writSpace = SingleLine(content, 526, 197, 450, 24, "", nil, muted)

    local footer = UI.Footer(content, root)

    view.footer = footer
    view.message = Label(footer, 0, 0, 450, 45, "", "ZoFontGameSmall", muted)
    view.copyLimit = SingleLine(footer, 0, 23, 450, 22, "", "ZoFontGameSmall", muted)

    view.amount = Place(wm:CreateControl(nil, footer, CT_CONTROL), footer, 0, 49, 198, 32)
    view.amountLabel = SingleLine(view.amount, 0, 0, 85, 31, "", "ZoFontGameSmall")

    local bg = Panel(view.amount, 84, 0, 59, 31, idle)

    view.quantity = wm:CreateControlFromVirtual(nil, bg, "ZO_DefaultEditForBackdrop")
    view.quantity:SetTextType(TEXT_TYPE_NUMERIC)
    view.quantity:SetMaxInputChars(9)
    view.quantity:SetHandler("OnEnter", function(edit) edit:LoseFocus() end)
    view.quantity:SetHandler("OnFocusLost", function() SetAmount(false) end)

    view.maximum = Button(view.amount, 148, 0, 50, 30, "Max", function() SetAmount(true) end)

    view.action = UI.CraftButton(footer, { text = "", onClick = Activate })
    view.cancel = Button(footer, 202, 45, UI.actionWidth, UI.actionHeight, "Cancel", function()
        Change(function() end, false)
    end)

    view.confirmation = UI.Confirmation(footer, view.action, view.cancel, 202, 45, 3)
end

-- Combine bursts of inventory and quest events into one redraw. A pending
-- daily craft only needs its material counts refreshed.
ScheduleRefresh = function()
    local s = session

    if not s or s.scheduled or (s.pending and not s.pending.page.dailyTotal) then return end

    -- The panel can cancel or flush this callback before the timer fires.
    local function RunRefresh()
        if s.scheduled ~= RunRefresh then return end

        s.scheduled = nil

        if not G.IsCurrent(s) then return end

        if s.pending then
            if s.pending.page.dailyTotal then RefreshDailyMaterials(s.pending) end

            return
        end

        if s.review then s.review, s.message = nil, "Inventory changed. Review the selection." end

        G.Refresh(s)
    end

    s.scheduled = RunRefresh
    zo_callLater(RunRefresh, 150)
end

function G.RefreshWritRequests()
    if session and (session.tab == "Master writs" or session.tab == "Daily writs") then ScheduleRefresh() end
end

function G.DailyRequestExpired(unanswered)
    if unanswered then G.RefreshWritRequests() end
end

local function WatchInventory(enable)
    local events = { EVENT_INVENTORY_SINGLE_SLOT_UPDATE, EVENT_INVENTORY_SLOT_LOCKED, EVENT_INVENTORY_SLOT_UNLOCKED }

    for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }) do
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

-- Start a session for the requested tab. Keep the bench and the player's
-- Create choices for this visit, but discard other tab selections.
Switch = function(tab)
    if not CanShow() or (session and session.pending) then return end

    for _, dropdown in pairs(view.searchDropdowns) do
        if dropdown.owner then dropdown.owner:HideDropdown() end
    end

    local bench = session and session.bench or G.Bench(GetCraftingInteractionType())
    local old = session

    view.furniture:Hide()

    if old and old.tab == "Deconstruct" then view.gear:Hide(true) end

    session = nil
    view.search:LoseFocus()
    view.quantity:LoseFocus()
    session = { skill = bench.skill, bench = bench, settings = settings, bank = settings.bank, selected = {},
        search = "", quantity = 1, tab = tab }

    if old and old.tab == "Create" then bench.create = old end

    if tab == "Create" and bench.create then
        local previous = bench.create

        for _, field in ipairs({ "set", "style", "target", "group", "material", "trait", "quantity", "selected" }) do
            session[field] = previous[field]
        end

        bench.create = nil
    end

    for name, button in pairs(view.tabs) do SetButton(button, name == tab) end

    local shared = tab == "Deconstruct" or tab == "Furniture"

    view.content:SetHidden(shared)

    if shared then
        for _, pool in ipairs({ view.filters, view.options }) do
            for _, field in ipairs(pool) do field.combo:HideDropdown() end
        end

        if tab == "Furniture" then
            view.furniture:Show(bench.skill)
        else
            view.gear:Show("all", bench.skill)
        end

        LibLFCrafting.Tracker.Refresh(bench.skill)
    else
        G.Refresh(session, true)
    end
end

-- The background and the embedded provisioner belong to this particular
-- mode. They are temporary fragments. Never re-add them as permanent ones.
local function HideStock()
    if hidden then return end

    hidden = { permanent = {}, temporary = {} }

    for _, f in ipairs({ SMITHING_FRAGMENT, CRAFT_ADVISOR_FRAGMENT }) do
        if scene:HasFragment(f) then
            hidden.permanent[#hidden.permanent + 1] = f
            scene:RemoveFragment(f)
        end
    end

    for _, f in ipairs({ RIGHT_PANEL_BG_FRAGMENT, RIGHT_BG_FRAGMENT, TREE_UNDERLAY_FRAGMENT, PROVISIONER_FRAGMENT }) do
        if scene:HasFragment(f) then
            scene:RemoveTemporaryFragment(f)

            if not scene:HasFragment(f) then hidden.temporary[#hidden.temporary + 1] = f end
        end
    end

    if KEYBIND_STRIP:HasKeybindButtonGroup(stock.keybindStripDescriptor) then
        hidden.keys = true
        KEYBIND_STRIP:RemoveKeybindButtonGroup(stock.keybindStripDescriptor)
    end
end

-- Detach the queue and inventory listeners before hiding the window. Restore
-- the original set only if this station is still idle.
local function Close()
    view.previewController:Close()
    view.furniture:Hide()

    local s = session

    session = nil

    if s then
        s.pending = nil

        if s.tab == "Deconstruct" then view.gear:Hide(true) end

        LibLFCrafting.Tracker.Refresh(s.skill)
        WatchInventory(false)
        view.search:LoseFocus()
        view.quantity:LoseFocus()

        for _, pool in ipairs({ view.filters, view.options }) do
            for _, field in ipairs(pool) do field.combo:HideDropdown() end
        end

        view.root:SetHidden(true)
        ListData(view.items, {}, true)
        ListData(view.details, {}, true)

        if CanShow() and s.bench.grand and not ZO_CraftingUtils_IsPerformingCraftProcess() then
            G.Activate(s.bench, s.bench.original or 0)
        end
    end

    view.back:SetHidden(true)
end

-- Restore the fragments removed from the smithing scene. Temporary fragments
-- and key bindings belong to the current visit.
RestoreStock = function()
    Close()

    if not hidden then return end

    for _, f in ipairs(hidden.permanent) do
        if not scene:HasFragment(f) then scene:AddFragment(f) end
    end

    if scene:IsShowing() then
        for _, f in ipairs(hidden.temporary) do
            if not scene:HasFragment(f) then scene:AddTemporaryFragment(f) end
        end

        if hidden.keys and not KEYBIND_STRIP:HasKeybindButtonGroup(stock.keybindStripDescriptor) then
            KEYBIND_STRIP:AddKeybindButtonGroup(stock.keybindStripDescriptor)
        end

        stock:DirtyAllPanels()
        view.back:SetHidden(not CanShow())
    end

    hidden = nil
end

-- Open the crafting window on station entry or on return from the stock UI.
ShowAddon = function(enteringStation, fromStock)
    if session or not CanShow() then return end

    HideStock()
    view.back:SetHidden(true)

    local skill = GetCraftingInteractionType()

    view.skill:SetText(GetCraftingSkillName(skill))
    dailyOptions:SetSkill(skill)
    view.fit()

    local open, automatic = dailyOptions:Entry(enteringStation, fromStock)
    local daily = open and G.HasPendingDailyWrit(skill)

    Switch(daily and "Daily writs" or "Create")
    WatchInventory(true)
    view.root:SetHidden(false)

    -- Only try once on entry. Refreshes and returning from the default UI
    -- must never start or resume a queue.
    if protection and protection:IsDisabled() then return end

    if daily and automatic and session.page then
        G.Start(session, session.page, dailyOptions:AutoClose(automatic))
    end
end

-- Repair individual character settings and load the daily style list shared
-- by characters on this server.
local function LoadSettings()
    settings = ZO_SavedVars:NewCharacterIdSettings(NAME .. "SavedVariables", 1, nil, {})
    G.LoadDailyStyles(ZO_SavedVars:NewAccountWide(NAME .. "SavedVariables", 1, nil, {}, GetWorldName()))

    if type(settings.height) ~= "number" or not (settings.height >= HEIGHT and settings.height < math.huge) then
        settings.height = HEIGHT
    end

    if type(settings.position) ~= "table" then settings.position = {} end

    for _, axis in ipairs({ "x", "y" }) do
        local value = settings.position[axis]

        if type(value) ~= "number" or not (math.abs(value) < math.huge) then settings.position[axis] = nil end
    end

    if type(settings.favourites) ~= "table" then settings.favourites = {} end

    for key, value in pairs(settings.favourites) do
        if type(key) ~= "string" or not key:match("^%d+$") or value ~= true then
            settings.favourites[key] = nil
        end
    end

    if type(settings.bank) ~= "boolean" then settings.bank = false end

    dailyOptions = LibLFCrafting.DailyWrits.Options({ settings = settings, crafts = G.dailyCrafts })
end

-- ESO can display the result after EVENT_CRAFT_COMPLETED, while the
-- queue is still verifying the item. Leave sounds and completion alone.
local function SuppressWritResult(link)
    local q = session and session.pending
    local job = q and q.page.jobs[q.index]

    return job and job.writ and G.IsCurrent(session)
        and GetItemLinkItemId(link) == GetItemLinkItemId(job.result)
end

local function RegisterCallbacks()
    LibLFCrafting.MasterWrits.RegisterResultFilter(NAME, SuppressWritResult)

    scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING and CanShow() then
            HideStock()
        elseif state == SCENE_SHOWN then
            if CanShow() then
                ShowAddon(true)
            else
                RestoreStock()
            end
        elseif state == SCENE_HIDING then
            Close()
        elseif state == SCENE_HIDDEN then
            RestoreStock()
        end
    end)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, view.fit)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        if IsInGamepadPreferredMode() then
            RestoreStock()
        elseif CanShow() then
            ShowAddon()
        end
    end)

    local function CraftStarted()
        -- Disable immediately, before the deferred refresh. Our own queue
        -- uses this same button to stop after the current step.
        if not session or session.pending or not G.IsCurrent(session) then return end

        SetButton(view.action, false, false)
        SetButton(view.preview, false, false)
        view.gear:UpdateAction()
        view.furniture:UpdateAction()
        ScheduleRefresh()
    end

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_STARTED, CraftStarted)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", CraftStarted)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", ScheduleRefresh)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function(_, skill)
        -- The window may have closed before the result arrived.
        local channel = G.writChannels[skill]

        if channel and channel:Complete() then return end

        if session and session.pending then
            G.Complete(session, skill)
        else
            ScheduleRefresh()
        end
    end)

    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_CRAFT_COMPLETED, REGISTER_FILTER_IS_IN_GAMEPAD_PREFERRED_MODE, false)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, result)
        local message = GetString("SI_TRADESKILLRESULT", result)

        for _, channel in pairs(G.writChannels) do channel:Fail(message) end

        if session and session.pending then
            G.Fail(session, message)
        else
            ScheduleRefresh()
        end
    end)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SMITHING_TRAIT_RESEARCH_STARTED, function(_, skill, line, trait)
        G.Complete(session, skill, line, trait)
        ScheduleRefresh()
    end)

    -- Check every trade's outstanding requests even when its tab is hidden.
    local function QuestChanged(_, index)
        for _, requests in pairs(G.dailyRequests) do
            requests:QuestChanged(index)
        end

        ScheduleRefresh()
    end

    for _, event in ipairs({ EVENT_QUEST_CONDITION_COUNTER_CHANGED, EVENT_QUEST_ADDED,
        EVENT_QUEST_ADVANCED, EVENT_QUEST_LIST_UPDATED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, QuestChanged)
    end

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_REMOVED, function(_, _, index)
        for _, requests in pairs(G.dailyRequests) do requests:Remove(index) end

        ScheduleRefresh()
    end)

    for _, event in ipairs({ EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED, EVENT_SMITHING_TRAIT_RESEARCH_CANCELED,
        EVENT_SMITHING_TRAIT_RESEARCH_TIMES_UPDATED,
        EVENT_RECIPE_LEARNED, EVENT_MULTIPLE_RECIPES_LEARNED,
        EVENT_CONSOLIDATED_STATION_SETS_UPDATED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, function()
            if not session then return end

            if event == EVENT_RECIPE_LEARNED or event == EVENT_MULTIPLE_RECIPES_LEARNED then
                view.furniture:Invalidate()
            end

            if event == EVENT_CONSOLIDATED_STATION_SETS_UPDATED and not session.pending then
                session.bench = G.Bench(session.skill)
            end

            ScheduleRefresh()
        end)
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end

    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    LoadSettings()

    local marker = G.InitializeInventoryMarkers(settings)

    for _, craft in ipairs(G.dailyCrafts) do
        local skill = craft.skill

        dailyOptions:Register(skill, { station = function() return G.DailyStationStatus(skill) end })
    end

    CreateView()
    LibLFCrafting.DailyWrits.RegisterSettings(NAME, dailyOptions, marker)
    RegisterCallbacks()
end)
