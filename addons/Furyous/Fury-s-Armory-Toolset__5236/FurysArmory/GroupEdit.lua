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

local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = "Heal" }, { key = "tank", text = "Tank" } }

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
            row.label:SetText(zo_strformat("Set <<1>>", i))
            if set then
                row.name:SetText(set.name .. "  |c8A86B0" .. A.KindName(set.kind) .. "|r")
                row.where:SetText((A.SetWhere(set, items)))
            else
                row.name:SetText("|cFF6B86set deleted|r")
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
        note:SetText("No gear sets yet. Add set picks a saved set, New set makes one, From what I wear finds the sets you have on.")
    else
        note:SetText(st.mode == "var"
            and "On load, these sets go on over the variation's saved gear; the slots no set has keep the saved gear. A set can't take a slot an earlier set has, and only one set may hold a mythic."
            or "Wear puts every set on in one go. A set can't take a slot an earlier set has, and only one set may hold a mythic.")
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
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, A.Sets()[id].name .. " can't be added: " .. problem .. " Nothing was added.")
        A.Msg(A.Sets()[id].name .. " can't be added: " .. problem .. " Nothing was added.")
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
        if problem then text = "|c8A86B0" .. text .. "  " .. problem .. "|r" end
        AddMenuItem(text, function() Add(set.id) end)
    end
    if #choices > MAX_MENU then
        AddMenuItem(zo_strformat("<<1>> more. Type part of the name in the search box.", #choices - MAX_MENU), function() addSearch.edit:TakeFocus() end)
    elseif #choices == 0 then
        AddMenuItem(filter ~= "" and "No gear set with that in its name" or "No gear sets yet: press New set", function() end)
    end
    ShowMenu(addButton)
end

-- New set: the editor opens with the slots the list uses greyed out; the saved set joins the list.
local function NewSet()
    local taken = {}
    local all = A.Sets()
    for i, id in ipairs(st.list) do
        local set = all[id]
        for _, e in ipairs(set and A.SetSlots(set) or {}) do taken[e] = zo_strformat("Set <<1>>: <<2>>", i, set.name) end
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
        A.Msg("None of the gear you have on belongs to a set.")
        return
    end
    st.list = list
    A.Msg(zo_strformat("From what you wear: <<1>> <<2>> (<<3>> made new, <<4>> already saved).", #list, #list == 1 and "set" or "sets", made, found))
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
        A.Msg(zo_strformat("<<1>>: <<2>> gear <<3>>.", var.name, #list, #list == 1 and "set" or "sets"))
        A.HideGroupEdit()
        A.LockSaved(true)
        A.RefreshMarks()
        A.RefreshPicked()
        return
    end
    if #list == 0 then A.Msg("Pick at least one gear set first.") return end
    local name = zo_strtrim(nameBox.edit:GetText())
    local groups = A.Groups()
    local id = st.id or A.NewGroupId()
    if name == "" then name = zo_strformat("Group <<1>>", id) end
    local low = zo_strlower(name)
    for otherId, other in pairs(groups) do
        if otherId ~= id and zo_strlower(other.name) == low then
            A.Msg("There is already a group called " .. name .. ". Type another name.")
            nameBox.edit:TakeFocus()
            return
        end
    end
    groups[id] = { id = id, name = name, list = list, at = os.time(),
                   tags = { dps = st.tags.dps == true, heal = st.tags.heal == true, tank = st.tags.tank == true } }
    A.Msg("Saved the group " .. name .. ".")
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
    nameHint:SetText("Fills in when you add a set")
    nameHint:SetAnchor(LEFT, back, LEFT, 10, 0)
    nameHint:SetDrawLayer(DL_CONTROLS)
    nameHint:SetDrawLevel(10)
    edit:SetHandler("OnTextChanged", function(self) nameHint:SetHidden(self:GetText() ~= "") end)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    T().Tip(back, "The group's name.")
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
    row.remove = T().Button("FurysArmoryGroupEditSetRemove" .. i, win, "Remove", function() Remove(i) end,
        "Takes this set out of the list (the set itself stays saved). Its slots are free again for the sets after it.")
    row.remove:SetDimensions(90, 26)
    row.remove:SetAnchor(LEFT, row.where, RIGHT, 6, 0)
    rows[i] = row
end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryGroupEdit
    win:SetWidth(620)
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    nameCap = Caption("FurysArmoryGroupEditCapName", "Name", 58)
    MakeNameBox()
    tagCap = Caption("FurysArmoryGroupEditCapTags", "Tags", 92)
    local prev
    for _, tag in ipairs(TAGS) do
        local b = T().Button("FurysArmoryGroupEditTag" .. tag.key, win, tag.text, function()
            st.tags[tag.key] = not st.tags[tag.key]
            Draw()
        end, "Lists the group under " .. tag.text .. " on the Groups tab. Only a tag to keep the list in order.")
        b:SetDimensions(100, 28)
        if prev then b:SetAnchor(LEFT, prev, RIGHT, 6, 0) else b:SetAnchor(TOPLEFT, win, TOPLEFT, 150, 89) end
        prev = b
        tagButtons[tag.key] = b
    end
    intro = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditIntro", win, CT_LABEL)
    intro:SetFont(T().FONT_SMALL)
    intro:SetColor(T().MUTED:UnpackRGBA())
    intro:SetWidth(584)
    intro:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 54)
    intro:SetText("Gear sets are one list for all your characters. Each one uses this character's own copies of the pieces.")
    for i = 1, MAX_ROWS do MakeRow(i) end
    addSearch = T().SearchBox("FurysArmoryGroupEditFind", win, 220, "Search sets", function() end,
        "Type part of a set's name to narrow the Add set list.")
    addButton = T().Button("FurysArmoryGroupEditAdd", win, "Add set", ShowAdd,
        "Lists every gear set A to Z (narrowed by the search box). Greyed out: it needs a slot an earlier set has, or it holds a second mythic.")
    addButton:SetDimensions(130, 30)
    addButton:SetAnchor(LEFT, addSearch, RIGHT, 8, 0)
    newButton = T().Button("FurysArmoryGroupEditNew", win, "New set", NewSet,
        "Makes a new gear set. The slots the sets above use are greyed out in the editor, and the set joins this list when you save it.")
    newButton:SetDimensions(110, 30)
    newButton:SetAnchor(LEFT, addButton, RIGHT, 8, 0)
    note = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditNote", win, CT_LABEL)
    note:SetFont(T().FONT_SMALL)
    note:SetColor(T().MUTED:UnpackRGBA())
    note:SetWidth(584)

    local worn = T().Button("FurysArmoryGroupEditWorn", win, "From what I wear", FromWorn,
        "Finds the sets you have on: your worn pieces by the game set they belong to (a mythic is its own set). A saved set with the same pieces is used; the others are made and saved for you. The list becomes those sets, most pieces first.")
    worn:SetDimensions(190, 30)
    worn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local cancel = T().Button("FurysArmoryGroupEditCancel", win, "Cancel", function() A.HideGroupEdit() end, "Closes without saving the list. Sets made here stay saved.")
    cancel:SetDimensions(100, 30)
    cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    local save = T().Button("FurysArmoryGroupEditSave", win, "Save", Save, "Saves the list. Nothing is put on now.", "main")
    save:SetDimensions(100, 30)
    save:SetAnchor(RIGHT, cancel, LEFT, -8, 0)
    T().SkinAll(win)
end

local function Open()
    nameHint:SetHidden(nameBox.edit:GetText() ~= "")
    addSearch.edit:SetText("")
    Draw()
    win:SetHidden(false)
end

-- id = the group to change, or nil for a new one.
function A.ShowGroupEdit(id)
    Build()
    A.HideSetEdit()
    local group = id and A.Groups()[id]
    st = { mode = "group", tags = {}, list = {} }
    if group then
        st.id = id
        st.tags = { dps = group.tags and group.tags.dps, heal = group.tags and group.tags.heal, tank = group.tags and group.tags.tank }
        st.list = A.LiveList(group.list)   -- a set deleted since drops out here
        nameBox.edit:SetText(group.name)
        win:GetNamedChild("Title"):SetText("Edit group")
    else
        nameBox.edit:SetText("")
        win:GetNamedChild("Title"):SetText("New group")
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
    win:GetNamedChild("Title"):SetText("Gear sets: " .. var.name)
    Open()
end

function A.HideGroupEdit()
    if built then win:SetHidden(true) end
    ClearMenu()
end
