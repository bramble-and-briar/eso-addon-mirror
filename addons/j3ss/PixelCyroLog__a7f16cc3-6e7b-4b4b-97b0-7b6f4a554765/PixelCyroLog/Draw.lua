-- Pixel Cyro Log: drawing.
-- Every letter and icon is a piece of one texture, only pieces that changed are touched,
-- and the only thing that ever runs every frame is a bar while it is moving.
local P = PixelCyroLog
local A = PixelCyroLogAtlas
local TEXTURE = "PixelCyroLog/textures/atlas.dds"
local BAR_TEXTURE = "PixelCyroLog/textures/bar.dds"
local ADVANCE, ICON = 6, 15       -- room a letter and an icon take, in font pixels
local EDGE = 6                    -- space between the frame and the words
-- these follow the size settings and are set again on every draw
local LINE, BAR_H, SIEGE, PAD = 13, 12, 19, EDGE

local win, box
local GLIDE, FADE = P.name .. "Glide", P.name .. "Fade"
local BLACK = { 0, 0, 0 }
local rows, solids, bars = {}, {}, {}
local rowCount, solidCount, barCount = 0, 0, 0

-- Pieces -----------------------------------------------------------------
local function NewTexture(parent, level, file)
    local t = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    t:SetTexture(file or TEXTURE)
    t:SetMouseEnabled(false)
    t:SetDrawLevel(level)
    return t
end

local function NewSolid(level)
    local t = NewTexture(win, level)
    local l = (A.icons.solid % A.cols) * A.cell
    local y = math.floor(A.icons.solid / A.cols) * A.cell
    t:SetTextureCoords((l + 16) / A.width, (l + 28) / A.width, (y + 16) / A.height, (y + 28) / A.height)
    return t
end

local function Place(t, x, y, w, h)
    if t.px ~= x or t.py ~= y then
        t.px, t.py = x, y
        t:ClearAnchors()
        t:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)
    end
    if t.pw ~= w or t.ph ~= h then
        t.pw, t.ph = w, h
        t:SetDimensions(w, h)
    end
end

-- A plain filled rectangle, in font pixels
local function Rect(x, y, w, h, color, alpha, s)
    solidCount = solidCount + 1
    local t = solids[solidCount]
    if not t then
        t = NewSolid(2)
        solids[solidCount] = t
    end
    Place(t, x * s, y * s, w * s, h * s)
    alpha = alpha or 1
    if t.lastR ~= color[1] or t.lastG ~= color[2] or t.lastB ~= color[3] or t.lastA ~= alpha then
        t.lastR, t.lastG, t.lastB, t.lastA = color[1], color[2], color[3], alpha
        t:SetColor(color[1], color[2], color[3], alpha)
    end
    if not t.shown then
        t.shown = true
        t:SetHidden(false)
    end
end

-- Every line on the panel keeps its own row. When a new line pushes the others down, the
-- others only move: their letters are not written again.
local keyed, free = {}, {}
local drawId, looseCount = 0, 0

local function NewRow()
    local row = { control = WINDOW_MANAGER:CreateControl(nil, win, CT_CONTROL), cells = {}, used = 0 }
    row.control:SetDrawLevel(6)
    row.control:SetDimensions(1, 1)
    row.control:SetHidden(true)
    rows[#rows + 1] = row
    return row
end

local function RowAlpha(row, alpha)
    if row.alpha ~= alpha then
        row.alpha = alpha
        row.control:SetAlpha(alpha)
    end
end

-- "key" says which line this is. Without one, lines are told apart by their order.
local function Begin(key)
    rowCount = rowCount + 1
    if not key then
        looseCount = looseCount + 1
        key = looseCount
    end
    local row = keyed[key]
    if row and row.drawId == drawId then row, key = nil, {} end        -- the same line twice
    if not row then
        row = table.remove(free) or NewRow()
        row.key = key
        keyed[key] = row
    end
    row.drawId, row.used = drawId, 0
    RowAlpha(row, 1)
    return row
end

-- Lines that are gone give their row back
local function FreeRows()
    for _, row in ipairs(rows) do
        if row.key and row.drawId ~= drawId then
            keyed[row.key], row.key = nil, nil
            if row.shown then
                row.shown = false
                row.control:SetHidden(true)
            end
            free[#free + 1] = row
        end
    end
end

local function Finish(row, y, s)
    for i = row.used + 1, #row.cells do
        local c = row.cells[i]
        if not c.shown then break end
        c.shown = false
        c.t:SetHidden(true)
    end
    Place(row.control, PAD * s, y * s, 1, 1)
    if not row.shown then
        row.shown = true
        row.control:SetHidden(false)
    end
end

-- One letter or icon in a row. "size" is how many font pixels wide it is drawn.
local function Put(row, x, dy, key, l, t, texels, size, color, s)
    row.used = row.used + 1
    local c = row.cells[row.used]
    if not c then
        c = { t = NewTexture(row.control, 7) }
        row.cells[row.used] = c
    end
    if c.key ~= key then
        c.key = key
        c.t:SetTextureCoords(l / A.width, (l + texels) / A.width, t / A.height, (t + texels) / A.height)
    end
    if c.x ~= x or c.dy ~= dy or c.s ~= s or c.size ~= size then
        c.x, c.dy, c.s, c.size = x, dy, s, size
        c.t:SetDimensions(size * s, size * s)
        c.t:ClearAnchors()
        c.t:SetAnchor(TOPLEFT, row.control, TOPLEFT, x * s, dy * s)
    end
    if c.r ~= color[1] or c.g ~= color[2] or c.b ~= color[3] then
        c.r, c.g, c.b = color[1], color[2], color[3]
        c.t:SetColor(color[1], color[2], color[3], 1)
    end
    if not c.shown then
        c.shown = true
        c.t:SetHidden(false)
    end
end

local function PutCell(row, x, dy, cell, color, s)
    Put(row, x, dy, cell, (cell % A.cols) * A.cell, math.floor(cell / A.cols) * A.cell, A.cell, 11, color, s)
end

-- A list of alliances instead of a name draws crossed swords, one blade each
local WHITE = { 1, 1, 1 }
local BLADES = { [2] = { "duel0", "duel1", "duel2" }, [3] = { "melee0", "melee1", "melee2", "melee3" } }
local function PutSwords(row, x, alliances, s)
    for i, name in ipairs(BLADES[#alliances]) do
        local b = A.big[name]
        Put(row, x, 0, name, b[1], b[2], b[3], 13, i == 1 and WHITE or P.Alliance(alliances[i - 1]).color, s)
    end
end

-- The colour is the alliance colour, so one white icon gives every alliance variant
local function PutIcon(row, x, name, color, s, size)
    if type(name) == "table" then return PutSwords(row, x, name, s) end
    local b = A.big[name]
    if b then
        Put(row, x, 0, name, b[1], b[2], b[3], size or 13, color, s)
    else
        PutCell(row, x + 1, 1, A.icons[name], color, s)
    end
end

local function PutText(row, x, text, color, s, limit, dy)
    for i = 1, #text do
        if x + ADVANCE > limit then return x end
        local cell = A.glyphs[text:byte(i)]
        if cell then PutCell(row, x, dy or 1, cell, color, s) end
        x = x + ADVANCE
    end
    return x
end

local function PutRight(row, text, color, s, right, dy)
    local x = right - #text * ADVANCE
    PutText(row, x, text, color, s, right, dy)
    return x
end

local function PartsWidth(parts)
    local w = 0
    for _, part in ipairs(parts) do w = w + (part.icon and ICON or #part[1] * ADVANCE) end
    return w
end

-- Coloured words with icons between them. Long player names are cut so the rest fits.
local function PutParts(row, x, parts, s, inner)
    local over = x + PartsWidth(parts) - inner
    for _, part in ipairs(parts) do
        if part.icon then
            if x + ICON <= inner then PutIcon(row, x, part.icon, part[2], s) end
            x = x + ICON
        else
            local text = part[1]
            if part.shrink and over > 0 then text = text:sub(1, math.max(6, #text - math.ceil(over / ADVANCE))) end
            x = PutText(row, x, text, part[2], s, inner)
        end
    end
    return x
end

-- Flag bars --------------------------------------------------------------
-- The number is written from the bar itself, so the two always agree
local function SetLabel(bar)
    local flag, row = bar.flag, bar.label
    local text = flag.label and flag.label(flag) or ""
    if #text * ADVANCE + 1 > bar.w then text = text:match("%d+%S*") or "" end
    if #text * ADVANCE + 1 > bar.w then text = "" end
    if bar.text == text and bar.textS == bar.s and bar.textW == bar.w and bar.textH == BAR_H and not bar.fresh then return end
    bar.text, bar.textS, bar.textW, bar.textH, bar.fresh = text, bar.s, bar.w, BAR_H, false
    row.used = 0
    PutText(row, math.floor((bar.w - #text * ADVANCE) / 2), text, P.sv.colValue, bar.s, bar.w, (BAR_H - 11) / 2)
    for i = row.used + 1, #row.cells do
        local c = row.cells[i]
        if not c.shown then break end
        c.shown = false
        c.t:SetHidden(true)
    end
end

-- Starts a bar towards a new value. It takes as long as the game really takes between
-- updates, so the bar is still moving when the next one comes instead of stopping and jumping.
-- With "predict" the bar also carries on at the flag's own speed, so it shows where the
-- flag is now and not where it was one update ago. Every update corrects it.
function P.Aim(bar, value, predict)
    local now = GetFrameTimeSeconds()
    local gap = bar.aimed and now - bar.aimed or 9
    local steady = gap <= 2.5
    if not steady then gap = 0.6 end
    bar.gap = steady and bar.gap and bar.gap + (gap - bar.gap) * 0.4 or gap
    local step = value - bar.progress
    local goal, arrive = value, value
    if predict and steady and value > 0 and value < 1 then
        local speed = step / math.max(0.12, gap)
        -- not right after it turned around, and never past the end
        if speed ~= 0 and (not bar.speed or bar.speed * speed > 0) then 
            arrive = math.max(0.01, math.min(0.99, value + speed * bar.gap))
            -- an update can be late: keep the same speed for half a turn longer instead of stopping
            goal = math.max(0.01, math.min(0.99, value + speed * bar.gap * 1.5))
        end
        bar.speed = speed
    else
        bar.speed = nil
    end
    bar.aimed, bar.progress, bar.goal = now, value, goal
    bar.rate = math.max(0.01, math.abs(arrive - bar.shown) / math.max(0.12, math.min(1.5, bar.gap)))
end

-- "gliding" means only the length changed since the last time
local function SetFill(bar, gliding)
    local flag, s = bar.flag, bar.s
    local w = math.max(0, math.min(1, flag.shown)) * (bar.w - 4)
    -- a slow bar moves less than a tenth of a screen dot per frame: nobody can see that, so it waits
    if gliding and math.abs(w - bar.drawn) * s < 0.1 and flag.shown ~= flag.progress then return end
    bar.drawn = w
    SetLabel(bar)
    local none, whole = w < 0.2, w < 1 or w > bar.w - 5
    if not gliding or bar.none ~= none then
        bar.none = none
        bar.fill:SetHidden(none)
    end
    -- black line where the two colours meet
    if not gliding or bar.whole ~= whole then
        bar.whole = whole
        bar.edge:SetHidden(whole)
        bar.edge:SetDimensions(s, (BAR_H - 4) * s)
    end
    if not none then
        bar.fill:SetDimensions(w * s, (BAR_H - 4) * s)
        bar.fill:SetTextureCoords(0, w / 8, 0, 1)
    end
    if not whole then
        bar.edge:ClearAnchors()
        bar.edge:SetAnchor(TOPLEFT, win, TOPLEFT, (bar.x + 2 + w) * s, (bar.y + 2) * s)
    end
end

-- Moves every bar to its new value at a steady speed, then switches itself off
local function Glide()
    local dt, now = GetFrameDeltaTimeSeconds(), GetFrameTimeSeconds()
    local moving = false
    for i = 1, barCount do
        local bar = bars[i]
        local flag = bar.flag
        local goal = flag.goal or flag.progress
        -- no news for a while: the flag stopped, so settle on the last real number
        if goal ~= flag.progress and flag.shown == goal and now - flag.aimed > flag.gap * 2 then
            goal, flag.goal, flag.rate = flag.progress, flag.progress, 0.1
        end
        if flag.shown ~= goal then
            local step = (flag.rate or 1) * dt
            if math.abs(goal - flag.shown) <= step then
                flag.shown = goal
            else
                flag.shown = flag.shown + (goal > flag.shown and step or -step)
            end
            SetFill(bar, true)
        end
        if flag.shown ~= flag.progress then moving = true end
    end
    if not moving then
        EVENT_MANAGER:UnregisterForUpdate(GLIDE)
        P.gliding = false
    end
end

function P.StartGlide()
    if P.gliding or not win or win:IsHidden() then return end
    P.gliding = true
    EVENT_MANAGER:RegisterForUpdate(GLIDE, 0, Glide)
end

-- Kill rows get dimmer in small steps while a fight dies out. Only their brightness changes.
local killRows = {}
local function Fade()
    local busy, over = false, false
    for _, fading in ipairs(killRows) do
        local alpha, soon = P.KillsAlpha(fading.keepId)
        RowAlpha(fading.row, alpha)
        if alpha <= 0 then over = true elseif soon then busy = true end
    end
    if not busy or win:IsHidden() then
        EVENT_MANAGER:UnregisterForUpdate(FADE)
        P.fading = false
    end
    -- take the empty line away at once instead of leaving a gap until the next check
    if over then
        P.TidyKills()
        if P.cardsDirty then P.BuildCards() end
    end
end

function P.StartFade()
    if P.fading or not win or win:IsHidden() or #killRows == 0 then return end
    P.fading = true
    EVENT_MANAGER:RegisterForUpdate(FADE, 50, Fade)
end

local function FlagBar(flag, x, y, w, ownerColor, s)
    barCount = barCount + 1
    local bar = bars[barCount]
    if not bar then
        bar = { back = NewTexture(win, 4, BAR_TEXTURE), fill = NewTexture(win, 5, BAR_TEXTURE), edge = NewSolid(5) }
        bar.edge:SetColor(0, 0, 0, 1)
        bar.back:SetAddressMode(TEX_MODE_WRAP)
        bar.fill:SetAddressMode(TEX_MODE_WRAP)
        bar.label = { control = WINDOW_MANAGER:CreateControl(nil, win, CT_CONTROL), cells = {}, used = 0 }
        bar.label.control:SetDrawLevel(6)
        bars[barCount] = bar
    end
    bar.fresh = true
    Place(bar.label.control, x * s, y * s, 1, 1)
    bar.label.control:SetHidden(false)
    bar.flag, bar.x, bar.y, bar.w, bar.s = flag, x, y, w, s
    -- black outline and coloured rim with the corners cut off, like the group frames
    -- the rim lights up in the colour of whoever is winning the flag right now
    local rim = flag.color or flag.progress > 0 and P.ALLIANCE[flag.pusher] and P.ALLIANCE[flag.pusher].color or P.sv.colBarFrame
    Rect(x + 1, y, w - 2, BAR_H, BLACK, 1, s)
    Rect(x, y + 1, w, BAR_H - 2, BLACK, 1, s)
    Rect(x + 2, y + 1, w - 4, 1, rim, 1, s)
    Rect(x + 2, y + BAR_H - 2, w - 4, 1, rim, 1, s)
    Rect(x + 1, y + 2, 1, BAR_H - 4, rim, 1, s)
    Rect(x + w - 2, y + 2, 1, BAR_H - 4, rim, 1, s)
    Place(bar.back, (x + 2) * s, (y + 2) * s, (w - 4) * s, (BAR_H - 4) * s)
    -- what the defenders still hold is their own colour, what is taken is the attacker's
    bar.back:SetTextureCoords(0, (w - 4) / 8, 0, 1)
    bar.back:SetColor(ownerColor[1], ownerColor[2], ownerColor[3], 1)
    bar.back:SetHidden(false)
    bar.fill:ClearAnchors()
    bar.fill:SetAnchor(TOPLEFT, win, TOPLEFT, (x + 2) * s, (y + 2) * s)
    local c = flag.color or P.Alliance(flag.attacker).color
    bar.fill:SetColor(c[1], c[2], c[3], 1)
    SetFill(bar)
    if flag.shown ~= flag.progress then P.wantGlide = true end
end

-- Blocks -----------------------------------------------------------------
local function Age(entry, now)
    local minutes = math.floor((now - entry.time) / 60)
    if minutes < 1 then return "NOW" end
    if minutes < 60 then return minutes .. "M" end
    return math.floor(minutes / 60) .. "H"
end

-- Coloured name on the left, value on the right, like the stats panel
local function StatRow(icon, iconColor, label, labelColor, value, valueColor, y, s, inner)
    local row = Begin(icon .. label)
    if icon == "hammer" and ICON + (#label + #value + 1) * ADVANCE > inner then label = "" end
    PutIcon(row, 0, icon, iconColor, s)
    local x = PutText(row, ICON, label, labelColor, s, inner)
    if value then
        local room = math.floor((inner - x - ADVANCE) / ADVANCE)
        PutRight(row, value:sub(1, math.max(0, room)), valueColor, s, inner)
    end
    Finish(row, y, s)
    return y + LINE, row
end

-- Icon and name are always the colour of the alliance the scroll belongs to.
-- Who has it now is written behind it, in that alliance's colour.
local function Scrolls(scrolls, y, s, inner)
    local sv = P.sv
    if #scrolls == 0 then return y end
    if sv.scrollNames then
        -- one line for each alliance with its two scrolls, or one scroll per line in a narrow box
        local half, columns = math.floor(inner / 2), 2
        if half < 87 then half, columns = inner, 1 end
        local row, home, column
        for _, scroll in ipairs(scrolls) do
            if not row or scroll.home ~= home or column >= columns then
                if row then
                    Finish(row, y, s)
                    y = y + LINE
                end
                row, home, column = Begin(), scroll.home, 0
            end
            local x, color, limit = column * half, P.Alliance(scroll.home).color, (column + 1) * half
            PutIcon(row, x, "scroll", color, s)
            x = PutText(row, x + ICON, scroll.name, color, s, limit) + 4
            if scroll.dropped then
                PutText(row, x, "DOWN", sv.colAge, s, limit)
            elseif scroll.alliance ~= scroll.home or scroll.carried then
                PutText(row, x, P.Alliance(scroll.alliance).tag, P.Alliance(scroll.alliance).color, s, limit)
            end
            column = column + 1
        end
        Finish(row, y, s)
        y = y + LINE
    else
        local row = Begin()
        PutText(row, 0, "SCROLLS", sv.colScroll, s, inner)
        local x = inner - #scrolls * ICON + 2
        for _, scroll in ipairs(scrolls) do
            PutIcon(row, x, "scroll", P.Alliance(scroll.home).color, s)
            -- a line under it shows who took it
            if scroll.alliance ~= scroll.home then Rect(PAD + x + 1, y + LINE - 1, 11, 1, P.Alliance(scroll.alliance).color, 1, s) end
            x = x + ICON
        end
        Finish(row, y, s)
        y = y + LINE + 1
    end
    if sv.scrollAway then
        for _, scroll in ipairs(scrolls) do
            local text = scroll.carried and scroll.who or scroll.dropped and "ON THE GROUND" or scroll.at and "AT " .. scroll.at
            if text then
                local color = P.Alliance(scroll.home).color
                y = StatRow("scroll", color, scroll.name, color, text, scroll.dropped and sv.colAge or P.Alliance(scroll.alliance).color, y, s, inner)
            end
        end
    end
    return y
end

local ENERGY_LOW = { 1, 0.3, 0.3 }
local EMPTY = { 0.22, 0.2, 0.28 }
P.energyBar = { progress = 0, shown = 0 }
P.energyPreview = { progress = 0.64, shown = 0.64 }
P.lifeBar = { progress = 0, shown = 0 }

-- "0%" to "100%" are made once, so a moving bar does not make a new text every frame
local function Percents(before)
    local list = {}
    for i = 0, 100 do list[i] = before .. i .. "%" end
    return list
end
local ENERGY, EXACT, ABOUT = Percents("ENERGY "), Percents(""), Percents("ABOUT ")
local function EnergyLabel(bar)
    return ENERGY[math.max(0, math.min(100, math.floor(bar.shown * 100 + 0.5)))]
end

local function LifeLabel(bar)
    return bar.left > 0 and "ABOUT " .. math.ceil(bar.left / 60) .. "M LEFT" or "LEAVES WHEN DROPPED"
end

local function SetLife(spawned)
    local bar, total = P.lifeBar, P.sv.lifeMinutes * 60
    bar.spawned, bar.left = spawned, spawned + total - GetTimeStamp()
    bar.progress = math.max(0, math.min(1, bar.left / total))
    bar.shown = bar.progress
end

-- Once a second: moves only this one bar, without drawing the panel again
function P.TickLife()
    if win:IsHidden() then return end
    for i = 1, barCount do
        if bars[i].flag == P.lifeBar then
            SetLife(P.lifeBar.spawned)
            SetFill(bars[i], true)
        end
    end
end

local function HammerBar(bar, label, color, y, s, inner)
    bar.label, bar.color = label, color
    FlagBar(bar, PAD, y, inner, EMPTY, s)
    return y + BAR_H + 1
end

-- ABOUT = you are too far away, so the game only gives rough steps
local function FlagLabel(flag)
    local percent = math.floor(flag.shown * 100 + 0.5)
    -- 100 and 0 only when the flag is really done
    if flag.progress < 1 or flag.shown < 1 then percent = math.min(percent, 99) end
    if flag.progress > 0 then percent = math.max(percent, 1) end
    local exact = flag.live or flag.progress == 0 or flag.progress == 1
    return (exact and EXACT or ABOUT)[math.max(0, math.min(100, percent))]
end

-- Most kills first
function P.SortKills(kills)
    local list = {}
    for _, alliance in ipairs(P.ALLIANCE_ORDER) do
        if (kills[alliance] or 0) > 0 then list[#list + 1] = { alliance = alliance, count = kills[alliance] } end
    end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.alliance < b.alliance
    end)
    return list
end

-- "300 AD  120 EP" against the right side. The letters go first when there is no room.
local function PutKills(row, kills, color, s, left, right, short)
    local list = P.SortKills(kills)
    if #list == 0 then
        if right - left >= ADVANCE then return PutRight(row, "0", color, s, right) end
        return right
    end
    local width = 0
    for _, side in ipairs(list) do width = width + (#tostring(side.count) + 4) * ADVANCE end
    local tags = not short and width - ADVANCE <= right - left
    local x = right
    for i = #list, 1, -1 do
        local text = list[i].count .. (tags and " " .. P.Alliance(list[i].alliance).tag or "")
        if x - #text * ADVANCE < left then break end
        x = PutRight(row, text, P.Alliance(list[i].alliance).color, s, x) - ADVANCE
    end
    return math.min(right, x + ADVANCE)
end

-- "keepId" is nil for the total
local function KillRow(kills, keepId, y, s, inner)
    if not next(kills) then return y end
    local row = Begin("kills" .. (keepId or ""))
    if not P.preview then
        RowAlpha(row, (P.KillsAlpha(keepId)))
        killRows[#killRows + 1] = { row = row, keepId = keepId }
    end
    PutIcon(row, 0, "swords", P.sv.colAttack, s)
    local x = PutText(row, ICON, "KILLS", P.sv.colAttack, s, inner)
    PutKills(row, kills, P.sv.colValue, s, x + 3, inner)
    Finish(row, y, s)
    return y + LINE
end

-- Only there while somebody has the bonus
local function LowPopRow(list, y, s, inner)
    if #list == 0 then return y end
    local row = Begin("low")
    local x = PutText(row, 0, "LOW POP", P.sv.colLowPop, s, inner)
    local right = inner
    for i = #list, 1, -1 do
        local a = P.Alliance(list[i])
        if right - ICON - 2 * ADVANCE < x then break end
        right = PutRight(row, a.tag, a.color, s, right) - ICON
        PutIcon(row, right, "lowpop", a.color, s)
        right = right - 5
    end
    Finish(row, y, s)
    return y + LINE
end

-- Three bars like the campaign list, and the low population icon next to them
local BAR_EMPTY = { 0.3, 0.28, 0.36 }
local function PopRow(pop, lowPop, label, y, s, inner)
    local sv = P.sv
    local row = Begin("pop")
    local left = label and PutText(row, 0, "POP", sv.colLowPop, s, inner) + 3 or 0
    local low = {}
    for _, alliance in ipairs(sv.rowLowPop and lowPop or {}) do low[alliance] = true end
    local x = inner
    for i = #P.ALLIANCE_ORDER, 1, -1 do
        local alliance = P.ALLIANCE_ORDER[i]
        local a, level = P.Alliance(alliance), pop[alliance]
        local width = 2 * ADVANCE + 16 + (low[alliance] and ICON or 0)
        if level and x - width >= left then
            x = x - width
            PutText(row, x, a.tag, a.color, s, inner)
            for bar = 1, 3 do
                local bx, h = PAD + x + 2 * ADVANCE + (bar - 1) * 4 + 3, bar * 3
                Rect(bx - 1, y + 10 - h, 5, h + 2, BLACK, 1, s)
                Rect(bx, y + 11 - h, 3, h, bar <= level and a.color or BAR_EMPTY, 1, s)
            end
            if low[alliance] then PutIcon(row, x + 2 * ADVANCE + 16, "lowpop", a.color, s) end
            x = x - 6
        end
    end
    Finish(row, y, s)
    return y + math.max(LINE, 13)
end

-- Different players seen in the last 10 minutes, so the real number is higher
local function ActiveRow(active, y, s, inner)
    if not next(active) then return y end
    local row = Begin("seen")
    PutIcon(row, 0, "person", P.sv.colLowPop, s)
    local x = PutText(row, ICON, "SEEN", P.sv.colLowPop, s, inner) + 3
    local right = inner
    for i = #P.ALLIANCE_ORDER, 1, -1 do
        local a, count = P.ALLIANCE[P.ALLIANCE_ORDER[i]], active[P.ALLIANCE_ORDER[i]]
        local text = count and count .. "+ " .. a.tag
        if text and right - #text * ADVANCE >= x then right = PutRight(row, text, a.color, s, right) - ADVANCE end
    end
    Finish(row, y, s)
    return y + LINE
end

-- A fight marked on the map, away from keeps that already have their own part
local function Field(field, compact, y, s, inner)
    local sv = P.sv
    local kills = {}
    for _, side in ipairs(field.sides) do kills[side.alliance] = side.count end
    local key = "field" .. (field.key or field.place)
    local row = Begin(key)
    PutIcon(row, 0, field.icon, WHITE, s)
    if compact then
        local x = PutKills(row, kills, sv.colValue, s, ICON + 6 * ADVANCE, inner, true)
        PutText(row, ICON, field.place, sv.colText, s, x - 3)
    else
        local x = PutParts(row, ICON, P.SideParts(field), s, inner)
        if x + 3 + #field.sizeText * ADVANCE <= inner then PutRight(row, field.sizeText, sv.colFlag, s, inner) end
        Finish(row, y, s)
        y = y + LINE
        row = Begin(key .. "place")
        x = PutKills(row, kills, sv.colValue, s, ICON + 6 * ADVANCE, inner, true)
        PutText(row, ICON, field.place, sv.colText, s, x - 3)
    end
    Finish(row, y, s)
    return y + LINE
end

local function Card(card, y, s, inner)
    local sv = P.sv
    local owner = P.Alliance(card.owner)
    local key = "card" .. (card.keepId or card.name)
    local row = Begin(key)
    PutIcon(row, 0, card.icon, owner.color, s)
    local status = sv.showWords and card.status or ""
    local statusColor = P.ALLIANCE[card.side] and P.ALLIANCE[card.side].color or sv.colFlag
    if status == "" or ICON + (#card.name + #status) * ADVANCE + 3 > inner then
        PutText(row, ICON, card.name, sv.colText, s, inner)
        if status ~= "" then
            Finish(row, y, s)
            y = y + LINE
            row = Begin(key .. "status")
            PutText(row, 0, status, statusColor, s, inner)
        end
    else
        PutRight(row, status, statusColor, s, inner)
        PutText(row, ICON, card.name, sv.colText, s, inner)
    end
    Finish(row, y, s)
    y = y + LINE + 1

    if sv.showFlags and card.flags and #card.flags > 0 then
        local count = #card.flags
        local w = math.floor((inner - (count - 1) * 3) / count)
        for i, flag in ipairs(card.flags) do
            flag.label = sv.showPercent and FlagLabel or nil
            FlagBar(flag, PAD + (i - 1) * (w + 3), y, w, owner.color, s)
        end
        y = y + BAR_H + 1
    end

    if sv.showSiege and card.siege and #card.siege > 0 then
        row = Begin(key .. "siege")
        local x = 0
        for _, side in ipairs(card.siege) do
            local color = P.Alliance(side.alliance).color
            for _, kind in ipairs(side.kinds) do
                if x + (SIEGE + 1) <= inner then PutIcon(row, x, kind, color, s, SIEGE) end
                x = x + (SIEGE + 1)
            end
            x = PutText(row, x + 1, tostring(side.count), color, s, inner, (SIEGE - 9) / 2) + 7
        end
        Finish(row, y, s)
        y = y + SIEGE + 1
    end

    local people, onFlag = sv.showPeople and card.people or {}, sv.showOnFlag and card.onFlag
    if onFlag and (#tostring(onFlag.holding) + #tostring(onFlag.against) + 3) * ADVANCE > inner then onFlag = nil end
    if #people > 0 or onFlag then
        row = Begin(key .. "people")
        local limit = inner
        if onFlag then
            local f = onFlag
            local x = PutRight(row, tostring(f.against), P.Alliance(f.againstAlliance).color, s, inner)
            x = PutRight(row, " V ", sv.colAge, s, x)
            x = PutRight(row, tostring(f.holding), P.Alliance(f.holdingAlliance).color, s, x)
            limit = x - 3
            if x >= 8 * ADVANCE then limit = PutRight(row, "ON FLAG ", sv.colAge, s, x) - 3 end
        end
        local x = 0
        for _, side in ipairs(people) do
            local text = side.count .. "+"
            if x + ICON + #text * ADVANCE > limit then break end
            local color = P.Alliance(side.alliance).color
            PutIcon(row, x, "person", color, s)
            x = PutText(row, x + ICON - 1, text, color, s, limit) + 5
        end
        Finish(row, y, s)
        y = y + LINE
    end
    if sv.showKills and next(card.kills) then y = KillRow(card.kills, card.keepId, y, s, inner) end
    return y
end

-- Compact mode -----------------------------------------------------------
local SHORTER = { { "FIRST", "1ST" }, { "SECOND", "2ND" }, { "THIRD", "3RD" }, { "FOURTH", "4TH" }, { " FLAGS", "" }, { " FLAG", "" }, { "COMPLETE!", "DONE" } }
local function CompactStatus(text)
    for _, pair in ipairs(SHORTER) do text = text:gsub(pair[1], pair[2]) end
    return text
end

-- Ticks and hammer on one line, scrolls and kills on the next
local function CompactTop(status, ticks, kills, lowPop, times, y, s, inner)
    local allLow = lowPop
    local sv = P.sv
    if sv.rowDef or sv.rowOff or sv.rowHammer then
        local row, x = Begin(), 0
        if sv.rowDef or sv.rowOff then
            PutIcon(row, 0, "tick", P.TICK_GREEN, s)
            x = ICON
            if sv.rowDef then x = PutText(row, x, P.ShortNumber(ticks.def), sv.colDef, s, inner) + 4 end
            if sv.rowOff then x = PutText(row, x, P.ShortNumber(ticks.off), sv.colOff, s, inner) + 4 end
        end
        if sv.rowHammer then
            local h = status.hammer
            local text, up, color = P.HammerShort(h, times)
            local room = math.floor((inner - x - ICON) / ADVANCE)
            if #text + #up > room then up = "" end
            text = text:sub(1, math.max(0, room - #up)) .. up
            if room >= 3 then
                local left = PutRight(row, text, color, s, inner)
                PutIcon(row, left - ICON, "hammer", h and h.state == "held" and color or sv.colHammer, s)
            end
        end
        Finish(row, y, s)
        y = y + LINE
        local bar = P.preview and P.energyPreview or P.energyBar
        if sv.rowHammer and sv.hammerEnergy and (P.preview or bar.visible) and status.hammer and status.hammer.state == "held" then
            y = HammerBar(bar, nil, bar.progress < 0.25 and ENERGY_LOW or sv.colHammer, y, s, inner)
        end
    end
    if (sv.rowScrolls and #status.scrolls > 0) or (sv.rowKills and next(kills)) then
        local row, x, right = Begin(), 0, inner
        if sv.rowScrolls then
            for _, scroll in ipairs(status.scrolls) do
                if x + 13 > inner then break end
                PutIcon(row, x, "scroll", P.Alliance(scroll.home).color, s)
                if scroll.alliance ~= scroll.home then Rect(PAD + x + 1, y + 12, 11, 1, P.Alliance(scroll.alliance).color, 1, s) end
                x = x + 14
            end
        end
        if sv.rowKills and next(kills) and x + ICON + 2 * ADVANCE <= inner then
            local left = PutKills(row, kills, sv.colValue, s, x + ICON, inner, true)
            PutIcon(row, left - ICON, "swords", sv.colAttack, s)
            right = left - ICON
        end
        -- low population icons fill the gap, or get their own line when there is none
        if sv.rowLowPop and not (sv.rowPop and next(P.preview and P.previewPop or P.pop)) and x + #lowPop * ICON + 2 <= right then
            for i, alliance in ipairs(lowPop) do PutIcon(row, x + 2 + (i - 1) * ICON, "lowpop", P.Alliance(alliance).color, s) end
            lowPop = {}
        end
        Finish(row, y, s)
        y = y + math.max(LINE, 14)
    end
    if sv.rowPop and next(P.preview and P.previewPop or P.pop) then
        y = PopRow(P.preview and P.previewPop or P.pop, allLow, false, y, s, inner)
    elseif sv.rowLowPop then
        y = LowPopRow(lowPop, y, s, inner)
    end
    return y
end

-- One keep in two lines and a thin bar
local function CompactCard(card, y, s, inner)
    local sv = P.sv
    local color = P.Alliance(card.owner).color
    local key = "small" .. (card.keepId or card.name)
    local row = Begin(key)
    PutIcon(row, 0, card.icon, color, s)
    local x = PutText(row, ICON, card.name, sv.colText, s, inner)
    local status = sv.showWords and CompactStatus(card.status or "") or ""
    if status ~= "" and x + 3 + #status * ADVANCE <= inner then
        PutRight(row, status, P.ALLIANCE[card.side] and P.ALLIANCE[card.side].color or sv.colFlag, s, inner)
    end
    Finish(row, y, s)
    y = y + math.max(LINE, 13)
    if sv.showFlags and #card.flags > 0 then
        local w = math.floor((inner - (#card.flags - 1) * 3) / #card.flags)
        for i, flag in ipairs(card.flags) do
            flag.label = nil
            FlagBar(flag, PAD + (i - 1) * (w + 3), y, w, color, s)
        end
        y = y + BAR_H + 1
    end
    local siege, people, kills = sv.showSiege and card.siege or {}, sv.showPeople and card.people or {}, sv.showKills and next(card.kills)
    if #siege > 0 or #people > 0 or kills then
        row = Begin(key .. "more")
        local right = inner
        if kills then
            right = PutKills(row, card.kills, sv.colValue, s, ICON, inner, true) - ICON
            PutIcon(row, right, "swords", sv.colAttack, s)
        end
        x = 0
        local function Group(list, name)
            for _, side in ipairs(list) do
                local text = tostring(side.count)
                if x + ICON + #text * ADVANCE > right then return end
                local c = P.Alliance(side.alliance).color
                PutIcon(row, x, name or side.kinds[1], c, s)
                x = PutText(row, x + ICON - 1, text, c, s, right) + 3
            end
        end
        Group(siege)
        Group(people, "person")
        Finish(row, y, s)
        y = y + math.max(LINE, 13)
    end
    return y
end

-- Preview ----------------------------------------------------------------
local previewFlags = {
    { progress = 1, shown = 0, rate = 0.7, live = true, attacker = ALLIANCE_DAGGERFALL_COVENANT, pusher = ALLIANCE_DAGGERFALL_COVENANT },
    { progress = 0.64, shown = 0, rate = 0.3, live = true, attacker = ALLIANCE_DAGGERFALL_COVENANT, pusher = ALLIANCE_DAGGERFALL_COVENANT },
}
local previewDefend = {
    { progress = 0.3, shown = 0.7, start = 0.7, rate = 0.2, live = true, attacker = ALLIANCE_DAGGERFALL_COVENANT, pusher = ALLIANCE_EBONHEART_PACT },
    { progress = 0, shown = 0 },
}
P.previewPop = { [ALLIANCE_ALDMERI_DOMINION] = 3, [ALLIANCE_EBONHEART_PACT] = 1, [ALLIANCE_DAGGERFALL_COVENANT] = 2 }
P.previewActive = { [ALLIANCE_ALDMERI_DOMINION] = 84, [ALLIANCE_EBONHEART_PACT] = 31, [ALLIANCE_DAGGERFALL_COVENANT] = 62 }
P.previewFields = {
    { icon = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT }, size = 5, sizeText = "ZERG FIGHT", place = "BRUMA OUTSKIRTS", sides = { { alliance = ALLIANCE_EBONHEART_PACT, count = 41 }, { alliance = ALLIANCE_DAGGERFALL_COVENANT, count = 33 }, { alliance = ALLIANCE_ALDMERI_DOMINION, count = 27 } } },
    { icon = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT }, size = 3, sizeText = "BIG FIGHT", place = "ALESSIA OUTSKIRTS", sides = { { alliance = ALLIANCE_ALDMERI_DOMINION, count = 7 }, { alliance = ALLIANCE_EBONHEART_PACT, count = 5 } } },
    { icon = { ALLIANCE_ALDMERI_DOMINION, ALLIANCE_DAGGERFALL_COVENANT }, size = 1, sizeText = "SMALL FIGHT", place = "CROPSFORD", sides = { { alliance = ALLIANCE_DAGGERFALL_COVENANT, count = 5 }, { alliance = ALLIANCE_ALDMERI_DOMINION, count = 2 } } },
}
local function Preview()
    local sv = P.sv
    local AD, E, D = ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT
    local a, e, d = P.ALLIANCE[AD], P.ALLIANCE[E], P.ALLIANCE[D]
    local now, T = GetFrameTimeSeconds(), sv.colText
    local all = {
        { "logDef", "tick", P.TICK_GREEN, { { "D-TICK +12.4K ", sv.colDef }, { "ARRIUS", T } } },
        { "logPop", "person", a.color, { { "AD", a.color }, { " HAS GAINED A BAR", T } }, nil, "REINFORCEMENTS HAVE ARRIVED!" },
        { "logAttack", "swords", sv.colAttack, { { "ROEBECK", a.color }, { " UNDER ATTACK", sv.colAttack } } },
        { "logOff", "tick", P.TICK_GREEN, { { "O-TICK +6,000 ", sv.colOff }, { "ASH", T } } },
        { "logField", P.previewFields[1].icon, e.color, { { "EP", e.color }, { " V ", sv.colAge }, { "DC", d.color }, { " V ", sv.colAge }, { "AD", a.color }, { " ZERG FIGHT", sv.colFlag } }, nil, "IN BRUMA OUTSKIRTS" },
        { "logKeeps", "keep", d.color, { { "DC", d.color }, { " TOOK ASH FROM ", T }, { "AD", a.color } }, D },
        { "logScrolls", nil, a.color, { { "@METRO", e.color }, { " HAS TAKEN ", T }, { "", a.color, icon = "scroll" }, { "MNEM", a.color } } },
        { "logHammer", "hammer", a.color, { { "@SMASHY", a.color }, { " HAS HAMMER", sv.colHammer } } },
        { "logSiege", "catapult", d.color, { { "SIEGE BRK ", sv.colSiege }, { "DC 8 ", d.color }, { "AD 4", a.color } } },
        { "logFight", "swords", sv.colValue, { { "ASH KILLS ", T }, { "64 DC ", d.color }, { "41 AD", a.color } } },
        { "logResources", "mill", a.color, { { "AD", a.color }, { " TOOK ALESSIA MILL FROM ", T }, { "EP", e.color } }, AD },
        { "logHeld", "shield", e.color, { { "EP", e.color }, { " HELD ARRIUS", T } }, E },
        { "logEmperor", "crown", d.color, { { "BURRITO633", d.color }, { " CROWNED EMP! GGS", sv.colFlag } } },
        { "logOutposts", "outpost", e.color, { { "EP", e.color }, { " TOOK SEJANUS FROM ", T }, { "DC", d.color } }, E },
        { "logTowns", "town", a.color, { { "AD", a.color }, { " TOOK VLASTARUS FROM ", T }, { "EP", e.color } }, AD },
        { "logScrollCaps", nil, e.color, { { "DC", d.color }, { " CAPPED ", T }, { "", e.color, icon = "scroll" }, { "GHARTOK", e.color }, { " AT ASH", T } } },
        { "logCallouts", "callout", e.color, { { "@MINA", sv.colValue }, { " HAS SPOTTED", sv.colAge }, { " 3 EP", e.color }, { " FD", sv.colFlag }, { " GLADE!", T } } },
        { "logCrossings", "bridge", sv.colAttack, { { "ALESSIA BRIDGE", T }, { " DESTROYED!", sv.colAttack } } },
        { "logCamps", "camp", d.color, { { "ALESWELL CAMP", d.color }, { " PLACED!", T } } },
        { "logLowPop", "lowpop", e.color, { { "EP", e.color }, { " HAS LOW POP BONUS", T } } },
        { "logGates", "gate", T, { { "GATE OF ALTADOON OPEN", T } } },
    }
    local list = {}
    for _, p in ipairs(all) do
        if P.IsShown({ kind = p[1], side = p[5] }) then list[#list + 1] = { icon = p[2], color = p[3], parts = p[4], note = p[6], time = now - #list * 70 } end
    end
    local count = #list
    if count > 0 then
        for i = count + 1, sv.lines do
            local p = list[(i - 1) % count + 1]
            list[i] = { icon = p.icon, color = p.color, parts = p.parts, note = p.note, time = now - i * 70 }
        end
    end
    local status = {
        hammer = { state = "held", who = "@SMASHY", alliance = AD },
        scrolls = {
            { name = "ALTADOON", home = AD, alliance = AD }, { name = "MNEM", home = AD, alliance = E, carried = true, who = "@METRO" },
            { name = "CHIM", home = E, alliance = E }, { name = "GHARTOK", home = E, alliance = D, at = "ASH" },
            { name = "ALMA RUMA", home = D, alliance = D }, { name = "NI-MOHK", home = D, alliance = D },
        },
    }
    local cards = {
        {
            name = "ROEBECK", icon = "keep", owner = AD, status = "SECOND FLAG FLIPPING", side = D, flags = previewFlags,
            siege = { { alliance = D, count = 8, kinds = { "catapult", "ballista" } }, { alliance = AD, count = 5, kinds = { "oil", "ballista" } } },
            people = { { alliance = D, count = 24 }, { alliance = AD, count = 17 } }, kills = { [D] = 86, [AD] = 51 },
            onFlag = { holding = 9, holdingAlliance = D, against = 4, againstAlliance = AD },
        },
        {
            name = "BLEAKERS", icon = "outpost", owner = E, status = "FIRST FLAG DEFENDING", side = E, flags = previewDefend,
            siege = { { alliance = D, count = 4, kinds = { "ballista" } }, { alliance = E, count = 2, kinds = { "catapult" } } },
            people = { { alliance = D, count = 11 }, { alliance = E, count = 6 } }, kills = { [E] = 14, [D] = 9 },
        },
        { name = "ARRIUS", icon = "keep", owner = D, status = "", flags = {}, siege = { { alliance = AD, count = 6, kinds = { "catapult" } } }, people = {}, kills = {} },
    }
    return list, status, { def = 24100, defCount = 3, off = 12000, offCount = 2 }, cards, { [AD] = 300, [E] = 120, [D] = 214 }
end

-- The whole panel --------------------------------------------------------
function P.Draw()
    local sv = P.sv
    local now = GetFrameTimeSeconds()
    local log, status, ticks, cards, kills = P.log, P.status, P.ticks, P.cards, P.kills
    if P.preview then log, status, ticks, cards, kills = Preview() end
    local lowPop = P.preview and { ALLIANCE_EBONHEART_PACT } or P.lowPopList or {}
    local compact = sv.compact
    local letters = compact and sv.compactWidth or sv.width
    local lineCount, cardCount = compact and sv.compactLines or sv.lines, compact and sv.compactCards or sv.cards

    -- "base" is one font pixel at the overall size. Every part can be bigger or smaller than that.
    local base = sv.scale / 50
    local s = base
    local innerUnits = (letters * ADVANCE + 1) * base
    local inner = innerUnits / s
    LINE, BAR_H, SIEGE, PAD = 13 + sv.spacing, compact and math.max(6, math.floor(sv.barHeight * 0.6)) or sv.barHeight, sv.siegeSize, EDGE
    rowCount, solidCount, barCount = 0, 0, 0
    drawId, looseCount = drawId + 1, 0
    killRows = {}
    P.wantGlide = false
    P.alertRow = nil
    local y = EDGE - 1
    local function Use(percent)
        local new = base * percent / 100
        y, s = y * s / new, new
        PAD, inner = EDGE * base / s, innerUnits / s
    end
    local function Divider()
        y = y + math.max(0, -sv.spacing)        -- tight lines still need room for the last icon
        Use(100)
        if sv.showBorder then Rect(PAD, y + 1, inner, 1, sv.colBorder, 0.75, s) end
        y = y + 4
    end
    -- the warning gets smaller by itself if it would not fit
    local function AlertLine()
        local parts = P.alertNow and P.alertNow.parts
        if not parts then return end
        Use(math.min(sv.sizeAlert, 100 * innerUnits / base / PartsWidth(parts)))
        local row = Begin("alert")
        PutParts(row, math.max(0, (inner - PartsWidth(parts)) / 2), parts, s, inner + 1)
        Finish(row, y, s)
        P.alertRow = row
        y = y + 13
        Use(100)
        return true
    end

    if sv.showTitle and not compact then
        local title = P.TITLES[sv.title] or P.TITLES[1]
        Use(math.min(sv.sizeTitle, 100 * innerUnits / base / (#title * ADVANCE + 1)))
        local row = Begin("title")
        PutText(row, math.floor((inner - #title * ADVANCE) / 2), title, sv.colTitle, s, inner, 0)
        Finish(row, y, s)
        y = y + 11
        Divider()
    end
    if (sv.alertPlace == 1 or sv.alertPlace == 4) and AlertLine() then Divider() end

    Use(sv.sizeTop)
    local top = y
    local times = P.preview and { spawned = GetTimeStamp() - 12 * 60 } or P.hammerTimes or {}
    if compact then
        y = CompactTop(status, ticks, kills, lowPop, times, y, s, inner)
    else
        if sv.rowDef then
            y = StatRow("tick", P.TICK_GREEN, "D-TICKS", sv.colDef, P.ShortNumber(ticks.def) .. " X" .. ticks.defCount, sv.colValue, y, s, inner)
        end
        if sv.rowOff then
            y = StatRow("tick", P.TICK_GREEN, "O-TICKS", sv.colOff, P.ShortNumber(ticks.off) .. " X" .. ticks.offCount, sv.colValue, y, s, inner)
        end
        if sv.rowHammer then
            local h = status.hammer
            local held = h and h.state == "held"
            local text, color = P.HammerText(h, times)
            local spawned = times.spawned
            y = StatRow("hammer", held and color or sv.colHammer, "HAMMER", sv.colHammer, text, color, y, s, inner)
            if held and sv.hammerEnergy and (P.preview or P.energyBar.visible) then
                local bar = P.preview and P.energyPreview or P.energyBar
                y = HammerBar(bar, EnergyLabel, bar.progress < 0.25 and ENERGY_LOW or sv.colHammer, y, s, inner)
            end
            if sv.hammerLife and spawned and h and h.state ~= "hidden" then
                SetLife(spawned)
                y = HammerBar(P.lifeBar, LifeLabel, sv.colFlag, y, s, inner)
            end
        end
        if sv.rowScrolls then y = Scrolls(status.scrolls, y, s, inner) end
        local pop = P.preview and P.previewPop or P.pop
        if sv.rowPop and next(pop) then
            y = PopRow(pop, lowPop, true, y, s, inner)
        elseif sv.rowLowPop then
            y = LowPopRow(lowPop, y, s, inner)
        end
        if sv.rowActive then y = ActiveRow(P.preview and P.previewActive or P.players, y, s, inner) end
        if sv.rowKills then y = KillRow(kills, nil, y, s, inner) end
    end
    local open = y > top       -- something above that still needs a line under it

    for i = 1, sv.showFights and math.min(cardCount, #cards) or 0 do
        if open then Divider() end
        Use(sv.sizeFight)
        y = (compact and CompactCard or Card)(cards[i], y, s, inner)
        open = true
    end

    -- fights marked on the map
    local fields, shown = P.preview and P.previewFields or P.fields, 0
    for _, field in ipairs(fields) do
        if not sv.showField or shown >= (compact and sv.compactFields or sv.fieldCount) then break end
        if field.size >= sv.fieldMin then
            if open and shown == 0 then Divider() end
            Use(sv.sizeFight)
            y = Field(field, compact, y, s, inner)
            open, shown = true, shown + 1
        end
    end

    -- log lines
    local show, noted, used = {}, {}, 0
    for _, entry in ipairs(log) do
        if not sv.showLog or used >= lineCount then break end
        if not P.preview and not P.IsShown(entry) then
            -- hidden in the settings
        elseif P.preview or sv.fadeMinutes == 0 or now - entry.time < sv.fadeMinutes * 60 then
            -- the second line is left out when there is no room for it
            show[#show + 1], used = entry, used + 1
            if entry.note and used < lineCount then noted[entry], used = true, used + 1 end
        end
    end
    if open and #show > 0 then Divider() end
    Use(sv.sizeLog)
    P.newestRow = nil
    local first, last, step = 1, #show, 1
    if not sv.newestTop then first, last, step = #show, 1, -1 end
    for i = first, last, step do
        local entry = show[i]
        local row = Begin(entry)
        local x = 0
        if sv.showAge and not compact then
            PutText(row, 0, Age(entry, now), sv.colAge, s, inner)
            x = ADVANCE * 3 + 3
        end
        if sv.showIcons and entry.icon then
            PutIcon(row, x, entry.icon, entry.color, s)
            x = x + ICON
        end
        PutParts(row, x, entry.parts, s, inner)
        if entry == P.newest then P.newestRow = row end
        Finish(row, y, s)
        y = y + LINE
        if noted[entry] then
            row = Begin(entry.parts)
            PutText(row, x, entry.note, sv.colAge, s, inner)
            Finish(row, y, s)
            y = y + LINE
        end
    end

    y = y + math.max(0, -sv.spacing)
    if sv.alertPlace == 2 and P.alertNow then
        if rowCount > 0 then Divider() end
        AlertLine()
    end
    Use(100)
    PAD = EDGE
    local total = letters * ADVANCE + 1 + EDGE * 2

    -- frame: black outline, coloured line, bright corners
    local height = y + EDGE - 2
    local empty = rowCount == 0
    if empty then solidCount = 0 end
    if sv.showBorder and not empty then
        local b, c, w, h = sv.colBorder, sv.colCorner, total, height
        Rect(2, 0, w - 4, 1, BLACK, 1, s); Rect(2, h - 1, w - 4, 1, BLACK, 1, s)
        Rect(0, 2, 1, h - 4, BLACK, 1, s); Rect(w - 1, 2, 1, h - 4, BLACK, 1, s)
        Rect(3, 1, w - 6, 1, b, 1, s); Rect(3, h - 2, w - 6, 1, b, 1, s)
        Rect(1, 3, 1, h - 6, b, 1, s); Rect(w - 2, 3, 1, h - 6, b, 1, s)
        for cx = 0, 1 do
            for cy = 0, 1 do
                Rect(cx == 0 and 1 or w - 4, cy == 0 and 1 or h - 2, 3, 1, c, 1, s)
                Rect(cx == 0 and 1 or w - 2, cy == 0 and 2 or h - 4, 1, 2, c, 1, s)
                Rect(cx == 0 and 2 or w - 3, cy == 0 and 2 or h - 3, 1, 1, c, 1, s)
            end
        end
    end

    FreeRows()
    for i = solidCount + 1, #solids do
        if not solids[i].shown then break end
        solids[i].shown = false
        solids[i]:SetHidden(true)
    end
    for i = barCount + 1, #bars do
        bars[i].back:SetHidden(true)
        bars[i].fill:SetHidden(true)
        bars[i].edge:SetHidden(true)
        bars[i].label.control:SetHidden(true)
    end

    local w, h = total * s, height * s
    local gw, gh = GuiRoot:GetDimensions()
    Place(box, s, s, w - 2 * s, h - 2 * s)
    box:SetColor(sv.colBg[1], sv.colBg[2], sv.colBg[3], sv.bgOpacity / 100)
    box:SetHidden(empty or sv.bgOpacity == 0)

    -- always fully on screen, and the top stays put when the box grows
    local left, up = math.max(0, gw - w) * sv.x / 100, math.max(0, math.min(gh * sv.y / 100, gh - h))
    if win.pw ~= w or win.ph ~= h then
        win.pw, win.ph = w, h
        win:SetDimensions(w, h)
    end
    if win.px ~= left or win.py ~= up then
        win.px, win.py = left, up
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, up)
    end
    P.drawnAt = GetFrameTimeSeconds()
    P.drawnReal, P.stale = not P.preview, false     -- what is on screen now is not the example
    if P.wantGlide then P.StartGlide() end
end

-- Warnings ---------------------------------------------------------------
-- Shown one after another, in the box, outside it, or both.
local ALERT_MS = 6000
local alert, outsideRow
local queue = {}

function P.HammerParts(text)
    return { { "", P.sv.colHammer, icon = "hammer" }, { text, P.sv.colFlag } }
end

local function ShowOutside(parts)
    local sv = P.sv
    local s, w = sv.alertSize, PartsWidth(parts)
    local gw, gh = GuiRoot:GetDimensions()
    s = math.min(s, gw / w)
    outsideRow.used = 0
    PutParts(outsideRow, 0, parts, s, w + 1)
    for i = outsideRow.used + 1, #outsideRow.cells do
        outsideRow.cells[i].shown = false
        outsideRow.cells[i].t:SetHidden(true)
    end
    alert:SetDimensions(w * s, 13 * s)
    alert:ClearAnchors()
    alert:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, (gw - w * s) * sv.alertX / 100, (gh - 13 * s) * sv.alertY / 100)
    alert:SetHidden(false)
end

local function BlinkAlert()
    local id, count = P.name .. "AlertBlink", 0
    EVENT_MANAGER:UnregisterForUpdate(id)
    EVENT_MANAGER:RegisterForUpdate(id, 150, function()
        count = count + 1
        local alpha = (count % 2 == 1 and count < 6) and 0.25 or 1
        alert:SetAlpha(alpha)
        if P.alertRow then RowAlpha(P.alertRow, alpha) end
        if count >= 6 then EVENT_MANAGER:UnregisterForUpdate(id) end
    end)
end

local function NextAlert()
    -- with the map or a menu open the rest waits until you are back
    P.alertNow = queue[1] and (P.hudShown or queue[1].test) and table.remove(queue, 1) or nil
    P.alertId = (P.alertId or 0) + 1
    alert:SetHidden(true)
    local now, mine = P.alertNow, P.alertId
    if now then
        if P.sv.alertPlace >= 3 and (P.hudShown or now.test) then ShowOutside(now.parts) end
        BlinkAlert()
        zo_callLater(function()
            if P.alertId == mine then NextAlert() end
        end, ALERT_MS)
    end
    if not win:IsHidden() then P.Draw() end
end

-- "setting" is the switch that turns this kind of warning on or off. A warning with the same
-- "key" as an older one replaces it, so you never read old news about the same thing.
function P.Alert(setting, parts, test, key)
    if not alert or not P.sv[setting] then return end
    if parts[1].icon == nil and parts[1][1]:sub(1, 1) == "@" then parts[1].shrink = true end
    if test then queue, P.alertNow = {}, nil end
    for i = #queue, 1, -1 do
        if key and queue[i].key == key then table.remove(queue, i) end
    end
    if #queue >= 4 then table.remove(queue, 1) end
    local new = { parts = parts, test = test, key = key, time = GetFrameTimeSeconds() }
    if key and P.alertNow and P.alertNow.key == key and P.hudShown then
        table.insert(queue, 1, new)
        NextAlert()
        return
    end
    queue[#queue + 1] = new
    -- with the map or a menu open it waits until you are back
    if not P.alertNow and (P.hudShown or test) then NextAlert() end
end

local function ShowWaiting()
    while queue[1] and GetFrameTimeSeconds() - queue[1].time > 30 do table.remove(queue, 1) end
    if queue[1] and not P.alertNow then NextAlert() end
end

-- New lines blink three times, then all updating stops
local function Blink()
    local id = P.name .. "Blink"
    EVENT_MANAGER:UnregisterForUpdate(id)
    if P.blinkRow and P.blinkRow ~= P.newestRow then RowAlpha(P.blinkRow, 1) end
    P.blinkRow = P.newestRow
    if not P.blinkRow then return end
    local count = 0
    EVENT_MANAGER:RegisterForUpdate(id, 120, function()
        count = count + 1
        local row = P.blinkRow
        -- the line is gone or a newer one took over
        if row ~= P.newestRow or count >= 6 then
            EVENT_MANAGER:UnregisterForUpdate(id)
            if row.drawId == drawId then RowAlpha(row, 1) end
            return
        end
        RowAlpha(row, count % 2 == 1 and 0.25 or 1)
    end)
end

-- However many things happen at once, the panel redraws at most 5 times a second
function P.Redraw(isNew)
    if not win then return end
    if win:IsHidden() then
        P.stale = true          -- drawn when you are back
        return
    end
    P.wantBlink = P.wantBlink or isNew
    if P.pending then return end
    P.pending = true
    -- right away when nothing was drawn lately, otherwise when the last drawing is 0.2 seconds old
    local wait = 200 - (GetFrameTimeSeconds() - (P.drawnAt or 0)) * 1000
    zo_callLater(function()
        P.pending = false
        local blink = P.wantBlink
        P.wantBlink = false
        if win:IsHidden() then
            P.stale = true
            return
        end
        P.Draw()
        if blink and P.sv.blink and not P.preview then Blink() end
    end, math.max(20, math.min(200, wait)))
end

-- Closing the map is the busiest moment there is: the game saves your profile right then. So the
-- panel comes back as it was, and what changed in the meantime is drawn a moment later.
local BACK_MS = 400
local function ComeBack()
    if P.comingBack then return end
    P.comingBack = true
    zo_callLater(function()
        P.comingBack = false
        if win:IsHidden() or P.preview then return end
        if P.cardsDirty then P.BuildCards() end
        if not P.alertNow then ShowWaiting() end
        if P.stale then P.Draw() end
        P.StartFade()
    end, BACK_MS)
end

function P.IsHidden() return not win or win:IsHidden() end

-- "back" means a map or menu just closed
function P.UpdateVisible(back)
    local show = P.preview or (P.sv.enabled and P.active and P.hudShown)
    win:SetHidden(not show)
    -- the one outside the box goes away and comes back together with it
    if alert and P.alertNow and not P.alertNow.test and P.sv.alertPlace >= 3 then
        if show then ShowOutside(P.alertNow.parts) else alert:SetHidden(true) end
    end
    if show and back and P.drawnReal and not P.preview then
        ComeBack()
    elseif show then
        if P.cardsDirty and P.active then P.BuildCards() end
        P.Draw()
        if not P.preview then P.StartFade() end
    elseif P.gliding then
        EVENT_MANAGER:UnregisterForUpdate(GLIDE)
        P.gliding = false
    end
end

function P.SetPreview(on)
    if on and not P.preview then
        for _, flag in ipairs(previewFlags) do flag.shown = 0 end
        previewDefend[1].shown = previewDefend[1].start
    end
    P.preview = on
    P.UpdateVisible()
end

-- Makes the pieces for a full panel behind the loading screen, so none have to be made in a fight
function P.Warm()
    if P.warm then return end
    P.warm = true
    local sv = P.sv
    local letters = math.min(45, math.ceil(sv.compact and sv.compactWidth or sv.width))
    for _ = #rows + 1, sv.compact and 14 or 30 do
        local row = NewRow()
        for i = 1, letters - 8 do
            row.cells[i] = { t = NewTexture(row.control, 7) }
            row.cells[i].t:SetHidden(true)
        end
        free[#free + 1] = row
    end
end

-- How many letters fit on one log line
function P.LogRoom()
    local sv = P.sv
    local width = (sv.compact and sv.compactWidth or sv.width) * 100 / sv.sizeLog
    return math.floor(width - (sv.showAge and not sv.compact and 3.5 or 0) - (sv.showIcons and ICON / ADVANCE or 0))
end

function P.InitDraw()
    win = WINDOW_MANAGER:CreateTopLevelWindow("PixelCyroLogWindow")
    win:SetMouseEnabled(false)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetHidden(true)
    box = NewSolid(1)
    alert = WINDOW_MANAGER:CreateTopLevelWindow("PixelCyroLogAlert")
    alert:SetMouseEnabled(false)
    alert:SetDrawTier(DT_HIGH)
    alert:SetHidden(true)
    outsideRow = { control = alert, cells = {}, used = 0 }
    P.alertWindow = alert

    P.hudShown = HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
    local function OnScene(_, newState)
        if newState == SCENE_SHOWING then
            -- leaving the menu ends the settings preview
            if P.menuPreview then P.menuPreview, P.preview = false, false end
            P.hudShown = true
        elseif newState == SCENE_HIDDEN then
            P.hudShown = HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
        else
            return
        end
        P.UpdateVisible(true)
        if P.hudShown and not P.comingBack then ShowWaiting() end
    end
    HUD_SCENE:RegisterCallback("StateChange", OnScene)
    HUD_UI_SCENE:RegisterCallback("StateChange", OnScene)
    P.window = win
end
