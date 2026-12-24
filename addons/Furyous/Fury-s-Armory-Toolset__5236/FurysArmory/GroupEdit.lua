-- Fury's Armory Toolset: the set list window (2026.12.15.41 group editor, made over 2026.12.18.18).
--   One window for a group's gear sets and for a variation's: Set 1, Set 2... in order. Add set
--   lists every gear set A to Z with a search box. A set that needs a slot an earlier set has, or
--   a second mythic, is greyed out with the reason; picking it anyway warns and adds nothing.
--   New set opens the set editor with the slots the list already uses greyed out, and adds the set
--   when you save it. From what I wear (Albert: "make the sets from the gear they are wearing ...
--   and assign it to the build") finds the sets you have on, makes the missing ones and lists them.
--   A group also has a name and tags. A variation's sets go on over its saved gear when it loads.
local A = FurysArmory

local ROW_H, MAX_ROWS, MAX_MENU = 32, 10, 30
local win, built
local nameBox, nameHint, note, addSearch, addButton, newButton, intro
local nameCap, tagCap
local tagButtons, rows = {}, {}
local st   -- { mode = "group" or "var", id, tags, list = { set id, ... } }

local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = GetString(SI_FURYSARMORY_HEAL) }, { key = "tank", text = GetString(SI_LIBFURY_W_TANK) } }

local function T() return A.Theme end

local function Top() return st.mode == "group" and 128 or 92 end

local function Draw()
    local grp = st.mode == "group"
    nameBox:SetHidden(not grp)
    nameCap:SetHidden(not grp)
    tagCap:SetHidden(not grp)
    intro:SetHidden(grp)
    for _, tag in ipairs(TAGS) do
        tagButtons[tag.key]:SetHidden(not grp)
        tagButtons[tag.key]:SetText(T().Pick(tag.text, st.tags[tag.key] == true))
    end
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
    -- 2026.12.15.49 (Albert: "fill in the name with abbr of the sets in the group ... let the user
    -- change it still"): a new group's name follows its sets until you type one of your own
    if grp and not st.id then
        local now = nameBox.edit:GetText()
        if now == "" or now == st.auto then
            local name = A.GroupAutoName(st.list)
            local taken = {}
            for _, other in pairs(A.Groups()) do taken[zo_strlower(other.name)] = true end
            local try, n = name, 1
            while name ~= "" and taken[zo_strlower(try)] do
                n = n + 1
                try = name .. " " .. n
            end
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
        PlaySound(SOUNDS.NEGATIVE_CLICK); A.Theme.Note(zo_strformat(GetString(SI_FURYSARMORY_CANT_BE_ADDED_NOTHING_WAS_ADDED), tostring(A.Sets()[id].name), tostring(problem)), "bad")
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
        AddMenuItem(zo_strformat(GetString(SI_FURYSARMORY_MORE_TYPE_PART_OF_THE_NAME_2), #choices - MAX_MENU), function() addSearch.edit:TakeFocus() end)
    elseif #choices == 0 then
        AddMenuItem(filter ~= "" and (GetString(SI_FURYSARMORY_NO_GEAR_SET_WITH_THAT_IN)) or GetString(SI_FURYSARMORY_NO_GEAR_SETS_YET_PRESS_NEW), function() end)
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
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_FROM_WHAT_YOU_WEAR_MADE_NEW), #list, #list == 1 and (GetString(SI_FURYSARMORY_SET_4)) or GetString(SI_FURYSARMORY_SETS), made, found))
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
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_GEAR_3), var.name, #list, #list == 1 and (GetString(SI_FURYSARMORY_SET_4)) or GetString(SI_FURYSARMORY_SETS)))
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
                   tags = { dps = st.tags.dps == true, heal = st.tags.heal == true, tank = st.tags.tank == true } }
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_SAVED_THE_GROUP_2), tostring(name)))
    A.HideGroupEdit()
    A.GroupSaved(id)
end

local function Caption(name, text, y)
    local label = WINDOW_MANAGER:CreateControl(name, win, CT_LABEL)
    label:SetFont(T().FONT_BODY)
    label:SetColor(T().SUB:UnpackRGBA())
    label:SetText(text)
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
    return label
end

local function MakeNameBox()
    local back = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmoryGroupEditName", win, "ZO_EditBackdrop")
    back:SetDimensions(330, 30)
    back:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 54)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual("FurysArmoryGroupEditNameEdit", back, "ZO_DefaultEditForBackdrop")
    T().SkinEdit(back, edit, T().VIOLET)
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
    edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -8, -4)
    edit:SetMaxInputChars(50)
    nameHint = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditNameHint", back, CT_LABEL)
    nameHint:SetFont(T().FONT_BODY)
    nameHint:SetColor(T().MUTED:UnpackRGBA())
    nameHint:SetText(GetString(SI_FURYSARMORY_FILLS_IN_WHEN_YOU_ADD_A))
    nameHint:SetAnchor(LEFT, back, LEFT, 10, 0)
    nameHint:SetDrawLayer(DL_CONTROLS)
    nameHint:SetDrawLevel(10)
    edit:SetHandler("OnTextChanged", function(self) nameHint:SetHidden(self:GetText() ~= "") end)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    T().Tip(back, GetString(SI_FURYSARMORY_THE_GROUP_S_NAME))
    back.edit = edit
    nameBox = back
end

local function MakeRow(i)
    local row = {}
    row.label = Caption("FurysArmoryGroupEditSet" .. i, "", 0)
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
    local prev
    local list = {}
    list[#list + 1] = function()
        win = FurysArmoryGroupEdit
        win:SetWidth(620)
        T().Window(win)
        T().CloseTip(win:GetNamedChild("Close"))
        nameCap = Caption("FurysArmoryGroupEditCapName", GetString(SI_FURYSARMORY_NAME), 58)
        MakeNameBox()
    end
    list[#list + 1] = function()
        tagCap = Caption("FurysArmoryGroupEditCapTags", GetString(SI_FURYSARMORY_TAGS_2), 92)
        for _, tag in ipairs(TAGS) do
            local b = T().Button("FurysArmoryGroupEditTag" .. tag.key, win, tag.text, function()
                st.tags[tag.key] = not st.tags[tag.key]
                Draw()
            end, zo_strformat(GetString(SI_FURYSARMORY_LISTS_THE_GROUP_UNDER_ON_THE_GROUPS), tostring(tag.text)))
            b:SetDimensions(100, 28)
            if prev then b:SetAnchor(LEFT, prev, RIGHT, 6, 0) else b:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 89) end
            prev = b
            tagButtons[tag.key] = b
        end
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
        local worn = T().Button("FurysArmoryGroupEditWorn", win, GetString(SI_FURYSARMORY_FROM_WHAT_I_WEAR), FromWorn,
            GetString(SI_FURYSARMORY_FINDS_THE_SETS_YOU_HAVE_ON))
        worn:SetDimensions(190, 30)
        worn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
        local cancel = T().Button("FurysArmoryGroupEditCancel", win, GetString(SI_CANCEL), function() A.HideGroupEdit() end, GetString(SI_FURYSARMORY_CLOSES_WITHOUT_SAVING_THE_LIST_SETS))
        cancel:SetDimensions(100, 30)
        cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
        local save = T().Button("FurysArmoryGroupEditSave", win, GetString(SI_SAVE), Save, GetString(SI_FURYSARMORY_SAVES_THE_LIST_NOTHING_IS_PUT), "main")
        save:SetDimensions(100, 30)
        save:SetAnchor(RIGHT, cancel, LEFT, -8, 0)
        T().SkinAll(win)
    end
    return list
end

-- 2026.12.19.32 (Albert, profiler B1): the window used to be built on the first click (~150 ms).
-- Opening the Gear sets page now builds it in the background, one piece per frame; a click
-- before that is done builds the rest at once.
local steps, nextStep, prebuilding = nil, 1, false
local function Build()
    if built then return end
    steps = steps or MakeSteps()
    while nextStep <= #steps do
        local step = steps[nextStep]
        nextStep = nextStep + 1
        step()
    end
    built = true
end

function A.PrebuildGroupEdit()
    if built or prebuilding then return end
    prebuilding = true
    steps = steps or MakeSteps()
    local function Next()
        if built then return end
        local step = steps[nextStep]
        nextStep = nextStep + 1
        step()
        if nextStep > #steps then built = true else zo_callLater(function() Next() end, 0) end
    end
    zo_callLater(function() Next() end, 0)
end

local function Open()
    nameHint:SetHidden(nameBox.edit:GetText() ~= "")
    addSearch.edit:SetText("")
    Draw()
    win:SetHidden(false)
end

-- id = the group to change, or nil for a new one.
function A.ShowGroupEdit(id)
    -- 2026.12.22.03: a carry only group (its sets may share slots) has LibFury's simple editor
    if id and A.Groups()[id] and A.Groups()[id].carry then LibFury.Gear.Edit("groups", id) return end
    Build()
    A.HideSetEdit()
    local group = id and A.Groups()[id]
    st = { mode = "group", tags = {}, list = {} }
    if group then
        st.id = id
        st.tags = { dps = group.tags and group.tags.dps, heal = group.tags and group.tags.heal, tank = group.tags and group.tags.tank }
        st.list = A.LiveList(group.list)   -- a set deleted since drops out here
        nameBox.edit:SetText(group.name)
        win:GetNamedChild("Title"):SetText(GetString(SI_FURYSARMORY_EDIT_GROUP))
    else
        nameBox.edit:SetText("")
        win:GetNamedChild("Title"):SetText(GetString(SI_FURYSARMORY_NEW_GROUP))
    end
    Open()
end

-- A variation's gear sets (2026.12.18.18).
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
    if built then win:SetHidden(true) end
    ClearMenu()
end
