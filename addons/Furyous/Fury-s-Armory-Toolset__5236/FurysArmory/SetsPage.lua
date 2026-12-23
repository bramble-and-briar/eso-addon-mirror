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
    { key = "name",  text = GetString(SI_FURYSARMORY_SET_3),         group = GetString(SI_FURYSARMORY_GROUP_4), x = 6,   w = 250, tip = GetString(SI_FURYSARMORY_THE_NAME_THE_WORN_GEAR_MARK) },
    { key = "loc",   text = GetString(SI_FURYSARMORY_TYPE_2),        group = GetString(SI_FURYSARMORY_SETS_HEAD), x = 262, w = 104, tip = GetString(SI_FURYSARMORY_A_SET_ARMOR_JEWELRY_MONSTER_OR) },
    { key = "where", text = GetString(SI_FURYSARMORY_WHERE_IT_IS), x = 372, w = 210, tip = GetString(SI_FURYSARMORY_WHERE_ITS_PIECES_ARE_NOW_YOUR) },
}
local TAGS = {
    { key = "dps",  text = "DPS" },
    { key = "heal", text = GetString(SI_FURYSARMORY_HEAL) },
    { key = "tank", text = GetString(SI_LIBFURY_W_TANK) },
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
            lastSide = (GetString(SI_FURYSARMORY_GROUPS)
                .. GetString(SI_FURYSARMORY_A_GROUP_IS_A_LIST_OF)
                .. GetString(SI_FURYSARMORY_TO_START_PUT_ON_THE_GEAR)
                .. GetString(SI_FURYSARMORY_A_GROUP_POINTS_AT_YOUR_GEAR))
        end
        A.ShowText(lastSide)
        return
    end
    local set = pickedId.sets and A.Sets()[pickedId.sets]
    if set then
        lastSide = A.SetText(set)
    else
        lastSide = (GetString(SI_FURYSARMORY_GEAR_SETS_3)
            .. GetString(SI_FURYSARMORY_A_GEAR_SET_IS_A_NAME)
            .. GetString(SI_FURYSARMORY_TO_START_PRESS_NEW_SET_PICK)
            .. GetString(SI_FURYSARMORY_A_VARIATION_CAN_HOLD_GEAR_SETS)
            .. GetString(SI_FURYSARMORY_DOUBLE_CLICK_A_SET_TO_WEAR)
            .. GetString(SI_FURYSARMORY_DPS_HEAL_AND_TANK_ARE_ONLY))
    end
    A.ShowText(lastSide)
end

------------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------------
local function SetupRow(row, data)
    A.ThemeRow(row, "FurysArmorySetRow")   -- 2026.12.19: ESO theme
    row:GetNamedChild("Name"):SetText((data.on and "|t18:18:EsoUI/Art/Inventory/inventory_icon_equipped.dds|t " or "") .. data.name)
    row:GetNamedChild("Loc"):SetText(data.locText)
    row:GetNamedChild("Where"):SetText(data.where)
    row:GetNamedChild("Pick"):SetHidden(data.id ~= pickedId[data.mode])
    row.data = data
end

local function SetupGroup(row, data)
    A.ThemeRow(row, "FurysArmoryGroup")   -- 2026.12.19: ESO theme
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
    buttons.New:SetText(mode == "groups" and (GetString(SI_FURYSARMORY_NEW_GROUP)) or GetString(SI_FURYSARMORY_NEW_SET))
    locDrop:SetHidden(mode == "groups")
end

local MYTHIC_MAX_W = 366   -- window 1010 wide, the button starts at 628, 16 margin
local function FillMythic()
    local mythics = A.Mythics()
    local at, worn = A.WornMythic()
    local choices, value = { { id = "none", label = GetString(SI_FURYSARMORY_NONE_2) } }, "none"
    for i, it in ipairs(mythics) do
        choices[#choices + 1] = { id = i, label = A.PieceInfo(it.link).name, text = A.PieceInfo(it.link).name .. "  (" .. it.where .. ")" }
        if at and A.ItemSig(it.link) == A.ItemSig(worn.link) then value = i end
    end
    T().SetDrop(mythicDrop, { prefix = GetString(SI_FURYSARMORY_MYTHIC), choices = choices, value = value, min = 150,
        tip = GetString(SI_FURYSARMORY_THE_MYTHIC_YOU_WEAR_PICKED_ON),
        onPick = function(id)
            if id == "none" then A.MythicOff() else A.WearMythic(mythics[id]) end
        end })
    -- 2026.12.19.12: a long mythic name (Russian) made the button stick out of the window. Cap it at the
    -- room to the window's right edge; LibFury then draws the text smaller to fit.
    if mythicDrop:GetWidth() > MYTHIC_MAX_W then mythicDrop:SetWidth(MYTHIC_MAX_W) end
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
                                locText = zo_strformat(GetString(SI_FURYSARMORY_COUNT_WORDS), #names, #names == 1 and (GetString(SI_FURYSARMORY_SET_SHORT)) or GetString(SI_FURYSARMORY_SETS_SHORT)),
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
            hint = zo_strformat(GetString(SI_FURYSARMORY_COUNT_WORDS), #mine, mode == "groups" and (#mine == 1 and (GetString(SI_FURYSARMORY_GROUP_2)) or GetString(SI_FURYSARMORY_GROUPS_2)) or (#mine == 1 and (GetString(SI_FURYSARMORY_SET_4)) or GetString(SI_FURYSARMORY_SETS))) })
        for _, r in ipairs(mine) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r) end
    end
    for _, tag in ipairs(TAGS) do
        Group(tag.text, function(tags) return tags[tag.key] == true end, true)
    end
    Group(GetString(SI_FURYSARMORY_NO_TAG), function(tags) return not tags.dps and not tags.heal and not tags.tank end, false)
    ZO_ScrollList_Commit(list)
    PaintHeads()

    local choices = { { id = "all", label = GetString(SI_FURYSARMORY_ALL) } }
    for _, l in ipairs(A.SET_KINDS) do choices[#choices + 1] = { id = l.id, label = l.label } end
    T().SetDrop(locDrop, { prefix = GetString(SI_LIBFURY_W_TYPE), choices = choices, value = locFilter, min = 150,
        tip = GetString(SI_FURYSARMORY_SHOW_ONLY_ONE_TYPE_OF_SET),
        onPick = function(id)
            locFilter = id
            A.RefreshSets()
        end })
    FillMythic()

    table.sort(onNow)
    footer:SetText(zo_strformat(GetString(SI_FURYSARMORY_THE_SAME_ON_ALL_YOUR_CHARACTERS), total,
        mode == "groups" and (total == 1 and (GetString(SI_FURYSARMORY_GROUP_2)) or GetString(SI_FURYSARMORY_GROUPS_2)) or (total == 1 and (GetString(SI_FURYSARMORY_GEAR_SET)) or GetString(SI_FURYSARMORY_GEAR_SETS_4)),
        #onNow > 0 and (GetString(SI_FURYSARMORY_ON_NOW_2) .. table.concat(onNow, ", ") .. ".") or GetString(SI_FURYSARMORY_CLICK_A_ROW_TO_SEE_IT)))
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
        lines[#lines + 1] = GetString(SI_FURYSARMORY_SETS_2) .. (#data.names > 0 and table.concat(data.names, ", ") or GetString(SI_FURYSARMORY_NONE))
    else
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_TYPE_3), tostring(data.locText))
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_PIECES_3), data.pieces)
        for _, line in ipairs(A.SetPieceLines(A.Sets()[data.id])) do lines[#lines + 1] = "   " .. line end
    end
    lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_TAGS_3), tostring(A.TagText(data)))
    if data.on then lines[#lines + 1] = GetString(SI_FURYSARMORY_ALL_OF_IT_IS_ON_NOW) end
    lines[#lines + 1] = GetString(SI_FURYSARMORY_DOUBLE_CLICK_TO_WEAR_IT)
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
        T().Confirm(GetString(SI_LIBFURY_W_DELETE), zo_strformat(GetString(SI_FURYSARMORY_DELETE_THE_GROUP_ITS_GEAR_SETS_STAY), tostring(group.name)), GetString(SI_LIBFURY_W_DELETE), function()
            A.Groups()[id] = nil
            A.Msg(GetString(SI_FURYSARMORY_DELETED_THE_GROUP) .. group.name .. ".")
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
        if Holds(group.list) then users[#users + 1] = group.name .. GetString(SI_FURYSARMORY_GROUP_3) end
    end
    for _, var in pairs(A.Char().vars) do
        if Holds(var.sets) then users[#users + 1] = var.name end
    end
    for _, var in pairs(A.Shared().vars) do
        if Holds(var.sets) then users[#users + 1] = var.name end
    end
    table.sort(users)
    local text = zo_strformat(GetString(SI_FURYSARMORY_DELETE_THE_GEAR_SET_FOR_ALL_YOUR), tostring(set.name))
    if #users > 0 then text = zo_strformat(GetString(SI_FURYSARMORY_IT_LEAVES_VARIATIONS_ON_YOUR_OTHER_CHARACTERS), tostring(text), table.concat(users, ", ")) end
    T().Confirm(GetString(SI_LIBFURY_W_DELETE), text, GetString(SI_LIBFURY_W_DELETE), function()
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
        A.Msg(GetString(SI_FURYSARMORY_DELETED_THE_GEAR_SET) .. set.name .. ".")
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
    { key = "Wear", text = GetString(SI_FURYSARMORY_WEAR), kind = "main", fn = WearPicked,
      tip = GetString(SI_FURYSARMORY_PUTS_THE_PICKED_SET_S_PIECES) },
    { key = "New", text = GetString(SI_FURYSARMORY_NEW_SET), fn = function() if mode == "groups" then A.ShowGroupEdit(nil) else A.ShowSetEdit(nil) end end,
      tip = GetString(SI_FURYSARMORY_GEAR_SETS_MAKES_A_NEW_SET) },
    { key = "Edit", text = GetString(SI_FURYSARMORY_EDIT), fn = function()
          local id = pickedId[mode]
          if not id then return end
          if mode == "groups" then A.ShowGroupEdit(id) else A.ShowSetEdit(id) end
      end,
      tip = GetString(SI_FURYSARMORY_CHANGES_THE_PICKED_SET_NAME_TAGS) },
    { key = "Delete", text = GetString(SI_LIBFURY_W_DELETE), kind = "danger", fn = Delete,
      tip = GetString(SI_FURYSARMORY_DELETES_THE_PICKED_SET_OR_GROUP) },
    { key = "Worn", text = GetString(SI_FURYSARMORY_FROM_WHAT_I_WEAR), w = 160, fn = FromWorn,
      tip = GetString(SI_FURYSARMORY_MAKES_A_GEAR_SET_FOR_EVERY_2) },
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
        -- 2026.12.19.32: build the set and group editors now, a piece per frame, so the first
        -- New/Edit click opens them at once
        A.PrebuildSetEdit()
        A.PrebuildGroupEdit()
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
    tabVars = MakeTab("FurysArmoryWindowTabVars", GetString(SI_FURYSARMORY_VARIATIONS_2), 110, function() ShowPage("vars") end,
        GetString(SI_FURYSARMORY_YOUR_VARIATIONS_SKILLS_BARS_ATTRIBUTES_GEAR))
    tabVars:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 56)
    tabSets = MakeTab("FurysArmoryWindowTabSets", GetString(SI_FURYSARMORY_GEAR_SETS_2), 100, function() ShowPage("sets") end,
        GetString(SI_FURYSARMORY_YOUR_GEAR_SETS_THE_SAME_ON))
    tabSets:SetAnchor(LEFT, tabVars, RIGHT, 6, 0)
    tabGroups = MakeTab("FurysArmoryWindowTabGroups", GetString(SI_FURYSARMORY_GROUPS_3), 80, function() ShowPage("groups") end,
        GetString(SI_FURYSARMORY_GROUPS_OF_GEAR_SETS_WORN_IN))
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

    search = T().SearchBox("FurysArmoryWindowSetsSearch", page, 300, GetString(SI_LIBFURY_W_SEARCH), function() A.RefreshSets() end,
        GetString(SI_FURYSARMORY_TYPE_PART_OF_A_SET_S))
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
        b:SetHandler("OnMouseEnter", function(self) T().ShowTip(self, col.tip .. GetString(SI_FURYSARMORY_CLICK_TO_SORT_CLICK_AGAIN_TO)) end)
        heads[col.key] = b
    end

    list = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmoryWindowSetsList", page, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 162)
    list:SetAnchor(BOTTOMRIGHT, win, BOTTOMLEFT, 612, -84)
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "FurysArmorySetRow", ROW_H, SetupRow)
    ZO_ScrollList_AddDataType(list, GROUP_TYPE, "FurysArmoryGroup", GROUP_H, SetupGroup)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")
    ZO_ScrollList_AddCommitOnHeightChange(list)   -- 2026.12.20.04: the window can be resized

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
    footer:SetFont(A.Theme.Font(LibFury.FONT_15))
    footer:SetColor(T().MUTED:UnpackRGBA())
    footer:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    footer:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -12)
    footer:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -12)
end
