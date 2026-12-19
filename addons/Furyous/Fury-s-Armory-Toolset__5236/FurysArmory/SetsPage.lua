-- Fury's Armory Toolset: the Gear sets page of the window (2026.12.15.36).
--   Two tabs under the title: Variations and Gear sets. The Gear sets page lists the gear sets
--   (2026.12.18.18: one list for all your characters) under three headings, DPS, Heal and Tank. The headings are only tags to
--   keep the list in order (Albert: "it's just a organizational tag"): any set can have any tag,
--   several, or none. Click a set to see its pieces and where they are, double-click to wear it.
--   2026.12.15.41: a third tab, Groups, on the same page: a group is a list of gear sets, worn in
--   one go. mode says which of the two lists the page shows.
local A = FurysArmory

local ROW_TYPE, ROW_H = 1, 28
local GROUP_TYPE, GROUP_H = 2, 30
local win, page, list, search, locDrop, mythicDrop, footer
local tabVars, tabSets, tabGroups
local onSets = false    -- the page shows (gear sets or groups), not the variations
local mode = "sets"     -- "sets" or "groups"
local pickedId = {}     -- the id of the picked set and of the picked group, by mode
local locFilter = "all"
local buttons, heads = {}, {}
local lastSide          -- the text this page put in the side panel last

local COLUMNS = {
    { key = "name",  text = "Set",         group = "Group", x = 6,   w = 250, tip = "The name. The worn-gear mark in front: all of it is on now." },
    { key = "loc",   text = "Type",        group = "Sets",  x = 262, w = 104, tip = "A set: Armor, Jewelry, Monster or Custom (the slots it holds). A group: how many sets it holds." },
    { key = "where", text = "Where it is", x = 372, w = 210, tip = "Where its pieces are now. Your bank and storage chests are only looked at with Gear storage on." },
}
local TAGS = {
    { key = "dps",  text = "DPS" },
    { key = "heal", text = "Heal" },
    { key = "tank", text = "Tank" },
}

local function T() return A.Theme end

function A.SetsPageOn() return onSets end

------------------------------------------------------------------------------
-- The side panel
------------------------------------------------------------------------------
function A.ShowSetSide()
    if mode == "groups" then
        local group = pickedId.groups and A.Groups()[pickedId.groups]
        if group then
            lastSide = A.GroupText(group)
        else
            lastSide = ("Groups\n\n"
                .. "A group is a list of gear sets under a name: Set 1, Set 2 and so on. Wear puts all of them on in one go, with one set check for the whole outfit. Groups are the same on all your characters.\n\n"
                .. "To start: put on the gear you want, press New group, press From what I wear, name it and save. Or add the sets yourself.\n\n"
                .. "A group points at your gear sets. Change a set and every group that holds it follows.")
        end
        A.ShowText(lastSide)
        return
    end
    local set = pickedId.sets and A.Sets()[pickedId.sets]
    if set then
        lastSide = A.SetText(set)
    else
        lastSide = ("Gear sets\n\n"
            .. "A gear set is a name and the pieces for the slots you tick: Armor, Jewelry, Monster, or Custom (any 1 to 14 slots). Gear sets are one list for all your characters; each one uses its own copies of the pieces.\n\n"
            .. "To start: press New set, pick Armor, Jewelry or Monster (or tick the slots), then pick a piece. The other slots fill in with pieces of the same set you own, and you can change any of them.\n\n"
            .. "A variation can hold gear sets too: pick it on the Variations tab and press Gear sets under it.\n\n"
            .. "Double-click a set to wear it. A set check runs first, before anything moves.\n\n"
            .. "DPS, Heal and Tank are only tags to keep the list in order.")
    end
    A.ShowText(lastSide)
end

------------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------------
local function SetupRow(row, data)
    row:GetNamedChild("Name"):SetText((data.on and "|t18:18:EsoUI/Art/Inventory/inventory_icon_equipped.dds|t " or "") .. data.name)
    row:GetNamedChild("Loc"):SetText(data.locText)
    row:GetNamedChild("Where"):SetText(data.where)
    row:GetNamedChild("Pick"):SetHidden(data.id ~= pickedId[data.mode])
    row.data = data
end

local function SetupGroup(row, data)
    local name, hint, line = row:GetNamedChild("Name"), row:GetNamedChild("Hint"), row:GetNamedChild("Line")
    name:SetText(data.text)
    hint:SetText(data.hint)
    name:SetColor(T().BLUE:UnpackRGBA())
    line:SetColor(T().BLUE:UnpackRGBA())
    hint:SetColor(T().MUTED:UnpackRGBA())
end

local function PaintHeads()
    local sv = A.SV()
    local key, up = sv.setSort or "name", sv.setSortUp ~= false
    for _, col in ipairs(COLUMNS) do
        local b = heads[col.key]
        b:SetText(T().HeadText(mode == "groups" and col.group or col.text, col.key == key, not up))
        b:SetNormalFontColor((col.key == key and T().VIOLET or T().BLUE):UnpackRGBA())
        b:SetMouseOverFontColor(T().TEXT:UnpackRGBA())
    end
end

local function SortRows(rows)
    local sv = A.SV()
    local key, up = sv.setSort or "name", sv.setSortUp ~= false
    table.sort(rows, function(a, b)
        local va, vb = zo_strlower(a.name), zo_strlower(b.name)
        if key == "loc" then va, vb = a.locText, b.locText end
        if key == "where" then va, vb = T().PlainText(a.where), T().PlainText(b.where) end
        if va == vb then return zo_strlower(a.name) < zo_strlower(b.name) end
        if up then return va < vb end
        return va > vb
    end)
end

local function UpdateButtons()
    local id = pickedId[mode]
    local has = id ~= nil and (mode == "groups" and A.Groups() or A.Sets())[id] ~= nil
    for _, name in ipairs({ "Wear", "Edit", "Delete" }) do buttons[name]:SetEnabled(has) end
    buttons.New:SetText(mode == "groups" and "New group" or "New set")
    locDrop:SetHidden(mode == "groups")
end

local function FillMythic()
    local mythics = A.Mythics()
    local at, worn = A.WornMythic()
    local choices, value = { { id = "none", label = "None" } }, "none"
    for i, it in ipairs(mythics) do
        choices[#choices + 1] = { id = i, label = A.PieceInfo(it.link).name, text = A.PieceInfo(it.link).name .. "  (" .. it.where .. ")" }
        if at and A.ItemSig(it.link) == A.ItemSig(worn.link) then value = i end
    end
    T().SetDrop(mythicDrop, { prefix = "Mythic: ", choices = choices, value = value, min = 150,
        tip = "The mythic you wear, picked on its own: it goes over any gear set, in its own slot. None puts the piece of your gear set for that slot back.",
        onPick = function(id)
            if id == "none" then A.MythicOff() else A.WearMythic(mythics[id]) end
        end })
end

-- force: draw the side panel too, even when it shows something else (an armory backup).
function A.RefreshSets(force)
    if not page or not onSets or win:IsHidden() then return end
    local mine = force or lastSide == nil or A.SideShows(lastSide)
    local items = A.OwnedItems()
    local sets = mode == "groups" and A.Groups() or A.Sets()
    local rows, total, onNow = {}, 0, {}
    for id, set in pairs(sets) do
        total = total + 1
        if mode == "groups" then
            local where, on = A.GroupWhere(set, items)
            if on then onNow[#onNow + 1] = set.name end
            local names = A.GroupSetNames(set)
            rows[#rows + 1] = { mode = mode, id = id, name = set.name, tags = set.tags or {}, where = where, on = on,
                                locText = zo_strformat("<<1>> <<2>>", #names, #names == 1 and "set" or "sets"),
                                words = table.concat(names, " "), names = names }
        else
            local where, on = A.SetWhere(set, items)
            if on then onNow[#onNow + 1] = set.name end
            if locFilter == "all" or set.kind == locFilter then
                rows[#rows + 1] = { mode = mode, id = id, name = set.name, tags = set.tags or {}, where = where, on = on,
                                    locText = A.KindName(set.kind), words = "", pieces = #(set.gear or {}) }
            end
        end
    end
    rows = T().SearchRows(rows, search:GetSearch(), function(r)
        return r.name .. " " .. r.locText .. " " .. A.TagText(r) .. " " .. T().PlainText(r.words) .. " " .. T().PlainText(r.where)
    end)
    SortRows(rows)
    local data = ZO_ScrollList_GetDataList(list)
    ZO_ScrollList_Clear(list)
    local function Group(text, test, always)
        local mine = {}
        for _, r in ipairs(rows) do
            -- a set with two tags is listed under both, so each line gets its own copy
            if test(r.tags) then
                local copy = {}
                for k, v in pairs(r) do copy[k] = v end
                mine[#mine + 1] = copy
            end
        end
        if #mine == 0 and not always then return end
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(GROUP_TYPE, { text = text,
            hint = zo_strformat("<<1>> <<2>>", #mine, mode == "groups" and (#mine == 1 and "group" or "groups") or (#mine == 1 and "set" or "sets")) })
        for _, r in ipairs(mine) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r) end
    end
    for _, tag in ipairs(TAGS) do
        Group(tag.text, function(tags) return tags[tag.key] == true end, true)
    end
    Group("No tag", function(tags) return not tags.dps and not tags.heal and not tags.tank end, false)
    ZO_ScrollList_Commit(list)
    PaintHeads()

    local choices = { { id = "all", label = "All" } }
    for _, l in ipairs(A.SET_KINDS) do choices[#choices + 1] = { id = l.id, label = l.label } end
    T().SetDrop(locDrop, { prefix = "Type: ", choices = choices, value = locFilter, min = 150,
        tip = "Show only one type of set: Armor, Custom, Jewelry or Monster.",
        onPick = function(id)
            locFilter = id
            A.RefreshSets()
        end })
    FillMythic()

    table.sort(onNow)
    footer:SetText(zo_strformat("<<1>> <<2>>, the same on all your characters.  <<3>>", total,
        mode == "groups" and (total == 1 and "group" or "groups") or (total == 1 and "gear set" or "gear sets"),
        #onNow > 0 and ("On now: " .. table.concat(onNow, ", ") .. ".") or "Click a row to see it, double-click to wear it."))
    if pickedId[mode] and not sets[pickedId[mode]] then pickedId[mode] = nil end
    UpdateButtons()
    if mine then A.ShowSetSide() end
end

------------------------------------------------------------------------------
-- Row mouse
------------------------------------------------------------------------------
function A.SetRowEnter(row)
    ZO_ScrollList_MouseEnter(list, row)
    local data = row.data
    if not data then return end
    local lines = {}
    if data.mode == "groups" then
        lines[#lines + 1] = "Sets: " .. (#data.names > 0 and table.concat(data.names, ", ") or "none")
    else
        lines[#lines + 1] = "Type: " .. data.locText
        lines[#lines + 1] = zo_strformat("Pieces: <<1>>", data.pieces)
        for _, line in ipairs(A.SetPieceLines(A.Sets()[data.id])) do lines[#lines + 1] = "   " .. line end
    end
    lines[#lines + 1] = "Tags: " .. A.TagText(data)
    if data.on then lines[#lines + 1] = "All of it is on now." end
    lines[#lines + 1] = "Double-click to wear it."
    T().ShowTip(row, { title = data.name, text = table.concat(lines, "\n") })
end

function A.SetRowExit(row)
    ZO_ScrollList_MouseExit(list, row)
    T().HideTip()
end

local function WearPicked()
    local id = pickedId[mode]
    if not id then return end
    if mode == "groups" then A.WearGroup(id) else A.WearSet(id) end
end

function A.SetRowClick(row)
    local data = row.data
    if not data then return end
    pickedId[data.mode] = data.id
    A.ShowSetSide()
    ZO_ScrollList_RefreshVisible(list)
    UpdateButtons()
end

function A.SetRowDoubleClick(row)
    local data = row.data
    if not data then return end
    pickedId[data.mode] = data.id
    ZO_ScrollList_RefreshVisible(list)
    UpdateButtons()
    WearPicked()
end

-- The editor saved a set: show it picked.
function A.SetSaved(id)
    pickedId.sets = id
    A.RefreshSets(true)
    A.LockSaved(true)
    A.RefreshMarks()
end

function A.GroupSaved(id)
    pickedId.groups = id
    A.RefreshSets(true)
end

------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------
local function Delete()
    local id = pickedId[mode]
    if mode == "groups" then
        local group = id and A.Groups()[id]
        if not group then return end
        T().Confirm("Delete", "Delete the group " .. group.name .. "? Its gear sets stay. This can't be undone.", "Delete", function()
            A.Groups()[id] = nil
            A.Msg("Deleted the group " .. group.name .. ".")
            pickedId.groups = nil
            A.RefreshSets(true)
        end, nil, "danger")
        return
    end
    local set = id and A.Sets()[id]
    if not set then return end
    -- 2026.12.18.18: the variations (this character's and shared ones) and groups that hold it
    local users = {}
    local function Holds(list)
        for _, setId in ipairs(list or {}) do
            if setId == id then return true end
        end
        return false
    end
    for _, group in pairs(A.Groups()) do
        if Holds(group.list) then users[#users + 1] = group.name .. " (group)" end
    end
    for _, var in pairs(A.Char().vars) do
        if Holds(var.sets) then users[#users + 1] = var.name end
    end
    for _, var in pairs(A.Shared().vars) do
        if Holds(var.sets) then users[#users + 1] = var.name end
    end
    table.sort(users)
    local text = "Delete the gear set " .. set.name .. " for all your characters? Its pieces stay where they are. This can't be undone."
    if #users > 0 then text = text .. "\n\nIt leaves: " .. table.concat(users, ", ") .. ". Variations on your other characters drop it too." end
    T().Confirm("Delete", text, "Delete", function()
        local function Drop(list)
            for i = #(list or {}), 1, -1 do
                if list[i] == id then table.remove(list, i) end
            end
        end
        for _, group in pairs(A.Groups()) do Drop(group.list) end
        for _, var in pairs(A.Char().vars) do Drop(var.sets) end
        for _, var in pairs(A.Shared().vars) do Drop(var.sets) end
        A.Sets()[id] = nil
        local worn = A.Char().wornSets
        for loc, setId in pairs(worn) do
            if setId == id then worn[loc] = nil end
        end
        A.Msg("Deleted the gear set " .. set.name .. ".")
        pickedId.sets = nil
        A.RefreshSets(true)
    end, nil, "danger")
end

local ShowPage   -- below

local function FromWorn()
    local id = A.GroupFromWorn()
    if not id then return end
    ShowPage("groups")
    A.GroupSaved(id)
    A.LockSaved(true)
    A.RefreshMarks()
end

local BUTTONS = {
    { key = "Wear", text = "Wear", kind = "main", fn = WearPicked,
      tip = "Puts the picked set's pieces on (a group: every set of it, in one go) and leaves the rest of what you have on alone. A set check runs first, before anything moves. With Gear storage on, pieces come out of your open bank and the ones they replace go back in." },
    { key = "New", text = "New set", fn = function() if mode == "groups" then A.ShowGroupEdit(nil) else A.ShowSetEdit(nil) end end,
      tip = "Gear sets: makes a new set (a name, its slots and a piece for each). Groups: makes a new group (a name and a list of gear sets)." },
    { key = "Edit", text = "Edit", fn = function()
          local id = pickedId[mode]
          if not id then return end
          if mode == "groups" then A.ShowGroupEdit(id) else A.ShowSetEdit(id) end
      end,
      tip = "Changes the picked set (name, tags, pieces) or the picked group (name, tags, sets)." },
    { key = "Delete", text = "Delete", kind = "danger", fn = Delete,
      tip = "Deletes the picked set or group. Pieces stay where they are, and deleting a group leaves its sets." },
    { key = "Worn", text = "From what I wear", w = 160, fn = FromWorn,
      tip = "Makes a gear set for every set you have on (skipping the ones already saved) and puts them all in one group, ready to wear on any character." },
}

-- which = "vars", "sets" or "groups"
function ShowPage(which)
    local sets = which ~= "vars"
    onSets = sets
    if sets then mode = which end
    for _, control in ipairs(A.PageControls()) do control:SetHidden(sets) end
    page:SetHidden(not sets)
    T().TabActive(tabVars, which == "vars")
    T().TabActive(tabSets, which == "sets")
    T().TabActive(tabGroups, which == "groups")
    T().HideTip()
    A.HideSetWindows()
    if sets then
        A.RoleOff()   -- the role pick belongs to the Variations page
        search.edit:SetText("")
        A.RefreshSets(true)
    else
        A.RefreshWindow()
        A.SidePicked()
    end
end

function A.HideSetWindows()
    A.HideSetEdit()
    A.HideGroupEdit()
end

------------------------------------------------------------------------------
-- Building the page (called once, when the window is built)
------------------------------------------------------------------------------
local function MakeTab(name, text, width, onClick, tip)
    local tab = T().Tab(name, win)
    tab:SetDimensions(width, 30)
    tab:SetText(text)
    tab:SetHandler("OnClicked", onClick)
    tab:SetHandler("OnMouseEnter", function(self) T().ShowTip(self, tip) end)
    tab:SetHandler("OnMouseExit", function() T().HideTip() end)
    return tab
end

function A.BuildSetsPage(window)
    win = window
    tabVars = MakeTab("FurysArmoryWindowTabVars", "Variations", 110, function() ShowPage("vars") end,
        "Your variations: skills, bars, attributes, gear and champion bar, loaded as one.")
    tabVars:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 56)
    tabSets = MakeTab("FurysArmoryWindowTabSets", "Gear sets", 100, function() ShowPage("sets") end,
        "Your gear sets, the same on all your characters: worn over any variation, or held by a variation.")
    tabSets:SetAnchor(LEFT, tabVars, RIGHT, 6, 0)
    tabGroups = MakeTab("FurysArmoryWindowTabGroups", "Groups", 80, function() ShowPage("groups") end,
        "Groups of gear sets, worn in one go.")
    tabGroups:SetAnchor(LEFT, tabSets, RIGHT, 6, 0)
    T().TabActive(tabVars, true)
    T().TabActive(tabSets, false)
    T().TabActive(tabGroups, false)
    -- the base line moves over, to the right of the tabs
    local base = win:GetNamedChild("Base")
    base:ClearAnchors()
    base:SetAnchor(TOPLEFT, win, TOPLEFT, 330, 61)
    base:SetDimensions(286, 24)

    page = WINDOW_MANAGER:CreateControl("FurysArmoryWindowSets", win, CT_CONTROL)
    page:SetAnchorFill(win)
    page:SetHidden(true)

    search = T().SearchBox("FurysArmoryWindowSetsSearch", page, 300, "Search", function() A.RefreshSets() end,
        "Type part of a set's name, type, tag or where it is to show only those.")
    search:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 96)
    locDrop = T().DropDown("FurysArmoryWindowSetsLoc", page)
    locDrop:SetHeight(30)
    locDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 330, 96)
    mythicDrop = T().DropDown("FurysArmoryWindowSetsMythic", page)
    mythicDrop:SetHeight(30)
    mythicDrop:SetAnchor(TOPLEFT, win, TOPLEFT, 628, 96)

    local headBar = WINDOW_MANAGER:CreateControl("FurysArmoryWindowSetsHeads", page, CT_CONTROL)
    headBar:SetDimensions(600, 24)
    headBar:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 134)
    for _, col in ipairs(COLUMNS) do
        local b = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmoryWindowSetsHeads" .. col.key, headBar, "FurysArmoryHead")
        b:SetWidth(col.w)
        b:SetAnchor(LEFT, headBar, LEFT, col.x, 0)
        b:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        b:SetHandler("OnClicked", function()
            local sv = A.SV()
            if sv.setSort == col.key or (sv.setSort == nil and col.key == "name") then
                sv.setSort, sv.setSortUp = col.key, sv.setSortUp == false
            else
                sv.setSort, sv.setSortUp = col.key, true
            end
            A.RefreshSets()
        end)
        b:SetHandler("OnMouseEnter", function(self) T().ShowTip(self, col.tip .. " Click to sort; click again to turn the order around.") end)
        heads[col.key] = b
    end

    list = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmoryWindowSetsList", page, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 162)
    list:SetAnchor(BOTTOMRIGHT, win, BOTTOMLEFT, 612, -84)
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "FurysArmorySetRow", ROW_H, SetupRow)
    ZO_ScrollList_AddDataType(list, GROUP_TYPE, "FurysArmoryGroup", GROUP_H, SetupGroup)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")

    local prev
    for _, def in ipairs(BUTTONS) do
        local b = T().Button("FurysArmoryWindowSetsBtn" .. def.key, page, def.text, def.fn, def.tip, def.kind)
        b:SetDimensions(def.w or 104, 30)
        if prev then
            b:SetAnchor(LEFT, prev, RIGHT, 8, 0)
        else
            b:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -40)
        end
        prev = b
        buttons[def.key] = b
    end

    footer = WINDOW_MANAGER:CreateControl("FurysArmoryWindowSetsFooter", page, CT_LABEL)
    footer:SetFont("$(ANTIQUE_FONT)|15|soft-shadow-thin")
    footer:SetColor(T().MUTED:UnpackRGBA())
    footer:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    footer:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -12)
    footer:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -12)
end
