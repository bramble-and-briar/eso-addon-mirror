-- The settings window, part 3: a whole page: notes, recaps, words and headings, what the feature does, and its
-- rows (SettingsRows.lua).

local L = LibFury
local Inner = L.inner
local S = Inner.Settings
local Paint = Inner.Paint
local Value, Plain, NewName, Label, Place = S.Value, S.Plain, S.NewName, S.Label, S.Place

local TICK, DASH = "|t16:16:EsoUI/Art/Cadwell/check.dds:inheritcolor|t ", "-  "
local FONT_IDEA = "$(ANTIQUE_FONT)|21|soft-shadow-thin"

local BOX_PAD = 10

-- The box: a faint fill and a thin edge in its color.
local function BoxFrame(P, color)
    local T, W, page, width = P.T, P.W, P.page, P.width
    local r, g, b = color:UnpackRGBA()
    local frame = WINDOW_MANAGER:CreateControl(NewName(W), page, CT_CONTROL)
    frame:SetWidth(width)
    local fill = T.Rect(NewName(W), frame, ZO_ColorDef:New(r, g, b, 0.07), DL_BACKGROUND, 1)
    fill:SetAnchorFill(frame)
    local edge = ZO_ColorDef:New(r, g, b, 0.45)
    local sides = {
        { TOPLEFT, TOPRIGHT, 0, 1 }, { BOTTOMLEFT, BOTTOMRIGHT, 0, 1 },
        { TOPLEFT, BOTTOMLEFT, 1, 0 }, { TOPRIGHT, BOTTOMRIGHT, 1, 0 },
    }
    for _, side in ipairs(sides) do
        local line = T.Rect(NewName(W), frame, edge, DL_BACKGROUND, 2)
        line:SetAnchor(side[1], frame, side[1], 0, 0)
        line:SetAnchor(side[2], frame, side[2], 0, 0)
        if side[3] == 0 then line:SetHeight(1) else line:SetWidth(1) end
    end
    return frame
end

-- A note in a box of its own. option.box = true (blue), "warn", "good" or "accent" (violet). The note's title (if
-- any) in that color, its text inside.
local function AddBox(P, option, kind)
    local T, W, page, width = P.T, P.W, P.page, P.width
    local color = kind == "warn" and T.WARN or kind == "good" and T.GOOD or kind == "accent" and T.VIOLET or T.BLUE
    local frame = BoxFrame(P, color)
    local inner = width - 2 * BOX_PAD
    local head
    local heading = Value(option.title)
    if heading and heading ~= "" then
        head = Label(W, frame, T.FONT_HEADER, color, inner)
        head:SetText(Plain(heading))
        head:SetAnchor(TOPLEFT, frame, TOPLEFT, BOX_PAD, BOX_PAD - 2)
    end
    local label = Label(W, frame, T.FONT_BODY, T.SUB, inner)
    if head then
        label:SetAnchor(TOPLEFT, head, BOTTOMLEFT, 0, 4)
    else
        label:SetAnchor(TOPLEFT, frame, TOPLEFT, BOX_PAD, BOX_PAD - 2)
    end
    local function Fit()
        label:SetText(Value(option.text) or "")
        local h = label:GetTextHeight() + 2 * BOX_PAD - 4
        if head then h = h + head:GetTextHeight() + 4 end
        frame:SetHeight(h)
        return h
    end
    Place(P, frame, Fit(), 10)
    if type(option.text) == "function" then page.refresh[#page.refresh + 1] = Fit end
end

-- What is on and what is off, in two columns. option.rows() = { { label = , on = }, ... }, always
-- the same rows in the same order.
local function AddRecap(P, option)
    local T, W, page, width = P.T, P.W, P.page, P.width
    local grid = WINDOW_MANAGER:CreateControl(NewName(W), page, CT_CONTROL)
    grid:SetWidth(width)
    local column = (width - 24) / 2
    local cells, y, h = {}, 0, 0
    for i, row in ipairs(option.rows()) do
        local left = i % 2 == 1
        if left then y, h = y + h, 0 end
        local mark = Label(W, grid, T.FONT_BODY, T.GOOD, 62)
        mark:SetAnchor(TOPLEFT, grid, TOPLEFT, left and 0 or column + 24, y)
        local label = Label(W, grid, T.FONT_BODY, T.TEXT, column - 66)
        label:SetText(Plain(Value(row.label)))
        label:SetAnchor(TOPLEFT, mark, TOPRIGHT, 4, 0)
        h = zo_max(h, label:GetTextHeight() + 4)
        cells[i] = { mark = mark, label = label }
    end
    grid:SetHeight(y + h)
    Place(P, grid, y + h, 10)
    local onText, offText = TICK .. GetString(SI_LIBFURY_SH_ON), DASH .. GetString(SI_LIBFURY_SH_OFF)
    page.refresh[#page.refresh + 1] = function()
        for i, row in ipairs(option.rows()) do
            local cell = cells[i]
            cell.mark:SetText(row.on and onText or offText)
            Paint(cell.mark, row.on and T.GOOD or T.MUTED)
            Paint(cell.label, row.on and T.TEXT or T.SUB)
        end
    end
end

local function AddText(P, option)
    local T, W, page, width = P.T, P.W, P.page, P.width
    if option.box then return AddBox(P, option, Value(option.box)) end
    local heading = Value(option.title)
    if heading and heading ~= "" then
        local h = Label(W, page, T.FONT_HEADER, T.BLUE, width)
        h:SetText(Plain(heading))
        Place(P, h, h:GetTextHeight(), 12)
    end
    local text = Value(option.text)
    if text and text ~= "" then
        local label = Label(W, page, T.FONT_BODY, T[option.color] or T.SUB, width)
        label:SetText(text)
        Place(P, label, label:GetTextHeight(), 6)
        -- Words that change (a walkthrough's last step) are read again.
        if type(option.text) == "function" then
            page.refresh[#page.refresh + 1] = function() label:SetText(Value(option.text)) end
        end
    end
end

local function AddHeading(P, option)
    local T, W, page, width = P.T, P.W, P.page, P.width
    local h = Label(W, page, T.FONT_HEADER, T.BLUE, width)
    h:SetText(Plain(Value(option.name)))
    Place(P, h, h:GetTextHeight(), 14)
end

-- What the feature does, before its settings.
local function AddGuide(P, sections, intro)
    local T, W, page, width = P.T, P.W, P.page, P.width
    local first = true
    if intro and intro ~= "" then
        local label = Label(W, page, T.FONT_BODY, T.SUB, width)
        label:SetText(intro)
        Place(P, label, label:GetTextHeight(), 10)
        first = false
    end
    for _, section in ipairs(sections or {}) do
        if section.title then
            local h = Label(W, page, T.FONT_HEADER, T.BLUE, width)
            h:SetText(section.title)
            Place(P, h, h:GetTextHeight(), first and 10 or 14)
            first = false
        end
        for _, line in ipairs(section.lines or {}) do
            local label = Label(W, page, T.FONT_BODY, T.TEXT, width)
            label:SetText(line)
            Place(P, label, label:GetTextHeight(), first and 10 or 6)
            first = false
        end
    end
end

-- What draws each kind of option.
local KINDS = { checkbox = S.AddCheckbox, slider = S.AddSlider, dropdown = S.AddDropdown, editbox = S.AddEditbox,
    button = S.AddButton, recap = AddRecap, description = AddText, header = AddHeading }

local function Add(P, option)
    local kind = option.type
    if kind ~= "button" then P.half = nil end
    -- With the guide on top, the settings page's own notes would say it twice.
    if P.entry.about and kind == "description" then
        local heading = Value(option.title)
        if not heading or heading == "" or heading == "What it does" then return end
    end
    if kind == "submenu" then
        AddHeading(P, option)
        for _, inner in ipairs(option.controls or {}) do Add(P, inner) end
    elseif KINDS[kind] then
        KINDS[kind](P, option)
    end
end

-- The page's title and line. A walkthrough step also has its big idea, its note (warning color) and its plain
-- words; in a step with an idea the note is a quiet line at the bottom.
local function AddTitle(P, entry)
    local T, W, page, width = P.T, P.W, P.page, P.width
local title = Label(W, page, entry.idea and T.FONT_TITLE or T.FONT_SECTION, T.BLUE, width)
title:SetText(entry.title)
Place(P, title, title:GetTextHeight(), 0)
local line = T.Rect(NewName(W), page, T.VIOLET, DL_CONTROLS, 1)
line:SetDimensions(width, 2)
T.FadeRight(line, T.VIOLET)
Place(P, line, 2, 6)
if entry.idea then
    local idea = Label(W, page, T.Font(FONT_IDEA), T.TEXT, width)
    idea:SetText(entry.idea)
    Place(P, idea, idea:GetTextHeight(), 10)
end
if entry.note and not entry.idea then
    local note = Label(W, page, T.FONT_BODY, T.WARN, width)
    note:SetText(entry.note)
    Place(P, note, note:GetTextHeight(), 10)
end
if entry.intro then
    local intro = Label(W, page, T.FONT_BODY, T.SUB, width)
    intro:SetText(entry.intro)
    Place(P, intro, intro:GetTextHeight(), 10)
end
end

local function BuildPage(W, entry)
    local T, width = W.T, W.width
    local page = WINDOW_MANAGER:CreateControl(NewName(W), W.bodyChild, CT_CONTROL)
    page:SetWidth(width)
    page.refresh = {}
    local P = { T = T, W = W, page = page, width = width, entry = entry, height = 0 }
    AddTitle(P, entry)
    if entry.overview then AddGuide(P, entry.overview.sections, entry.overview.intro) end
    if entry.about then
        AddGuide(P, entry.about)
        if #entry.controls > 0 then
            local h = Label(W, page, T.FONT_SECTION, T.BLUE, width)
            h:SetText(GetString(SI_GAME_MENU_SETTINGS))
            Place(P, h, h:GetTextHeight(), 20)
            local under = T.Rect(NewName(W), page, T.VIOLET, DL_CONTROLS, 1)
            under:SetDimensions(width, 2)
            T.FadeRight(under, T.VIOLET)
            Place(P, under, 2, 4)
        end
    end
    for _, option in ipairs(entry.controls) do Add(P, option) end
    if entry.note and entry.idea then
        local note = Label(W, page, T.Font(L.FONT_16), T.SUB, width)
        note:SetText(entry.note)
        Place(P, note, note:GetTextHeight(), 16)
    end
    page:SetHeight(P.height + 20)
    return page
end

-- Shows an entry's page, built the first time.
local function Select(W, entry)
    local T, sw = W.T, W.sw
    T.HideTip()
    -- Pages you are not on wait in a hidden holder, so the scroll area fits the one you see.
    if sw.current then
        sw.current:SetParent(sw.holder)
        sw.current:ClearAnchors()
    end
    local page = sw.pages[entry]
    if not page then
        page = entry.kind and S.BuildKindPage(W, entry) or BuildPage(W, entry)
        sw.pages[entry] = page
    end
    S.FitBody(W, entry)   -- a kind of help has its card beside it (SettingsKinds.lua)
    sw.selected = entry
    sw.current = page
    page:SetParent(W.bodyChild)
    page:ClearAnchors()
    page:SetAnchor(TOPLEFT, W.bodyChild, TOPLEFT, 0, 0)
    for _, refresh in ipairs(page.refresh) do refresh() end
    for _, row in ipairs(sw.rows) do row.Refresh() end
    ZO_Scroll_ResetToTop(W.body)
    if T.saved and not W.walk then T.saved.furySettingsPage = entry.title end
end

S.Select, S.Add, S.AddTitle = Select, Add, AddTitle
