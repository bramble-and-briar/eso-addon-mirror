-- Fury's Addon Checker: the What is measured view. Set up for: four buttons that tick the boxes for a kind of work.
-- One row per measure with its switch, what it catches, when it runs and what it costs; when everything turns off
-- again by itself; what runs now.

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeChecker_WindowMeasure"
local PAD = C.PAD
local SETUP_Y = 100
local TOP = 146
local ROW_H = 52
local CHECK_W = 36
local RELEASE_SECONDS = 60

-- The measures, in the order they are shown. The texts are keys in lang/strings.lua. open = a measure without a
-- switch: its box shows whether it runs now, and a click opens its view.
local MEASURES = {
    { id = "errors", name = "M_ERRORS", what = "M_ERRORS_WHAT", runs = "M_RUNS_WHILE_ON",
      cost = "M_COST_NEXT_TO_NOTHING" },
    { id = "freezes", name = "M_FREEZES", what = "M_FREEZES_WHAT", runs = "M_RUNS_WHILE_ON",
      cost = "M_COST_NEXT_TO_NOTHING" },
    { id = "load", name = "M_LOAD", what = "M_LOAD_WHAT", runs = "M_RUNS_NEXT_LOAD", cost = "M_COST_NOTHING_AFTER" },
    { id = "session", name = "M_SESSION", what = "M_SESSION_WHAT", runs = "M_RUNS_WHILE_ON",
      cost = "M_COST_SAVE_MINUTE" },
    { id = "speed", name = "M_SPEED", what = "M_SPEED_WHAT", runs = "M_RUNS_RECORDING", cost = "M_COST_HALF_SPEED",
      open = "speed", tip = "M_SPEED_TIP" },
}
-- Set up for: which switches each button turns on (the rest go off). The line marks the one that matches the boxes,
-- none when they were changed by hand. Release check also asks for one recording after the next load.
local SETUPS = {
    { id = "nothing", text = "SETUP_NOTHING", tip = "SETUP_NOTHING_TIP", on = {} },
    { id = "release", text = "SETUP_RELEASE", tip = "SETUP_RELEASE_TIP", on = { errors = true, load = true } },
    { id = "optimize", text = "SETUP_OPTIMIZE", tip = "SETUP_OPTIMIZE_TIP", on = { errors = true } },
    { id = "bugs", text = "SETUP_BUGS", tip = "SETUP_BUGS_TIP",
      on = { errors = true, freezes = true, session = true } },
}
-- The columns after the switch; the "what" column takes the room that is left.
local COLS = {
    { id = "name", w = 150 },
    { id = "what" },
    { id = "runs", w = 200 },
    { id = "cost", w = 180 },
}
local COL_TITLES = { name = "M_COL_MEASURE", what = "M_COL_WHAT", runs = "M_COL_RUNS", cost = "M_COL_COST" }
local CELL_NAMES = { name = "Name", what = "What", runs = "Runs", cost = "Cost" }
local AFTER = { 1, 7, 30, 0 }   -- days; 0 = never

local win, intro, header, offButton, afterLabel, afterDrop, status, statusNote, setupLabel
local rows, heads, setups = {}, {}, {}

-- The x and width of each column, for the heads and the rows alike.
local function Columns(width)
    local out, x = {}, CHECK_W
    for i, col in ipairs(COLS) do
        local fixed = 0
        for j = i + 1, #COLS do fixed = fixed + (COLS[j].w or 0) end
        local w = col.w or math.max(160, width - x - fixed)
        out[i] = { x = x, w = w }
        x = x + w
    end
    return out
end

local function Running(measure)
    if measure.open then return C.Rec.State() ~= "idle" end
    return C.IsOn(measure.id)
end

function C.MeasureEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    local measure = control.furyMeasure
    if measure and measure.tip then C.Theme.ShowTip(control, S[measure.tip]) end
end

function C.MeasureExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    C.Theme.HideTip()
end

function C.MeasureClick(control, button, upInside)
    local measure = control.furyMeasure
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or not measure then return end
    if measure.open then
        C.ShowView(measure.open)
    else
        C.SetOn(measure.id, not C.IsOn(measure.id))
    end
end

local function Matches(setup)
    for id in pairs(C.measures) do
        if (setup.on[id] == true) ~= C.IsOn(id) then return false end
    end
    return true
end

-- Ticks the boxes of one Set up for button. Release check is told when it is ready to go.
function C.SetUpFor(setup)
    for id in pairs(C.measures) do C.SetOn(id, setup.on[id] == true) end
    C.SV().releaseCheck = setup.id == "release" and "armed" or nil
    if setup.id == "release" then C.Theme.Note(string.format(S.RELEASE_SET, RELEASE_SECONDS), nil, 10000) end
    C.Refresh()
end

function C.SetupClick(control)
    if control.furySetup then C.SetUpFor(control.furySetup) end
end

function C.SetupEnter(control)
    local setup = control.furySetup
    if setup then C.Theme.ShowTip(control, string.format(S[setup.tip], RELEASE_SECONDS)) end
end

function C.SetupExit() C.Theme.HideTip() end

-- Release check: once the next load is timed, it asks for one recording; when that is counted, everything goes off.
-- Nothing records without that yes.
function C.AskReleaseRecording()
    C.Theme.Confirm(S.RELEASE_TITLE, string.format(S.RELEASE_TEXT, RELEASE_SECONDS), S.RECORD, function()
        if C.Rec.Start(RELEASE_SECONDS, "manual") then C.SV().releaseCheck = "recording" end
    end, function()
        C.SV().releaseCheck = nil
    end)
end

function C.ReleaseCheckDone()
    C.SV().releaseCheck = nil
    C.AllOff()
    C.Theme.Note(S.RELEASE_DONE, "good", 10000)
end

local function Layout()
    local width = header:GetWidth()
    local cols = Columns(width)
    for i, col in ipairs(COLS) do
        heads[i]:ClearAnchors()
        heads[i]:SetAnchor(LEFT, header, LEFT, cols[i].x + 6, 0)
        heads[i]:SetWidth(cols[i].w - 12)
        for _, row in ipairs(rows) do
            local label = row:GetNamedChild(CELL_NAMES[col.id])
            label:ClearAnchors()
            label:SetAnchor(LEFT, row, LEFT, cols[i].x + 6, 0)
            label:SetWidth(cols[i].w - 12)
        end
    end
end

-- Building
local function BuildList(view)
    local T = C.Theme
    intro = C.Label(NAME .. "Intro", view.page, T.FONT_BODY, T.SUB)
    intro:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, TOP)
    intro:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, TOP)
    intro:SetText(S.MEASURE_INTRO)
    header = WINDOW_MANAGER:CreateControl(NAME .. "Header", view.page, CT_CONTROL)
    header:SetAnchor(TOPLEFT, intro, BOTTOMLEFT, 0, 14)
    header:SetAnchor(TOPRIGHT, intro, BOTTOMRIGHT, 0, 14)
    header:SetHeight(26)
    local line = T.Rect(NAME .. "HeaderLine", header, T.EDGE, DL_CONTROLS, 0)
    line:SetAnchor(BOTTOMLEFT, header, BOTTOMLEFT, 0, 0)
    line:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, 0)
    line:SetHeight(1)
    for i, col in ipairs(COLS) do
        local head = C.Label(NAME .. "Head" .. i, header, T.FONT_HEADER, T.BLUE)
        head:SetText(S[COL_TITLES[col.id]])
        heads[i] = head
    end
    local previous = header
    for i, measure in ipairs(MEASURES) do
        local row = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Row" .. i, view.page,
            "FurysQualityOfLifeChecker_Measure")
        row:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, i == 1 and 2 or 0)
        row:SetAnchor(TOPRIGHT, previous, BOTTOMRIGHT, 0, i == 1 and 2 or 0)
        row:SetHeight(ROW_H)
        row.furyMeasure = measure
        T.Paint(row:GetNamedChild("Back"), T.STRIPE)
        T.Paint(row:GetNamedChild("Highlight"), T.HOVER)
        row:GetNamedChild("Back"):SetHidden(i % 2 == 0)
        local fonts = { name = T.FONT_BOLD, what = T.FONT_BODY, runs = T.FONT_BODY, cost = T.FONT_BODY }
        for _, col in ipairs(COLS) do
            local label = row:GetNamedChild(CELL_NAMES[col.id])
            label:SetFont(T.Font(fonts[col.id]))
            label:SetText(S[measure[col.id]])
            T.Paint(label, col.id == "name" and T.TEXT or T.SUB)
        end
        rows[i] = row
        previous = row
    end
    return previous
end

local function BuildFoot(view, last)
    local T = C.Theme
    afterLabel = C.Label(NAME .. "AfterLabel", view.page, T.FONT_BODY, T.TEXT)
    afterLabel:SetAnchor(TOPLEFT, last, BOTTOMLEFT, 6, 22)
    afterLabel:SetText(S.OFF_AFTER)
    afterDrop = T.DropDown(NAME .. "After", view.page)
    afterDrop:SetAnchor(LEFT, afterLabel, RIGHT, 10, 0)
    status = C.Label(NAME .. "Status", view.page, T.FONT_BODY, T.TEXT)
    status:SetAnchor(TOPLEFT, afterLabel, BOTTOMLEFT, 0, 22)
    status:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, 0)
    statusNote = C.Label(NAME .. "StatusNote", view.page, T.FONT_SMALL, T.MUTED)
    statusNote:SetAnchor(TOPLEFT, status, BOTTOMLEFT, 0, 6)
    statusNote:SetAnchor(TOPRIGHT, status, BOTTOMRIGHT, 0, 6)
    statusNote:SetText(S.LOGIN_NOTE)
end

local function BuildSetups(view)
    local T = C.Theme
    setupLabel = C.Label(NAME .. "SetupLabel", view.page, T.FONT_BODY, T.SUB)
    setupLabel:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, SETUP_Y + 4)
    setupLabel:SetText(S.SETUP_FOR)
    local previous = setupLabel
    for i, setup in ipairs(SETUPS) do
        local button = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Setup" .. i, view.page,
            "FurysQualityOfLifeChecker_Setup")
        button:SetFont(T.FONT_TAB)
        button:SetNormalFontColor(T.SUB:UnpackRGBA())
        button:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
        button:SetPressedFontColor(T.TEXT:UnpackRGBA())
        button:SetText(S[setup.text])
        T.FitButton(button, 60)
        T.Paint(button:GetNamedChild("Line"), T.VIOLET)
        button:SetAnchor(LEFT, previous, RIGHT, i == 1 and 12 or 4, 0)
        button.furySetup = setup
        setups[i] = button
        previous = button
    end
end

local function Build(view)
    local T = C.Theme
    win = view.win
    offButton = T.Button(NAME .. "Off", view.bar, S.ALL_OFF, C.AllOff, S.ALL_OFF_TIP)
    T.FitButton(offButton)
    BuildSetups(view)
    BuildFoot(view, BuildList(view))
end

-- Filling
local function AfterText(days)
    if days == 0 then return S.NEVER end
    if days == 1 then return S.ONE_DAY end
    return string.format(S.N_DAYS, days)
end

local function Refresh(view)
    local T = C.Theme
    local sv = C.SV()
    for _, row in ipairs(rows) do
        ZO_CheckButton_SetCheckState(row:GetNamedChild("Check"), Running(row.furyMeasure))
    end
    for _, button in ipairs(setups) do
        local match = Matches(button.furySetup)
        button:GetNamedChild("Line"):SetHidden(not match)
        button:SetNormalFontColor((match and T.TEXT or T.SUB):UnpackRGBA())
    end
    local choices = {}
    for _, days in ipairs(AFTER) do choices[#choices + 1] = { id = days, label = AfterText(days) } end
    T.SetDrop(afterDrop, { choices = choices, value = sv.offAfter, allId = false, tip = S.OFF_AFTER_TIP,
        onPick = function(days) C.SetOffAfter(days) end })
    local on = C.AnyOn()
    status:SetText(on and (string.format(S.RUNNING_NOW, C.OnNames()) .. " " .. C.OffText()) or S.NOTHING_RUNS)
    T.Paint(status, on and T.GOOD or T.SUB)
    statusNote:SetHidden(not on)
    offButton:SetEnabled(on)
    C.LayoutBar(view, {}, { offButton })
    Layout()
end

C.AddView({ id = "measure", label = "VIEW_MEASURE", build = Build, refresh = Refresh, layout = Layout })
