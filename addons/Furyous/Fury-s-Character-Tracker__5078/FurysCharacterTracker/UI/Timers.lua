-- Research timers (/fct timers): every research slot on the account being viewed, one line each.
-- Finished and idle slots come first (those need you), then running research, soonest first.
local CT = FurysCharacterTracker
local Timers = {}
CT.Timers = Timers

local ROW_TYPE = 1
local UPDATE_MS = 30000
local T = CT.Theme                    -- Fury Night colors and fonts (LibFury)
local AMBER = T.RGB.WARN              -- needs you: done or idle
local TEXT = T.RGB.TEXT
local DIM = T.RGB.MUTED

local function Paint(label, text, rgb)
    label:SetText(text or "")
    label:SetColor(rgb[1], rgb[2], rgb[3], 1)
end

local function SetupRow(control, row)
    local text = CT.Pages.TimerRow(row, GetTimeStamp())
    local rgb = text.waiting and AMBER or TEXT
    CT.ThemeRow(control, "FurysCharacterTracker_TimerRow")
    control:GetNamedChild("Stripe"):SetHidden(not row.stripe)
    Paint(control:GetNamedChild("Name"), text.name, TEXT)
    Paint(control:GetNamedChild("Craft"), text.craft, TEXT)
    Paint(control:GetNamedChild("Item"), text.item, rgb)
    Paint(control:GetNamedChild("Trait"), text.trait, rgb)
    Paint(control:GetNamedChild("Left"), text.left, rgb)
    Paint(control:GetNamedChild("Ends"), text.ends, text.waiting and AMBER or DIM)
end

function Timers:Build()
    if self.list then return end
    SCENE_MANAGER:RegisterTopLevel(FurysCharacterTracker_Timers, false)
    self.list = FurysCharacterTracker_TimersList
    ZO_ScrollList_AddDataType(self.list, ROW_TYPE, "FurysCharacterTracker_TimerRow", 26, SetupRow)

    local header = FurysCharacterTracker_TimersHeader
    local titles = { { "Name", GetString(FURYSCHARACTERTRACKER_CHARACTER_2) }, { "Craft", GetString(FURYSCHARACTERTRACKER_CRAFT) }, { "Item", GetString(FURYSCHARACTERTRACKER_ITEM_2) }, { "Trait", GetString(FURYSCHARACTERTRACKER_TRAIT_2) }, { "Left", GetString(FURYSCHARACTERTRACKER_TIME_LEFT) }, { "Ends", GetString(FURYSCHARACTERTRACKER_FINISHES) } }
    -- 2026.12.11.01 (list standard): every heading sorts (click again to turn it around, a third
    -- click goes back to "needs you first"), and a search box sits in the title bar.
    self.heads = {}
    for _, title in ipairs(titles) do
        local label = header:GetNamedChild(title[1])
        label:SetFont(T.FONT_HEADER)
        Paint(label, title[2], T.RGB.BLUE)
        label:SetMouseEnabled(true)
        label:SetHandler("OnMouseUp", function(_, _, upInside)
            if upInside then self:ClickSort(title[1]) end
        end)
        T.Tip(label, GetString(FURYSCHARACTERTRACKER_CLICK_TO_SORT_BY_THIS_COLUMN_2))
        self.heads[title[1]] = { label = label, text = title[2] }
    end
    self.search = T.SearchBox("FurysCharacterTracker_TimersSearch", FurysCharacterTracker_Timers, 220, GetString(FURYSCHARACTERTRACKER_SEARCH),
        function() self:Refresh() end, GetString(FURYSCHARACTERTRACKER_TYPE_PART_OF_A_CHARACTER_CRAFT))
    self.search:SetAnchor(TOPRIGHT, FurysCharacterTracker_Timers, TOPRIGHT, -52, 12)
    FurysCharacterTracker_TimersLegend:SetText(GetString(FURYSCHARACTERTRACKER_AMBER_NEEDS_YOU_DONE_OR_IDLE))

    local pos = CT.sv.timersWindow
    if pos then
        FurysCharacterTracker_Timers:ClearAnchors()
        FurysCharacterTracker_Timers:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    end
end

function Timers.SavePosition()
    CT.sv.timersWindow = { x = FurysCharacterTracker_Timers:GetLeft(), y = FurysCharacterTracker_Timers:GetTop() }
end

local SORT_FIELD = { Name = "name", Craft = "craft", Item = "item", Trait = "trait" }

function Timers:ClickSort(key)
    local sort = CT.sv.timersSort
    if not sort or sort.key ~= key then
        CT.sv.timersSort = { key = key }
    elseif not sort.desc then
        sort.desc = true
    else
        CT.sv.timersSort = nil
    end
    self:Refresh()
end

function Timers:Refresh()
    if not self.list then return end
    local now = GetTimeStamp()
    local rows = CT.Research.Rows(CT.Data(), now)
    rows = T.SearchRows(rows, self.search:GetSearch(), function(row)
        local text = CT.Pages.TimerRow(row, now)
        return table.concat({ text.name or "", text.craft or "", text.item or "", text.trait or "", text.left or "" }, " ")
    end)
    local sort = CT.sv.timersSort
    if sort then
        local field = SORT_FIELD[sort.key]
        rows = T.SortRows(rows, function(row)
            if field then return CT.Pages.TimerRow(row, now)[field] end
            return row.kind == "timer" and (row.endsAt - now) or 0   -- Time left and Finishes: by the clock
        end, sort.desc)
    end
    for key, head in pairs(self.heads) do
        head.label:SetText(T.HeadText(head.text, sort ~= nil and sort.key == key, sort ~= nil and sort.desc))
    end
    ZO_ScrollList_Clear(self.list)
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    for i, row in ipairs(rows) do
        row.stripe = (i % 2 == 0)
        scrollData[#scrollData + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, row)
    end
    ZO_ScrollList_Commit(self.list)
    FurysCharacterTracker_TimersSubtitle:SetText(CT.ViewLabel())
    local searching = self.search:GetSearch() ~= ""
    FurysCharacterTracker_TimersSummary:SetText((searching and #rows == 0) and (GetString(FURYSCHARACTERTRACKER_NOTHING_FITS_THE_SEARCH)) or CT.Pages.TimersSummary(rows))
    FurysCharacterTracker_TimersHeader:SetHidden(#rows == 0 and not searching)
end

function Timers:Show()
    self:Build()
    self:Refresh()
    SCENE_MANAGER:ShowTopLevel(FurysCharacterTracker_Timers)
    CT.Raise(FurysCharacterTracker_Timers)
    EVENT_MANAGER:RegisterForUpdate(CT.name .. "Timers", UPDATE_MS, function()
        -- Closed some other way (Esc)? Stop counting.
        if FurysCharacterTracker_Timers:IsHidden() then EVENT_MANAGER:UnregisterForUpdate(CT.name .. "Timers") else self:Refresh() end
    end)
end

function Timers:Hide()
    EVENT_MANAGER:UnregisterForUpdate(CT.name .. "Timers")
    SCENE_MANAGER:HideTopLevel(FurysCharacterTracker_Timers)
end

function Timers:Toggle()
    if FurysCharacterTracker_Timers:IsHidden() then self:Show() else self:Hide() end
end

function Timers:RefreshIfShown()
    if not FurysCharacterTracker_Timers:IsHidden() then self:Refresh() end
end
