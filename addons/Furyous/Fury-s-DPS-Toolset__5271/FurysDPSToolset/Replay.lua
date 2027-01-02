-- Fury's DPS Toolset - your rotation after the fight: every cast of a kept fight on a strip drawn like the rotation
-- bar. Four buttons, the mouse and its wheel move it; the skill at the green line is told above it.

local DT = FurysDPSToolset
local RoleBox, Rot = LibFury.RoleBox, LibFury.Roles.Rotation
local Card = Rot.Card
local Replay = {}
DT.Replay = Replay

local NAME = "FurysDPSToolset_Replay"
local GCD_MS = 1000
local DROP_MS = 105             -- a light attack pressed this long before the skill can go off is pushed out by it
local MS_PER_PX = 1000 / Rot.SECOND
local BUTTON_W, GAP, LINE_H, SUM_H = 34, 4, 24, 26
local WORD_H = 2 * LINE_H        -- the skill at the line, what went wrong with it
local STRIP_H = Card.Y + Card.SIZE + 14
local HOLD_MS, HOLD_SPEED = 350, 8          -- a button held this long rolls the strip, this many times as fast as the fight
local GLIDE_MS = 250
local WHEEL_PX = 75
local CLICK_PX = 4
local X_HALF = 7                -- half of the small X, which stands over the left edge of its skill
local HOVER_MS = 60
local MOST_USED = 100
local LOOK_MS = 500
local BEFORE_MS = 3000          -- a potion this long before the fight belongs to it
local SAME_POTION_MS = 5000     -- two readings closer than this are the same drink
local SWAP_GAP = 4              -- dark room on both sides of SWAP, which is as yellow as the time lost
local EXTRA_W = Rot.SECOND      -- the room of a synergy or a potion
local ASKED = 22                -- the small icon of what the bar asked for
local ARROW = "FurysDPSToolset/Art/Arrow.dds"

local function Say(id, ...) return string.format(GetString(id), ...) end

-- What is kept

-- The potions you drank and the synergies you took, while the bar shows them: { at, what, name, icon }.
local used, fromMs, drankAt = {}, 0, nil
local swaps, pair = {}, nil     -- when you swapped bars
local function Shown(what) return DT.SV().rotOn and DT.SV()[what] end
function Replay.KeepsSynergies() return Shown("rotSynergy") end

local function Use(at, what, name, icon)
    if #used < MOST_USED then used[#used + 1] = { at = at, what = what, name = name, icon = icon } end
end

LibFury.Roles.Now.OnSynergy(function(name, icon)
    if not DT.Fight.Current() or not Shown("rotSynergy") then return end
    Use(GetFrameTimeMilliseconds(), "synergy", name, icon)
end)

-- The game tells how long the potion's wait has run, so the moment you drank it is exact however late this looks.
local function LookPotion()
    local potion = Shown("rotPotion") and Rot.Track.Potion(GetFrameTimeMilliseconds())
    local at = potion and potion.drankAt
    if not at or at < fromMs or drankAt and at - drankAt < SAME_POTION_MS then return end
    drankAt = at
    Use(at, "potion", potion.name, potion.icon)
end
local Look = LibFury.Fight.Every(LOOK_MS, LookPotion)

local function OnFight(what, startMs)
    if what == "start" then
        used, fromMs, drankAt = {}, startMs - BEFORE_MS, nil
        swaps, pair = {}, GetActiveWeaponPairInfo()
    end
    Look(what == "start")
end
local function OnSwap(_, newPair)
    if newPair == pair or not DT.Fight.Current() then return end
    pair = newPair
    swaps[#swaps + 1] = GetFrameTimeMilliseconds()
end
function Replay.Listen(on)
    if on then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, OnSwap)
        return LibFury.Fight.On(NAME, "fight", OnFight)
    end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED)
    LibFury.Fight.Off(NAME, "fight")
    Look(false)
end

-- The casts as texts, one for each: ms since the first cast, bar, skill, ms lost before it, ms since the light
-- attack, what the bar asked for, "stopped", the skill's id, 1 after a bash, what became of the light attack, its slot,
-- ms since the bar swap before it. "-" = none; older fights have the first six or seven. Second list: ms, what, name, icon.
function Replay.Lines(line)
    local texts, extras, first = {}, {}, line[1] and line[1].at
    local n, swapAt = 1, nil
    for i, c in ipairs(line) do
        while swaps[n] and swaps[n] <= c.at do swapAt, n = swaps[n], n + 1 end
        local before = line[i - 1]
        local swapped = swapAt and before and before.bar ~= c.bar and swapAt >= before.at
        texts[i] = table.concat({ c.at - first, c.bar, c.name, c.lost, c.light or "-", c.asked or "-", c.stopped and "stopped" or "-",
            c.id, c.bash and 1 or 0, c.fate or "-", c.slot, swapped and c.at - swapAt or "-" }, "|")
    end
    if not first then return texts end
    LookPotion()
    table.sort(used, function(a, b) return a.at < b.at end)
    for i, u in ipairs(used) do extras[i] = table.concat({ u.at - first, u.what, u.name, u.icon }, "|") end
    return texts, #extras > 0 and extras or nil
end

-- Was the light attack lost? Told by the game in newer fights, worked out from your timing in older ones. A light
-- attack from before the last skill means you used a heavy attack this time.
local function LightLost(cast, before)
    if cast.fate then return cast.fate ~= "hit" and cast.fate ~= "-" and cast.fate or nil end
    if not before then return nil end
    if not cast.light then return "notPressed" end
    if cast.light > cast.at - before.at then return nil end
    return cast.light - cast.lost > DROP_MS and "dropped" or nil
end

-- When a skill lets you go again: the next cast tells it when it came late, else the same skill's other casts do.
local function FillBusy(casts)
    local known = {}
    for i, cast in ipairs(casts) do
        local after = casts[i + 1]
        if after and after.lost > 0 then
            cast.busyMs = math.max(GCD_MS, after.at - after.lost - cast.at)
            known[cast.name] = math.max(known[cast.name] or 0, cast.busyMs)
        end
    end
    for _, cast in ipairs(casts) do cast.busyMs = cast.busyMs or known[cast.name] or GCD_MS end
end

-- Where everything stands, in px from the first cast, like on the bar: what stands before a skill (synergy, potion,
-- swap) takes no time but needs room, and pushes the rest to the right. cast.x = the skill, lead = that room before it.
local function Place(casts, extras)
    local moved, n = 0, 1
    for _, cast in ipairs(casts) do
        local x, lead = cast.at / MS_PER_PX + moved, 0
        cast.extras = {}
        while extras[n] and extras[n].at <= cast.at do
            cast.extras[#cast.extras + 1] = extras[n]
            lead, n = lead + EXTRA_W, n + 1
        end
        if cast.swap then lead = lead + Card.SWAP_W + 2 * SWAP_GAP end
        if lead > 0 then lead = lead + Card.SMALL end
        cast.x, cast.lead, moved = x + lead, lead, moved + lead
    end
end

local function ReadExtras(rec)
    local extras = {}
    for i, line in ipairs(rec.used or {}) do
        local at, what, name, icon = zo_strsplit("|", line)
        extras[i] = { at = tonumber(at), what = what, name = name, icon = icon, lost = 0, after = 0, busyMs = 0, lead = 0, beside = true }
    end
    return extras
end

-- The casts of a kept fight, with what they add up to: { cast, lost, lights, asked, followed, old }.
function Replay.Read(rec)
    local casts = { lost = 0, lights = 0, asked = 0, followed = 0 }
    for i, line in ipairs(rec.line) do
        local at, bar, name, lost, light, asked, state, id, bash, fate, slot, swapMs = zo_strsplit("|", line)
        local before = casts[i - 1]
        local cast = { at = tonumber(at), bar = tonumber(bar), name = name, slot = tonumber(slot), id = tonumber(id),
            lost = tonumber(lost), light = tonumber(light), stopped = state == "stopped", bash = bash == "1", fate = fate,
            swap = before ~= nil and before.bar ~= tonumber(bar) }
        -- the time lost stands where it was: before the swap, and between the swap and the skill
        cast.after = cast.swap and math.min(tonumber(swapMs) or 0, cast.lost) or 0
        cast.split = cast.swap and tonumber(swapMs) ~= nil and cast.lost > 0
        cast.lightLost = not rec.heavyBuild and LightLost(cast, before) or nil
        if asked ~= "-" then
            casts.asked = casts.asked + 1
            if asked == name then casts.followed = casts.followed + 1 else cast.asked = asked end
        end
        casts.old = casts.old or fate == nil
        casts.lost = casts.lost + cast.lost
        if cast.lightLost then casts.lights = casts.lights + 1 end
        casts[i] = cast
    end
    FillBusy(casts)
    Place(casts, ReadExtras(rec))
    return casts
end

-- The icon of each skill by its name, and the key of each cast: from the fight, else from the skills on your bars now.
local function AddLook(R, casts)
    local icons, now = {}, {}
    for _, skill in ipairs(Rot.Track.Skills()) do icons[skill.name], now[skill.name] = skill.icon, skill end
    for _, cast in ipairs(casts) do
        if cast.id then icons[cast.name] = GetAbilityIcon(cast.id) end
        local skill = cast.slot and { where = { [cast.bar] = cast.slot } } or now[cast.name]
        cast.key = skill and Rot.KeyOf(skill, cast.bar)
        for _, extra in ipairs(cast.extras) do extra.key = Rot.ExtraKey(extra.what) end
    end
    R.icons, R.swapKey = icons, Rot.SwapKey()
end

-- The strip

-- Keeps the part of a texture that is on the strip: nothing hangs over its ends.
local function Cut(texture, left, width, wide)
    if texture:IsHidden() then return end
    local from, to = math.max(left, 0), math.min(left + width, wide)
    if to - from < 1 then return texture:SetHidden(true) end
    local parent = texture:GetParent()
    texture:ClearAnchors()
    texture:SetAnchor(TOPLEFT, parent, TOPLEFT, from, Card.Y)
    texture:SetWidth(to - from)
    texture:SetTextureCoords((from - left) / width, (to - left) / width, 0, 1)
end

local function HideOver(control, left, width, wide)
    if left < 0 or left + width > wide then control:SetHidden(true) end
end

local function NewCard(T, name, strip)
    local card = Card.New(T, name, strip)
    card.icon:SetDimensions(Card.SIZE, Card.SIZE)
    T.Paint(card.wait, T.HOVER)
    card.plain = T.Rect(name .. "plain", strip, T.SELECT, DL_CONTROLS, 2)
    card.plain:SetHeight(Card.SIZE)
    card.name = RoleBox.Label(T, name .. "name", strip, 13, T.TEXT, TEXT_ALIGN_CENTER)
    card.name:SetDimensions(Card.SIZE, Card.SIZE)
    card.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    card.name:SetDrawLayer(DL_TEXT)
    card.after = T.Rect(name .. "after", strip, T.WARN, DL_CONTROLS, 1)
    card.after:SetHeight(Card.SIZE)
    card.asked = T.Rect(name .. "asked", strip, T.TEXT, DL_CONTROLS, 4)
    card.asked:SetDimensions(ASKED, ASKED)
    return card
end

local OWN = { "plain", "name", "asked", "after" }
local function HideCard(card)
    Card.Hide(card)
    for _, part in ipairs(OWN) do card[part]:SetHidden(true) end
end

local function DrawLost(texture, left, width, wide)
    texture:SetHidden(width <= 0)
    texture:SetHeight(Card.SIZE)
    if width > 0 then Cut(texture, left, width, wide) end
end

local function DrawCard(R, card, cast, x)
    local T, strip, wide, icon = DT.Theme, R.strip, R.wide, cast.icon or R.icons[cast.name]
    local after, wait = cast.after / MS_PER_PX, cast.busyMs / MS_PER_PX - Card.SIZE - 4
    Card.Draw(T, card, strip, { icon = icon, busyMs = cast.busyMs }, { x = x, alpha = cast.stopped and 0.45 or 1, gap = 0, lead = cast.lead,
        bash = cast.bash, key = cast.key, light = not cast.beside and (cast.lightLost and "miss" or "mark") or nil })
    for _, part in ipairs(OWN) do card[part]:SetHidden(true) end
    if not icon then
        card.icon:SetHidden(true)
        card.plain:SetHidden(false)
        Cut(card.plain, x + 2, Card.SIZE, wide)
        card.name:ClearAnchors()
        card.name:SetAnchor(TOPLEFT, strip, TOPLEFT, x + 2, Card.Y)
        card.name:SetText(cast.name)
        card.name:SetHidden(false)
        HideOver(card.name, x + 2, Card.SIZE, wide)
    end
    Cut(card.icon, x + 2, Card.SIZE, wide)
    Cut(card.wait, x + 2 + Card.SIZE, wait, wide)
    local front = x - (cast.lead > 0 and Card.SMALL or 0)
    DrawLost(card.after, front - after, after, wide)
    DrawLost(card.gap, x - cast.lead - cast.lost / MS_PER_PX, (cast.lost - cast.after) / MS_PER_PX, wide)
    HideOver(card.key, x + 2, Card.SIZE, wide)
    HideOver(card.light, cast.lead > 0 and x - Card.SMALL + 2 or x - 7, Card.SMALL, wide)
    HideOver(card.shield, x + Card.SIZE - 16, 20, wide)
    local asked = cast.asked and R.icons[cast.asked]
    if not asked then return end
    card.asked:SetTexture(asked)
    card.asked:ClearAnchors()
    card.asked:SetAnchor(TOPLEFT, strip, TOPLEFT, x + 14, 1)
    card.asked:SetHidden(false)
    HideOver(card.asked, x + 14, ASKED, wide)
end

-- The tile of a swap, cut at the ends of the strip; its words only when all of it is there.
local function DrawSwap(R, tile, x)
    local from, to = math.max(x, 0), math.min(x + Card.SWAP_W, R.wide)
    if to - from < 1 then return tile.Put() end
    tile.Put(from, R.swapKey)
    tile.tile:SetWidth(to - from)
    local cut = to - from < Card.SWAP_W
    tile.word:SetHidden(cut)
    if cut then tile.key:SetHidden(true) end
end

-- The last cast that stands at or before a place, 1 at least.
local function IndexAt(casts, x)
    local low, high = 1, #casts
    while low < high do
        local middle = math.ceil((low + high) / 2)
        if casts[middle].x <= x then low = middle else high = middle - 1 end
    end
    return low
end

local LOST_WORDS = { notPressed = SI_FURYSDPSTOOLSET_REPLAY_NO_LIGHT, dropped = SI_FURYSDPSTOOLSET_REPLAY_DROPPED,
    noHit = SI_FURYSDPSTOOLSET_REPLAY_NO_HIT }

-- The skill at the green line, and what the bar asked for when that was another one.
local function WordOf(cast)
    local text = DT.Clock(cast.at) .. "   " .. cast.name
    if not cast.asked then return text end
    return text .. "   |c" .. DT.Theme.HEX.WARN .. Say(SI_FURYSDPSTOOLSET_REPLAY_ASKED, cast.asked) .. "|r"
end

-- What went wrong with it, as a list. light = how the lost light attack is said: the tip names its small X.
local function NotesOf(cast, light)
    local notes = {}
    if cast.split then
        notes[1] = Say(SI_FURYSDPSTOOLSET_REPLAY_SPLIT, DT.Sec(cast.lost - cast.after), DT.Sec(cast.after))
    elseif cast.lost > 0 then
        notes[1] = Say(SI_FURYSDPSTOOLSET_REPLAY_LOST, DT.Sec(cast.lost))
    end
    if cast.lightLost then
        local word = GetString(LOST_WORDS[cast.lightLost])
        notes[#notes + 1] = light and string.format(light, word) or word
    end
    if cast.stopped then notes[#notes + 1] = GetString(SI_FURYSDPSTOOLSET_REPLAY_STOPPED) end
    return notes
end

-- One more card or swap tile of this drawing.
local function NextOf(R, pool, New, part)
    local n = pool.n + 1
    pool.n = n
    pool[n] = pool[n] or New(DT.Theme, R.name .. part .. n, R.strip)
    return pool[n]
end

local function DrawAll(R, half)
    local casts, cards, swaps = R.casts, R.cards, R.swaps
    cards.n, swaps.n = 0, 0
    for i = IndexAt(casts, R.at - half), #casts do
        local cast = casts[i]
        local x = half + cast.x - R.at
        local left = x - cast.lead - cast.after / MS_PER_PX
        if left - cast.lost / MS_PER_PX > R.wide then break end
        for _, extra in ipairs(cast.extras) do
            DrawCard(R, NextOf(R, cards, NewCard, "Card"), extra, left)
            left = left + EXTRA_W
        end
        if cast.swap then DrawSwap(R, NextOf(R, swaps, Card.NewSwap, "Swap"), left + SWAP_GAP) end
        DrawCard(R, NextOf(R, cards, NewCard, "Card"), cast, x)
    end
    for i = cards.n + 1, #cards do HideCard(cards[i]) end
    for i = swaps.n + 1, #swaps do swaps[i].Put() end
end

-- Puts the strip so that this place of it (px) is at the line, and draws what is on it.
local function Put(R, at)
    local casts, half = R.casts, R.wide / 2
    local first, last = casts[1].x, casts[#casts].x
    R.at = zo_clamp(at, first, last)
    DrawAll(R, half)
    local index = IndexAt(casts, R.at + 0.1)
    local left = casts[index].x + casts[index].busyMs / MS_PER_PX - R.at
    R.wait:SetHidden(left <= 0)
    R.wait:SetWidth(math.max(1, math.min(left, half)))
    if R.index ~= index then
        R.index = index
        R.word:SetText(WordOf(casts[index]))
        R.note:SetText(table.concat(NotesOf(casts[index]), " · "))
    end
    R.first.Light(R.at > first)
    R.back.Light(R.at > first)
    R.next.Light(R.at < last)
    R.last.Light(R.at < last)
end

-- Moving it

local function Stop(R)
    R.moving = nil
    EVENT_MANAGER:UnregisterForUpdate(R.name)
end

-- Step(ms since it began) with every frame until Stop, or until it returns true.
local function Move(R, Step)
    Stop(R)
    local from = GetFrameTimeMilliseconds()
    R.moving = true
    -- check-ok timer-every-frame: runs only while the strip moves
    EVENT_MANAGER:RegisterForUpdate(R.name, 0, function()
        if Step(GetFrameTimeMilliseconds() - from) then Stop(R) end
    end)
end

local function Glide(R, to)
    local from = R.at
    Move(R, function(ms)
        local share = math.min(ms / GLIDE_MS, 1)
        Put(R, from + (to - from) * (1 - (1 - share) ^ 3))
        return share == 1
    end)
end

local function StepBy(R, by)
    local casts, index = R.casts, IndexAt(R.casts, R.at + 0.1)
    if by > 0 then return Glide(R, casts[math.min(index + 1, #casts)].x) end
    local here = R.at > casts[index].x + 0.1 and index or math.max(index - 1, 1)
    Glide(R, casts[here].x)
end

-- by = 1 or -1 for the buttons you can hold.
local function HoldStart(R, by)
    R.rolled = false
    local from
    Move(R, function(ms)
        if ms < HOLD_MS then return end
        from, R.rolled = from or R.at, true
        Put(R, from + by * (ms - HOLD_MS) * HOLD_SPEED / MS_PER_PX)
    end)
end

local function DragStart(R)
    local x, at = GetUIMousePosition(), R.at
    R.dragged = 0
    Move(R, function()
        local moved = GetUIMousePosition() - x
        R.dragged = math.max(R.dragged, math.abs(moved))
        if R.dragged >= CLICK_PX then Put(R, at - moved) end
    end)
end

-- The skill under the mouse, and whether the mouse is on it: what was lost before a skill (yellow, the small X, the
-- swap) belongs to that skill, not to the one before. Behind the last icon the strip is empty.
local function UnderMouse(R)
    local casts, at = R.casts, R.at + GetUIMousePosition() - R.strip:GetLeft() - R.wide / 2
    local index = IndexAt(casts, at)
    local function Front(cast) return cast.x - cast.lead - cast.lost / MS_PER_PX - X_HALF end
    if casts[index + 1] and at >= Front(casts[index + 1]) then index = index + 1 end
    return index, at >= Front(casts[index]) and at <= casts[index].x + Card.SIZE + 2
end

local function TipOf(cast)
    local notes = NotesOf(cast, GetString(SI_FURYSDPSTOOLSET_REPLAY_SMALL_X))
    local text = WordOf(cast) .. "\n"
    if #notes == 0 then return text .. GetString(SI_LIBFURY_NOTHING_TO_FIX) end
    return text .. "|c" .. DT.Theme.HEX.WARN .. table.concat(notes, "\n") .. "|r"
end

local function HoverEnd(R)
    EVENT_MANAGER:UnregisterForUpdate(R.name .. "Hover")
    R.hover = nil
    DT.Theme.HideTip()
end

-- While the mouse is on the strip the tip tells about the skill under it; on an empty place, how the strip works. It
-- stands under the strip, so the two lines above stay readable.
local function HoverStart(R)
    local function Look()
        if R.moving then
            if R.hover then DT.Theme.HideTip() end
            R.hover = nil
            return
        end
        local index, on = UnderMouse(R)
        local hover = on and index or 0
        if R.hover == hover then return end
        R.hover = hover
        local text = on and TipOf(R.casts[index]) or GetString(SI_FURYSDPSTOOLSET_REPLAY_TIP)
        DT.Theme.ShowTipAt(R.strip, text, TOP, R.strip, BOTTOM, 0, 6)
    end
    EVENT_MANAGER:RegisterForUpdate(R.name .. "Hover", HOVER_MS, Look)
    Look()
end

-- A click brings the skill under the mouse to the line.
local function DragEnd(R)
    if not R.dragged then return end
    local clicked = R.dragged < CLICK_PX
    Stop(R)
    R.dragged = nil
    if not clicked then return end
    Glide(R, R.casts[(UnderMouse(R))].x)
end

-- The parts

-- A button of the strip. o: flip = it points left, stop = with a bar at its point, tip, Down and Up(inside).
local function NewButton(R, name, x, o)
    local T = DT.Theme
    local button, back
    local function Enter()
        T.Paint(back, T.SELECT)
        T.ShowTip(button, GetString(o.tip))
    end
    local function Leave()
        T.Paint(back, T.HOVER)
        T.HideTip()
    end
    button = LibFury.Make(name, R.control, "DragControl", {
        OnMouseDown = function(_, key) if key == MOUSE_BUTTON_INDEX_LEFT then o.Down() end end,
        OnMouseUp = function(_, key, inside) if key == MOUSE_BUTTON_INDEX_LEFT then o.Up(inside) end end,
        OnMouseEnter = Enter, OnMouseExit = Leave,
    })
    button:SetDimensions(BUTTON_W, STRIP_H)
    button:SetAnchor(TOPLEFT, R.control, TOPLEFT, x, WORD_H)
    button:SetMouseEnabled(true)
    back = T.Rect(name .. "Back", button, T.HOVER)
    back:SetAnchorFill(button)
    local arrow = T.Rect(name .. "Arrow", button, T.TEXT, DL_CONTROLS, 2)
    arrow:SetTexture(ARROW)
    arrow:SetDimensions(20, 20)
    arrow:SetAnchor(CENTER, button, CENTER, 0, 0)
    if o.flip then arrow:SetTextureCoords(1, 0, 0, 1) end
    local stop = o.stop and T.Rect(name .. "Stop", button, T.TEXT, DL_CONTROLS, 2)
    if stop then
        stop:SetDimensions(3, 16)
        stop:SetAnchor(CENTER, button, CENTER, o.flip and -9 or 9, 0)
    end
    function button.Light(on)
        arrow:SetAlpha(on and 1 or 0.35)
        if stop then stop:SetAlpha(on and 1 or 0.35) end
    end
    return button
end

local function AddButtons(R)
    local function End(name, x, flip, tip, To)
        local function Up(inside) if inside then Glide(R, To()) end end
        return NewButton(R, R.name .. name, x, { flip = flip, stop = true, tip = tip, Down = function() end, Up = Up })
    end
    local function Step(name, x, by, tip)
        local function Down() HoldStart(R, by) end
        local function Up(inside)
            Stop(R)
            if inside and not R.rolled then StepBy(R, by) end
        end
        return NewButton(R, R.name .. name, x, { flip = by < 0, tip = tip, Down = Down, Up = Up })
    end
    local right = R.control:GetWidth() - BUTTON_W
    R.first = End("First", 0, true, SI_FURYSDPSTOOLSET_REPLAY_START, function() return R.casts[1].x end)
    R.back = Step("BackStep", BUTTON_W + GAP, -1, SI_FURYSDPSTOOLSET_REPLAY_BACK)
    R.next = Step("NextStep", right - BUTTON_W - GAP, 1, SI_FURYSDPSTOOLSET_REPLAY_NEXT)
    R.last = End("Last", right, false, SI_FURYSDPSTOOLSET_REPLAY_END, function() return R.casts[#R.casts].x end)
end

local function AddStrip(R)
    local T = DT.Theme
    local strip
    local function Down(_, key)
        if key ~= MOUSE_BUTTON_INDEX_LEFT then return end
        DragStart(R)
    end
    local function Hidden()
        R.dragged = nil
        Stop(R)
        HoverEnd(R)
    end
    strip = LibFury.Make(R.name .. "Strip", R.control, "DragControl", {
        OnMouseDown = Down,
        OnMouseUp = function(_, key) if key == MOUSE_BUTTON_INDEX_LEFT then DragEnd(R) end end,
        OnMouseEnter = function() HoverStart(R) end,
        OnMouseExit = function() HoverEnd(R) end,
        OnEffectivelyHidden = Hidden,
    })
    -- this template has no wheel of its own, so the game is asked for it
    strip:furyGameSet("OnMouseWheel", function(_, delta)
        Stop(R)
        Put(R, R.at - delta * WHEEL_PX)
    end)
    strip:SetMouseEnabled(true)
    strip:SetDimensions(R.wide, STRIP_H)
    strip:SetAnchor(TOPLEFT, R.control, TOPLEFT, 2 * (BUTTON_W + GAP), WORD_H)
    local line = T.Rect(R.name .. "Now", strip, T.GOOD, DL_OVERLAY, 1)
    line:SetDimensions(2, Card.SIZE + 11)
    line:SetAnchor(TOPLEFT, strip, TOPLEFT, R.wide / 2, Card.Y - 2)
    R.wait = T.Rect(R.name .. "Wait", strip, T.BLUE, DL_CONTROLS, 3)
    R.wait:SetHeight(5)
    R.wait:SetAnchor(TOPLEFT, strip, TOPLEFT, R.wide / 2, Card.Y + Card.SIZE + 2)
    R.strip = strip
end

local function NewReplay(win)
    local T, name = DT.Theme, win:GetName() .. "DpsReplay"
    local R = { name = name, cards = {}, swaps = {}, wide = win.lineWidth - 4 * (BUTTON_W + GAP) }
    R.control = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
    R.control:SetDimensions(win.lineWidth, WORD_H + STRIP_H + SUM_H)
    local function Line(part)
        local label = RoleBox.Label(T, name .. part, R.control, 18, T.TEXT)
        label:SetDimensions(win.lineWidth, LINE_H)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        return label
    end
    R.word, R.note, R.sum = Line("Word"), Line("Note"), Line("Sum")
    R.word:SetAnchor(TOPLEFT, R.control, TOPLEFT, 0, 0)
    R.sum:SetAnchor(BOTTOMLEFT, R.control, BOTTOMLEFT, 0, 0)
    R.note:SetAnchor(TOPLEFT, R.control, TOPLEFT, 0, LINE_H)
    T.Paint(R.note, T.WARN)
    T.Paint(R.sum, T.SUB)
    AddStrip(R)
    AddButtons(R)
    return R
end

local function SumOf(casts)
    local parts = { Say(SI_FURYSDPSTOOLSET_REPLAY_CASTS, #casts),
        Say(SI_FURYSDPSTOOLSET_REPLAY_LOST_SUM, DT.Theme.Fmt("%.1f", casts.lost / 1000)),
        Say(SI_FURYSDPSTOOLSET_REPLAY_LIGHTS, casts.lights) }
    if casts.asked > 0 then
        parts[4] = Say(SI_FURYSDPSTOOLSET_REPLAY_FOLLOWED, casts.followed, casts.asked)
    end
    return table.concat(parts, " · ")
end

-- One per window: another role's toolset can show it too.
local replays = {}
function Replay.Draw(lines, rec)
    if not rec.line or #rec.line == 0 then return end
    lines.Add(GetString(SI_FURYSDPSTOOLSET_REPLAY), "title")
    local win = lines.win
    local R = replays[win] or NewReplay(win)
    replays[win] = R
    if R.rec ~= rec then
        Stop(R)
        R.rec, R.casts, R.index = rec, Replay.Read(rec), nil
        AddLook(R, R.casts)
        R.sum:SetText(SumOf(R.casts))
        Put(R, 0)
    end
    lines.Control(R.control, 4)
    lines.Add(GetString(SI_FURYSDPSTOOLSET_REPLAY_HOW), "sub")
    if R.casts.old then lines.Add(GetString(SI_FURYSDPSTOOLSET_REPLAY_OLD), "sub") end
end
