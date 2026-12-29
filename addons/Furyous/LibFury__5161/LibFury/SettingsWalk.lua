-- The settings window, part 5: the same pages as a first-time walkthrough, one step at a time, with Back, Next
-- and Skip.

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
    if W.opts.dots then PaintDots(W) end
    W.stepLabel:SetText(string.format(GetString(SI_LIBFURY_STEP_OF), index, #sw.entries))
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
    T.CloseTip(close)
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
    local function Skip()
        if opts.dots then GoTo(W, #sw.entries) else Finish(W) end
    end
    W.skip = T.Button(name .. "Skip", win, GetString(SI_LIBFURY_SKIP), Skip,
        GetString(opts.dots and SI_LIBFURY_SH_SKIP_TIP or SI_LIBFURY_CLOSES_THIS_GUIDE_WHAT_YOU_PICKED))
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

S.GoTo, S.BuildWalk = GoTo, BuildWalk
