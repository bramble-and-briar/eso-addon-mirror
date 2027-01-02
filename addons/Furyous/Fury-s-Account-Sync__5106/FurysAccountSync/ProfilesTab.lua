-- Fury's Account Sync - the window's two tabs, the "On now" line, and the Profiles tab.

local AS = FurysAccountSync
local I = AS.inner

local NAME = "FurysAccountSync_Window"
local ROW_H, HEAD_H = 42, 26
local NORMAL = ""   -- the id of "My normal setup" in the drop-downs

local tabs = {}               -- the two tab buttons, by id
local onLabel, backButton     -- the "On now" line
local page, list, empty, nameEdit, search
local drops, buttons, heads = {}, {}, {}
local chosen                  -- the profile picked in the drop-down
local compareA, compareB = nil, NORMAL
local allRows = {}
local sort = { col = 1, down = false }

local PARTS = {
    { sv = "profileParts", key = "settings", x = 0, text = GetString(SI_FURYSACCOUNTSYNC_P_SETTINGS),
        tip = GetString(SI_FURYSACCOUNTSYNC_P_SETTINGS_TIP) },
    { sv = "profileParts", key = "keybinds", x = 0, text = GetString(SI_FURYSACCOUNTSYNC_P_KEYBINDS),
        tip = GetString(SI_FURYSACCOUNTSYNC_P_KEYBINDS_TIP) },
    { sv = "profileParts", key = "chat", x = 0, text = GetString(SI_FURYSACCOUNTSYNC_P_CHAT),
        tip = GetString(SI_FURYSACCOUNTSYNC_P_CHAT_TIP) },
    { sv = "profileParts", key = "layout", x = 0, text = GetString(SI_FURYSACCOUNTSYNC_P_LAYOUT),
        tip = GetString(SI_FURYSACCOUNTSYNC_P_LAYOUT_TIP) },
    { sv = "profileParts", key = "sound", x = 0, text = GetString(SI_FURYSACCOUNTSYNC_P_SOUND),
        tip = GetString(SI_FURYSACCOUNTSYNC_P_SOUND_TIP) },
}

-- The list's columns: where each starts, how wide it is and what it shows.
local COLS = {
    { x = 6, w = 290, value = function(row) return row.name end },
    { x = 306, w = 132, value = function(row) return row.a end },
    { x = 448, w = 132, value = function(row) return row.b end },
    { x = 590, w = 110, value = function(row)
        return GetString(row.shared and SI_FURYSACCOUNTSYNC_P_WHOLE_PC or SI_FURYSACCOUNTSYNC_P_THIS_CHARACTER)
    end },
}

local function NameOf(id)
    if id == NORMAL then return GetString(SI_FURYSACCOUNTSYNC_P_MY_NORMAL) end
    return id
end

local function Choices()
    local choices = { { id = NORMAL, label = NameOf(NORMAL) } }
    for name in pairs(AS.SV().profiles) do choices[#choices + 1] = { id = name, label = name } end
    return AS.Theme.SortChoices(choices, NORMAL)
end

-- The list
function AS.ProfileRowEnter(control)
    AS.Theme.RowHover(control, true)
    local row = control.furyRow
    local lines = { row.name, row.section }
    if row.tip and row.tip ~= "" then lines[#lines + 1] = row.tip end
    if row.shared then lines[#lines + 1] = GetString(SI_FURYSACCOUNTSYNC_P_WHOLE_PC_TIP) end
    AS.Tip(control, table.concat(lines, "\n"))
end

function AS.ProfileRowExit(control)
    AS.Theme.RowHover(control, false)
    AS.Theme.HideTip()
end

local function PlaceRow(control)
    local T = AS.Theme
    T.Paint(control:GetNamedChild("Back"), T.STRIPE)
    T.Paint(control:GetNamedChild("Highlight"), T.HOVER)
    local section = control:GetNamedChild("Section")
    section:SetFont(T.Font(LibFury.FONT_14))
    T.Paint(section, T.MUTED)
    section:SetAnchor(TOPLEFT, control, TOPLEFT, COLS[1].x, 22)
    section:SetDimensions(COLS[1].w, 18)
    for i, col in ipairs(COLS) do
        local cell = control:GetNamedChild("C" .. i)
        cell:SetFont(T.Font(LibFury.FONT_16))
        cell:SetAnchor(TOPLEFT, control, TOPLEFT, col.x, i == 1 and 3 or 0)
        cell:SetDimensions(col.w, i == 1 and 20 or ROW_H)
        T.Paint(cell, T.TEXT)
    end
    control.furyReady = true
end

local function SetupRow(control, data)
    local T, row = AS.Theme, data.row
    if not control.furyReady then PlaceRow(control) end
    control.furyRow = row
    control:GetNamedChild("Back"):SetHidden(data.index % 2 == 0)
    T.RowHover(control, false)
    control:GetNamedChild("Section"):SetText(row.section)
    for i, col in ipairs(COLS) do control:GetNamedChild("C" .. i):SetText(col.value(row)) end
    T.Paint(control:GetNamedChild("C4"), row.shared and T.WARN or T.SUB)
end

local function FillHeads()
    local titles = { GetString(SI_FURYSACCOUNTSYNC_P_COL_SETTING), NameOf(compareA), NameOf(compareB),
        GetString(SI_FURYSACCOUNTSYNC_P_COL_CHANGES_FOR) }
    for i, head in ipairs(heads) do
        head.furyTitle = titles[i]
        head:SetText(AS.Theme.HeadText(titles[i], sort.col == i, sort.down))
    end
end

-- What the empty list says. Right after a save the profile is on and still the same as the normal setup.
local function EmptyText()
    local here = AS.ProfileHere()
    if next(AS.SV().profiles) == nil then
        return SI_FURYSACCOUNTSYNC_P_NONE_YET
    elseif here and #allRows == 0 and compareA == here and compareB == NORMAL then
        return SI_FURYSACCOUNTSYNC_P_NOTHING_YET
    end
    return SI_FURYSACCOUNTSYNC_P_NOTHING_DIFFERENT
end

local function FillList()
    local T = AS.Theme
    local rows = T.SearchRows(allRows, search:GetSearch(), function(row)
        return table.concat({ row.name, row.section, row.a, row.b }, " ")
    end)
    rows = T.SortRows(rows, COLS[sort.col].value, sort.down)
    ZO_ScrollList_Clear(list)
    local data = ZO_ScrollList_GetDataList(list)
    for i, row in ipairs(rows) do data[i] = ZO_ScrollList_CreateDataEntry(1, { row = row, index = i }) end
    ZO_ScrollList_Commit(list)
    FillHeads()
    T.ShowEmpty(empty, rows[1] == nil and GetString(EmptyText()))
end

function AS.ProfileHeadEnter(head)
    AS.Tip(head, head.furyTitle)
end

function AS.ProfileHeadClick(head)
    if sort.col == head.furyIndex then
        sort.down = not sort.down
    else
        sort.col, sort.down = head.furyIndex, false
    end
    FillList()
end

local function CompareAgain()
    allRows = I.ProfileRows(compareA, compareB)
    -- by page first: the sort keeps this order for rows that tie
    table.sort(allRows, function(a, b)
        if a.section ~= b.section then return a.section < b.section end
        return a.name < b.name
    end)
    FillList()
end

-- The bars
local function FillBars()
    local T, choices = AS.Theme, Choices()
    local here = AS.ProfileHere()
    T.SetDrop(drops.pick, { choices = choices, value = chosen, allId = NORMAL, min = 270,
        tip = GetString(SI_FURYSACCOUNTSYNC_P_PICK_TIP), onPick = function(id)
            chosen = id
            if id ~= NORMAL then compareA, compareB = id, NORMAL end
            AS.RefreshWindow()
        end })
    T.SetDrop(drops.a, { choices = choices, value = compareA, allId = NORMAL, min = 200,
        tip = GetString(SI_FURYSACCOUNTSYNC_P_COMPARE_TIP), onPick = function(id)
            compareA = id
            AS.RefreshWindow()
        end })
    T.SetDrop(drops.b, { choices = choices, value = compareB, allId = NORMAL, min = 200,
        tip = GetString(SI_FURYSACCOUNTSYNC_P_COMPARE_TIP), onPick = function(id)
            compareB = id
            AS.RefreshWindow()
        end })
    buttons.switch:SetEnabled(not AS.busy and AS.CanSwitch(chosen))
    buttons.update:SetEnabled(not AS.busy and chosen ~= NORMAL)
    buttons.delete:SetEnabled(not AS.busy and chosen ~= NORMAL and chosen ~= here)
    buttons.save:SetEnabled(not AS.busy)
    T.LayoutBar(drops.pick:GetParent(), { drops.pick, buttons.switch, buttons.update, buttons.delete }, {})
    T.LayoutBar(drops.a:GetParent(), { drops.a, drops.b, search }, {})
end

function AS.SaveProfileFromWindow()
    AS.SaveProfile(nameEdit:GetText(), function(name)
        nameEdit:SetText("")
        nameEdit:LoseFocus()
        chosen, compareA, compareB = name, name, NORMAL
    end)
end

-- Building
local function Bar(name, y)
    local bar = WINDOW_MANAGER:CreateControl(NAME .. name, page, CT_CONTROL)
    bar:SetAnchor(TOPLEFT, page, TOPLEFT, 0, y)
    bar:SetDimensions(720, 30)
    return bar
end

local function Heading(name, y, text)
    local label = WINDOW_MANAGER:CreateControl(NAME .. name, page, CT_LABEL)
    label:SetFont(AS.Theme.Font(LibFury.FONT_18_THICK))
    AS.Theme.Paint(label, AS.Theme.BLUE)
    label:SetText(text)
    label:SetAnchor(TOPLEFT, page, TOPLEFT, 0, y)
end

local function BuildBars()
    local T = AS.Theme
    local bar = Bar("PickBar", 0)
    drops.pick = T.DropDown(NAME .. "Pick", bar)
    buttons.switch = T.Button(NAME .. "Switch", bar, GetString(SI_FURYSACCOUNTSYNC_P_SWITCH),
        function() AS.SwitchProfile(chosen) end, GetString(SI_FURYSACCOUNTSYNC_P_SWITCH_TIP), "main")
    buttons.update = T.Button(NAME .. "Update", bar, GetString(SI_FURYSACCOUNTSYNC_P_UPDATE),
        function() AS.UpdateProfile(chosen) end, GetString(SI_FURYSACCOUNTSYNC_P_UPDATE_TIP))
    buttons.delete = T.Button(NAME .. "Delete", bar, GetString(SI_FURYSACCOUNTSYNC_DELETE),
        function() AS.DeleteProfile(chosen) end, GetString(SI_FURYSACCOUNTSYNC_P_DELETE_TIP))

    local saveBar = Bar("SaveBar", 38)
    local back = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "NewName", saveBar, "FurysAccountSync_ProfileName")
    back:SetAnchor(LEFT, saveBar, LEFT, 0, 0)
    nameEdit = back:GetNamedChild("Edit")
    T.SkinEdit(back, nameEdit)
    buttons.save = T.Button(NAME .. "SaveProfile", saveBar, GetString(SI_FURYSACCOUNTSYNC_P_SAVE),
        function() AS.SaveProfileFromWindow() end, GetString(SI_FURYSACCOUNTSYNC_P_SAVE_TIP))
    buttons.save:SetAnchor(LEFT, back, RIGHT, 8, 0)
    for _, button in pairs(buttons) do T.FitButton(button, 90) end
end

local function BuildList(y)
    local T = AS.Theme
    local header = Bar("ListHead", y)
    header:SetHeight(HEAD_H)
    for i, col in ipairs(COLS) do
        local head = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Head" .. i, header, "FurysAccountSync_ProfileHead")
        head:SetFont(T.Font(LibFury.FONT_16))
        T.Paint(head, T.BLUE)
        head:SetAnchor(LEFT, header, LEFT, col.x, 0)
        head:SetDimensions(col.w, HEAD_H)
        head.furyIndex = i
        heads[i] = head
    end
    list = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Differences", page, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    list:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, 0, 0)
    ZO_ScrollList_AddDataType(list, 1, "FurysAccountSync_ProfileRow", ROW_H, SetupRow)
    empty = T.EmptyState(NAME .. "NoDifferences", list)
end

local function BuildPage(win)
    page = WINDOW_MANAGER:CreateControl(NAME .. "Profiles", win, CT_CONTROL)
    page:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 134)
    page:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -16)
    BuildBars()
    Heading("HoldsHead", 78, GetString(SI_FURYSACCOUNTSYNC_P_WHAT_IT_HOLDS))
    local y = AS.MakePartBoxes(page, PARTS, 106)
    Heading("CompareHead", y + 34, GetString(SI_FURYSACCOUNTSYNC_P_WHAT_IS_DIFFERENT))
    local bar = Bar("CompareBar", y + 62)
    drops.a = AS.Theme.DropDown(NAME .. "CompareA", bar)
    drops.b = AS.Theme.DropDown(NAME .. "CompareB", bar)
    search = AS.Theme.SearchBox(NAME .. "Search", bar, 180, nil, FillList, GetString(SI_FURYSACCOUNTSYNC_P_SEARCH_TIP))
    BuildList(y + 96)
end

local function DrawPage(win)
    if not page then BuildPage(win) end
    page:SetHidden(false)
    local profiles = AS.SV().profiles
    local first = Choices()[2]
    if chosen ~= NORMAL and not profiles[chosen or ""] then
        chosen = AS.ProfileHere() or (first and first.id)
    end
    if not profiles[chosen or ""] then chosen = NORMAL end
    if compareA ~= NORMAL and not profiles[compareA or ""] then compareA = chosen end
    if not profiles[compareB] then compareB = NORMAL end
    AS.SyncParts(PARTS)
    FillBars()
    CompareAgain()
end

-- The tabs and the "On now" line, made when the window opens for the first time.
local function BuildTabs(win)
    local T = AS.Theme
    local bar = WINDOW_MANAGER:CreateControl(NAME .. "Tabs", win, CT_CONTROL)
    bar:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 54)
    bar:SetDimensions(720, 30)
    local x = 0
    for _, def in ipairs({ { "sync", SI_FURYSACCOUNTSYNC_P_TAB_SYNC }, { "profiles", SI_FURYSACCOUNTSYNC_P_TAB_PROFILES } }) do
        local tab = T.Tab(NAME .. "Tab" .. def[1], bar, { OnClicked = function() AS.ShowTab(def[1]) end })
        tab:SetText(GetString(def[2]))
        tab:SetDimensions(zo_max(100, tab:GetLabelControl():GetTextWidth() + 28), 30)
        tab:SetAnchor(LEFT, bar, LEFT, x, 0)
        x = x + tab:GetWidth() + 6
        tabs[def[1]] = tab
    end
    T.TabLine(NAME .. "TabLine", bar)

    backButton = T.Button(NAME .. "BackToNormal", win, GetString(SI_FURYSACCOUNTSYNC_P_BACK), function() AS.BackToNormal() end,
        GetString(SI_FURYSACCOUNTSYNC_P_BACK_TIP), "main")
    T.FitButton(backButton, 150)
    backButton:SetAnchor(TOPRIGHT, win, TOPRIGHT, -20, 94)
    onLabel = WINDOW_MANAGER:CreateControl(NAME .. "OnNow", win, CT_LABEL)
    onLabel:SetFont(T.Font(LibFury.FONT_18))
    onLabel:SetAnchor(LEFT, win, TOPLEFT, 20, 108)
    onLabel:SetDimensions(720 - backButton:GetWidth() - 12, 44)
    onLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    onLabel:SetMaxLineCount(2)
    onLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
end

function AS.DrawTabs(win, shown)
    if not onLabel then BuildTabs(win) end
    local T = AS.Theme
    for id, tab in pairs(tabs) do T.TabActive(tab, id == shown) end
    local waits = I.WaitText()
    onLabel:SetText(T.Scrub(waits or GetString(SI_FURYSACCOUNTSYNC_P_ON_NORMAL)))
    T.Paint(onLabel, waits and T.WARN or T.GOOD)
    backButton:SetHidden(AS.ProfileHere() == nil)
    backButton:SetEnabled(not AS.busy)
    if shown == "profiles" then
        DrawPage(win)
    elseif page then
        page:SetHidden(true)
    end
end
