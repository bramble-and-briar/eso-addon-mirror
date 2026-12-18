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
local UI = LibLFCrafting.UI
local protection = LibLFCrafting.FCOIS and LibLFCrafting.FCOIS(NAME)
local Place, Label, Panel, Icon = UI.Place, UI.Label, UI.Panel, UI.Icon
local Button, SetButton = UI.Button, UI.SetButton
local gold, ivory, muted, warning = UI.gold, UI.ivory, UI.muted, UI.warning
local active, idle = UI.active, UI.idle
local HEIGHT = 640
local FAVOURITE_TEXTURE = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local emptyRuneIcons = {
    "EsoUI/Art/Crafting/enchantment_tabIcon_potency_up.dds",
    "EsoUI/Art/Crafting/enchantment_tabIcon_essence_up.dds",
    "EsoUI/Art/Crafting/enchantment_tabIcon_aspect_up.dds",
}
local LIST_WIDTH, DETAIL_WIDTH = 458, 430
local FILTER_BUTTON_WIDTH, FILTER_BUTTON_STEP = 106, 112
local FILTER_WIDTH = 3 * FILTER_BUTTON_STEP + FILTER_BUTTON_WIDTH
local GLYPH_OPTIONS_Y, GLYPH_LIST_Y = 250, 299
local SUBTITLE_TOP, EFFECT_TOP, EFFECT_MIN_HEIGHT = 196, 225, 54
local LIST_BOTTOM_MARGIN = 20
local dailyOptions
local FOOTER_HEIGHT, FOOTER_BOTTOM_MARGIN = 119, 18
local ROW_PADDING, COLUMN_GAP = 8, 8
local COUNT_WIDTH = 156
local SUBTITLE_Y, SUBTITLE_HEIGHT = 20, 14
local transparent = { 0, 0, 0, 0 }

local view, settings, accountSettings
local mode, glyphType = "glyphs", 0
local selected, visibleEntries = {}, {}
local byMode, runes = {}
local runeSlot, runePicks, runesById = 1, {}, {}
local undiscoveredOnly = {}
local runeSortOptions = {
    [1] = { setting = "potencySort", default = "level", label = "Level" },
    [3] = { setting = "aspectSort", default = "quality", label = "Quality" },
}
local limit, refreshPending = 0, false
local review, pendingAction
local dailyRequests = LibLFCrafting.Crafting.Requests(writs.channel)
local writPlan, writSelection, sortWritsByName = nil, {}, false
local favouritesOnly, availableOnly = false, false
local stockControls, stockKeybinds
local useDefaultUI = false
local runeNamePlayer
local removedFragments = {}
local removedRecipePanel = false

local function WritMode()
    return mode == "daily" or mode == "master"
end

local function RefreshActionButton()
    if mode == "extract" then return view.extraction:UpdateAction() end
    if mode == "furniture" then return view.furniture:UpdateAction() end
    local batch = pendingAction and pendingAction.batch
    if batch and batch.sequence then
        return batch.sequence:Draw(view.action, view.message)
    end
    if batch and mode == "master" then
        UI.StopButton(view.action, pendingAction.request:IsStopped())
        return
    end
    if pendingAction then return UI.Working(view.action) end
    local idle = not ZO_CraftingUtils_IsPerformingCraftProcess()
    SetButton(view.action, true, limit > 0 and idle)
end

local function OnCraftingStateChanged()
    if stockControls then
        RefreshActionButton()
    end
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
        -- All filters use this popup instead of ESO's shared keyboard popup.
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

local function GlyphSignature(entry, count)
    if not entry or not entry.key then return end
    local parts = { count }
    for _, rune in ipairs(entry.materials) do
        parts[#parts + 1] = rune.id
        parts[#parts + 1] = rune.available
    end
    return table.concat(parts, ":")
end

-- Let long enchantments take space from the top of the materials list.
-- Keep the footer fixed and preserve the compact layout on the writ tabs.
local function LayoutDetails()
    -- A completed rune combination frees up the space used by the prompt.
    local effectTop = mode == "runes" and view.subtitle:GetText() == "" and SUBTITLE_TOP or EFFECT_TOP
    if view.effectTop ~= effectTop then
        view.effectTop = effectTop
        view.effect:ClearAnchors()
        view.effect:SetAnchor(TOPLEFT, view.content, TOPLEFT, 526, effectTop)
    end

    local detailTop
    if WritMode() then
        view.effect:SetHeight(EFFECT_MIN_HEIGHT)
        detailTop = mode == "daily" and 254 or 293
    else
        -- Measure at the label's fixed width without the previous height limit.
        view.effect:SetHeight(0)
        local height = math.max(EFFECT_MIN_HEIGHT, math.ceil(view.effect:GetTextHeight()))
        view.effect:SetHeight(height)
        detailTop = math.max(EFFECT_TOP + EFFECT_MIN_HEIGHT, effectTop + height) + 8 + 27
    end

    if view.detailTop == detailTop then return end
    view.detailTop = detailTop
    view.detailHeading:ClearAnchors()
    view.detailHeading:SetAnchor(TOPLEFT, view.root, TOPLEFT, 526, detailTop - 27)
    view.detailList:ClearAnchors()
    view.detailList:SetAnchor(TOPLEFT, view.root, TOPLEFT, 526, detailTop)
    view.detailList:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 526, -FOOTER_HEIGHT - FOOTER_BOTTOM_MARGIN - 2)
end

local function RefreshDetail(resetScroll)
    local entry = selected[mode]
    local choosingRunes = mode == "runes"
    local requestedQuantity = Quantity()
    local rows, quantity, showQuantity = {}, requestedQuantity, true
    local showCounts = false
    local title, subtitle, description, rowHeading, status
    local titleIcon, itemLink, quality
    if not WritMode() and review and (not entry or quantity > entry.maximum
        or review ~= GlyphSignature(entry, quantity)) then ClearReview() end
    if WritMode() then
        local plan = writPlan
        title, subtitle, status = plan.title, plan.subtitle, plan.problem or plan.hint
        if title ~= "" then titleIcon = view.tabs[mode].texturePath end
        rows, showQuantity = plan.materials, false
        showCounts = #rows > 0
        limit = plan.problem and 0 or plan.total
        rowHeading = plan.total > 0 and "Materials for " .. plan.total or ""
        if mode == "master" then
            description = "Backpack slots · " .. plan.free .. " free · " .. plan.total .. " needed"
        end
        UI.SetActionText(view.action, review and plan.confirm or plan.action, not plan.complete)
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
                runeSlot = choosingRunes and i or nil, known = material.known,
            }
            if material.placeholder then
                row.icon, row.placeholder = emptyRuneIcons[i], true
            else
                showCounts = true
                local needed = quantity * material.needed
                row.needed, row.available = needed, material.available
                row.short = material.available < needed
                row.subtitle = choosingRunes and (role .. " · " .. material.discoveryText) or role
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
        UI.SetActionText(view.action, UI.CraftLabel(review, limit > 0 and quantity or 0, "glyph"), true)
    else
        title, limit, showQuantity = "No item selected", 0, false
        UI.SetActionText(view.action, "Craft", true)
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
    LayoutDetails()
    view.detailHeading:SetText(rowHeading or "")
    view.countHeading:SetHidden(not showCounts)
    ListData(view.detailList, rows, resetScroll)
    local favouritable = not choosingRunes and entry ~= nil
    view.favourite:SetHidden(not favouritable)
    view.clearRunes:SetHidden(not choosingRunes)
    if choosingRunes then
        SetButton(view.clearRunes, false, next(runePicks) ~= nil)
    end
    if favouritable then
        local isFavourite = settings.favourites[entry.key] == true
        view.favourite.icon:SetDesaturation(isFavourite and 0 or 1)
        view.favourite.icon:SetAlpha(isFavourite and 1 or 0.55)
        view.favourite.tooltipText = isFavourite and "Remove from favorites" or "Add to favorites"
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
    view.confirmation(review)
    view.status:SetText(status or "")
    local blocked = WritMode() and writPlan.problem or (limit == 0 and entry)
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

local function DailyStationStatus()
    if not stockControls or mode ~= "daily" or not writPlan then return end
    if pendingAction and pendingAction.mode == "daily" then return true, false end
    for _, material in ipairs(writPlan.materials) do
        if material.short then return false, true end
    end
end

local function RefreshWrits(resetScroll)
    visibleEntries = byMode[mode]
    writPlan = writs.Plan(mode, visibleEntries, writSelection, sortWritsByName)
    if mode == "master" then
        writSelection = writPlan.selected
        view.selectWrits.label:SetText("Select all (" .. writPlan.selectable .. ")")
        SetButton(view.selectWrits, false, writPlan.total < writPlan.selectable and not pendingAction)
        SetButton(view.clearWrits, false, writPlan.total > 0 and not pendingAction)
        SetButton(view.writQuality, not sortWritsByName, not pendingAction)
        SetButton(view.writName, sortWritsByName, not pendingAction)
    else
        view.empty:SetText(writPlan.empty or "")
        LibLFCrafting.Tracker.Refresh(CRAFTING_TYPE_ENCHANTING)
    end
    if review and (writPlan.problem or not writs.SameJobs(review, writPlan.jobs)) then
        ClearReview()
        view.message:SetText("Inventory changed. Review the updated selection.")
    end
    ListData(view.list, visibleEntries, resetScroll)
    view.empty:SetHidden(#visibleEntries > 0)
    RefreshDetail(resetScroll)
end

local function RefreshList(resetScroll)
    if mode == "extract" then return view.extraction:Refresh() end
    if mode == "furniture" then return view.furniture:Refresh() end
    if WritMode() then return RefreshWrits(resetScroll) end
    local previous = selected[mode]
    local entryKey = previous and previous.key
    local query = zo_strlower(view.search:GetText())
    local choosingRunes = mode == "runes"
    local hideKnown = undiscoveredOnly[runeSlot] == true
    local newSelection
    local filterType = mode == "glyphs" and glyphType or 0
    visibleEntries = {}
    local entries = choosingRunes and byMode.runes[runeSlot] or byMode[mode]
    for _, entry in ipairs(entries or {}) do
        local typeMatches = filterType == 0 or entry.type == filterType
        local filterMatches
        if choosingRunes then
            filterMatches = not hideKnown or not entry.known
        else
            filterMatches = (not favouritesOnly or settings.favourites[entry.key])
                and (not availableOnly or entry.maximum > 0)
        end
        if typeMatches and filterMatches and MatchesSearch(entry, query) then
            visibleEntries[#visibleEntries + 1] = entry
            if entry.key == entryKey or (previous and previous.glyphId and entry.glyphId == previous.glyphId) then
                newSelection = entry
            end
        end
    end
    if choosingRunes then
        SetButton(view.discoveryFilter, hideKnown)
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
    RefreshDetail(resetScroll)
end

local function InvalidateCatalogue()
    byMode, runes = {}, nil
end

local function EnsureCatalogue()
    if WritMode() then
        runes = runes or catalogue.ScanRunes()
        if mode == "daily" then
            byMode.daily = writs.Daily(runes, dailyRequests)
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
    end
end

local function ChangeMode(nextMode)
    if pendingAction and pendingAction.batch then return end
    if mode == "extract" then view.extraction:Hide() end
    view.furniture:Hide()
    local leavingDaily = mode == "daily" and nextMode ~= "daily"
    mode = nextMode
    if leavingDaily then LibLFCrafting.Tracker.Refresh(CRAFTING_TYPE_ENCHANTING) end
    local glyphs, extracting, choosingRunes = mode == "glyphs", mode == "extract", mode == "runes"
    for name, tab in pairs(view.tabs) do
        SetButton(tab, name == mode)
    end
    local shared = extracting or mode == "furniture"
    view.content:SetHidden(shared)
    if shared then
        view.search:LoseFocus()
        view.quantity:LoseFocus()
        view.countHeading:SetHidden(true)
        view.favourite:SetHidden(true)
        ClearReview()
        if extracting then return view.extraction:Show() end
        return view.furniture:Show(CRAFTING_TYPE_ENCHANTING)
    end
    view.glyphFilters:SetHidden(not glyphs)
    view.runeFilters:SetHidden(not choosingRunes)
    view.searchBG:SetHidden(WritMode())
    if WritMode() then view.search:LoseFocus() end
    view.writTools:SetHidden(mode ~= "master")
    view.empty:SetText(mode == "master" and "No active quest or sealed enchanting writs." or "No matches.")
    view.craftFilters:SetHidden(choosingRunes or WritMode())
    view.craftFilters:ClearAnchors()
    view.craftFilters:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, glyphs and GLYPH_OPTIONS_Y or 171)
    local listTop = glyphs and GLYPH_LIST_Y or (choosingRunes and 262 or 220)
    if WritMode() then listTop = mode == "master" and 173 or 158 end
    view.list:ClearAnchors()
    view.list:SetAnchor(TOPLEFT, view.root, TOPLEFT, 24, listTop)
    local bottom = LIST_BOTTOM_MARGIN + dailyOptions:Show(mode == "daily")
    view.list:SetAnchor(BOTTOMLEFT, view.root, BOTTOMLEFT, 24, -bottom)
    view.listHeader:ClearAnchors()
    view.listHeader:SetAnchor(BOTTOMLEFT, view.list, TOPLEFT, 2, -5)
    view.listHeader:SetHidden(mode == "master")
    if mode == "daily" then
        view.listHeader:SetText("Requirement")
        view.listCount:SetText("Progress")
    elseif mode ~= "master" then
        view.listHeader:SetText(choosingRunes and "Rune" or "Glyph")
        view.listCount:SetText(choosingRunes and "Available" or "Can craft")
    end
    view.changingMode = true
    local searchText = {
        glyphs = "Search glyphs or runes", runes = "Search runes",
    }
    view.search:SetDefaultText(searchText[mode] or "")
    ClearReview()
    WriteQuantity(1)
    EnsureCatalogue()
    view.search:SetText("")
    view.changingMode = false
    RefreshList(true)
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

local function ShowTooltip(control, link, details)
    if link and link ~= "" then
        InitializeTooltip(ItemTooltip, control, TOPLEFT, 6, 0, TOPRIGHT)
        ItemTooltip:SetLink(link)
        LibLFCrafting.MasterWrits.AddDetails(details, warning)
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
            ShowTooltip(row, row.data.link or row.data.preview, row.data.details)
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
            control.star = Icon(control, 44, 2, 18, FAVOURITE_TEXTURE)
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
                        LibLFCrafting.MasterWrits.Toggle(current, writSelection)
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
                    RefreshList(false)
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

    local choosingRunes = not detail and mode == "runes"
    local master = not detail and mode == "master"
    local value, valueWidth = entry.value or "", 84
    local valueColour = (entry.short or entry.requirement) and warning or entry.ready and gold or muted
    if detail then
        -- A recycled slot can switch between a single prompt and a two-line item.
        control.icon:SetAlpha(entry.placeholder and 0.55 or 1)
        control.nameLabel:SetHeight(entry.placeholder and height - 1 or 22)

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
    elseif choosingRunes then
        value = tostring(entry.available)
    elseif mode ~= "daily" then
        value = entry.maximum > 0 and tostring(entry.maximum) or "—"
    end
    local marked = master and entry.marked
    local starred = not detail and mode == "glyphs" and settings.favourites[entry.key]
    local starWidth = starred and 22 or 0
    local nameOffset = master and 70 or 44
    local textWidth = width - nameOffset - ROW_PADDING
    local subtitleWidth = textWidth - (valueWidth > 0 and valueWidth + COLUMN_GAP or 0)
    if ItemTooltip:GetOwner() == control and control.data then
        if control.data.link ~= entry.link or control.data.key ~= entry.key then
            ClearTooltip(ItemTooltip)
        elseif control.data.details ~= entry.details then
            ShowTooltip(control, entry.link or entry.preview, entry.details)
        end
    end
    control.data = entry
    control.highlight = not detail and (marked
        or (choosingRunes and runePicks[entry.runeSlot] == entry.id)
        or (not choosingRunes and selected[mode] == entry))
    control.fill:SetCenterColor(unpack(control.highlight and active or transparent))
    control.icon:SetTexture(entry.icon or "")
    if not detail then
        control.star:SetHidden(not starred)
        control.checkbox:SetHidden(not master or entry.locked)
        if master then
            control.checkbox:SetTexture(marked and "EsoUI/Art/Buttons/checkbox_checked.dds"
                or "EsoUI/Art/Buttons/checkbox_unchecked.dds")
        end
        control.icon:ClearAnchors()
        control.icon:SetAnchor(TOPLEFT, control, TOPLEFT, master and 36 or 10, 6)
        control.nameLabel:ClearAnchors()
        control.nameLabel:SetAnchor(TOPLEFT, control, TOPLEFT, nameOffset + starWidth, 0)
        control.subtitle:ClearAnchors()
        control.subtitle:SetAnchor(TOPLEFT, control, TOPLEFT, nameOffset, SUBTITLE_Y)
    end
    control.nameLabel:SetWidth(master and textWidth or subtitleWidth - starWidth)
    control.subtitle:SetWidth(subtitleWidth)
    control.value:ClearAnchors()
    control.value:SetAnchor(TOPLEFT, control, TOPLEFT, width - valueWidth - ROW_PADDING, master and SUBTITLE_Y or 0)
    control.value:SetDimensions(valueWidth, master and SUBTITLE_HEIGHT or (detail and 34 or 38))
    control.value:SetHidden(valueWidth == 0)
    control.nameLabel:SetText(entry.name)
    control.nameLabel:SetColor((entry.locked and not WritMode() and muted or entry.quality and GetItemQualityColor(entry.quality) or ivory):UnpackRGBA())
    local subtitle = entry.subtitle or ""
    control.subtitle:SetText(subtitle)
    control.subtitle:SetColor((entry.known == false and gold or muted):UnpackRGBA())
    control.value:SetText(value)
    control.value:SetColor(valueColour:UnpackRGBA())
end

local function CreateList(name, x, y, width, bottomMargin, detail)
    local list = wm:CreateControlFromVirtual(NAME .. name, view.content, "ZO_ScrollList")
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

local function ReloadPage()
    InvalidateCatalogue()
    EnsureCatalogue()
    RefreshList(false)
end

local function FinishAction(message, clearExtraction)
    pendingAction = nil
    if stockControls then
        if mode == "furniture" then return view.furniture:Finish(message) end
        if mode == "extract" then return view.extraction:Finish(message, clearExtraction) end
        if WritMode() then ReloadPage() else RefreshDetail(false) end
        view.message:SetText(message)
    end
end

local function CanShowKeyboardStation()
    return not IsInGamepadPreferredMode() and (not CraftStoreFixed_Rune or CraftStoreFixed_Rune:IsHidden())
end

local function SuppressWritResult(link)
    local batch = pendingAction and pendingAction.mode == "master" and pendingAction.batch
    return batch and batch.current and stockControls and not useDefaultUI and CanShowKeyboardStation()
        and ENCHANTING_SCENE:IsShowing() and GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
        and writs.MatchesResult(batch.current, link)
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

local writSounds = LibLFCrafting.Integration and LibLFCrafting.Integration(NAME, "LibLazyCrafting", {
    method = true,
    message = "LFRuneCrafter couldn't check which addon submitted a glyph through the third-party library "
        .. "LibLazyCrafting. It will skip rune name sounds for those glyphs. Crafting can continue.",
    validate = function(active, kind, requester)
        if active and (active ~= true or type(kind) ~= "string" or type(requester) ~= "string") then
            return "Invalid active crafting request"
        end
    end,
})

local function ActiveRequest()
    if writSounds then return writSounds:Call("IsPerformingCraftProcess") end

    return LibLazyCrafting:IsPerformingCraftProcess()
end

local function OnWritGlyphSubmitted(pBag, pSlot, eBag, eSlot, aBag, aSlot)
    -- Our own writs already handled their audio before submitting the glyph.
    if pendingAction and pendingAction.batch then return end
    if not accountSettings.playWritRuneNameSounds or not LibLazyCrafting
        or not SuppressStationRuneVoices() then return end
    local active, kind, requester = ActiveRequest()
    if active and kind == "enchanting" and writGlyphRequesters[requester] then
        PlayRuneNames(requester == "DolgubonsLazyWritCreatorMaster", pBag, pSlot, eBag, eSlot, aBag, aSlot)
    end
end

local ContinueMaster, ScheduleRefresh

local function BeginAction(batch)
    -- The stock results UI can take over before ESO reports that the craft started.
    ENCHANTING.potencySound, ENCHANTING.potencyLength = SOUNDS.NONE, 0
    ENCHANTING.essenceSound, ENCHANTING.essenceLength = SOUNDS.NONE, 0
    ENCHANTING.aspectSound, ENCHANTING.aspectLength = SOUNDS.NONE, 0

    local action = { mode = mode, batch = batch }
    pendingAction = action
    local daily = batch and mode == "daily" and batch.jobs[1]
    if daily then
        -- Enchanting has one craftable objective. Stop still cancels
        -- closing the station while ESO is crediting the glyph.
        batch.sequence = LibLFCrafting.Crafting.Sequence({
            count = 1, questIndex = daily.questIndex, questId = daily.questId,
            matches = function() return writs.MatchesDailyResult(daily) end,
            current = function() return pendingAction == action end,
            active = function()
                return stockControls and mode == "daily" and CanShowKeyboardStation()
                    and ENCHANTING_SCENE:IsShowing() and GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
            end,
            autoClose = dailyOptions:AutoClose(batch.automatic),
            ready = function() return writs.DailyReady(daily) end,
            finish = function(message) FinishAction(message or "Crafting finished.") end,
        })
        local started = dailyRequests:Begin(batch.sequence, { key = daily.condition, expire = function(unanswered)
            if unanswered and pendingAction ~= action and stockControls and WritMode() then ReloadPage() end
        end })
        if not started then
            FinishAction("Waiting for journal update.")
            return false
        end
        return RefreshWrits(false)
    elseif batch and mode == "master" then
        local row = batch.current
        local expected = row.made + batch.copies
        action.request = writs.channel:Begin({
            key = row.product,
            current = function() return pendingAction == action end,
            active = function()
                return stockControls and mode == "master" and CanShowKeyboardStation()
                    and ENCHANTING_SCENE:IsShowing() and GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
            end,
            verify = function() return writs.Owned(row) >= expected end,
            advance = function(_, stopped) ContinueMaster(batch, stopped) end,
            finish = FinishAction, refresh = ScheduleRefresh,
        })
        if not action.request then
            FinishAction("Waiting for the previous glyph.")
            return false
        end
        RefreshWrits(false)
        local first, last = batch.finished + 1, batch.finished + batch.copies
        local progress = first == last and "glyph " .. first or "glyphs " .. first .. "–" .. last
        view.message:SetText("Crafting " .. progress .. " of " .. #batch.jobs .. "…")
        return
    elseif mode ~= "extract" and mode ~= "furniture" then
        RefreshDetail(false)
        view.message:SetText("Crafting…")
    end
    zo_callLater(function()
        if pendingAction == action then
            FinishAction("Check your inventory for the result.", action.mode == "extract")
        end
    end, 15000)
end

local function CraftGlyph(recipe, count, batch)
    local pBag, pSlot, eBag, eSlot, aBag, aSlot = unpack(recipe.runeArguments)
    if BeginAction(batch) == false then return end
    local automatic = batch and batch.automatic
    if not automatic or accountSettings.playWritRuneNameSounds then
        PlayRuneNames(mode == "master", pBag, pSlot, eBag, eSlot, aBag, aSlot)
    end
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
    if not automatic and writPlan.confirm and not review then
        review = writPlan.jobs
        RefreshDetail(false)
        return
    end
    ClearReview()
    SubmitWrit({ jobs = writPlan.jobs, finished = 0, automatic = automatic })
end

ContinueMaster = function(batch, stopped)
    for key in pairs(batch.active) do writSelection[key] = nil end
    batch.finished = batch.finished + batch.copies
    if batch.finished == #batch.jobs then return FinishAction("Crafting finished.") end
    if stopped then return FinishAction("Stopped after " .. batch.finished .. " of " .. #batch.jobs .. ".") end

    pendingAction = nil
    ReloadPage()
    if writPlan.problem or not writs.SameJobs(batch.jobs, writPlan.jobs, batch.finished) then
        return view.message:SetText("Writs or materials changed. Check your backpack.")
    end
    return SubmitWrit(batch)
end

local function PerformAction()
    if pendingAction and pendingAction.batch and pendingAction.batch.sequence then
        pendingAction.batch.sequence:Stop()
        return RefreshActionButton()
    end
    if pendingAction and pendingAction.batch and mode == "master" then
        pendingAction.request:Stop()
        view.message:SetText("Stopping after the current step…")
        RefreshActionButton()
        return
    end
    if not stockControls or pendingAction or view.previewController:IsActive()
        or GetCraftingInteractionType() ~= CRAFTING_TYPE_ENCHANTING then
        return
    end
    if ZO_CraftingUtils_IsPerformingCraftProcess() then
        RefreshActionButton()
        view.message:SetText("Wait for the current crafting operation to finish.")
        return
    end
    if WritMode() then return CraftWrits() end
    local previous, count = selected[mode], math.min(Quantity(), limit)
    if not previous or not previous.key or count <= 0 then
        return
    end

    -- Resolve just this recipe again. A mark or skill can change between
    -- drawing the button and receiving the click, even without an inventory event.
    local picks, wanted = {}, {}
    for i, material in ipairs(previous.materials) do
        picks[i] = material.id
        wanted[material.id] = true
    end
    local inventory = catalogue.ScanRunes(wanted)
    local _, byId = catalogue.Runes(inventory, wanted)
    local entry = catalogue.RuneCombination(picks, byId, inventory)
    if not entry or count > entry.maximum or GlyphSignature(entry, count) ~= (review or GlyphSignature(previous, count)) then
        ClearReview()
        InvalidateCatalogue()
        EnsureCatalogue()
        RefreshList(false)
        view.message:SetText("Crafting availability changed. Check the selected recipe and quantity.")
        return
    end

    -- On Glyphs and Runes, only batches need confirmation, regardless of quality.
    if not review and LibLFCrafting.NeedsConfirmation(count) then
        review = GlyphSignature(entry, count)
        RefreshDetail(false)
        return
    end
    ClearReview()
    CraftGlyph(entry, count)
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

ScheduleRefresh = function()
    if not stockControls or refreshPending then
        return
    end
    local session = stockControls
    refreshPending = true
    zo_callLater(function()
        if stockControls == session then
            refreshPending = false
            if view.previewController:IsActive() or (pendingAction and pendingAction.batch) then return end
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

local function RestoreStock(whileAtStation)
    view.previewController:Close()
    view.furniture:Hide()
    useDefaultUI = whileAtStation
    runeNamePlayer:ForceStop()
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
    if mode == "daily" then LibLFCrafting.Tracker.Refresh(CRAFTING_TYPE_ENCHANTING) end
    view.search:LoseFocus()
    view.quantity:LoseFocus()
    ClearTooltip(ItemTooltip)
    ClearReview()
    if pendingAction and pendingAction.batch then pendingAction = nil end
    writSelection, writPlan = {}, nil
    view.extraction:Hide(true)
    runePicks = {}
    SetButton(view.runeSlots[runeSlot], false)
    runeSlot = 1
    SetButton(view.runeSlots[runeSlot], true)
    WriteQuantity(1)
end

local function ShowAddon(enteringStation, fromStock)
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
    InvalidateCatalogue()
    view.fit()
    stockControls, stockKeybinds = controls, keybinds
    local open, automatic = dailyOptions:Entry(enteringStation, fromStock)
    if open and writs.HasPendingDaily() then
        ChangeMode("daily")
    elseif open and mode == "daily" then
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
    useDefaultUI = false
    WatchInventory(true)
    view.back:SetHidden(true)
    view.root:SetHidden(false)
    -- Only submit on station entry. Refreshes and UI switches must never
    -- retry a blocked craft or resume a stopped one.
    if protection and protection:IsDisabled() then return end

    if automatic and mode == "daily" and limit > 0
        and not pendingAction and not ZO_CraftingUtils_IsPerformingCraftProcess() then
        CraftWrits(true)
    end
end

local function CreateFilters(root)
    view.glyphFilters = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, 173, FILTER_WIDTH, 71)

    local function SelectType(id)
        SetButton(view.types[glyphType], false)
        glyphType = id
        SetButton(view.types[glyphType], true)
        ClearReview()
        RefreshList(true)
    end

    if UI.GlyphTypeSelector then
        view.types = UI.GlyphTypeSelector(view.glyphFilters, SelectType)
    else
        view.types = {}

        for index, glyph in ipairs(catalogue.types) do
            local x = (index - 1) * FILTER_BUTTON_STEP
            view.types[glyph.id] = Button(view.glyphFilters, x, 0, FILTER_BUTTON_WIDTH, 31, glyph.label, function()
                SelectType(glyph.id)
            end, glyph.icon)
        end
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

    local function SelectRuneType(slot)
        ClearReview()
        SelectRuneSlot(slot)
    end

    if UI.TypeSelector then
        local options = {}

        for slot, label in ipairs(catalogue.runeLabels) do
            options[slot] = { slot, label }
        end

        view.runeSlots = UI.TypeSelector(view.runeFilters, options, SelectRuneType)
    else
        view.runeSlots = {}

        for slot, label in ipairs(catalogue.runeLabels) do
            view.runeSlots[slot] = Button(view.runeFilters, (slot - 1) * 150, 0, 142, 31, label, function()
                SelectRuneType(slot)
            end)
        end
    end

    SetButton(view.runeSlots[runeSlot], true)

    view.discoveryFilter = Button(view.runeFilters, 0, 39, 163, 23, "Undiscovered only", function()
        undiscoveredOnly[runeSlot] = not undiscoveredOnly[runeSlot]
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
    local favouriteFilter = Button(view.craftFilters, 0, 0, 104, 23, "Favorites", function(button)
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
end

local function CreateWritTools(root)
    view.writTools = Place(wm:CreateControl(nil, root, CT_CONTROL), root, 24, UI.selectionTop, LIST_WIDTH, 30)
    local function UpdateWrits(selection, byName)
        if pendingAction then return end
        writSelection, sortWritsByName = selection, byName
        ClearReview()
        RefreshWrits(true)
    end
    view.selectWrits, view.clearWrits = UI.SelectionButtons(view.writTools, 0, 0, function()
        UpdateWrits(writPlan.available, sortWritsByName)
    end, function()
        UpdateWrits({}, sortWritsByName)
    end)
    view.writQuality, view.writName = UI.WritSort(view.writTools, function(byName)
        UpdateWrits(writSelection, byName)
    end)
end

local function CreateView()
    view = UI.StationFrame({
        name = NAME, settings = settings, minHeight = HEIGHT, title = "Enchanting",
        stock = ENCHANTING, backWidth = 158,
        onReturn = ShowAddon, onDefault = function() RestoreStock(true) end,
    })

    if protection then
        protection:Watch(view.root, function()
            if not stockControls then return end
            if mode == "extract" then return InvalidateCatalogue() end

            if pendingAction and pendingAction.batch then
                (pendingAction.batch.sequence or pendingAction.request):Stop()
            end

            if mode == "furniture" then view.furniture:Invalidate() end

            ClearReview()
            ReloadPage()
        end, true)
    end

    local root = view.root

    if writSounds then writSounds:Watch(root) end

    local tabs = {
        { "glyphs", "Glyphs", "EsoUI/Art/Crafting/smithing_tabIcon_creation_up.dds" },
        { "runes", "Runes", "EsoUI/Art/Crafting/enchantment_tabicon_aspect_up.dds" },
        { "extract", "Extract", "EsoUI/Art/Crafting/enchantment_tabIcon_deconstruction_up.dds" },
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

    if UI.StyleTabs then UI.StyleTabs(view) end

    view.extraction = LibLFCrafting.Extraction.Create({
        parent = root, name = NAME,
        typeSelector = UI.GlyphTypeSelector,
        active = function()
            return stockControls and mode == "extract" and GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
        end,
        pending = function() return pendingAction ~= nil end,
        bank = function() return settings.showBankedGlyphs end,
        setBank = function(value) settings.showBankedGlyphs = value end,
        begin = function() BeginAction() end,
        failed = FinishAction,
    })
    view.content = wm:CreateControl(nil, root, CT_CONTROL)
    view.content:SetAnchorFill(root)
    local content = view.content
    local function ReturnToFurniture()
        root:SetHidden(false)
        ReloadPage()
    end
    view.previewController = LibLFCrafting.Preview.Create({
        name = NAME, scene = ENCHANTING_SCENE,
        active = function()
            return stockControls and mode == "furniture" and not pendingAction and CanShowKeyboardStation()
                and GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
        end,
        closed = ReturnToFurniture,
        failed = function()
            ReturnToFurniture()
            view.furniture:PreviewFailed()
        end,
    })
    view.furniture = LibLFCrafting.Furniture.Create({
        parent = view.root, name = NAME,
        preview = view.previewController, favourites = settings.favourites,
        keyPrefix = "furniture:", locked = catalogue.IsCreationLocked,
        active = function()
            return stockControls and mode == "furniture" and CanShowKeyboardStation()
                and GetCraftingInteractionType() == CRAFTING_TYPE_ENCHANTING
        end,
        pending = function() return pendingAction end,
        begin = function() BeginAction() end,
    })
    local searchBG, search = Edit(content, 24, 136, FILTER_WIDTH, "Search glyphs or runes", true)
    view.searchBG, view.search = searchBG, search
    search:SetMaxInputChars(100)
    search:SetHandler("OnTextChanged", function()
        if not view.changingMode then
            ClearReview()
            RefreshList(true)
        end
    end)

    CreateFilters(content)
    CreateWritTools(content)
    dailyOptions:Create(content, NAME, {
        width = LIST_WIDTH, margin = LIST_BOTTOM_MARGIN,
        active = function() return stockControls and mode == "daily" and CanShowKeyboardStation() end,
    })
    view.list = CreateList("Items", 24, GLYPH_LIST_Y, LIST_WIDTH, LIST_BOTTOM_MARGIN, false)
    local headerWidth = view.list:GetNamedChild("Contents"):GetWidth() - ROW_PADDING - 2
    view.listHeader = Label(content, 0, 0, headerWidth, 18, "Glyph", "ZoFontGameSmall", muted)
    view.listCount = Label(view.listHeader, headerWidth - 100, 0, 100, 18, "Can craft", "ZoFontGameSmall", muted)
    view.listCount:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    view.empty = Label(view.list, 4, 4, LIST_WIDTH - 16, 32, "No matches.", nil, muted)

    view.titleIcon = Icon(content, 526, 144, 38)
    view.title = Label(content, 575, 133, 328, 58, "", "ZoFontWinH3")
    view.title:SetMaxLineCount(2)
    view.title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    view.title:SetMouseEnabled(true)
    view.title:SetHandler("OnMouseEnter", function(control) ShowTooltip(control, view.titleLink) end)
    view.title:SetHandler("OnMouseExit", function() ClearTooltip(ItemTooltip) end)
    view.title:SetHandler("OnMouseUp", function(_, button, inside)
        if inside and button == MOUSE_BUTTON_INDEX_RIGHT and view.titleLink then
            ZO_LinkHandler_InsertLink(view.titleLink)
        end
    end)
    view.subtitle = Label(content, 526, SUBTITLE_TOP, 440, 26, "", "ZoFontGame", muted)
    view.effect = Label(content, 526, EFFECT_TOP, 442, EFFECT_MIN_HEIGHT, "", "ZoFontGame", ivory)
    view.favourite = Button(content, 925, 147, 44, 32, "", function()
        local entry = selected[mode]
        settings.favourites[entry.key] = not settings.favourites[entry.key] or nil
        ClearReview()
        RefreshList(false)
    end, nil, "Add to favorites")
    view.favourite.icon = Icon(view.favourite, 10, 4, 24, FAVOURITE_TEXTURE)
    view.clearRunes = Button(content, 913, 147, 56, 32, "Clear", function()
        runePicks = {}
        WriteQuantity(1)
        ClearReview()
        SelectRuneSlot(1)
    end)
    view.detailHeading = Label(content, 526, 287, 440, 23, "", "ZoFontGameSmall", gold)
    view.detailList = CreateList("Details", 526, 314, DETAIL_WIDTH, FOOTER_HEIGHT + FOOTER_BOTTOM_MARGIN + 2, true)
    local right = view.detailList:GetNamedChild("Contents"):GetWidth() - ROW_PADDING
    view.countHeading = Label(view.detailHeading, right - COUNT_WIDTH, 0, COUNT_WIDTH, 23,
        "Needed / available", "ZoFontGameSmall", gold)
    view.countHeading:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local footer = UI.Footer(content, view.root)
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
    view.cancel = Button(footer, 202, 45, UI.actionWidth, UI.actionHeight, "Cancel", function()
        ClearReview()
        RefreshDetail(false)
    end)
    view.action = UI.CraftButton(footer, { onClick = PerformAction })
    view.confirmation = UI.Confirmation(footer, view.action, view.cancel, 202, 45, 3, view.status)
    view.message = Label(footer, 0, 89, 442, 30, "", "ZoFontGameSmall", gold)
    WriteQuantity(1)
end

local DEFAULT_MARK_COMPLETED = true
local function RegisterSettings()
    local applyMarkers = writs.InitializeInventoryMarkers(settings)
    LibLFCrafting.DailyWrits.RegisterSettings(NAME, dailyOptions, {
        type = "checkbox", default = DEFAULT_MARK_COMPLETED,
        tooltip = "Show a green tick on sealed enchanting writs when you have a matching glyph left after covering accepted writs.",
        getFunc = function() return settings.markCompleted end,
        setFunc = function(value)
            settings.markCompleted = value
            applyMarkers()
        end,
    }, {
        {
            type = "checkbox",
            name = "Play rune name sounds",
            tooltip = "Speak rune names when crafting glyphs. Turn this off to mute both manual and automated crafting on all your characters.",
            default = true,
            getFunc = function() return accountSettings.playRuneNameSounds end,
            setFunc = function(value)
                accountSettings.playRuneNameSounds = value
                if not value then runeNamePlayer:ForceStop() end
            end,
        },
        {
            type = "checkbox",
            name = "Play rune sounds for automated crafting",
            tooltip = "Speak rune names when LFRuneCrafter or Lazy Writ Crafter automatically crafts a daily writ. Master writs are always silent.",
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
        height = HEIGHT, showBankedGlyphs = false, markCompleted = DEFAULT_MARK_COMPLETED,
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
    dailyOptions = LibLFCrafting.DailyWrits.Options({ settings = settings, skill = CRAFTING_TYPE_ENCHANTING })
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
    dailyOptions:Register(CRAFTING_TYPE_ENCHANTING, { station = DailyStationStatus })
    LibLFCrafting.MasterWrits.RegisterResultFilter(NAME, SuppressWritResult)
    runeNamePlayer = ZO_QueuedSoundPlayer:New()
    ZO_PreHook(CRAFTING_RESULTS.enchantSoundPlayer, "PlaySound", SuppressStationRuneVoices)
    SecurePostHook("CraftEnchantingItem", OnWritGlyphSubmitted)
    CreateView()
    RegisterSettings()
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
            ShowAddon(nil, true)
        else
            d("LFRuneCrafter: Open an enchanting station in keyboard mode.")
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, function()
        view.fit()
        if stockControls and (mode == "glyphs" or mode == "runes") then LayoutDetails() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        if not ENCHANTING_SCENE:IsShowing() then return end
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
            ShowAddon()
        end
    end)
    local function RecipesLearnt()
        view.furniture:Invalidate()
        if mode == "furniture" then
            ScheduleRefresh()
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_RECIPE_LEARNED, RecipesLearnt)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_MULTIPLE_RECIPES_LEARNED, RecipesLearnt)
    local function QuestChanged(_, index)
        dailyRequests:QuestChanged(index)
        if WritMode() then ScheduleRefresh() end
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_CONDITION_COUNTER_CHANGED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_ADVANCED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_LIST_UPDATED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_ADDED, QuestChanged)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_REMOVED, function(_, _, index)
        dailyRequests:Remove(index)
        if WritMode() then ScheduleRefresh() end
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
        if skill == CRAFTING_TYPE_ENCHANTING then
            local handled = writs.channel:Complete()
            dailyRequests:Check()
            if handled then return end
        end
        if pendingAction and pendingAction.batch then
            if skill ~= CRAFTING_TYPE_ENCHANTING then return FinishAction("Another craft started.") end
            return
        end
        if pendingAction and (skill == CRAFTING_TYPE_ENCHANTING
            or (pendingAction.mode == "furniture" and skill == CRAFTING_TYPE_PROVISIONING)) then
            local extracted = pendingAction.mode == "extract"
            FinishAction(extracted and "Extraction finished." or "Crafting finished.", extracted)
        end
        ScheduleRefresh()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function(_, result)
        local message = GetString("SI_TRADESKILLRESULT", result)
        writs.channel:Fail(message)
        if pendingAction and not pendingAction.request then FinishAction(message) end
        ScheduleRefresh()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_NON_COMBAT_BONUS_CHANGED, function()
        if mode ~= "extract" then
            ScheduleRefresh()
        end
    end)
end)
