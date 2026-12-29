-- Fury's Armory Toolset: the set list window (group editor, made over).
--   One window for a group's gear sets and for a variation's: Set 1, Set 2... in order. Add set
--   lists every gear set A to Z with a search box. A set that needs a slot an earlier set has, or
--   a second mythic, is greyed out with the reason; picking it anyway warns and adds nothing.
local A = FurysArmory

local ROW_H, MAX_ROWS, MAX_MENU = 32, 10, 30
local win
local nameBox, nameHint, note, addSearch, addButton, newButton, intro
local nameCap, tagCap
local tagButtons, rows = {}, {}
local st   -- { mode = "group" or "var", id, tags, list = { set id, ... } }

local Edit = A.EditWindow
local function T() return A.Theme end

local function Top() return st.mode == "group" and 128 or 92 end

local function Draw()
    local grp = st.mode == "group"
    nameBox:SetHidden(not grp)
    nameCap:SetHidden(not grp)
    tagCap:SetHidden(not grp)
    intro:SetHidden(grp)
    for _, button in pairs(tagButtons) do button:SetHidden(not grp) end
    Edit.PaintTags(tagButtons, st.tags)
    local all, items = A.Sets(), A.OwnedItems()
    local top = Top()
    for i, row in ipairs(rows) do
        local id = st.list[i]
        local show = id ~= nil
        for _, c in ipairs({ row.label, row.name, row.where, row.remove }) do c:SetHidden(not show) end
        local y = top + (i - 1) * ROW_H
        row.label:ClearAnchors()
        row.label:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y + 4)
        if show then
            local set = all[id]
            row.label:SetText(zo_strformat(GetString(SI_FURYSARMORY_SET_5), i))
            if set then
                row.name:SetText(set.name .. "  |c" .. A.Theme.HEX.MUTED .. A.KindName(set.kind) .. "|r")
                row.where:SetText((A.SetWhere(set, items)))
            else
                row.name:SetText(GetString(SI_FURYSARMORY_SET_DELETED))
                row.where:SetText("")
            end
        end
    end
    local y = top + #st.list * ROW_H + 6
    addSearch:ClearAnchors()
    addSearch:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
    addButton:SetHidden(#st.list >= MAX_ROWS)
    newButton:SetHidden(#st.list >= MAX_ROWS)
    note:ClearAnchors()
    note:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y + 40)
    if #st.list == 0 then
        note:SetText(GetString(SI_FURYSARMORY_NO_GEAR_SETS_YET_ADD_SET))
    else
        note:SetText(st.mode == "var"
            and (GetString(SI_FURYSARMORY_ON_LOAD_THESE_SETS_GO_ON))
            or GetString(SI_FURYSARMORY_WEAR_PUTS_EVERY_SET_ON_IN))
    end
    win:SetHeight(y + 40 + zo_max(40, note:GetTextHeight()) + 62)
    -- A new group's name follows its sets until you type one of your own
    if grp and not st.id then
        local now = nameBox.edit:GetText()
        if now == "" or now == st.auto then
            local try = Edit.FreeName(A.GroupAutoName(st.list), A.Groups())
            if try ~= now then nameBox.edit:SetText(try) end
            st.auto = try ~= "" and try or nil
        end
    end
end

local function Remove(i)
    table.remove(st.list, i)
    Draw()
end

local function Add(id)
    local problem = A.StackProblem(st.list, id)
    if problem then
        PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(zo_strformat(GetString(SI_FURYSARMORY_CANT_BE_ADDED_NOTHING_WAS_ADDED),
                tostring(A.Sets()[id].name), tostring(problem)),
            "bad")
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_CANT_BE_ADDED_NOTHING_WAS_ADDED), tostring(A.Sets()[id].name), tostring(problem)))
        return
    end
    st.list[#st.list + 1] = id
    Draw()
end

local function ShowAdd()
    T().HideTip()
    ClearMenu()
    local filter = addSearch:GetSearch()
    local choices = {}
    for id, set in pairs(A.Sets()) do
        local words = zo_strlower(set.name .. " " .. A.KindName(set.kind))
        if not filter or filter == "" or zo_plainstrfind(words, filter) then choices[#choices + 1] = set end
    end
    table.sort(choices, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    for i = 1, zo_min(#choices, MAX_MENU) do
        local set = choices[i]
        local problem = A.StackProblem(st.list, set.id)
        local text = set.name .. "  (" .. A.KindName(set.kind) .. ")"
        if problem then text = "|c" .. A.Theme.HEX.MUTED .. text .. "  " .. problem .. "|r" end
        AddMenuItem(text, function() Add(set.id) end)
    end
    if #choices > MAX_MENU then
        AddMenuItem(zo_strformat(GetString(SI_FURYSARMORY_MORE_TYPE_PART_OF_THE_NAME_2), #choices - MAX_MENU),
            function() addSearch.edit:TakeFocus() end)
    elseif #choices == 0 then
        AddMenuItem(filter ~= "" and (GetString(SI_FURYSARMORY_NO_GEAR_SET_WITH_THAT_IN))
            or GetString(SI_FURYSARMORY_NO_GEAR_SETS_YET_PRESS_NEW), function() end)
    end
    ShowMenu(addButton)
end

-- New set: the editor opens with the slots the list uses greyed out; the saved set joins the list.
local function NewSet()
    local taken = {}
    local all = A.Sets()
    for i, id in ipairs(st.list) do
        local set = all[id]
        for _, e in ipairs(set and A.SetSlots(set) or {}) do taken[e] = zo_strformat(GetString(SI_FURYSARMORY_SET_6), i, set.name) end
    end
    local free = {}
    for _, e in ipairs(A.KIND_SLOTS.armor) do
        if not taken[e] then free[#free + 1] = e end
    end
    local keep = st
    A.ShowSetEdit(nil, free, function(id)
        st = keep
        Add(id)
        win:SetHidden(false)
    end, taken)
end

local function FromWorn()
    local list, made, found = A.SetsFromWorn()
    if #list == 0 then
        A.Msg(GetString(SI_FURYSARMORY_NONE_OF_THE_GEAR_YOU_HAVE))
        return
    end
    st.list = list
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_FROM_WHAT_YOU_WEAR_MADE_NEW), #list, #list == 1 and (GetString(SI_FURYSARMORY_SET_4))
        or GetString(SI_FURYSARMORY_SETS), made, found))
    A.RefreshSets()
    Draw()
end

local function Save()
    local list = {}
    for _, id in ipairs(st.list) do list[#list + 1] = id end
    if st.mode == "var" then
        local var = A.Var(st.id)
        if not var then A.HideGroupEdit() return end
        var.sets = #list > 0 and list or nil
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_GEAR_3), var.name, #list, #list == 1 and (GetString(SI_FURYSARMORY_SET_4))
            or GetString(SI_FURYSARMORY_SETS)))
        A.HideGroupEdit()
        A.LockSaved(true)
        A.RefreshMarks()
        A.RefreshPicked()
        return
    end
    if #list == 0 then A.Msg(GetString(SI_FURYSARMORY_PICK_AT_LEAST_ONE_GEAR_SET)) return end
    local name = zo_strtrim(nameBox.edit:GetText())
    local groups = A.Groups()
    local id = st.id or A.NewGroupId()
    if name == "" then name = zo_strformat(GetString(SI_FURYSARMORY_GROUP), id) end
    local low = zo_strlower(name)
    for otherId, other in pairs(groups) do
        if otherId ~= id and zo_strlower(other.name) == low then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_THERE_IS_ALREADY_A_GROUP_CALLED_TYPE), tostring(name)))
            nameBox.edit:TakeFocus()
            return
        end
    end
    groups[id] = { id = id, name = name, list = list, at = os.time(),
                   tags = Edit.CopyTags(st.tags) }
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SAVED_THE_GROUP_2), tostring(name)))
    A.HideGroupEdit()
    A.GroupSaved(id)
end

local function MakeRow(i)
    local row = {}
    row.label = Edit.Caption(win, "FurysArmoryGroupEditSet" .. i, "", 0)
    row.name = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditSetName" .. i, win, CT_LABEL)
    row.name:SetFont(T().FONT_BODY)
    row.name:SetColor(T().TEXT:UnpackRGBA())
    row.name:SetDimensions(250, 24)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.name:SetAnchor(LEFT, row.label, LEFT, 62, 0)
    row.where = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditSetWhere" .. i, win, CT_LABEL)
    row.where:SetFont(T().FONT_SMALL)
    row.where:SetDimensions(150, 24)
    row.where:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.where:SetAnchor(LEFT, row.name, RIGHT, 8, 0)
    row.remove = T().Button("FurysArmoryGroupEditSetRemove" .. i, win, GetString(SI_FURYSARMORY_REMOVE), function() Remove(i) end,
        GetString(SI_FURYSARMORY_TAKES_THIS_SET_OUT_OF_THE))
    row.remove:SetDimensions(90, 26)
    row.remove:SetAnchor(LEFT, row.where, RIGHT, 6, 0)
    rows[i] = row
end

local function MakeSteps()
    local list = {}
    list[#list + 1] = function()
        win = FurysArmoryGroupEdit
        win:SetWidth(620)
        T().Window(win)
        T().CloseTip(win:GetNamedChild("Close"))
        nameCap = Edit.Caption(win, "FurysArmoryGroupEditCapName", GetString(SI_FURYSARMORY_NAME), 58)
        nameBox, nameHint = Edit.NameBox(win, { name = "FurysArmoryGroupEditName", width = 330, x = 150, y = 54, max = 50,
            hint = GetString(SI_FURYSARMORY_FILLS_IN_WHEN_YOU_ADD_A), tip = GetString(SI_FURYSARMORY_THE_GROUP_S_NAME) })
    end
    list[#list + 1] = function()
        tagCap = Edit.Caption(win, "FurysArmoryGroupEditCapTags", GetString(SI_FURYSARMORY_TAGS_2), 92)
        tagButtons = Edit.TagButtons(win, "FurysArmoryGroupEditTag", 89, function(key)
            st.tags[key] = not st.tags[key]
            Draw()
        end, SI_FURYSARMORY_LISTS_THE_GROUP_UNDER_ON_THE_GROUPS)
    end
    list[#list + 1] = function()
        intro = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditIntro", win, CT_LABEL)
        intro:SetFont(T().FONT_SMALL)
        intro:SetColor(T().MUTED:UnpackRGBA())
        intro:SetWidth(584)
        intro:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 54)
        intro:SetText(GetString(SI_FURYSARMORY_GEAR_SETS_ARE_ONE_LIST_FOR))
    end
    for i = 1, MAX_ROWS do list[#list + 1] = function() MakeRow(i) end end
    list[#list + 1] = function()
        addSearch = T().SearchBox("FurysArmoryGroupEditFind", win, 220, GetString(SI_FURYSARMORY_SEARCH_SETS), function() end,
            GetString(SI_FURYSARMORY_TYPE_PART_OF_A_SET_S_2))
        addButton = T().Button("FurysArmoryGroupEditAdd", win, GetString(SI_FURYSARMORY_ADD_SET), ShowAdd,
            GetString(SI_FURYSARMORY_LISTS_EVERY_GEAR_SET_A_TO))
        addButton:SetDimensions(130, 30)
        addButton:SetAnchor(LEFT, addSearch, RIGHT, 8, 0)
        newButton = T().Button("FurysArmoryGroupEditNew", win, GetString(SI_FURYSARMORY_NEW_SET), NewSet,
            GetString(SI_FURYSARMORY_MAKES_A_NEW_GEAR_SET_THE))
        newButton:SetDimensions(110, 30)
        newButton:SetAnchor(LEFT, addButton, RIGHT, 8, 0)
        note = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditNote", win, CT_LABEL)
        note:SetFont(T().FONT_SMALL)
        note:SetColor(T().MUTED:UnpackRGBA())
        note:SetWidth(584)
    end
    list[#list + 1] = function()
        Edit.BottomRow(win, "FurysArmoryGroupEdit", { wornWidth = 190, width = 100,
            worn = { text = GetString(SI_FURYSARMORY_FROM_WHAT_I_WEAR), fn = FromWorn,
                tip = GetString(SI_FURYSARMORY_FINDS_THE_SETS_YOU_HAVE_ON) },
            cancel = { fn = function() A.HideGroupEdit() end, tip = GetString(SI_FURYSARMORY_CLOSES_WITHOUT_SAVING_THE_LIST_SETS) },
            save = { fn = Save, tip = GetString(SI_FURYSARMORY_SAVES_THE_LIST_NOTHING_IS_PUT) } })
        T().SkinAll(win)
    end
    return list
end

-- The window used to be built on the first click (~150 ms). Opening the Gear sets page now builds it
-- in the background, one piece per frame; a click before that is done builds the rest at once.
local builder = Edit.Builder(MakeSteps)
local Build = builder.Build
A.PrebuildGroupEdit = builder.Prebuild

local function Open()
    nameHint:SetHidden(nameBox.edit:GetText() ~= "")
    addSearch.edit:SetText("")
    Draw()
    win:SetHidden(false)
end

-- id = the group to change, or nil for a new one.
function A.ShowGroupEdit(id)
    -- A carry only group (its sets may share slots) has LibFury's simple editor
    if id and A.Groups()[id] and A.Groups()[id].carry then LibFury.Gear.Edit("groups", id) return end
    Build()
    A.HideSetEdit()
    local group = id and A.Groups()[id]
    st = { mode = "group", tags = {}, list = {} }
    if group then
        st.id = id
        st.tags = Edit.CopyTags(group.tags)
        st.list = A.LiveList(group.list)   -- a set deleted since drops out here
        nameBox.edit:SetText(group.name)
        win:GetNamedChild("Title"):SetText(GetString(SI_FURYSARMORY_EDIT_GROUP))
    else
        nameBox.edit:SetText("")
        win:GetNamedChild("Title"):SetText(GetString(SI_FURYSARMORY_NEW_GROUP))
    end
    Open()
end

-- A variation's gear sets.
function A.ShowVarSets(id)
    local var = A.Var(id)
    if not var then return end
    Build()
    A.HideSetEdit()
    st = { mode = "var", id = id, tags = {}, list = A.LiveList(var.sets) }
    win:GetNamedChild("Title"):SetText(zo_strformat(GetString(SI_FURYSARMORY_GEAR_SETS_6), tostring(var.name)))
    Open()
end

function A.HideGroupEdit()
    if builder.built then win:SetHidden(true) end
    ClearMenu()
end
