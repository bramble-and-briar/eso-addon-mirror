local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local PANE_CATEGORIES = P.PANE_CATEGORIES
local PANE_SETTINGS = P.PANE_SETTINGS
local ACCENT = P.ACCENT
local POINTER_TEXTURE = P.POINTER_TEXTURE
local POINTER_SIZE = P.POINTER_SIZE
local POINTER_INSET = P.POINTER_INSET
local LiftContent = P.LiftContent

--------------------------------------------------
-- Lists
--------------------------------------------------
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

function FixedList.New(control, template, rowHeight, rowGap, upArrow, downArrow)
    local list = setmetatable({}, FixedList)
    list.control = control
    list.template = template
    list.rowHeight = rowHeight
    list.rowGap = rowGap
    list.upArrow = upArrow
    list.downArrow = downArrow
    list.rows = {}
    list.entries = {}
    list.selectedIndex = 0
    list.firstIndex = 1
    list.visibleRows = 1
    list.active = false
    list.canSelect = nil
    local name = control:GetName() .. "Pointer"
    local pointer = GetControl(name) or WINDOW_MANAGER:CreateControl(name, control, CT_TEXTURE)
    pointer:SetTexture(POINTER_TEXTURE)
    pointer:SetDimensions(POINTER_SIZE, POINTER_SIZE)
    pointer:SetDrawLevel(10)
    pointer:SetHidden(true)
    list.pointer = pointer
    return list
end

function FixedList:RefreshPointer()
    local pointer = self.pointer
    if not pointer then return end
    local controlling = self.active
    if S.pane ~= nil then
        controlling = (self == S.categoryList and S.pane == PANE_CATEGORIES)
            or (self == S.settingsList and S.pane == PANE_SETTINGS)
    end
    local slot = self.selectedIndex - self.firstIndex + 1
    local row = controlling and slot >= 1 and slot <= self.visibleRows and self.rows[slot]
    if not row or row:IsHidden() then
        pointer:SetHidden(true)
        return
    end
    pointer:ClearAnchors()
    pointer:SetAnchor(LEFT, row, LEFT, POINTER_INSET, 0)
    pointer:SetColor(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    pointer:SetHidden(false)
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
    row:ClearAnchors()
    row:SetAnchor(TOPLEFT, self.control, TOPLEFT, 0, (index - 1) * (self.rowHeight + self.rowGap))
    row:SetHidden(true)
    if self.onRowCreated then self.onRowCreated(row) end
    LiftContent(row)
    self.rows[index] = row
    return row
end

function FixedList:SetHeight(height)
    self.control:SetHeight(height)
    local count = math.floor((height + self.rowGap) / (self.rowHeight + self.rowGap))
    if count < 1 then count = 1 end
    for i = count + 1, #self.rows do
        self.rows[i]:SetHidden(true)
    end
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
    local selected = self.selectedIndex
    if selected < 1 then
        self.firstIndex = 1
        return
    end
    if selected < self.firstIndex then
        self.firstIndex = selected
    elseif selected >= self.firstIndex + self.visibleRows then
        self.firstIndex = selected - self.visibleRows + 1
    end
    if selected > 1 and selected == self.firstIndex and not self:IsSelectable(selected - 1) then
        self.firstIndex = selected - 1
    end
    local maxFirst = #self.entries - self.visibleRows + 1
    if maxFirst < 1 then maxFirst = 1 end
    if self.firstIndex > maxFirst then self.firstIndex = maxFirst end
    if self.firstIndex < 1 then self.firstIndex = 1 end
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

function FixedList:RefreshVisible()
    local setup = self.setup
    local first = self.firstIndex
    for i = 1, self.visibleRows do
        local dataIndex = first + i - 1
        local data = self.entries[dataIndex]
        if data then
            local row = self:EnsureRow(i)
            row:SetHidden(false)
            setup(row, data, dataIndex == self.selectedIndex, false, true, self.active)
        else
            local row = self.rows[i]
            if row then row:SetHidden(true) end
        end
    end
    if self.upArrow then self.upArrow:SetHidden(first <= 1) end
    if self.downArrow then self.downArrow:SetHidden(first + self.visibleRows - 1 >= #self.entries) end
    self:RefreshPointer()
end

function FixedList:Release(releaseRow)
    self:Clear()
    for i = 1, #self.rows do
        local row = self.rows[i]
        row:SetHidden(true)
        if releaseRow then releaseRow(row) end
    end
    if self.upArrow then self.upArrow:SetHidden(true) end
    if self.downArrow then self.downArrow:SetHidden(true) end
    if self.pointer then self.pointer:SetHidden(true) end
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.SetReleasable = SetReleasable
P.ReleaseTexture = ReleaseTexture
P.FixedList = FixedList
