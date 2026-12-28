RotationHelper = RotationHelper or {}
local RH = RotationHelper
local Panel = { rows = {}, barRows = {}, scroll = 0, page = "editor" }
RH.Panel = Panel
local T = RH.T or function(text) return text end
local F = RH.F or string.format

local WIDTH, HEIGHT = 855, 820
-- Left: the priority list, a window onto a longer list (prebuff, rotation,
-- each execute rotation under its own header, then the add button), scrolled
-- with the mouse wheel.
local ROW_TOP, ROW_STEP, VISIBLE_ROWS, DRAG_THRESHOLD = 126, 40, 16, 6
local LIST_WIDTH = 265
local MAX_PHASES = 4
-- Right: the slotted skills by bar, or one skill's settings; under them the
-- saved rotations.
local RIGHT_X, RIGHT_WIDTH = 334, 497
local BAR_GAP = 12
local BAR_WIDTH = math.floor((RIGHT_WIDTH - BAR_GAP) / 2)
local BAR_TOP, BAR_STEP, BAR_HEADER = 126, 34, 24
local ROTATION_TOP = 595
local FIELDS_BELOW_TYPE, FIELD_STEP = 59, 62
-- 0.11.52: the skill's name, then its type badge right after it.
local TITLE_MAX, BADGE_WIDTH = 208, 96
local TYPE_NAME = {dot = "DoT", direct = "Direct", burst = "Burst", buff = "Buff", ultimate = "Ulti", heal = "Heal"}
local MENU_STEP = 38

-- 0.11.55: a skill in the ultimate slot (or read as an ultimate).
local function ultimateRow(row)
    if not row then return false end
    if row.automatic and row.automatic.kind == "ultimate" then return true end
    for _, location in ipairs(row.locations or {}) do
        if location.slot == 8 then return true end
    end
    return false
end
local LEFT_MOUSE = MOUSE_BUTTON_INDEX_LEFT or 1
local FONT = "$(BOLD_FONT)|%d|soft-shadow-thick"
local TIMED = {dot = true, buff = true, summon = true}
local PREBUFF, MAIN = -1, 0
local COLOR = {
    window = {0.045, 0.065, 0.075, 0.96},
    button = {0.085, 0.12, 0.14, 0.96},
    active = {0.12, 0.31, 0.27, 1},
    row = {0.055, 0.08, 0.095, 1},
    rowHover = {0.075, 0.11, 0.13, 1},
    rowSelected = {0.11, 0.27, 0.25, 1},
    ghost = {0.17, 0.4, 0.36, 0.95},
    empty = {0.04, 0.055, 0.065, 1},
    prebuff = {0.05, 0.12, 0.17, 1},
    main = {0.05, 0.14, 0.1, 1},
    header = {0.16, 0.11, 0.05, 1},
    track = {0.07, 0.1, 0.12, 1},
    thumb = {0.3, 0.45, 0.48, 1},
    edge = {0.22, 0.32, 0.35, 0.9},
    separator = {0.23, 0.33, 0.36, 1},
    text = {0.86, 0.9, 0.91, 1},
    bright = {0.91, 0.94, 0.95, 1},
    muted = {0.5, 0.54, 0.56, 1},
    hover = {0.5, 1, 0.78, 1},
    cyan = {0.45, 0.85, 1, 1},
    warning = {1, 0.78, 0.35, 1},
    -- The on/off switch: TCBG's own colours.
    switchOn = {0x8c / 255, 0x73 / 255, 0x3f / 255, 1}, switchOnEdge = {0xd9 / 255, 0xb1 / 255, 0x66 / 255, 1},
    knobOn = {0xf3 / 255, 0xe4 / 255, 0xc4 / 255, 1},
    switchOff = {0x14 / 255, 0x13 / 255, 0x11 / 255, 1}, switchOffEdge = {0x34 / 255, 0x2f / 255, 0x26 / 255, 1},
    knobOff = {0x7a / 255, 0x72 / 255, 0x65 / 255, 1},
}
-- Every fixed text with its control, so a language change can rewrite them.
local texts = {}
local function setSource(control, text, method)
    method = method or "SetText"
    control[method](control, T(text))
    if text ~= "" then texts[#texts + 1] = {control = control, text = text, method = method} end
end
-- The game fonts have no arrow glyphs, so arrows, buttons and check boxes
-- use ESO's own art: {normal, pressed, mouse-over, disabled}.
local ART = {
    -- 0.11.113: only art of the game itself. 0.11.112's own pictures (art/)
    -- did not load in game and showed as white squares.
    close = "EsoUI/Art/Buttons/closeButton_up.dds",
    checked = "EsoUI/Art/Buttons/checkbox_checked.dds",
    unchecked = "EsoUI/Art/Buttons/checkbox_unchecked.dds",
    checkedDisabled = "EsoUI/Art/Buttons/checkbox_checked_disabled.dds",
    uncheckedDisabled = "EsoUI/Art/Buttons/checkbox_disabled.dds",
    left = {"EsoUI/Art/Buttons/leftArrow_up.dds", "EsoUI/Art/Buttons/leftArrow_down.dds",
        "EsoUI/Art/Buttons/leftArrow_over.dds", "EsoUI/Art/Buttons/leftArrow_disabled.dds"},
    right = {"EsoUI/Art/Buttons/rightArrow_up.dds", "EsoUI/Art/Buttons/rightArrow_down.dds",
        "EsoUI/Art/Buttons/rightArrow_over.dds", "EsoUI/Art/Buttons/rightArrow_disabled.dds"},
    gear = {"EsoUI/Art/ChatWindow/chat_options_up.dds", "EsoUI/Art/ChatWindow/chat_options_down.dds",
        "EsoUI/Art/ChatWindow/chat_options_over.dds", "EsoUI/Art/ChatWindow/chat_options_up.dds"},
}

local function backdrop(name, parent, x, y, width, height, color)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    if x then control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y) else control:SetAnchorFill() end
    if width then control:SetDimensions(width, height) end
    control:SetCenterColor(unpack(color or COLOR.window))
    control:SetEdgeColor(unpack(COLOR.edge))
    control:SetEdgeTexture("", 1, 1, 1)
    return control
end

-- A page: everything of one view, hidden or shown together.
local function container(name, parent)
    local control = backdrop(name, parent, nil, nil, nil, nil, {0, 0, 0, 0})
    control:SetEdgeColor(0, 0, 0, 0)
    return control
end

local function label(name, parent, text, x, y, width, height, size)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, height)
    control:SetFont(string.format(FONT, size or 17))
    control:SetColor(unpack(COLOR.text))
    setSource(control, text or "")
    return control
end

-- One line inside a box: as tall as the box and centred in it, so the space
-- above and under the text is the same.
local function centered(control)
    control:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    control:SetMaxLineCount(1)
    control:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return control
end

local function boxLabel(name, box, text, x, width, height, size)
    return centered(label(name, box, text, x, 0, width, height, size))
end

-- Edit boxes have no alignment of their own: the field gets the height of
-- its text and is placed in the middle; the box around it takes the click.
local function centerEdit(edit, box, width, height, left, right)
    local text = edit:GetFontHeight() or 17
    edit:ClearAnchors()
    edit:SetDimensions(width - left - right, text)
    edit:SetAnchor(TOPLEFT, box, TOPLEFT, left, math.max(0, math.floor((height - text) / 2 + 0.5)))
    box:SetMouseEnabled(true)
    box:SetHandler("OnMouseUp", function(_, mouseButton)
        if mouseButton == LEFT_MOUSE then edit:TakeFocus() end
    end)
end

-- ESO draws a child above its parent. The coloured frame is therefore the
-- parent and the clickable button is its child: a backdrop placed inside the
-- button would be drawn over, and hide, the button's own text.
local function button(name, parent, text, x, y, width, height, callback)
    local frame = backdrop(name .. "Frame", parent, x, y, width, height, COLOR.button)
    local control = WINDOW_MANAGER:CreateControl(name, frame, CT_BUTTON)
    control:SetAnchorFill()
    control:SetFont(string.format(FONT, 17))
    control:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    control:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    control:SetNormalFontColor(unpack(COLOR.text))
    control:SetMouseOverFontColor(unpack(COLOR.hover))
    control:SetPressedFontColor(1, 1, 1, 1)
    control:SetDisabledFontColor(0.48, 0.53, 0.55, 1)
    setSource(control, text or "")
    control:SetMouseEnabled(true)
    control:SetHandler("OnClicked", callback)
    control.frame = frame
    return control
end

-- A cross that takes a click. The game's cross is drawn in the upper left of
-- its picture (its middle at 34 % / 28 %, measured in game), so the picture is
-- moved to put the cross itself in the middle of the clickable square.
local CROSS_X, CROSS_Y = 0.5 - 0.34, 0.5 - 0.283
local function crossButton(name, parent, x, y, size, art, callback)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(size, size)
    control:SetMouseEnabled(true)
    control:SetHandler("OnClicked", callback)
    local mark = WINDOW_MANAGER:CreateControl(name .. "Mark", control, CT_TEXTURE)
    mark:SetAnchor(CENTER, control, CENTER, math.floor(art * CROSS_X + 0.5), math.floor(art * CROSS_Y + 0.5))
    mark:SetDimensions(art, art)
    mark:SetTexture(ART.close)
    mark:SetMouseEnabled(false)
    control:SetHandler("OnMouseEnter", function() mark:SetColor(unpack(COLOR.hover)) end)
    control:SetHandler("OnMouseExit", function() mark:SetColor(1, 1, 1, 1) end)
    control.mark = mark
    return control
end

-- The on/off switch in TCBG's colours: a framed track with a knob, all plain
-- rectangles (the game has no plain round picture to draw them with).
local function switch(name, parent, x, y, callback)
    local width, height = 44, 24
    local function shape(suffix, left, top, w, h, level)
        local part = WINDOW_MANAGER:CreateControl(name .. suffix, parent, CT_TEXTURE)
        part:SetAnchor(TOPLEFT, parent, TOPLEFT, left, top)
        part:SetDimensions(w, h)
        part:SetDrawLevel(level)
        part:SetMouseEnabled(false)
        return part
    end
    local edge = shape("Edge", x, y, width, height, 5)
    local fill = shape("Fill", x + 1, y + 1, width - 2, height - 2, 6)
    local knob = shape("Knob", x + 3, y + 3, height - 6, height - 6, 7)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, height)
    control:SetDrawLevel(8)
    control:SetMouseEnabled(true)
    control:SetHandler("OnClicked", callback)
    control.knob = knob
    function control.Set(on)
        control.checked = on == true
        edge:SetColor(unpack(on and COLOR.switchOnEdge or COLOR.switchOffEdge))
        fill:SetColor(unpack(on and COLOR.switchOn or COLOR.switchOff))
        knob:SetColor(unpack(on and COLOR.knobOn or COLOR.knobOff))
        knob:ClearAnchors()
        knob:SetAnchor(TOPLEFT, parent, TOPLEFT, x + 3 + (on and width - height or 0), y + 3)
    end
    return control
end

-- A full-width toggle: the game's check box, a label and a transparent button
-- on top that receives the click. The square is not in the middle of the
-- game's picture (45 % / 57 %, measured in game); the picture is placed so
-- that the square is in the middle of the row, on one line with the text.
local CHECK_HEIGHT, CHECK_ART = 32, 24
local CHECK_X, CHECK_Y = 5, 2
local function checkbox(name, parent, text, x, y, width, callback, size)
    local frame = backdrop(name .. "Frame", parent, x, y, width, CHECK_HEIGHT, COLOR.button)
    local box = WINDOW_MANAGER:CreateControl(name .. "Box", frame, CT_TEXTURE)
    box:SetAnchor(TOPLEFT, frame, TOPLEFT, CHECK_X, CHECK_Y)
    box:SetDimensions(CHECK_ART, CHECK_ART)
    box:SetMouseEnabled(false)
    local caption = boxLabel(name .. "Text", frame, text, CHECK_HEIGHT + 4, width - CHECK_HEIGHT - 10, CHECK_HEIGHT, size or 17)
    local control = WINDOW_MANAGER:CreateControl(name, frame, CT_BUTTON)
    control:SetAnchorFill()
    control:SetMouseEnabled(true)
    control:SetHandler("OnClicked", function(...) if control.editable ~= false then callback(...) end end)
    control.frame, control.box, control.caption = frame, box, caption
    return control
end

-- A box that cannot be changed now is faded and takes no click.
local function setCheckbox(control, checked, editable)
    control.checked, control.editable = checked, editable == true
    control:SetEnabled(control.editable)
    if editable then
        control.box:SetTexture(checked and ART.checked or ART.unchecked)
    else
        control.box:SetTexture(checked and ART.checkedDisabled or ART.uncheckedDisabled)
    end
    control.frame:SetAlpha(editable and 1 or 0.55)
    control.caption:SetColor(unpack(editable and COLOR.text or COLOR.muted))
end

local function place(control, x, top)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, Panel.window, TOPLEFT, x, top)
end

local function mousePoint()
    local x, y = GetUIMousePosition()
    return x or 0, y or 0
end

-- The mouse in the panel's own coordinates (the panel may be scaled).
local function localPoint()
    local x, y = mousePoint()
    local left = Panel.window.GetLeft and Panel.window:GetLeft() or 0
    local top = Panel.window.GetTop and Panel.window:GetTop() or 0
    local scale = Panel.scale or 1
    return (x - (left or 0)) / scale, (y - (top or 0)) / scale
end

local function now()
    return type(GetFrameTimeSeconds) == "function" and GetFrameTimeSeconds() or 0
end

-- Skill rules -------------------------------------------------------------------
-- The panel offers four types. DoT keeps a timed kind (DoT, summon), Buff
-- is a timed effect on the player that deals no damage (0.11.52), Direct
-- keeps an instant one (attack, Blastbones, execute, ultimate); the profile
-- maps the choice onto the skill's own kind. Burst is pressed only once its
-- full time has passed since its last cast.

local ROLE_LABEL = {pet = "Pet", direct = "Direct", dot = "DoT", burst = "Burst", buff = "Buff",
    heal = "İyileştirme", utility = "Destek", ultimate = "Ulti"}
local function typeLabel(kind, row)
    local automatic = row and row.automatic or {}
    -- The role describes the skill; the three buttons below describe when
    -- to suggest it again. A pet or buff need not be labelled as damage.
    local role = automatic.role or row and row.role
    -- A support skill the player put into a list is used as what
    -- its type says there (Shattering Knife: "Direct", not "Destek").
    local listed = row and (row.section ~= nil or (row.member and next(row.member) ~= nil))
    if role == "utility" and listed then role = nil end
    if role and (automatic.kind == nil or automatic.kind == kind) and ROLE_LABEL[role] then
        return T(ROLE_LABEL[role])
    end
    if kind == "summon" then return "Pet" end
    if kind == "buff" then return "Buff" end
    if kind == "ultimate" then return T("Ulti") end
    local skillType = RH.Profile.TypeOf(kind)
    return skillType == "dot" and "DoT" or skillType == "direct" and "Direct" or skillType == "burst" and "Burst"
        or skillType == "buff" and "Buff" or skillType == "heal" and (kind == "hot" and "Heal over time" or "Heal")
        or T("Tür seçilmedi")
end

-- "Only when a corpse is there" is a choice only for a skill that can be
-- cast without a corpse but uses one when there is (Unnerving Boneyard).
local function corpseOption(row)
    local automatic = row and row.automatic or {}
    return automatic.consumesCorpse == true and not automatic.requiresCorpse
end

-- The saved choice, else the catalog's.
local function corpseChoice(row)
    if not corpseOption(row) then return false end
    local automatic = row and row.automatic or {}
    local config = row and row.settings or {}
    if config.needsCorpse ~= nil then return config.needsCorpse == true end
    return automatic.wantsCorpse == true
end

-- "2", "2,5" (2.5 in English): a short number for the lists.
local function shortNumber(value)
    local text = string.format("%.1f", value or 0):gsub("%.0$", "")
    if RH.Decimal then return RH.Decimal(text) end
    return (text:gsub("%.", ","))
end

-- "Her kaç skillde bir": Direct, Burst and Crystal Weapon.
local function hasInterval(kind, automatic)
    local skillType = RH.Profile.TypeOf(kind)
    return skillType == "direct" or skillType == "burst"
        or skillType == "buff" and automatic ~= nil and automatic.castInterval ~= nil
end

-- Type and timing of a skill, e.g. "DoT · 1,5 sn kala".
local function ruleSummary(data)
    local config = data.settings or {}
    local kind = config.kind or data.kind
    local parts = {typeLabel(kind, data)}
    if data.automatic and data.automatic.werewolfFury then parts[#parts + 1] = "1000 Fury" end
    if RH.Profile.TypeOf(kind) ~= nil then
        local skillType = RH.Profile.TypeOf(kind)
        if (config.everyNCasts or 0) > 0 and hasInterval(kind, data.automatic) then
            parts[#parts + 1] = F("her %s skillde bir", config.everyNCasts)
        elseif TIMED[kind] and (config.refreshBefore or 0) > 0 then
            parts[#parts + 1] = F("%s sn kala", shortNumber(config.refreshBefore))
        elseif kind == "burst" and (config.duration or 0) > 0 then
            parts[#parts + 1] = F("%s sn dolunca", shortNumber(config.duration))
        end
    end
    if kind == "heal" or kind == "hot" then parts[#parts + 1] = F("can %%%s altında", tostring(config.healBelow or 60)) end
    if corpseChoice(data) then parts[#parts + 1] = T("ceset şart") end
    return table.concat(parts, " · ")
end

local function selectedSkill()
    for _, row in ipairs(Panel.skills or {}) do
        if row.key == Panel.editing then return row end
    end
end

local function setSelected(field, value)
    if not Panel.editing then return end
    RH.Profile.Set(Panel.editing, field, value)
    Panel.Refresh()
end

local function chooseType(choice)
    local row = selectedSkill()
    if not row then return end
    local kind = RH.Profile.KindForType(row, choice)
    -- Choosing what the addon reads anyway is the same as "Otomatik".
    setSelected("kind", row.automatic and row.automatic.kind == kind and "auto" or kind)
end

local function currentValue(field, fallback)
    local row = selectedSkill()
    local config = row and row.settings or {}
    if config[field] ~= nil then return config[field] end
    if row and row[field] ~= nil then return row[field] end
    return fallback
end

-- 0.11.58: `shift` moves the controls right for a longer title.
local function numeric(parent, name, title, field, x, y, minimum, maximum, step, suffix, help, shift)
    shift = shift or 0
    local group = { field = field, minimum = minimum, maximum = maximum, step = step, x = x, parent = parent, shift = shift }
    group.label = centered(label(name .. "Label", parent, title, x, y, 285 + shift, 25, 17))
    group.help = label(name .. "Help", parent, help or "", x, y + 30, 495, 18, 13)
    local function commit(value)
        if Panel.refreshing then return end
        value = tonumber((tostring(value):gsub(",", ".")))
        if not value or value ~= value or value == math.huge or value == -math.huge then
            Panel.Refresh()
            return
        end
        value = math.max(minimum, math.min(maximum, value))
        value = math.floor(value / step + 0.5) * step
        if group.normalize then value = group.normalize(value) end
        setSelected(field, value)
    end
    local function current()
        if group.current then return group.current() end
        return currentValue(field, minimum)
    end
    group.minus = button(name .. "Minus", parent, "-", x + 286 + shift, y - 2, 30, 29, function()
        commit(current() - step)
    end)
    group.box = backdrop(name .. "Box", parent, x + 320 + shift, y - 2, 67, 29, COLOR.row)
    -- EditBox controls cannot align their text (that is a label-only API),
    -- so the field is padded inside its box instead.
    group.edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", group.box, "ZO_DefaultEditForBackdrop")
    group.edit:SetFont(string.format(FONT, 18))
    -- The number sits in the middle of its box, also while typing.
    group.measure = label(name .. "Measure", group.box, "", 0, 0, 67, 29, 18)
    group.measure:SetHidden(true)
    function group.Center()
        group.measure:SetText(group.edit:GetText() or "")
        local width = group.measure:GetTextWidth() or 0
        centerEdit(group.edit, group.box, 67, 29, math.max(4, math.floor((67 - width) / 2 + 0.5)), 2)
    end
    group.edit:SetHandler("OnTextChanged", group.Center)
    group.edit:SetMaxInputChars(6)
    group.edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    group.edit:SetHandler("OnEscape", function(self) Panel.Refresh(); self:LoseFocus() end)
    group.edit:SetHandler("OnFocusLost", function(self) commit(self:GetText()) end)
    group.plus = button(name .. "Plus", parent, "+", x + 391 + shift, y - 2, 30, 29, function()
        commit(current() + step)
    end)
    group.suffix = label(name .. "Suffix", parent, suffix or "", x + 429 + shift, y, 60 - shift, 25, 14)
    centered(group.suffix)
    return group
end

-- Shows a number field at a height, or hides all of it: a setting that does
-- not apply to the chosen type is not shown at all.
local function placeNumeric(group, y, visible)
    local x, shift = group.x, group.shift or 0
    local parts = {
        {group.label, 0, 0}, {group.help, 0, 30}, {group.minus.frame, 286 + shift, -2},
        {group.box, 320 + shift, -2}, {group.plus.frame, 391 + shift, -2}, {group.suffix, 429 + shift, 0},
    }
    for _, part in ipairs(parts) do
        local control = part[1]
        control:SetHidden(not visible)
        if visible then place(control, x + part[2], y + part[3]) end
    end
    group.visible = visible
end

local function setNumeric(group, value)
    value = value or 0
    group.edit:SetText(string.format(group.step < 1 and "%.1f" or "%d", value))
    group.Center()
    group.minus:SetEnabled(value > group.minimum)
    group.plus:SetEnabled(value < group.maximum)
end

-- Opens a skill's settings in the right column (nil: back to the skills).
local function editSkill(key)
    Panel.editing = key
    Panel.typeMenuOpen = nil
    Panel.Refresh()
end

-- The priority list ------------------------------------------------------------
local function sectionTitle(section)
    if section == PREBUFF then return "PREBUFF", "Savaş öncesi", COLOR.cyan, COLOR.prebuff end
    if section == MAIN then return "ROTASYON", "Savaşta", COLOR.hover, COLOR.main end
    return "EXECUTE", nil, COLOR.warning, COLOR.header
end

local function paintRow(control)
    local data = control.data
    if not data then return end
    local selected = data.key == Panel.editing
    control.frame:SetCenterColor(unpack(selected and COLOR.rowSelected or control.hovered and COLOR.rowHover or COLOR.row))
end

-- Rows draw at level 1, the dragged skill's ghost above them. Everything on
-- a row sits above its own background, or the background hides it (the skill
-- icon disappeared that way in 0.7.1).
local function setRowLevel(row, level)
    row.frame:SetDrawLevel(level)
    for _, part in ipairs({row.rank, row.icon, row.name, row.hint, row.button}) do
        part:SetDrawLevel(level + 1)
    end
    row.remove:SetDrawLevel(level + 2)
    row.remove.mark:SetDrawLevel(level + 3)
end

-- Mouse wheel over any part of the list scrolls it, one row per notch.
function Panel.ScrollBy(rows)
    if not Panel.items then return end
    local maximum = math.max(0, #Panel.items - VISIBLE_ROWS)
    local scroll = math.max(0, math.min(maximum, Panel.scroll + rows))
    if scroll == Panel.scroll then return false end
    Panel.scroll = scroll
    if not Panel.drag then Panel.LayoutList() end
    return true
end

local function onWheel(_, delta)
    if Panel.drag then return end
    Panel.ScrollBy(-(delta or 0))
end

-- Dragging ------------------------------------------------------------------
-- A skill is dragged from the bar list on the right into a section of the
-- priority list, or within the priority list (also from one section into
-- another, or out of it onto the right side to take it out). OnMouseDown arms
-- it, the window's OnUpdate follows the mouse and OnMouseUp on the pressed
-- control drops it. While dragging, a ghost of the skill follows the mouse
-- and the list opens a gap where it would land. A press that moves less than
-- a few pixels stays a click, which opens the skill's settings.
local updateDrag

-- The list without the dragged row (when it comes from the list).
local function baseItems(drag)
    if drag.base and drag.baseSource == Panel.items then return drag.base end
    if drag.source ~= "list" then return Panel.items end
    local base = {}
    for _, item in ipairs(Panel.items) do
        if item.kind ~= "skill" or item.section ~= drag.section or item.data.key ~= drag.key then
            base[#base + 1] = item
        end
    end
    drag.base, drag.baseSource = base, Panel.items
    return base
end

-- Where a gap before base[k] lands: its section and position there.
local function resolveDrop(base, k)
    k = math.max(2, math.min(#base + 1, k))
    while k > 2 and base[k - 1] and base[k - 1].kind == "add" do k = k - 1 end
    local previous = base[k - 1]
    if not previous or previous.section == nil then return nil end
    local section, position = previous.section, 1
    for index = 1, k - 1 do
        local item = base[index]
        if item.kind == "skill" and item.section == section then position = position + 1 end
    end
    return {k = k, section = section, position = position}
end

local function overList(x, y)
    return x >= 14 and x <= 24 + LIST_WIDTH + 20 and y >= ROW_TOP - 24 and y <= ROW_TOP + VISIBLE_ROWS * ROW_STEP + 24
end

local function endDrag()
    local drag = Panel.drag
    Panel.drag = nil
    if Panel.window then Panel.window:SetHandler("OnUpdate", nil) end
    if Panel.ghost then Panel.ghost:SetHidden(true) end
    if drag and drag.moved and Panel.LayoutList then Panel.LayoutList() end
    return drag
end

updateDrag = function()
    local drag = Panel.drag
    if not drag then return end
    local mx, my = mousePoint()
    if not drag.moved and math.abs(my - drag.startY) < DRAG_THRESHOLD and math.abs(mx - drag.startX) < DRAG_THRESHOLD then return end
    drag.moved = true
    local x, y = localPoint()
    -- Near the top or bottom edge the list scrolls on its own.
    if overList(x, y) and now() - (drag.scrolledAt or -1) > 0.12 then
        if y < ROW_TOP + 10 and Panel.ScrollBy(-1) ~= false then drag.scrolledAt = now()
        elseif y > ROW_TOP + VISIBLE_ROWS * ROW_STEP - 10 and Panel.ScrollBy(1) ~= false then drag.scrolledAt = now() end
    end
    local base = baseItems(drag)
    drag.target = nil
    local targetK
    if overList(x, y) then
        local k = math.floor((y - ROW_TOP) / ROW_STEP + 0.5) + Panel.scroll + 1
        drag.target = resolveDrop(base, k)
        targetK = drag.target and drag.target.k
    end
    -- The ghost follows every frame; the list only needs another layout
    -- when the insertion point or scroll position actually changes.
    if not drag.laidOut or drag.targetK ~= targetK or drag.scroll ~= Panel.scroll or drag.renderedItems ~= Panel.items then
        local shown = base
        if targetK then
            shown = {}
            for index, item in ipairs(base) do
                if index == targetK then shown[#shown + 1] = {kind = "gap", section = drag.target.section} end
                shown[#shown + 1] = item
            end
            if targetK > #base then shown[#shown + 1] = {kind = "gap", section = drag.target.section} end
        end
        Panel.LayoutList(shown)
        drag.laidOut, drag.targetK, drag.scroll = true, targetK, Panel.scroll
        drag.renderedItems = Panel.items
    end
    local ghost = Panel.ghost
    if not drag.ghostShown then
        ghost.icon:SetTexture(drag.icon or "")
        ghost.caption:SetText(drag.name or "")
        ghost:SetHidden(false)
        drag.ghostShown = true
    end
    local ghostX, ghostY = math.max(0, x - 40), math.max(0, y - 19)
    if drag.ghostX ~= ghostX or drag.ghostY ~= ghostY then
        place(ghost, ghostX, ghostY)
        drag.ghostX, drag.ghostY = ghostX, ghostY
    end
end

local function startDrag(source, key, extra)
    endDrag()
    local mx, my = mousePoint()
    Panel.drag = { source = source, key = key, startX = mx, startY = my }
    for field, value in pairs(extra or {}) do Panel.drag[field] = value end
    Panel.window:SetHandler("OnUpdate", updateDrag)
end

-- Drops the dragged skill; returns true when it was a drag (not a click).
local function finishDrag()
    if Panel.drag then updateDrag() end
    local drag = endDrag()
    if not drag or not drag.moved then return false, drag end
    local target = drag.target
    if target then
        local position = target.position
        if drag.source == "bar" and RH.Profile.IsAssigned(drag.key, target.section) then
            -- Already in that section: it moves; its own row is not counted.
            for index, row in ipairs(Panel.sections[target.section] or {}) do
                if row.key == drag.key and index < position then position = position - 1 end
            end
        end
        if drag.source == "list" and drag.section ~= target.section then
            RH.Profile.Unassign(drag.key, drag.section)
        end
        RH.Profile.Assign(drag.key, target.section, position)
    elseif drag.source == "list" then
        local x = localPoint()
        if x > RIGHT_X - 24 then RH.Profile.Unassign(drag.key, drag.section) end
    end
    Panel.Refresh()
    return true, drag
end

-- Scroll bar dragging ---------------------------------------------------------
local function thumbMetrics()
    local maximum = math.max(0, #(Panel.items or {}) - VISIBLE_ROWS)
    local track = VISIBLE_ROWS * ROW_STEP - 2
    local height = maximum > 0 and math.max(30, math.floor(track * VISIBLE_ROWS / #Panel.items)) or track
    return maximum, track, height
end

local function setScroll(scroll)
    local maximum = thumbMetrics()
    scroll = math.max(0, math.min(maximum, math.floor(scroll + 0.5)))
    if scroll ~= Panel.scroll then
        Panel.scroll = scroll
        Panel.LayoutList()
    end
end

local function updateThumb()
    local drag = Panel.thumbDrag
    if not drag then return end
    local maximum, track, height = thumbMetrics()
    if maximum == 0 or track <= height then return end
    local _, y = mousePoint()
    setScroll(drag.scroll + (y - drag.startY) / (Panel.scale or 1) * maximum / (track - height))
end

-- jump: a press on the track first brings the thumb's middle under the mouse.
function Panel.StartThumbDrag(jump)
    if Panel.drag then return end
    local maximum, track, height = thumbMetrics()
    if maximum == 0 then return end
    if jump then
        local _, y = localPoint()
        setScroll((y - ROW_TOP - height / 2) / (track - height) * maximum)
    end
    local _, startY = mousePoint()
    Panel.thumbDrag = { startY = startY, scroll = Panel.scroll }
    Panel.StopWindowMove()
    Panel.window:SetHandler("OnUpdate", updateThumb)
    if EVENT_GLOBAL_MOUSE_UP and EVENT_MANAGER then
        EVENT_MANAGER:RegisterForEvent("RotationHelperPanelScrollRelease", EVENT_GLOBAL_MOUSE_UP, function(_, mouseButton)
            if mouseButton == LEFT_MOUSE then Panel.EndThumbDrag() end
        end)
    end
end

function Panel.EndThumbDrag(cancel)
    if not Panel.thumbDrag then return end
    if not cancel then updateThumb() end
    Panel.thumbDrag = nil
    Panel.window:SetHandler("OnUpdate", nil)
    if EVENT_GLOBAL_MOUSE_UP and EVENT_MANAGER then
        EVENT_MANAGER:UnregisterForEvent("RotationHelperPanelScrollRelease", EVENT_GLOBAL_MOUSE_UP)
    end
end

-- 0.11.111: ESO moved the whole window when the scroll bar was pressed: the
-- press did not reach the narrow bar, and a movable window follows any press
-- that nothing else takes. The window is no longer movable by itself. A press
-- is judged by where the mouse is, whichever control reports it: over the
-- scroll bar it scrolls, on the empty background it moves the window.
function Panel.PressScroll()
    if Panel.drag or Panel.page == "settings" or not Panel.scrollThumb or Panel.scrollThumb:IsHidden() then return false end
    local maximum, track, height = thumbMetrics()
    if maximum == 0 then return false end
    local x, y = localPoint()
    local left = 24 + LIST_WIDTH + 1
    if x < left or x > left + 18 or y < ROW_TOP - 4 or y > ROW_TOP + track + 4 then return false end
    local top = ROW_TOP + (track - height) * Panel.scroll / maximum
    Panel.StartThumbDrag(y < top - 1 or y > top + height + 1)
    return true
end

local MOVE_RELEASE = "RotationHelperPanelMoveRelease"
function Panel.StartWindowMove()
    if Panel.drag or Panel.thumbDrag then return end
    Panel.window:SetMovable(true)
    Panel.window:StartMoving()
    if EVENT_GLOBAL_MOUSE_UP and EVENT_MANAGER then
        EVENT_MANAGER:RegisterForEvent(MOVE_RELEASE, EVENT_GLOBAL_MOUSE_UP, function(_, mouseButton)
            if mouseButton == LEFT_MOUSE then Panel.StopWindowMove() end
        end)
    end
end

function Panel.StopWindowMove()
    Panel.window:StopMovingOrResizing()
    Panel.window:SetMovable(false)
    if EVENT_GLOBAL_MOUSE_UP and EVENT_MANAGER then
        EVENT_MANAGER:UnregisterForEvent(MOVE_RELEASE, EVENT_GLOBAL_MOUSE_UP)
    end
end

local function createRow(parent, index)
    local row = { index = index }
    local name = "RotationHelperPanelRow" .. index
    row.frame = backdrop(name, parent, 24, ROW_TOP + (index - 1) * ROW_STEP, LIST_WIDTH, 38, COLOR.row)
    row.rank = boxLabel(name .. "Rank", row.frame, "", 7, 20, 38, 16)
    row.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row.frame, CT_TEXTURE)
    row.icon:SetAnchor(TOPLEFT, row.frame, TOPLEFT, 30, 5)
    row.icon:SetDimensions(28, 28)
    row.name = label(name .. "Name", row.frame, "", 65, 1, LIST_WIDTH - 101, 22, 15)
    row.name:SetMaxLineCount(1)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.hint = label(name .. "Hint", row.frame, "", 65, 22, LIST_WIDTH - 101, 16, 10)
    row.hint:SetMaxLineCount(1)
    row.hint:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.button = WINDOW_MANAGER:CreateControl(name .. "Select", row.frame, CT_BUTTON)
    row.button:SetAnchorFill()
    row.button:SetMouseEnabled(true)
    row.button:SetHandler("OnMouseWheel", onWheel)
    row.button:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton ~= LEFT_MOUSE or not row.data then return end
        startDrag("list", row.data.key, {section = row.section, fromItem = row.item,
            icon = row.data.icon, name = row.data.name})
    end)
    row.button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton ~= LEFT_MOUSE then return end
        local dragged, drag = finishDrag()
        if not dragged and drag and upInside then editSkill(drag.key) end
    end)
    row.button:SetHandler("OnMouseEnter", function() row.hovered = true; paintRow(row) end)
    row.button:SetHandler("OnMouseExit", function() row.hovered = false; paintRow(row) end)
    -- Takes the skill out of this section.
    row.remove = crossButton(name .. "Remove", row.button, LIST_WIDTH - 32, 7, 24, 24, function()
        if not row.data then return end
        RH.Profile.Unassign(row.data.key, row.section)
        Panel.Refresh()
    end)
    return row
end

-- A section's header: "PREBUFF  Savaş öncesi", "ROTASYON  Savaşta" or
-- "EXECUTE  Can % [20] altı  Kaldır" in the compact priority column.
local function createHeader(parent, section)
    local header = { section = section }
    local name = "RotationHelperPanelSection" .. (section == PREBUFF and "Prebuff" or section == MAIN and "Main" or ("Execute" .. section))
    local title, caption, titleColor, color = sectionTitle(section)
    header.frame = backdrop(name, parent, 24, ROW_TOP, LIST_WIDTH, 38, color)
    header.frame:SetMouseEnabled(true)
    header.frame:SetHandler("OnMouseWheel", onWheel)
    header.title = boxLabel(name .. "Title", header.frame, title, 8, 100, 38, 15)
    header.title:SetColor(unpack(titleColor))
    if section > MAIN then header.title:SetFont(string.format(FONT, 14)) end
    header.copy = button(name .. "Copy", header.frame, "", 78, 6, 20, 26, function()
        local index, problem = RH.Profile.CopySection(header.section)
        if not index then
            if RH.Print then RH.Print(problem) end
            return
        end
        Panel.confirmRemove = nil
        Panel.Refresh()
        for at, item in ipairs(Panel.items) do
            if item.kind == "header" and item.section == index then Panel.scroll = at - 1; break end
        end
        Panel.LayoutList()
    end)
    -- Right after the title, whose width depends on the language.
    function header.Arrange()
        header.title:SetDimensions(100, 38)
        local copyX = 12 + math.ceil(header.title:GetTextWidth() or 66)
        header.title:SetDimensions(copyX - 11, 38)
        header.copy.frame:ClearAnchors()
        header.copy.frame:SetAnchor(TOPLEFT, header.frame, TOPLEFT, copyX, 6)
    end
    header.Arrange()
    -- Two overlapping sheets: no extra texture or unsupported font glyph.
    header.copySheets = {}
    for index, offset in ipairs({{3, 4}, {7, 8}}) do
        local sheet = backdrop(name .. "CopySheet" .. index, header.copy.frame, offset[1], offset[2], 10, 13, COLOR.button)
        sheet:SetEdgeColor(unpack(COLOR.bright))
        sheet:SetMouseEnabled(false)
        header.copySheets[index] = sheet
    end
    header.copy:SetHandler("OnMouseWheel", onWheel)
    if section <= MAIN then
        header.caption = boxLabel(name .. "Caption", header.frame, caption, 118, LIST_WIDTH - 126, 38, 12)
        return header
    end
    header.before = boxLabel(name .. "Before", header.frame, "Can %", 104, 34, 38, 10)
    header.box = backdrop(name .. "Box", header.frame, 140, 4, 40, 30, COLOR.row)
    header.edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Percent", header.box, "ZO_DefaultEditForBackdrop")
    header.edit:SetFont(string.format(FONT, 17))
    header.edit:SetMaxInputChars(4)
    -- EditBox has no alignment API. Measure the same font with a label and
    -- center the editable text itself; it remains centered while typing.
    header.measure = label(name .. "Measure", header.box, "", 0, 0, 40, 30, 17)
    header.measure:SetHidden(true)
    header.CenterPercent = function()
        header.measure:SetText(header.edit:GetText() or "")
        local width = header.measure:GetTextWidth() or 0
        local height = header.edit:GetFontHeight() or 17
        local left = math.max(2, math.floor((40 - width) / 2 + 0.5))
        header.edit:ClearAnchors()
        header.edit:SetDimensions(math.max(1, 40 - left - 2), height)
        header.edit:SetAnchor(TOPLEFT, header.box, TOPLEFT, left, math.max(0, math.floor((30 - height) / 2 + 0.5)))
    end
    header.edit:SetHandler("OnTextChanged", header.CenterPercent)
    header.edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    header.edit:SetHandler("OnEscape", function(self) Panel.Refresh(); self:LoseFocus() end)
    header.edit:SetHandler("OnFocusLost", function(self)
        if Panel.refreshing then return end
        RH.Profile.SetPhase(header.section, "percent", self:GetText())
        Panel.Refresh()
    end)
    header.after = boxLabel(name .. "After", header.frame, "altı", 183, 26, 38, 10)
    header.remove = button(name .. "Remove", header.frame, "Kaldır", LIST_WIDTH - 55, 4, 49, 30, function()
        local phase = RH.Profile.GetPhases()[header.section]
        if not phase then return end
        if Panel.confirmRemove ~= phase then
            Panel.confirmRemove = phase
        else
            Panel.confirmRemove = nil
            RH.Profile.RemovePhase(header.section)
        end
        Panel.Refresh()
    end)
    header.remove:SetFont(string.format(FONT, 11))
    return header
end

-- Shown in an empty section: where to drop skills.
local function createPlaceholder(parent, section)
    local name = "RotationHelperPanelEmpty" .. (section == PREBUFF and "Prebuff" or section == MAIN and "Main" or section)
    local frame = backdrop(name, parent, 24, ROW_TOP, LIST_WIDTH, 38, COLOR.empty)
    frame:SetMouseEnabled(true)
    frame:SetHandler("OnMouseWheel", onWheel)
    frame.text = boxLabel(name .. "Text", frame, "Skilleri buraya sürükle", 12, LIST_WIDTH - 24, 38, 13)
    frame.text:SetColor(unpack(COLOR.muted))
    return frame
end

-- Lays the visible part of the list out from a list of items (Panel.items,
-- or while dragging the same with a gap) and Panel.scroll.
function Panel.LayoutList(items)
    if not Panel.ready then return end
    items = items or Panel.items or {}
    local maximum = math.max(0, #(Panel.items or {}) - VISIBLE_ROWS)
    Panel.scroll = math.max(0, math.min(maximum, Panel.scroll or 0))
    for _, row in ipairs(Panel.rows) do row.frame:SetHidden(true); row.data, row.item = nil, nil end
    for _, header in pairs(Panel.headers) do header.frame:SetHidden(true) end
    for _, placeholder in pairs(Panel.placeholders) do placeholder:SetHidden(true) end
    Panel.addButton.frame:SetHidden(true)
    for slot = 1, VISIBLE_ROWS do
        local index = Panel.scroll + slot
        local item = items[index]
        local top = ROW_TOP + (slot - 1) * ROW_STEP
        if item and item.kind == "skill" then
            local control = Panel.rows[slot]
            local data = item.data
            control.data, control.section = data, item.section
            -- Its index in Panel.items (the drag preview has a gap in it).
            control.item = nil
            for at, entry in ipairs(Panel.items) do if entry == item then control.item = at end end
            control.frame:SetHidden(false)
            place(control.frame, 24, top)
            setRowLevel(control, 1)
            control.rank:SetText(tostring(item.position))
            control.icon:SetTexture(data.icon or "")
            control.name:SetText(data.name or tostring(data.id))
            control.name:SetColor(unpack(COLOR.bright))
            control.hint:SetText(ruleSummary(data))
            control.hint:SetColor(unpack(RH.Profile.TypeOf((data.settings or {}).kind or data.kind) == nil
                and COLOR.warning or COLOR.text))
            paintRow(control)
        elseif item and item.kind == "header" then
            local header = Panel.headers[item.section]
            header.frame:SetHidden(false)
            place(header.frame, 24, top)
            if header.edit then
                header.edit:SetText(tostring(item.phase and item.phase.percent or ""))
                header.CenterPercent()
                header.remove:SetText(T(Panel.confirmRemove == item.phase and "Emin?" or "Kaldır"))
            end
        elseif item and item.kind == "empty" then
            local placeholder = Panel.placeholders[item.section]
            placeholder:SetHidden(false)
            place(placeholder, 24, top)
        elseif item and item.kind == "add" then
            Panel.addButton.frame:SetHidden(false)
            place(Panel.addButton.frame, 24, top)
        end
    end
    -- The scroll bar shows where the window is in the whole list.
    local track = VISIBLE_ROWS * ROW_STEP - 2
    Panel.scrollTrack:SetHidden(maximum == 0)
    Panel.scrollThumb:SetHidden(maximum == 0)
    if maximum > 0 then
        local height = math.max(30, math.floor(track * VISIBLE_ROWS / #Panel.items))
        Panel.scrollThumb:SetDimensions(8, height)
        place(Panel.scrollThumb, 24 + LIST_WIDTH + 6, ROW_TOP + math.floor((track - height) * Panel.scroll / maximum))
    end
end

-- The skills on the bars --------------------------------------------------------
local function createBarRow(parent, bar, slot, x, top)
    local row = { bar = bar, baseBar = bar, slot = slot }
    local name = "RotationHelperPanelBar" .. bar .. "Slot" .. slot
    row.frame = backdrop(name, parent, x, top, BAR_WIDTH, BAR_STEP - 2, COLOR.row)
    row.position = boxLabel(name .. "Slot", row.frame, slot == 8 and "U" or tostring(slot - 2), 5, 17, BAR_STEP - 2, 15)
    row.position:SetColor(unpack(COLOR.muted))
    row.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row.frame, CT_TEXTURE)
    row.icon:SetAnchor(TOPLEFT, row.frame, TOPLEFT, 24, 2)
    row.icon:SetDimensions(28, 28)
    row.name = label(name .. "Name", row.frame, "", 58, 0, BAR_WIDTH - 64, 20, 14)
    row.name:SetMaxLineCount(1)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.rule = label(name .. "Rule", row.frame, "", 58, 17, BAR_WIDTH - 64, 14, 10)
    row.rule:SetMaxLineCount(1)
    row.rule:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.button = WINDOW_MANAGER:CreateControl(name .. "Select", row.frame, CT_BUTTON)
    row.button:SetAnchorFill()
    row.button:SetMouseEnabled(true)
    row.button:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton ~= LEFT_MOUSE or not row.data then return end
        startDrag("bar", row.data.key, {icon = row.data.icon, name = row.data.name})
    end)
    row.button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton ~= LEFT_MOUSE then return end
        local dragged, drag = finishDrag()
        if not dragged and drag and upInside then editSkill(drag.key) end
    end)
    row.button:SetHandler("OnMouseEnter", function() row.hovered = true; Panel.PaintBarRow(row) end)
    row.button:SetHandler("OnMouseExit", function() row.hovered = false; Panel.PaintBarRow(row) end)
    return row
end

function Panel.PaintBarRow(row)
    local selected = row.data and row.data.key == Panel.editing
    row.frame:SetCenterColor(unpack(selected and COLOR.rowSelected or row.hovered and row.data and COLOR.rowHover
        or row.data and COLOR.row or COLOR.empty))
end

local function refreshBars()
    local werewolf = HOTBAR_CATEGORY_WEREWOLF ~= nil and RH.State.werewolfActive == true
    Panel.barTitles[1]:SetText(T(werewolf and "KURTADAM BARI" or "ÖN BAR"))
    Panel.barTitles[2]:SetHidden(werewolf)
    local byLocation = {}
    for _, row in ipairs(Panel.skills or {}) do
        for _, location in ipairs(row.locations or {}) do byLocation[location.bar .. ":" .. location.slot] = row end
    end
    for _, row in ipairs(Panel.barRows) do
        local transformed = werewolf and row.baseBar == HOTBAR_CATEGORY_PRIMARY
        row.bar = transformed and HOTBAR_CATEGORY_WEREWOLF or row.baseBar
        local shown = not werewolf or transformed
        row.frame:SetHidden(not shown)
        local data = byLocation[row.bar .. ":" .. row.slot]
        if not shown then data = nil end
        row.data = data
        row.icon:SetHidden(data == nil)
        row.icon:SetTexture(data and data.icon or "")
        row.name:SetText(data and data.name or T("(boş)"))
        row.name:SetColor(unpack(data and COLOR.bright or COLOR.muted))
        row.rule:SetText(data and ruleSummary(data) or "")
        row.rule:SetColor(unpack(data and RH.Profile.TypeOf((data.settings or {}).kind or data.kind) == nil
            and COLOR.warning or COLOR.text))
        Panel.PaintBarRow(row)
    end
end

-- One skill's settings (in place of the bar list).
local function refreshSkill()
    local row = selectedSkill()
    local editing = row ~= nil
    Panel.barView:SetHidden(editing)
    Panel.skillView:SetHidden(not editing)
    if not editing then return end
    local config = row.settings or {}
    Panel.skillIcon:SetTexture(row.icon or "")
    -- The corpse choice is shown only where it means something (Boneyard);
    -- the type section moves up into its place otherwise.
    local corpseShown = corpseOption(row)
    Panel.corpse.frame:SetHidden(not corpseShown)
    setCheckbox(Panel.corpse, corpseChoice(row), corpseShown)
    local procShown = row.automatic ~= nil and row.automatic.procEffectIds ~= nil
    Panel.procOnly.frame:SetHidden(not procShown)
    setCheckbox(Panel.procOnly, config.procOnly == true, procShown)
    local stackShown = row.automatic ~= nil and row.automatic.maxOnlyStacks ~= nil
    local stackOn = stackShown and config.stackMaxOnly ~= false
    Panel.stackMaxOnly.frame:SetHidden(not stackShown)
    if stackShown then
        local count = row.automatic.lightAttackStacks and (tonumber(config.boundMinStacks) or 4) or row.automatic.maxOnlyStacks
        Panel.stackMaxOnly.caption:SetText(F("Yalnızca en yüksek yükte öner (%s yük)", tostring(count)))
    end
    setCheckbox(Panel.stackMaxOnly, stackOn, stackShown)
    Panel.stackTop.frame:SetHidden(not stackShown)
    if stackShown then
        local full = row.automatic.lightAttackStacks and stackOn and (tonumber(config.boundMinStacks) or 4) or row.automatic.maxOnlyStacks
        Panel.stackTop.caption:SetText(F("Yük dolunca (%s) en üst öncelikle öner", tostring(full)))
    end
    setCheckbox(Panel.stackTop, config.stackTop == true, stackShown)
    local swapLockShown = row.automatic ~= nil and row.automatic.swapLockOption == true
    Panel.channelSwapLock.frame:SetHidden(not swapLockShown)
    setCheckbox(Panel.channelSwapLock, config.channelSwapLock == true, swapLockShown)
    local roarShown = row.automatic ~= nil and row.automatic.buffChoices ~= nil
    Panel.roarCourage.frame:SetHidden(not roarShown)
    Panel.roarFrenzy.frame:SetHidden(not roarShown)
    Panel.roarCourage.frame:SetCenterColor(unpack(config.roarBuff == "courage" and COLOR.active or COLOR.button))
    Panel.roarFrenzy.frame:SetCenterColor(unpack(config.roarBuff == "frenzy" and COLOR.active or COLOR.button))
    local powerGuard = row.automatic and row.automatic.overload ~= nil
    local goliathShown = row.automatic and row.automatic.goliath == true
    Panel.goliathSameBar.frame:SetHidden(not goliathShown)
    setCheckbox(Panel.goliathSameBar, config.goliathSameBar == true, goliathShown)
    -- 0.11.66: Pummeling Goliath's own on-screen indicator.
    Panel.goliathTracker.frame:SetHidden(not goliathShown)
    setCheckbox(Panel.goliathTracker, config.goliathTracker == true, goliathShown)
    -- 0.11.55: an ultimate slotted only for its passives is never suggested
    -- and, where the client allows it, cannot be cast in combat.
    local blockShown = RH.Profile.CanBlockUltimate(row) and not roarShown
    Panel.ultimateBlock.frame:SetHidden(not blockShown)
    local guardShown = powerGuard or row.key == "banner"
    Panel.toggleProtection.frame:SetHidden(not guardShown)
    Panel.toggleProtection.caption:SetText(T(powerGuard and "Kapattıktan sonra 3 sn yeniden açmayı engelle" or "Savaşta Banner'ı kapatmayı engelle"))
    local guardSupported = RH.ToggleGuard and RH.ToggleGuard.IsSupported()
    setCheckbox(Panel.toggleProtection, config[powerGuard and "overloadReopenLock" or "bannerCombatLock"] == true,
        guardShown and guardSupported == true)
    -- 0.11.52: the type is a badge beside the skill's name; a click opens a
    -- card with the choices. The row of type buttons is gone, so the help and
    -- the fields move up into its place.
    local typeTop = (corpseShown or procShown or guardShown or roarShown or goliathShown or stackShown) and 211 or 171
    if goliathShown or stackShown then typeTop = typeTop + 40 end
    -- 0.11.87: the channel swap lock is a third row under the stack options.
    if row.automatic ~= nil and row.automatic.swapLockOption == true then typeTop = typeTop + 40 end
    -- 0.11.116: a scribed skill with Assassin's Misery.
    local miseryShown = row.automatic ~= nil and row.automatic.miseryDebuff == true
    Panel.trackDebuff.frame:SetHidden(not miseryShown)
    setCheckbox(Panel.trackDebuff, config.trackDebuff ~= false, miseryShown)
    if miseryShown then
        place(Panel.trackDebuff.frame, RIGHT_X, typeTop)
        typeTop = typeTop + 40
    end
    setCheckbox(Panel.ultimateBlock, config.ultimateBlock == true, blockShown)
    if blockShown then
        place(Panel.ultimateBlock.frame, RIGHT_X, typeTop)
        typeTop = typeTop + 40
    end
    place(Panel.typeHelp, RIGHT_X, typeTop + 2)
    -- 0.11.56: an ultimate is always an ultimate; its badge is not a button
    -- and no type help is shown for it.
    local fixedUltimate = ultimateRow(row)
    local skillType = fixedUltimate and "ultimate" or RH.Profile.TypeOf(config.kind or row.kind)
    if roarShown then skillType = "buff" end
    -- 0.11.62: a heal is a direct heal or a heal over time.
    local healShown = skillType == "heal"
    local healKind = config.kind or row.kind
    for _, item in ipairs({Panel.healDirect, Panel.healOverTime}) do item.frame:SetHidden(not healShown) end
    if healShown then
        place(Panel.healDirect.frame, RIGHT_X, typeTop)
        place(Panel.healOverTime.frame, RIGHT_X + 253, typeTop)
        Panel.healDirect.frame:SetCenterColor(unpack(healKind ~= "hot" and COLOR.active or COLOR.button))
        Panel.healOverTime.frame:SetCenterColor(unpack(healKind == "hot" and COLOR.active or COLOR.button))
        typeTop = typeTop + 40
    end
    -- The addon's own reading is in use until a type is chosen by hand.
    local readKind = row.automatic and row.automatic.kind or row.kind
    local readType = RH.Profile.TypeOf(readKind)
    local followsAuto = fixedUltimate or (config.autoKind == true or config.kind == readKind) and not roarShown
    Panel.skillTitle:SetDimensions(TITLE_MAX, 30)
    Panel.skillTitle:SetText(row.name or "")
    local titleWidth = Panel.skillTitle.GetTextWidth and tonumber(Panel.skillTitle:GetTextWidth()) or TITLE_MAX
    titleWidth = math.max(20, math.min(TITLE_MAX, math.ceil(titleWidth) + 4))
    Panel.skillTitle:SetDimensions(titleWidth, 30)
    place(Panel.typeBadge.frame, RIGHT_X + 181 + titleWidth + 10, 125)
    Panel.typeBadge:SetText(T(TYPE_NAME[skillType] or "Yok"))
    Panel.typeBadge:SetEnabled(not roarShown and not fixedUltimate)
    Panel.typeBadge.frame:SetCenterColor(unpack(followsAuto and COLOR.active or COLOR.header))
    -- The card stays open only for the skill it was opened on.
    if Panel.typeMenuFor ~= row.key or roarShown or fixedUltimate then Panel.typeMenuOpen = nil end
    Panel.typeMenu:SetHidden(not Panel.typeMenuOpen)
    Panel.autoButton.note:SetText(F("Addon'un okuduğu: %s", T(TYPE_NAME[readType] or "yok")))
    Panel.autoButton.frame:SetCenterColor(unpack(followsAuto and COLOR.active or COLOR.button))
    -- An ultimate gets "Ulti" where the others have "Direct".
    local isUltimate = ultimateRow(row)
    local order = {Panel.autoButton, Panel.dotButton, isUltimate and Panel.ultButton or Panel.directButton,
        Panel.burstButton, Panel.buffButton, Panel.healButton}
    Panel.directButton.frame:SetHidden(isUltimate)
    Panel.ultButton.frame:SetHidden(not isUltimate)
    for index, item in ipairs(order) do
        item.frame:ClearAnchors()
        item.frame:SetAnchor(TOPLEFT, Panel.typeMenu, TOPLEFT, 6, 6 + (index - 1) * MENU_STEP)
        item.note:ClearAnchors()
        item.note:SetAnchor(TOPLEFT, Panel.typeMenu, TOPLEFT, 120, 6 + (index - 1) * MENU_STEP)
    end
    Panel.directButton.note:SetHidden(isUltimate)
    Panel.ultButton.note:SetHidden(not isUltimate)
    for choice, typeButton in pairs({dot = Panel.dotButton, direct = Panel.directButton, burst = Panel.burstButton,
        buff = Panel.buffButton, ultimate = Panel.ultButton, heal = Panel.healButton}) do
        typeButton:SetEnabled(not roarShown)
        typeButton.frame:SetCenterColor(unpack(skillType == choice
            and (followsAuto and COLOR.rowSelected or COLOR.active) or COLOR.button))
    end
    Panel.autoButton:SetEnabled(not roarShown)
    -- 0.11.60: no type help under the name (the badge says the type); only
    -- Ferocious Roar's buff choice keeps its line.
    Panel.typeHelp:SetText(roarShown and T("Seçilen buff karakterin üzerinden takip edilir. Süre oyundan okunur.") or "")
    Panel.typeHelp:SetHidden(not roarShown)
    -- Only the settings that apply to the chosen type are shown: the early
    -- refresh for DoTs and Buffs, the time for DoTs, Buffs and Bursts, the
    -- cast interval always.
    local timed = skillType == "dot" or skillType == "buff"
    local fields = {}
    if healShown then fields[#fields + 1] = Panel.healBelow end
    if powerGuard then fields[#fields + 1] = Panel.overloadOpenAt end
    -- Bound's count is the "en yüksek yük" while that choice is on.
    if row.automatic and row.automatic.lightAttackStacks and stackOn then fields[#fields + 1] = Panel.boundMinStacks end
    -- 0.11.57: only Direct and Burst skills have a cast interval; 0.11.116:
    -- and Crystal Weapon, which then needs no early refresh of its own.
    local intervalShown = not roarShown and hasInterval(config.kind or row.kind, row.automatic)
    if timed and not (intervalShown and (config.everyNCasts or 0) > 0) then fields[#fields + 1] = Panel.refreshBefore end
    if intervalShown then fields[#fields + 1] = Panel.everyNCasts end
    if not roarShown and (timed or skillType == "burst" or (healShown and healKind == "hot")) then
        fields[#fields + 1] = Panel.duration
    end
    -- 0.11.63: a heal over time can also give a longer buff of its own.
    -- 0.11.64: and a direct heal too (Healing Soul).
    if healShown then fields[#fields + 1] = Panel.buffDuration end
    for _, group in ipairs({Panel.refreshBefore, Panel.everyNCasts, Panel.duration, Panel.overloadOpenAt, Panel.boundMinStacks,
        Panel.overloadDumpPercent, Panel.healBelow, Panel.buffDuration}) do
        placeNumeric(group, 0, false)
    end
    local y = typeTop + FIELDS_BELOW_TYPE - (roarShown and 0 or 40)
    local fieldStep = #fields > 3 and 60 or FIELD_STEP
    for _, group in ipairs(fields) do
        placeNumeric(group, y, true)
        y = y + fieldStep
    end
    setNumeric(Panel.refreshBefore, config.refreshBefore or 0)
    setNumeric(Panel.everyNCasts, config.everyNCasts or 0)
    setNumeric(Panel.duration, Panel.duration.current())
    -- 0.11.59: the game's own time beside the title, to tell it from a written one.
    local gameDuration = row.duration or 0
    local durationTitle = T(healShown and healKind == "hot" and "HoT süresi" or "Süre")
    Panel.duration.label:SetText(gameDuration > 0 and F("%s (Oyunda: %s sn)", durationTitle, shortNumber(gameDuration)) or durationTitle)
    setNumeric(Panel.overloadOpenAt, config.overloadOpenAt or 491)
    setNumeric(Panel.boundMinStacks, config.boundMinStacks or 4)
    setNumeric(Panel.healBelow, config.healBelow or 60)
    setNumeric(Panel.buffDuration, config.buffDuration or 0)
    -- 0.11.38: spend every point of ultimate in the fight's last percent.
    Panel.overloadDump.frame:SetHidden(not powerGuard)
    setCheckbox(Panel.overloadDump, config.overloadDump == true, powerGuard)
    if powerGuard then
        place(Panel.overloadDump.frame, RIGHT_X, y)
        y = y + 40
        placeNumeric(Panel.overloadDumpPercent, y, true)
        setNumeric(Panel.overloadDumpPercent, config.overloadDumpPercent or 10)
        y = y + FIELD_STEP
    end
    place(Panel.skillNote, RIGHT_X, y + 2)
    local automatic = row.automatic or {}
    local automaticKind = automatic.kind or row.kind
    -- Said only where it adds something: a hand-picked type that differs
    -- from the addon's reading, or a reading that is only a guess.
    local note = ""
    if fixedUltimate then
        note = ""
    elseif healShown and healKind == "hot" and (row.duration or 0) <= 0 and (config.duration or 0) <= 0 then
        -- 0.11.65: without a time the heal over time would come back at once.
        note = T("Oyun bu heal'in süresini vermiyor: HoT süresini yaz (şimdilik 5 sn sayılıyor).")
    elseif config.kind and config.kind ~= automaticKind then
        note = F("Addon bu skili %s olarak tanıyor; sen %s seçtin.", typeLabel(automaticKind), typeLabel(config.kind))
    elseif automatic.classificationSource == "native" and not miseryShown then
        note = F("Tür oyundaki açıklamadan tahmin edildi (%s). Yanlışsa elle seç.", typeLabel(automaticKind))
    end
    -- 0.11.116: from which health on a finisher is suggested.
    local finisher
    if (config.kind or row.kind) == "execute" then
        for _, skill in ipairs((RH.State or {}).skills or {}) do
            if skill.key == row.key then finisher = tonumber(skill.executeThreshold); break end
        end
    end
    local detail = miseryShown and T("Boss ya da kuklada bu debuff yokken öne geçer; takım arkadaşının attığı da sayılır. Kapalıysa listedeki sırasında kalır.")
        or finisher and (finisher > 0 and F("Hedefin canı %%%s ve altındayken önerilir; o noktadan sonra dolgu skillinden fazla vurur.", finisher)
            or T("Tek hedefte hiçbir can değerinde dolgu skillinden fazla vurmuyor; bu yüzden önerilmez."))
        or row.automatic and row.automatic.castInterval and intervalShown
            and T("Sonraki 3 Light Attack'i güçlendirir; her skille bir tane atıldığı için varsayılan 3.")
        or blockShown and config.ultimateBlock == true and not guardSupported
            and T("Bu istemcide tuş koruması yok, basılırsa kullanılır.")
        or goliathShown and T("Açıksa, sonraki skill de bu barda olacak zamana kadar ultiyi bekletir.")
        or roarShown and (config.roarBuff == "frenzy" and T("Feeding Frenzy: 30 sn; sinerji kullanılınca başlar.")
            or T("Major Courage: 20 sn; üzerindeki mevcut buff geçerlidir."))
        or skillType == "burst" and F("Tamamlanma süresi: %s sn. Özel süre 0 ise oyundan.", shortNumber(config.duration and config.duration > 0
            and config.duration or row.duration or 0))
        or guardShown and not guardSupported and T("Bu istemcide tuş koruması kullanılamıyor.")
        or guardShown and (powerGuard and T("Kapandıktan sonra 3 sn yeniden açma koruması.")
            or T("Savaşta açık kalır; kapalıysa yeniden açılabilir.")) or ""
    Panel.skillNote:SetText(note .. (note ~= "" and detail ~= "" and "\n" or "") .. detail)
end

-- Saved rotations ---------------------------------------------------------------
-- Save the current lists and rules (with prebuff and execute) under a name,
-- load or delete a saved one, and share one as a code. ESO edit boxes support
-- Ctrl+C and Ctrl+V, so the code is shown selected in a box to copy, and a
-- pasted code is read from it.
local function textField(name, parent, x, y, width, maxChars)
    local box = backdrop(name .. "Box", parent, x, y, width, 32, COLOR.row)
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name, box, "ZO_DefaultEditForBackdrop")
    edit:SetFont(string.format(FONT, 16))
    centerEdit(edit, box, width, 32, 9, 6)
    edit:SetMaxInputChars(maxChars)
    edit:SetCopyEnabled(true)
    edit:SetPasteEnabled(true)
    edit:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    edit.box = box
    return edit
end

local function setStatus(text, warning)
    Panel.rotationStatus:SetText(text or "")
    Panel.rotationStatus:SetColor(unpack(warning and COLOR.warning or COLOR.hover))
end

-- Character-local shortcuts refer to account-wide rotations by name, never
-- list index: deleting another rotation must not change either shortcut.
local function rotationContexts()
    local saved = RH.saved
    if type(saved.rotationContexts) ~= "table" then saved.rotationContexts = {} end
    -- 0.11.62: the BOSS/THRASH choice is gone; one remembered rotation.
    saved.rotationContext = "boss"
    return saved.rotationContexts, saved.rotationContext
end

local function rotationByName(name)
    for index, entry in ipairs(RH.Profile.GetRotations()) do
        if entry.name == name then return entry, index end
    end
end

local function rememberRotation(entry)
    local contexts, context = rotationContexts()
    contexts[context] = entry.name
end

local function selectedRotation()
    local list = RH.Profile.GetRotations()
    local contexts, context = rotationContexts()
    local entry, index = rotationByName(contexts[context])
    if not entry then contexts[context] = nil end
    Panel.rotationIndex = index
    return entry, index, #list
end

-- `template`: '"%s" yüklendi: %s skill' or the import's.
local function appliedText(template, result)
    local text = F(template, result.name, result.count)
    if (result.phases or 0) > 0 then text = text .. F(", %s execute rotasyonu", result.phases) end
    text = text .. "."
    if result.missing > 0 then
        text = text .. " " .. F("%s tanesi barlarında yok; takınca kendi yerini alır.", result.missing)
    end
    return text
end

function Panel.RefreshRotations()
    if not Panel.rotationName then return end
    local entry, index, count = selectedRotation()
    Panel.rotationName:SetText(entry and entry.name or T(count == 0 and "Kayıtlı rotasyon yok" or "Rotasyon seç"))
    Panel.rotationName:SetEnabled(count > 0)
    Panel.loadRotationButton:SetEnabled(entry ~= nil)
    Panel.deleteRotationButton:SetEnabled(entry ~= nil)
    Panel.exportButton:SetEnabled(entry ~= nil)
    if Panel.confirmDelete ~= entry then Panel.confirmDelete = nil end
    Panel.deleteRotationButton:SetText(T(entry and Panel.confirmDelete == entry and "Emin misin?" or "Sil"))
end

local function saveRotation()
    local index, replaced = RH.Profile.SaveRotation(Panel.nameEdit:GetText())
    if not index then setStatus(replaced, true); return end
    local entry = RH.Profile.GetRotations()[index]
    rememberRotation(entry)
    Panel.rotationIndex, Panel.confirmDelete = index, nil
    Panel.nameEdit:SetText(entry.name)
    setStatus(F(replaced and '"%s" güncellendi.' or '"%s" kaydedildi.', entry.name))
    Panel.Refresh()
end

local function loadRotation()
    local entry, index = selectedRotation()
    if not entry then return end
    Panel.confirmDelete = nil
    local result, problem = RH.Profile.LoadRotation(index)
    if result then setStatus(appliedText('"%s" yüklendi: %s skill', result)) else setStatus(problem, true) end
    Panel.Refresh()
end

local function deleteRotation()
    local entry, index = selectedRotation()
    if not entry then return end
    if Panel.confirmDelete ~= entry then
        Panel.confirmDelete = entry
        setStatus(F('"%s" silinsin mi? Silmek için tekrar bas.', entry.name), true)
    else
        local removed = RH.Profile.DeleteRotation(index)
        if not removed then setStatus(T("Rotasyon silinemedi."), true); return end
        local contexts = rotationContexts()
        for context, name in pairs(contexts) do if name == entry.name then contexts[context] = nil end end
        Panel.confirmDelete = nil
        setStatus(F('"%s" silindi.', entry.name))
    end
    Panel.Refresh()
end

local function exportRotation()
    local entry = selectedRotation()
    if not entry then setStatus(T("Önce rotasyonu bir isimle kaydet."), true); return end
    Panel.codeEdit:SetText(entry.code)
    Panel.codeEdit:TakeFocus()
    Panel.codeEdit:SelectAll()
    setStatus(F('"%s" kodu kutuda seçili: Ctrl+C ile kopyala.', entry.name))
end

local function importRotation()
    local result, problem = RH.Profile.ImportCode(Panel.codeEdit:GetText())
    if not result then setStatus(problem, true); return end
    Panel.rotationIndex, Panel.confirmDelete = result.index, nil
    local entry = RH.Profile.GetRotations()[result.index]
    if entry then rememberRotation(entry) end
    Panel.nameEdit:SetText(result.name)
    setStatus(appliedText('"%s" içe aktarıldı ve yüklendi: %s skill', result))
    Panel.Refresh()
end

local function openRotationList()
    local list = RH.Profile.GetRotations()
    if #list == 0 then setStatus(T("Önce bir rotasyon kaydet.")); return end
    local _, context = rotationContexts()
    ClearMenu()
    for _, entry in ipairs(list) do
        local name = entry.name
        AddMenuItem(name, function()
            -- The menu may outlive a deletion or a shortcut change.
            if not Panel.IsShown() or Panel.page ~= "editor" then return end
            local _, active = rotationContexts()
            if active ~= context then return end
            local current, index = rotationByName(name)
            if not current then setStatus(T("Bu rotasyon artık listede yok."), true); return end
            local result, problem = RH.Profile.LoadRotation(index)
            if not result then setStatus(problem, true); return end
            rememberRotation(current)
            Panel.rotationIndex, Panel.confirmDelete = index, nil
            Panel.nameEdit:SetText(current.name)
            setStatus(appliedText('"%s" yüklendi: %s skill', result))
            Panel.Refresh()
        end)
    end
    ShowMenu(Panel.rotationName)
end

local function createRotations(parent)
    local top, x = ROTATION_TOP, RIGHT_X
    backdrop("RotationHelperPanelRotationSeparator", parent, x, top, RIGHT_WIDTH, 1, COLOR.separator)
    label("RotationHelperPanelRotationTitle", parent, "ROTASYONLAR", x, top + 10, 245, 29, 19)
    Panel.nameEdit = textField("RotationHelperPanelRotationName", parent, x, top + 42, 377, 40)
    setSource(Panel.nameEdit, "Rotasyon adı", "SetDefaultText")
    Panel.nameEdit:SetHandler("OnEnter", function(self) self:LoseFocus(); saveRotation() end)
    Panel.saveRotationButton = button("RotationHelperPanelRotationSave", parent, "Kaydet", x + 385, top + 42, 112, 32, saveRotation)
    Panel.rotationName = button("RotationHelperPanelRotationSelected", parent, "", x, top + 82, 301, 32, openRotationList)
    local caption = Panel.rotationName:GetLabelControl()
    if caption then
        caption:SetMaxLineCount(1)
        caption:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    Panel.loadRotationButton = button("RotationHelperPanelRotationLoad", parent, "Yükle", x + 309, top + 82, 92, 32, loadRotation)
    Panel.deleteRotationButton = button("RotationHelperPanelRotationDelete", parent, "Sil", x + 407, top + 82, 90, 32, deleteRotation)
    Panel.codeEdit = textField("RotationHelperPanelRotationCode", parent, x, top + 122, 265, 3000)
    setSource(Panel.codeEdit, "Kod (Ctrl+V ile yapıştır)", "SetDefaultText")
    Panel.codeEdit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    Panel.exportButton = button("RotationHelperPanelRotationExport", parent, "Dışa aktar", x + 273, top + 122, 112, 32, exportRotation)
    Panel.importButton = button("RotationHelperPanelRotationImport", parent, "İçe aktar", x + 391, top + 122, 106, 32, importRotation)
    Panel.rotationStatus = label("RotationHelperPanelRotationStatus", parent, "", x, top + 160, RIGHT_WIDTH, 36, 13)
end

-- Settings page ------------------------------------------------------------------
-- The HUD's look and behaviour: text size and colours, the key's and the
-- bar-swap icon's colour, its size, hiding it out of combat, moving it.
local function setHud(field, value)
    if not RH.saved then return end
    RH.saved[field] = value
    if RH.UI and RH.UI.ApplyStyle and RH.UI.window then RH.UI.ApplyStyle() end
    if RH.UI and RH.UI.Position and RH.UI.window then RH.UI.Position() end
    if RH.Update and RH.UI and RH.UI.window then RH.Update() end
    Panel.Refresh()
end

-- A colour setting: one box filled with the chosen colour; clicking it opens
-- the game's colour picker, "Varsayılan" goes back to the element's own.
local function currentColor(field)
    local fallback = RH.UI and RH.UI.DEFAULT_COLORS and RH.UI.DEFAULT_COLORS[field] or {1, 1, 1, 1}
    local color = RH.UI and RH.UI.Color and RH.UI.Color((RH.saved or {})[field], fallback) or fallback
    return color[1], color[2], color[3]
end

-- The picker calls back as the colour changes (and with the starting
-- colour on Cancel); the HUD follows at once.
local function pickedColor(field, r, g, b)
    if not RH.saved or not r then return end
    RH.saved[field] = {r, g, b}
    if RH.UI and RH.UI.ApplyStyle and RH.UI.window then RH.UI.ApplyStyle() end
    if RH.Update and RH.UI and RH.UI.window then RH.Update() end
    if Panel.RefreshColors then Panel.RefreshColors() end
end

local function openPicker(field, title)
    local picker = COLOR_PICKER
    if IsInGamepadPreferredMode and IsInGamepadPreferredMode() and SYSTEMS and SYSTEMS.GetObject then
        picker = SYSTEMS:GetObject("colorPicker") or picker
    end
    if not picker or not picker.Show then
        if RH.Print then RH.Print(T("Oyunun renk seçicisi açılamadı.")) end
        return
    end
    local r, g, b = currentColor(field)
    picker:Show(function(newR, newG, newB) pickedColor(field, newR, newG, newB) end, r, g, b, 1, T(title))
end

local function colorSetting(parent, name, x, y, field, title)
    local group = { field = field }
    group.frame = backdrop(name .. "Swatch", parent, x, y, 106, 30, {1, 1, 1, 1})
    -- A plain texture tinted with the colour shows it exactly (a backdrop's
    -- fill looked paler in game).
    group.fill = WINDOW_MANAGER:CreateControl(name .. "Fill", group.frame, CT_TEXTURE)
    group.fill:SetAnchor(TOPLEFT, group.frame, TOPLEFT, 2, 2)
    group.fill:SetAnchor(BOTTOMRIGHT, group.frame, BOTTOMRIGHT, -2, -2)
    group.button = WINDOW_MANAGER:CreateControl(name .. "Pick", group.frame, CT_BUTTON)
    group.button:SetAnchorFill()
    group.button:SetMouseEnabled(true)
    group.button:SetHandler("OnClicked", function() openPicker(field, title) end)
    group.reset = button(name .. "Default", parent, "Varsayılan", x + 116, y, 130, 30, function() setHud(field, "default") end)
    function group.Refresh()
        local r, g, b = currentColor(field)
        group.frame:SetCenterColor(r, g, b, 1)
        group.fill:SetColor(r, g, b, 1)
        local value = (RH.saved or {})[field]
        group.reset:SetEnabled(value ~= nil and value ~= "default")
    end
    return group
end

-- "- [value] +" for a whole number setting.
local function stepper(parent, name, x, y, minimum, maximum, step, field, suffix, toValue, fromValue)
    local group = { field = field }
    local function change(delta)
        local current = toValue((RH.saved or {})[field])
        setHud(field, fromValue(math.max(minimum, math.min(maximum, current + delta))))
    end
    group.minus = button(name .. "Minus", parent, "-", x, y, 32, 30, function() change(-step) end)
    group.box = backdrop(name .. "Box", parent, x + 36, y, 70, 30, COLOR.row)
    group.value = boxLabel(name .. "Value", group.box, "", 0, 70, 30, 18)
    group.value:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    group.plus = button(name .. "Plus", parent, "+", x + 110, y, 32, 30, function() change(step) end)
    group.suffix = centered(label(name .. "Suffix", parent, suffix or "", x + 148, y, 40, 30, 14))
    function group.Refresh()
        local value = toValue((RH.saved or {})[field])
        group.value:SetText(tostring(value))
        group.minus:SetEnabled(value > minimum)
        group.plus:SetEnabled(value < maximum)
    end
    return group
end

-- 0.11.112: the addon's own keys, set from here through the game's own
-- "press a key" window (the one behind ESC > Controls), as in TCBG.
local function keyText(action)
    local ok, text = pcall(function()
        local layer, category, index = GetActionIndicesFromName(action)
        if not layer then return nil end
        local key, first, second, third, fourth = GetActionBindingInfo(layer, category, index, 1)
        if not key or key == 0 or key == KEY_INVALID then return nil end
        local parts = {}
        for _, modifier in ipairs({{KEY_CTRL, "Ctrl"}, {KEY_ALT, "Alt"}, {KEY_SHIFT, "Shift"}}) do
            if ZO_Keybindings_DoesKeyMatchAnyModifiers(modifier[1], first, second, third, fourth) then parts[#parts + 1] = modifier[2] end
        end
        parts[#parts + 1] = GetKeyName(key) or "?"
        return table.concat(parts, " + ")
    end)
    return ok and text or nil
end

local function openKeyDialog(key)
    local ok, dialog = pcall(function()
        local layer, category, index = GetActionIndicesFromName(key.action)
        if not layer then return nil end
        return ZO_Dialogs_ShowDialog("BINDINGS", {
            actionName = key.action, localizedActionName = T(key.label),
            layerIndex = layer, categoryIndex = category, actionIndex = index, bindingIndex = 1,
        })
    end)
    if not (ok and dialog) and RH.Print then
        RH.Print(T("Tuş atama penceresi açılamadı. ESC > Ayarlar > Kontroller > Rotation Helper listesinden atayabilirsin."))
    end
end

function Panel.RefreshKeys()
    for _, row in ipairs(Panel.keys or {}) do
        local text = keyText(row.key.action)
        row.value:SetText(text or T("Atanmadı"))
        row.value:SetColor(unpack(text and COLOR.bright or COLOR.muted))
    end
end

-- The game says so when a key was set or cleared; heard while the panel is open.
function Panel.WatchKeys(on)
    for _, event in ipairs({EVENT_KEYBINDING_SET or false, EVENT_KEYBINDING_CLEARED or false, EVENT_KEYBINDINGS_LOADED or false}) do
        if event and on and EVENT_MANAGER.RegisterForEvent then
            EVENT_MANAGER:RegisterForEvent("RotationHelperPanelKeys", event, function() Panel.RefreshKeys() end)
        elseif event and EVENT_MANAGER.UnregisterForEvent then
            EVENT_MANAGER:UnregisterForEvent("RotationHelperPanelKeys", event)
        end
    end
end

local function createSettings(page)
    -- Two equal columns; every row is one line of boxes of the same height.
    local x, gap, half = 24, 13, 397
    local right = x + half + gap
    local function toggleSaved(field, default)
        return function()
            local value = (RH.saved or {})[field]
            if value == nil then value = default end
            setHud(field, not value)
        end
    end
    local function title(name, text, left, y) return label(name, page, text, left, y, half, 24, 17) end
    local function rowLabel(name, text, left, y, width) return centered(label(name, page, text, left, y, width, 30, 16)) end
    local function hint(name, text, left, y, width, height)
        local control = label(name, page, text, left, y, width, height, 13)
        control:SetColor(unpack(COLOR.muted))
        return control
    end
    -- The HUD's look.
    local textMin = RH.UI and RH.UI.TEXT_SIZE_MIN or 10
    local textMax = RH.UI and RH.UI.TEXT_SIZE_MAX or 24
    local textDefault = RH.UI and RH.UI.TEXT_SIZE_DEFAULT or 13
    local keyMin = RH.UI and RH.UI.KEY_SIZE_MIN or 16
    local keyMax = RH.UI and RH.UI.KEY_SIZE_MAX or 48
    local keyDefault = RH.UI and RH.UI.KEY_SIZE_DEFAULT or 30
    local top = 72
    title("RotationHelperPanelHudTitle", "GÖSTERGE", x, top)
    local stepX, colorX = x + half - 184, right + half - 246
    rowLabel("RotationHelperPanelTextSizeLabel", "Yazı boyutu", x, top + 28, 205)
    Panel.textSize = stepper(page, "RotationHelperPanelTextSize", stepX, top + 28, textMin, textMax, 1, "hudTextSize", "punto",
        function(value) return math.floor(tonumber(value) or textDefault) end, function(value) return value end)
    rowLabel("RotationHelperPanelKeySizeLabel", "Tuş yazısı boyutu", x, top + 66, 205)
    Panel.keySize = stepper(page, "RotationHelperPanelKeySize", stepX, top + 66, keyMin, keyMax, 1, "hudKeySize", "punto",
        function(value) return math.floor(tonumber(value) or keyDefault) end, function(value) return value end)
    rowLabel("RotationHelperPanelScaleLabel", "Gösterge boyutu", x, top + 104, 205)
    Panel.hudScale = stepper(page, "RotationHelperPanelScale", stepX, top + 104, 70, 150, 5, "scale", "%",
        function(value) return math.floor((tonumber(value) or 1) * 100 + 0.5) end, function(value) return value / 100 end)
    rowLabel("RotationHelperPanelTextColorLabel", "Yazı rengi", right, top + 28, 146)
    Panel.textColor = colorSetting(page, "RotationHelperPanelTextColor", colorX, top + 28, "hudTextColor", "Yazı rengi")
    rowLabel("RotationHelperPanelKeyColorLabel", "Tuş rengi", right, top + 66, 146)
    Panel.keyColor = colorSetting(page, "RotationHelperPanelKeyColor", colorX, top + 66, "hudKeyColor", "Tuş rengi")
    rowLabel("RotationHelperPanelSwapColorLabel", "Bar değiştirme ikonu", right, top + 104, 146)
    Panel.swapColor = colorSetting(page, "RotationHelperPanelSwapColor", colorX, top + 104, "hudSwapColor", "Bar değiştirme ikonu")
    Panel.hideOutOfCombat = checkbox("RotationHelperPanelHideOutOfCombat", page, "Savaş dışında gizle", x, top + 144, half,
        toggleSaved("hideOutOfCombat", false))
    Panel.unlockHud = checkbox("RotationHelperPanelUnlock", page, "Göstergeyi fareyle taşı", right, top + 144, half - 138,
        toggleSaved("locked", true))
    Panel.resetPosition = button("RotationHelperPanelResetPosition", page, "Yerini sıfırla", right + half - 130, top + 144, 130, 32, function()
        if RH.ResetPositions then RH.ResetPositions() end
        if RH.Update and RH.UI and RH.UI.window then RH.Update() end
        Panel.Refresh()
    end)

    -- 0.11.46: what the addon arranges by itself.
    top = 284
    title("RotationHelperPanelAutoTitle", "OTOMATİK", x, top)
    Panel.autoExecute = checkbox("RotationHelperPanelAutoExecute", page, "Otomatik execute (can düşüş hızına göre)", x, top + 28, half,
        toggleSaved("autoExecute", true))
    -- 0.11.107: ordinary ultimates only in boss fights / on parse dummies.
    Panel.ultimateBossOnly = checkbox("RotationHelperPanelUltimateBossOnly", page, "Ultiyi yalnız boss ve kuklada öner", right, top + 28, half,
        toggleSaved("ultimateBossOnly", true))
    hint("RotationHelperPanelAutoHint", "Otomatik execute: boss ya da kukla ölmeden hasarını çıkaramayacak skill yerine o anki canda en çok vuran önerilir.",
        x, top + 66, 807, 20)

    -- 0.11.82: ultra spam mode; 0.11.112: a section of its own.
    top = 410
    title("RotationHelperPanelUltraTitle", "ULTRA MOD", x, top)
    local third = 261
    Panel.ultraSpam = checkbox("RotationHelperPanelUltraSpam", page, "Ultra mod", x, top + 28, third, function()
        if RH.UltraSpam then RH.UltraSpam.Toggle() end
        Panel.Refresh()
    end, 16)
    -- 0.11.83: Bash only in Pummeling Goliath (characters with it slotted).
    Panel.ultraBash = checkbox("RotationHelperPanelUltraBash", page, "Bash yalnız Goliath açıkken", x + third + 12, top + 28, third,
        toggleSaved("ultraBashGoliathOnly", true), 16)
    Panel.ultraUltimate = checkbox("RotationHelperPanelUltraUltimate", page, "Ultiyi engelleme", x + 2 * (third + 12), top + 28, third,
        toggleSaved("ultraAllowUltimate", true), 16)
    hint("RotationHelperPanelUltraHint", "Savaşta yalnız önerilen skillin tuşu çalışır; diğer skill tuşları ve gerekmeyen bar değişimi yutulur.",
        x, top + 66, 807, 20)

    top = 536
    title("RotationHelperPanelKeysTitle", "TUŞ ATAMALARI", x, top)
    Panel.keys = {}
    for index, key in ipairs(RH.KEYS or {}) do
        local name = "RotationHelperPanelKey" .. index
        local row = {key = key}
        row.frame = backdrop(name, page, x, top + 28 + (index - 1) * 38, 807, 32, COLOR.button)
        row.label = boxLabel(name .. "Label", row.frame, key.label, 12, 460, 32, 17)
        row.box = backdrop(name .. "Box", row.frame, 807 - 4 - 120 - 6 - 190, 4, 190, 24, COLOR.row)
        row.value = boxLabel(name .. "Value", row.box, "", 0, 190, 24, 15)
        row.value:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        row.change = button(name .. "Change", row.frame, "Değiştir", 807 - 4 - 120, 4, 120, 24, function() openKeyDialog(key) end)
        row.change:SetFont(string.format(FONT, 15))
        Panel.keys[index] = row
    end

    top = 694
    title("RotationHelperPanelLanguageTitle", "DİL", x, top)
    Panel.languages = {}
    for index, item in ipairs({{"en", "English"}, {"tr", "Türkçe"}}) do
        Panel.languages[item[1]] = button("RotationHelperPanelLanguage" .. index, page, item[2], x + (index - 1) * 142, top + 28, 130, 32, function()
            if RH.SetLanguage then RH.SetLanguage(item[1]) end
        end)
    end
    title("RotationHelperPanelResetTitle", "SIFIRLAMA", right, top)
    Panel.resetButton = button("RotationHelperPanelReset", page, "Rotasyonu sıfırla", right, top + 28, 250, 32, function()
        if not Panel.confirmReset then
            Panel.confirmReset = true
        else
            Panel.confirmReset = nil
            RH.Profile.ResetManual()
            Panel.editing, Panel.scroll = nil, 0
        end
        Panel.Refresh()
    end)
    hint("RotationHelperPanelResetLabel", "Listeleri ve skill ayarlarını katalogdaki başlangıç haline getirir, execute rotasyonlarını siler.",
        right, top + 66, half, 40)
end

function Panel.RefreshColors()
    if not Panel.textColor then return end
    Panel.textColor.Refresh()
    Panel.keyColor.Refresh()
    Panel.swapColor.Refresh()
end

function Panel.ShowPage(page)
    Panel.EndThumbDrag(true)
    Panel.page = page
    Panel.confirmReset = nil
    Panel.Refresh()
end

-- 0.11.61: the panel closes when the character moves or the mouse is
-- pressed outside it. Watched only while it is open: a mouse-down event and
-- a 100 ms position check.
local WATCH_NAME, MOVE_LIMIT = "RotationHelperPanelAutoClose", 50 -- centimetres
local watchStart

local function playerPosition()
    if type(GetUnitRawWorldPosition) ~= "function" then return nil end
    local zone, x, _, z = GetUnitRawWorldPosition("player")
    if type(x) ~= "number" or type(z) ~= "number" then return nil end
    return zone, x, z
end

local function mouseOverPanel()
    local window = Panel.window
    if type(MouseIsOver) == "function" then return MouseIsOver(window) end
    if not (window.GetLeft and window.GetRight and window.GetTop and window.GetBottom) then return true end
    local x, y = mousePoint()
    return x >= window:GetLeft() and x <= window:GetRight() and y >= window:GetTop() and y <= window:GetBottom()
end

function Panel.StopAutoClose()
    watchStart = nil
    if not EVENT_MANAGER then return end
    Panel.WatchKeys(false)
    if EVENT_GLOBAL_MOUSE_DOWN and EVENT_MANAGER.UnregisterForEvent then
        EVENT_MANAGER:UnregisterForEvent(WATCH_NAME, EVENT_GLOBAL_MOUSE_DOWN)
    end
    if EVENT_MANAGER.UnregisterForUpdate then EVENT_MANAGER:UnregisterForUpdate(WATCH_NAME) end
end

local function autoClose()
    Panel.StopAutoClose()
    if Panel.IsShown() then
        endDrag()
        if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel then
            SCENE_MANAGER:HideTopLevel(Panel.window)
        else
            Panel.window:SetHidden(true)
        end
    end
end

-- Exposed for the checks: one movement poll.
function Panel.CheckMovement()
    if not Panel.IsShown() then Panel.StopAutoClose(); return end
    local zone, x, z = playerPosition()
    if not x then return end
    if not watchStart or watchStart.zone ~= zone then
        watchStart = {zone = zone, x = x, z = z}
        return
    end
    local dx, dz = x - watchStart.x, z - watchStart.z
    if dx * dx + dz * dz > MOVE_LIMIT * MOVE_LIMIT then autoClose() end
end

function Panel.OnGlobalMouseDown(mouseButton)
    if not Panel.IsShown() then Panel.StopAutoClose(); return end
    if not mouseOverPanel() then
        -- The game's own window over the panel (key binding, colour picker).
        if type(ZO_Dialogs_IsShowingDialog) == "function" and ZO_Dialogs_IsShowingDialog() then return end
        autoClose()
        return
    end
    if mouseButton == LEFT_MOUSE then Panel.PressScroll() end
end

function Panel.StartAutoClose()
    Panel.StopAutoClose()
    local zone, x, z = playerPosition()
    if x then watchStart = {zone = zone, x = x, z = z} end
    if not EVENT_MANAGER then return end
    Panel.WatchKeys(true)
    if EVENT_GLOBAL_MOUSE_DOWN and EVENT_MANAGER.RegisterForEvent then
        EVENT_MANAGER:RegisterForEvent(WATCH_NAME, EVENT_GLOBAL_MOUSE_DOWN, function(_, mouseButton) Panel.OnGlobalMouseDown(mouseButton) end)
    end
    if EVENT_MANAGER.RegisterForUpdate then
        EVENT_MANAGER:RegisterForUpdate(WATCH_NAME, 100, function() Panel.CheckMovement() end)
    end
end

-- Building -------------------------------------------------------------------------
local function close()
    endDrag()
    Panel.StopAutoClose()
    if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel then
        SCENE_MANAGER:HideTopLevel(Panel.window)
    else
        Panel.window:SetHidden(true)
    end
end

function Panel.IsShown()
    return Panel.ready == true and not Panel.window:IsHidden()
end

local function createEditor(page)
    label("RotationHelperPanelListTitle", page, "ÖNCELİK SIRASI", 24, 70, LIST_WIDTH - 126, 29, 19)
    label("RotationHelperPanelListHint", page, "Üstteki skill önce önerilir.", 24, 96, LIST_WIDTH, 23, 13)
    -- 0.11.46: rebuilds the rotation and prebuff order for the slotted
    -- skills (0.11.116: by what they are worth); asks once before it does.
    Panel.arrangeButton = button("RotationHelperPanelArrange", page, "Otomatik sırala", 24 + LIST_WIDTH - 122, 68, 122, 28, function()
        Panel.arrangeClick = true
        if not Panel.confirmArrange then
            Panel.confirmArrange = true
            Panel.Refresh()
        else
            Panel.confirmArrange = nil
            local count, left, idle = RH.Profile.AutoArrange()
            Panel.editing, Panel.scroll = nil, 0
            Panel.Refresh()
            if count and RH.Print then
                RH.Print(F("Rotasyon otomatik sıralandı: %s skill, vurdukları hasar, status effect ve buff'larına göre. Execute rotasyonların korundu.", count))
                if left and #left > 0 then
                    RH.Print(F("Hasara katkısı olmadığı için rotasyondan çıkarıldı: %s. İstersen elle geri ekleyebilirsin.", table.concat(left, ", ")))
                end
                if idle and #idle > 0 then
                    RH.Print(F("Dolgu skillinden az hasar çıkardığı için en sona kondu, önerilmez: %s.", table.concat(idle, ", ")))
                end
            end
        end
        Panel.arrangeClick = nil
    end)
    backdrop("RotationHelperPanelSeparator", page, RIGHT_X - 20, 69, 1, 731, COLOR.separator)
    -- Under the rows: catches the mouse wheel where there is no row.
    Panel.listArea = backdrop("RotationHelperPanelListArea", page, 24, ROW_TOP, LIST_WIDTH + 16, VISIBLE_ROWS * ROW_STEP, {0, 0, 0, 0})
    Panel.listArea:SetEdgeColor(0, 0, 0, 0)
    Panel.listArea:SetMouseEnabled(true)
    Panel.listArea:SetHandler("OnMouseWheel", onWheel)
    Panel.listArea:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton == LEFT_MOUSE then Panel.PressScroll() end
    end)
    Panel.listArea:SetHandler("OnMouseUp", function(_, mouseButton)
        if mouseButton == LEFT_MOUSE then Panel.EndThumbDrag() end
    end)
    Panel.scrollTrack = backdrop("RotationHelperPanelScrollTrack", page, 24 + LIST_WIDTH + 6, ROW_TOP, 8,
        VISIBLE_ROWS * ROW_STEP - 2, COLOR.track)
    Panel.scrollThumb = backdrop("RotationHelperPanelScrollThumb", page, 24 + LIST_WIDTH + 6, ROW_TOP, 8, 60, COLOR.thumb)
    -- The thumb is dragged, a press on the track jumps there. PressScroll
    -- covers the presses that do not reach these two controls.
    Panel.scrollTrack:SetDrawLevel(5)
    Panel.scrollThumb:SetDrawLevel(6)
    for _, control in ipairs({Panel.scrollTrack, Panel.scrollThumb}) do
        control:SetMouseEnabled(true)
        control:SetHandler("OnMouseWheel", onWheel)
        control:SetHandler("OnMouseUp", function(_, mouseButton)
            if mouseButton == LEFT_MOUSE then Panel.EndThumbDrag() end
        end)
    end
    Panel.scrollThumb:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton == LEFT_MOUSE then Panel.StartThumbDrag(false) end
    end)
    Panel.scrollTrack:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton == LEFT_MOUSE then Panel.StartThumbDrag(true) end
    end)
    for index = 1, VISIBLE_ROWS do Panel.rows[index] = createRow(page, index) end
    Panel.headers, Panel.placeholders = {}, {}
    for _, section in ipairs({PREBUFF, MAIN, 1, 2, 3, 4}) do
        Panel.headers[section] = createHeader(page, section)
        Panel.placeholders[section] = createPlaceholder(page, section)
    end
    -- Adds an execute rotation: a copy of the list above it, used when the
    -- target's health is under its percent.
    Panel.addButton = button("RotationHelperPanelAddExecute", page, "+ Execute rotasyonu ekle", 24, ROW_TOP, LIST_WIDTH, 38, function()
        local index = RH.Profile.AddPhase()
        Panel.confirmRemove = nil
        Panel.Refresh()
        if index then
            -- Show the new header at the top of the list.
            for at, item in ipairs(Panel.items) do
                if item.kind == "header" and item.section == index then Panel.scroll = at - 1 end
            end
            Panel.LayoutList()
        end
    end)
    Panel.addButton:SetHandler("OnMouseWheel", onWheel)
    label("RotationHelperPanelSaveHint", page, "Değişiklikler kaydedilir. Kapat: Esc", 24, 787, LIST_WIDTH, 26, 12)

    label("RotationHelperPanelSkillsTitle", page, "SKİLLER", RIGHT_X, 70, 300, 29, 19)
    label("RotationHelperPanelSkillsHint", page, "Tıkla: ayarlar. Sürükle: soldaki bölüme ekle.", RIGHT_X, 96, RIGHT_WIDTH, 23, 13)
    -- The bar list: primary on the left, backup on the right, aligned slots.
    Panel.barView = container("RotationHelperPanelBarView", page)
    Panel.barTitles = {}
    for column, bar in ipairs({HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP}) do
        local x = RIGHT_X + (column - 1) * (BAR_WIDTH + BAR_GAP)
        Panel.barTitles[column] = label("RotationHelperPanelBarTitle" .. bar, Panel.barView, bar == HOTBAR_CATEGORY_PRIMARY and "ÖN BAR" or "ARKA BAR",
            x, BAR_TOP, BAR_WIDTH, 22, 15)
        local top = BAR_TOP + BAR_HEADER
        for slot = 3, 8 do
            Panel.barRows[#Panel.barRows + 1] = createBarRow(Panel.barView, bar, slot, x, top)
            top = top + BAR_STEP
        end
    end
    -- One skill's settings, in place of the bar list.
    Panel.skillView = container("RotationHelperPanelSkillView", page)
    local view = Panel.skillView
    Panel.skillBack = button("RotationHelperPanelSkillBack", view, "Skillere dön", RIGHT_X, 126, 130, 30, function() editSkill(nil) end)
    Panel.skillIcon = WINDOW_MANAGER:CreateControl("RotationHelperPanelSkillIcon", view, CT_TEXTURE)
    Panel.skillIcon:SetAnchor(TOPLEFT, view, TOPLEFT, RIGHT_X + 141, 125)
    Panel.skillIcon:SetDimensions(32, 32)
    Panel.skillTitle = label("RotationHelperPanelSkillTitle", view, "", RIGHT_X + 181, 126, 316, 30, 20)
    centered(Panel.skillTitle)
    Panel.corpse = checkbox("RotationHelperPanelCorpse", view, "Yalnızca altında ceset varken öner", RIGHT_X, 171, RIGHT_WIDTH, function()
        setSelected("needsCorpse", not corpseChoice(selectedSkill()))
    end)
    Panel.procOnly = checkbox("RotationHelperPanelProcOnly", view, "Yalnızca güçlü halini öner", RIGHT_X, 171, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.procEffectIds then
            setSelected("procOnly", not ((row.settings or {}).procOnly == true))
        end
    end)
    -- 0.11.72: stack spenders (Molten Whip, Bound Armaments, Fatecarver,
    -- Tentacular Dread): on by default.
    Panel.stackMaxOnly = checkbox("RotationHelperPanelStackMaxOnly", view, "Yalnızca en yüksek yükte öner", RIGHT_X, 171, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.maxOnlyStacks then
            setSelected("stackMaxOnly", (row.settings or {}).stackMaxOnly == false)
        end
    end)
    -- 0.11.79: at full stacks, before everything else in the list.
    Panel.stackTop = checkbox("RotationHelperPanelStackTop", view, "Yük dolunca en üst öncelikle öner", RIGHT_X, 211, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.maxOnlyStacks then
            setSelected("stackTop", not ((row.settings or {}).stackTop == true))
        end
    end)
    -- 0.11.87: Fatecarver: no weapon swap while the beam runs.
    Panel.channelSwapLock = checkbox("RotationHelperPanelChannelSwapLock", view, "Kanal sürerken bar değiştirmeyi engelle", RIGHT_X, 251, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.swapLockOption then
            setSelected("channelSwapLock", not ((row.settings or {}).channelSwapLock == true))
        end
    end)
    -- 0.11.116: Assassin's Misery (scribing). A team mate can keep it up.
    Panel.trackDebuff = checkbox("RotationHelperPanelTrackDebuff", view, "Debuff'ı takip et (Assassin's Misery)", RIGHT_X, 171, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.miseryDebuff then
            setSelected("trackDebuff", (row.settings or {}).trackDebuff == false)
        end
    end)
    Panel.roarCourage = button("RotationHelperPanelRoarCourage", view, "Major Courage · 20 sn", RIGHT_X, 171, 242, 32, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.buffChoices then setSelected("roarBuff", "courage") end
    end)
    Panel.roarFrenzy = button("RotationHelperPanelRoarFrenzy", view, "Feeding Frenzy · 30 sn", RIGHT_X + 253, 171, 242, 32, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.buffChoices then setSelected("roarBuff", "frenzy") end
    end)
    Panel.toggleProtection = checkbox("RotationHelperPanelToggleProtection", view, "", RIGHT_X, 171, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and ((row.automatic and row.automatic.overload) or row.key == "banner") then
            local field = row.key == "banner" and "bannerCombatLock" or "overloadReopenLock"
            setSelected(field, not ((row.settings or {})[field] == true))
        end
    end)
    -- 0.11.62: heal settings.
    local function healChoice(kind)
        return function()
            local row = selectedSkill()
            if row and RH.Profile.TypeOf((row.settings or {}).kind or row.kind) == "heal" then setSelected("kind", kind) end
        end
    end
    Panel.healDirect = button("RotationHelperPanelHealDirect", view, "Direct heal", RIGHT_X, 171, 244, 32, healChoice("heal"))
    Panel.healOverTime = button("RotationHelperPanelHealOverTime", view, "Heal over time", RIGHT_X + 253, 171, 244, 32, healChoice("hot"))
    Panel.healDirect.frame:SetHidden(true); Panel.healOverTime.frame:SetHidden(true)
    Panel.healBelow = numeric(view, "RotationHelperPanelHealBelow", "Can yüzde kaçın altındayken?", "healBelow", RIGHT_X, 266, 1, 99, 5, "%", "")
    Panel.buffDuration = numeric(view, "RotationHelperPanelBuffDuration", "Ayrıca buff süresi (0 = yok)", "buffDuration", RIGHT_X, 266, 0, 120, 0.5, "sn", "")
    Panel.ultimateBlock = checkbox("RotationHelperPanelUltimateBlock", view, "Basmayı engelle", RIGHT_X, 171, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and RH.Profile.CanBlockUltimate(row) then
            setSelected("ultimateBlock", not ((row.settings or {}).ultimateBlock == true))
        end
    end)
    Panel.goliathSameBar = checkbox("RotationHelperPanelGoliathSameBar", view, "Sonraki skill aynı barda olacaksa öner", RIGHT_X, 171, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.goliath then
            setSelected("goliathSameBar", not ((row.settings or {}).goliathSameBar == true))
        end
    end)
    Panel.goliathTracker = checkbox("RotationHelperPanelGoliathTracker", view, "Ulti göstergesi: ikon, yüzde, kalan süre", RIGHT_X, 211, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.goliath then
            setSelected("goliathTracker", not ((row.settings or {}).goliathTracker == true))
            if RH.UI and RH.UI.UpdateGoliathTracker then RH.UI.UpdateGoliathTracker() end
        end
    end)
    Panel.typeHelp = label("RotationHelperPanelTypeHelp", view, "", RIGHT_X, 209, RIGHT_WIDTH, 36, 13)
    -- 0.11.46: "Otomatik" follows the addon's own reading of the skill, so a
    -- type only has to be chosen where that reading is wrong. 0.11.52: the
    -- type is a badge beside the name; clicking it opens a card of choices,
    -- drawn above the fields under it.
    Panel.typeBadge = button("RotationHelperPanelTypeBadge", view, "", RIGHT_X + 400, 125, BADGE_WIDTH, 32, function()
        local row = selectedSkill()
        if not row then return end
        Panel.typeMenuOpen = not Panel.typeMenuOpen or nil
        Panel.typeMenuFor = row.key
        Panel.Refresh()
    end)
    local MENU_X, MENU_Y = RIGHT_X + 97, 162
    Panel.typeMenu = backdrop("RotationHelperPanelTypeMenu", view, MENU_X, MENU_Y, RIGHT_WIDTH - 97, 10 + 6 * MENU_STEP, COLOR.window)
    Panel.typeMenu:SetEdgeColor(unpack(COLOR.thumb))
    Panel.typeMenu:SetMouseEnabled(true)
    Panel.typeMenu:SetHidden(true)
    local function pick(choice)
        return function()
            Panel.typeMenuOpen = nil
            if choice == "auto" then setSelected("kind", "auto") else chooseType(choice) end
        end
    end
    local menuControls = {Panel.typeMenu}
    local function option(index, field, name, text, note, choice)
        local item = button(name, Panel.typeMenu, text, 6, 6 + (index - 1) * MENU_STEP, 104, 32, pick(choice))
        item.note = centered(label(name .. "Note", Panel.typeMenu, note, 120, 6 + (index - 1) * MENU_STEP, RIGHT_WIDTH - 97 - 126, 32, 13))
        item.note:SetColor(unpack(COLOR.muted))
        Panel[field] = item
        menuControls[#menuControls + 1] = item.frame
        menuControls[#menuControls + 1] = item
        menuControls[#menuControls + 1] = item.note
    end
    option(1, "autoButton", "RotationHelperPanelTypeAuto", "Otomatik", "", "auto")
    option(2, "dotButton", "RotationHelperPanelTypeDot", "DoT", "Hedefteki hasar etkisi bitince yeniden", "dot")
    option(3, "directButton", "RotationHelperPanelTypeDirect", "Direct", "Süre beklenmez, sırası gelince hep", "direct")
    option(4, "burstButton", "RotationHelperPanelTypeBurst", "Burst", "Süresi tam dolunca, erken basılmaz", "burst")
    option(5, "buffButton", "RotationHelperPanelTypeBuff", "Buff", "Hasar vurmaz; üzerindeki etki bitince yeniden", "buff")
    option(3, "ultButton", "RotationHelperPanelTypeUlt", "Ulti", "Ulti puanı yetince, sırası gelince", "ultimate")
    option(6, "healButton", "RotationHelperPanelTypeHeal", "Heal", "Canın seçtiğin yüzdenin altına inince", "heal")
    for index, control in ipairs(menuControls) do
        if control.SetDrawTier and DT_HIGH then control:SetDrawTier(DT_HIGH) end
        control:SetDrawLevel(50 + (index == 1 and 0 or 2))
    end
    Panel.refreshBefore = numeric(view, "RotationHelperPanelRefresh", "Bitişe kaç sn kala yenilensin?", "refreshBefore", RIGHT_X, 266, 0, 15, 0.5, "sn", "")
    Panel.everyNCasts = numeric(view, "RotationHelperPanelEvery", "Her kaç skillde bir?", "everyNCasts", RIGHT_X, 328, 0, 30, 1, "skill",
        "0 = kapalı. 3 = bu skilden sonra araya 2 skill girince tekrar öner.")
    -- 0.11.58: "Süre" shows the time read from the game until another is
    -- written; writing the game's own time (or 0) follows the game again.
    Panel.duration = numeric(view, "RotationHelperPanelDuration", "Süre", "duration", RIGHT_X, 390, 0, 120, 0.5, "sn", "")
    Panel.duration.current = function()
        local row = selectedSkill()
        local config = row and row.settings or {}
        if (config.duration or 0) > 0 then return config.duration end
        return row and row.duration or 0
    end
    Panel.duration.normalize = function(value)
        local row = selectedSkill()
        local game = row and row.duration or 0
        if game > 0 and math.abs(value - game) < 0.05 then return 0 end
        return value
    end
    Panel.overloadOpenAt = numeric(view, "RotationHelperPanelOverloadOpenAt", "En az kaç ultide açılsın?", "overloadOpenAt", RIGHT_X, 266, 171, 500, 1, "ulti",
        "171-500 arasında seç. Bu ulti değerine ulaşınca açmayı öner.")
    Panel.overloadDump = checkbox("RotationHelperPanelOverloadDump", view, "Hedefin son yüzdesinde ultiyi sıfıra kadar harca", RIGHT_X, 456, RIGHT_WIDTH, function()
        local row = selectedSkill()
        if row and row.automatic and row.automatic.overload then
            setSelected("overloadDump", not ((row.settings or {}).overloadDump == true))
        end
    end)
    Panel.overloadDumpPercent = numeric(view, "RotationHelperPanelOverloadDumpPercent", "Hedef canı yüzde kaçın altında?", "overloadDumpPercent", RIGHT_X, 266, 1, 50, 1, "%",
        "Hedefin canı bu yüzdeye inince rezerv tutulmaz: en az 63 ultiyle açılır, ulti bitince kapanır.")
    Panel.boundMinStacks = numeric(view, "RotationHelperPanelBoundMinStacks", "En az kaç yükte önerilsin?", "boundMinStacks", RIGHT_X, 266, 4, 8, 1, "yük",
        "Kullanımda 4-8 yük hedefle; light attack öncesi bir yük erken planlanır.")
    Panel.skillNote = label("RotationHelperPanelSkillNote", view, "", RIGHT_X, 456, RIGHT_WIDTH, 40, 13)
    createRotations(page)
    -- The dragged skill, following the mouse above everything else.
    local ghost = backdrop("RotationHelperPanelGhost", page, 0, 0, 300, 38, COLOR.ghost)
    ghost.icon = WINDOW_MANAGER:CreateControl("RotationHelperPanelGhostIcon", ghost, CT_TEXTURE)
    ghost.icon:SetAnchor(TOPLEFT, ghost, TOPLEFT, 6, 4)
    ghost.icon:SetDimensions(30, 30)
    ghost.caption = boxLabel("RotationHelperPanelGhostName", ghost, "", 44, 250, 38, 17)
    ghost:SetDrawLevel(10)
    ghost.icon:SetDrawLevel(11)
    ghost.caption:SetDrawLevel(11)
    ghost:SetHidden(true)
    Panel.ghost = ghost
end

function Panel.Create()
    if Panel.window then return end
    local window = WINDOW_MANAGER:CreateTopLevelWindow("RotationHelperPanel")
    Panel.window = window
    window:SetDimensions(WIDTH, HEIGHT)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    window:SetClampedToScreen(true)
    window:SetMouseEnabled(true)
    window:SetMovable(false)
    window:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton == LEFT_MOUSE and not Panel.PressScroll() then Panel.StartWindowMove() end
    end)
    window:SetHandler("OnMouseUp", function(_, mouseButton)
        if mouseButton ~= LEFT_MOUSE then return end
        Panel.EndThumbDrag()
        Panel.StopWindowMove()
    end)
    window:SetHandler("OnHide", function()
        -- Escape closes registered top-level windows without calling close().
        -- A hidden panel must never keep dragging when it is reopened.
        Panel.EndThumbDrag(true)
        Panel.StopWindowMove()
        endDrag()
        Panel.StopAutoClose()
        Panel.confirmDelete, Panel.confirmRemove, Panel.confirmReset = nil, nil, nil
        for _, row in ipairs(Panel.rows) do row.hovered = false end
        for _, row in ipairs(Panel.barRows) do row.hovered = false end
    end)
    window:SetHidden(true)
    local rootWidth, rootHeight = GuiRoot:GetDimensions()
    Panel.scale = math.min(1, rootWidth * 0.96 / WIDTH, rootHeight * 0.94 / HEIGHT)
    window:SetScale(Panel.scale)
    backdrop("RotationHelperPanelBackground", window)
    -- 0.11.112: the title with the addon's on/off switch, the settings button
    -- beside the closing cross; 0.11.114: the version beside the switch, so
    -- the window needs no line of its own for it at the bottom.
    local title = centered(label("RotationHelperPanelTitle", window, "ROTATION HELPER", 24, 16, 260, 36, 26))
    local switchX = 24 + math.ceil(math.min(260, title:GetTextWidth() or 204)) + 14
    Panel.power = switch("RotationHelperPanelPower", window, switchX, 22, function()
        if RH.SetEnabled then RH.SetEnabled((RH.saved or {}).enabled == false) end
        Panel.Refresh()
    end)
    Panel.settingsButton = button("RotationHelperPanelSettingsText", window, "Ayarlar", WIDTH - 47 - 8 - 110, 19, 110, 30, function()
        Panel.ShowPage(Panel.page == "settings" and "editor" or "settings")
    end)
    Panel.settingsText = Panel.settingsButton
    -- 0.11.126: a mail to the author, on both pages.
    Panel.feedbackButton = button("RotationHelperPanelFeedback", window, "Bağış yap / Öneri / Geri bildirim", WIDTH - 47 - 8 - 110 - 8 - 260, 19, 260, 30, function()
        close()
        if RH.ComposeFeedback then RH.ComposeFeedback() end
    end)
    Panel.feedbackButton:SetFont(string.format(FONT, 15))
    Panel.feedbackButton:SetNormalFontColor(0.85, 0.75, 0.35, 1)
    Panel.closeButton = crossButton("RotationHelperPanelClose", window, WIDTH - 47, 19, 30, 34, close)
    Panel.version = label("RotationHelperPanelVersion", window, "", switchX + 44 + 12, 22, 120, 24, 13)
    centered(Panel.version)
    Panel.version:SetText("v" .. RH.version)
    Panel.version:SetColor(unpack(COLOR.muted))
    Panel.editor = container("RotationHelperPanelEditor", window)
    Panel.settings = container("RotationHelperPanelSettingsPage", window)
    createEditor(Panel.editor)
    createSettings(Panel.settings)
    if SCENE_MANAGER and SCENE_MANAGER.RegisterTopLevel then SCENE_MANAGER:RegisterTopLevel(window, true) end
    Panel.ready = true
end

-- The whole priority list: each section under its header (an empty one
-- with a drop hint), then the add button (while fewer than four execute
-- rotations).
local function buildItems()
    local items, sections = {}, {}
    local phases = RH.Profile.GetPhases()
    local order = {PREBUFF, MAIN}
    for index = 1, #phases do order[#order + 1] = index end
    for _, section in ipairs(order) do
        local rows = RH.Profile.GetRows(section) or {}
        sections[section] = rows
        items[#items + 1] = {kind = "header", section = section, phase = phases[section]}
        if #rows == 0 then items[#items + 1] = {kind = "empty", section = section} end
        for position, row in ipairs(rows) do
            items[#items + 1] = {kind = "skill", section = section, data = row, position = position}
        end
    end
    if #phases < MAX_PHASES then items[#items + 1] = {kind = "add"} end
    return items, sections
end

-- The language changed: rewrite the fixed texts, then everything a refresh
-- composes itself.
function Panel.ApplyLanguage()
    if not Panel.ready then return end
    for _, item in ipairs(texts) do item.control[item.method](item.control, T(item.text)) end
    for _, header in pairs(Panel.headers) do header.Arrange() end
    setStatus("")
    Panel.Refresh()
end

function Panel.Refresh()
    if not Panel.ready or Panel.refreshing then return end
    Panel.refreshing = true
    local settingsPage = Panel.page == "settings"
    Panel.editor:SetHidden(settingsPage)
    Panel.settings:SetHidden(not settingsPage)
    Panel.settingsText:SetText(T(settingsPage and "Rotasyon" or "Ayarlar"))
    Panel.settingsText.frame:SetCenterColor(unpack(settingsPage and COLOR.active or COLOR.button))

    Panel.skills = RH.Profile.GetSkills() or {}
    Panel.items, Panel.sections = buildItems()
    Panel.data = Panel.sections[MAIN]
    if Panel.editing and not selectedSkill() then Panel.editing = nil end
    if Panel.confirmRemove then
        local found = false
        for _, phase in ipairs(RH.Profile.GetPhases()) do if phase == Panel.confirmRemove then found = true end end
        if not found then Panel.confirmRemove = nil end
    end
    if not Panel.drag then Panel.LayoutList() end
    refreshBars()
    refreshSkill()
    Panel.RefreshRotations()
    -- Settings page.
    local saved = RH.saved or {}
    Panel.textSize.Refresh()
    Panel.keySize.Refresh()
    Panel.hudScale.Refresh()
    Panel.RefreshColors()
    setCheckbox(Panel.hideOutOfCombat, saved.hideOutOfCombat == true, true)
    setCheckbox(Panel.unlockHud, saved.locked == false, true)
    Panel.power.Set(saved.enabled ~= false)
    Panel.RefreshKeys()
    local language = RH.Locale and RH.Locale.Get() or "tr"
    for value, item in pairs(Panel.languages) do
        item.frame:SetCenterColor(unpack(value == language and COLOR.active or COLOR.button))
    end
    setCheckbox(Panel.autoExecute, saved.autoExecute ~= false, true)
    setCheckbox(Panel.ultraSpam, saved.ultraSpam == true, true)
    -- 0.11.113: these two only mean something in ultra mode.
    setCheckbox(Panel.ultraUltimate, saved.ultraAllowUltimate ~= false, saved.ultraSpam == true)
    setCheckbox(Panel.ultraBash, saved.ultraBashGoliathOnly ~= false, saved.ultraSpam == true)
    setCheckbox(Panel.ultimateBossOnly, saved.ultimateBossOnly ~= false, true)
    if not Panel.arrangeClick then Panel.confirmArrange = nil end
    Panel.arrangeButton:SetText(T(Panel.confirmArrange and "Emin misin?" or "Otomatik sırala"))
    Panel.resetButton:SetText(T(Panel.confirmReset and "Emin misin? Tekrar bas" or "Rotasyonu sıfırla"))
    Panel.refreshing = false
end

function Panel.Toggle()
    if Panel.window and not Panel.ready then
        -- An earlier error stopped the panel half-built. Controls cannot be
        -- recreated under the same names, so ask for a UI reload instead.
        if RH.Print then RH.Print(T("Panel açılamadı; /reloadui yazıp tekrar dene.")) end
        return
    end
    Panel.Create()
    if Panel.IsShown() then close(); return end
    if RH.Refresh then RH.Refresh() end
    -- 0.11.109: an error halfway through a refresh left this mark set and the
    -- panel frozen until /reloadui; opening it again starts clean.
    Panel.refreshing = false
    Panel.Refresh()
    if SCENE_MANAGER and SCENE_MANAGER.ShowTopLevel then
        SCENE_MANAGER:ShowTopLevel(Panel.window)
    else
        Panel.window:SetHidden(false)
    end
    Panel.StartAutoClose()
end
