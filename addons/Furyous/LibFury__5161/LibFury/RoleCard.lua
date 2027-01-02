-- The drawn Qualification Card of the role toolsets: one window, made for a screenshot. Tank, Healer and DPS Toolset
-- share how it is drawn and its buttons; a toolset says what its card shows (o.drawn, listed in docs/CODE-NOTES.md
-- on GitHub) and owns its page 2.

local L = LibFury
local RoleTest, RoleBox = L.RoleTest, L.RoleBox
local TIERS = RoleTest.TIERS
local KEEP_CARDS, KEEP_MAX = RoleTest.KEEP_NEWEST, RoleTest.KEEP_MARKED

local ART = "LibFury/Art/"
local CW, CH = 780, 1050
local ROWS = 8           -- rows shown (2 columns x 4)
local STRONG, FAIR = 0.8, 0.5   -- a row without its own level: bright from here, plain from here, dim under it
-- Where each part of the card starts, top to bottom.
local TILE_Y, TILE_W, TILE_H, GAP = 430, 204, 112, 18
local TILES_X = (CW - 3 * TILE_W - 2 * GAP) / 2
local EFF_Y, COL_W, ROW_H = TILE_Y + TILE_H + 22, (CW - 128 - 30) / 2, 44
local LADDER_Y, LADDER_H = EFF_Y + 34 + 4 * ROW_H + 44, 58
local FOOT_Y = LADDER_Y + LADDER_H + 58

-- Small helpers for building the window
local function Label(c, key, font, color, align)
    local label = WINDOW_MANAGER:CreateControl(c.name .. key, c.win, CT_LABEL)
    label:SetFont(c.T.Font(font))
    label:SetColor(color:UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

local function Tex(c, key, file, w, h)
    local t = WINDOW_MANAGER:CreateControl(c.name .. key, c.win, CT_TEXTURE)
    t:SetTexture(ART .. file)
    t:SetDimensions(w, h)
    t:SetDrawLayer(DL_CONTROLS)
    return t
end

-- A thin outline: four lines of `color` around (x, y, w, h). Returns the four, to show and hide them.
local function Outline(c, key, x, y, w, h, color, alpha, size)
    local thick = size or 1
    local red, green, blue = color:UnpackRGB()
    local lines = {}
    local function Side(left, top, width, height)
        local line = WINDOW_MANAGER:CreateControl(c.name .. key .. (#lines + 1), c.win, CT_TEXTURE)
        line:SetDrawLayer(DL_BACKGROUND)
        line:SetDrawLevel(3)
        line:SetColor(red, green, blue, alpha or 1)
        line:SetDimensions(width, height)
        line:SetAnchor(TOPLEFT, c.win, TOPLEFT, left, top)
        lines[#lines + 1] = line
    end
    Side(x, y, w, thick)
    Side(x, y + h - thick, w, thick)
    Side(x, y, thick, h)
    Side(x + w - thick, y, thick, h)
    return lines
end

local function ShowLines(lines, on)
    for _, line in ipairs(lines) do line:SetHidden(not on) end
end

local function Fill(c, key, x, y, w, h, color, alpha)
    local t = c.T.Rect(c.name .. key, c.win, color, DL_BACKGROUND, 2)
    t:SetAlpha(alpha or 1)
    t:SetDimensions(w, h)
    t:SetAnchor(TOPLEFT, c.win, TOPLEFT, x, y)
    return t
end

local function Hide(win) SCENE_MANAGER:HideTopLevel(win) end

local function Tip(id)
    if id then return GetString(id) end
end

-- The card is a window without a frame or title.
local function CardFrame(name)
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(CW, CH)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    return win
end

-- A soft gold glow behind the crest, then the gold double frame and its corners.
local function DrawFrame(c)
    local win, gold = c.win, c.gold
    local glow = Tex(c, "Glow", "CardGlow.dds", 620, 330)
    glow:SetDrawLayer(DL_BACKGROUND)
    glow:SetDrawLevel(2)
    glow:SetAnchor(TOP, win, TOP, 0, 36)
    Outline(c, "FrameA", 22, 22, CW - 44, CH - 44, gold, 0.55)
    Outline(c, "FrameB", 29, 29, CW - 58, CH - 58, gold, 0.22)
    local flips = { { TOPLEFT, 0, 1, 0, 1 }, { TOPRIGHT, 1, 0, 0, 1 }, { BOTTOMLEFT, 0, 1, 1, 0 }, { BOTTOMRIGHT, 1, 0, 1, 0 } }
    for i, f in ipairs(flips) do
        local corner = Tex(c, "Corner" .. i, "CardCorner.dds", 72, 72)
        corner:SetTextureCoords(f[2], f[3], f[4], f[5])
        local x = (f[1] == TOPLEFT or f[1] == BOTTOMLEFT) and 16 or -16
        local y = (f[1] == TOPLEFT or f[1] == TOPRIGHT) and 16 or -16
        corner:SetAnchor(f[1], win, f[1], x, y)
    end
end

-- The close button, the name and number, the two pages, My cards and Keep this card.
local function DrawButtons(c, Q, o)
    local win, T, tips = c.win, c.T, o.drawn.tips or {}
    local close = WINDOW_MANAGER:CreateControlFromVirtual(c.name .. "Close", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -40, 40)
    close:SetHandler("OnClicked", function() Hide(win) end)
    T.CloseTip(close)

    c.brand = Label(c, "Brand", L.FONT_15, T.SUB)
    c.brand:SetText(o.drawn.brand)
    c.number = Label(c, "Number", L.FONT_15, T.SUB, TEXT_ALIGN_RIGHT)
    c.number:SetAnchor(TOPRIGHT, win, TOPRIGHT, -80, 50)
    c.brand:SetAnchor(TOPRIGHT, c.number, BOTTOMRIGHT, 0, 2)
    c.tab1 = T.Button(c.name .. "Tab1", win, GetString(SI_LIBFURY_CARD_PAGE_1), function() end, Tip(tips.page1))
    c.tab1:SetDimensions(90, 28)
    c.tab1:SetAnchor(TOPLEFT, win, TOPLEFT, 96, 42)
    c.tab1:SetEnabled(false)
    c.tab2 = T.Button(c.name .. "Tab2", win, GetString(SI_LIBFURY_CARD_PAGE_2), function() Q.ShowPage(2) end, Tip(tips.page2))
    c.tab2:SetDimensions(90, 28)
    c.tab2:SetAnchor(LEFT, c.tab1, RIGHT, 6, 0)
    c.list = T.Button(c.name .. "List", win, GetString(SI_LIBFURY_MY_CARDS), function() Q.ShowList() end,
        GetString(tips.list or SI_LIBFURY_MY_CARDS_TIP))
    c.list:SetDimensions(186, 28)
    c.list:SetAnchor(TOPLEFT, c.tab1, BOTTOMLEFT, 0, 6)
    c.keep = T.Button(c.name .. "Keep", win, GetString(SI_LIBFURY_CARD_KEEP_THIS), function() c.PressKeep() end)
    c.keep:SetDimensions(186, 28)
    c.keep:SetAnchor(TOPLEFT, c.list, BOTTOMLEFT, 0, 6)
    T.Tip(c.keep, function()
        if c.card and c.card[o.kept] then return GetString(SI_LIBFURY_CARD_KEPT_TIP) end
        if Q.KeptCount() >= KEEP_MAX then
            return string.format(GetString(SI_LIBFURY_CARD_KEEP_FULL_TIP), KEEP_MAX)
        end
        return string.format(GetString(SI_LIBFURY_CARD_KEEP_HOW_TIP), KEEP_MAX, KEEP_CARDS)
    end)
end

-- Crest with the level's diamonds on the shield, the level, who and where.
local function DrawHead(c, o)
    local win, T, gold = c.win, c.T, c.gold
    c.crest = Tex(c, "Crest", "CardCrest.dds", 190, 190)
    c.crest:SetAnchor(TOP, win, TOP, 0, 62)
    c.pips = {}
    for i = 1, 3 do
        local pip = Tex(c, "Pip" .. i, "CardPip.dds", 26, 26)
        pip:SetDrawLevel(2)
        c.pips[i] = pip
    end
    c.kind = Label(c, "Kind", L.FONT_22_THICK, T.SUB, TEXT_ALIGN_CENTER)
    c.kind:SetDimensions(CW - 120, 28)
    c.kind:SetAnchor(TOP, c.crest, BOTTOM, 0, 0)
    c.kind:SetText(GetString(o.texts.title))
    c.tier = Label(c, "Tier", "$(ANTIQUE_FONT)|60|soft-shadow-thick", gold, TEXT_ALIGN_CENTER)
    -- Sized by its text (a fixed width cut "ADVANCED" short).
    c.tier:SetAnchor(TOP, c.kind, BOTTOM, 0, 0)
    for i, side in ipairs({ -1, 1 }) do
        local rule = WINDOW_MANAGER:CreateControl(c.name .. "Rule" .. i, win, CT_TEXTURE)
        rule:SetDrawLayer(DL_CONTROLS)
        rule:SetDimensions(110, 2)
        if side < 0 then
            rule:SetAnchor(RIGHT, c.tier, LEFT, -6, 4)
            T.Corners(rule, gold, 0, 1, 0, 1)
        else
            rule:SetAnchor(LEFT, c.tier, RIGHT, 6, 4)
            T.Corners(rule, gold, 1, 0, 1, 0)
        end
    end
    c.who = Label(c, "Who", L.FONT_24_THICK, T.TEXT, TEXT_ALIGN_CENTER)
    c.who:SetDimensions(CW - 120, 30)
    c.who:SetAnchor(TOP, c.tier, BOTTOM, 0, 2)
    c.where = Label(c, "Where", L.FONT_16, T.SUB, TEXT_ALIGN_CENTER)
    c.where:SetDimensions(CW - 120, 22)
    c.where:SetAnchor(TOP, c.who, BOTTOM, 0, 2)
end

-- Three framed numbers.
local function DrawTiles(c)
    local win, T, gold = c.win, c.T, c.gold
    c.tiles = {}
    for i = 1, 3 do
        local x = TILES_X + (i - 1) * (TILE_W + GAP)
        Fill(c, "TileBg" .. i, x, TILE_Y, TILE_W, TILE_H, T.SELECT, 0.55)
        Outline(c, "TileEdge" .. i, x, TILE_Y, TILE_W, TILE_H, gold, 0.45)
        local head = Label(c, "TileHead" .. i, L.FONT_15_THICK, gold, TEXT_ALIGN_CENTER)
        head:SetDimensions(TILE_W, 20)
        head:SetAnchor(TOPLEFT, win, TOPLEFT, x, TILE_Y + 8)
        local value = Label(c, "TileValue" .. i, "$(ANTIQUE_FONT)|42|soft-shadow-thick", T.TEXT, TEXT_ALIGN_CENTER)
        value:SetDimensions(TILE_W, 50)
        value:SetAnchor(TOPLEFT, win, TOPLEFT, x, TILE_Y + 28)
        local note = Label(c, "TileNote" .. i, L.FONT_15, T.SUB, TEXT_ALIGN_CENTER)
        note:SetDimensions(TILE_W, 20)
        note:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        note:SetAnchor(TOPLEFT, win, TOPLEFT, x, TILE_Y + 82)
        c.tiles[i] = { head = head, value = value, note = note }
    end
end

-- The rows: two columns, icon, name, value, bar.
local function DrawRows(c)
    local win, T = c.win, c.T
    c.effHead = Label(c, "EffHead", T.FONT_HEADER, T.BLUE)
    c.effHead:SetAnchor(TOPLEFT, win, TOPLEFT, 64, EFF_Y)
    local effLine = WINDOW_MANAGER:CreateControl(c.name .. "EffLine", win, CT_TEXTURE)
    effLine:SetDrawLayer(DL_CONTROLS)
    effLine:SetDimensions(200, 1)
    effLine:SetAnchor(LEFT, c.effHead, RIGHT, 12, 2)
    T.FadeRight(effLine, T.BLUE, 0.5)
    c.rows = {}
    for i = 1, ROWS do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 64 + col * (COL_W + 30), EFF_Y + 34 + row * ROW_H
        local key = "Eff" .. i
        local icon = WINDOW_MANAGER:CreateControl(c.name .. key .. "Icon", win, CT_TEXTURE)
        icon:SetDrawLayer(DL_CONTROLS)
        icon:SetDimensions(34, 34)
        icon:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)
        local edge = Outline(c, key .. "IconEdge", x - 1, y - 1, 36, 36, c.goldDark, 1)
        local name = Label(c, key .. "Name", L.FONT_17, T.TEXT)
        name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        name:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y)
        local value = Label(c, key .. "Pct", L.FONT_17_THICK, T.TEXT, TEXT_ALIGN_RIGHT)
        value:SetAnchor(TOPRIGHT, win, TOPLEFT, x + COL_W, y)
        local track = Fill(c, key .. "Track", x + 44, y + 26, COL_W - 44, 5, T.HOVER, 1)
        local bar = WINDOW_MANAGER:CreateControl(c.name .. key .. "Bar", win, CT_TEXTURE)
        bar:SetDrawLayer(DL_CONTROLS)
        bar:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y + 26)
        T.Corners(bar, T.ESO and T.SUB or T.VIOLET, 0.8, 1, 0.8, 1)   -- ESO accent is white
        c.rows[i] = { icon = icon, name = name, value = value, track = track, bar = bar, width = COL_W - 44, edge = edge }
    end
    c.effNote = Label(c, "EffNote", L.FONT_14, T.MUTED)
    c.effNote:SetDimensions(CW - 128, 40)
    c.effNote:SetAnchor(TOPLEFT, win, TOPLEFT, 64, EFF_Y + 34 + 4 * ROW_H)
end

-- The ladder of the three levels.
local function DrawLadder(c)
    local win, T, gold = c.win, c.T, c.gold
    c.ladder = {}
    for i = 1, 3 do
        local x = TILES_X + (i - 1) * (TILE_W + GAP)
        local bg = Fill(c, "LadderBg" .. i, x, LADDER_Y, TILE_W, LADDER_H, gold, 0.08)
        local pips = {}
        for p = 1, i do
            local pip = Tex(c, "LadderPip" .. i .. p, "CardPip.dds", 18, 18)
            pip:SetAnchor(TOP, win, TOPLEFT, x + TILE_W / 2 + (p - (i + 1) / 2) * 22, LADDER_Y + 8)
            pips[p] = pip
        end
        local text = Label(c, "LadderText" .. i, L.FONT_16, T.MUTED, TEXT_ALIGN_CENTER)
        text:SetDimensions(TILE_W, 22)
        text:SetAnchor(TOPLEFT, win, TOPLEFT, x, LADDER_Y + 30)
        -- Two outlines: faint for the others, gold for this card's level.
        local faint = Outline(c, "LadderFaint" .. i, x, LADDER_Y, TILE_W, LADDER_H, T.MUTED, 0.35)
        local gold = Outline(c, "LadderGold" .. i, x, LADDER_Y, TILE_W, LADDER_H, gold, 1, 2)
        c.ladder[i] = { bg = bg, pips = pips, text = text, faint = faint, gold = gold }
    end
end

-- The foot of the card: what is missing for the next level, the code and the buttons.
local function DrawFoot(c, Q, o)
    local win, T, tips = c.win, c.T, o.drawn.tips or {}
    c.why = Label(c, "Why", L.FONT_16, T.WARN, TEXT_ALIGN_CENTER)
    c.why:SetDimensions(CW - 128, 0)
    c.why:SetAnchor(TOP, win, TOP, 0, LADDER_Y + LADDER_H + 8)

    c.seal = Tex(c, "Seal", "CardSeal.dds", 64, 64)
    c.seal:SetAnchor(TOPLEFT, win, TOPLEFT, 60, FOOT_Y + 4)
    local verifyHead = Label(c, "VerifyHead", L.FONT_14, T.MUTED)
    verifyHead:SetAnchor(TOPLEFT, c.seal, TOPRIGHT, 14, 0)
    verifyHead:SetText(string.format(GetString(SI_LIBFURY_CARD_VERIFY_HOW), o.command .. " verify"))
    c.code = Label(c, "Code", L.FONT_22_THICK, T.SUB)
    c.code:SetAnchor(TOPLEFT, verifyHead, BOTTOMLEFT, 0, 2)
    c.checks = Label(c, "Checks", L.FONT_14, T.SUB)
    c.checks:SetDimensions(430, 0)
    c.checks:SetAnchor(TOPLEFT, c.code, BOTTOMLEFT, 0, 2)
    c.copy = T.Button(c.name .. "Copy", win, GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), function()
        if o.drawn.copy then o.drawn.copy(c.card) else Q.CopyCard(c.card) end
    end, GetString(tips.copy or SI_LIBFURY_CARD_COPY_TIP), "main")
    c.copy:SetDimensions(170, 30)
    c.copy:SetAnchor(TOPRIGHT, win, TOPRIGHT, -60, FOOT_Y)
    c.done = T.Button(c.name .. "Done", win, GetString(SI_DIALOG_CLOSE), function() Hide(win) end, Tip(tips.close))
    c.done:SetDimensions(130, 30)
    c.done:SetAnchor(TOP, c.copy, BOTTOM, 0, 6)
end

local function Build(Q, A, o)
    local T, name = A.Theme, o.name .. "Drawn"
    local c = { T = T, name = name, win = CardFrame(name), gold = ZO_ColorDef:New("E8C66A"), goldDark = ZO_ColorDef:New("8A7232") }
    T.SoftBack(c.win)
    T.KeepOnTop(c.win)
    T.FadeIn(c.win)
    DrawFrame(c)
    DrawButtons(c, Q, o)
    DrawHead(c, o)
    DrawTiles(c)
    DrawRows(c)
    DrawLadder(c)
    DrawFoot(c, Q, o)
    return c
end

local function Pct(share) return string.format("%d%%", math.floor(share * 100 + 0.5)) end

-- One row: { name, icon, share (0 to 1: the bar, and the value when there is no text), text, level (2 bright,
-- 1 plain, 0 dim; from the share when left out) }, or nil for an empty place.
local function FillRow(c, row, e, valueWidth)
    local on = e ~= nil
    local bar = on and e.share ~= nil
    row.icon:SetHidden(not on or e.icon == nil)
    ShowLines(row.edge, on and e.icon ~= nil)
    row.name:SetHidden(not on)
    row.value:SetHidden(not on)
    row.track:SetHidden(not bar)
    row.bar:SetHidden(not bar or e.share <= 0)
    if not on then return end
    local T = c.T
    if e.icon then row.icon:SetTexture(e.icon) end
    row.name:SetDimensions(row.width - valueWidth, 22)
    row.value:SetDimensions(valueWidth, 22)
    row.name:SetText(e.name)
    row.value:SetText(e.text or Pct(e.share))
    local level = e.level or (e.share >= STRONG and 2 or e.share >= FAIR and 1 or 0)
    local color = level == 2 and T.TEXT or (level == 1 and T.SUB or T.MUTED)
    row.name:SetColor(color:UnpackRGBA())
    row.value:SetColor(color:UnpackRGBA())
    if bar then row.bar:SetDimensions(math.max(1, row.width * math.min(e.share, 1)), 5) end
end

local function FillLadder(c, tier)
    local T = c.T
    for i = 1, 3 do
        local l = c.ladder[i]
        local this, earned = i == tier, i <= tier
        ShowLines(l.gold, this)
        ShowLines(l.faint, not this)
        l.bg:SetAlpha(this and 0.10 or 0.03)
        l.text:SetText(string.format(GetString(this and SI_LIBFURY_CARD_TIER_THIS
            or (earned and SI_LIBFURY_CARD_TIER_EARNED or SI_LIBFURY_CARD_TIER_NOT_EARNED)), TIERS[i]))
        l.text:SetColor((this and c.gold or (earned and T.SUB or T.MUTED)):UnpackRGBA())
        for _, pip in ipairs(l.pips) do pip:SetAlpha(earned and 1 or 0.3) end
    end
end

-- The checks every card of this test passed, in one line.
local function ChecksText(o)
    local out = {}
    for _, check in ipairs(o.checks or {}) do out[#out + 1] = GetString(check.yes) end
    return table.concat(out, "  ·  ")
end

-- Writes a card into the window. s = o.drawn.spec(card): what this toolset's card shows.
local function FillCard(c, A, o, card, s)
    local T = c.T
    c.number:SetText(string.format(GetString(SI_LIBFURY_CARD_NO_V), card.number, card.version or A.version or ""))
    for i = 1, 3 do
        local pip = c.pips[i]
        pip:SetHidden(i > card.tier)
        pip:ClearAnchors()
        pip:SetAnchor(CENTER, c.crest, CENTER, (i - (card.tier + 1) / 2) * 30, -8)
    end
    c.tier:SetText(zo_strupper(TIERS[card.tier]))
    local who = T.Account(card.account)
    if card.character and card.character ~= "" then who = who .. "  ·  " .. card.character end
    c.who:SetText(who)
    c.where:SetText(s.where or "")
    for i, tile in ipairs(c.tiles) do
        local t = s.tiles[i] or {}
        tile.head:SetText(t[1] or "")
        tile.value:SetText(t[2] or "")
        tile.note:SetText(t[3] or "")
    end
    c.effHead:SetText(s.rowsHead or "")
    for i, row in ipairs(c.rows) do FillRow(c, row, s.rows[i], s.valueWidth or 56) end
    c.effNote:SetText(s.rowsNote or "")
    FillLadder(c, card.tier)
    c.why:SetText(s.why or "")
    c.code:SetText(card.code)
    c.checks:SetText(s.checks or ChecksText(o))
end

-- Page 2 of a toolset without its own: the card as lines (o.fill), in the window RoleTest.lua builds.
local function LinesPage(ShowAsLines, LinesWindow)
    return {
        has = function() return ShowAsLines ~= nil end,
        show = function(_, index)
            ShowAsLines(index)
            return true
        end,
        hide = function()
            local win = LinesWindow and LinesWindow()
            if win and not win:IsHidden() then Hide(win) end
        end,
    }
end

-- Gives the test its drawn card: Q.ShowCard(index), Q.ShowLastCard(), Q.CardWindow() and Q.ShowPage(1 or 2).
function RoleTest.AddDrawn(Q, A, o)
    local c
    local asLines = LinesPage(Q.ShowCard, Q.CardWindow)
    -- The toolset's own page 2 may be set after the test is made: read it when it is needed.
    local function Page2() return o.drawn.page2 or asLines end

    local function RefreshKeep()
        local card, n = c.card, Q.KeptCount()
        if card[o.kept] then
            c.keep:SetText(string.format(GetString(SI_LIBFURY_CARD_KEPT_OF), n, KEEP_MAX))
            c.keep:SetEnabled(true)
        else
            c.keep:SetText(GetString(SI_LIBFURY_CARD_KEEP_THIS))
            c.keep:SetEnabled(n < KEEP_MAX)
        end
    end

    local function Show(index)
        local card = Q.Cards()[index]
        if not card then return A.Msg(GetString(o.texts.noCards)) end
        c = c or Build(Q, A, o)
        -- Letting a card go trims at the next pass, not now (it may be the card on screen).
        c.PressKeep = c.PressKeep or function()
            if not c.card then return end
            Q.ToggleKept(c.card)
            RefreshKeep()
            Q.FillList()
        end
        c.card, c.index = card, index
        FillCard(c, A, o, card, o.drawn.spec(card))
        c.tab2:SetEnabled(Page2().has(card))
        RefreshKeep()
        Page2().hide()
        RoleBox.Show(A.Theme, c.win)
    end

    function Q.ShowCard(index) Show(index or 1) end
    function Q.ShowLastCard() Show(1) end
    function Q.CardWindow() return c and c.win end

    -- Turn the page. The new page opens where the old one was, when the toolset's page 2 says where it is.
    function Q.ShowPage(page)
        if not c or not c.card then return end
        if page == 2 then
            local x, y = c.win:GetCenter()
            if Page2().show(c.card, c.index, x, y) then Hide(c.win) end
            return
        end
        local x, y
        if Page2().center then x, y = Page2().center() end
        Show(c.index)
        if x then
            c.win:ClearAnchors()
            c.win:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
        end
    end
end
