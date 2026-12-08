local hud = GeurtsWoodlandHUD
hud.lootLog = {}
local log = hud.lootLog

local NAME = "GeurtsWoodlandLootLog"
local DEFAULT_LIMIT, MIN_LIMIT, MAX_LIMIT, LIMIT_STEP = 500, 10, 500, 10
log.defaultLimit = DEFAULT_LIMIT
local WIDTH, INSET, LIST_TOP, ROW_HEIGHT, DEFAULT_ROWS = 346, 12, 34, 22, 7
local MIN_DOCK_WIDTH = 275
local DIVIDER_INSET, DIVIDER_PADDING, DIVIDER_HEIGHT = 16, 5, 1
local DIVIDER_SPACE = 2 * DIVIDER_PADDING + DIVIDER_HEIGHT
local FOOTER_HEIGHT, FOOTER_GAP, EXPAND_WIDTH = 29, 6, 74
local LIST_HEIGHT = ROW_HEIGHT * DEFAULT_ROWS
local HEIGHT = LIST_TOP + LIST_HEIGHT + FOOTER_GAP + FOOTER_HEIGHT
local MIN_HEIGHT = LIST_TOP + 3 * ROW_HEIGHT + FOOTER_GAP + FOOTER_HEIGHT
local XP_ICON = "EsoUI/Art/Icons/Icon_Experience.dds"
local SLIDER_THUMB = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
local PULSE_BEATS = 3
local RECORD_SETTINGS = {
    Item = "recordLootItems",
    ["Quest item"] = "recordLootQuestItems",
    Currency = "recordLootCurrency",
    ["Player XP"] = "recordLootPlayerXP",
    ["Companion XP"] = "recordLootCompanionXP",
    ["Antiquity lead"] = "recordLootLeads",
    Collectible = "recordLootCollectibles",
}

local HISTORY_FILTERS = {
    {id = "all", label = "All rewards"},
    {id = "items", label = "Items", kinds = {Item = true}},
    {id = "currency", label = "Currency", kinds = {Currency = true}},
    {id = "xp", label = "Experience", kinds = {["Player XP"] = true, ["Companion XP"] = true}},
    {id = "quest", label = "Quest items", kinds = {["Quest item"] = true}},
    {id = "leads", label = "Antiquity leads", kinds = {["Antiquity lead"] = true}},
    {id = "collectibles", label = "Collectibles", kinds = {Collectible = true}},
}
local filtersById = {}
for _, filter in ipairs(HISTORY_FILTERS) do filtersById[filter.id] = filter end

function log.HistoryChoices()
    local choices, values = {}, {}
    for index, filter in ipairs(HISTORY_FILTERS) do
        choices[index], values[index] = filter.label, filter.id
    end
    return choices, values
end

local function NormalizeLimit(value)
    value = tonumber(value) or DEFAULT_LIMIT
    if value ~= value then value = DEFAULT_LIMIT end
    return math.max(MIN_LIMIT, math.min(MAX_LIMIT, math.floor(value / LIMIT_STEP + 0.5) * LIMIT_STEP))
end

local function HideTooltip(control)
    for _, tooltip in ipairs({ItemTooltip, InformationTooltip}) do
        if tooltip:GetOwner() == control then ClearTooltip(tooltip) end
    end
end

local function BindTooltip(control, showTooltip)
    control:SetHandler("OnMouseEnter", showTooltip)
    control:SetHandler("OnMouseExit", HideTooltip)
    control:SetHandler("OnEffectivelyHidden", HideTooltip)
end

local function AddTooltipLine(tooltip, text, heading)
    if text and text ~= "" then
        local color = heading and ZO_SELECTED_TEXT or ZO_NORMAL_TEXT
        local r, g, b = color:UnpackRGB()
        tooltip:AddLine(text, heading and "ZoFontGameBold" or "ZoFontGame",
            r, g, b, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
    end
end

local function ShowEntryTooltip(control, entry, settings)
    HideTooltip(control)
    local tooltip = entry.link and ItemTooltip or InformationTooltip
    if GuiRoot:GetRight() - control:GetRight() >= control:GetLeft() - GuiRoot:GetLeft() then
        InitializeTooltip(tooltip, control, LEFT, 8, 0, RIGHT)
    else
        InitializeTooltip(tooltip, control, RIGHT, -8, 0, LEFT)
    end
    if entry.link then
        tooltip:SetLink(entry.link)
    else
        AddTooltipLine(tooltip, entry.name, true)
    end
    AddTooltipLine(tooltip, entry.kind .. "  ·  +" .. ZO_CommaDelimitNumber(entry.amount))
    AddTooltipLine(tooltip, entry.detail)
    if settings.showLootTooltipContext then
        AddTooltipLine(tooltip, entry.character)
        AddTooltipLine(tooltip, entry.zone)
    end
    if settings.showLootTooltipTimestamp and entry.timestamp and entry.time then
        local date = GetDateStringFromTimestamp(entry.timestamp)
        AddTooltipLine(tooltip, date .. "  " .. entry.time)
    end
end

local function CombatDividerSpace(entries, index)
    local entry, previous = entries[index], entries[index - 1]
    if entry and previous and (entry.combatSession or 0) ~= (previous.combatSession or 0) then
        return DIVIDER_SPACE
    end
    return 0
end

function log:MaximumOffset()
    local height = 0
    -- Find the first reward that fits on the final page, including the gaps between rewards.
    for index = #self.viewEntries, 1, -1 do
        height = height + ROW_HEIGHT + CombatDividerSpace(self.viewEntries, index + 1)
        if height > self.listHeight + 1e-6 then return index end
    end
    return 0
end

function log:RebuildView()
    local filter = filtersById[self.settings.lootHistoryFilter] or HISTORY_FILTERS[1]
    local characterOnly = self.settings.lootHistoryCharacterOnly
    local character, name = characterOnly and GetCurrentCharacterId() or nil,
        characterOnly and GetUnitName("player") or nil
    local oldest = self.settings.lootHistoryOrder == "oldest"
    local viewChanged = self.activeFilter ~= filter or self.activeOldest ~= oldest
        or self.activeCharacterOnly ~= characterOnly or self.activeCharacter ~= character
        or self.activeCharacterName ~= name
    local anchor = not viewChanged and self.offset > 0 and self.viewEntries[self.offset + 1] or nil
    self.activeFilter, self.activeOldest, self.activeCharacterOnly = filter, oldest, characterOnly
    self.activeCharacter, self.activeCharacterName = character, name

    local first, last, step = 1, #self.entries, 1
    if oldest then first, last, step = last, first, -1 end
    local view, count, anchorOffset = self.viewEntries, 0, nil
    for index = first, last, step do
        local entry = self.entries[index]
        local matchesCharacter = not characterOnly or (character and character ~= "" and entry.characterId == character)
            or (not entry.characterId and name and name ~= "" and entry.character == name)
        if matchesCharacter and (not filter.kinds or filter.kinds[entry.kind]) then
            if entry == anchor then anchorOffset = count end
            count = count + 1
            view[count] = entry
        end
    end
    for index = count + 1, #view do view[index] = nil end
    self.offset = viewChanged and 0 or math.min(anchorOffset or self.offset, self:MaximumOffset())
end

function log:SetHistoryFilter(value)
    self.settings.lootHistoryFilter = (filtersById[value] or HISTORY_FILTERS[1]).id
    self:RebuildView()
    self:Render()
end

function log:HighlightRecent()
    local now = GetTimeStamp()
    local anyRecent = false
    local seconds = self.settings.lootLogHighlightSeconds
    for _, row in ipairs(self.rows) do
        local strength = 0
        if row.entry and seconds > 0 then
            local age = math.max(0, now - row.entry.timestamp)
            strength = math.max(0, 1 - age / seconds)
        end
        if strength ~= row.recentStrength then
            row.highlight:SetAlpha(strength * 0.24)
            row.recentStrength = strength
        end
        anyRecent = anyRecent or strength > 0
    end
    return anyRecent
end

function log:StopPulse()
    if self.pulseStarted then
        self.pulseStarted = nil
        self.style.Pulse(self.face, math.huge, PULSE_BEATS, true)
    end
end

function log:UpdateEffects(now)
    if self.pulseStarted and not self.style.Pulse(self.face, now - self.pulseStarted, PULSE_BEATS, not self.dock) then
        self.pulseStarted = nil
    end
    if not self:HighlightRecent() and not self.pulseStarted then
        self.face:SetHandler("OnUpdate", nil)
    end
end

function log:Render()
    if not self.visible then return end
    local colors = self.style.colors
    local showScroll = self:MaximumOffset() > 0
    self.syncingScroll = true
    if showScroll then
        self.scroll:SetMinMax(0, self:MaximumOffset())
        self.scroll:SetValue(self.offset)
    end
    self.scroll:SetHidden(not showScroll)
    self.scrollTrack:SetHidden(not showScroll)
    self.syncingScroll = false

    self.empty:SetText(#self.entries == 0 and "No loot recorded yet" or "No matching rewards")
    self.empty:SetHidden(#self.viewEntries > 0)
    self.filterLabel:SetText(self.activeFilter.label .. (self.activeCharacterOnly and " *" or ""))
    local rowBottom = 0
    for index, row in ipairs(self.rows) do
        local viewIndex = self.offset + index
        local dividerSpace = index > 1 and CombatDividerSpace(self.viewEntries, viewIndex) or 0
        local rowTop = rowBottom + dividerSpace
        rowBottom = rowTop + ROW_HEIGHT
        local entry = rowBottom <= self.listHeight + 1e-6 and self.viewEntries[viewIndex] or nil
        row.separator:SetHidden(not entry or dividerSpace == 0)
        if row.entry ~= entry then
            local hovered = ItemTooltip:GetOwner() == row.control or InformationTooltip:GetOwner() == row.control
            HideTooltip(row.control)
            row.entry = entry
            row.control:SetHidden(not entry)
            if entry then
                row.name:SetText(entry.name)
                row.amount:SetText("+" .. ZO_CommaDelimitNumber(entry.amount))
                if entry.icon and entry.icon ~= "" then row.icon:SetTexture(entry.icon) end
                local color = entry.kind == "Player XP" and colors.xp
                    or entry.kind == "Companion XP" and colors.green or colors.gold
                self.style.Color(row.amount, color)
                if hovered and self.settings.showLootTooltips then ShowEntryTooltip(row.control, entry, self.settings) end
            end
        end
        if entry then
            local y = LIST_TOP + rowTop
            if row.y ~= y then
                self.style.Anchor(row.control, TOPLEFT, self.face, INSET, y)
                row.y = y
            end
            local showIcons = self.settings.showLootIcons
            row.icon:SetHidden(not showIcons or not entry.icon or entry.icon == "")
            if row.showIcons ~= showIcons then
                local inset = showIcons and 28 or 5
                row.name:ClearAnchors()
                row.name:SetAnchor(TOPLEFT, row.control, TOPLEFT, inset, 0)
                row.name:SetWidth(row.control:GetWidth() - 72 - inset)
                row.showIcons = showIcons
            end
        end
    end
    self.clear:SetEnabled(#self.entries > 0)
    local animate = self:HighlightRecent() or self.pulseStarted
    self.face:SetHandler("OnUpdate", animate and self.updateEffects or nil)
end

function log:ScrollTo(offset)
    local clamped = math.max(0, math.min(self:MaximumOffset(), math.floor(offset + 0.5)))
    if self.offset == clamped then return end
    self.offset = clamped
    self:Render()
end

function log:Trim()
    for index = #self.entries, self.settings.lootLogLimit + 1, -1 do self.entries[index] = nil end
end

function log:SetLimit(value)
    local limit = NormalizeLimit(value)
    self.settings.lootLogLimit = limit
    self.capacity:SetValue(limit)
    self.limitLabel:SetText("Keep " .. limit)
    self:Trim()
    self:RebuildView()
    self:Render()
end

function log:LimitOption()
    return {
        type = "slider", name = "Saved rewards limit", settingKey = "lootLogLimit",
        min = MIN_LIMIT, max = MAX_LIMIT, step = LIMIT_STEP, default = DEFAULT_LIMIT,
        tooltip = "Lowering this limit removes the oldest saved rewards.",
        getFunc = function() return self.settings.lootLogLimit end,
        setFunc = function(value) self:SetLimit(value) end,
    }
end

function log:Clear()
    self.settings.lootLogEntries = {}
    self.entries = self.settings.lootLogEntries
    self.offset = 0
    self:StopPulse()
    self:RebuildView()
    self:Render()
end

function log:Record(kind, name, amount, icon, detail, link)
    if not self.settings.recordLoot or not self.settings[RECORD_SETTINGS[kind]] then return end
    if not name or name == "" or not amount or amount <= 0 then return end
    local entry = {
        kind = kind, name = name, amount = amount, icon = icon, detail = detail, link = link,
        character = GetUnitName("player"), characterId = GetCurrentCharacterId(), zone = GetUnitZone("player"),
        timestamp = GetTimeStamp(), time = GetTimeString(), combatSession = self.combatSession,
    }
    table.insert(self.entries, 1, entry)
    self:Trim()
    self:RebuildView()
    local newest = self.activeOldest and self.viewEntries[#self.viewEntries] or self.viewEntries[1]
    if newest == entry then
        if self.settings.lootFollowNewRewards then
            self.offset = self.activeOldest and self:MaximumOffset() or 0
        end
        -- Rewards delivered together share one pulse. Each entry keeps its own highlight.
        if self.visible and self.settings.lootLogPulse and not self.pulseStarted then
            self.pulseStarted = GetFrameTimeSeconds()
        end
    end
    self:Render()
end

function log:RegisterEvents()
    local function UpdateCombatState(_, inCombat)
        -- Start a group on entry so rewards picked up after the fight stay with it.
        if inCombat and not self.inCombat then self.combatSession = self.combatSession + 1 end
        self.inCombat = inCombat
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, UpdateCombatState)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        UpdateCombatState(nil, IsUnitInCombat("player"))
    end)
    UpdateCombatState(nil, IsUnitInCombat("player"))

    -- Use ESO's loot-history acquisition event once for items, including stacked harvests in the craft bag.
    local function RecordItem(_, bag, slot, _, _, _, change)
        if change <= 0 then return end
        local link = GetItemLink(bag, slot)
        if not link or link == "" then return end
        local detail = bag == BAG_VIRTUAL and "Craft Bag" or "Backpack"
        if IsItemStolen(bag, slot) then detail = detail .. "  ·  Stolen" end
        self:Record("Item", zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link)), change,
            GetItemLinkInfo(link), detail, link)
    end
    hud.RegisterInventoryEvent(NAME, BAG_BACKPACK, RecordItem, true)
    hud.RegisterInventoryEvent(NAME, BAG_VIRTUAL, RecordItem, true)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_TOOL_UPDATED, function(_, _, quest, change, icon, _, name)
        self:Record("Quest item", name, change, icon, quest)
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CURRENCY_UPDATE, function(_, currency, location, amount, previous, reason)
        if location ~= CURRENCY_LOCATION_CHARACTER and location ~= CURRENCY_LOCATION_ACCOUNT then return end
        if reason == CURRENCY_CHANGE_REASON_PLAYER_INIT or reason == CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL
            or reason == CURRENCY_CHANGE_REASON_BANK_DEPOSIT or amount <= previous then return end
        self:Record("Currency", GetCurrencyName(currency, amount - previous == 1, false),
            amount - previous, GetCurrencyKeyboardIcon(currency),
            location == CURRENCY_LOCATION_ACCOUNT and "Account balance" or "Character balance")
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_EXPERIENCE_GAIN, function(_, _, level, previous, current)
        self:Record("Player XP", "Player XP", current - previous, XP_ICON, "Character level " .. level)
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMPANION_EXPERIENCE_GAIN, function(_, companionId, level, previous, current)
        local name = GetCompanionName(companionId)
        self:Record("Companion XP", name and name ~= "" and name .. " XP" or "Companion XP", current - previous,
            GetCollectibleIcon(GetCompanionCollectibleId(companionId)), "Companion level " .. level)
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ANTIQUITY_LEAD_ACQUIRED, function(_, antiquityId)
        self:Record("Antiquity lead", GetAntiquityName(antiquityId), 1, GetAntiquityIcon(antiquityId))
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_LOOT_RECEIVED, function(_, _, link, amount, _, lootType, lootedBySelf)
        if not lootedBySelf or lootType ~= LOOT_TYPE_COLLECTIBLE then return end
        local id = GetCollectibleIdFromLink(link)
        if id and id > 0 then self:Record("Collectible", GetCollectibleName(id), amount, GetCollectibleIcon(id)) end
    end)
end

local function CreateSlider(style, parent, width, height, x, y, orientation)
    local slider = style.Control(parent, CT_SLIDER, width, height, x, y)
    slider:SetMouseEnabled(true)
    slider:SetOrientation(orientation)
    slider:SetThumbFlushWithExtents(true)
    local thumbWidth, thumbHeight = 10, 15
    if orientation == ORIENTATION_HORIZONTAL then thumbWidth, thumbHeight = 9, 14 end
    slider:SetThumbTexture(SLIDER_THUMB, SLIDER_THUMB, SLIDER_THUMB, thumbWidth, thumbHeight, 0, 0, 1, 1)
    style.Color(slider:GetThumbTextureControl(), style.colors.green)
    slider:SetDrawLayer(DL_CONTROLS)
    return slider
end

function log:CreateRow(index)
    local style = self.style
    local colors = style.colors
    local width = self.width - 2 * INSET - 17
    local y = LIST_TOP + (index - 1) * ROW_HEIGHT
    local control = style.Control(self.face, CT_CONTROL, width, ROW_HEIGHT, INSET, y)
    local background = style.Backdrop(control, width, ROW_HEIGHT - 1, 0, 0, colors.counterBackground, colors.counterBackground)
    local highlight = style.Backdrop(control, width, ROW_HEIGHT - 1, 0, 0, colors.green, colors.green)
    highlight:SetDrawLevel(1)
    highlight:SetAlpha(0)
    local separator = style.Control(self.face, CT_TEXTURE, width - 2 * DIVIDER_INSET, DIVIDER_HEIGHT, 0, 0)
    separator:ClearAnchors()
    separator:SetAnchor(TOPLEFT, control, TOPLEFT, DIVIDER_INSET, -DIVIDER_PADDING - DIVIDER_HEIGHT)
    separator:SetTexture("/GeurtsWoodlandHUD/MatrixPanel.dds")
    separator:SetTextureCoords(0.20, 0.30, 0.40, 0.60)
    style.Color(separator, colors.green)
    separator:SetDrawLayer(DL_CONTROLS)
    separator:SetAlpha(0.7)
    separator:SetHidden(true)
    local icon = style.Control(control, CT_TEXTURE, 17, 17, 4, 3)
    icon:SetDrawLayer(DL_CONTROLS)
    local name = style.Label(control, width - 100, ROW_HEIGHT, 28, 0, 12, colors.text, nil, false, true)
    local amount = style.Label(control, 66, ROW_HEIGHT, width - 72, 0, 12, colors.gold, TEXT_ALIGN_RIGHT, true, true)
    name:SetDrawLayer(DL_TEXT)
    amount:SetDrawLayer(DL_TEXT)
    control:SetHidden(true)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseWheel", self.onWheel)
    local row = {control = control, icon = icon, name = name, amount = amount,
        highlight = highlight, background = background, separator = separator, y = y}
    BindTooltip(control, function(owner)
        if row.entry and self.settings.showLootTooltips then ShowEntryTooltip(owner, row.entry, self.settings) end
    end)
    return row
end

function log:LayoutWidth(width)
    local docked = self.dock ~= nil
    self.panel:SetWidth(width * (docked and 1 or self.style.pulseScale))
    local expandSpace = docked and EXPAND_WIDTH + FOOTER_GAP or 0
    local capacityWidth = width - 2 * INSET - 95 - expandSpace
    self.limitTrack:SetWidth(capacityWidth)
    self.capacity:SetWidth(capacityWidth)
    if width == self.width then return end
    self.width = width
    local panel = self.face
    local anchor = self.style.Anchor
    panel:SetWidth(width)
    self.empty:SetWidth(width - 2 * INSET)
    self.filterButton:SetWidth(math.min(142, width - 2 * INSET - 109 - 61 - 6))
    anchor(self.clear, TOPLEFT, panel, width - INSET - 61, 8)
    anchor(self.scrollTrack, TOPLEFT, panel, width - INSET - 6, LIST_TOP + 2)
    anchor(self.scroll, TOPLEFT, panel, width - INSET - 11, LIST_TOP + 2)
    local rowWidth = width - 2 * INSET - 17
    for _, row in ipairs(self.rows) do
        row.control:SetWidth(rowWidth)
        row.background:SetWidth(rowWidth)
        row.highlight:SetWidth(rowWidth)
        row.separator:SetWidth(rowWidth - 2 * DIVIDER_INSET)
        row.name:SetWidth(rowWidth - 72 - (self.settings.showLootIcons and 28 or 5))
        anchor(row.amount, TOPLEFT, row.control, rowWidth - 72, 0)
    end
end

function log:HeightScale()
    return self.panel:GetScale() * (self.dock and 1 or self.style.pulseScale)
end

function log:MaximumHeight()
    local available = self.dockHeight or self.parent:GetHeight()
    return math.max(MIN_HEIGHT, available / self:HeightScale())
end

function log:LayoutHeight()
    local maximum = self:MaximumHeight()
    local height = maximum
    if not self.dock then
        local requested = tonumber(self.settings.lootLogHeight) or HEIGHT
        if requested ~= requested then requested = HEIGHT end
        height = math.max(MIN_HEIGHT, math.min(maximum, requested))
    end
    self.panel:SetHeight(height * (self.dock and 1 or self.style.pulseScale))
    if height == self.height then return end
    self.height = height
    local listHeight = height - LIST_TOP - FOOTER_GAP - FOOTER_HEIGHT
    self.listHeight = listHeight
    local rowCount = math.floor((listHeight + 1e-6) / ROW_HEIGHT)

    self.face:SetHeight(height)
    self.empty:SetHeight(listHeight)
    self.scrollTrack:SetHeight(listHeight - 4)
    self.scroll:SetHeight(listHeight - 4)
    for index = #self.rows + 1, rowCount do
        self.rows[index] = self:CreateRow(index)
    end
    self.offset = math.min(self.offset, self:MaximumOffset())
    self:Render()
end

function log:ResizeHeight(delta)
    local height = math.max(MIN_HEIGHT, math.min(self:MaximumHeight(), self.height + delta / self:HeightScale()))
    if height == self.height then return end
    local savedHeight, offset = self.settings.lootLogHeight, self.offset
    self.settings.lootLogHeight = height
    self:LayoutHeight()
    return function()
        self.settings.lootLogHeight, self.offset = savedHeight, offset
        self:LayoutHeight()
    end
end

function log:Anchor()
    local panel, parent = self.panel, self.parent
    local position = self.settings.lootLogPosition
    local minimap = _G.GeurtsESOBeastMinimapWindow
    local layout = hud.panelLayout
    local scale = layout:Scale("loot") * layout:ModeScale()
    local dockWidth = self.dockWidth
    if dockWidth then scale = math.min(scale, dockWidth / MIN_DOCK_WIDTH, self.dockHeight / MIN_HEIGHT) end
    panel:SetScale(scale)
    self:LayoutWidth(dockWidth and dockWidth / scale or WIDTH)
    self:LayoutHeight()
    panel:ClearAnchors()
    if self.dock then
        panel:SetAnchor(TOPRIGHT, self.dock, self.dockTop and TOPRIGHT or BOTTOMRIGHT,
            self.dockInsetX or 0, self.dockTop or layout:PanelGap())
    elseif position then
        panel:SetAnchor(TOPLEFT, parent, TOPLEFT, position.x, position.y)
    elseif minimap then
        panel:SetAnchor(TOPRIGHT, minimap, BOTTOMRIGHT, 0, layout:PanelGap())
    else
        panel:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -14, 14)
    end
end

function log:DockTo(anchor, width, height, expanded, insetX, top)
    if anchor and self.dock == anchor and self.dockWidth == width and self.dockHeight == height
        and self.dockExpanded == expanded and self.dockInsetX == insetX and self.dockTop == top then return end
    if self.dock ~= anchor then
        self.face:SetScale(1)
        self.panel:SetClampedToScreen(not anchor)
    end
    self.dock, self.dockWidth, self.dockHeight, self.dockExpanded = anchor, width, height, expanded
    self.dockInsetX, self.dockTop = insetX, top
    self.expand:SetHidden(not anchor)
    self.expand:SetEnabled(not expanded)
    self.expandLabel:SetText(expanded and "Expanded" or "Expand")
    self:Anchor()
end

function log:Initialize(parent, settings, style, expand)
    self.settings, self.style, self.rows, self.offset = settings, style, {}, 0
    self.width, self.listHeight, self.height, self.viewEntries = WIDTH, LIST_HEIGHT, nil, {}
    settings.lootLogLimit = NormalizeLimit(settings.lootLogLimit)
    if type(settings.lootLogEntries) ~= "table" then settings.lootLogEntries = {} end
    self.entries = settings.lootLogEntries
    self.combatSession = self.entries[1] and self.entries[1].combatSession or 0
    self.inCombat = false
    self:Trim()
    self:RebuildView()

    local colors = style.colors
    -- Only the face animates. The outer control reserves space at the largest pulse size.
    local holder = style.Control(parent, CT_CONTROL, WIDTH * style.pulseScale, HEIGHT * style.pulseScale, 0, 0)
    local panel = style.Backdrop(holder, WIDTH, HEIGHT, 0, 0, colors.panel, colors.border)
    self.panel, self.face, self.parent = holder, panel, parent
    panel:ClearAnchors()
    panel:SetAnchor(CENTER, holder, CENTER)
    style.RoundPanel(panel)
    self.updateEffects = function(_, now) self:UpdateEffects(now) end
    holder:SetClampedToScreen(true)
    panel:SetMouseEnabled(true)
    holder:SetHidden(true)

    local title = style.Label(panel, 98, 22, INSET + 2, 7, 15, colors.gold, nil, true, true)
    title:SetText("Loot Log")
    title:SetDrawLayer(DL_TEXT)
    title:SetMouseEnabled(true)

    local filterButton, filterLabel
    filterButton, filterLabel = style.Button(panel, 142, 20, INSET + 109, 8, function()
        ClearMenu()
        for _, filter in ipairs(HISTORY_FILTERS) do
            AddMenuItem(filter.label, function() self:SetHistoryFilter(filter.id) end)
        end
        local characterLabel = self.activeCharacterOnly and "Show all characters" or "Show current character only"
        AddMenuItem(characterLabel, function()
            self.settings.lootHistoryCharacterOnly = not self.settings.lootHistoryCharacterOnly
            self:RebuildView()
            self:Render()
        end)
        ShowMenu(filterButton)
    end, {rounded = true, stretch = true})
    self.filterButton, self.filterLabel = filterButton, filterLabel
    BindTooltip(filterButton, function(owner)
        local detail = self.activeCharacterOnly and "Current character only. Select to change the history filters." or
            "Filter saved rewards by type or character."
        ZO_Tooltips_ShowTextTooltip(owner, TOP, detail)
    end)
    local clear, clearLabel = style.Button(panel, 61, 20, WIDTH - INSET - 61, 8,
        function() ZO_Dialogs_ShowPlatformDialog(NAME .. "Clear") end, {rounded = true, stretch = true})
    self.clear = clear
    clearLabel:SetText("Clear")
    ZO_Dialogs_RegisterCustomDialog(NAME .. "Clear", {
        gamepadInfo = {dialogType = GAMEPAD_DIALOGS.BASIC},
        title = {text = "Clear Loot Log?"},
        mainText = {text = "Remove all entries from the saved log."},
        buttons = {
            {text = SI_DIALOG_CONFIRM, callback = function() self:Clear() end},
            {text = SI_DIALOG_CANCEL},
        },
    })

    self.onWheel = function(_, delta)
        self:ScrollTo(self.offset - delta)
    end
    panel:SetHandler("OnMouseWheel", self.onWheel)
    self.empty = style.Label(panel, WIDTH - 2 * INSET, LIST_HEIGHT, INSET, LIST_TOP, 12,
        colors.muted, TEXT_ALIGN_CENTER, false, true)
    self.empty:SetDrawLayer(DL_TEXT)
    self.empty:SetText("No loot recorded yet")

    self.scrollTrack = style.Backdrop(panel, 2, LIST_HEIGHT - 4, WIDTH - INSET - 6, LIST_TOP + 2,
        colors.border, colors.border)
    self.scroll = CreateSlider(style, panel, 12, LIST_HEIGHT - 4, WIDTH - INSET - 11, LIST_TOP + 2, ORIENTATION_VERTICAL)
    self.scroll:SetValueStep(1)
    self.scroll:SetHandler("OnValueChanged", function(_, value)
        if not self.syncingScroll then self:ScrollTo(value) end
    end)
    self.scroll:SetHandler("OnMouseWheel", self.onWheel)

    local function AnchorFooter(control, x, y)
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, panel, BOTTOMLEFT, x, y - FOOTER_HEIGHT)
    end
    self.limitLabel = style.Label(panel, 89, 19, 0, 0, 12, colors.text, nil, false, true)
    AnchorFooter(self.limitLabel, INSET + 2, 0)
    self.limitLabel:SetText("Keep " .. settings.lootLogLimit)
    self.limitLabel:SetDrawLayer(DL_TEXT)
    self.expand, self.expandLabel = style.Button(panel, EXPAND_WIDTH, 19, 0, 0, expand, {rounded = true})
    self.expand:ClearAnchors()
    self.expand:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -INSET, 19 - FOOTER_HEIGHT)
    self.expand:SetHidden(true)
    local sliderX = INSET + 95
    local sliderWidth = WIDTH - sliderX - INSET
    self.limitTrack = style.Backdrop(panel, sliderWidth, 2, 0, 0, colors.border, colors.border)
    AnchorFooter(self.limitTrack, sliderX, 8)
    local capacity = CreateSlider(style, panel, sliderWidth, 18, 0, 0, ORIENTATION_HORIZONTAL)
    self.capacity = capacity
    AnchorFooter(capacity, sliderX, 0)
    capacity:SetMinMax(MIN_LIMIT, MAX_LIMIT)
    capacity:SetValueStep(LIMIT_STEP)
    capacity:SetValue(settings.lootLogLimit)
    capacity:SetHandler("OnValueChanged", function(_, value) self.limitLabel:SetText("Keep " .. NormalizeLimit(value)) end)
    capacity:SetHandler("OnSliderReleased", function(control) self:SetLimit(control:GetValue()) end)
    capacity:SetHandler("OnMouseWheel", function(control, delta)
        control:SetValue(NormalizeLimit(settings.lootLogLimit + delta * LIMIT_STEP))
        self:SetLimit(control:GetValue())
    end)
    BindTooltip(capacity, function(owner)
        ZO_Tooltips_ShowTextTooltip(owner, TOP, "Keep 10–500 entries. Older entries are removed when the log reaches the limit.")
    end)
    self:Anchor()
    self:RegisterEvents()
end

function log:ApplyAppearance()
    self.filterButton:SetHidden(not self.settings.showLootHistoryFilter)
    if not self.settings.lootLogPulse then self:StopPulse() end
    for _, row in ipairs(self.rows) do HideTooltip(row.control) end
    self:RebuildView()
    self:Anchor()
    self:Render()
end

function log:SetVisible(visible)
    visible = not not visible
    if self.visible == visible then return end
    self.visible = visible
    self.panel:SetHidden(not visible)
    if visible then
        self:RebuildView()
        self:Render()
    else
        self:StopPulse()
        self.face:SetHandler("OnUpdate", nil)
    end
end
