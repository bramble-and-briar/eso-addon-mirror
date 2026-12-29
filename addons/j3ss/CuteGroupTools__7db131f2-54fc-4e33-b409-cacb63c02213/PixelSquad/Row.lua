-- One group member: name, crown, callouts (ULTED! / DIED!), health and shield bar, magicka and stamina lines, two ultimates.
local PS = PixelSquad

local WHITE = "PixelSquad/textures/white.dds"
local CROWN, CROWN_SMALL = "PixelSquad/textures/crown.dds", "PixelSquad/textures/crown_small.dds"
local CROWN_H = 14               -- crown height at crown size 1; its art is 40 x 36
local GLOW = "PixelSquad/textures/glow.dds"
local NAME_H = 15                -- room above the bar for the name, at name size 1
local NAME_H_COMPACT = 12        -- the same, with letters and crown resting on the bar
local CROWN_SINK = 2             -- how far the crown sits into the bar when compact
local GLOW_RATIO = 5 / 26         -- how far the glow art reaches past the box it surrounds

local seeds = 0                  -- gives every player their own flicker
local Row = {}
Row.__index = Row
PS.Row = Row

local function Tex(parent, level, file)
    local t = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    t:SetTexture(file or WHITE)
    t:SetDrawLayer(DL_CONTROLS)
    t:SetDrawLevel(level)
    return t
end

local function Put(control, parent, px, x, y, w, h)
    -- Every edge lands on a screen pixel, and shapes that share an edge round it the same way.
    -- That keeps lines clean, with no gaps, at any size.
    local left, top = PS.Snap(x * px), PS.Snap(y * px)
    local one = 1 / GetUIGlobalScale()
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, left, top)
    control:SetDimensions(zo_max(one, PS.Snap((x + w) * px) - left), zo_max(one, PS.Snap((y + h) * px) - top))
end

-- Box with cut pixel corners: background, black outer line, coloured inner line.
local function MakeBox(parent, level)
    local box = { parent = parent, back = Tex(parent, level), outer = {}, inner = {} }
    for i = 1, 4 do
        box.outer[i] = Tex(parent, level + 1)
        box.inner[i] = Tex(parent, level + 2)
    end
    return box
end

local function PutRing(ring, parent, px, x, y, w, h)
    Put(ring[1], parent, px, x + 1, y, w - 2, 1)
    Put(ring[2], parent, px, x + 1, y + h - 1, w - 2, 1)
    Put(ring[3], parent, px, x, y + 1, 1, h - 2)
    Put(ring[4], parent, px, x + w - 1, y + 1, 1, h - 2)
end

local function PutBox(box, px, x, y, w, h)
    Put(box.back, box.parent, px, x + 1, y + 1, w - 2, h - 2)
    PutRing(box.outer, box.parent, px, x, y, w, h)
    PutRing(box.inner, box.parent, px, x + 1, y + 1, w - 2, h - 2)
end

local function Paint(texture, color)
    texture:SetColor(color[1], color[2], color[3], color[4])
end

local function PaintRing(ring, color)
    for i = 1, 4 do Paint(ring[i], color) end
end

-- Letter size, kept to whole screen pixels when "snapSize" is on.
local function LetterScale(sv, px, wanted)
    if not sv.snapSize then return wanted end
    local cell = zo_round(px * GetUIGlobalScale())
    return zo_max(1, zo_floor(wanted * cell + 0.01)) / cell
end

-- Space before the first ult box and between the two. Compact boxes share their black outline.
function Row.UltGap(sv) return sv.compact and -1 or 2 end
function Row.UltSpace(sv) return sv.compact and -1 or 1 end

function Row.Metrics(sv, px)
    local nameScale = LetterScale(sv, px, sv.nameScale)
    local nameHeight = zo_ceil((sv.compact and NAME_H_COMPACT or NAME_H) * nameScale)
    if sv.showCrown then
        local crown = zo_ceil(CROWN_H * sv.crownScale) + (sv.compact and -CROWN_SINK or 1)
        nameHeight = zo_max(nameHeight, crown)
    end
    local lines = sv.showLines and (sv.lineHeight * 2 + 2) or 0
    local box = sv.barHeight + lines
    local width = sv.barWidth + (sv.showUlts and (box * 2 + Row.UltGap(sv) + Row.UltSpace(sv)) or 0)
    return width, nameHeight + box + sv.rowGap, box, lines, nameHeight, nameScale
end

function Row:New(parent)
    local root = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    seeds = seeds + 1
    local row = setmetatable({ root = root, seed = seeds * 0.77, shown = {}, ults = {}, lines = {}, glowOn = {}, lineGoal = {}, lineDrawn = {} }, Row)

    row.bar = MakeBox(root, 10)
    row.fill = Tex(root, 14)
    row.shield = Tex(root, 14)
    row.shine = Tex(root, 15)
    row.shade = Tex(root, 15)
    row.extra = Tex(root, 16)

    row.linesBack = Tex(root, 9)
    for i = 1, 2 do
        row.lines[i] = { back = Tex(root, 10), fill = Tex(root, 11) }
    end

    for i = 1, 2 do
        local holder = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
        local ult = { holder = holder, glow = Tex(holder, 5, GLOW), box = MakeBox(holder, 10) }
        ult.icon = Tex(holder, 14)
        ult.text = PS.Text:New(holder, 20)
        row.ults[i] = ult
    end

    -- Moving edges may sit between screen pixels, otherwise slow changes look like steps.
    for _, moving in ipairs({ row.fill, row.shield, row.extra, row.shine, row.shade, row.lines[1].fill, row.lines[2].fill }) do
        moving:SetPixelRoundingEnabled(false)
    end

    row.crown = Tex(root, 20, CROWN)
    row.name = PS.Text:New(root, 20, "name")
    row.health = PS.Text:New(root, 20)
    row.callout = PS.Text:New(root, 24)
    row.callout:SetHidden(true)
    row.crown:SetHidden(true)
    return row
end

-- "wide" and "tall" stretch the health bar over the ult boxes or the magicka and stamina lines.
function Row:Layout(sv, px, x, y)
    local root, W, H, L = self.root, sv.barWidth, sv.barHeight, sv.lineHeight
    local width, height, box, lines, top, k = Row.Metrics(sv, px)
    self.sizeX, self.sizeY = x, y
    if self.wide then W = width end
    if self.tall then H, lines = box, 0 end
    self.px, self.W, self.top, self.k = px, W, top, k
    local crownHeight = CROWN_H * sv.crownScale
    self.crownWidth = zo_ceil(crownHeight * 40 / 36)
    -- Name letters are 15 units tall and drawn as tall as the callout's. Whole pixels when there is room for them.
    local letter = 10 / 15 * sv.nameScale
    local cell = letter * px * GetUIGlobalScale()
    if sv.snapSize and cell >= 2 then letter = letter * zo_round(cell) / cell end
    self.nameLetter = letter
    self.textTop = zo_max((sv.compact and 1 or 2) * k, top - (sv.compact and 11 or 13) * k)
    self.fillLeft = PS.Snap(3 * px)
    self.fillWidth = PS.Snap((W - 3) * px) - self.fillLeft
    root:ClearAnchors()
    root:SetAnchor(TOPLEFT, root:GetParent(), TOPLEFT, PS.Snap(x * px), PS.Snap(y * px))
    root:SetDimensions(width * px, height * px)

    PutBox(self.bar, px, 0, top, W, H)
    Put(self.fill, root, px, 3, top + 3, W - 6, H - 6)
    self.barTop, self.barHeight = top + 3, H - 6
    Put(self.shield, root, px, 3, top + 3, 1, H - 6)
    Put(self.extra, root, px, 3, top + 3, 1, zo_max(2, zo_floor((H - 6) * 0.3)))
    Put(self.shine, root, px, 3, top + 3, W - 6, 2)
    Put(self.shade, root, px, 3, top + H - 5, W - 6, 2)

    self.linesBack:SetHidden(lines == 0)
    for i = 1, 2 do self.lines[i].back:SetHidden(lines == 0) end
    self.calloutY = nil
    if lines > 0 then
        Put(self.linesBack, root, px, 1, top + H - 1, W - 2, lines + 1)
        for i = 1, 2 do
            local lineTop = top + H + (i - 1) * (L + 1)
            Put(self.lines[i].back, root, px, 2, lineTop, W - 4, L)
            Put(self.lines[i].fill, root, px, 2, lineTop, W - 4, L)
        end
    end
    self.lineWidth = PS.Snap((W - 2) * px) - PS.Snap(2 * px)

    local ultScale = LetterScale(sv, px, zo_min(sv.numberScale, (box - 6) / (sv.ultText == "points" and 22 or 15)))
    for i = 1, 2 do
        local ult = self.ults[i]
        Put(ult.holder, root, px, sv.barWidth + Row.UltGap(sv) + (i - 1) * (box + Row.UltSpace(sv)), top, box, box)
        PutBox(ult.box, px, 0, 0, box, box)
        Put(ult.icon, ult.holder, px, 3, 3, box - 6, box - 6)
        local spill = box * GLOW_RATIO
        Put(ult.glow, ult.holder, px, -spill, -spill, box + spill * 2, box + spill * 2)
        ult.text:Place(px, ultScale, zo_floor(box / 2), (box - 10 * ultScale) / 2, CENTER)
    end

    Put(self.crown, root, px, W - 1 - self.crownWidth, top - crownHeight + (sv.compact and CROWN_SINK or 0), crownHeight * 40 / 36, crownHeight)
    -- The smaller copy of the art stays cleaner when the crown is tiny.
    self.crown:SetTexture(crownHeight * px * GetUIGlobalScale() < 100 and CROWN_SMALL or CROWN)
    local healthScale = LetterScale(sv, px, zo_min(sv.numberScale, (H - 4) / 10))
    self.health:Place(px, healthScale, 7, top + (H - 10 * healthScale) / 2, LEFT, W - 12)
    self.shown = {}
end

function Row:Paint(sv)
    local c = sv.colors
    self.bar.back:SetColor(c.barBack[1], c.barBack[2], c.barBack[3], c.barBack[4] * sv.barBackOpacity / 100)
    PaintRing(self.bar.outer, c.outline)
    Paint(self.linesBack, c.outline)
    Paint(self.crown, c.crownTint)
    self.shine:SetColor(1, 1, 1, 0.40)
    self.shade:SetColor(0, 0, 0, 0.22)
    Paint(self.shield, c.shield)
    Paint(self.extra, c.shield)
    for i = 1, 2 do
        Paint(self.lines[i].back, c.lineBack)
        Paint(self.lines[i].fill, i == 1 and c.magicka or c.stamina)
        local ult = self.ults[i]
        Paint(ult.box.back, c.outline)
        PaintRing(ult.box.outer, c.outline)
        Paint(ult.glow, c.glow)
        ult.text:SetColors(c.ultText, c.textOutline)
    end
    self.shown = {}
end

-- Runs a setter only when the value differs from what is already on screen.
local function Changed(row, key, value)
    if row.shown[key] == value then return false end
    row.shown[key] = value
    return true
end

local function HealthString(sv, m)
    if not m.online then return sv.offlineText end
    if m.dead or m.maxHealth <= 0 then return "" end
    local percent = m.maxHealth > 0 and zo_floor((m.ratio or m.health / m.maxHealth) * 100 + 0.5) or 0
    local value = m.health >= 1000 and string.format("%.1fk", zo_floor(m.health / 100) / 10) or tostring(m.health)
    if sv.healthText == "value" then return value end
    if sv.healthText == "percent" then return percent .. "%" end
    if sv.healthText == "both" then return value .. " " .. percent .. "%" end
    return ""
end

-- Text, colours and icons. Called ten times a second.
function Row:Refresh(sv, m, now)
    local c = sv.colors
    if self.member ~= m then
        self.member = m
        self.barNow, self.lineNow = nil, {}
        self.barSpeed, self.lineSpeed = 0, {}
        self.shieldNow, self.shieldSpeed, self.wasLow = nil, 0, nil
        self.shown = {}
    end

    local wide = sv.fillGaps and sv.showUlts and not m.hasUlts
    local tall = sv.fillGaps and sv.showLines and not m.hasPools
    if wide ~= (self.wide or false) or tall ~= (self.tall or false) then
        self.wide, self.tall = wide, tall
        self:Layout(sv, self.px, self.sizeX, self.sizeY)
        self:Paint(sv)
    end

    local alive = m.online and not m.dead
    if Changed(self, "alpha", (m.online and not m.inRange) and sv.rangeFade or 100) then
        self.root:SetAlpha(self.shown.alpha / 100)
    end

    self.name:SetText(m.name)
    self.name:SetColors(m.isLeader and c.nameLeader or m.isSelf and c.nameSelf or c.nameOther, c.textOutline)
    self.health:SetText(HealthString(sv, m))
    self.health:SetColors(not m.online and c.offlineText or c.healthText, c.textOutline)

    if Changed(self, "border", not m.online and "offline" or m.dead and "dead" or "normal") then
        PaintRing(self.bar.inner, not m.online and c.offline or m.dead and c.dead or c.barBorder)
    end

    local percent = m.maxHealth > 0 and (m.ratio or m.health / m.maxHealth) or 0
    self.barGoal = alive and zo_clamp(percent, 0, 1) or 0
    self.shieldGoal = (alive and sv.showShield) and m.shield or 0
    -- While the bar drains after a death or disconnect it keeps the colour it had.
    local low = sv.lowHealth > 0 and m.maxHealth > 0 and percent * 100 <= sv.lowHealth
    if not alive then low = self.wasLow or false end
    self.wasLow = low
    if Changed(self, "low", low) then
        local color = self.shown.low and c.barLow or c.bar
        Paint(self.fill, color)
    end

    local lines = m.online and not self.tall
    if sv.showLines and Changed(self, "lines", lines) then
        self.linesBack:SetHidden(not lines)
        for i = 1, 2 do self.lines[i].back:SetHidden(not lines) end
    end
    self.lineGoal[1], self.lineGoal[2] = alive and m.magicka or 0, alive and m.stamina or 0

    -- Ultimates
    for i = 1, 2 do
        local ult, data = self.ults[i], m.ults[i]
        if Changed(self, "ultHidden" .. i, not (sv.showUlts and m.online and not self.wide)) then
            ult.holder:SetHidden(self.shown["ultHidden" .. i])
        end
        local known = data.icon ~= nil
        if Changed(self, "ultIcon" .. i, data.icon or "") then
            ult.icon:SetHidden(not known)
            if known then ult.icon:SetTexture(data.icon) end
        end
        local charge = (known and m.ult and data.cost > 0) and m.ult / data.cost or 0
        local ready = charge >= 1 and alive
        if Changed(self, "ultReady" .. i, ready) then
            PaintRing(ult.box.inner, ready and c.ultReady or c.ultBorder)
            ult.icon:SetDesaturation(ready and 0 or 0.8)
            local shade = ready and 1 or 0.55
            ult.icon:SetColor(shade, shade, shade, 1)
            ult.glow:SetHidden(not (ready and sv.showGlow))
        end
        self.glowOn[i] = ready and sv.showGlow
        local label = ""
        if known and m.ult and data.cost > 0 and charge < 1 and sv.ultText ~= "none" then
            label = sv.ultText == "points" and tostring(m.ult) or tostring(zo_floor(zo_min(charge, 0.99) * 100))
        end
        ult.text:SetText(label)
    end

    -- Top line: crown on the right, the callout beside it, and the name gets what is left.
    local died = sv.showDied and m.online and m.dead
    local ulted = not died and sv.showUlted and alive and (m.ultedUntil or 0) > now
    self.calling = died and "died" or ulted and "ulted" or nil
    self.calledAt = died and m.diedAt or m.ultedAt

    local crown = m.isLeader and sv.showCrown
    local right = self.W - 3
    if self.calling then
        self.callout:SetText(died and sv.diedText or sv.ultedText)
        -- On a very short bar the callout matters more than the crown.
        if crown and self.callout.fullWidth + self.crownWidth + 8 > self.W then crown = false end
        if crown then right = right - self.crownWidth - 2 end
        self.calloutRight = right
        self.callout:Place(self.px, self.k, right, self.calloutY or self.textTop, RIGHT, right - 3)
        right = right - self.callout.width - 4
    elseif crown then
        right = right - self.crownWidth - 2
    end
    if Changed(self, "crown", crown) then self.crown:SetHidden(not crown) end
    if Changed(self, "calling", self.calling or false) then self.callout:SetHidden(not self.calling) end
    local room = right - 4
    if Changed(self, "nameHidden", room < 16 * self.k) then self.name:SetHidden(self.shown.nameHidden) end
    if not self.shown.nameHidden then self.name:Place(self.px, self.nameLetter, 4, self.textTop, LEFT, room) end
end

-- Eases a bar toward its goal: it speeds up and slows down gently instead of jumping.
-- Keeps its speed between frames, so a new hit mid-move blends into the same motion.
local function Glide(current, goal, speed, glide, seconds)
    if not current or glide <= 0 then return goal, 0 end
    if zo_abs(goal - current) < 0.0005 and zo_abs(speed) < 0.005 then return goal, 0 end
    local omega = 2 / glide
    local x = omega * seconds
    local decay = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x)
    local change = current - goal
    local pull = (speed + omega * change) * seconds
    local value = goal + (change + pull) * decay
    if (goal > current) == (value > goal) then return goal, 0 end
    return value, (speed - omega * pull) * decay
end

-- Brightness of a ready glow, 0 to 1. Three waves that never line up give an uneven, candle-like flicker.
-- Only the brightness changes: nothing is created, moved or resized.
local function GlowLevel(sv, now, seed)
    if sv.glowStyle == "steady" then return 1 end
    if sv.glowStyle == "pulse" then return 0.72 + 0.28 * math.sin(now / 260 + seed) end
    local t = now / 1000 + seed * 10
    local wave = math.sin(t * 5.3) * 0.45 + math.sin(t * 11.7 + 1.3) * 0.35 + math.sin(t * 23.1 + 0.6) * 0.20
    return 1 - (0.5 - 0.5 * wave) * sv.flicker / 100
end

local function SetFill(texture, width)
    texture:SetHidden(width < 0.5)
    if width >= 0.5 then texture:SetWidth(width) end
end

-- Shield fills the missing health; what does not fit runs back over the health as a thin strip.
function Row:DrawShield(health, shield)
    local full, px, root = self.fillWidth, self.px, self.root
    local missing = zo_min(shield, 1 - health)
    local extra = zo_min(shield - missing, health)
    SetFill(self.shield, missing * full)
    SetFill(self.extra, extra * full)
    if missing * full >= 0.5 then
        self.shield:ClearAnchors()
        self.shield:SetAnchor(TOPLEFT, root, TOPLEFT, self.fillLeft + health * full, PS.Snap(self.barTop * px))
    end
    if extra * full >= 0.5 then
        self.extra:ClearAnchors()
        self.extra:SetAnchor(TOPLEFT, root, TOPLEFT, self.fillLeft + (health - extra) * full, PS.Snap(self.barTop * px))
    end
end

-- Smooth movement. Called every frame.
function Row:Animate(sv, now, delta)
    local m = self.member
    if not m or not self.barGoal then return end
    local seconds = zo_min(delta, 100) / 1000
    local glide = sv.glide / 1000
    local health, shield, magicka, stamina = PS.ReadLive(m, now)
    if health then self.barGoal, self.shieldGoal = health, sv.showShield and shield or 0 end
    if magicka then self.lineGoal[1], self.lineGoal[2] = magicka, stamina end

    local bar
    bar, self.barSpeed = Glide(self.barNow, self.barGoal, self.barSpeed or 0, glide, seconds)
    local shieldNow
    shieldNow, self.shieldSpeed = Glide(self.shieldNow, self.shieldGoal, self.shieldSpeed or 0, glide, seconds)
    shieldNow = zo_max(0, shieldNow)
    local barMoved = bar ~= self.barNow or not self.shown.fill
    if barMoved then
        SetFill(self.fill, bar * self.fillWidth)
    end
    if barMoved or shieldNow ~= self.shieldNow then
        self:DrawShield(bar, shieldNow)
        local shine = sv.barShine and zo_min(1, bar + shieldNow) * self.fillWidth or 0
        SetFill(self.shine, shine)
        SetFill(self.shade, shine)
    end
    self.barNow, self.shieldNow, self.shown.fill = bar, shieldNow, true

    -- Shared values arrive in steps about a second apart, so those lines glide for longer.
    local lineGlide = (glide > 0 and not m.isSelf and m.online and not m.dead) and zo_max(glide, 0.45) or glide
    for i = 1, 2 do
        local line
        line, self.lineSpeed[i] = Glide(self.lineNow[i], self.lineGoal[i], self.lineSpeed[i] or 0, lineGlide, seconds)
        if line ~= self.lineNow[i] or self.lineDrawn[i] ~= self.shown then
            self.lineNow[i], self.lineDrawn[i] = line, self.shown
            SetFill(self.lines[i].fill, sv.showLines and not self.tall and line * self.lineWidth or 0)
        end
        if self.glowOn[i] then
            local pulse = GlowLevel(sv, now, self.seed + i * 1.7)
            local g = sv.colors.glow
            self.ults[i].glow:SetColor(g[1], g[2], g[3], g[4] * pulse)
        end
    end

    if self.calling then
        local c = sv.colors
        local age = now - (self.calledAt or now)
        local hop = 0
        if age < 60 then hop = 3 elseif age < 120 then hop = -1 elseif age < 180 then hop = -2 elseif age < 240 then hop = -1 end
        self.calloutY = self.textTop + hop * self.k
        self.callout:Place(self.px, self.k, self.calloutRight, self.calloutY, RIGHT, self.calloutRight - 3)
        local flash = age < 900 and zo_floor(age / 110) % 2 == 0
        local died = self.calling == "died"
        self.callout:SetColors(flash and (died and c.diedFlash or c.ultedFlash) or (died and c.died or c.ulted), c.textOutline)
    end
end

function Row:SetHidden(hidden)
    self.root:SetHidden(hidden)
    if hidden then self.member = nil end
end
