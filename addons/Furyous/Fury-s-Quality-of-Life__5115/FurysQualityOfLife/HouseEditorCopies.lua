-- Fury's Quality of Life - House editor, Other house tab: save the group or the whole house as a copy,
-- place a copy in any house.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local Btn, Choice, Label, Num, Row = U.Btn, U.Choice, U.Label, U.Num, U.Row
local Changed, RefusedWhy, Say, Start, Status = U.Changed, U.RefusedWhy, U.Say, U.Start, U.Status

local NAME, MOST_ROWS = U.NAME, U.MOST_ROWS

-- Other house tab: save the group or the whole house as a copy, place a copy in any house
local function HouseName(houseId)
    return zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(GetCollectibleIdForHouse(houseId)))
end

local function CopyText(entry)
    return zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_BACKUP_LINE), entry.name, HouseName(entry.house), entry.n)
end

-- "The same spots" is only a choice in the kind of house the copy comes from.
local function CopyWhereChoices(entry)
    local list = { { id = "front", label = Text(SI_FURYSQUALITYOFLIFE_HE_PLACE_FRONT) },
        { id = "me", label = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_AROUND) } }
    if entry and entry.house == GetCurrentZoneHouseId() then
        list[3] = { id = "same", label = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_SAME) }
    end
    return list
end

-- The rings on the floor are a promise: while they show, the copy goes exactly there.
local function CopySpots()
    local tab = U.win.tabs.copies
    if tab.spots and HE.Marks.HasPreview() then return tab.spots end
    return HE.CopySpots(tab.pick, tab.where)
end

local function ShowCopyPreview()
    local tab = U.win.tabs.copies
    tab.spots = HE.CopySpots(tab.pick, tab.where)
    HE.Marks.Preview(tab.spots)
    Status(Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW_ON))
end

-- What the picked copy needs, one line per kind, the missing ones first and in color.
local function NeedsText(plan)
    local lines = {}
    for i = 1, math.min(#plan.needs, MOST_ROWS) do
        local kind = plan.needs[i]
        local line = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_NEED), kind.name, math.min(kind.have, kind.need), kind.need)
        lines[i] = kind.have < kind.need and QOL.Theme.WARN:Colorize(line) or line
    end
    if #plan.needs > MOST_ROWS then
        lines[#lines + 1] = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_AND_MORE), #plan.needs - MOST_ROWS)
    end
    return table.concat(lines, "\n")
end

local FillCopies   -- below

local function PickCopy(entry)
    U.win.tabs.copies.pick = entry
    HE.Marks.Preview(nil)
    FillCopies()
end

local function FillSource(tab)
    QOL.Theme.SetDrop(tab.what, { prefix = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_WHAT) .. " ",
        choices = { { id = "group", label = Text(SI_FURYSQUALITYOFLIFE_HE_MOVES_GROUP) },
            { id = "house", label = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_HOUSE) } },
        value = tab.source, tip = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_WHAT_TIP),
        onPick = function(v) tab.source = v; FillCopies() end })
end

-- The saved copies: keeps the picked one, or picks the first.
local function FillPick(tab, copies)
    local choices, picked = {}, nil
    for i, entry in ipairs(copies) do
        choices[i] = { id = i, label = CopyText(entry) }
        if entry == tab.pick then picked = i end
    end
    if not picked and #copies > 0 then picked = 1 end
    tab.pick = copies[picked]
    if #choices == 0 then choices[1] = { id = 0, label = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_NONE) } end
    return choices, picked or 0
end

local function FillWhere(tab)
    local places = CopyWhereChoices(tab.pick)
    tab.where = Choice(places, tab.where).id
    QOL.Theme.SetDrop(tab.place, { prefix = Text(SI_FURYSQUALITYOFLIFE_HE_PLACE) .. ": ", choices = places, value = tab.where,
        tip = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_WHERE_TIP),
        onPick = function(v)
            tab.where = v
            if HE.Marks.HasPreview() then ShowCopyPreview() end
            FillCopies()
        end })
end

local function FillNeeds(tab)
    if not tab.pick then
        tab.count:SetText("")
        tab.list:SetText("")
        return
    end
    if U.bagsStale or not tab.stock then
        local _, stock = HE.BagKinds()
        tab.stock, U.bagsStale = stock, false
    end
    local plan = HE.CopyPlan(CopySpots(), tab.stock)
    tab.count:SetText(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_READY), #plan.moves, tab.pick.n))
    tab.list:SetText(NeedsText(plan))
end

FillCopies = function()
    local tab = U.win.tabs.copies
    local copies = HE.Copies()
    local choices, picked = FillPick(tab, copies)
    FillSource(tab)
    QOL.Theme.SetDrop(tab.drop, { choices = choices, value = picked, tip = Text(SI_FURYSQUALITYOFLIFE_HE_COPY_PICK_TIP),
        onPick = function(v) PickCopy(copies[v]) end })
    FillWhere(tab)
    FillNeeds(tab)
end

local function SaveCopy()
    local tab = U.win.tabs.copies
    local list = HE.group
    if tab.source == "house" then list = HE.AllPlaced() else HE.Clean() end
    if #list == 0 then
        Status(Text(tab.source == "house" and SI_FURYSQUALITYOFLIFE_HE_COPY_EMPTY or SI_FURYSQUALITYOFLIFE_HE_NO_GROUP))
        return
    end
    local name = zo_strtrim(tab.name:GetText())
    if name == "" then name = QOL.Theme.DateTime(GetTimeStamp()) end
    local entry = HE.SaveCopy(name, list)
    tab.name:SetText("")
    PickCopy(entry)
    Status(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_SAVED), entry.n))
end

-- What was placed is the group now, so the whole copy can be nudged or turned together.
local function CopyDone(moves)
    return function(_, failed)
        HE.group = {}
        for _, m in ipairs(moves) do
            if HE.Placed(m.newId) then HE.group[#HE.group + 1] = m.newId end
        end
        local text = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_DONE), #HE.group, #moves)
        if failed > 0 then text = text .. RefusedWhy() end
        Say(text)
        Changed()
    end
end

-- Why the picked copy can't be placed here, or nil.
local function WhyNot(tab)
    if not tab.pick then return SI_FURYSQUALITYOFLIFE_HE_COPY_NONE end
    if not IsOwnerOfCurrentHouse() then return SI_FURYSQUALITYOFLIFE_HE_COPY_OWNER end
    return nil
end

local function PlaceCopy()
    local tab = U.win.tabs.copies
    local why = WhyNot(tab)
    if why then
        Status(Text(why))
        return
    end
    local _, stock = HE.BagKinds()
    local plan = HE.CopyPlan(CopySpots(), stock)
    if #plan.moves == 0 then
        Status(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_NOTHING))
        return
    end
    local lines = { zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_ASK), CopyText(tab.pick)), "",
        zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_COME), #plan.moves) }
    if #plan.moves < tab.pick.n then
        lines[#lines + 1] = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_SKIPPED), tab.pick.n - #plan.moves)
    end
    QOL.Theme.Confirm(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_PLACE), table.concat(lines, "\n"),
        Text(SI_FURYSQUALITYOFLIFE_HE_COPY_PLACE), function() Start(plan.moves, true, CopyDone(plan.moves)) end)
end

local function ToggleCopyPreview()
    if HE.Marks.HasPreview() then
        HE.Marks.Preview(nil)
        Status("")
    elseif U.win.tabs.copies.pick then
        ShowCopyPreview()
    else
        Status(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_NONE))
    end
end

local function DeleteCopy()
    local entry = U.win.tabs.copies.pick
    if not entry then return end
    QOL.Theme.Confirm(Text(SI_FURYSQUALITYOFLIFE_HE_DELETE),
        zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_COPY_DELETE_ASK), CopyText(entry)), Text(SI_FURYSQUALITYOFLIFE_HE_DELETE), function()
            HE.DeleteCopy(entry)
            PickCopy(nil)
        end)
end

function U.makers.copies(tab)
    local T = QOL.Theme
    local p = tab.control
    tab.source, tab.where = "group", "front"
    U.WideLabel(NAME .. "CopIntro", p, 0, T.FONT_BODY, T.SUB, Text(SI_FURYSQUALITYOFLIFE_HE_COPY_INTRO))
    tab.what = T.DropDown(NAME .. "CopWhat", p)
    tab.name = Num(NAME .. "CopName", p, 220, Text(SI_FURYSQUALITYOFLIFE_HE_COPY_NAME_TIP))
    tab.name:SetMaxInputChars(30)
    Row(p, 0, 116, tab.what, tab.name)
    local save = Btn(NAME .. "CopSave", p, Text(SI_FURYSQUALITYOFLIFE_HE_COPY_SAVE), Text(SI_FURYSQUALITYOFLIFE_HE_COPY_SAVE_TIP), SaveCopy)
    Row(p, 0, 152, save)
    tab.drop = T.DropDown(NAME .. "CopDrop", p)
    Row(p, 0, 204, tab.drop)
    tab.place = T.DropDown(NAME .. "CopWhere", p)
    Row(p, 0, 240, tab.place)
    local go = Btn(NAME .. "CopPlace", p, Text(SI_FURYSQUALITYOFLIFE_HE_COPY_PLACE),
        Text(SI_FURYSQUALITYOFLIFE_HE_COPY_PLACE_TIP), PlaceCopy)
    local preview = Btn(NAME .. "CopPreview", p, Text(SI_FURYSQUALITYOFLIFE_HE_PREVIEW), Text(SI_FURYSQUALITYOFLIFE_HE_COPY_PREVIEW_TIP),
        ToggleCopyPreview)
    local delete = Btn(NAME .. "CopDelete", p, Text(SI_FURYSQUALITYOFLIFE_HE_DELETE),
        Text(SI_FURYSQUALITYOFLIFE_HE_COPY_DELETE_TIP), DeleteCopy)
    Row(p, 0, 276, go, preview, delete)
    tab.count = Label(NAME .. "CopCount", p, T.FONT_BOLD, T.TEXT)
    tab.count:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 322)
    tab.list = U.ScrollText(NAME .. "Cop", p, 350, T.FONT_SMALL, T.SUB)
    tab.Fill = FillCopies
end
