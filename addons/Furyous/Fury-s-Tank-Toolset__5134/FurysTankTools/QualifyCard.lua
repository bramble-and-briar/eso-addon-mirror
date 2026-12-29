-- Fury's Tank Toolset - the Qualification Card's window, page 1 (page 2 is QualifyStats.lua): how it is drawn, how a card
-- fills it, the Keep button and turning the page.

local TT = FurysTankTools
local RoleTest, RoleBox = LibFury.RoleTest, LibFury.RoleBox
local TIERS = RoleTest.TIERS
local KEEP_CARDS, KEEP_MAX = RoleTest.KEEP_NEWEST, RoleTest.KEEP_MARKED
local T = TT.Theme
local Clock = LibFury.Clock
local Q = TT.Qualify
local I = TT.qualifyInner
local NAME, ADV_N, ADV_PCT, EXP_N, EXP_PCT, TauntText = I.NAME, I.ADV_N, I.ADV_PCT, I.EXP_N, I.EXP_PCT, I.TauntText

local ART = "FurysTankTools/Art/"

-- Small helpers for building windows
local function Label(name, parent, font, color, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(TT.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

local function Tex(name, parent, file, w, h)
    local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(ART .. file)
    t:SetDimensions(w, h)
    t:SetDrawLayer(DL_CONTROLS)
    return t
end

-- A thin outline: four lines of `color` around (x, y, w, h) inside `parent`.
local function Outline(name, parent, x, y, w, h, color, alpha, size)
    size = size or 1
    local r, g, b = color:UnpackRGB()
    local sides = {
        { x, y, w, size }, { x, y + h - size, w, size }, { x, y, size, h }, { x + w - size, y, size, h },
    }
    local lines = {}
    for i, s in ipairs(sides) do
        local line = WINDOW_MANAGER:CreateControl(name .. i, parent, CT_TEXTURE)
        line:SetDrawLayer(DL_BACKGROUND)
        line:SetDrawLevel(3)
        line:SetColor(r, g, b, alpha or 1)
        line:SetDimensions(s[3], s[4])
        line:SetAnchor(TOPLEFT, parent, TOPLEFT, s[1], s[2])
        lines[i] = line
    end
    return lines
end

local function ShowLines(lines, on)
    for _, line in ipairs(lines) do line:SetHidden(not on) end
end

local function Fill(name, parent, x, y, w, h, color, alpha)
    local t = T.Rect(name, parent, color, DL_BACKGROUND, 2)
    t:SetAlpha(alpha or 1)
    t:SetDimensions(w, h)
    t:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    return t
end

-- The card is a window without a frame or title: it is made for a screenshot.
local function CardFrame(name, w, h)
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(w, h)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    return win
end

local function Hide(win) SCENE_MANAGER:HideTopLevel(win) end

-- The card window
local cardWin
function Q.CardWindow() return cardWin and cardWin.win end
local PressKeep, RefreshKeep, ShowCard
local CW, CH = 780, 1050
local ROWS = 8           -- effect rows shown (2 columns x 4)
-- Where each part of the card starts, top to bottom.
local TILE_Y, TILE_W, TILE_H, GAP = 430, 204, 112, 18
local TILES_X = (CW - 3 * TILE_W - 2 * GAP) / 2
local EFF_Y, COL_W, ROW_H = TILE_Y + TILE_H + 22, (CW - 128 - 30) / 2, 44
local LADDER_Y, LADDER_H = EFF_Y + 34 + 4 * ROW_H + 44, 58
local FOOT_Y = LADDER_Y + LADDER_H + 58

-- A soft gold glow behind the crest (our own art, the drawn fade showed as a solid block), then its frame.
local function DrawCardFrame(c)
    local win, G = c.win, c.G
    local glow = Tex(NAME .. "CardGlow", win, "QualifyGlow.dds", 620, 330)
    glow:SetDrawLayer(DL_BACKGROUND)
    glow:SetDrawLevel(2)
    glow:SetAnchor(TOP, win, TOP, 0, 36)

    -- The gold double frame and its corners.
    Outline(NAME .. "CardFrameA", win, 22, 22, CW - 44, CH - 44, G, 0.55)
    Outline(NAME .. "CardFrameB", win, 29, 29, CW - 58, CH - 58, G, 0.22)
    local flips = { { TOPLEFT, 0, 1, 0, 1 }, { TOPRIGHT, 1, 0, 0, 1 }, { BOTTOMLEFT, 0, 1, 1, 0 }, { BOTTOMRIGHT, 1, 0, 1, 0 } }
    for i, f in ipairs(flips) do
        local corner = Tex(NAME .. "CardCorner" .. i, win, "QualifyCorner.dds", 72, 72)
        corner:SetTextureCoords(f[2], f[3], f[4], f[5])
        local x = (f[1] == TOPLEFT or f[1] == BOTTOMLEFT) and 16 or -16
        local y = (f[1] == TOPLEFT or f[1] == TOPRIGHT) and 16 or -16
        corner:SetAnchor(f[1], win, f[1], x, y)
    end
end

-- The close button, the name and number, the two pages, My cards and Keep this card.
local function DrawCardButtons(c)
    local win = c.win
    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "CardClose", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -40, 40)
    close:SetHandler("OnClicked", function() Hide(win) end)
    T.CloseTip(close)

    local small = LibFury.FONT_15
    c.brand = Label(NAME .. "CardBrand", win, small, T.SUB)
    c.brand:SetText("FURY'S TANK TOOLSET")
    c.number = Label(NAME .. "CardNumber", win, small, T.SUB, TEXT_ALIGN_RIGHT)
    c.number:SetAnchor(TOPRIGHT, win, TOPRIGHT, -80, 50)
    c.brand:SetAnchor(TOPRIGHT, c.number, BOTTOMRIGHT, 0, 2)
    -- Two pages, the card and the tank stats (QualifyStats.lua)
    c.tab1 = T.Button(NAME .. "CardTab1", win, GetString(SI_FURYSTANKTOOLS_N1_CARD), function() end,
        GetString(SI_FURYSTANKTOOLS_PAGE_1_THE_QUALIFICATION_CARD_THIS))
    c.tab1:SetDimensions(90, 28)
    c.tab1:SetAnchor(TOPLEFT, win, TOPLEFT, 96, 42)
    c.tab1:SetEnabled(false)
    c.tab2 = T.Button(NAME .. "CardTab2", win, GetString(SI_FURYSTANKTOOLS_N2_STATS), function() Q.ShowPage(2) end,
        GetString(SI_FURYSTANKTOOLS_PAGE_2_YOUR_TANK_STATS_FROM))
    c.tab2:SetDimensions(90, 28)
    c.tab2:SetAnchor(LEFT, c.tab1, RIGHT, 6, 0)
    -- Keep your best cards, and open any of them.
    c.list = T.Button(NAME .. "CardList", win, GetString(SI_LIBFURY_MY_CARDS), function() Q.ShowList() end,
        GetString(SI_FURYSTANKTOOLS_THE_LIST_OF_YOUR_QUALIFICATION_CARDS))
    c.list:SetDimensions(186, 28)
    c.list:SetAnchor(TOPLEFT, c.tab1, BOTTOMLEFT, 0, 6)
    c.keep = T.Button(NAME .. "CardKeep", win, GetString(SI_FURYSTANKTOOLS_KEEP_THIS_CARD), function() PressKeep(c.card) end)
    c.keep:SetDimensions(186, 28)
    c.keep:SetAnchor(TOPLEFT, c.list, BOTTOMLEFT, 0, 6)
    T.Tip(c.keep, function()
        local card = c.card
        if card and card.keep then return GetString(SI_FURYSTANKTOOLS_KEPT_NEW_PASSES_NEVER_PUSH_THIS) end
        if Q.KeptCount() >= KEEP_MAX then
            return string.format(GetString(SI_FURYSTANKTOOLS_YOU_KEEP_CARDS_ALREADY_THE_MOST), KEEP_MAX)
        end
        return string.format(GetString(SI_FURYSTANKTOOLS_KEEPS_THIS_CARD_NEW_PASSES_NEVER), KEEP_MAX, KEEP_CARDS)
    end)
end

-- Crest with the tier's diamonds on the shield, the tier, who and where.
local function DrawCardHead(c)
    local win, G = c.win, c.G
    c.crest = Tex(NAME .. "CardCrest", win, "QualifyCrest.dds", 190, 190)
    c.crest:SetAnchor(TOP, win, TOP, 0, 62)
    c.pips = {}
    for i = 1, 3 do
        local pip = Tex(NAME .. "CardPip" .. i, win, "QualifyPip.dds", 26, 26)
        pip:SetDrawLevel(2)
        c.pips[i] = pip
    end
    c.kind = Label(NAME .. "CardKind", win, LibFury.FONT_22_THICK, T.SUB, TEXT_ALIGN_CENTER)
    c.kind:SetDimensions(CW - 120, 28)
    c.kind:SetAnchor(TOP, c.crest, BOTTOM, 0, 0)
    c.kind:SetText(GetString(SI_FURYSTANKTOOLS_QUALIFICATION_CARD))
    c.tier = Label(NAME .. "CardTier", win, "$(ANTIQUE_FONT)|60|soft-shadow-thick", G, TEXT_ALIGN_CENTER)
    -- Sized by its text (a fixed width cut "ADVANCED" short).
    c.tier:SetAnchor(TOP, c.kind, BOTTOM, 0, 0)
    for i, side in ipairs({ -1, 1 }) do
        local rule = WINDOW_MANAGER:CreateControl(NAME .. "CardRule" .. i, win, CT_TEXTURE)
        rule:SetDrawLayer(DL_CONTROLS)
        rule:SetDimensions(110, 2)
        if side < 0 then
            rule:SetAnchor(RIGHT, c.tier, LEFT, -6, 4)
            T.Corners(rule, G, 0, 1, 0, 1)
        else
            rule:SetAnchor(LEFT, c.tier, RIGHT, 6, 4)
            T.Corners(rule, G, 1, 0, 1, 0)
        end
    end
    c.who = Label(NAME .. "CardWho", win, LibFury.FONT_24_THICK, T.TEXT, TEXT_ALIGN_CENTER)
    c.who:SetDimensions(CW - 120, 30)
    c.who:SetAnchor(TOP, c.tier, BOTTOM, 0, 2)
    c.where = Label(NAME .. "CardWhere", win, LibFury.FONT_16, T.SUB, TEXT_ALIGN_CENTER)
    c.where:SetDimensions(CW - 120, 22)
    c.where:SetAnchor(TOP, c.who, BOTTOM, 0, 2)
end

-- Three framed numbers.
local function DrawCardTiles(c)
    local win, G = c.win, c.G
    c.tiles = {}
    for i = 1, 3 do
        local x = TILES_X + (i - 1) * (TILE_W + GAP)
        Fill(NAME .. "CardTileBg" .. i, win, x, TILE_Y, TILE_W, TILE_H, T.SELECT, 0.55)
        Outline(NAME .. "CardTileEdge" .. i, win, x, TILE_Y, TILE_W, TILE_H, G, 0.45)
        local head = Label(NAME .. "CardTileHead" .. i, win, LibFury.FONT_15_THICK, G, TEXT_ALIGN_CENTER)
        head:SetDimensions(TILE_W, 20)
        head:SetAnchor(TOPLEFT, win, TOPLEFT, x, TILE_Y + 8)
        local value = Label(NAME .. "CardTileValue" .. i, win, "$(ANTIQUE_FONT)|42|soft-shadow-thick", T.TEXT, TEXT_ALIGN_CENTER)
        value:SetDimensions(TILE_W, 50)
        value:SetAnchor(TOPLEFT, win, TOPLEFT, x, TILE_Y + 28)
        local note = Label(NAME .. "CardTileNote" .. i, win, LibFury.FONT_15, T.SUB, TEXT_ALIGN_CENTER)
        note:SetDimensions(TILE_W, 20)
        note:SetAnchor(TOPLEFT, win, TOPLEFT, x, TILE_Y + 82)
        c.tiles[i] = { head = head, value = value, note = note }
    end
end

-- Your buffs and debuffs: two columns, icon, name, %, bar.
local function DrawCardEffects(c)
    local win = c.win
    c.effHead = Label(NAME .. "CardEffHead", win, T.FONT_HEADER, T.BLUE)
    c.effHead:SetAnchor(TOPLEFT, win, TOPLEFT, 64, EFF_Y)
    local effLine = WINDOW_MANAGER:CreateControl(NAME .. "CardEffLine", win, CT_TEXTURE)
    effLine:SetDrawLayer(DL_CONTROLS)
    effLine:SetDimensions(200, 1)
    effLine:SetAnchor(LEFT, c.effHead, RIGHT, 12, 2)
    T.FadeRight(effLine, T.BLUE, 0.5)
    c.rows = {}
    for i = 1, ROWS do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 64 + col * (COL_W + 30), EFF_Y + 34 + row * ROW_H
        local base = NAME .. "CardEff" .. i
        local icon = WINDOW_MANAGER:CreateControl(base .. "Icon", win, CT_TEXTURE)
        icon:SetDrawLayer(DL_CONTROLS)
        icon:SetDimensions(34, 34)
        icon:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)
        local edge = Outline(base .. "IconEdge", win, x - 1, y - 1, 36, 36, c.GDK, 1)
        local name = Label(base .. "Name", win, LibFury.FONT_17, T.TEXT)
        name:SetDimensions(COL_W - 44 - 56, 22)
        name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        name:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y)
        local pct = Label(base .. "Pct", win, LibFury.FONT_17_THICK, T.TEXT, TEXT_ALIGN_RIGHT)
        pct:SetDimensions(56, 22)
        pct:SetAnchor(TOPLEFT, win, TOPLEFT, x + COL_W - 56, y)
        local track = Fill(base .. "Track", win, x + 44, y + 26, COL_W - 44, 5, T.HOVER, 1)
        local bar = WINDOW_MANAGER:CreateControl(base .. "Bar", win, CT_TEXTURE)
        bar:SetDrawLayer(DL_CONTROLS)
        bar:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y + 26)
        T.Corners(bar, T.ESO and T.SUB or T.VIOLET, 0.8, 1, 0.8, 1)   -- ESO accent is white
        c.rows[i] = { icon = icon, name = name, pct = pct, track = track, bar = bar, width = COL_W - 44, edge = edge }
    end
    c.effNote = Label(NAME .. "CardEffNote", win, LibFury.FONT_14, T.MUTED)
    c.effNote:SetDimensions(CW - 128, 40)
    c.effNote:SetAnchor(TOPLEFT, win, TOPLEFT, 64, EFF_Y + 34 + 4 * ROW_H)
end

-- The tier ladder.
local function DrawCardLadder(c)
    local win, G = c.win, c.G
    c.ladder = {}
    for i = 1, 3 do
        local x = TILES_X + (i - 1) * (TILE_W + GAP)
        local bg = Fill(NAME .. "CardLadderBg" .. i, win, x, LADDER_Y, TILE_W, LADDER_H, G, 0.08)
        local pips = {}
        for p = 1, i do
            local pip = Tex(NAME .. "CardLadderPip" .. i .. p, win, "QualifyPip.dds", 18, 18)
            pip:SetAnchor(TOP, win, TOPLEFT, x + TILE_W / 2 + (p - (i + 1) / 2) * 22, LADDER_Y + 8)
            pips[p] = pip
        end
        local text = Label(NAME .. "CardLadderText" .. i, win, LibFury.FONT_16, T.MUTED, TEXT_ALIGN_CENTER)
        text:SetDimensions(TILE_W, 22)
        text:SetAnchor(TOPLEFT, win, TOPLEFT, x, LADDER_Y + 30)
        -- Two outlines: faint for the others, gold for this card's tier.
        local faint = Outline(NAME .. "CardLadderFaint" .. i, win, x, LADDER_Y, TILE_W, LADDER_H, T.MUTED, 0.35)
        local gold = Outline(NAME .. "CardLadderGold" .. i, win, x, LADDER_Y, TILE_W, LADDER_H, G, 1, 2)
        c.ladder[i] = { bg = bg, pips = pips, text = text, faint = faint, gold = gold }
    end
end

-- The foot of the card: what is missing for the next tier, the code and the buttons.
local function DrawCardFoot(c)
    local win = c.win
    -- Why this card is not the next tier up (nothing on an Expert card).
    c.why = Label(NAME .. "CardWhy", win, LibFury.FONT_16, T.WARN, TEXT_ALIGN_CENTER)
    c.why:SetDimensions(CW - 128, 0)
    c.why:SetAnchor(TOP, win, TOP, 0, LADDER_Y + LADDER_H + 8)

    -- Footer: seal, verify code, and the two buttons stacked on the right.
    c.seal = Tex(NAME .. "CardSeal", win, "QualifySeal.dds", 64, 64)
    c.seal:SetAnchor(TOPLEFT, win, TOPLEFT, 60, FOOT_Y + 4)
    local verifyHead = Label(NAME .. "CardVerifyHead", win, LibFury.FONT_14, T.MUTED)
    verifyHead:SetAnchor(TOPLEFT, c.seal, TOPRIGHT, 14, 0)
    verifyHead:SetText(GetString(SI_FURYSTANKTOOLS_VERIFY_IN_GAME_FTANK_VERIFY_CODE))
    c.code = Label(NAME .. "CardCode", win, LibFury.FONT_22_THICK, T.SUB)
    c.code:SetAnchor(TOPLEFT, verifyHead, BOTTOMLEFT, 0, 2)
    c.checks = Label(NAME .. "CardChecks", win, LibFury.FONT_14, T.SUB)
    c.checks:SetAnchor(TOPLEFT, c.code, BOTTOMLEFT, 0, 2)
    c.copy = T.Button(NAME .. "CardCopy", win, GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), function() Q.CopyDiscord(c.card) end,
        GetString(SI_FURYSTANKTOOLS_OPENS_ONE_DISCORD_POST_THAT_SUMS), "main")
    c.copy:SetDimensions(170, 30)
    c.copy:SetAnchor(TOPRIGHT, win, TOPRIGHT, -60, FOOT_Y)
    c.done = T.Button(NAME .. "CardDone", win, GetString(SI_DIALOG_CLOSE), function() Hide(win) end,
        GetString(SI_FURYSTANKTOOLS_CLOSES_THE_CARD_FTANK_CARD_OPENS))
    c.done:SetDimensions(130, 30)
    c.done:SetAnchor(TOP, c.copy, BOTTOM, 0, 6)
end

local function BuildCard()
    if cardWin then return end
    local win = CardFrame(NAME .. "Card", CW, CH)
    T.SoftBack(win)
    T.KeepOnTop(win)
    T.FadeIn(win)
    local G = ZO_ColorDef:New("E8C66A")
    local c = { win = win, G = G, GDK = ZO_ColorDef:New("8A7232") }
    cardWin = c

    -- A soft gold glow behind the crest (our own art, the drawn fade showed as a solid block).
    DrawCardFrame(c)

    DrawCardButtons(c)

    -- Crest with the tier's diamonds on the shield.
    DrawCardHead(c)

    -- Three framed numbers.
    DrawCardTiles(c)

    -- Your buffs and debuffs: two columns, icon, name, %, bar.
    DrawCardEffects(c)

    -- The tier ladder.
    DrawCardLadder(c)

    DrawCardFoot(c)
end

local function Pct(p)
    return string.format("%d%%", math.floor(p * 100 + 0.5))
end

local function Who(card)
    local account = T.Account(card.account)
    if card.character and card.character ~= "" then return account .. "  ·  " .. card.character end
    return account
end

local function Kept(card)
    local list = {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= ADV_PCT then list[#list + 1] = e end
    end
    return list
end

-- Why a card is not the next tier up: "" on an Expert card.
function Q.WhyNot(card)
    if card.tier >= 3 then return "" end
    local nextTier = card.tier + 1
    local need, pct = (nextTier == 3 and EXP_N or ADV_N), (nextTier == 3 and EXP_PCT or ADV_PCT)
    local have, close = 0, {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= pct then
            have = have + 1
        elseif #close < 3 then
            close[#close + 1] = string.format("%s %s", e.name, Pct(e.pct))
        end
    end
    if #close > 0 then
        return string.format(GetString(SI_FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS_CLOSEST),
            TIERS[nextTier], need, Pct(pct), have, table.concat(close, ", "))
    end
    return string.format(GetString(SI_FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS),
        TIERS[nextTier], need, Pct(pct), have)
end

-- The card's Keep button.
RefreshKeep = function()
    local card, n = cardWin.card, Q.KeptCount()
    if card.keep then
        cardWin.keep:SetText(string.format(GetString(SI_FURYSTANKTOOLS_KEPT_OF), n, KEEP_MAX))
        cardWin.keep:SetEnabled(true)
    else
        cardWin.keep:SetText(GetString(SI_FURYSTANKTOOLS_KEEP_THIS_CARD))
        cardWin.keep:SetEnabled(n < KEEP_MAX)
    end
end

-- The rows of buffs and debuffs, how many you kept up, and the note under them.
local function FillEffects(c, card)
    local kept = Kept(card)
    local ex, adv = 0, 0
    for _, e in ipairs(kept) do
        adv = adv + 1
        if e.pct >= EXP_PCT then ex = ex + 1 end
    end
    c.effHead:SetText(string.format(GetString(SI_FURYSTANKTOOLS_KEPT_UP_BY_YOU_AT_80), ex, adv))
    local shown = card.effects or {}
    local anySet = false
    for i, row in ipairs(c.rows) do
        local e = shown[i]
        local on = e ~= nil
        row.icon:SetHidden(not on)
        row.name:SetHidden(not on)
        row.pct:SetHidden(not on)
        row.track:SetHidden(not on)
        row.bar:SetHidden(not on or e.pct <= 0)
        ShowLines(row.edge, on)
        if on then
            row.icon:SetTexture(e.icon or "")
            row.name:SetText(e.name .. (e.isSet and " *" or ""))
            if e.isSet then anySet = true end
            row.pct:SetText(Pct(e.pct))
            local color = e.pct >= EXP_PCT and T.TEXT or (e.pct >= ADV_PCT and T.SUB or T.MUTED)
            row.name:SetColor(color:UnpackRGBA())
            row.pct:SetColor(color:UnpackRGBA())
            row.bar:SetDimensions(math.max(1, row.width * math.min(e.pct, 1)), 5)
        end
    end
    local note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT)
    if #shown == 0 then
        note = GetString(SI_FURYSTANKTOOLS_NO_BUFFS_OR_DEBUFFS_ONLY_EFFECTS)   -- no effects shown, so no set either
    elseif anySet then
        note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT_A_WORN_SET)
    end
    if card.synergies then   -- cards that counted the synergies you gave say so
        note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_SYN)
        if #shown == 0 then
            note = GetString(SI_FURYSTANKTOOLS_NO_EFFECTS_SYN)
        elseif anySet then
            note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_SYN_WORN_SET)
        end
    end
    c.effNote:SetText(note)
end

local function FillLadder(c, card)
    for i = 1, 3 do
        local l = c.ladder[i]
        local this = i == card.tier
        local earned = i <= card.tier
        ShowLines(l.gold, this)
        ShowLines(l.faint, not this)
        l.bg:SetAlpha(this and 0.10 or 0.03)
        l.text:SetText(string.format(GetString(this and SI_FURYSTANKTOOLS_TIER_THIS_CARD
                or (earned and SI_FURYSTANKTOOLS_TIER_EARNED or SI_FURYSTANKTOOLS_TIER_NOT_EARNED)),
            TIERS[i]))
        l.text:SetColor((this and c.G or (earned and T.SUB or T.MUTED)):UnpackRGBA())
        for _, pip in ipairs(l.pips) do pip:SetAlpha(earned and 1 or 0.3) end
    end
end

function ShowCard(card)
    BuildCard()
    local c = cardWin
    c.card = card
    c.number:SetText(string.format(GetString(SI_FURYSTANKTOOLS_CARD_NO_V), card.number, card.version or TT.version))
    for i = 1, 3 do
        local pip = c.pips[i]
        pip:SetHidden(i > card.tier)
        pip:ClearAnchors()
        pip:SetAnchor(CENTER, c.crest, CENTER, (i - (card.tier + 1) / 2) * 30, -8)
    end
    c.tier:SetText(zo_strupper(TIERS[card.tier]))
    c.who:SetText(Who(card))
    local world = string.gsub(card.world or "", " Megaserver$", "")
    c.where:SetText(string.format(GetString(SI_FURYSTANKTOOLS_VETERAN_ASYLUM_SANCTORIUM), card.boss or "", world, T.DateTime(card.time)))
    local tiles = {
        { "HELD", Clock(card.lengthMs), GetString(SI_FURYSTANKTOOLS_N10_00_NEEDED) },
        { "TAUNT", TauntText(card.permille), GetString(SI_FURYSTANKTOOLS_NO_GAP_OVER_HALF_A_SECOND) },
        { "DEATHS", "0", GetString(SI_FURYSTANKTOOLS_STOOD_THE_WHOLE_FIGHT) },
    }
    for i, t in ipairs(tiles) do
        c.tiles[i].head:SetText(t[1])
        c.tiles[i].value:SetText(t[2])
        c.tiles[i].note:SetText(t[3])
    end
    FillEffects(c, card)
    FillLadder(c, card)
    c.why:SetText(Q.WhyNot(card))
    c.code:SetText(card.code)
    c.checks:SetText(GetString(SI_FURYSTANKTOOLS_VETERAN_SOLO_NO_COMPANION_ENCOUNTER_LOG))
    -- Old cards have no page 2.
    c.tab2:SetEnabled(card.stats ~= nil)
    RefreshKeep()
    Q.HideStats()
    RoleBox.Show(T, c.win)
end

-- Letting a card go trims at the next pass, not now (it may be the card on screen).
PressKeep = function(card)
    if not card then return end
    Q.ToggleKept(card)
    RefreshKeep()
    Q.FillList()
end

-- Turn the page. The new page opens where the old one was.
function Q.ShowPage(page)
    if page == 2 then
        if not cardWin or not cardWin.card then return end
        local x, y = cardWin.win:GetCenter()
        if Q.ShowStats(cardWin.card, x, y) then Hide(cardWin.win) end
    else
        local x, y = Q.StatsCenter()
        Q.HideStats()
        if cardWin and cardWin.card then
            ShowCard(cardWin.card)
            if x then
                cardWin.win:ClearAnchors()
                cardWin.win:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
            end
        end
    end
end

-- The card at a place in the list, 1 = the newest.
function Q.ShowCard(index)
    local card = Q.Cards()[index or 1]
    if card then
        ShowCard(card)
    else
        TT.Msg(GetString(SI_FURYSTANKTOOLS_NO_QUALIFICATION_CARD_YET_FTANK_TEST))
    end
end
function Q.ShowLastCard() Q.ShowCard(1) end
