local hud = GeurtsESOBeast.hud
hud.lootLog = {}
local log = hud.lootLog
local trace = GeurtsESOBeast.log.For("HUD", "LootLog")

local NAME = "GeurtsWoodlandLootLog"
local STORAGE_UPDATE = NAME .. "StorageReadouts"
local DEFAULT_LIMIT, MIN_LIMIT, MAX_LIMIT, LIMIT_STEP = 500, 10, 500, 10
log.defaultLimit = DEFAULT_LIMIT
local WIDTH, INSET, HISTORY_HEADER, ROW_HEIGHT, DEFAULT_ROWS = 380, 12, 34, 22, 7
local AMOUNT_WIDTH, AMOUNT_INSET = 66, 6
local STORAGE_ROW_HEIGHT = 16
local SCROLL_WIDTH, SCROLL_TRACK_WIDTH, SCROLL_GAP = 12, 2, 9
local MANAGER_HEADER, SHORTCUT_HEIGHT, SHORTCUT_GAP = 40, 31, 10
local READOUT_HEIGHT, READOUT_FONT_SIZE = 22, 14
local MIN_DOCK_WIDTH = 275
local DIVIDER_INSET, DIVIDER_PADDING, DIVIDER_HEIGHT = 16, 5, 1
local DIVIDER_SPACE = 2 * DIVIDER_PADDING + DIVIDER_HEIGHT
local FOOTER_HEIGHT, FOOTER_GAP, EXPAND_WIDTH = 29, 6, 74
local CURRENCY_HEADER, CURRENCY_ROW_HEIGHT, CURRENCY_WIDTH, CURRENCY_PICKER_WIDTH = 27, 19, 72, 76
local LIST_HEIGHT = ROW_HEIGHT * DEFAULT_ROWS
-- Saved heights already include the original two readout rows.
local SAVED_READOUT_SPACE = 44
local HEIGHT = HISTORY_HEADER + SAVED_READOUT_SPACE + LIST_HEIGHT + FOOTER_GAP + FOOTER_HEIGHT
local MIN_HEIGHT = HEIGHT - (DEFAULT_ROWS - 3) * ROW_HEIGHT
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

local ITEM_STORAGE = {
    {field = "backpackCountAtPickup", label = "Backpack", shortLabel = "Bag",
        scope = INVENTORY_COUNT_BAG_OPTION_BACKPACK, receivingBag = BAG_BACKPACK},
    {field = "bankCountAtPickup", label = "Bank", shortLabel = "Bank",
        scope = INVENTORY_COUNT_BAG_OPTION_BANK},
    {field = "craftBagCountAtPickup", label = "Craft Bag", shortLabel = "Craft",
        scope = INVENTORY_COUNT_BAG_OPTION_CRAFT_BAG, receivingBag = BAG_VIRTUAL},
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

local function WalletCurrencies()
    local currencies = {CURT_MONEY}
    for currency = CURT_ITERATION_BEGIN, CURT_ITERATION_END do
        if currency ~= CURT_MONEY and IsCurrencyValid(currency) and ShouldShowCurrencyInCurrencyPanel(currency) then
            currencies[#currencies + 1] = currency
        end
    end
    return currencies
end

local function CurrencyName(currency)
    return zo_strformat(SI_CURRENCY_NAME_FORMAT, GetCurrencyName(currency, false, false))
end

local function CurrencyBalance(currency, shortFormat)
    local amount = GetCurrencyAmount(currency, GetCurrencyPlayerStoredLocation(currency))
    return ZO_CurrencyControl_FormatAndLocalizeCurrency(amount, shortFormat)
end

local function StorageUsage(bag, extraBag)
    local used, capacity = hud.GetBagUsage(bag, extraBag)
    return capacity > 0 and string.format("%d/%d", used, capacity) or "–"
end

local function IsWorldReady(self)
    return self.isHudActive() and IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
end

function log:RefreshStorageReadouts()
    if not IsWorldReady(self) then return false end
    self.bagUsage:SetText(StorageUsage(BAG_BACKPACK))
    self.bankUsage:SetText(StorageUsage(BAG_BANK, BAG_SUBSCRIBER_BANK))
    return true
end

function log:RefreshCurrencySelection()
    if not IsWorldReady(self) then return end
    local currencies = {}
    for _, currency in ipairs(WalletCurrencies()) do
        if self.settings.lootLogDisplayedCurrencies[currency] then
            currencies[#currencies + 1] = currency
        end
    end
    self.currencies = currencies
    self:Anchor()
end

function log:RefreshCurrencyReadouts()
    if not IsWorldReady(self) then
        if self.visible then trace.Sample("currency-readouts-skipped", "reason", "world-transition") end
        return
    end
    for index, currency in ipairs(self.currencies) do
        local label = self.currencyLabels[index]
        if not label then
            local style = self.style
            label = style.Label(self.currencyGrid, CURRENCY_WIDTH - 3, CURRENCY_ROW_HEIGHT, 0, 0, 11,
                style.colors.gold, nil, true, true)
            label:SetDrawLayer(DL_TEXT)
            label:SetMouseEnabled(true)
            BindTooltip(label, function(owner)
                if IsWorldReady(self) then
                    ZO_Tooltips_ShowTextTooltip(owner, TOP, CurrencyName(owner.currency) .. ": " .. CurrencyBalance(owner.currency))
                end
            end)
            self.currencyLabels[index] = label
        end
        if currency ~= label.currency then HideTooltip(label) end
        label.currency = currency
        local column = (index - 1) % self.currencyColumns
        local row = math.floor((index - 1) / self.currencyColumns)
        self.style.Anchor(label, TOPLEFT, self.currencyGrid, column * CURRENCY_WIDTH, row * CURRENCY_ROW_HEIGHT)
        label:SetText(zo_iconFormat(GetCurrencyKeyboardIcon(currency), 14, 14) .. " " .. CurrencyBalance(currency, true))
        label:SetHidden(false)
    end
    for index = #self.currencies + 1, #self.currencyLabels do
        self.currencyLabels[index]:SetHidden(true)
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
    for _, storage in ipairs(ITEM_STORAGE) do
        local count = entry[storage.field]
        if count then
            AddTooltipLine(tooltip, storage.label .. " before pickup  ·  " .. ZO_CommaDelimitNumber(count))
        end
    end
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
    if not entry or not previous then return 0 end
    if (entry.combatSession or 0) ~= (previous.combatSession or 0) then return DIVIDER_SPACE end
    if entry.characterId and entry.characterId ~= "" and previous.characterId and previous.characterId ~= "" then
        if entry.characterId ~= previous.characterId then return DIVIDER_SPACE end
    elseif entry.character and previous.character and entry.character ~= previous.character then
        return DIVIDER_SPACE
    end
    local zone, previousZone = entry.zone, previous.zone
    if type(zone) == "string" and zone ~= "" and type(previousZone) == "string"
        and previousZone ~= "" and zone ~= previousZone then
        return DIVIDER_SPACE
    end
    return 0
end

local function NextCombatSession(entries)
    local latest = 0
    for _, entry in ipairs(entries) do
        latest = math.max(latest, tonumber(entry.combatSession) or 0)
    end
    return latest + 1
end

local function EntryHeight(entry)
    if entry and (entry.backpackCountAtPickup or entry.bankCountAtPickup or entry.craftBagCountAtPickup) then
        return ROW_HEIGHT + STORAGE_ROW_HEIGHT
    end
    return ROW_HEIGHT
end

function log:MaximumOffset()
    local height = 0
    -- Find the first reward that fits on the final page, including the gaps between rewards.
    for index = #self.viewEntries, 1, -1 do
        height = height + EntryHeight(self.viewEntries[index]) + CombatDividerSpace(self.viewEntries, index + 1)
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

local function FormatStorageCounts(entry, compact)
    local counts = {}
    for _, storage in ipairs(ITEM_STORAGE) do
        local count = entry[storage.field]
        if count then
            local number = compact and ZO_AbbreviateAndLocalizeNumber(count, 0, true) or ZO_CommaDelimitNumber(count)
            counts[#counts + 1] = storage.shortLabel .. " " .. number
        end
    end
    return table.concat(counts, "  ")
end

local function RowWidth(panelWidth)
    return panelWidth - 2 * INSET - SCROLL_WIDTH - SCROLL_GAP
end

local function LayoutRowText(row, width, showIcons)
    local nameInset = showIcons and 28 or 5
    row.name:ClearAnchors()
    row.name:SetAnchor(TOPLEFT, row.control, TOPLEFT, nameInset, 0)
    row.name:SetWidth(width - AMOUNT_WIDTH - AMOUNT_INSET - nameInset)
    row.storage:ClearAnchors()
    row.storage:SetAnchor(TOPLEFT, row.control, TOPLEFT, nameInset, ROW_HEIGHT - 1)
    local storageWidth = width - AMOUNT_INSET - nameInset
    row.storage:SetWidth(storageWidth)
    if EntryHeight(row.entry) > ROW_HEIGHT then
        local text = FormatStorageCounts(row.entry)
        if row.storage:GetStringWidth(text) > storageWidth then text = FormatStorageCounts(row.entry, true) end
        row.storage:SetText(text)
    end
    row.showIcons = showIcons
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
    local rowBottom, rowWidth = 0, RowWidth(self.width)
    for index, row in ipairs(self.rows) do
        local viewIndex = self.offset + index
        local dividerSpace = index > 1 and CombatDividerSpace(self.viewEntries, viewIndex) or 0
        local rowTop = rowBottom + dividerSpace
        local reward = self.viewEntries[viewIndex]
        local rowHeight = EntryHeight(reward)
        rowBottom = rowTop + rowHeight
        local entry = rowBottom <= self.listHeight + 1e-6 and reward or nil
        row.separator:SetHidden(not entry or dividerSpace == 0)
        local entryChanged = row.entry ~= entry
        if entryChanged then
            local hovered = ItemTooltip:GetOwner() == row.control or InformationTooltip:GetOwner() == row.control
            HideTooltip(row.control)
            row.entry = entry
            row.control:SetHidden(not entry)
            if entry then
                row.name:SetText(entry.name)
                row.amount:SetText("+" .. ZO_CommaDelimitNumber(entry.amount))
                row.control:SetHeight(rowHeight)
                row.background:SetHeight(rowHeight - 1)
                row.highlight:SetHeight(rowHeight - 1)
                row.storage:SetHidden(rowHeight == ROW_HEIGHT)
                if entry.icon and entry.icon ~= "" then row.icon:SetTexture(entry.icon) end
                local color = entry.kind == "Player XP" and colors.xp
                    or entry.kind == "Companion XP" and colors.green or colors.gold
                self.style.Color(row.amount, color)
                if hovered and self.settings.showLootTooltips then ShowEntryTooltip(row.control, entry, self.settings) end
            end
        end
        if entry then
            local y = self.listTop + rowTop
            if row.y ~= y then
                self.style.Anchor(row.control, TOPLEFT, self.face, INSET, y)
                row.y = y
            end
            local showIcons = self.settings.showLootIcons
            row.icon:SetHidden(not showIcons or not entry.icon or entry.icon == "")
            if entryChanged or row.showIcons ~= showIcons then LayoutRowText(row, rowWidth, showIcons) end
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

function log:Record(kind, name, amount, icon, detail, link, receivingBag)
    if not self.settings.recordLoot or not self.settings[RECORD_SETTINGS[kind]] then return end
    if not name or name == "" or not amount or amount <= 0 then return end
    local entry = {
        kind = kind, name = name, amount = amount, icon = icon, detail = detail, link = link,
        character = GetUnitName("player"), characterId = GetCurrentCharacterId(), zone = GetUnitZone("player"),
        timestamp = GetTimeStamp(), time = GetTimeString(), combatSession = self.combatSession,
    }
    if kind == "Item" and link and link ~= "" and IsWorldReady(self) then
        for _, storage in ipairs(ITEM_STORAGE) do
            local count = GetItemLinkInventoryCount(link, storage.scope)
            -- The slot event fires after the destination has received the pickup.
            if receivingBag and receivingBag == storage.receivingBag then count = count - amount end
            if count > 0 then entry[storage.field] = count end
        end
    end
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
    return true
end

function log:UpdateCombatState(inCombat)
    -- Start a group on entry so rewards picked up after the fight stay with it.
    if inCombat and not self.inCombat then
        self.combatSession = self.combatSession + 1
        trace.Sample("combat-group-started", "group", self.combatSession)
    end
    self.inCombat = inCombat
end

function log:ResumeInventory(inCombat)
    self:UpdateCombatState(inCombat)
    self:RefreshCurrencySelection()
    if self.visible then self:RefreshStorageReadouts() end
    trace.Sample("inventory-readouts-resumed", "currencies", #self.currencies)
end

function log:RegisterEvents()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        self:UpdateCombatState(inCombat)
    end)

    -- Use ESO's loot-history acquisition event once for items, including stacked harvests in the craft bag.
    local function RecordItem(_, bag, slot, _, _, _, change)
        if change <= 0 then return end
        local link = GetItemLink(bag, slot)
        if not link or link == "" then return end
        local detail = bag == BAG_VIRTUAL and "Craft Bag" or "Backpack"
        if IsItemStolen(bag, slot) then detail = detail .. "  ·  Stolen" end
        self:Record("Item", zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link)), change,
            GetItemLinkInfo(link), detail, link, bag)
    end
    hud.RegisterInventoryEvent(NAME, BAG_BACKPACK, RecordItem, true)
    hud.RegisterInventoryEvent(NAME, BAG_VIRTUAL, RecordItem, true)
    local function QueueStorageRefresh()
        if not self.visible then return end
        local pending = self.pendingStorageEvents
        self.pendingStorageEvents = (pending or 0) + 1
        if pending then return end
        EVENT_MANAGER:RegisterForUpdate(STORAGE_UPDATE, 50, function()
            EVENT_MANAGER:UnregisterForUpdate(STORAGE_UPDATE)
            local count = self.pendingStorageEvents
            self.pendingStorageEvents = nil
            if not count or not self.visible then return end
            if self:RefreshStorageReadouts() then
                trace.Sample("storage-readouts-refreshed", "events", count)
            else
                trace.Sample("storage-readouts-skipped", "reason", "world-transition", "events", count)
            end
        end)
    end
    for _, bag in ipairs({BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK}) do
        hud.RegisterInventoryEvent(NAME .. "Storage", bag, QueueStorageRefresh, false)
    end
    for _, event in ipairs({EVENT_INVENTORY_FULL_UPDATE, EVENT_INVENTORY_BOUGHT_BAG_SPACE,
        EVENT_INVENTORY_BOUGHT_BANK_SPACE, EVENT_OPEN_BANK}) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, QueueStorageRefresh)
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_TOOL_UPDATED, function(_, _, quest, change, icon, _, name)
        self:Record("Quest item", name, change, icon, quest)
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CURRENCY_UPDATE, function(_, currency, location, amount, previous, reason)
        if location ~= CURRENCY_LOCATION_CHARACTER and location ~= CURRENCY_LOCATION_ACCOUNT then return end
        if self.visible and self.settings.lootLogDisplayedCurrencies[currency] then self:RefreshCurrencyReadouts() end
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
    ZO_COLLECTIBLE_DATA_MANAGER:RegisterCallback("OnCollectibleNotificationNew", function(_, collectibleId)
        local collectible = ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(collectibleId)
        if collectible and self:Record("Collectible", collectible:GetFormattedName(), 1, collectible:GetIcon()) then
            trace.Event("collectible-recorded", "collectible-id", collectibleId, "visible", self.visible == true)
        end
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
    local width = RowWidth(self.width)
    local y = self.listTop + (index - 1) * ROW_HEIGHT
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
    local name = style.Label(control, width - 28 - AMOUNT_WIDTH - AMOUNT_INSET, ROW_HEIGHT, 28, 0, 12,
        colors.text, nil, false, true)
    local amount = style.Label(control, AMOUNT_WIDTH, ROW_HEIGHT, 0, 0, 12,
        colors.gold, TEXT_ALIGN_RIGHT, true, true)
    amount:ClearAnchors()
    amount:SetAnchor(TOPRIGHT, control, TOPRIGHT, -AMOUNT_INSET, 0)
    local storage = style.Label(control, width - 28 - AMOUNT_INSET, STORAGE_ROW_HEIGHT, 28, ROW_HEIGHT - 1, 10,
        colors.muted, nil, false, true)
    name:SetDrawLayer(DL_TEXT)
    amount:SetDrawLayer(DL_TEXT)
    storage:SetDrawLayer(DL_TEXT)
    storage:SetHidden(true)
    control:SetHidden(true)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseWheel", self.onWheel)
    local row = {control = control, icon = icon, name = name, amount = amount, storage = storage,
        highlight = highlight, background = background, separator = separator, y = y}
    BindTooltip(control, function(owner)
        if row.entry and self.settings.showLootTooltips then ShowEntryTooltip(owner, row.entry, self.settings) end
    end)
    return row
end

function log:UpdateInventorySections(width)
    local activeShortcuts = self.activeShortcuts
    ZO_ClearNumericallyIndexedTable(activeShortcuts)
    local hasShortcuts = false
    for _, shortcut in ipairs(self.shortcuts) do
        local enabled = self.settings.showInventoryShortcuts and self.settings[shortcut.key]
        local visible = self.cursorMode and enabled
        hasShortcuts = hasShortcuts or enabled
        shortcut.control:SetHidden(not visible)
        if visible then activeShortcuts[#activeShortcuts + 1] = shortcut.control end
    end
    local shortcutSpace = hasShortcuts and SHORTCUT_HEIGHT + SHORTCUT_GAP or 0
    self.gearTop = MANAGER_HEADER + (self.cursorMode and shortcutSpace or 0)
    local showGear = self.settings.showUpkeepGear
    self.gearTitle:SetHidden(not showGear)
    self.gearValue:SetHidden(not showGear)
    self.storageTop = self.gearTop + (showGear and READOUT_HEIGHT or 0)
    self.currencyTop = self.storageTop + 2 * READOUT_HEIGHT
    self.currencyColumns = math.max(1, math.floor((width - 2 * INSET) / CURRENCY_WIDTH))
    self.currencyGridHeight = math.ceil(#self.currencies / self.currencyColumns) * CURRENCY_ROW_HEIGHT
    self.historyTop = self.currencyTop + CURRENCY_HEADER + self.currencyGridHeight + FOOTER_GAP
    self.listTop = self.historyTop + HISTORY_HEADER
    self.preferredInventoryHeight = self.historyTop + (self.cursorMode and 0 or shortcutSpace) - SAVED_READOUT_SPACE

    self.filterButton:SetHidden(not (self.cursorMode and self.settings.showLootHistoryFilter))
    self.clear:SetHidden(not self.cursorMode)
    self.currencyPicker:SetHidden(not self.cursorMode)
    self.limitLabel:SetHidden(not self.cursorMode)
    self.limitTrack:SetHidden(not self.cursorMode)
    self.capacity:SetHidden(not self.cursorMode)
    self.expand:SetHidden(not (self.cursorMode and self.dock))
end

function log:LayoutWidth(width)
    local docked = self.dock ~= nil
    self.panel:SetWidth(width * (docked and 1 or self.style.pulseScale))
    local expandSpace = docked and EXPAND_WIDTH + FOOTER_GAP or 0
    local capacityWidth = width - 2 * INSET - 95 - expandSpace
    self.limitTrack:SetWidth(capacityWidth)
    self.capacity:SetWidth(capacityWidth)
    local panel, anchor = self.face, self.style.Anchor
    local contentWidth = width - 2 * INSET
    local shortcuts = self.activeShortcuts
    if #shortcuts > 0 then
        local buttonWidth = (contentWidth - (#shortcuts - 1) * SHORTCUT_GAP) / #shortcuts
        for index, button in ipairs(shortcuts) do
            button:SetWidth(buttonWidth)
            anchor(button, TOPLEFT, panel, INSET + (index - 1) * (buttonWidth + SHORTCUT_GAP), MANAGER_HEADER)
        end
    end
    local function AnchorReadout(title, value, y)
        anchor(title, TOPLEFT, panel, INSET + 2, y)
        anchor(value, TOPLEFT, panel, INSET + 78, y)
        value:SetWidth(contentWidth - 78)
    end
    AnchorReadout(self.gearTitle, self.gearValue, self.gearTop)
    AnchorReadout(self.bagTitle, self.bagUsage, self.storageTop)
    AnchorReadout(self.bankTitle, self.bankUsage, self.storageTop + READOUT_HEIGHT)
    anchor(self.currencyTitle, TOPLEFT, panel, INSET + 2, self.currencyTop)
    anchor(self.currencyPicker, TOPLEFT, panel, width - INSET - CURRENCY_PICKER_WIDTH, self.currencyTop + 2)
    anchor(self.currencyGrid, TOPLEFT, panel, INSET, self.currencyTop + CURRENCY_HEADER)
    self.currencyGrid:SetWidth(contentWidth)
    self.currencyGrid:SetHeight(self.currencyGridHeight)

    local filterWidth = math.min(142, contentWidth - 109 - 61 - 6)
    self.filterButton:SetWidth(filterWidth)
    anchor(self.historyTitle, TOPLEFT, panel, INSET + 2, self.historyTop + 7)
    anchor(self.filterButton, TOPLEFT, panel, width - INSET - 61 - 6 - filterWidth, self.historyTop + 8)
    anchor(self.clear, TOPLEFT, panel, width - INSET - 61, self.historyTop + 8)
    anchor(self.empty, TOPLEFT, panel, INSET, self.listTop)
    local scrollX = width - INSET - SCROLL_WIDTH
    anchor(self.scrollTrack, TOPLEFT, panel, scrollX + (SCROLL_WIDTH - SCROLL_TRACK_WIDTH) / 2, self.listTop + 2)
    anchor(self.scroll, TOPLEFT, panel, scrollX, self.listTop + 2)
    if width == self.width then return end
    self.width = width
    panel:SetWidth(width)
    self.empty:SetWidth(contentWidth)
    local rowWidth = RowWidth(width)
    for _, row in ipairs(self.rows) do
        row.control:SetWidth(rowWidth)
        row.background:SetWidth(rowWidth)
        row.highlight:SetWidth(rowWidth)
        row.separator:SetWidth(rowWidth - 2 * DIVIDER_INSET)
        LayoutRowText(row, rowWidth, self.settings.showLootIcons)
    end
end

function log:HeightScale()
    return self.panel:GetScale() * (self.dock and 1 or self.style.pulseScale)
end

function log:MaximumHeight()
    local available = self.dockHeight or self.parent:GetHeight()
    return math.max(MIN_HEIGHT + self.preferredInventoryHeight, available / self:HeightScale())
end

function log:LayoutHeight()
    local maximum = self:MaximumHeight()
    local height = maximum
    if not self.dock then
        local requested = tonumber(self.settings.lootLogHeight) or HEIGHT
        if requested ~= requested then requested = HEIGHT end
        height = math.max(MIN_HEIGHT + self.preferredInventoryHeight, math.min(maximum, requested + self.preferredInventoryHeight))
    end
    self.panel:SetHeight(height * (self.dock and 1 or self.style.pulseScale))
    local bottomSpace = self.cursorMode and FOOTER_GAP + FOOTER_HEIGHT or INSET
    local listHeight = height - self.listTop - bottomSpace
    if height == self.height and listHeight == self.listHeight then return end
    self.height, self.listHeight = height, listHeight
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
    local height = math.max(MIN_HEIGHT + self.preferredInventoryHeight,
        math.min(self:MaximumHeight(), self.height + delta / self:HeightScale()))
    if height == self.height then return end
    local savedHeight, offset = self.settings.lootLogHeight, self.offset
    self.settings.lootLogHeight = height - self.preferredInventoryHeight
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
    self.cursorMode = IsGameCameraUIModeActive()
    if dockWidth then scale = math.min(scale, dockWidth / MIN_DOCK_WIDTH) end
    local width = dockWidth and dockWidth / scale or WIDTH
    self:UpdateInventorySections(width)
    if dockWidth then
        local fittedScale = math.min(scale, self.dockHeight / (MIN_HEIGHT + self.preferredInventoryHeight))
        if fittedScale < scale then
            scale = fittedScale
            width = dockWidth / scale
            self:UpdateInventorySections(width)
        end
    else
        local availableWidth, availableHeight = parent:GetDimensions()
        if availableWidth > 0 and availableHeight > 0 then
            local pulseScale = self.style.pulseScale
            local minimumHeight = MIN_HEIGHT + self.preferredInventoryHeight
            local fittedScale = math.min(scale, availableWidth / (WIDTH * pulseScale),
                availableHeight / (minimumHeight * pulseScale))
            if fittedScale < scale then
                trace.Sample("layout-scale-limited", "viewport-width", availableWidth, "viewport-height", availableHeight,
                    "configured-scale", scale, "rendered-scale", fittedScale)
                scale = fittedScale
            end
        end
    end
    panel:SetScale(scale)
    self:LayoutWidth(width)
    self:RefreshCurrencyReadouts()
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
    self.expand:SetEnabled(not expanded)
    self.expandLabel:SetText(expanded and "Expanded" or "Expand")
    self:Anchor()
end

function log:Initialize(parent, settings, style, expand, isHudActive)
    self.settings, self.style, self.rows, self.offset = settings, style, {}, 0
    self.isHudActive = isHudActive
    self.width, self.listHeight, self.height, self.viewEntries = WIDTH, LIST_HEIGHT, nil, {}
    settings.lootLogLimit = NormalizeLimit(settings.lootLogLimit)
    if type(settings.lootLogEntries) ~= "table" then settings.lootLogEntries = {} end
    if type(settings.lootLogDisplayedCurrencies) ~= "table" then settings.lootLogDisplayedCurrencies = {[CURT_MONEY] = true} end
    self.currencies, self.currencyLabels = {}, {}
    self.entries = settings.lootLogEntries
    self.inCombat = false
    self:Trim()
    self.combatSession = NextCombatSession(self.entries)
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

    local title = style.Label(panel, 240, 28, INSET + 2, 5, 18, colors.green, nil, true, true)
    title:SetText("Inventory Manager")
    title:SetDrawLayer(DL_TEXT)
    title:SetMouseEnabled(true)
    self.historyTitle = style.Label(panel, 98, 22, INSET + 2, 7, 15, colors.green, nil, true, true)
    self.historyTitle:SetText("Loot Log")
    self.historyTitle:SetDrawLayer(DL_TEXT)
    local function CreateReadoutTitle(text)
        local label = style.Label(panel, 90, READOUT_HEIGHT, 0, 0, READOUT_FONT_SIZE, colors.green, nil, true, true)
        label:SetText(text)
        label:SetDrawLayer(DL_TEXT)
        return label
    end
    local function CreateReadoutValue()
        local label = style.Label(panel, 100, READOUT_HEIGHT, 0, 0, READOUT_FONT_SIZE, colors.text, TEXT_ALIGN_RIGHT, true, true)
        label:SetDrawLayer(DL_TEXT)
        return label
    end
    self.gearTitle, self.gearValue = CreateReadoutTitle("Gear:"), CreateReadoutValue()
    self.bagTitle, self.bagUsage = CreateReadoutTitle("Bag:"), CreateReadoutValue()
    self.bankTitle, self.bankUsage = CreateReadoutTitle("Bank:"), CreateReadoutValue()
    self.currencyTitle = CreateReadoutTitle("Currency")

    self.shortcuts, self.activeShortcuts = {}, {}
    for _, shortcut in ipairs({
        {text = "Eat", key = "showEatShortcut", consumable = "food"},
        {text = "Drink", key = "showDrinkShortcut", consumable = "drink"},
        {text = "Repair", key = "showRepairShortcut"},
    }) do
        local button, label = style.Button(panel, 80, SHORTCUT_HEIGHT, 0, 0, function()
            if shortcut.consumable then
                hud.equipmentRepair:Close()
                hud.consumables:Open(shortcut.consumable)
            else
                hud.consumables:Close()
                hud.equipmentRepair:Toggle()
            end
        end, {rounded = true, stretch = true, fontSize = 14, text = colors.green})
        label:SetText(shortcut.text)
        self.shortcuts[#self.shortcuts + 1] = {control = button, key = shortcut.key}
    end
    holder:SetHandler("OnEffectivelyHidden", function()
        hud.consumables:Close()
        hud.equipmentRepair:Close()
    end)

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
    self.empty = style.Label(panel, WIDTH - 2 * INSET, LIST_HEIGHT, INSET, HISTORY_HEADER, 12,
        colors.muted, TEXT_ALIGN_CENTER, false, true)
    self.empty:SetDrawLayer(DL_TEXT)
    self.empty:SetText("No loot recorded yet")

    self.scrollTrack = style.Backdrop(panel, SCROLL_TRACK_WIDTH, LIST_HEIGHT - 4, 0, 0,
        colors.border, colors.border)
    self.scroll = CreateSlider(style, panel, SCROLL_WIDTH, LIST_HEIGHT - 4, 0, 0, ORIENTATION_VERTICAL)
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

    self.currencyGrid = style.Control(panel, CT_CONTROL, WIDTH - 2 * INSET, CURRENCY_ROW_HEIGHT, 0, 0)
    local currencyPicker, currencyPickerLabel
    currencyPicker, currencyPickerLabel = style.Button(panel, CURRENCY_PICKER_WIDTH, CURRENCY_ROW_HEIGHT, 0, 0, function()
        if not IsWorldReady(self) then return end
        if IsMenuVisible() and GetMenuOwner() == currencyPicker then
            ClearMenu()
            return
        end
        ClearMenu()
        for _, currency in ipairs(WalletCurrencies()) do
            local menuItem = AddMenuItem(CurrencyName(currency), function(_, checked)
                settings.lootLogDisplayedCurrencies[currency] = checked or nil
                self:RefreshCurrencySelection()
            end, MENU_ADD_OPTION_CHECKBOX, "ZoFontGame")
            UpdateMenuItemState(menuItem, settings.lootLogDisplayedCurrencies[currency] == true)
        end
        ShowMenu(currencyPicker, nil, MENU_TYPE_MULTISELECT_COMBO_BOX)
    end, {rounded = true, stretch = true})
    self.currencyPicker = currencyPicker
    currencyPickerLabel:SetText("Select ▾")
    self:Anchor()
    self:RegisterEvents()
end

function log:ApplyAppearance()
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
    trace.Event("visibility-changed", "visible", visible, "saved-rewards", #self.entries)
    self.panel:SetHidden(not visible)
    if visible then
        self:RefreshStorageReadouts()
        self:RefreshCurrencyReadouts()
        self:RebuildView()
        self:Render()
    else
        if self.pendingStorageEvents then
            self.pendingStorageEvents = nil
            EVENT_MANAGER:UnregisterForUpdate(STORAGE_UPDATE)
        end
        self:StopPulse()
        self.face:SetHandler("OnUpdate", nil)
    end
end
