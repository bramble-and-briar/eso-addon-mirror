-- Fury's Quality of Life - House editor, moving things a step at a time: the block of nudge buttons on
-- the Item and Group tabs, and the small window with only the nudges, Snap and Undo that takes the big
-- window's place when you want to see the house.

local QOL = FurysQualityOfLife
local HE = QOL.HE
local U = HE.UI
local Text = GetString
local S = QOL.SV
local Btn, Label, Row = U.Btn, U.Label, U.Row

local NAME = U.NAME
local STEPS = { 1, 5, 10, 25, 50, 100 }       -- cm
local TURNS = { 1, 5, 15, 45, 90 }            -- degrees
local FIRST_STEP, FIRST_TURN = 10, 15
local SMALL_W, SMALL_H = 470, 270

-- Nudges (Item and Group tabs): steps relative to your view
local function StepChoices()
    local list = {}
    for _, cm in ipairs(STEPS) do list[#list + 1] = { id = cm, label = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_CM), cm) } end
    return list
end

local function TurnChoices()
    local list = {}
    for _, deg in ipairs(TURNS) do list[#list + 1] = { id = deg, label = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_HE_DEG), deg) } end
    return list
end

local function PaintSteps(pad)
    local T = QOL.Theme
    T.SetDrop(pad.step, { prefix = Text(SI_FURYSQUALITYOFLIFE_HE_STEP) .. " ", choices = StepChoices(),
        value = S().heStep or FIRST_STEP, tip = Text(SI_FURYSQUALITYOFLIFE_HE_STEP_TIP),
        onPick = function(v) S().heStep = v; U.PaintAllSteps() end })
    T.SetDrop(pad.turn, { prefix = Text(SI_FURYSQUALITYOFLIFE_HE_TURN) .. " ", choices = TurnChoices(),
        value = S().heTurn or FIRST_TURN, tip = Text(SI_FURYSQUALITYOFLIFE_HE_TURN_TIP),
        onPick = function(v) S().heTurn = v; U.PaintAllSteps() end })
end

-- The step you pick counts for every block of nudges.
function U.PaintAllSteps()
    if U.win then
        PaintSteps(U.win.tabs.item.pad)
        PaintSteps(U.win.tabs.group.pad)
    end
    if U.strip then PaintSteps(U.strip.pad) end
end

-- getList() gives the items to move; group = true makes a backup first.
local function Nudge(getList, group, right, forward, up, turn)
    local list = getList()
    if #list == 0 then
        U.Say(Text(group and SI_FURYSQUALITYOFLIFE_HE_NO_GROUP or SI_FURYSQUALITYOFLIFE_HE_NO_ITEM))
        return
    end
    local step = S().heStep or FIRST_STEP
    local dx, dy, dz = HE.ViewStep(right * step, forward * step, up * step)
    U.Start(HE.ShiftMoves(list, dx, dy, dz, math.rad(turn * (S().heTurn or FIRST_TURN))), group)
end

-- The buttons of a block: name, text, tip, then how far right, away, up and around one press goes.
local MOVES = {
    { "Left", SI_FURYSQUALITYOFLIFE_HE_LEFT, SI_FURYSQUALITYOFLIFE_HE_LEFT_TIP, -1, 0, 0, 0 },
    { "Right", SI_FURYSQUALITYOFLIFE_HE_RIGHT, SI_FURYSQUALITYOFLIFE_HE_RIGHT_TIP, 1, 0, 0, 0 },
    { "Away", SI_FURYSQUALITYOFLIFE_HE_AWAY, SI_FURYSQUALITYOFLIFE_HE_AWAY_TIP, 0, 1, 0, 0 },
    { "Near", SI_FURYSQUALITYOFLIFE_HE_NEAR, SI_FURYSQUALITYOFLIFE_HE_NEAR_TIP, 0, -1, 0, 0 },
    { "Up", SI_FURYSQUALITYOFLIFE_HE_UP, SI_FURYSQUALITYOFLIFE_HE_UP_TIP, 0, 0, 1, 0 },
    { "Down", SI_FURYSQUALITYOFLIFE_HE_DOWN, SI_FURYSQUALITYOFLIFE_HE_DOWN_TIP, 0, 0, -1, 0 },
}
local SPINS = {
    { "TurnL", SI_FURYSQUALITYOFLIFE_HE_TURN_LEFT, SI_FURYSQUALITYOFLIFE_HE_TURN_LEFT_TIP, 0, 0, 0, 1 },
    { "TurnR", SI_FURYSQUALITYOFLIFE_HE_TURN_RIGHT, SI_FURYSQUALITYOFLIFE_HE_TURN_RIGHT_TIP, 0, 0, 0, -1 },
}

-- isGroup() says whether getList gives the group (see Nudge).
function U.NudgePad(prefix, parent, y, getList, isGroup)
    local T = QOL.Theme
    local pad = {}
    local function Buttons(list)
        local made = {}
        for i, b in ipairs(list) do
            made[i] = Btn(prefix .. b[1], parent, Text(b[2]), Text(b[3]),
                function() Nudge(getList, isGroup(), b[4], b[5], b[6], b[7]) end)
        end
        return unpack(made)
    end
    local head = Label(prefix .. "Head", parent, T.FONT_BOLD, T.SUB, Text(SI_FURYSQUALITYOFLIFE_HE_NUDGE))
    pad.step = T.DropDown(prefix .. "Step", parent)
    pad.turn = T.DropDown(prefix .. "Turn", parent)
    PaintSteps(pad)
    Row(parent, 0, y, head, pad.step, pad.turn)
    Row(parent, 0, y + 38, Buttons(MOVES))
    Row(parent, 0, y + 74, Buttons(SPINS))
    return pad
end

-- The small window: only the nudges, Snap and Undo, so the house stays in view
-- What the small window and the nudge keys move: the group, or the picked item (when none is
-- picked, the item you look at).
local function NudgeGroup() return S().heStripGroup == true end

local function NudgeList()
    if NudgeGroup() then
        HE.Clean()
        return HE.group
    end
    if U.item and not HE.Placed(U.item) then U.item = nil end
    local id = U.item or HE.Target()
    return id and { id } or {}
end

-- The nudge keys
function U.NudgeByKey(right, forward, up, turn)
    Nudge(NudgeList, NudgeGroup(), right, forward, up, turn)
end

-- The small window
local function FillStrip()
    QOL.Theme.SetDrop(U.strip.what, { prefix = Text(SI_FURYSQUALITYOFLIFE_HE_MOVES) .. " ",
        choices = { { id = false, label = Text(SI_FURYSQUALITYOFLIFE_HE_MOVES_ITEM) },
            { id = true, label = Text(SI_FURYSQUALITYOFLIFE_HE_MOVES_GROUP) } },
        value = NudgeGroup(), tip = Text(SI_FURYSQUALITYOFLIFE_HE_MOVES_TIP),
        onPick = function(v) S().heStripGroup = v; FillStrip() end })
end

local function MakeStripFrame()
    local T = QOL.Theme
    local top = U.TopWindow(NAME .. "Strip", SMALL_W, SMALL_H, "heStripX", "heStripY", BOTTOMLEFT, 60, -160)
    U.strip.top = top
    local title = Label(NAME .. "StripTitle", top, T.FONT_SECTION, T.TEXT, Text(SI_FURYSQUALITYOFLIFE_HE_TITLE))
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 8)
    T.Window(top, { small = true })
    T.NotMain(top)
    local page = WINDOW_MANAGER:CreateControl(NAME .. "StripPage", top, CT_CONTROL)
    page:SetAnchor(TOPLEFT, top, TOPLEFT, 16, 50)
    page:SetAnchor(BOTTOMRIGHT, top, BOTTOMRIGHT, -16, -12)
    return top, page
end

local function MakeStripButtons(p)
    local undo = Btn(NAME .. "StripUndo", p, Text(SI_FURYSQUALITYOFLIFE_HE_UNDO), Text(SI_FURYSQUALITYOFLIFE_HE_UNDO_TIP), U.Undo)
    local snap = Btn(NAME .. "StripSnap", p, Text(SI_FURYSQUALITYOFLIFE_HE_SNAP), Text(SI_FURYSQUALITYOFLIFE_HE_SNAP_TIP),
        function() U.Snap(U.item or HE.Target()) end)
    local pick = Btn(NAME .. "StripPick", p, Text(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK), Text(SI_FURYSQUALITYOFLIFE_HE_PICK_LOOK_TIP),
        function() U.PickItem(HE.Target()) end)
    Row(p, 0, 150, undo, snap, pick)
end

function U.MakeStrip()
    if U.strip then return end
    local T = QOL.Theme
    U.strip = { Fill = FillStrip }
    local top, p = MakeStripFrame()
    U.strip.what = T.DropDown(NAME .. "StripWhat", p)
    local full = Btn(NAME .. "StripFull", p, Text(SI_FURYSQUALITYOFLIFE_HE_FULL), Text(SI_FURYSQUALITYOFLIFE_HE_FULL_TIP),
        function() U.SetStrip(false) end)
    Row(p, 0, 0, U.strip.what, full)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "StripClose", top, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, top, TOPRIGHT, -10, 10)
    close:SetHandler("OnClicked", U.Close)
    T.CloseTip(close)
    U.strip.pad = U.NudgePad(NAME .. "StripPad", p, 38, NudgeList, NudgeGroup)
    MakeStripButtons(p)
    U.strip.status = Label(NAME .. "StripStatus", p, T.FONT_SMALL, T.WARN)
    U.strip.status:SetAnchor(BOTTOMLEFT, p, BOTTOMLEFT, 0, 0)
    U.strip.status:SetAnchor(BOTTOMRIGHT, p, BOTTOMRIGHT, 0, 0)
    U.strip.status:SetMaxLineCount(1)
end
