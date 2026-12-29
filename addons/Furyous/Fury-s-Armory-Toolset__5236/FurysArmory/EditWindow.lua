-- Fury's Armory Toolset: what the windows with a name box share (the main window, the gear set editor and the
-- set list window): the name box, the words in front of a row, the DPS / Heal / Tank buttons, and building a
-- window one piece per frame.
local A = FurysArmory

local function T() return A.Theme end

local Edit = {}
A.EditWindow = Edit

local TAGS = { { key = "dps", text = "DPS" }, { key = "heal", text = GetString(SI_FURYSARMORY_HEAL) },
    { key = "tank", text = GetString(SI_LIBFURY_W_TANK) } }

function Edit.Caption(win, name, text, y)
    local label = WINDOW_MANAGER:CreateControl(name, win, CT_LABEL)
    label:SetFont(T().FONT_BODY)
    label:SetColor(T().SUB:UnpackRGBA())
    label:SetText(text)
    label:SetAnchor(TOPLEFT, win, TOPLEFT, 18, y)
    return label
end

-- An edit box in its frame (back.edit). Enter and Esc leave it.
function Edit.Box(name, parent, w, h)
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_EditBackdrop")
    back:SetDimensions(w, h)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", back, "ZO_DefaultEditForBackdrop")
    T().SkinEdit(back, edit, T().VIOLET)
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
    edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -8, -4)
    edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    back.edit = edit
    return back
end

-- The name box: o = { name, width, x, y, max = letters, hint = the words while it is empty, tip }. Answers the box
-- and its hint.
function Edit.NameBox(win, o)
    local back = Edit.Box(o.name, win, o.width, 30)
    back:SetAnchor(TOPLEFT, win, TOPLEFT, o.x, o.y)
    back.edit:SetMaxInputChars(o.max)
    local hint = WINDOW_MANAGER:CreateControl(o.name .. "Hint", back, CT_LABEL)
    hint:SetFont(T().FONT_BODY)
    hint:SetColor(T().MUTED:UnpackRGBA())
    hint:SetText(o.hint)
    hint:SetAnchor(LEFT, back, LEFT, 10, 0)
    hint:SetDrawLayer(DL_CONTROLS)
    hint:SetDrawLevel(10)
    back.edit:SetHandler("OnTextChanged", function(self) hint:SetHidden((self:GetText() or "") ~= "") end)
    T().Tip(back, o.tip)
    return back, hint
end

-- Buttons side by side, from 150 px in: list = { { key, text, tip, fn }, ... }. Answers { [key] = button } and the
-- last one.
function Edit.ButtonRow(win, name, y, width, list)
    local buttons, prev = {}, nil
    for _, def in ipairs(list) do
        local b = T().Button(name .. def.key, win, def.text, def.fn, def.tip)
        b:SetDimensions(width, 28)
        if prev then
            b:SetAnchor(LEFT, prev, RIGHT, 6, 0)
        else
            b:SetAnchor(TOPLEFT, win, TOPLEFT, 150, y)
        end
        prev = b
        buttons[def.key] = b
    end
    return buttons, prev
end

-- The buttons at the bottom, "what I wear" on the left, Cancel and Save on the right:
-- o = { worn, cancel, save = { fn, tip, text }, wornWidth, width }.
function Edit.BottomRow(win, name, o)
    local function Add(key, text, width, style)
        local button = T().Button(name .. key, win, text, o[zo_strlower(key)].fn, o[zo_strlower(key)].tip, style)
        button:SetDimensions(width, 30)
        return button
    end
    Add("Worn", o.worn.text, o.wornWidth):SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local cancel = Add("Cancel", GetString(SI_CANCEL), o.width)
    cancel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)
    Add("Save", GetString(SI_SAVE), o.width, "main"):SetAnchor(RIGHT, cancel, LEFT, -8, 0)
end

-- The DPS / Heal / Tank buttons. toggle(key) runs on a click; tip = the text id of their hover text.
function Edit.TagButtons(win, name, y, toggle, tip)
    local list = {}
    for i, tag in ipairs(TAGS) do
        list[i] = { key = tag.key, text = tag.text, tip = zo_strformat(GetString(tip), tostring(tag.text)),
            fn = function() toggle(tag.key) end }
    end
    return (Edit.ButtonRow(win, name, y, 100, list))
end

-- tags = { dps = true, ... }: the picked ones get their mark.
function Edit.PaintTags(buttons, tags)
    for _, tag in ipairs(TAGS) do
        buttons[tag.key]:SetText(T().Pick(tag.text, tags[tag.key] == true))
    end
end

function Edit.CopyTags(tags)
    tags = tags or {}
    return { dps = tags.dps == true, heal = tags.heal == true, tank = tags.tank == true }
end

-- A name no other set or group has: "Name", "Name 2", "Name 3"... skip = the id that may keep its own.
function Edit.FreeName(name, others, skip)
    if name == "" then return name end
    local taken = {}
    for id, other in pairs(others) do
        if id ~= skip then taken[zo_strlower(other.name)] = true end
    end
    local try, n = name, 1
    while taken[zo_strlower(try)] do
        n = n + 1
        try = name .. " " .. n
    end
    return try
end

-- A window built in steps (makeSteps answers a list of functions): Build() makes all of it now, Prebuild() one piece
-- per frame in the background; a Build() before that is done makes the rest at once.
function Edit.Builder(makeSteps)
    local steps, nextStep, prebuilding = nil, 1, false
    local builder = { built = false }
    local function Step()
        local step = steps[nextStep]
        nextStep = nextStep + 1
        step()
        if nextStep > #steps then builder.built = true end
    end
    function builder.Build()
        if builder.built then return end
        steps = steps or makeSteps()
        while not builder.built do Step() end
    end
    function builder.Prebuild()
        if builder.built or prebuilding then return end
        prebuilding = true
        steps = steps or makeSteps()
        local function Next()
            if builder.built then return end
            Step()
            if not builder.built then zo_callLater(function() Next() end, 0) end
        end
        zo_callLater(function() Next() end, 0)
    end
    return builder
end
