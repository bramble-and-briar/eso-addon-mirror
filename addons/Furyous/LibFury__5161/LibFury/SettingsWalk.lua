-- The settings window, part 5: the same pages as a first-time walkthrough, one step at a time, with Back, Next
-- and Skip, and the row on top of the settings window that asks a new player to take it.

local L = LibFury
local Inner = L.inner
local S = Inner.Settings
local Paint, NewName, Label, Select = Inner.Paint, S.NewName, S.Label, S.Select

local PAD = S.PAD
local WK_DOTS = 30      -- the height of the progress dots
local TEX_DOT = "LibFury/Art/Dot.dds"   -- left half: a dot; right half: its glow

-- Seen steps are violet, the one you are on is larger and blue, later ones are dim. On the last
-- step the seen ones turn green.
local function PaintDots(W)
    local T, sw, dots = W.T, W.sw, W.dots
    local seen = sw.index == #dots and T.GOOD or T.VIOLET
    for index, dot in ipairs(dots) do
        local now, size = index == sw.index, 12
        if now then size = 18 end
        dot.mark:SetDimensions(size, size)
        dot.glow:SetHidden(not now)
        Paint(dot.mark, now and T.BLUE or (index <= sw.seen and seen or T.MUTED))
        dot.mark:SetAlpha((now or index <= sw.seen) and 1 or 0.4)
    end
end

local function Finish(W)
    -- OnDone runs from the window's OnHide, so Esc and sw:Hide() count as closing too.
    if W.win then SCENE_MANAGER:HideTopLevel(W.win) end
end

local function GoTo(W, index)
    local sw = W.sw
    index = zo_clamp(index, 1, #sw.entries)
    sw.index, sw.seen = index, zo_max(sw.seen or 1, index)
    Select(W, sw.entries[index])
    if W.opts.dots then
        PaintDots(W)
        W.T.GuideStep(index, #sw.entries, sw.entries[index].title)
    end
    W.stepLabel:SetText(string.format(GetString(SI_LIBFURY_STEP_OF), index, #sw.entries))
    W.stepLabel:SetHidden(W.opts.plain == true)
    W.back:SetHidden(index == 1)
    W.skip:SetHidden(index == #sw.entries)
    W.nextButton:SetText(index == #sw.entries and (GetString(SI_DIALOG_CLOSE)) or GetString(SI_ANTIQUITY_DIGGING_FANFARE_NEXT))
end

-- One dot for each step under the title bar, joined by a thin line. A click goes to that step.
local function DotTexture(W, dot, half, size, color)
    local mark = WINDOW_MANAGER:CreateControl(NewName(W), dot, CT_TEXTURE)
    mark:SetTexture(TEX_DOT)
    mark:SetTextureCoords(half, half + 0.5, 0, 1)
    mark:SetDimensions(size, size)
    mark:SetAnchor(CENTER, dot, CENTER, 0, 0)
    Paint(mark, color)
    return mark
end

local function MakeDot(W, index, title)
    local T, win, dots, name = W.T, W.win, W.dots, W.name
    local dot = L.Make(name .. "Dot" .. index, win, "Button", { OnClicked = function() GoTo(W, index) end })
    dot:SetDimensions(WK_DOTS, WK_DOTS)
    dot:SetClickSound("Click")
    dot.glow, dot.mark = DotTexture(W, dot, 0.5, 36, T.BLUE), DotTexture(W, dot, 0, 12, T.MUTED)
    dot.mark:SetDrawLevel(3)
    T.Tip(dot, string.format(GetString(SI_LIBFURY_SH_DOT_TIP), index, title))
    if index == 1 then
        dot:SetAnchor(TOPLEFT, win, TOPLEFT, PAD - 8, 48)
    else
        dot:SetAnchor(LEFT, dots[index - 1], RIGHT, 24, 0)
        local join = T.Rect(NewName(W), win, T.EDGE, DL_BACKGROUND, 2)
        join:SetAnchor(LEFT, dots[index - 1], RIGHT, -4, 0)
        join:SetDimensions(32, 2)
    end
    dots[index] = dot
end

local function MakeWindow(W)
    local T, sw, opts, name = W.T, W.sw, W.opts, W.name
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    W.win = win
    win:SetDimensions(S.GUIDE_W, S.GUIDE_H)
    win:SetDrawTier(T.WINDOW_TIER)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetHandler("OnHide", function()
        T.HideTip()
        -- Put away by T.WalkAway it is not done: it comes back.
        if opts.onDone and not sw.away then opts.onDone() end
    end)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetEdgeTexture("", 1, 1, 2)
    local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
    local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    close:SetHandler("OnClicked", function() Finish(W) end)
    T.Window(win)
    T.CloseTip(close, function()
        return GetString(opts.dots and T.OpenGuide() and SI_LIBFURY_SH_SKIP_TIP or SI_LIBFURY_CLOSE_ESC)
    end)
    T.SetTitle(win, opts.title or W.MENU_NAME, opts.version or "")
end

-- Bottom: which step, then Skip, Back and Next.
local function AddButtons(W)
    local T, sw, win, opts, name = W.T, W.sw, W.win, W.opts, W.name
    W.nextButton = T.Button(name .. "Next", win, GetString(SI_ANTIQUITY_DIGGING_FANFARE_NEXT), function()
        if sw.index >= #sw.entries then Finish(W) else GoTo(W, sw.index + 1) end
    end, GetString(SI_LIBFURY_THE_NEXT_STEP_ON_THE_LAST), "main")
    W.nextButton:SetDimensions(120, 30)
    W.nextButton:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -PAD)
    -- SI_GAME_MENU_BACK and SI_PROMPT_SKIP_TUTORIAL_BUTTON exist only before login (pregame
    -- strings), so Back and Skip showed no words. Back = an in-game string, Skip = our own.
    W.back = T.Button(name .. "Back", win, GetString(SI_GAMEPAD_BACK_OPTION), function() GoTo(W, sw.index - 1) end,
        GetString(SI_LIBFURY_THE_STEP_BEFORE))
    W.back:SetDimensions(110, 30)
    W.back:SetAnchor(RIGHT, W.nextButton, LEFT, -10, 0)
    -- Skip ends the guide: nothing is bright after that. The X and Esc only close it, a new player goes on later.
    W.skip = T.Button(name .. "Skip", win, GetString(SI_LIBFURY_SKIP), function()
        if T.OpenGuide() then T.GuideDone() end
        Finish(W)
    end, function()
        return GetString(T.OpenGuide() and SI_LIBFURY_NEW_KNOW_GUIDE_TIP or SI_LIBFURY_CLOSES_THIS_GUIDE_WHAT_YOU_PICKED)
    end)
    W.skip:SetDimensions(110, 30)
    W.skip:SetAnchor(RIGHT, W.back, LEFT, -10, 0)
    W.stepLabel = Label(W, win, T.FONT_BODY, T.MUTED, 160)
    W.stepLabel:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD + 4, -PAD - 4)
    local split = T.Rect(name .. "Split", win, T.EDGE, DL_BACKGROUND, 2)
    split:SetAlpha(0.7)
    split:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -PAD - 42)
    split:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -PAD - 42)
    split:SetHeight(1)
end

local function BuildWalk(W)
    local sw, opts, name = W.sw, W.opts, W.name
    MakeWindow(W)
    local win = W.win
    AddButtons(W)

    local top = 46 + 14
    if opts.dots then
        for index, entry in ipairs(sw.entries) do MakeDot(W, index, entry.title) end
        top = 48 + WK_DOTS + 10
    end
    W.body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
    W.body:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, top)
    W.body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -PAD - 52)
    W.bodyChild = W.body:GetNamedChild("ScrollChild")
    sw.holder = WINDOW_MANAGER:CreateControl(name .. "Holder", win, CT_CONTROL)
    sw.holder:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(win, false)
end

local NEW_H, NEW_GAP = 60, 12

-- A line of the row, cut off with "..." when it is too long.
local function NewLine(W, row, font, color, width, y)
    local line = Label(W, row, font, color, width)
    line:SetMaxLineCount(1)
    line:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    line:SetAnchor(TOPLEFT, row, TOPLEFT, 14, y)
    return line
end

-- "New here? Take the 2 minute tour", with a button to start it and one for who doesn't want it.
local function MakeNewRow(W, top)
    local T, win, name = W.T, W.win, W.name
    local row = WINDOW_MANAGER:CreateControl(name .. "New", win, CT_CONTROL)
    row:SetHeight(NEW_H)
    row:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, top)
    row:SetAnchor(TOPRIGHT, win, TOPRIGHT, -PAD, top)
    T.Rect(name .. "NewBack", row, T.SELECT, DL_BACKGROUND, 2):SetAnchorFill(row)
    local room = W.windowW - 2 * PAD - 14
    local function Button(id, text, onClick, tip, kind)
        local button = T.Button(name .. id, row, GetString(text), onClick, tip, kind)
        button:SetWidth(400)   -- its text at full size
        button:SetWidth(zo_max(110, zo_ceil(T.TextWidth(button:GetLabelControl(), GetString(text))) + 26))
        room = room - button:GetWidth() - 12
        return button
    end
    -- Wide enough for both of its words
    row.go = Button("NewGo", SI_LIBFURY_START_HERE, function() W.opts.start() end,
        W.opts.startTip or GetString(SI_LIBFURY_WHAT_EACH_FEATURE_DOES_IN_PLAIN), "main")
    row.go:SetAnchor(RIGHT, row, RIGHT, -12, 0)
    row.know = Button("NewKnow", SI_LIBFURY_NEW_KNOW, T.GuideDone, GetString(SI_LIBFURY_NEW_KNOW_TIP))
    row.know:SetAnchor(RIGHT, row.go, LEFT, -12, 0)
    row.title = NewLine(W, row, T.FONT_SECTION, T.TEXT, room - 14, 6)
    row.text = NewLine(W, row, T.FONT_BODY, T.SUB, room - 14, 34)
    return row
end

local function FillNewRow(row, open)
    local on = open.step > 1
    row.title:SetText(on and string.format(GetString(SI_LIBFURY_NEW_STOPPED), open.step, open.steps)
        or GetString(SI_LIBFURY_NEW_HERE))
    row.text:SetText(on and string.format(GetString(SI_LIBFURY_NEW_NEXT), open.title) or GetString(SI_LIBFURY_NEW_HERE_TEXT))
    row.go:SetText(GetString(on and SI_LIBFURY_NEW_CONTINUE or SI_LIBFURY_START_HERE))
end

-- What everything under the title bar hangs on. It starts lower while a new player has the row above it.
local function AddFrame(W, top)
    local T, win = W.T, W.win
    local frame, row = WINDOW_MANAGER:CreateControl(W.name .. "Frame", win, CT_CONTROL), nil
    T.OnGuide(function()
        local open = type(W.opts.start) == "function" and T.OpenGuide() or nil
        if open then
            row = row or MakeNewRow(W, top)
            FillNewRow(row, open)
        end
        if row then row:SetHidden(open == nil) end
        frame:ClearAnchors()
        frame:SetAnchor(TOPLEFT, win, TOPLEFT, 0, open and NEW_H + NEW_GAP or 0)
        frame:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 0, 0)
    end)
    return frame
end

S.GoTo, S.BuildWalk, S.AddFrame = GoTo, BuildWalk, AddFrame
