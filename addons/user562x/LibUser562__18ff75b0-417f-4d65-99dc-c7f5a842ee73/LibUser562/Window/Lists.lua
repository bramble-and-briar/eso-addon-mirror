local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local ACCENT = P.ACCENT
local LiftContent = P.LiftContent

--------------------------------------------------
-- Lists
--------------------------------------------------
local SCROLL_MIN_THUMB = 40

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

function FixedList:LastFitting(first)
    local count = #self.entries
    local used = 0
    local last = first - 1
    for i = first, count do
        local h = self:HeightOf(i)
        if used + h > self.height and i > first then break end
        used = used + h + self.rowGap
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
        local used = self:HeightOf(selected) + self.rowGap
        while first > 1 do
            local h = self:HeightOf(first - 1)
            if used + h > self.height then break end
            used = used + h + self.rowGap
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
    local used = self:HeightOf(count) + self.rowGap
    while maxFirst > 1 do
        local h = self:HeightOf(maxFirst - 1)
        if used + h > self.height then break end
        used = used + h + self.rowGap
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

function FixedList:RefreshVisible()
    local setup = self.setup
    local first = self.firstIndex
    local last = self:LastFitting(first)
    local y = 0
    local slot = 0
    for dataIndex = first, last do
        local data = self.entries[dataIndex]
        if data then
            slot = slot + 1
            local row = self:EnsureRow(slot)
            local h = self:HeightOf(dataIndex)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, self.control, TOPLEFT, 0, y)
            row:SetHeight(h)
            row:SetHidden(false)
            setup(row, data, dataIndex == self.selectedIndex, false, true, self.active)
            y = y + h + self.rowGap
        end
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
    if self.scrollTrack then self.scrollTrack:SetHidden(true) end
    if self.scrollThumb then self.scrollThumb:SetHidden(true) end
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.SetReleasable = SetReleasable
P.ReleaseTexture = ReleaseTexture
P.FixedList = FixedList
