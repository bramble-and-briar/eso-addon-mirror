-- Fury's Addon Checker: the Overview, the first thing a new user sees. One row per view with what it does; a click
-- opens that view.

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeChecker_WindowStart"
local TOP = 104
local ROW_H = 52

-- The views, shown A to Z like the View drop-down. The texts are keys in lang/strings.lua.
local ROWS = {
    { id = "code", name = "VIEW_CODE", what = "OV_CODE" },
    { id = "errors", name = "VIEW_ERRORS", what = "OV_ERRORS" },
    { id = "load", name = "VIEW_LOAD", what = "OV_LOAD" },
    { id = "measure", name = "VIEW_MEASURE", what = "OV_MEASURE" },
    { id = "session", name = "VIEW_SESSION", what = "OV_SESSION" },
    { id = "speed", name = "VIEW_SPEED", what = "OV_SPEED" },
}

function C.StartRowEnter(control) control:GetNamedChild("Highlight"):SetHidden(false) end

function C.StartRowExit(control) control:GetNamedChild("Highlight"):SetHidden(true) end

function C.StartRowClick(control, button, upInside)
    if upInside and button == MOUSE_BUTTON_INDEX_LEFT then C.ShowView(control.furyView) end
end

local function Build(view)
    local T = C.Theme
    local intro = C.Label(NAME .. "Intro", view.page, T.FONT_BODY, T.SUB)
    intro:SetAnchor(TOPLEFT, view.win, TOPLEFT, C.PAD, TOP)
    intro:SetAnchor(TOPRIGHT, view.win, TOPRIGHT, -C.PAD, TOP)
    intro:SetText(S.OV_INTRO)
    local choices = {}
    for i, row in ipairs(ROWS) do choices[i] = { id = row.id, label = S[row.name], what = S[row.what] } end
    local previous = intro
    for i, choice in ipairs(T.SortChoices(choices)) do
        local row = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Row" .. i, view.page,
            "FurysQualityOfLifeChecker_StartRow")
        row:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, i == 1 and 14 or 0)
        row:SetAnchor(TOPRIGHT, previous, BOTTOMRIGHT, 0, i == 1 and 14 or 0)
        row:SetHeight(ROW_H)
        row.furyView = choice.id
        T.Paint(row:GetNamedChild("Back"), T.STRIPE)
        T.Paint(row:GetNamedChild("Highlight"), T.HOVER)
        row:GetNamedChild("Back"):SetHidden(i % 2 == 0)
        local name, what = row:GetNamedChild("Name"), row:GetNamedChild("What")
        name:SetFont(T.Font(T.FONT_BOLD))
        name:SetText(choice.label)
        T.Paint(name, T.TEXT)
        what:SetFont(T.Font(T.FONT_BODY))
        what:SetText(choice.what)
        T.Paint(what, T.SUB)
        previous = row
    end
end

C.AddView({ id = "start", label = "VIEW_START", build = Build, refresh = function(view) C.LayoutBar(view, {}, {}) end })
