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

local NAME = "LFRuneCrafter"
local catalogue = LFRuneCrafterCatalogue
local writs = catalogue.writs
local wm = WINDOW_MANAGER
local WIDTH, HEIGHT = 1000, 640
local DEFAULT_OFFSET_X = 240
local LIST_WIDTH, DETAIL_WIDTH = 458, 430
local FILTER_BUTTON_WIDTH, FILTER_BUTTON_STEP = 106, 112
local FILTER_WIDTH = 3 * FILTER_BUTTON_STEP + FILTER_BUTTON_WIDTH
local GLYPH_OPTIONS_Y, GLYPH_LIST_Y = 250, 299
local LIST_BOTTOM_MARGIN = 20
local DAILY_ROW_HEIGHT = 32
-- Store the number of consecutive options checked, as in LFGearCrafter.
local dailyOptions = {
    "Automatically open this tab when a writ is active",
    "Craft the writ",
    "Then close the window",
}
local FOOTER_HEIGHT, FOOTER_BOTTOM_MARGIN = 119, 18
local ROW_PADDING, COLUMN_GAP = 8, 8
local COUNT_WIDTH = 156
local SUBTITLE_Y, SUBTITLE_HEIGHT = 20, 14
local gold = ZO_ColorDef:New(0.92, 0.73, 0.45)
local ivory = ZO_ColorDef:New(0.95, 0.91, 0.84)
local muted = ZO_ColorDef:New(0.75, 0.70, 0.64)
local warning = ZO_ColorDef:New(1, 0.63, 0.51)
local active = { 0.24, 0.18, 0.11, 1 }
local idle = { 0.11, 0.10, 0.08, 1 }
local transparent = { 0, 0, 0, 0 }

local view, settings, accountSettings
local mode, glyphType = "glyphs", 0
local selected, checked, visibleEntries = {}, {}, {}
local byMode, runes, furniture = {}
local runeSlot, runePicks, runesById, undiscoveredOnly = 1, {}, {}, false
local runeSortOptions = {
    [1] = { setting = "potencySort", default = "level", label = "Level" },
    [3] = { setting = "aspectSort", default = "quality", label = "Quality" },
}
local limit, refreshPending = 0, false
local review, pendingAction
-- The journal can lag behind a successful craft, even across station
-- visits. Keep the submitted daily separate from the current window.
local dailyRequest
local writPlan, writSelection, sortWritsByName = nil, {}, false
local favouritesOnly, availableOnly, includeCrafted = false, false, false
local stockControls, stockKeybinds
local useDefaultUI = false
local runeNamePlayer
local removedFragments = {}
local removedRecipePanel = false

local function WritMode()
    return mode == "daily" or mode == "master"
end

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
    button.backdrop:SetCenterColor(unpack(isActive and active or idle))
    button.label:SetColor((isActive and gold or ivory):UnpackRGBA())
end

local function RefreshActionButton()
    local batch = pendingAction and pendingAction.batch
    if batch and mode == "master" then
        view.action.label:SetText("Stop after this step")
        SetButton(view.action, false, not batch.stop)
        return
    end
    local enabled = limit > 0 and not pendingAction and not ZO_CraftingUtils_IsPerformingCraftProcess()
    SetButton(view.action, true, enabled)
end

local function OnCraftingStateChanged()
    if stockControls then
        RefreshActionButton()
    end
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
            control.backdrop:SetCenterColor(unpack(active))
            if tooltipText then
                ShowButtonTooltip(control)
            end
        end
    end)
    control:SetHandler("OnMouseExit", function()
        control.backdrop:SetCenterColor(unpack(control.selected and active or idle))
        if tooltipText then
            ClearButtonTooltip(control)
        end
    end)
    if tooltipText then
        control:SetHandler("OnEffectivelyHidden", ClearButtonTooltip)
    end
    return control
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
    if not view.dropdown then
        -- Both filters use this popup instead of ESO's shared keyboard popup.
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
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(1, entry)
    end
    ZO_ScrollList_Commit(list)
    if reset then
        ZO_ScrollList_ResetToTop(list)
    end
end

local function SelectedBatch()
    local batch, total = {}, 0
    for _, glyph in ipairs(visibleEntries) do
        if checked[glyph.key] and not glyph.locked then
            batch[#batch + 1] = glyph
            total = total + glyph.count
        end
    end
    return batch, total
end

local function ExtractionSubtitle(glyph)
    local subtitle = glyph.subtitle .. (glyph.crafted and " · Crafted" or " · Looted")
    if glyph.banked then
        subtitle = subtitle .. " · Bank"
    end
    if glyph.locked then
        subtitle = subtitle .. " · Protected"
    end
    return subtitle
end

local function CraftLimitText(entry)
    local prefix = "Can craft up to " .. entry.maximum .. " · "
    local reason = entry.limitReason
    if reason == CRAFTING_RESULT_INVENTORY_FULL then
        return prefix .. "Limited by backpack space"
    end
    for _, material in ipairs(entry.materials) do
        local available = material.stackCount or material.available
        if math.floor(available / material.needed) == entry.maximum then
            if material.stackCount and material.stackCount < material.available then
                return prefix .. "Limited by the selected " .. material.name .. " stack"
            end
            return prefix .. "Limited by " .. material.name
        end
    end
    if reason and reason ~= CRAFTING_RESULT_CRAFT_SUCCESS and reason ~= CRAFTING_RESULT_NO_RESULT then
        local message = GetString("SI_TRADESKILLRESULT", reason)
        if message ~= "" then
            return prefix .. message
        end
    end
    -- ESO can return a batch ceiling without a specific cause. Show actual
    -- free space as context without assuming each result takes a new slot.
    local slots = GetNumBagFreeSlots(BAG_BACKPACK)
    return prefix .. string.format("ESO batch limit (%d free backpack %s)", slots, slots == 1 and "slot" or "slots")
end

local function RefreshDetail(resetScroll)
    local entry = selected[mode]
    local extracting, choosingRunes = mode == "extract", mode == "runes"
    local requestedQuantity = Quantity()
    local rows, quantity, showQuantity = {}, requestedQuantity, true
    local showCounts = false
    local title, subtitle, description, rowHeading, status
    local titleIcon, itemLink, quality
    if WritMode() then
        local plan = writPlan
        title, subtitle, status = plan.title, plan.subtitle, plan.problem or plan.hint
        titleIcon = view.tabs[mode].texturePath
        rows, showQuantity = plan.materials, false
        showCounts = #rows > 0
        limit = plan.problem and 0 or plan.total
        rowHeading = plan.total > 0 and "Materials for " .. plan.total or ""
        if mode == "master" then
            description = "Backpack slots · " .. plan.free .. " free · " .. plan.total .. " needed"
        end
        view.action.label:SetText(review and plan.confirm or plan.action)
    elseif extracting then
        local batch, total = SelectedBatch()
        limit = total
        quantity = math.min(quantity, math.max(1, limit))
        if #batch ~= 1 then
            quantity = total
            showQuantity = false
        end
        title = total > 0 and "Review extraction" or "Select glyphs to extract"
        subtitle = total > 0 and string.format("%d selected · %d glyphs", #batch, total) or "Choose individual stacks or select visible glyphs."
        description = total > 0 and "Extraction consumes these glyphs." or ""
        rowHeading = total > 0 and "Glyphs to extract" or ""
        for _, glyph in ipairs(batch) do
            rows[#rows + 1] = {
                name = glyph.name, icon = glyph.icon, link = glyph.link, quality = glyph.quality,
                subtitle = ExtractionSubtitle(glyph),
                value = tostring(#batch == 1 and quantity or glyph.count),
            }
        end
        status = total > 0 and "Locked glyphs are excluded." or ""
        view.action.label:SetText(total == 0 and "Extract" or
            string.format("%s %d", review and "Confirm extract" or "Extract", quantity))
    elseif entry then
        limit = entry.maximum
        showQuantity = not choosingRunes or entry.key ~= nil
        quantity = math.min(quantity, math.max(1, limit))
        title, titleIcon, itemLink, quality = entry.title or entry.name, entry.icon, entry.link, entry.quality
        subtitle = entry.subtitle
        if mode == "glyphs" then
            local qualityName = GetString("SI_ITEMQUALITY", catalogue.qualities[settings.quality][1])
            subtitle = subtitle .. "  ·  " .. catalogue.levels[settings.level][1] .. "  ·  " .. qualityName
        end
        description = entry.effect or ""
        rowHeading = choosingRunes and "Selected runes" or "Materials for " .. quantity
        for i, material in ipairs(entry.materials) do
            local role = entry.roles and entry.roles[i] or nil
            local row = {
                name = material.name, icon = material.icon, link = material.link, quality = material.quality,
                subtitle = role, runeSlot = choosingRunes and i or nil, known = material.known,
            }
            if not material.placeholder then
                showCounts = true
                local needed = quantity * material.needed
                row.needed, row.available = needed, material.available
                row.short = material.available < needed
                if choosingRunes then
                    row.subtitle = role .. " · " .. material.discoveryText
                end
            end
            rows[#rows + 1] = row
        end
        if limit == 0 then
            status = #entry.limits > 0 and table.concat(entry.limits, " · ") or "Crafting currently unavailable."
        elseif entry.discovery then
            status = "This combination would teach an unknown rune. Available in quantities of 1."
        else
            status = CraftLimitText(entry)
        end
        view.action.label:SetText(limit > 0 and "Craft " .. quantity or "Craft")
    else
        title, limit, showQuantity = "No item selected", 0, false
        view.action.label:SetText("Craft")
    end

    view.title:SetWidth(WritMode() and 398 or 328)
    view.title:SetText(title)
    view.title:SetColor((quality and GetItemQualityColor(quality) or ivory):UnpackRGBA())
    view.titleIcon:SetHidden(not titleIcon)
    if titleIcon then
        view.titleIcon:SetTexture(titleIcon)
    end
    view.titleLink = itemLink
    view.subtitle:SetText(subtitle or "")
    view.effect:SetText(description or "")
    view.effect:SetColor((mode == "master" and writPlan.free < writPlan.total and warning or ivory):UnpackRGBA())
    view.detailHeading:SetText(rowHeading or "")
    view.countHeading:SetHidden(not showCounts)
    ListData(view.detailList, rows, resetScroll)
    local favouritable = not extracting and not choosingRunes and entry ~= nil
    view.favourite:SetHidden(not favouritable)
    view.clearRunes:SetHidden(not choosingRunes)
    if choosingRunes then
        SetButton(view.clearRunes, false, next(runePicks) ~= nil)
    end
    if favouritable then
        local isFavourite = settings.favourites[entry.key] == true
        view.favourite.label:SetText(isFavourite and "★" or "☆")
        view.favourite.tooltipText = isFavourite and "Remove from favourites" or "Add to favourites"
        SetButton(view.favourite, isFavourite)
        if InformationTooltip:GetOwner() == view.favourite then
            InformationTooltip:ClearLines()
            SetTooltipText(InformationTooltip, view.favourite.tooltipText)
        end
    end
    if showQuantity and quantity ~= requestedQuantity and not view.quantity:HasFocus() then
        WriteQuantity(quantity)
    end
    view.quantityBG:SetHidden(not showQuantity)
    view.quantityLabel:SetHidden(not showQuantity)
    view.max:SetHidden(not showQuantity)
    view.quantity:SetEditEnabled(limit > 0)
    SetButton(view.max, false, limit > 0)
    RefreshActionButton()
    view.cancel:SetHidden(not review)
    view.status:SetText(status or "")
    local blocked = WritMode() and writPlan.problem or (limit == 0 and not extracting and entry)
    view.status:SetColor((blocked and warning or muted):UnpackRGBA())
end

local function MatchesSearch(entry, query)
    if query == "" then
        return true
    end
    local function Contains(text)
        return text and string.find(zo_strlower(text), query, 1, true) ~= nil
    end
    if Contains(entry.name) or Contains(entry.title) or Contains(entry.subtitle) or Contains(entry.effect) then
        return true
    end
    for _, material in ipairs(entry.materials or {}) do
        if Contains(material.name) then
            return true
        end
    end
    return false
end

local function RefreshWrits(resetScroll)
    visibleEntries = byMode[mode]
    writPlan = writs.Plan(mode, visibleEntries, writSelection, sortWritsByName)
    if mode == "master" then
        writSelection = writPlan.selected
        SetButton(view.selectWrits, false, writPlan.selectAll and not pendingAction)
        SetButton(view.clearWrits, false, writPlan.total > 0 and not pendingAction)
        SetButton(view.writQuality, not sortWritsByName, not pendingAction)
        SetButton(view.writName, sortWritsByName, not pendingAction)
        if review and (writPlan.problem or not writs.SameJobs(review, writPlan.jobs)) then
            ClearReview()
            view.message:SetText("Inventory changed. Review the updated selection.")
        end
    end
    ListData(view.list, visibleEntries, resetScroll)
    view.empty:SetHidden(#visibleEntries > 0)
    RefreshDetail(resetScroll)
end

local function RefreshList(resetScroll, resetExtractionQuantity)
    if WritMode() then return RefreshWrits(resetScroll) end
    local previous = selected[mode]
    local entryKey = previous and previous.key
    local query = zo_strlower(view.search:GetText())
    local extracting, choosingRunes = mode == "extract", mode == "runes"
    local availableToSelect, newSelection = false, nil
    local eligible = {}
    visibleEntries = {}
    local entries = choosingRunes and byMode.runes[runeSlot] or byMode[mode]
    for _, entry in ipairs(entries or {}) do
        local typeMatches = mode ~= "glyphs" or glyphType == 0 or entry.type == glyphType
        local filterMatches
        if extracting then
            filterMatches = (includeCrafted or not entry.crafted) and (settings.showBankedGlyphs or not entry.banked)
        elseif choosingRunes then
            filterMatches = not undiscoveredOnly or not entry.known
        else
            filterMatches = (not favouritesOnly or settings.favourites[entry.key])
                and (not availableOnly or entry.maximum > 0)
        end
        if typeMatches and filterMatches and MatchesSearch(entry, query) then
            visibleEntries[#visibleEntries + 1] = entry
            if entry.key == entryKey or (previous and previous.glyphId and entry.glyphId == previous.glyphId) then
                newSelection = entry
            end
            if extracting and not entry.locked then
                eligible[entry.key] = true
                if not checked[entry.key] then
                    availableToSelect = true
                end
            end
        end
    end
    if extracting then
        for key in pairs(checked) do
            if not eligible[key] then
                checked[key] = nil
                resetExtractionQuantity = true
            end
        end
        if resetExtractionQuantity then
            local batch, total = SelectedBatch()
            WriteQuantity(#batch == 1 and total or 1)
        end
    elseif choosingRunes then
        local option = runeSortOptions[runeSlot]
        view.runeSort:SetHidden(option == nil)
        if option then
            view.sortByTier.label:SetText(option.label)
            SetButton(view.sortByTier, settings[option.setting] == option.default)
            SetButton(view.sortByName, settings[option.setting] == "name")
        end
        selected.runes = catalogue.RuneCombination(runePicks, runesById, runes)
    else
        selected[mode] = newSelection or visibleEntries[1]
        if selected[mode] and selected[mode].key ~= entryKey then
            WriteQuantity(1)
        end
    end
    ListData(view.list, visibleEntries, resetScroll)
    view.empty:SetHidden(#visibleEntries > 0)
    SetButton(view.selectVisible, false, availableToSelect)
    RefreshDetail(resetScroll)
end

local function InvalidateCatalogue()
    byMode, runes = {}, nil
end

local function UpdateDailyRequest()
    if dailyRequest then
        local _, glyphPending = writs.DailyReady(dailyRequest)
        if not glyphPending then dailyRequest = nil end
    end
end

local function EnsureCatalogue()
    if WritMode() then
        runes = runes or catalogue.ScanRunes()
        if mode == "daily" then
            UpdateDailyRequest()
            byMode.daily = writs.Daily(runes, dailyRequest and dailyRequest.key)
        else
            byMode.master = writs.Master(runes)
        end
        return
    end
    if (mode == "glyphs" or mode == "runes") and not runes then
        runes = catalogue.ScanRunes()
    end
    if mode == "glyphs" and not byMode.glyphs then
        byMode.glyphs = catalogue.Glyphs(settings.level, settings.quality, runes)
    elseif mode == "runes" and not byMode.runes then
        byMode.runes, runesById = catalogue.Runes(runes, nil, settings.potencySort, settings.aspectSort)
    elseif mode == "extract" and not byMode.extract then
        byMode.extract = catalogue.ExtractionGlyphs()
    elseif mode == "furniture" and not byMode.furniture then
        furniture = catalogue.Furniture(furniture)
        byMode.furniture = furniture
    end
end

local function ChangeMode(nextMode)
    if pendingAction and pendingAction.batch then return end
    mode = nextMode
    local glyphs, extracting, choosingRunes = mode == "glyphs", mode == "extract", mode == "runes"
    for name, tab in pairs(view.tabs) do
        SetButton(tab, name == mode)
    end
    view.glyphFilters:SetHidden(not glyphs)
    view.extractFilters:SetHidden(not extracting)
    view.runeFilters:SetHidden(not choosingRunes)
    view.searchBG:SetHidden(WritMode())
    if WritMode() then view.search:LoseFocus() end
    view.writTools:SetHidden(mode ~= "master")
    for _, box in ipairs(view.dailyOptions) do box:SetHidden(mode ~= "daily") end
    view.empty:SetText(mode == "master" and "No sealed enchanting writs in your backpack."
        or mode == "daily" and "No active daily enchanting writ." or "No matches.")
    view.craftFilters:SetHidden(extracting or choosingRunes or WritMode())
    view.craftFilters:ClearAnchors()
    view.craftFilters:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, glyphs and GLYPH_OPTIONS_Y or 171)
    local listTop = glyphs and GLYPH_LIST_Y or (choosingRunes and 262 or 220)
    if WritMode() then listTop = mode == "master" and 173 or 158 end
    view.list:ClearAnchors()
    view.list:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, listTop)
    local bottom = LIST_BOTTOM_MARGIN + (mode == "daily" and #dailyOptions * DAILY_ROW_HEIGHT or 0)
    view.list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 24, -bottom)
    local detailTop = mode == "daily" and 254 or (mode == "master" and 293 or 314)
    view.detailHeading:ClearAnchors()
    view.detailHeading:SetAnchor(TOPLEFT, view.root, TOPLEFT, 526, detailTop - 27)
    view.detailList:ClearAnchors()
    view.detailList:SetAnchor(TOPLEFT, view.root, TOPLEFT, 526, detailTop)
    view.detailList:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 526, -FOOTER_HEIGHT - FOOTER_BOTTOM_MARGIN - 2)
    view.listHeader:ClearAnchors()
    view.listHeader:SetAnchor(BOTTOMLEFT, view.list, TOPLEFT, 2, -5)
    view.listHeader:SetHidden(mode == "master")
    if mode == "daily" then
        view.listHeader:SetText("Requirement")
        view.listCount:SetText("Progress")
    elseif mode ~= "master" then
        view.listHeader:SetText(choosingRunes and "Rune" or (mode == "furniture" and "Furnishing" or "Glyph"))
        view.listCount:SetText((extracting or choosingRunes) and "Available" or "Can craft")
    end
    view.changingMode = true
    local searchText = {
        glyphs = "Search glyphs or runes", runes = "Search runes",
        extract = "Search owned glyphs", furniture = "Search furniture",
    }
    view.search:SetDefaultText(searchText[mode] or "")
    ClearReview()
    WriteQuantity(1)
    EnsureCatalogue()
    view.search:SetText("")
    view.changingMode = false
    RefreshList(true, extracting)
end

local function SelectRuneSlot(slot)
    SetButton(view.runeSlots[runeSlot], false)
    runeSlot = slot
    SetButton(view.runeSlots[slot], true)
    view.changingMode = true
    view.search:SetText("")
    view.changingMode = false
    RefreshList(true)
end

local function ShowTooltip(control, link)
    if link and link ~= "" then
        InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
        ItemTooltip:SetLink(link)
    end
end

local function SetupRow(control, entry, detail, width, height)
    if not control.nameLabel then
        -- The scroll list places the row but leaves its hit height to the template.
        control:SetHeight(height)
        control.fill = Panel(control, 0, 0, width, height - 1, transparent)
        control.fill:SetEdgeColor(0, 0, 0, 0)
        control.icon = Icon(control, 10, detail and 4 or 6, 25)
        control.nameLabel = Label(control, 44, 0, 0, 22)
        control.nameLabel:SetMaxLineCount(1)
        control.nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        control.subtitle = Label(control, 44, SUBTITLE_Y, 0, SUBTITLE_HEIGHT, nil, "ZoFontGameSmall", muted)
        control.subtitle:SetMaxLineCount(1)
        control.subtitle:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        control.value = Label(control, 0, 0, 0, 0, nil, "ZoFontGameSmall", muted)
        control.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        control:SetHandler("OnMouseEnter", function(row)
            if not detail or row.data.runeSlot then
                row.fill:SetCenterColor(unpack(active))
            end
            ShowTooltip(row, row.data.link)
        end)
        control:SetHandler("OnMouseExit", function(row)
            row.fill:SetCenterColor(unpack(row.highlight and active or transparent))
            if ItemTooltip:GetOwner() == row then
                ClearTooltip(ItemTooltip)
            end
        end)
        control:SetHandler("OnEffectivelyHidden", function(row)
            if ItemTooltip:GetOwner() == row then
                ClearTooltip(ItemTooltip)
            end
        end)
        if not detail then
            control.checkbox = Icon(control, 8, 10, 20)
            control:SetHandler("OnMouseUp", function(row, button, inside)
                if not inside then
                    return
                end
                local current = row.data
                if button == MOUSE_BUTTON_INDEX_RIGHT and current.link then
                    ZO_LinkHandler_InsertLink(current.link)
                elseif button == MOUSE_BUTTON_INDEX_LEFT and not current.locked then
                    if WritMode() and pendingAction then return end
                    ClearReview()
                    if mode == "master" then
                        writSelection[current.key] = not writSelection[current.key] and current.link or nil
                    elseif mode == "extract" then
                        checked[current.key] = not checked[current.key] or nil
                    elseif mode == "runes" then
                        WriteQuantity(1)
                        local firstPick = runePicks[current.runeSlot] == nil
                        runePicks[current.runeSlot] = current.id
                        if firstPick then
                            for slot = 1, #catalogue.runeLabels do
                                if not runePicks[slot] then
                                    SelectRuneSlot(slot)
                                    return
                                end
                            end
                        end
                    else
                        WriteQuantity(1)
                        selected[mode] = current
                    end
                    RefreshList(false, mode == "extract")
                end
            end)
        else
            control:SetHandler("OnMouseUp", function(row, button, inside)
                if inside and button == MOUSE_BUTTON_INDEX_LEFT and row.data.runeSlot then
                    SelectRuneSlot(row.data.runeSlot)
                end
            end)
        end
    end

    local extracting = not detail and mode == "extract"
    local choosingRunes = not detail and mode == "runes"
    local master = not detail and mode == "master"
    local value, valueWidth = entry.value or "", 84
    local valueColor = (entry.short or entry.requirement) and warning or entry.ready and gold or muted
    if detail then
        if entry.needed then
            value, valueWidth = entry.needed .. " / " .. entry.available, COUNT_WIDTH
        else
            valueWidth = entry.value and 52 or 0
        end
    elseif master then
        local batch = pendingAction and pendingAction.batch
        if batch and batch.active[entry.key] then value = "Crafting…" end
        -- ESO measures text in pixels, while row anchors use UI units.
        valueWidth = math.ceil(control.value:GetStringWidth(value) / GetUIGlobalScale()) + 2
    elseif extracting then
        value = tostring(entry.locked and 0 or entry.count)
    elseif choosingRunes then
        value = tostring(entry.available)
    elseif mode ~= "daily" then
        value = entry.maximum > 0 and tostring(entry.maximum) or "—"
    end
    local selectable = extracting or master
    local marked = extracting and checked[entry.key] or master and writSelection[entry.key] == entry.link
    local nameOffset = selectable and 70 or 44
    local textWidth = width - nameOffset - ROW_PADDING
    local subtitleWidth = textWidth - (valueWidth > 0 and valueWidth + COLUMN_GAP or 0)
    control.data = entry
    control.highlight = not detail and (marked
        or (choosingRunes and runePicks[entry.runeSlot] == entry.id)
        or (not extracting and not choosingRunes and selected[mode] == entry))
    control.fill:SetCenterColor(unpack(control.highlight and active or transparent))
    control.icon:SetTexture(entry.icon or "")
    if not detail then
        control.checkbox:SetHidden(not selectable or entry.locked)
        if selectable then
            control.checkbox:SetTexture(marked and "EsoUI/Art/Buttons/checkbox_checked.dds"
                or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
        end
        control.icon:ClearAnchors()
        control.icon:SetAnchor(TOPLEFT, control, TOPLEFT, selectable and 36 or 10, 6)
        control.nameLabel:ClearAnchors()
        control.nameLabel:SetAnchor(TOPLEFT, control, TOPLEFT, nameOffset, 0)
        control.subtitle:ClearAnchors()
        control.subtitle:SetAnchor(TOPLEFT, control, TOPLEFT, nameOffset, SUBTITLE_Y)
    end
    control.nameLabel:SetWidth(master and textWidth or subtitleWidth)
    control.subtitle:SetWidth(subtitleWidth)
    control.value:ClearAnchors()
    control.value:SetAnchor(TOPLEFT, control, TOPLEFT, width - valueWidth - ROW_PADDING, master and SUBTITLE_Y or 0)
    control.value:SetDimensions(valueWidth, master and SUBTITLE_HEIGHT or (detail and 34 or 38))
    control.value:SetHidden(valueWidth == 0)
    control.nameLabel:SetText(entry.name)
    control.nameLabel:SetColor((entry.locked and not WritMode() and muted or entry.quality and GetItemQualityColor(entry.quality) or ivory):UnpackRGBA())
    local subtitle = extracting and ExtractionSubtitle(entry) or entry.subtitle or ""
    control.subtitle:SetText(subtitle)
    control.subtitle:SetColor((entry.known == false and gold or muted):UnpackRGBA())
    control.value:SetText(value)
    control.value:SetColor(valueColor:UnpackRGBA())
end

local function CreateList(name, x, y, width, bottomMargin, detail)
    local list = wm:CreateControlFromVirtual(NAME .. name, view.root, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, view.root, TOPLEFT, x, y)
    list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, x, -bottomMargin)
    list:SetWidth(width)
    local contents = list:GetNamedChild("Contents")
    local rowHeight = detail and 35 or 41
    ZO_ScrollList_AddDataType(list, 1, "LFRuneCrafterListRow", rowHeight, function(control, data)
        SetupRow(control, data, detail, contents:GetWidth(), rowHeight)
    end)
    ZO_ScrollList_AddCommitOnHeightChange(list)
    return list
end

local function ExtractionPlan()
    local batch, total = SelectedBatch()
    local count = #batch == 1 and math.min(Quantity(), total) or total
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

local function ReloadPage()
    InvalidateCatalogue()
    EnsureCatalogue()
    RefreshList(false)
end

local function FinishAction(message)
    pendingAction = nil
    if stockControls then
        if WritMode() then ReloadPage() else RefreshDetail(false) end
        view.message:SetText(message)
    end
end

local function CanShowKeyboardStation()
    return not IsInGamepadPreferredMode() and (not CraftStoreFixed_Rune or CraftStoreFixed_Rune:IsHidden())
end

local function SuppressStationRuneVoices()
    -- Writ addons can start crafting before the deferred ShowAddon runs.
    return GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
        and not useDefaultUI and CanShowKeyboardStation()
end

local function PlayRuneNames(masterWrit, pBag, pSlot, eBag, eSlot, aBag, aSlot)
    -- The voice queue can outlast a whole batch of master writs.
    if masterWrit then
        runeNamePlayer:ForceStop()
        return
    end
    if not accountSettings.playRuneNameSounds then return end
    runeNamePlayer:PlaySound(GetRunestoneSoundInfo(pBag, pSlot))
    runeNamePlayer:PlaySound(GetRunestoneSoundInfo(eBag, eSlot))
    runeNamePlayer:PlaySound(GetRunestoneSoundInfo(aBag, aSlot))
end

-- Lazy Writ Crafter registers separate LibLazyCrafting requesters for these glyph queues.
local writGlyphRequesters = {
    DolgubonsLazyWritCreator = true,
    DolgubonsLazyWritCreatorMaster = true,
    DolgubonsLazyWritCreatorMultiplicator = true,
}

local function OnWritGlyphSubmitted(pBag, pSlot, eBag, eSlot, aBag, aSlot)
    if pendingAction and pendingAction.mode == "master" then return end
    if not accountSettings.playWritRuneNameSounds or not LibLazyCrafting
        or not SuppressStationRuneVoices() then return end
    local active, kind, requester = LibLazyCrafting:IsPerformingCraftProcess()
    if active and kind == "enchanting" and writGlyphRequesters[requester] then
        PlayRuneNames(requester == "DolgubonsLazyWritCreatorMaster", pBag, pSlot, eBag, eSlot, aBag, aSlot)
    end
end

local function BeginAction(batch)
    -- The stock results UI can take over before ESO reports that the craft started.
    ENCHANTING.potencySound, ENCHANTING.potencyLength = SOUNDS.NONE, 0
    ENCHANTING.essenceSound, ENCHANTING.essenceLength = SOUNDS.NONE, 0
    ENCHANTING.aspectSound, ENCHANTING.aspectLength = SOUNDS.NONE, 0

    local action = { mode = mode, batch = batch }
    pendingAction = action
    local daily = batch and mode == "daily" and batch.jobs[1]
    if daily then dailyRequest = daily end
    if batch then RefreshWrits(false) else RefreshDetail(false) end
    if batch and mode == "master" then
        local first, last = batch.finished + 1, batch.finished + batch.copies
        local progress = first == last and "glyph " .. first or "glyphs " .. first .. "–" .. last
        view.message:SetText("Crafting " .. progress .. " of " .. #batch.jobs .. "…")
    else
        view.message:SetText(mode == "extract" and "Extracting glyphs…" or "Crafting…")
    end
    zo_callLater(function()
        local timedOut = daily and dailyRequest == daily and not daily.succeeded
        if timedOut then dailyRequest = nil end
        if pendingAction == action then
            FinishAction("Check your inventory for the result.")
        elseif timedOut and stockControls and mode == "daily" then
            ReloadPage()
        end
    end, 15000)
end

local function CraftGlyph(recipe, count, batch)
    local pBag, pSlot, eBag, eSlot, aBag, aSlot = unpack(recipe.runeArguments)
    BeginAction(batch)
    PlayRuneNames(mode == "master", pBag, pSlot, eBag, eSlot, aBag, aSlot)
    CraftEnchantingItem(pBag, pSlot, eBag, eSlot, aBag, aSlot, count)
end

local function SubmitWrit(batch)
    local jobs = writPlan.jobs
    local row = jobs[1]
    if mode == "daily" then return CraftGlyph(row.recipe, row.count, batch) end

    -- Keep the individual writs for review and verification. Only combine
    -- the actual request, bounded by the current stacks and discovery limit.
    batch.current = row
    batch.active, batch.copies = {}, 0
    for i = 1, math.min(#jobs, row.recipe.maximum) do
        if jobs[i].product ~= row.product then break end
        batch.active[jobs[i].key] = true
        batch.copies = i
    end
    CraftGlyph(row.recipe, batch.copies, batch)
end

local function CraftWrits(automatic)
    local previous = writPlan.jobs
    ReloadPage()
    if writPlan.problem or writPlan.total == 0 or not writs.SameJobs(previous, writPlan.jobs) then
        ClearReview()
        RefreshDetail(false)
        view.message:SetText("Writs changed. Review the requirements.")
        return
    end
    if mode == "master" and not review then
        review = writPlan.jobs
        RefreshDetail(false)
        return
    end
    ClearReview()
    SubmitWrit({ jobs = writPlan.jobs, finished = 0, automatic = automatic })
end

-- Completion can precede the backpack update and the end of crafting
-- animations. Never resubmit while waiting for the expected result.
local function CheckWritResult(action, attempts)
    if pendingAction ~= action then return end
    if not stockControls or not CanShowKeyboardStation() or not ENCHANTING_SCENE:IsShowing()
        or GetCraftingInteractionType() ~= CRAFTING_TYPE_ENCHANTING then
        return FinishAction("Crafting stopped.")
    end
    local batch = action.batch
    local row = batch.current
    if not ZO_CraftingUtils_IsPerformingCraftProcess() then
        if mode == "daily" then
            local close, glyphPending
            if batch.automatic and settings.dailyAutomation == 3 then
                close, glyphPending = writs.DailyReady(batch.jobs[1])
            end
            -- The journal may still show the glyph after the animation
            -- ends. Give it up to one second to register the craft.
            if glyphPending and (action.journalChecks or 0) < 10 then
                action.journalChecks = (action.journalChecks or 0) + 1
                zo_callLater(function() CheckWritResult(action, attempts + 1) end, 100)
                return
            end
            FinishAction("Crafting finished.")
            if close then SCENE_MANAGER:ShowBaseScene() end
            return
        end
        InvalidateCatalogue()
        EnsureCatalogue()
        local made = byMode.master.made[row.product] or 0
        if made >= row.made + batch.copies then
            for key in pairs(batch.active) do writSelection[key] = nil end
            batch.finished = batch.finished + batch.copies
            if batch.finished == #batch.jobs then return FinishAction("Crafting finished.") end
            if batch.stop then return FinishAction("Stopped after " .. batch.finished .. " of " .. #batch.jobs .. ".") end
            RefreshWrits(false)
            if writPlan.problem or not writs.SameJobs(batch.jobs, writPlan.jobs, batch.finished) then
                return FinishAction("Writs or materials changed. Check your backpack.")
            end
            return SubmitWrit(batch)
        end
    end
    if attempts >= 100 then return FinishAction("Could not verify the glyph. Check your backpack.") end
    zo_callLater(function() CheckWritResult(action, attempts + 1) end, 100)
end

local function ReviewOrExtract()
    local plan, count = ExtractionPlan()
    if count == 0 then
        if review then
            review = nil
            RefreshDetail(false)
            view.message:SetText("Inventory changed. Select glyphs to extract.")
        end
        return
    end
    if #plan > MAX_ITEM_SLOTS_PER_DECONSTRUCTION or count > MAX_ITERATIONS_PER_DECONSTRUCTION then
        review = nil
        RefreshDetail(false)
        view.message:SetText("This batch exceeds ESO’s extraction limit. Select fewer glyphs.")
        return
    end
    if not (review and SameExtraction(review, plan)) then
        local changed = review ~= nil
        review = plan
        RefreshDetail(false)
        view.message:SetText(changed and "Inventory changed. Review the updated selection." or "")
        return
    end

    review = nil
    PrepareDeconstructMessage()
    for _, item in ipairs(plan) do
        local location = item.location
        if not AddItemToDeconstructMessage(location.bag, location.slot, item.quantity) then
            -- Discard the whole message if ESO rejects any of the selected stacks.
            PrepareDeconstructMessage()
            RefreshDetail(false)
            view.message:SetText("ESO rejected a selected stack. Review the selection and try again.")
            return
        end
    end
    BeginAction()
    if not SendDeconstructMessage() and pendingAction then
        FinishAction("ESO rejected the extraction request.")
    end
end

local function PerformAction()
    if pendingAction and pendingAction.batch and mode == "master" then
        pendingAction.batch.stop = true
        view.message:SetText("Stopping after the current step…")
        RefreshActionButton()
        return
    end
    if not stockControls or pendingAction or GetCraftingInteractionType() ~= CRAFTING_TYPE_ENCHANTING then
        return
    end
    if ZO_CraftingUtils_IsPerformingCraftProcess() then
        RefreshActionButton()
        view.message:SetText("Wait for the current crafting operation to finish.")
        return
    end
    if WritMode() then return CraftWrits() end
    if mode == "extract" then
        byMode.extract = catalogue.ExtractionGlyphs()
        RefreshList(false)
        ReviewOrExtract()
        return
    end

    local previous, count = selected[mode], math.min(Quantity(), limit)
    if not previous or not previous.key or count <= 0 then
        return
    end

    -- Resolve just this recipe again. A mark or skill can change between
    -- drawing the button and receiving the click, even without an inventory event.
    local entry
    if mode == "furniture" then
        entry = catalogue.FurnitureRecipe(previous.recipeList, previous.recipeIndex)
        if entry and entry.key ~= previous.key then
            entry = nil
        end
    else
        local picks, wanted = {}, {}
        for i, material in ipairs(previous.materials) do
            picks[i] = material.id
            wanted[material.id] = true
        end
        local inventory = catalogue.ScanRunes(wanted)
        local _, byId = catalogue.Runes(inventory, wanted)
        entry = catalogue.RuneCombination(picks, byId, inventory)
    end
    if not entry or count > entry.maximum then
        InvalidateCatalogue()
        EnsureCatalogue()
        RefreshList(false)
        view.message:SetText("Crafting availability changed. Check the selected recipe and quantity.")
        return
    end
    if mode == "furniture" then
        BeginAction()
        CraftProvisionerItem(entry.recipeList, entry.recipeIndex, count)
    else
        CraftGlyph(entry, count)
    end
end

local function HideStockFragments()
    for _, fragment in ipairs({ ENCHANTING_FRAGMENT, RIGHT_PANEL_BG_FRAGMENT }) do
        if ENCHANTING_SCENE:HasFragment(fragment) then
            removedFragments[fragment] = true
            ENCHANTING_SCENE:RemoveFragment(fragment)
        end
    end
    -- ESO embeds the provisioner temporarily when the stock recipe tab is selected.
    if ENCHANTING_SCENE:HasFragment(PROVISIONER_FRAGMENT) then
        ENCHANTING_SCENE:RemoveTemporaryFragment(PROVISIONER_FRAGMENT)
        removedRecipePanel = not ENCHANTING_SCENE:HasFragment(PROVISIONER_FRAGMENT)
    end
end

local function RestoreStockFragments(whileAtStation)
    for fragment in pairs(removedFragments) do
        removedFragments[fragment] = nil
        ENCHANTING_SCENE:AddFragment(fragment)
    end
    if whileAtStation and removedRecipePanel then
        ENCHANTING_SCENE:AddTemporaryFragment(PROVISIONER_FRAGMENT)
    end
    removedRecipePanel = false
end

local function ScheduleRefresh()
    if not stockControls or refreshPending then
        return
    end
    local session = stockControls
    refreshPending = true
    zo_callLater(function()
        if stockControls == session then
            refreshPending = false
            if pendingAction and pendingAction.batch then return end
            ReloadPage()
            if mode == "extract" and review and not SameExtraction(review, ExtractionPlan()) then
                ClearReview()
                RefreshDetail(false)
                view.message:SetText("Inventory changed. Review the updated selection.")
            end
        end
    end, 100)
end

local inventoryBags = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }

local function WatchInventory(enable)
    -- Bag filters on the same event need separate registration namespaces.
    for _, bag in ipairs(inventoryBags) do
        local namespace = NAME .. "Bag" .. bag
        if enable then
            EVENT_MANAGER:RegisterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, ScheduleRefresh)
            EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bag)
        else
            EVENT_MANAGER:UnregisterForEvent(namespace, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        end
    end
    for _, event in ipairs({ EVENT_INVENTORY_FULL_UPDATE, EVENT_INVENTORY_SLOT_LOCKED, EVENT_INVENTORY_SLOT_UNLOCKED }) do
        if enable then
            EVENT_MANAGER:RegisterForEvent(NAME, event, ScheduleRefresh)
        else
            EVENT_MANAGER:UnregisterForEvent(NAME, event)
        end
    end
end

local function RestoreStock(whileAtStation)
    useDefaultUI = whileAtStation
    runeNamePlayer:ForceStop()
    view.root:SetHidden(true)
    view.returnButton:SetHidden(not whileAtStation)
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
    view.search:LoseFocus()
    view.quantity:LoseFocus()
    ClearTooltip(ItemTooltip)
    ClearReview()
    if pendingAction and pendingAction.batch then pendingAction = nil end
    writSelection, writPlan = {}, nil
    checked = {}
    runePicks = {}
    SetButton(view.runeSlots[runeSlot], false)
    runeSlot = 1
    SetButton(view.runeSlots[runeSlot], true)
    WriteQuantity(1)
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

local function SaveWindowPosition(root, position)
    local x, y = root:GetCenter()
    local centerX, centerY = GuiRoot:GetCenter()
    position.x, position.y = x - centerX, y - centerY
end

local function MakeDraggable(root, header)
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
end

local function ShowAddon(enteringStation)
    if stockControls or not ENCHANTING_SCENE:IsShowing() then
        return
    end
    if IsInGamepadPreferredMode() or GetCraftingInteractionType() ~= CRAFTING_TYPE_ENCHANTING then
        RestoreStockFragments(true)
        return
    end
    if CraftStoreFixed_Rune and not CraftStoreFixed_Rune:IsHidden() then
        RestoreStockFragments(true)
        d("LFRuneCrafter: Turn off ‘Use CraftStoreRune’ in CraftStore’s settings to open LFRuneCrafter.")
        return
    end
    HideStockFragments()
    local controls, keybinds = {}, {}
    for _, system in ipairs({ ENCHANTING, PROVISIONER }) do
        local control, group = system.control, system.keybindStripDescriptor
        if not control:IsHidden() then
            controls[#controls + 1] = control
        end
        if group and KEYBIND_STRIP:HasKeybindButtonGroup(group) then
            keybinds[#keybinds + 1] = group
        end
    end
    furniture = nil
    InvalidateCatalogue()
    FitWindowToScreen()
    local level = settings.dailyAutomation
    local automate = enteringStation and level >= 1
    if automate and writs.HasPendingDaily() then
        ChangeMode("daily")
    elseif automate and mode == "daily" then
        ChangeMode("glyphs")
    else
        ChangeMode(mode)
    end
    for _, control in ipairs(controls) do
        control:SetHidden(true)
    end
    for _, group in ipairs(keybinds) do
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
    end
    stockControls, stockKeybinds = controls, keybinds
    useDefaultUI = false
    WatchInventory(true)
    view.returnButton:SetHidden(true)
    view.root:SetHidden(false)
    -- Only submit on station entry. Refreshes and UI switches must never
    -- retry a blocked craft or resume a stopped one.
    if automate and mode == "daily" and level >= 2 and limit > 0
        and not pendingAction and not ZO_CraftingUtils_IsPerformingCraftProcess() then
        CraftWrits(true)
    end
end

local function CreateFilters(root)
    view.glyphFilters = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 173, FILTER_WIDTH, 71)
    for index, glyph in ipairs(catalogue.types) do
        view.types[glyph.id] = Button(view.glyphFilters, (index - 1) * FILTER_BUTTON_STEP, 0, FILTER_BUTTON_WIDTH, 31, glyph.label, function()
            SetButton(view.types[glyphType], false)
            glyphType = glyph.id
            SetButton(view.types[glyphType], true)
            ClearReview()
            RefreshList(true)
        end, glyph.icon)
    end
    SetButton(view.types[glyphType], true)
    local levels, qualities = {}, {}
    for index, level in ipairs(catalogue.levels) do
        levels[index] = level[1]
    end
    local qualityCount = #catalogue.qualities
    for index = qualityCount, 1, -1 do
        local quality = catalogue.qualities[index][1]
        qualities[#qualities + 1] = GetItemQualityColor(quality):Colorize(GetString("SI_ITEMQUALITY", quality))
    end
    Label(view.glyphFilters, 0, 41, 48, 28, "Level"):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    Label(view.glyphFilters, 230, 41, 62, 28, "Quality"):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    Dropdown(view.glyphFilters, "Level", 54, 41, 158, levels, settings.level, function(index)
        settings.level = index
        byMode.glyphs = nil
        EnsureCatalogue()
        ClearReview()
        RefreshList(true)
    end)
    Dropdown(view.glyphFilters, "Quality", 298, 41, FILTER_WIDTH - 298, qualities, qualityCount + 1 - settings.quality, function(index)
        settings.quality = qualityCount + 1 - index
        byMode.glyphs = nil
        EnsureCatalogue()
        ClearReview()
        RefreshList(true)
    end)

    view.runeFilters = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 173, FILTER_WIDTH, 71)
    for slot, label in ipairs(catalogue.runeLabels) do
        view.runeSlots[slot] = Button(view.runeFilters, (slot - 1) * 150, 0, 142, 31, label, function()
            ClearReview()
            SelectRuneSlot(slot)
        end)
    end
    SetButton(view.runeSlots[runeSlot], true)
    Button(view.runeFilters, 0, 39, 163, 23, "Undiscovered only", function(button)
        undiscoveredOnly = not undiscoveredOnly
        SetButton(button, undiscoveredOnly)
        ClearReview()
        RefreshList(true)
    end)
    local function SelectRuneSort(order)
        local setting = runeSortOptions[runeSlot].setting
        if settings[setting] == order then return end
        settings[setting] = order
        byMode.runes = nil
        EnsureCatalogue()
        RefreshList(true)
    end
    view.runeSort = Place(wm:CreateControl(nil, view.runeFilters, CT_CONTROL), view.runeFilters, 195, 39, 211, 23)
    local sortLabel = Label(view.runeSort, 0, 0, 64, 23, "Sort by")
    sortLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.sortByTier = Button(view.runeSort, 70, 0, 74, 23, "", function()
        SelectRuneSort(runeSortOptions[runeSlot].default)
    end)
    -- Share one border pixel so the two choices have a single divider.
    view.sortByName = Button(view.runeSort, 143, 0, 68, 23, "Name", function()
        SelectRuneSort("name")
    end)

    view.craftFilters = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, GLYPH_OPTIONS_Y, FILTER_WIDTH, 23)
    local favouriteFilter = Button(view.craftFilters, 0, 0, 104, 23, "Favourites", function(button)
        favouritesOnly = not favouritesOnly
        SetButton(button, favouritesOnly)
        ClearReview()
        RefreshList(true)
    end)
    Button(view.craftFilters, 112, 0, 104, 23, "Craftable", function(button)
        availableOnly = not availableOnly
        SetButton(button, availableOnly)
        ClearReview()
        RefreshList(true)
    end)
    SetButton(favouriteFilter, false)
    view.extractFilters = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 171, FILTER_WIDTH, 23)
    Button(view.extractFilters, 0, 0, 155, 23, "Include crafted", function(button)
        includeCrafted = not includeCrafted
        SetButton(button, includeCrafted)
        ClearReview()
        RefreshList(true)
    end)
    local bankedFilter = Button(view.extractFilters, 163, 0, 126, 23, "Show banked", function(button)
        settings.showBankedGlyphs = not settings.showBankedGlyphs
        SetButton(button, settings.showBankedGlyphs)
        ClearReview()
        RefreshList(true)
    end)
    SetButton(bankedFilter, settings.showBankedGlyphs)
    view.selectVisible = Button(view.extractFilters, 297, 0, 127, 23, "Select visible", function()
        for _, entry in ipairs(visibleEntries) do
            if not entry.locked then
                checked[entry.key] = true
            end
        end
        ClearReview()
        RefreshList(false, true)
    end)
end

local function CreateDailyOptions(root)
    view.dailyOptions = {}
    local function Update()
        for i, box in ipairs(view.dailyOptions) do
            ZO_CheckButton_SetCheckState(box, settings.dailyAutomation >= i)
            ZO_CheckButton_SetEnableState(box, settings.dailyAutomation >= i - 1)
        end
    end
    for i, text in ipairs(dailyOptions) do
        local box = wm:CreateControlFromVirtual(NAME .. "DailyOption" .. i, root, "ZO_CheckButton")
        box:SetDimensions(20, 20)
        box:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 24 + (i - 1) * 20,
            -LIST_BOTTOM_MARGIN - (#dailyOptions - i) * DAILY_ROW_HEIGHT)
        ZO_CheckButton_SetLabelText(box, text)
        ZO_CheckButton_SetToggleFunction(box, function(_, checked)
            if not stockControls or mode ~= "daily" then return end
            settings.dailyAutomation = checked and i or i - 1
            Update()
        end)
        view.dailyOptions[i] = box
    end
    Update()
end

local function CreateWritTools(root)
    view.writTools = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 134, LIST_WIDTH, 30)
    local function UpdateWrits(selection, byName)
        if pendingAction then return end
        writSelection, sortWritsByName = selection, byName
        ClearReview()
        RefreshWrits(true)
    end
    view.selectWrits = Button(view.writTools, 0, 0, 116, 30, "Select visible", function()
        UpdateWrits(writPlan.available, sortWritsByName)
    end)
    view.clearWrits = Button(view.writTools, 122, 0, 116, 30, "Clear selection", function()
        UpdateWrits({}, sortWritsByName)
    end)
    Label(view.writTools, 245, 0, 64, 30, "Sort by"):SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.writQuality = Button(view.writTools, 315, 0, 74, 30, "Quality", function()
        UpdateWrits(writSelection, false)
    end)
    view.writName = Button(view.writTools, 388, 0, 68, 30, "Name", function()
        UpdateWrits(writSelection, true)
    end)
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
    view = { root = root, tabs = {}, types = {}, runeSlots = {} }
    FitWindowToScreen()
    root:SetHandler("OnMoveStop", function() SaveWindowPosition(root, settings.position) end)
    root:SetHandler("OnResizeStop", function()
        settings.height = root:GetDesiredHeight()
        SaveWindowPosition(root, settings.position)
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
    MakeDraggable(root, header)
    Label(header, 24, 12, 300, 22, "LFRuneCrafter", "ZoFontGameSmall", gold)
    Label(header, 24, 34, 300, 38, "Enchanting", "ZoFontWinH2")
    view.returnButton = Button(ENCHANTING.control, 0, 0, 158, 32, "Use LFRuneCrafter", function() ShowAddon() end)
    view.returnButton:ClearAnchors()
    view.returnButton:SetAnchor(RIGHT, ENCHANTING.modeBarLabel, LEFT, -16, 0)
    view.returnButton:SetHidden(true)
    Button(root, 827, 26, 149, 32, "Use default UI", function()
        RestoreStock(true)
    end)
    local tabs = {
        { "glyphs", "Glyphs", "EsoUI/Art/Crafting/smithing_tabIcon_creation_up.dds" },
        { "runes", "Runes", "EsoUI/Art/Crafting/enchantment_tabicon_aspect_up.dds" },
        { "extract", "Extract", "EsoUI/Art/Crafting/enchantment_tabIcon_deconstruction_up.dds" },
        { "furniture", "Furniture", "EsoUI/Art/Crafting/provisioner_indexIcon_furnishings_up.dds" },
        { "daily", "Daily writs", "EsoUI/Art/Inventory/inventory_tabIcon_quest_up.dds", 116 },
        { "master", "Master writs", "EsoUI/Art/TradingHouse/Tradinghouse_Master_Writ_Up.dds", 138 },
    }
    local tabX = 24
    for _, info in ipairs(tabs) do
        local width = info[4] or FILTER_BUTTON_WIDTH
        view.tabs[info[1]] = Button(root, tabX, 81, width, 32, info[2], function()
            ChangeMode(info[1])
        end, info[3])
        view.tabs[info[1]].texturePath = info[3]
        tabX = tabX + width + 6
    end

    local searchBG, search = Edit(root, 24, 136, FILTER_WIDTH, "Search glyphs or runes", true)
    view.searchBG, view.search = searchBG, search
    search:SetMaxInputChars(100)
    search:SetHandler("OnTextChanged", function()
        if not view.changingMode then
            ClearReview()
            RefreshList(true)
        end
    end)

    CreateFilters(root)
    CreateWritTools(root)
    CreateDailyOptions(root)
    view.list = CreateList("Items", 24, GLYPH_LIST_Y, LIST_WIDTH, LIST_BOTTOM_MARGIN, false)
    local headerWidth = view.list:GetNamedChild("Contents"):GetWidth() - ROW_PADDING - 2
    view.listHeader = Label(root, 0, 0, headerWidth, 18, "Glyph", "ZoFontGameSmall", muted)
    view.listCount = Label(view.listHeader, headerWidth - 100, 0, 100, 18, "Can craft", "ZoFontGameSmall", muted)
    view.listCount:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.empty = Label(view.list, 4, 4, LIST_WIDTH - 16, 32, "No matches.", nil, muted)

    view.titleIcon = Icon(root, 526, 144, 38)
    view.title = Label(root, 575, 133, 328, 58, "", "ZoFontWinH3")
    view.title:SetMaxLineCount(2)
    view.title:SetMouseEnabled(true)
    view.title:SetHandler("OnMouseEnter", function(control) ShowTooltip(control, view.titleLink) end)
    view.title:SetHandler("OnMouseExit", function() ClearTooltip(ItemTooltip) end)
    view.title:SetHandler("OnMouseUp", function(_, button, inside)
        if inside and button == MOUSE_BUTTON_INDEX_RIGHT and view.titleLink then
            ZO_LinkHandler_InsertLink(view.titleLink)
        end
    end)
    view.subtitle = Label(root, 526, 196, 440, 26, "", "ZoFontGame", muted)
    view.effect = Label(root, 526, 225, 442, 54, "", "ZoFontGame", ivory)
    view.effect:SetMaxLineCount(3)
    view.favourite = Button(root, 925, 147, 44, 32, "☆", function()
        local entry = selected[mode]
        settings.favourites[entry.key] = not settings.favourites[entry.key] or nil
        ClearReview()
        RefreshList(false)
    end, nil, "Add to favourites")
    view.clearRunes = Button(root, 913, 147, 56, 32, "Clear", function()
        runePicks = {}
        WriteQuantity(1)
        ClearReview()
        SelectRuneSlot(1)
    end)
    view.detailHeading = Label(root, 526, 287, 440, 23, "", "ZoFontGameSmall", gold)
    view.detailList = CreateList("Details", 526, 314, DETAIL_WIDTH, FOOTER_HEIGHT + FOOTER_BOTTOM_MARGIN + 2, true)
    local right = view.detailList:GetNamedChild("Contents"):GetWidth() - ROW_PADDING
    view.countHeading = Label(view.detailHeading, right - COUNT_WIDTH, 0, COUNT_WIDTH, 23,
        "needed / available", "ZoFontGameSmall", gold)
    view.countHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local footer = wm:CreateControl(nil, root, CT_CONTROL)
    footer:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 526, -FOOTER_BOTTOM_MARGIN)
    footer:SetDimensions(443, FOOTER_HEIGHT)
    view.status = Label(footer, 0, 0, 440, 37, "", "ZoFontGameSmall", muted)
    view.status:SetMaxLineCount(2)
    view.quantityLabel = Label(footer, 0, 49, 68, 30, "Quantity", "ZoFontGameSmall", muted)
    view.quantityBG, view.quantity = Edit(footer, 67, 49, 53, "1")
    view.quantity:SetTextType(TEXT_TYPE_NUMERIC)
    view.quantity:SetMaxInputChars(5)
    view.quantity:SetHandler("OnTextChanged", function()
        if not view.settingQuantity and stockControls then
            ClearReview()
            RefreshDetail(false)
        end
    end)
    view.quantity:SetHandler("OnFocusLost", function()
        WriteQuantity(math.min(Quantity(), math.max(1, limit)))
    end)
    view.max = Button(footer, 125, 49, 57, 30, "Max", function()
        ClearReview()
        WriteQuantity(limit)
        RefreshDetail(false)
    end)
    view.cancel = Button(footer, 189, 49, 67, 30, "Cancel", function()
        ClearReview()
        RefreshDetail(false)
    end)
    view.action = Button(footer, 264, 49, 179, 30, "Craft", PerformAction)
    view.message = Label(footer, 0, 89, 442, 30, "", "ZoFontGameSmall", gold)
    WriteQuantity(1)
end

local DEFAULT_MARK_COMPLETED = true
local function RegisterSettings()
    local applyMarkers = writs.InitializeInventoryMarkers(settings)
    local menu = LibAddonMenu2
    if not menu then return end

    local panelName = NAME .. "Settings"
    menu:RegisterAddonPanel(panelName, {
        type = "panel", name = NAME, registerForDefaults = true, registerForRefresh = true,
    })
    menu:RegisterOptionControls(panelName, {
        {
            type = "checkbox",
            name = "Mark completed writs in inventory",
            tooltip = "Show a green tick on sealed enchanting writs when your backpack contains a matching glyph made by this character.",
            default = DEFAULT_MARK_COMPLETED,
            getFunc = function() return settings.markCompleted end,
            setFunc = function(value)
                settings.markCompleted = value
                applyMarkers()
            end,
        },
        {
            type = "checkbox",
            name = "Play rune name sounds",
            tooltip = "Speak rune names when crafting glyphs. Turn this off to mute rune names for all your characters, including Lazy Writ Crafter writs.",
            default = true,
            getFunc = function() return accountSettings.playRuneNameSounds end,
            setFunc = function(value)
                accountSettings.playRuneNameSounds = value
                if not value then runeNamePlayer:ForceStop() end
            end,
        },
        {
            type = "checkbox",
            name = "Play rune names for Lazy Writ Crafter",
            tooltip = "Also speak rune names for Lazy Writ Crafter daily writs. Master writs are always silent.",
            default = false,
            disabled = function() return not accountSettings.playRuneNameSounds end,
            getFunc = function() return accountSettings.playWritRuneNameSounds end,
            setFunc = function(value) accountSettings.playWritRuneNameSounds = value end,
        },
    })
end

local function IsFiniteNumber(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function LoadSettings()
    local defaults = {
        level = 1, quality = 4, favourites = {}, position = {},
        height = HEIGHT, showBankedGlyphs = true, markCompleted = DEFAULT_MARK_COMPLETED,
    }
    settings = ZO_SavedVars:NewCharacterIdSettings(NAME .. "SavedVariables", 1, nil, defaults)
    if not IsFiniteNumber(settings.height) or settings.height < HEIGHT then
        settings.height = HEIGHT
    end
    if type(settings.position) ~= "table" then settings.position = {} end
    for _, axis in ipairs({ "x", "y" }) do
        if not IsFiniteNumber(settings.position[axis]) then
            settings.position[axis] = nil
        end
    end
    if type(settings.favourites) ~= "table" then
        settings.favourites = {}
    end
    for key, value in pairs(settings.favourites) do
        if type(key) ~= "string" or value ~= true then
            settings.favourites[key] = nil
        end
    end
    if type(settings.showBankedGlyphs) ~= "boolean" then
        settings.showBankedGlyphs = defaults.showBankedGlyphs
    end
    if type(settings.markCompleted) ~= "boolean" then
        settings.markCompleted = defaults.markCompleted
    end
    local level = settings.dailyAutomation
    if not IsFiniteNumber(level) or level < 0 or level > #dailyOptions or level % 1 ~= 0 then
        settings.dailyAutomation = 0
    end
    if not catalogue.levels[settings.level] then
        settings.level = defaults.level
    end
    if not catalogue.qualities[settings.quality] then
        settings.quality = defaults.quality
    end
    for _, option in pairs(runeSortOptions) do
        if settings[option.setting] ~= "name" and settings[option.setting] ~= option.default then
            settings[option.setting] = option.default
        end
    end
    accountSettings = ZO_SavedVars:NewAccountWide(NAME .. "SavedVariables", 1, nil, {})
    if accountSettings.playRuneNameSounds == nil then
        -- The first character to load carries their preference into the shared setting.
        accountSettings.playRuneNameSounds = settings.playRuneNameSounds ~= false
    elseif type(accountSettings.playRuneNameSounds) ~= "boolean" then
        accountSettings.playRuneNameSounds = true
    end
    settings.playRuneNameSounds = nil
    if type(accountSettings.playWritRuneNameSounds) ~= "boolean" then
        accountSettings.playWritRuneNameSounds = false
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    LoadSettings()
    runeNamePlayer = ZO_QueuedSoundPlayer:New()
    ZO_PreHook(CRAFTING_RESULTS.enchantSoundPlayer, "PlaySound", SuppressStationRuneVoices)
    SecurePostHook("CraftEnchantingItem", OnWritGlyphSubmitted)
    RegisterSettings()
    CreateView()
    ENCHANTING_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING and CanShowKeyboardStation() then
            -- ESO refreshes the scene's fragments after the showing callbacks return.
            HideStockFragments()
        elseif newState == SCENE_SHOWN then
            zo_callLater(function()
                if not useDefaultUI then ShowAddon(true) end
            end, 0)
        elseif newState == SCENE_HIDING then
            RestoreStock(false)
        elseif newState == SCENE_HIDDEN then
            RestoreStockFragments(false)
        end
    end)
    SLASH_COMMANDS["/lfrunecrafter"] = function()
        if stockControls then
            RestoreStock(true)
        elseif ENCHANTING_SCENE:IsShowing() then
            ShowAddon()
        else
            d("LFRuneCrafter: Open an enchanting station in keyboard mode.")
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, FitWindowToScreen)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RECIPE_LEARNED, function()
        furniture, byMode.furniture = nil, nil
        if mode == "furniture" then
            ScheduleRefresh()
        end
    end)
    local function QuestChanged(_, index)
        if dailyRequest and index == dailyRequest.questIndex then UpdateDailyRequest() end
        if mode == "daily" then ScheduleRefresh() end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_CONDITION_COUNTER_CHANGED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_ADVANCED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_ADDED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_REMOVED, function(_, _, index)
        if dailyRequest and index == dailyRequest.questIndex then dailyRequest = nil end
        if mode == "daily" then ScheduleRefresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_STARTED, OnCraftingStateChanged)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", OnCraftingStateChanged)
    CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", function()
        -- Let ESO and any queued craft update the busy state before enabling the button.
        if stockControls then
            zo_callLater(OnCraftingStateChanged, 0)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function(_, skill)
        if dailyRequest and not dailyRequest.succeeded and skill == CRAFTING_TYPE_ENCHANTING then
            dailyRequest.succeeded = true
            UpdateDailyRequest()
        end
        if pendingAction and pendingAction.batch then
            local action = pendingAction
            if skill ~= CRAFTING_TYPE_ENCHANTING then return FinishAction("Another craft started.") end
            if not action.completed then
                action.completed = true
                zo_callLater(function() CheckWritResult(action, 0) end, 100)
            end
            return
        end
        if pendingAction and (skill == CRAFTING_TYPE_ENCHANTING
            or (pendingAction.mode == "furniture" and skill == CRAFTING_TYPE_PROVISIONING)) then
            FinishAction(pendingAction.mode == "extract" and "Extraction finished." or "Crafting finished.")
        end
        ScheduleRefresh()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, result)
        if dailyRequest and not dailyRequest.succeeded then dailyRequest = nil end
        if pendingAction then
            FinishAction(GetString("SI_TRADESKILLRESULT", result))
        end
        ScheduleRefresh()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_NON_COMBAT_BONUS_CHANGED, function()
        if mode ~= "extract" then
            ScheduleRefresh()
        end
    end)
end)
