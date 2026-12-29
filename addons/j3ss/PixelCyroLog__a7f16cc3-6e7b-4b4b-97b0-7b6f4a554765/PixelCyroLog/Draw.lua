-- Pixel Cyro Log: drawing.
-- Every letter and icon is a piece of one texture, only pieces that changed are touched,
-- and the only thing that ever runs every frame is a flag bar while it is moving.
local P = PixelCyroLog
local A = PixelCyroLogAtlas
local TEXTURE = "PixelCyroLog/textures/atlas.dds"
local BAR_TEXTURE = "PixelCyroLog/textures/bar.dds"
local ADVANCE, ICON = 6, 15       -- room a letter and an icon take, in font pixels
local EDGE = 6                    -- space between the frame and the words
-- these follow the size settings and are set again on every draw
local LINE, BAR_H, SIEGE, PAD = 13, 12, 19, EDGE

local win, box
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
    t:SetColor(color[1], color[2], color[3], alpha or 1)
    t:SetHidden(false)
end

local function Begin()
    rowCount = rowCount + 1
    local row = rows[rowCount]
    if not row then
        row = { control = WINDOW_MANAGER:CreateControl(nil, win, CT_CONTROL), cells = {}, used = 0 }
        row.control:SetDrawLevel(6)
        row.control:SetDimensions(1, 1)
        rows[rowCount] = row
    end
    row.used = 0
    row.control:SetAlpha(1)
    return row
end

local function Finish(row, y, s)
    for i = row.used + 1, #row.cells do
        local c = row.cells[i]
        if not c.shown then break end
        c.shown = false
        c.t:SetHidden(true)
    end
    Place(row.control, PAD * s, y * s, 1, 1)
    row.control:SetHidden(false)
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

-- The colour is the alliance colour, so one white icon gives every alliance variant
local function PutIcon(row, x, name, color, s, size)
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
    local goal = value
    if predict and steady and value > 0 and value < 1 then
        local speed = step / math.max(0.12, gap)
        -- not right after it turned around, and never past the end
        if speed ~= 0 and (not bar.speed or bar.speed * speed > 0) then goal = math.max(0.01, math.min(0.99, value + speed * bar.gap)) end
        bar.speed = speed
    else
        bar.speed = nil
    end
    bar.aimed, bar.progress, bar.goal = now, value, goal
    bar.rate = math.max(0.01, math.abs(goal - bar.shown) / math.max(0.12, math.min(1.5, bar.gap)))
end

local function SetFill(bar)
    SetLabel(bar)
    local flag = bar.flag
    local w = math.max(0, math.min(1, flag.shown)) * (bar.w - 4)
    bar.fill:SetHidden(w < 0.2)
    bar.fill:SetDimensions(math.max(0.1, w * bar.s), (BAR_H - 4) * bar.s)
    bar.fill:SetTextureCoords(0, w / 8, 0, 1)
    -- black line where the two colours meet
    bar.edge:SetHidden(w < 1 or w > bar.w - 5)
    bar.edge:ClearAnchors()
    bar.edge:SetAnchor(TOPLEFT, win, TOPLEFT, (bar.x + 2 + w) * bar.s, (bar.y + 2) * bar.s)
    bar.edge:SetDimensions(bar.s, (BAR_H - 4) * bar.s)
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
        if goal ~= flag.progress and flag.shown == goal and now - flag.aimed > flag.gap * 1.5 then
            goal, flag.goal, flag.rate = flag.progress, flag.progress, 0.1
        end
        if flag.shown ~= goal then
            local step = (flag.rate or 1) * dt
            if math.abs(goal - flag.shown) <= step then
                flag.shown = goal
            else
                flag.shown = flag.shown + (goal > flag.shown and step or -step)
            end
            SetFill(bar)
        end
        if flag.shown ~= flag.progress then moving = true end
    end
    if not moving then
        EVENT_MANAGER:UnregisterForUpdate(P.name .. "Glide")
        P.gliding = false
    end
end

function P.StartGlide()
    if P.gliding or not win or win:IsHidden() then return end
    P.gliding = true
    EVENT_MANAGER:RegisterForUpdate(P.name .. "Glide", 0, Glide)
end

local BLACK = { 0, 0, 0 }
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
    local row = Begin()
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

local function EnergyLabel(bar)
    return "ENERGY " .. math.floor(bar.shown * 100 + 0.5) .. "%"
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
            SetFill(bars[i])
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
    return (exact and "" or "ABOUT ") .. percent .. "%"
end

local function Card(card, y, s, inner)
    local sv = P.sv
    local owner = P.Alliance(card.owner)
    local row = Begin()
    PutIcon(row, 0, card.icon, owner.color, s)
    local status = sv.showWords and card.status or ""
    local statusColor = P.ALLIANCE[card.side] and P.ALLIANCE[card.side].color or sv.colFlag
    if status == "" or ICON + (#card.name + #status) * ADVANCE + 3 > inner then
        PutText(row, ICON, card.name, sv.colText, s, inner)
        if status ~= "" then
            Finish(row, y, s)
            y = y + LINE
            row = Begin()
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
        row = Begin()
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
        row = Begin()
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
local function Preview()
    local sv = P.sv
    local AD, E, D = ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT
    local a, e, d = P.ALLIANCE[AD], P.ALLIANCE[E], P.ALLIANCE[D]
    local now, T = GetFrameTimeSeconds(), sv.colText
    local all = {
        { "logDef", "tick", P.TICK_GREEN, { { "D-TICK +12.4K ", sv.colDef }, { "ARRIUS", T } } },
        { "logAttack", "swords", sv.colAttack, { { "ROEBECK", a.color }, { " UNDER ATTACK", sv.colAttack } } },
        { "logOff", "tick", P.TICK_GREEN, { { "O-TICK +6,000 ", sv.colOff }, { "ASH", T } } },
        { "logKeeps", "keep", d.color, { { "DC", d.color }, { " TOOK ASH FROM ", T }, { "AD", a.color } }, D },
        { "logScrolls", nil, a.color, { { "@METRO", e.color }, { " HAS TAKEN ", T }, { "", a.color, icon = "scroll" }, { "MNEM", a.color } } },
        { "logHammer", "hammer", a.color, { { "@SMASHY", a.color }, { " HAS HAMMER", sv.colHammer } } },
        { "logSiege", "catapult", d.color, { { "SIEGE BRK ", sv.colSiege }, { "DC 8 ", d.color }, { "AD 4", a.color } } },
        { "logResources", "mill", a.color, { { "AD", a.color }, { " TOOK ALESSIA MILL FROM ", T }, { "EP", e.color } }, AD },
        { "logHeld", "shield", e.color, { { "EP", e.color }, { " HELD ARRIUS", T } }, E },
        { "logEmperor", "crown", d.color, { { "@KINGPIXEL", d.color }, { " IS EMPEROR", T } } },
        { "logOutposts", "outpost", e.color, { { "EP", e.color }, { " TOOK SEJANUS FROM ", T }, { "DC", d.color } }, E },
        { "logTowns", "keep", a.color, { { "AD", a.color }, { " TOOK VLASTARUS FROM ", T }, { "EP", e.color } }, AD },
        { "logScrollCaps", nil, e.color, { { "DC", d.color }, { " CAPPED ", T }, { "", e.color, icon = "scroll" }, { "GHARTOK", e.color }, { " AT ASH", T } } },
        { "logGates", "gate", T, { { "GATE OF ALTADOON OPEN", T } } },
    }
    local list = {}
    for _, p in ipairs(all) do
        if P.IsShown({ kind = p[1], side = p[5] }) then list[#list + 1] = { icon = p[2], color = p[3], parts = p[4], time = now - #list * 70 } end
    end
    local count = #list
    if count > 0 then
        for i = count + 1, sv.lines do
            local p = list[(i - 1) % count + 1]
            list[i] = { icon = p.icon, color = p.color, parts = p.parts, time = now - i * 70 }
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
            people = { { alliance = D, count = 24 }, { alliance = AD, count = 17 } },
            onFlag = { holding = 9, holdingAlliance = D, against = 4, againstAlliance = AD },
        },
        {
            name = "BLEAKERS", icon = "outpost", owner = E, status = "FIRST FLAG DEFENDING", side = E, flags = previewDefend,
            siege = { { alliance = D, count = 4, kinds = { "ballista" } }, { alliance = E, count = 2, kinds = { "catapult" } } },
            people = { { alliance = D, count = 11 }, { alliance = E, count = 6 } },
        },
        { name = "ARRIUS", icon = "keep", owner = D, status = "", flags = {}, siege = { { alliance = AD, count = 6, kinds = { "catapult" } } }, people = {} },
    }
    return list, status, { def = 24100, defCount = 3, off = 12000, offCount = 2 }, cards
end

-- The whole panel --------------------------------------------------------
function P.Draw()
    local sv = P.sv
    local now = GetFrameTimeSeconds()
    local log, status, ticks, cards = P.log, P.status, P.ticks, P.cards
    if P.preview then log, status, ticks, cards = Preview() end

    -- "base" is one font pixel at the overall size. Every part can be bigger or smaller than that.
    local base = sv.scale / 50
    local s = base
    local innerUnits = (sv.width * ADVANCE + 1) * base
    local inner = innerUnits / s
    LINE, BAR_H, SIEGE, PAD = 13 + sv.spacing, sv.barHeight, sv.siegeSize, EDGE
    rowCount, solidCount, barCount = 0, 0, 0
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
        local row = Begin()
        PutParts(row, math.max(0, (inner - PartsWidth(parts)) / 2), parts, s, inner + 1)
        Finish(row, y, s)
        P.alertRow = row
        y = y + 13
        Use(100)
        return true
    end

    if sv.showTitle then
        local title = P.TITLES[sv.title] or P.TITLES[1]
        Use(math.min(sv.sizeTitle, 100 * innerUnits / base / (#title * ADVANCE + 1)))
        local row = Begin()
        PutText(row, math.floor((inner - #title * ADVANCE) / 2), title, sv.colTitle, s, inner, 0)
        Finish(row, y, s)
        y = y + 11
        Divider()
    end
    if (sv.alertPlace == 1 or sv.alertPlace == 4) and AlertLine() then Divider() end

    Use(sv.sizeTop)
    local top = y
    if sv.rowDef then
        y = StatRow("tick", P.TICK_GREEN, "D-TICKS", sv.colDef, P.ShortNumber(ticks.def) .. " X" .. ticks.defCount, sv.colValue, y, s, inner)
    end
    if sv.rowOff then
        y = StatRow("tick", P.TICK_GREEN, "O-TICKS", sv.colOff, P.ShortNumber(ticks.off) .. " X" .. ticks.offCount, sv.colValue, y, s, inner)
    end
    if sv.rowHammer then
        local h = status.hammer
        local held = h and h.state == "held"
        local times = P.preview and { spawned = GetTimeStamp() - 12 * 60 } or P.hammerTimes or {}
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
    local open = y > top       -- something above that still needs a line under it

    for i = 1, sv.showFights and math.min(sv.cards, #cards) or 0 do
        if open then Divider() end
        Use(sv.sizeFight)
        y = Card(cards[i], y, s, inner)
        open = true
    end

    -- log lines
    local show = {}
    for _, entry in ipairs(log) do
        if not sv.showLog or #show >= sv.lines then break end
        if not P.preview and not P.IsShown(entry) then
            -- hidden in the settings
        elseif P.preview or sv.fadeMinutes == 0 or now - entry.time < sv.fadeMinutes * 60 then show[#show + 1] = entry end
    end
    if open and #show > 0 then Divider() end
    Use(sv.sizeLog)
    P.newestRow = nil
    local first, last, step = 1, #show, 1
    if not sv.newestTop then first, last, step = #show, 1, -1 end
    for i = first, last, step do
        local entry = show[i]
        local row = Begin()
        local x = 0
        if sv.showAge then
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
    end

    y = y + math.max(0, -sv.spacing)
    if sv.alertPlace == 2 and P.alertNow then
        if rowCount > 0 then Divider() end
        AlertLine()
    end
    Use(100)
    PAD = EDGE
    local total = sv.width * ADVANCE + 1 + EDGE * 2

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

    for i = rowCount + 1, #rows do rows[i].control:SetHidden(true) end
    for i = solidCount + 1, #solids do solids[i]:SetHidden(true) end
    for i = barCount + 1, #bars do
        bars[i].back:SetHidden(true)
        bars[i].fill:SetHidden(true)
        bars[i].edge:SetHidden(true)
        bars[i].label.control:SetHidden(true)
    end

    local w, h = total * s, height * s
    win:SetDimensions(w, h)
    Place(box, s, s, w - 2 * s, h - 2 * s)
    box:SetColor(sv.colBg[1], sv.colBg[2], sv.colBg[3], sv.bgOpacity / 100)
    box:SetHidden(empty or sv.bgOpacity == 0)

    -- always fully on screen, and the top stays put when the box grows
    local gw, gh = GuiRoot:GetDimensions()
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, math.max(0, gw - w) * sv.x / 100, math.max(0, math.min(gh * sv.y / 100, gh - h)))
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
        if P.alertRow then P.alertRow.control:SetAlpha(alpha) end
        if count >= 6 then EVENT_MANAGER:UnregisterForUpdate(id) end
    end)
end

local function NextAlert()
    P.alertNow = table.remove(queue, 1)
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

-- "setting" is the switch that turns this kind of warning on or off
function P.Alert(setting, parts, test)
    if not alert or not P.sv[setting] or not (P.hudShown or test) then return end
    if parts[1].icon == nil and parts[1][1]:sub(1, 1) == "@" then parts[1].shrink = true end
    if test then queue, P.alertNow = {}, nil end
    if #queue >= 4 then table.remove(queue, 1) end
    queue[#queue + 1] = { parts = parts, test = test }
    if not P.alertNow then NextAlert() end
end

-- New lines blink three times, then all updating stops
local function Blink()
    local id = P.name .. "Blink"
    EVENT_MANAGER:UnregisterForUpdate(id)
    if P.blinkRow then P.blinkRow.control:SetAlpha(1) end
    P.blinkRow = P.newestRow
    if not P.blinkRow then return end
    local count = 0
    EVENT_MANAGER:RegisterForUpdate(id, 120, function()
        count = count + 1
        P.blinkRow.control:SetAlpha((count % 2 == 1 and count < 6) and 0.25 or 1)
        if count >= 6 then EVENT_MANAGER:UnregisterForUpdate(id) end
    end)
end

-- However many things happen at once, the panel redraws at most 5 times a second
function P.Redraw(isNew)
    if not win then return end
    P.wantBlink = P.wantBlink or isNew
    if P.pending or win:IsHidden() then return end
    P.pending = true
    zo_callLater(function()
        P.pending = false
        local blink = P.wantBlink
        P.wantBlink = false
        if win:IsHidden() then return end
        P.Draw()
        if blink and P.sv.blink and not P.preview then Blink() end
    end, 200)
end

function P.UpdateVisible()
    local show = P.preview or (P.sv.enabled and P.active and P.hudShown)
    win:SetHidden(not show)
    if show then
        P.Draw()
    elseif P.gliding then
        EVENT_MANAGER:UnregisterForUpdate(P.name .. "Glide")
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
        P.UpdateVisible()
    end
    HUD_SCENE:RegisterCallback("StateChange", OnScene)
    HUD_UI_SCENE:RegisterCallback("StateChange", OnScene)
    P.window = win
end
