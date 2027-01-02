-- The rotation bar: how it is drawn. A line stands for now; left of it is what you cast, right of it what comes next.
-- Everything slides left with the time. Nothing here decides the order.

local L = LibFury
local RoleBox, Rot = L.RoleBox, L.Roles.Rotation

local SECOND = 50               -- the width of one second
Rot.SECOND = SECOND
local ICON, CARD_Y, PAD, STRIP_H = 46, 24, 8, 5
local SMALL = 18                -- the marks on and between the cards
local FUTURE_CARDS, PAST_CARDS = 11, 9
local EXTRA_CARDS = 2           -- the synergy and the potion
local LIT, DIM, PAST = 1, 0.6, 0.45
local BIG_SIZES = { 60, 48, 38, 30, 24, 19, 16, 13, 11 }     -- a key is written as large as its name fits on the skill
local KEY_SIZE = BIG_SIZES[1]
local SWAP_TILES, SWAP_W, SWAP_WORD, SWAP_KEY, FLASH_MS = 6, 56, 19, 38, 280
local HEAVY_WORD = 24
local MOUSE = "EsoUI/Art/Miscellaneous/icon_LMB.dds"
local MISSED = "EsoUI/Art/Buttons/decline_up.dds"
local SHIELD = "EsoUI/Art/LFG/LFG_tank_up.dds"
local SWAP = "EsoUI/Art/CharacterWindow/swap_button_over.dds"

local function Px(ms) return ms * SECOND / 1000 end

local function KeyFont(T, size) return T.Font("$(ANTIQUE_FONT)|" .. size .. "|thick-outline") end

-- Writes a text in the largest size that fits into room, but not over most. Measured once for each text.
local fits = {}
local function SetBig(T, label, text, room, most)
    label:SetHidden(text == nil)
    if not text or label.furyBig == text then return end
    label.furyBig = text
    label:SetText(text)
    local id = most .. text
    if fits[id] then return label:SetFont(KeyFont(T, fits[id])) end
    for _, size in ipairs(BIG_SIZES) do
        if size <= most then
            fits[id] = size
            label:SetFont(KeyFont(T, size))
            if label:GetTextWidth() <= room then return end
        end
    end
end

-- One card and the marks that belong to it.
local function NewCard(T, name, parent)
    local card = {}
    local function Icon(part, level, size, file)
        local icon = T.Rect(name .. part, parent, T.TEXT, DL_CONTROLS, level)
        icon:SetDimensions(size, size)
        if file then icon:SetTexture(file) end
        icon:SetHidden(true)
        card[part] = icon
        return icon
    end
    local function Word(part, size, color, point)
        local label = RoleBox.Label(T, name .. part, parent, size, color)
        label:SetDrawLayer(DL_TEXT)
        label:SetAnchor(point, card.icon, point, 0, 0)
        label:SetHidden(true)
        card[part] = label
    end
    card.wait = T.Rect(name .. "wait", parent, T.STRIPE, DL_CONTROLS, 1)
    card.gap = T.Rect(name .. "gap", parent, T.WARN, DL_CONTROLS, 1)
    card.wait:SetHidden(true)
    card.gap:SetHidden(true)
    Icon("icon", 2, ICON)
    Icon("light", 4, SMALL)
    Icon("swap", 4, SMALL, SWAP)
    Icon("shield", 5, SMALL, SHIELD):SetAnchor(TOPRIGHT, card.icon, TOPRIGHT, 2, -2)
    Word("key", KEY_SIZE, T.TEXT, CENTER)
    Word("step", 15, T.GOLD, TOPLEFT)
    return card
end

local PARTS = { "wait", "gap", "icon", "light", "swap", "shield", "key", "step" }
local function HideCard(card)
    if card.hidden then return end
    card.hidden = true
    for _, part in ipairs(PARTS) do card[part]:SetHidden(true) end
end

local function At(control, parent, x, y)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetHidden(false)
end

local function SetWord(label, text)
    label:SetHidden(text == nil)
    if text then label:SetText(text) end
end

-- look: x (its place), lead (the width of what stands before it; the light attack is its last part), alpha, key, step,
-- light ("mark", "miss" or nil; on the skill's front edge: light attack when that is at the line, then the skill),
-- swap, bash, gap (width of the time lost before it).
local function DrawCard(T, card, parent, skill, look)
    card.hidden = false
    local x, middle = look.x, CARD_Y + ICON / 2 - SMALL / 2
    At(card.icon, parent, x + 2, CARD_Y)
    card.icon:SetTexture(skill.icon or MOUSE)
    card.icon:SetAlpha(look.alpha)
    local wide = Px(skill.busyMs) - ICON - 4
    card.wait:SetHidden(wide <= 0)
    if wide > 0 then
        At(card.wait, parent, x + ICON + 2, CARD_Y)
        card.wait:SetDimensions(wide, ICON)
    end
    card.gap:SetHidden(look.gap <= 0)
    if look.gap > 0 then
        At(card.gap, parent, x - look.gap, CARD_Y)
        card.gap:SetDimensions(look.gap, ICON)
    end
    card.light:SetHidden(look.light == nil)
    if look.light then
        At(card.light, parent, (look.lead or 0) > 0 and x - SMALL + 2 or x + 2 - SMALL / 2, middle)
        card.light:SetTexture(look.light == "miss" and MISSED or MOUSE)
        T.Paint(card.light, look.light == "miss" and T.WARN or T.TEXT)
    end
    card.swap:SetHidden(not look.swap)
    if look.swap then At(card.swap, parent, x - SMALL / 2, CARD_Y - SMALL / 2) end
    card.shield:SetHidden(not look.bash)
    card.key:SetAlpha(look.alpha)
    SetBig(T, card.key, look.key, ICON, KEY_SIZE)
    SetWord(card.step, look.step and tostring(look.step))
end

-- The heavy attack: the big mouse with HEAVY over its top and ATTACK over its bottom. Without the words it reads as a
-- light attack. Only the first of the coming skills can be one. Returns Show(x), no x = hidden.
local function HeavyTile(T, name, parent)
    local tile = WINDOW_MANAGER:CreateControl(name .. "Heavy", parent, CT_CONTROL)
    local mouse = T.Rect(name .. "HeavyMouse", tile, T.TEXT, DL_CONTROLS, 2)
    local wide = Px(Rot.HEAVY.busyMs) - 4
    local function Word(part, id, point, y)
        local label = RoleBox.Label(T, name .. part, tile, HEAVY_WORD, T.WARN)
        label:SetAnchor(point, tile, point, 0, y)
        label:SetDrawLayer(DL_TEXT)
        SetBig(T, label, GetString(id), wide, HEAVY_WORD)
    end
    tile:SetDimensions(wide, ICON)
    tile:SetHidden(true)
    mouse:SetTexture(MOUSE)
    mouse:SetDimensions(ICON, ICON)
    mouse:SetAnchor(CENTER, tile, CENTER, 0, 0)
    Word("HeavyTop", SI_LIBFURY_ROT_HEAVY_NOW, TOP, -5)
    Word("HeavyBottom", SI_LIBFURY_ROT_ATTACK_NOW, BOTTOM, 5)
    return function(x)
        tile:SetHidden(x == nil)
        if x then At(tile, parent, x + 2, CARD_Y) end
    end
end

-- A bar swap among the skills: a tile with the word and its key. Put(x, keyName), no x = hidden.
local function NewSwapTile(T, id, parent)
    local tile = WINDOW_MANAGER:CreateControl(id, parent, CT_CONTROL)
    local back = T.Rect(id .. "Back", tile, T.WARN, DL_CONTROLS, 2)
    back:SetAnchorFill(tile)
    local word = RoleBox.Label(T, id .. "Word", tile, SWAP_WORD, T.TEXT)
    local key = RoleBox.Label(T, id .. "Key", tile, SWAP_KEY, T.TEXT)
    tile:SetDimensions(SWAP_W, ICON)
    tile:SetHidden(true)
    word:SetAnchor(TOP, tile, TOP, 0, 0)
    key:SetAnchor(BOTTOM, tile, BOTTOM, 0, 3)
    word:SetDrawLayer(DL_TEXT)
    key:SetDrawLayer(DL_TEXT)
    SetBig(T, word, GetString(SI_LIBFURY_ROT_SWAP_NOW), SWAP_W - 2, SWAP_WORD)
    local function Put(x, keyName)
        tile:SetHidden(x == nil)
        if not x then return end
        At(tile, parent, x, CARD_Y)
        SetBig(T, key, keyName, SWAP_W - 2, SWAP_KEY)
    end
    return { tile = tile, back = back, word = word, key = key, Put = Put }
end

-- The cards, for a strip of casts drawn somewhere else (DPS Toolset's fights): Y = their top, SIZE = the icon's side,
-- SWAP_W = the width of a swap's tile, SMALL = the room of a light attack behind what stands before a skill.
Rot.Card = { New = NewCard, Draw = DrawCard, Hide = HideCard, NewSwap = NewSwapTile, Y = CARD_Y, SIZE = ICON, SWAP_W = SWAP_W,
    SMALL = SMALL }

-- The bar swaps among the coming skills. The first one flashes while it is next.
local function Swaps(T, name, parent)
    local tiles = {}
    local flash = ANIMATION_MANAGER:CreateTimeline()
    for i = 1, SWAP_TILES do tiles[i] = NewSwapTile(T, name .. "Swap" .. i, parent) end
    local fade = flash:InsertAnimation(ANIMATION_ALPHA, tiles[1].back, 0)
    fade:SetAlphaValues(1, 0.25)
    fade:SetDuration(FLASH_MS)
    flash:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)

    local S = { flashing = false }
    -- Tile i at x, or hidden without an x.
    function S.Put(i, x, key)
        if tiles[i] then tiles[i].Put(x, key) end
    end
    function S.Flash(on)
        if S.flashing == on then return end
        S.flashing = on
        if on then return flash:PlayFromStart() end
        flash:Stop()
        tiles[1].back:SetAlpha(1)
    end
    return S
end

local function Cards(T, name, parent, count)
    local cards = {}
    for i = 1, count do cards[i] = NewCard(T, name .. i, parent) end
    return cards
end

-- The parts that stand still: the line for now, the countdown under it, the word above, the sign for an immune enemy.
local function AddStill(T, name, box, B)
    local line = T.Rect(name .. "Now", box, T.GOOD, DL_OVERLAY, 1)
    local wait = T.Rect(name .. "Wait", box, T.BLUE, DL_CONTROLS, 3)
    local late = T.Rect(name .. "Late", box, T.WARN, DL_CONTROLS, 1)
    local word = RoleBox.Label(T, name .. "Word", box, 17, T.TEXT)
    local sign = T.Rect(name .. "Immune", box, T.TEXT, DL_OVERLAY, 2)
    local signWord = RoleBox.Label(T, name .. "ImmuneWord", box, 17, T.MUTED)
    line:SetDimensions(2, ICON + STRIP_H + 6)
    wait:SetHeight(STRIP_H)
    late:SetHeight(ICON)
    sign:SetTexture(SHIELD)
    sign:SetDimensions(ICON, ICON)
    signWord:SetText(GetString(SI_LIBFURY_ROT_IMMUNE))
    signWord:SetAnchor(LEFT, sign, RIGHT, 6, 0)
    signWord:SetDrawLayer(DL_TEXT)
    word:SetAnchor(TOPLEFT, box, TOPLEFT, PAD, 2)

    function B.PlaceStill(nowX)
        At(line, box, nowX, CARD_Y - 2)
        At(wait, box, nowX, CARD_Y + ICON + 2)
        At(sign, box, nowX + PAD, CARD_Y)
        late:ClearAnchors()
        late:SetAnchor(TOPRIGHT, box, TOPLEFT, nowX, CARD_Y)
    end
    -- left = until the next skill can go off, lost = since it could, both in ms.
    function B.Count(left, lost, o)
        wait:SetHidden(not o.countdown or left <= 0)
        wait:SetWidth(math.max(1, Px(left)))
        late:SetHidden(lost <= 0)
        late:SetWidth(math.max(1, math.min(Px(lost), B.nowX)))
    end
    function B.Word(text)
        if B.word == text then return end
        B.word = text
        word:SetText(text)
    end
    function B.Immune(on)
        if B.immune == on then return end
        B.immune = on
        sign:SetHidden(not on)
        signWord:SetHidden(not on)
        B.future:SetHidden(on)
    end
end

-- The synergy and the potion. One that comes before the next skill moves by itself: it goes to the line when it can be
-- used, even in the middle of a cast. Returns S: Draw(extras, i, x) = how far the ones before cast i push it to the
-- right, Hide(from), Hold(now, shift) = shift, or more so that none is at the line too early, Slide(now, middle, shift).
local function Beside(T, name, parent, clip)
    local cards, near, S = {}, {}, {}
    for n = 1, EXTRA_CARDS do
        local holder = WINDOW_MANAGER:CreateControl(name .. n .. "Holder", parent, CT_CONTROL)
        holder:SetDimensions(1, 1)
        cards[n] = { holder = holder, card = NewCard(T, name .. n, holder) }
    end
    function S.Draw(extras, i, x)
        local wide = 0
        for n, extra in ipairs(extras) do
            if extra.before == i then
                local c = cards[n]
                extra.busyMs = 0
                At(c.holder, parent, x + wide, 0)
                local look = { x = 0, alpha = i == 1 and LIT or DIM, gap = 0, key = extra.key }
                DrawCard(T, c.card, c.holder, extra, look)
                near[n] = i == 1 and { at = extra.at, x = wide } or nil
                wide = wide + SECOND
            end
        end
        return wide
    end
    -- The same cards, but the potion may have to wait again: a skill went off.
    function S.When(extras)
        for n, extra in ipairs(extras) do
            if near[n] then near[n].at = extra.at end
        end
    end
    function S.Hide(from)
        for n = from, EXTRA_CARDS do
            near[n] = nil
            HideCard(cards[n].card)
        end
    end
    function S.Hold(now, shift)
        for _, extra in pairs(near) do shift = math.max(shift, Px(extra.at - now) - extra.x) end
        return shift
    end
    function S.Slide(now, middle, shift)
        for n, extra in pairs(near) do
            local alpha = extra.at <= now and LIT or DIM
            cards[n].card.icon:SetAlpha(alpha)
            cards[n].card.key:SetAlpha(alpha)
            local x = math.min(math.max(extra.x, Px(extra.at - now)), shift + extra.x)
            cards[n].holder:ClearAnchors()
            cards[n].holder:SetAnchor(TOPLEFT, clip, TOPLEFT, middle + x, 0)
        end
    end
    return S
end

-- What comes next: B.Future draws it, B.Slide moves both sides with every frame.
local function AddFuture(T, name, clip, B, KeyOf, SwapKey)
    local cards = Cards(T, name .. "F", B.future, FUTURE_CARDS)
    local beside, swaps, firstLead = Beside(T, name .. "X", B.future, clip), Swaps(T, name, B.future), 0
    local Heavy = HeavyTile(T, name, B.future)
    B.When = beside.When
    local swapX, flashes        -- where the swap before the first skill stands, nil without one

    -- What stands before a skill takes no time: a synergy, a potion, a swap. They touch, the light attack comes after
    -- them, and all of it pushes the rest to the right.
    function B.Future(list, o, extras)
        local tiles, moved, swapKey = 0, 0, SwapKey()
        swapX, flashes = nil, o.flashSwap
        beside.Hide(#extras + 1)
        for i, card in ipairs(cards) do
            local cast = list[i]
            local x = moved + (cast and Px(cast.at - list[1].at) or 0)
            local lead = beside.Draw(extras, i, x)
            if cast and cast.swap then
                tiles = tiles + 1
                swaps.Put(tiles, x + lead + 2, swapKey)
                if i == 1 then swapX = lead end
                lead = lead + SWAP_W
            end
            local light = o.lightMarks and cast and not cast.skill.heavy
            if light and lead > 0 then lead = lead + SMALL end
            moved = moved + lead
            if i == 1 then firstLead = lead end
            if cast and not cast.skill.heavy then
                local look = { x = x + lead, alpha = i == 1 and LIT or DIM, gap = 0, key = KeyOf(cast.skill, cast.bar),
                    step = cast.step, lead = lead, light = light and "mark" or nil }
                DrawCard(T, card, B.future, cast.skill, look)
            else
                HideCard(card)
            end
        end
        for i = tiles + 1, SWAP_TILES do swaps.Put(i) end
        Heavy(list[1] and list[1].skill.heavy and firstLead or nil)
    end

    -- Every frame: both sides move, nothing else is drawn. first = when the first coming skill stands at the line.
    -- A swap before it comes to the line first and waits there: you can swap while the last skill still holds you up.
    -- But a swap cuts a channel off, so it is not at the line and does not flash before swapAt.
    function B.Slide(now, first, swapAt)
        local middle = B.nowX - PAD
        local shift = beside.Hold(now, math.max(0, Px(first - now) - firstLead))
        if swapX then shift = math.max(shift, Px(swapAt - now) - swapX) end
        swaps.Flash(swapX ~= nil and flashes and now >= swapAt)
        B.past:ClearAnchors()
        B.future:ClearAnchors()
        B.past:SetAnchor(TOPLEFT, clip, TOPLEFT, middle - Px(now - B.epoch), 0)
        B.future:SetAnchor(TOPLEFT, clip, TOPLEFT, middle + shift, 0)
        beside.Slide(now, middle, shift)
    end
end

-- KeyOf(skill, bar) = the key's name. Returns B: Size(past, future) in seconds, Past(casts, now, o),
-- Future(list, o, extras), When(extras), Slide(now, first, swapAt), Count, Word and Immune.
-- SwapKey() = the name of the key that swaps bars.
function Rot.NewBar(T, b, name, KeyOf, SwapKey)
    local B = { nowX = 0, epoch = 0 }
    local clip = WINDOW_MANAGER:CreateControl(name .. "Clip", b.box, CT_SCROLL)
    B.past = WINDOW_MANAGER:CreateControl(name .. "Past", clip, CT_CONTROL)
    B.future = WINDOW_MANAGER:CreateControl(name .. "Future", clip, CT_CONTROL)
    B.past:SetDimensions(1, 1)
    B.future:SetDimensions(1, 1)
    local pastCards = Cards(T, name .. "P", B.past, PAST_CARDS)
    AddStill(T, name, b.box, B)

    function B.Size(past, future)
        local wide = (past + future) * SECOND
        if B.wide == wide and B.nowX == past * SECOND + PAD then return end
        B.wide, B.nowX = wide, past * SECOND + PAD
        clip:ClearAnchors()
        clip:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, 0)
        clip:SetDimensions(wide, CARD_Y + ICON + 2)
        B.PlaceStill(B.nowX)
        b.Size(wide + 2 * PAD, CARD_Y + ICON + STRIP_H + PAD)
    end

    function B.Past(casts, now, o)
        B.epoch = now
        for i, card in ipairs(pastCards) do
            local cast = casts[i]
            if cast then
                local missed = cast.light and cast.light ~= "hit"
                local look = { x = Px(cast.at - B.epoch), alpha = PAST, gap = Px(cast.lost), swap = cast.swap,
                    light = o.lightMarks and (missed and "miss" or "mark") or nil, bash = o.bashMarks and cast.bash }
                DrawCard(T, card, B.past, cast.skill, look)
            else
                HideCard(card)
            end
        end
    end
    AddFuture(T, name, clip, B, KeyOf, SwapKey)
    return B
end
