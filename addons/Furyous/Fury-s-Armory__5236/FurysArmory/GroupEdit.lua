-- Fury's Armory: the group editor (2026.12.15.41).
--   A group is a name, the DPS / Heal / Tank tags and one gear set per set location. Each
--   location has a drop-down of the gear sets saved for it; None leaves those slots alone when
--   the group goes on. "From what I have on" picks the sets you are wearing right now.
local A = FurysArmory

local ROW_H, ROWS_Y = 32, 128
local win, built
local nameBox, nameHint, note
local tagButtons, rows = {}, {}
local st   -- { id, tags, sets = { [location] = set id } }

local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = "Heal" }, { key = "tank", text = "Tank" } }

local function T() return A.Theme end

local function Draw()
    for _, tag in ipairs(TAGS) do
        tagButtons[tag.key]:SetText(T().Pick(tag.text, st.tags[tag.key] == true))
    end
    local all = A.Sets()
    for _, row in ipairs(rows) do
        local choices = { { id = 0, label = "None (leave as it is)" } }
        local mine = {}
        for id, set in pairs(all) do
            if set.loc == row.loc then mine[#mine + 1] = { id = id, label = set.name } end
        end
        table.sort(mine, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
        for _, c in ipairs(mine) do choices[#choices + 1] = c end
        T().SetDrop(row.drop, { choices = choices, value = st.sets[row.loc] or 0, min = 330,
            tip = #mine > 0 and ("The " .. A.LocName(row.loc) .. " set this group puts on. None leaves those slots as they are.")
                or ("You have no gear set saved for " .. A.LocName(row.loc) .. " yet. Make one on the Gear sets tab."),
            onPick = function(id)
                if id == 0 then st.sets[row.loc] = nil else st.sets[row.loc] = id end
                Draw()
            end })
    end
    local _, notes = A.GroupPieces(st.sets)
    if #notes > 0 then
        note:SetText("|cFFC857" .. table.concat(notes, "\n") .. "|r")
    else
        note:SetText("Each list holds the gear sets you saved for that location. The group points at the sets: change a set later and the group follows.")
    end
    win:SetHeight(ROWS_Y + #rows * ROW_H + 12 + zo_max(40, note:GetTextHeight()) + 62)
    -- 2026.12.15.49 (Albert: "fill in the name with abbr of the sets in the group ... let the user
    -- change it still"): a new group's name follows its sets until you type one of your own
    if not st.id then
        local now = nameBox.edit:GetText()
        if now == "" or now == st.auto then
            local name = A.GroupAutoName(st.sets)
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

local function FromWorn()
    local on = A.SetsOnNow()
    if not next(on) then
        A.Msg("None of your saved gear sets is fully on right now.")
        return
    end
    st.sets = on
    Draw()
end

local function Save()
    if not next(st.sets) then A.Msg("Pick at least one gear set first.") return end
    local name = zo_strtrim(nameBox.edit:GetText())
    local groups, c = A.Groups(), A.Char()
    if name == "" then name = zo_strformat("Group <<1>>", st.id or c.nextGroupId) end
    local low = zo_strlower(name)
    for id, other in pairs(groups) do
        if id ~= st.id and zo_strlower(other.name) == low then
            A.Msg("There is already a group called " .. name .. ". Type another name.")
            nameBox.edit:TakeFocus()
            return
        end
    end
    local id = st.id
    if not id then
        id = c.nextGroupId
        c.nextGroupId = id + 1
    end
    local sets = {}
    for loc, setId in pairs(st.sets) do sets[loc] = setId end
    groups[id] = { id = id, name = name, sets = sets, at = os.time(),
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
    nameHint:SetText("Fills in when you pick a set")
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

local function Build()
    if built then return end
    built = true
    win = FurysArmoryGroupEdit
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    Caption("FurysArmoryGroupEditCapName", "Name", 58)
    MakeNameBox()
    Caption("FurysArmoryGroupEditCapTags", "Tags", 92)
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
    for i, loc in ipairs(A.GROUP_LOCS) do
        local y = ROWS_Y + (i - 1) * ROW_H
        local label = Caption("FurysArmoryGroupEditLoc" .. i, A.LocName(loc), y + 4)
        label:SetColor(T().TEXT:UnpackRGBA())
        local drop = T().DropDown("FurysArmoryGroupEditDrop" .. i, win)
        drop:SetAnchor(TOPLEFT, win, TOPLEFT, 150, y)
        rows[i] = { loc = loc, drop = drop }
    end
    note = WINDOW_MANAGER:CreateControl("FurysArmoryGroupEditNote", win, CT_LABEL)
    note:SetFont(T().FONT_SMALL)
    note:SetColor(T().MUTED:UnpackRGBA())
    note:SetWidth(484)
    note:SetAnchor(TOPLEFT, win, TOPLEFT, 18, ROWS_Y + #A.GROUP_LOCS * ROW_H + 8)

    local worn = T().Button("FurysArmoryGroupEditWorn", win, "From what I have on", FromWorn,
        "Picks the gear sets you are wearing right now, one per set location. A set counts when all of its pieces are on.")
    worn:SetDimensions(190, 30)
    worn:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local cancel = T().Button("FurysArmoryGroupEditCancel", win, "Cancel", function() A.HideGroupEdit() end, "Closes without saving.")
    cancel:SetDimensions(100, 30)
    cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    local save = T().Button("FurysArmoryGroupEditSave", win, "Save", Save, "Saves the group. Nothing is put on: press Wear on the Groups tab for that.", "main")
    save:SetDimensions(100, 30)
    save:SetAnchor(RIGHT, cancel, LEFT, -8, 0)
    T().SkinAll(win)
end

-- id = the group to change, or nil for a new one.
function A.ShowGroupEdit(id)
    Build()
    A.HideSetEdit()
    A.HideLocations()
    local group = id and A.Groups()[id]
    st = { tags = {}, sets = {} }
    if group then
        st.id = id
        st.tags = { dps = group.tags.dps, heal = group.tags.heal, tank = group.tags.tank }
        -- a set deleted since drops out of the group here
        for loc, setId in pairs(group.sets) do
            if A.Sets()[setId] then st.sets[loc] = setId end
        end
        nameBox.edit:SetText(group.name)
        win:GetNamedChild("Title"):SetText("Edit group")
    else
        nameBox.edit:SetText("")
        win:GetNamedChild("Title"):SetText("New group")
    end
    nameHint:SetHidden(nameBox.edit:GetText() ~= "")
    Draw()
    win:SetHidden(false)
end

function A.HideGroupEdit()
    if built then win:SetHidden(true) end
    ClearMenu()
end
