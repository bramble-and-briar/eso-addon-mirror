local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local ACCENT = P.ACCENT
local LiftContent = P.LiftContent
local NewCard = P.NewCard
local LIST_PAD = P.LIST_PAD
local CARD_PAD = P.CARD_PAD

--------------------------------------------------
-- Lists
--------------------------------------------------
local SCROLL_MIN_THUMB = 40
local CARD_GAP         = 24
local CARD_HEADER_GAP  = 8
local CARD_NAME_GAP    = 8

local function SetReleasable(texture)
    if texture and texture.SetTextureReleaseOption and RELEASE_TEXTURE_AT_ZERO_REFERENCES then
        texture:SetTextureReleaseOption(RELEASE_TEXTURE_AT_ZERO_REFERENCES)
    end
end

local function ReleaseTexture(texture)
    if texture then
        texture:SetTexture(nil)
        texture:SetHidden(true)
    end
end

local FixedList = {}
FixedList.__index = FixedList

function FixedList.New(control, template, rowHeight, rowGap, scrollTrack, scrollThumb)
    local list = setmetatable({}, FixedList)
    list.control = control
    list.template = template
    list.rowHeight = rowHeight
    list.headerHeight = rowHeight
    list.rowGap = rowGap
    list.height = rowHeight
    list.scrollTrack = scrollTrack
    list.scrollThumb = scrollThumb
    list.rows = {}
    list.entries = {}
    list.cards = {}
    list.cardOf = {}
    list.selectedIndex = 0
    list.firstIndex = 1
    list.visibleRows = 1
    list.shownRows = 0
    list.active = false
    list.canSelect = nil
    if scrollTrack then
        scrollTrack:SetEdgeColor(0, 0, 0, 0)
        scrollTrack:SetCenterColor(1, 1, 1, 0.08)
    end
    if scrollThumb then scrollThumb:SetEdgeColor(0, 0, 0, 0) end
    return list
end

function FixedList:SetRowHeights(rowHeight, headerHeight)
    self.rowHeight = rowHeight
    self.headerHeight = headerHeight or rowHeight
    self:SetHeight(self.height)
end

function FixedList:HeightOf(index)
    if self:IsSelectable(index) then return self.rowHeight end
    return self.headerHeight
end

function FixedList:GapBefore(index)
    local card, before = self.cardOf[index], self.cardOf[index - 1]
    if index < 2 or card == before then return 0 end
    if card == 0 then return CARD_NAME_GAP end
    if before == 0 then return CARD_HEADER_GAP end
    return CARD_GAP
end

function FixedList:SpanOf(index)
    return self:HeightOf(index) + self:GapBefore(index) + self.rowGap
end

function FixedList:BuildCards()
    local entries, cardOf = self.entries, self.cardOf
    for i = #cardOf, 1, -1 do cardOf[i] = nil end
    local card, first = 0, 1
    local function Close(last)
        if last < first then return end
        local changes, split = 0, nil
        for i = first + 1, last do
            if self:IsPage(i) ~= self:IsPage(i - 1) then
                changes = changes + 1
                split = i
            end
        end
        card = card + 1
        for i = first, last do
            if changes == 1 and i == split then card = card + 1 end
            cardOf[i] = card
        end
    end
    for i = 1, #entries do
        if not self:IsSelectable(i) then
            Close(i - 1)
            cardOf[i] = 0
            first = i + 1
        end
    end
    Close(#entries)
end

function FixedList:IsPage(index)
    local data = self.entries[index]
    return self.isPage ~= nil and self.isPage(data) == true
end

function FixedList:SetIsPage(callback)
    self.isPage = callback
end

function FixedList:SetShowLine(callback)
    self.showLine = callback
end

function FixedList:LastFitting(first)
    local count = #self.entries
    local used = 0
    local last = first - 1
    for i = first, count do
        local h = self:SpanOf(i)
        if used + h - self.rowGap > self.height and i > first then break end
        used = used + h
        last = i
    end
    return last
end

function FixedList:SetCanSelect(callback)
    self.canSelect = callback
end

function FixedList:IsSelectable(index)
    local data = self.entries[index]
    if data == nil then return false end
    if self.canSelect then return self.canSelect(data) == true end
    return true
end

function FixedList:FindSelectable(index, step)
    local count = #self.entries
    while index >= 1 and index <= count do
        if self:IsSelectable(index) then return index end
        index = index + step
    end
    return nil
end

function FixedList:SetSetup(setup)
    self.setup = setup
end

function FixedList:SetOnRowCreated(callback)
    self.onRowCreated = callback
end

function FixedList:SetOnSelectedDataChangedCallback(callback)
    self.onSelected = callback
end

function FixedList:EnsureRow(index)
    local row = self.rows[index]
    if row then return row end
    row = WINDOW_MANAGER:CreateControlFromVirtual(self.control:GetName() .. "Row" .. index, self.control, self.template)
    row:SetHidden(true)
    if self.onRowCreated then self.onRowCreated(row) end
    LiftContent(row)
    self.rows[index] = row
    return row
end

function FixedList:SetHeight(height)
    self.height = height
    self.control:SetHeight(height)
    local count = math.floor((height + self.rowGap) / (self.rowHeight + self.rowGap))
    if count < 1 then count = 1 end
    self.visibleRows = count
    self:KeepSelectionVisible()
    self:RefreshVisible()
end

function FixedList:Clear()
    for i = #self.entries, 1, -1 do
        self.entries[i] = nil
    end
    self.selectedIndex = 0
    self.firstIndex = 1
end

function FixedList:AddEntry(data)
    self.entries[#self.entries + 1] = data
end

function FixedList:FireSelected()
    if self.onSelected then
        self.onSelected(self, self.entries[self.selectedIndex])
    end
end

function FixedList:Commit()
    self:BuildCards()
    self.selectedIndex = self:FindSelectable(1, 1) or 0
    self.firstIndex = 1
    self:RefreshVisible()
    self:FireSelected()
end

function FixedList:GetNumItems()
    return #self.entries
end

function FixedList:GetSelectedIndex()
    return self.selectedIndex
end

function FixedList:GetSelectedData()
    return self.entries[self.selectedIndex]
end

function FixedList:Activate()
    if self.active then return end
    self.active = true
    self:RefreshVisible()
end

function FixedList:Deactivate()
    if not self.active then return end
    self.active = false
    self:RefreshVisible()
end

function FixedList:KeepSelectionVisible()
    local count = #self.entries
    local selected = self.selectedIndex
    if selected < 1 or count == 0 then
        self.firstIndex = 1
        return
    end
    local first = self.firstIndex
    if first < 1 then first = 1 end
    if selected < first then
        first = selected
    elseif self:LastFitting(first) < selected then
        first = selected
        local used = self:SpanOf(selected)
        while first > 1 do
            local h = self:SpanOf(first - 1)
            if used + h - self.rowGap > self.height then break end
            used = used + h
            first = first - 1
        end
    end
    if selected > 1 and selected == first and not self:IsSelectable(selected - 1) then
        first = selected - 1
        while first < selected and self:LastFitting(first) < selected do
            first = first + 1
        end
    end
    local maxFirst = count
    local used = self:SpanOf(count)
    while maxFirst > 1 do
        local h = self:SpanOf(maxFirst - 1)
        if used + h - self.rowGap > self.height then break end
        used = used + h
        maxFirst = maxFirst - 1
    end
    if first > maxFirst then first = maxFirst end
    if first < 1 then first = 1 end
    self.firstIndex = first
end

function FixedList:SetSelectedIndexWithoutAnimation(index)
    local count = #self.entries
    if count == 0 then return end
    if index < 1 then index = 1 end
    if index > count then index = count end
    index = self:FindSelectable(index, 1) or self:FindSelectable(index, -1)
    if not index then return end
    local changed = index ~= self.selectedIndex
    self.selectedIndex = index
    self:KeepSelectionVisible()
    self:RefreshVisible()
    if changed then self:FireSelected() end
end

function FixedList:Move(delta)
    local index = self:FindSelectable(self.selectedIndex + delta, delta > 0 and 1 or -1)
    if not index then return false end
    self:SetSelectedIndexWithoutAnimation(index)
    PlaySound(delta > 0 and SOUNDS.GAMEPAD_MENU_DOWN or SOUNDS.GAMEPAD_MENU_UP)
    return true
end

function FixedList:RefreshScrollBar()
    local track, thumb = self.scrollTrack, self.scrollThumb
    if not (track and thumb) then return end
    local count = #self.entries
    local shown = self.shownRows
    if count == 0 or shown >= count then
        track:SetHidden(true)
        thumb:SetHidden(true)
        return
    end
    local trackH = self.height
    track:SetHeight(trackH)
    local thumbH = math.floor(trackH * shown / count + 0.5)
    if thumbH < SCROLL_MIN_THUMB then thumbH = SCROLL_MIN_THUMB end
    if thumbH > trackH then thumbH = trackH end
    local range = count - shown
    local pos = (self.firstIndex - 1) / range
    if pos > 1 then pos = 1 end
    if pos < 0 then pos = 0 end
    thumb:SetHeight(thumbH)
    thumb:ClearAnchors()
    thumb:SetAnchor(TOP, track, TOP, 0, math.floor((trackH - thumbH) * pos + 0.5))
    thumb:SetCenterColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    track:SetHidden(false)
    thumb:SetHidden(false)
end

function FixedList:PlaceCard(slot, firstRow, lastRow)
    local card = self.cards[slot]
    if not card then
        card = NewCard(self.control:GetName() .. "Card" .. slot, self.control)
        self.cards[slot] = card
    end
    card:ClearAnchors()
    card:SetAnchor(TOPLEFT, firstRow, TOPLEFT, -LIST_PAD, -CARD_PAD)
    card:SetAnchor(BOTTOMRIGHT, lastRow, BOTTOMRIGHT, LIST_PAD, CARD_PAD)
    card:SetHidden(false)
end

function FixedList:RefreshVisible()
    local setup = self.setup
    local first = self.firstIndex
    local last = self:LastFitting(first)
    local y = 0
    local slot = 0
    local cards = 0
    local cardRow
    for dataIndex = first, last do
        local data = self.entries[dataIndex]
        if data then
            slot = slot + 1
            local row = self:EnsureRow(slot)
            local h = self:HeightOf(dataIndex)
            if dataIndex > first then y = y + self:GapBefore(dataIndex) end
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, self.control, TOPLEFT, 0, y)
            row:SetHeight(h)
            row:SetHidden(false)
            setup(row, data, dataIndex == self.selectedIndex, false, true, self.active)
            y = y + h + self.rowGap
            local card = self.cardOf[dataIndex]
            if card and card > 0 then
                if dataIndex == first or self.cardOf[dataIndex - 1] ~= card then cardRow = row end
                if dataIndex == last or self.cardOf[dataIndex + 1] ~= card then
                    cards = cards + 1
                    self:PlaceCard(cards, cardRow, row)
                elseif self.showLine and dataIndex ~= self.selectedIndex and dataIndex + 1 ~= self.selectedIndex then
                    self.showLine(row, self.rowGap)
                end
            end
        end
    end
    for i = cards + 1, #self.cards do
        self.cards[i]:SetHidden(true)
    end
    for i = slot + 1, #self.rows do
        self.rows[i]:SetHidden(true)
    end
    self.shownRows = slot
    self:RefreshScrollBar()
end

function FixedList:RefreshPointer()
end

function FixedList:Release(releaseRow)
    self:Clear()
    for i = 1, #self.rows do
        local row = self.rows[i]
        row:SetHidden(true)
        if releaseRow then releaseRow(row) end
    end
    for i = 1, #self.cards do self.cards[i]:SetHidden(true) end
    if self.scrollTrack then self.scrollTrack:SetHidden(true) end
    if self.scrollThumb then self.scrollThumb:SetHidden(true) end
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.SetReleasable = SetReleasable
P.ReleaseTexture = ReleaseTexture
P.FixedList = FixedList
