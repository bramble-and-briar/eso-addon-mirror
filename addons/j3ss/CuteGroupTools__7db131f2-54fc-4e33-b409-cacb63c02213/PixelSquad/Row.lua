-- One group member: class, CP, name, crown, callouts, health and shield bar, magicka and stamina lines, two ultimates.
local PS = PixelSquad
local Tex, Put, Paint = PS.Tex, PS.Put, PS.Paint

local CROWN = "PixelSquad/textures/crown.dds"
local CROWN_H = 11               -- crown height at crown size 1
local CROWN_RATIO = 28 / 16      -- its art is 28 x 16
local GLOW, GLOW_ROUND = "PixelSquad/textures/glow.dds", "PixelSquad/textures/glow_round.dds"
local NAME_H = 15                -- room above the bar for the name, at name size 1
local NAME_H_COMPACT = 12        -- the same, with letters and crown resting on the bar
local CROWN_SINK = 1             -- how far the crown sits into the bar when compact
local GLOW_SPILL = 5 / 26        -- how far the glow art reaches past the box it surrounds
local ROUND_SPILL = 10 / 26
local ULT_HIDDEN, ULT_ICON, ULT_READY = { "uh1", "uh2" }, { "ui1", "ui2" }, { "ur1", "ur2" }
local BURSTS = { flash = "burst_flash", wave = "burst_wave", stars = "burst_stars", confetti = "burst_confetti", bolts = "burst_bolts" }
local GLOSS, GLOSS_SHADE = { { 1, 1, 1, 0.38 } }, { { 0, 0, 0, 0.20 } }

local seeds = 0                  -- gives every player their own flicker
local Row = {}
Row.__index = Row
PS.Row = Row

-- Letter size, kept to whole screen pixels when "snapSize" is on.
local function LetterScale(sv, px, wanted)
    if not sv.snapSize then return wanted end
    local cell = zo_round(px * GetUIGlobalScale())
    return zo_max(1, zo_floor(wanted * cell + 0.01)) / cell
end

-- A font drawn so its capitals are 10 art pixels tall at size 1.
local function FontScale(font, scale) return 10 / PS.FONTS[font].capHeight * scale end

-- Outline, border and the space they take, thinned out when the box is too small to hold them.
local function Edges(sv, w, h)
    local room = zo_max(0, zo_floor((zo_min(w, h) - 3) / 2))
    local outline = zo_min(sv.outlineSize, room)
    local border = zo_min(sv.borderSize, zo_max(0, room - outline - 1))
    return outline, border, outline + border + (border > 0 and 1 or 0)
end

-- Everything that is the same for all rows, worked out once per layout.
function Row.Metrics(sv, px)
    local M = {}
    M.k = LetterScale(sv, px, sv.nameScale)
    M.top = zo_ceil((sv.compact and NAME_H_COMPACT or NAME_H) * M.k)
    if sv.showCrown then
        M.top = zo_max(M.top, zo_ceil(CROWN_H * sv.crownScale) + (sv.compact and -CROWN_SINK or 1))
    end
    M.lines = sv.showLines and (sv.lineHeight * 2 + 2) or 0
    M.body = sv.barHeight + M.lines
    M.ultW = sv.ultMatch and M.body or sv.ultWidth
    M.ultH = sv.ultMatch and M.body or sv.ultHeight
    M.bodyTop = M.top
    local tallest = M.body
    if sv.showUlts and M.ultH > M.body then
        M.bodyTop = M.top + (M.ultH - M.body) / 2
        tallest = M.ultH
    end
    M.ultTop = M.bodyTop + (M.body - M.ultH) / 2
    M.width = sv.barWidth + (sv.showUlts and (M.ultW * 2 + sv.ultGap + sv.ultSpace) or 0)
    M.height = M.top + tallest + sv.rowGap
    M.outline, M.border, M.inset = Edges(sv, sv.barWidth, sv.barHeight)
    M.ultOutline, M.ultBorder, M.ultInset = Edges(sv, M.ultW, M.ultH)
    return M
end

-- Corner size in art pixels for a box of this height. 0 means straight corners.
local function Radius(sv, height, limit)
    if sv.corners ~= "round" then return 0 end
    return zo_floor(zo_min(height / 2, limit or 63) * sv.roundness / 100 + 0.5)
end

function Row:New(parent)
    local root = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    seeds = seeds + 1
    local row = setmetatable({ root = root, seed = seeds * 0.77, frame = seeds, shown = {}, ults = {}, lines = {}, glowOn = {},
        lineGoal = { 0, 0 }, lineDrawn = {}, lineNow = {}, lineSpeed = {}, stops = { {} } }, Row)

    row.bar = PS.NewFrame(root, 10)
    row.shield = PS.NewPill(root, 13)
    row.fill = PS.NewPill(root, 14)
    row.gloss, row.shade = PS.NewPill(root, 16), PS.NewPill(root, 16)
    row.extra = PS.NewPill(root, 17)

    row.linesBack = PS.NewPill(root, 7)
    for i = 1, 2 do
        row.lines[i] = { back = PS.NewPill(root, 8), fill = PS.NewPill(root, 9) }
    end

    for i = 1, 2 do
        local holder = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
        local ult = { holder = holder, glow = Tex(holder, 5, GLOW), box = PS.NewFrame(holder, 10) }
        ult.icon = Tex(holder, 13)
        ult.text = PS.Text:New(holder, 20)
        row.ults[i] = ult
    end

    row.crown = Tex(root, 20, CROWN)
    row.crown:SetHidden(true)
    row.class = Tex(root, 20)
    row.class:SetHidden(true)
    row.name = PS.Text:New(root, 20)
    row.cp = PS.Text:New(root, 20)
    row.health = PS.Text:New(root, 20)
    row.distance = PS.Text:New(root, 20)
    row.callout = PS.Text:New(root, 24)
    row.callout:SetHidden(true)
    return row
end

-- "wide" and "tall" stretch the health bar over the ult boxes or the magicka and stamina lines.
function Row:Layout(sv, px, x, y, M)
    local root, W, H, L = self.root, sv.barWidth, sv.barHeight, sv.lineHeight
    local lines, top, k, inset = M.lines, M.bodyTop, M.k, M.inset
    self.M, self.sizeX, self.sizeY = M, x, y
    if self.wide then W = M.width end
    if self.tall then H, lines = M.body, 0 end
    self.px, self.W, self.top, self.k = px, W, top, k
    root:ClearAnchors()
    root:SetAnchor(TOPLEFT, root:GetParent(), TOPLEFT, PS.Snap(x * px), PS.Snap(y * px))
    root:SetDimensions(M.width * px, M.height * px)

    -- Health bar
    local radius = Radius(sv, zo_min(W, H))
    self.bar:Set(sv, px, 0, top, W, H, radius, M.outline, M.border)
    self.fillLeft, self.fillTop = PS.Snap(inset * px), PS.Snap((top + inset) * px)
    self.fillWidth = zo_max(1, PS.Snap((W - inset) * px) - self.fillLeft)
    self.fillHeight = zo_max(0.5, PS.Snap((top + H - inset) * px) - self.fillTop)
    local inner = zo_min(zo_max(0, radius - inset) * px, self.fillHeight / 2)
    self.fillRadius = inner
    self.fill:Shape(inner, self.fillHeight)
    self.shield:Shape(inner, self.fillHeight, inner > 0)
    local strip = zo_max(2 * px, self.fillHeight * 0.3)
    self.extra:Shape(inner > 0 and strip / 2 or 0, strip)
    if sv.gloss == "bubble" then
        self.glossInset = zo_max(px, inner * 0.45)
        self.glossTop, self.shadeTop = self.fillHeight * 0.13, nil
        local tall = self.fillHeight * 0.30
        self.gloss:Shape(tall / 2, tall)
    else
        self.glossInset = inner * 0.75
        self.glossTop, self.shadeTop = 0, self.fillHeight - zo_max(px, self.fillHeight * 0.14)
        self.gloss:Shape(0, zo_max(px, self.fillHeight * 0.14))
        self.shade:Shape(0, zo_max(px, self.fillHeight * 0.14))
    end

    -- Magicka and stamina
    self.linesOn = lines > 0
    if self.linesOn then
        local round = radius > 0
        local side = round and zo_floor(radius * 0.5) or 0
        self.lineLeft = PS.Snap((side + 2) * px)
        self.lineWidth = PS.Snap((W - side - 2) * px) - self.lineLeft
        local backTop = PS.Snap((top + H - 1) * px)
        local backHeight = PS.Snap((top + H + lines) * px) - backTop
        self.linesBack:Shape(round and zo_min(L + 1, 3) * px or 0, backHeight)
        self.backLeft, self.backTop = PS.Snap((side + 1) * px), backTop
        self.backWidth = PS.Snap((W - side - 1) * px) - self.backLeft
        for i = 1, 2 do
            local line = self.lines[i]
            line.top = PS.Snap((top + H + (i - 1) * (L + 1)) * px)
            local tall = zo_max(1 / GetUIGlobalScale(), PS.Snap((top + H + (i - 1) * (L + 1) + L) * px) - line.top)
            line.back:Shape(round and tall / 2 or 0, tall)
            line.fill:Shape(round and tall / 2 or 0, tall)
        end
    end
    self.calloutY = nil

    -- Ultimates
    local uw, uh = M.ultW, M.ultH
    inset = M.ultInset
    local ultRadius = Radius(sv, zo_min(uw, uh), 10 + inset)
    ultRadius = zo_min(ultRadius, zo_floor(zo_max(inset, 1) * 3.4))
    local numbers = FontScale(sv.numberFont, 1)
    local widest = PS.Text.Width(sv.numberFont, sv.ultText == "points" and "288" or "88") * numbers
    local ultScale = LetterScale(sv, px, zo_min(sv.numberScale, (uw - inset * 2) / widest, (uh - inset) / 11))
    self.ultW, self.ultH = uw * px, uh * px
    for i = 1, 2 do
        local ult = self.ults[i]
        Put(ult.holder, root, px, sv.barWidth + sv.ultGap + (i - 1) * (uw + sv.ultSpace), M.ultTop, uw, uh)
        ult.x, ult.y = PS.Snap((sv.barWidth + sv.ultGap + (i - 1) * (uw + sv.ultSpace)) * px), PS.Snap(M.ultTop * px)
        ult.box:Set(sv, px, 0, 0, uw, uh, ultRadius, M.ultOutline, M.ultBorder)
        Put(ult.icon, ult.holder, px, inset, inset, uw - inset * 2, uh - inset * 2)
        -- A box that is not square shows the middle of the icon instead of stretching it.
        local iw, ih = uw - inset * 2, uh - inset * 2
        local cutX, cutY = zo_max(0, 1 - iw / ih) / 2, zo_max(0, 1 - ih / iw) / 2
        ult.icon:SetTextureCoords(cutX, 1 - cutX, cutY, 1 - cutY)
        local round = ultRadius - inset
        if round >= 1 and not ult.corners then ult.corners = PS.NewIconCorners(ult.holder, 14) end
        if ult.corners then
            for c = 1, 4 do ult.corners[c]:SetHidden(round < 1) end
            if round >= 1 then PS.PutIconCorners(ult.corners, ult.holder, px, inset, inset, uw - inset * 2, uh - inset * 2, round) end
        end
        ult.glow:SetTexture(ultRadius > 0 and GLOW_ROUND or GLOW)
        local spill = (ultRadius > 0 and ROUND_SPILL or GLOW_SPILL) * sv.glowSize / 100
        Put(ult.glow, ult.holder, px, -uw * spill, -uh * spill, uw * (1 + spill * 2), uh * (1 + spill * 2))
        ult.text:UseFont(sv.numberFont)
        ult.text:Place(px, ultScale * numbers, uw / 2, (uh - 10 * ultScale) / 2, CENTER)
    end

    -- Top line
    self.nameLetter = FontScale(sv.nameFont, k)
    self.calloutLetter = FontScale(sv.calloutFont, k)
    self.textTop = zo_max((sv.compact and 1 or 2) * k, top - (sv.compact and 11 or 13) * k)
    self.name:UseFont(sv.nameFont)
    self.cp:UseFont(sv.nameFont)
    self.callout:UseFont(sv.calloutFont)
    local crownHeight = CROWN_H * sv.crownScale
    self.crownWidth = zo_ceil(crownHeight * CROWN_RATIO)
    Put(self.crown, root, px, W - 1 - self.crownWidth, top - crownHeight + (sv.compact and CROWN_SINK or 0), crownHeight * CROWN_RATIO, crownHeight)
    self.classSize = 12 * k
    Put(self.class, root, px, 3, self.textTop - k, self.classSize, self.classSize)

    -- Inside the bar
    inset = M.inset
    local healthScale = LetterScale(sv, px, zo_min(sv.numberScale, zo_max(0.3, (H - 4) / 10)))
    self.healthLetter, self.healthTop = healthScale * numbers, top + (H - 10 * healthScale) / 2
    self.textInset = zo_max(inset + 4, radius * 0.6)
    self.health:UseFont(sv.numberFont)
    self.distance:UseFont(sv.numberFont)
    self.shown = {}
end

function Row:Paint(sv)
    local c = sv.colors
    self.bar:PaintBack(c.barBack, sv.barBackOpacity / 100)
    self.bar.outer:Paint(c.outline)
    Paint(self.crown, c.crown)
    Paint(self.class, c.class)
    self.backStops, self.lineStops, self.shieldStops = { c.outline }, { c.lineBack }, { c.shield }
    self.poolStops = { { c.magicka }, { c.stamina } }
    for i = 1, 2 do
        local ult = self.ults[i]
        PS.HideEffect(ult)
        PS.HideBurst(ult)
        if sv.showUlts then PS.PrepareEffects(ult, sv) end
        ult.box:PaintBack(c.ultBack)
        ult.box.outer:Paint(c.outline)
        if ult.corners then for n = 1, 4 do Paint(ult.corners[n], c.ultBack) end end
        Paint(ult.glow, c.glow)
        ult.text:SetColors(c.ultText, c.textOutline)
    end
    self.lowStops = sv.gradient == 1 and { c.barLow } or { c.barLow, c.barLow2 }
    self.fullStops = {}
    for i = 1, sv.gradient do self.fullStops[i] = c[i == 1 and "bar" or "bar" .. i] end
    self.stops = self.wasLow and self.lowStops or self.fullStops
    self.shown = {}
end

-- Runs a setter only when the value differs from what is already on screen.
local function Changed(row, key, value)
    if row.shown[key] == value then return false end
    row.shown[key] = value
    return true
end

-- "36.1k" is only put together again when the number really changes.
local function HealthString(sv, m)
    if not m.online then return sv.offlineText end
    if m.dead or m.maxHealth <= 0 then return "" end
    local percent = m.maxHealth > 0 and zo_floor((m.ratio or m.health / m.maxHealth) * 100 + 0.5) or 0
    local value = m.health >= 1000 and string.format("%.1fk", zo_floor(m.health / 100) / 10) or tostring(m.health)
    if sv.healthText == "value" then return value end
    if sv.healthText == "percent" then return percent .. "%" end
    if sv.healthText == "both" then return value .. " " .. percent .. "%" end
    if sv.healthText == "max" then return string.format("%s/%.1fk", value:gsub("k", ""), zo_floor(m.maxHealth / 100) / 10) end
    return ""
end

-- Text, colours and icons. Called ten times a second.
function Row:Refresh(sv, m, now)
    local c = sv.colors
    -- Once a second everything is set again from scratch, so nothing that went missing can stay missing.
    if now >= (self.healAt or 0) then
        self.healAt = now + 700 + (self.seed * 1000) % 600      -- each player at their own moment
        local old = self.shown
        -- Pictures stay loaded; only whether they show is set again.
        self.shown = { ui1 = old.ui1, ui2 = old.ui2, class = old.class }
        for i = 1, 2 do
            if old[ULT_ICON[i]] ~= nil then self.ults[i].icon:SetHidden(self.ults[i].iconFile == nil) end
        end
        if old.class ~= nil then self.class:SetHidden(not old.class) end
        self.root:SetHidden(false)
    end
    if self.member ~= m then
        self.member = m
        self.barNow, self.lineNow = nil, {}
        self.barSpeed, self.lineSpeed = 0, {}
        self.shieldNow, self.shieldSpeed, self.wasLow = nil, 0, nil
        self.shown = {}
    end

    local wide = sv.fillGaps and sv.showUlts and not m.hasUlts
    local tall = sv.fillGaps and sv.showLines and not m.hasPools
    -- A row still waiting for changed settings is left as it is; its turn comes within a few frames.
    if self.layout == PS.layoutId and (wide ~= (self.wide or false) or tall ~= (self.tall or false)) then
        self.wide, self.tall = wide, tall
        self:Layout(sv, self.px, self.sizeX, self.sizeY, self.M)
        self:Paint(sv)
    end

    local alive = m.online and not m.dead
    if Changed(self, "alpha", (m.online and not m.inRange) and sv.rangeFade or 100) then
        self.root:SetAlpha(self.shown.alpha / 100)
    end

    self.name:SetText(m.name)
    self.name:SetColors(m.isLeader and c.nameLeader or m.isSelf and c.nameSelf or c.nameOther, c.textOutline)

    -- Health number on the left of the bar, distance on the right.
    local far = sv.showDistance and alive and m.distance
    local room = self.W - self.textInset * 2
    if far then
        if Changed(self, "metres", far) then self.distance:SetText(far < 0 and "away" or far .. "m") end
        self.distance:SetColors((far < 0 or far > sv.farFrom) and c.distanceFar or c.distanceNear, c.textOutline)
        self.distance:Place(self.px, self.healthLetter, self.W - self.textInset, self.healthTop, RIGHT, room)
        room = room - self.distance.width - 4
    end
    if Changed(self, "far", far and true or false) then self.distance:SetHidden(not far) end
    if Changed(self, "hp", m.health) or Changed(self, "hpMax", m.maxHealth) or Changed(self, "ratio", m.ratio)
        or Changed(self, "state", not m.online and 0 or m.dead and 1 or 2) then
        self.shown.hpMax, self.shown.ratio, self.shown.state = m.maxHealth, m.ratio, not m.online and 0 or m.dead and 1 or 2
        self.health:SetText(HealthString(sv, m))
    end
    self.health:SetColors(not m.online and c.offlineText or c.healthText, c.textOutline)
    local slide = 0
    if sv.healthPos > 0 then
        -- Centred on the whole bar, and stopping short of the distance.
        local text = self.health:WidthWithin(self.px, self.healthLetter, room)
        slide = zo_max(0, zo_min((self.W - self.textInset * 2 - text) * sv.healthPos / 100, room - text))
    end
    self.health:Place(self.px, self.healthLetter, self.textInset + slide, self.healthTop, LEFT, room)

    if Changed(self, "border", not m.online and "offline" or m.dead and "dead" or "normal") then
        self.bar.inner:Paint(not m.online and c.offline or m.dead and c.dead or c.barBorder)
    end

    local percent = m.maxHealth > 0 and (m.ratio or m.health / m.maxHealth) or 0
    self.barGoal = alive and zo_clamp(percent, 0, 1) or 0
    self.shieldGoal = (alive and sv.showShield) and m.shield or 0
    -- While the bar drains after a death or disconnect it keeps the colour it had.
    local low = sv.lowHealth > 0 and m.maxHealth > 0 and percent * 100 <= sv.lowHealth
    if not alive then low = self.wasLow or false end
    self.wasLow = low
    if Changed(self, "low", low) then
        self.stops = low and self.lowStops or self.fullStops
        self.shown.fill = nil
    end

    local lines = self.linesOn and m.online
    if Changed(self, "lines", lines) then
        if lines then
            self.linesBack:Draw(self.backLeft, self.backTop, self.backWidth, self.backStops)
            self.lineDrawn[1], self.lineDrawn[2] = nil, nil
            for i = 1, 2 do self.lines[i].back:Draw(self.lineLeft, self.lines[i].top, self.lineWidth, self.lineStops) end
        else
            self.linesBack:Hide()
            for i = 1, 2 do self.lines[i].back:Hide() self.lines[i].fill:Hide() end
        end
    end
    self.linesShown = lines
    self.lineGoal[1], self.lineGoal[2] = alive and m.magicka or 0, alive and m.stamina or 0

    -- Ultimates
    for i = 1, 2 do
        local ult, data = self.ults[i], m.ults[i]
        if Changed(self, ULT_HIDDEN[i], not (sv.showUlts and m.online and not self.wide)) then
            ult.holder:SetHidden(self.shown[ULT_HIDDEN[i]])
        end
        local known = data.icon ~= nil
        if Changed(self, ULT_ICON[i], data.icon or "") then
            ult.icon:SetHidden(not known)
            ult.iconFile = data.icon
            if known then ult.icon:SetTexture(data.icon) end
        end
        local charge = (known and m.ult and data.cost > 0) and m.ult / data.cost or 0
        local ready = charge >= 1 and alive
        if Changed(self, ULT_READY[i], ready) then
            -- A rainbow border is painted as it moves; the plain colour would flash through.
            if not (ready and self.glowOn[i] and sv.glowStyle == "rainbow") then
                ult.box.inner:Paint(ready and c.ultReady or c.ultBorder)
            end
            ult.icon:SetDesaturation(ready and 0 or 0.8)
            local shade = ready and 1 or 0.55
            ult.icon:SetColor(shade, shade, shade, 1)
            ult.glow:SetHidden(not (ready and sv.showGlow))
            if not ready then
                PS.HideEffect(ult)
                PS.Move(ult.holder, self.root, ult.x, ult.y)
            end
        end
        self.glowOn[i] = ready and not self.shown[ULT_HIDDEN[i]]
        local label = ""
        if known and m.ult and data.cost > 0 and charge < 1 and sv.ultText ~= "none" then
            label = sv.ultText == "points" and m.ult or zo_floor(zo_min(charge, 0.99) * 100)
        end
        if ult.label ~= label then
            ult.label = label
            ult.text:SetText(tostring(label))
        end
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
        self.callout:Place(self.px, self.calloutLetter, right + (self.calloutX or 0), self.calloutY or self.textTop, RIGHT, right - 3)
        right = right - self.callout.width - 4
    elseif crown then
        right = right - self.crownWidth - 2
    end
    if Changed(self, "crown", crown) then self.crown:SetHidden(not crown) end
    if Changed(self, "calling", self.calling or false) then self.callout:SetHidden(not self.calling) end

    -- Class, then CP, then the name.
    local left = 4
    local class = sv.showClass and m.classIcon
    if Changed(self, "class", class or false) then
        self.class:SetHidden(not class)
        if class then self.class:SetTexture(class) end
    end
    if class then left = left + self.classSize + 1 end
    local cp = sv.showCP and m.cp
    if Changed(self, "cp", cp or false) then
        self.cp:SetHidden(not cp)
        if cp then self.cp:SetText(cp) end
    end
    local cpLeft = left
    if cp then
        self.cp:SetColors(c.cp, c.textOutline)
        left = left + self.cp:WidthWithin(self.px, self.nameLetter, zo_max(10, right - cpLeft)) + 4 * self.k
    end
    local space = right - left
    if Changed(self, "nameHidden", space < 16 * self.k) then self.name:SetHidden(self.shown.nameHidden) end
    -- Class, CP and name slide along together, measured over the whole bar, and never run into the crown or a callout.
    local slide = 0
    if sv.namePos > 0 then
        local group = left - 4 + (self.shown.nameHidden and 0 or self.name:WidthWithin(self.px, self.nameLetter, space))
        slide = zo_max(0, zo_min((self.W - 7 - group) * sv.namePos / 100, right - 4 - group))
    end
    if class and Changed(self, "classX", slide) then
        Put(self.class, self.root, self.px, 3 + slide, self.textTop - self.k, self.classSize, self.classSize)
    end
    if cp then self.cp:Place(self.px, self.nameLetter, cpLeft + slide, self.textTop, LEFT, zo_max(10, right - cpLeft)) end
    if not self.shown.nameHidden then self.name:Place(self.px, self.nameLetter, left + slide, self.textTop, LEFT, space) end
end

-- Eases a bar toward its goal: it speeds up and slows down gently instead of jumping.
-- Keeps its speed between frames, so a new hit mid-move blends into the same motion.
local function Glide(current, goal, speed, glide, seconds)
    if goal ~= goal then goal = 0 end                          -- not a number: would blank the bar for good
    if not current or current ~= current or speed ~= speed or glide <= 0 then return goal, 0 end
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

-- Shield sits behind the health and fills what is missing; what does not fit runs back over the health as a thin strip.
function Row:DrawBar(sv, health, shield, shift)
    local full, x, y, r = self.fillWidth, self.fillLeft, self.fillTop, self.fillRadius
    local width = health * full
    self.fill:Draw(x, y, width, self.stops, full, 0, shift)
    local missing = zo_min(shield, 1 - health)
    -- It tucks under the round front of the health; next to an almost empty bar it takes over the whole left end.
    local tuck = width < r * 1.02 and width or zo_min(r, width - r)
    self.shield.squareLeft = r > 0 and tuck < width
    if missing * full >= 0.5 then
        self.shield:Draw(x + width - tuck, y, missing * full + tuck, self.shieldStops)
    else
        self.shield:Hide()
    end
    local extra = zo_min(shield - missing, health) * full - r
    if extra >= 0.5 then
        self.extra:Draw(x + width - r * 0.5 - extra, y, extra, self.shieldStops)
    else
        self.extra:Hide()
    end
    local lit = (health + missing) * full - self.glossInset * 2
    if sv.gloss == "off" or lit < 1 then
        self.gloss:Hide()
        self.shade:Hide()
    else
        self.gloss:Draw(x + self.glossInset, y + self.glossTop, lit, GLOSS)
        if self.shadeTop then self.shade:Draw(x + self.glossInset, y + self.shadeTop, lit, GLOSS_SHADE) else self.shade:Hide() end
    end
end

-- How a callout moves: x and y in art pixels, then see-through (1 is solid).
local function CalloutMotion(style, age)
    if style == "shake" then
        local left = zo_max(0, 1 - age / 700)
        return math.sin(age / 22) * 3 * left, 0, 1
    elseif style == "float" then
        local p = zo_min(1, age / 350)
        return 0, 5 * (1 - p) * (1 - p), p
    elseif style == "bounce" then
        return 0, -zo_abs(math.sin(age / 190)) * 4 * zo_max(0, 1 - age / 1500), 1
    elseif style == "steady" then
        return 0, 0, 1
    end
    if age < 60 then return 0, 3, 1 elseif age < 120 then return 0, -1, 1 elseif age < 180 then return 0, -2, 1 elseif age < 240 then return 0, -1, 1 end
    return 0, 0, 1
end

-- Smooth movement. Called every frame.
function Row:Animate(sv, now, delta)
    local m = self.member
    if not m or not self.barGoal then return end
    local seconds = zo_min(delta, 100) / 1000
    local glide = sv.glide / 1000
    self.frame = self.frame + 1
    -- Groupmates are read every other frame, half of them at a time. The glide in between is still drawn every frame.
    local health, shield, magicka, stamina
    if m.isSelf or self.frame % 2 == 0 then health, shield, magicka, stamina = PS.ReadLive(m, now) end
    if health then self.barGoal, self.shieldGoal = health, sv.showShield and shield or 0 end
    if magicka then self.lineGoal[1], self.lineGoal[2] = magicka, stamina end

    local bar
    bar, self.barSpeed = Glide(self.barNow, self.barGoal, self.barSpeed or 0, glide, seconds)
    local shieldNow
    shieldNow, self.shieldSpeed = Glide(self.shieldNow, self.shieldGoal, self.shieldSpeed or 0, glide, seconds)
    shieldNow = zo_max(0, shieldNow)
    local flow = sv.gradientFlow > 0 and #self.stops > 1 and m.online and not m.dead
    local shift = flow and now / 1000 * sv.gradientFlow / 100 or nil
    local drift = flow and self.frame % 2 == 0
    if drift or bar ~= self.barNow or shieldNow ~= self.shieldNow or not self.shown.fill then self:DrawBar(sv, bar, shieldNow, shift) end
    self.barNow, self.shieldNow, self.shown.fill = bar, shieldNow, true

    -- Shared values arrive in steps about a second apart, so those lines glide for longer.
    local lineGlide = (glide > 0 and not m.isSelf and m.online and not m.dead) and zo_max(glide, 0.45) or glide
    local burst = BURSTS[sv.burstStyle]
    local bounce = sv.ultEffect == "bounce" or sv.ultEffect2 == "bounce"
    for i = 1, 2 do
        local line
        line, self.lineSpeed[i] = Glide(self.lineNow[i], self.lineGoal[i], self.lineSpeed[i] or 0, lineGlide, seconds)
        if line ~= self.lineNow[i] or self.lineDrawn[i] ~= self.shown then
            self.lineNow[i], self.lineDrawn[i] = line, self.shown
            if self.linesShown then
                self.lines[i].fill:Draw(self.lineLeft, self.lines[i].top, line * self.lineWidth, self.poolStops[i])
            end
        end
        local ult = self.ults[i]
        if self.glowOn[i] then
            local seed = self.seed + i * 1.7
            if sv.glowStyle == "rainbow" then
                local red, green, blue = PS.Rainbow(now / 2600 + seed)
                ult.glow:SetColor(red, green, blue, sv.colors.glow[4])
                -- The border has many pieces, so each row recolours its own on every fourth frame.
                if (self.frame + i * 2) % 4 == 0 then ult.box.inner:PaintRGB(red, green, blue, 1) end
            elseif sv.showGlow then
                local g = sv.colors.glow
                ult.glow:SetColor(g[1], g[2], g[3], g[4] * GlowLevel(sv, now, seed))
            end
            if bounce then
                local hop = zo_abs(math.sin(now / 1000 * sv.effectSpeed / 100 * 3.6 + seed)) * self.px * 3 * sv.effectSize / 100
                PS.Move(ult.holder, self.root, ult.x, ult.y - hop)
            end
            PS.DrawEffect(ult, sv, now, seed, self.ultW, self.ultH, self.M.ultInset * self.px)
        end

        -- A burst out of the box when they ult.
        local since = burst and m.ultedAt and now - m.ultedAt or 9999
        if since < 600 and not self.shown[ULT_HIDDEN[i]] then
            PS.DrawBurst(ult, burst, since / 600, self.ultW, self.ultH, sv.effectSize, sv.colors.burst)
        elseif ult.burst then
            PS.HideBurst(ult)
        end
    end

    if self.calling then
        local c = sv.colors
        local age = now - (self.calledAt or now)
        local x, y, alpha = CalloutMotion(sv.calloutStyle, age)
        self.calloutX, self.calloutY = x * self.k, self.textTop + y * self.k
        self.callout:Place(self.px, self.calloutLetter, self.calloutRight + self.calloutX, self.calloutY, RIGHT, self.calloutRight - 3)
        if self.calloutAlpha ~= alpha then
            self.calloutAlpha = alpha
            self.callout.control:SetAlpha(alpha)
        end
        local died = self.calling == "died"
        local flash = sv.calloutFlash and age < 900 and zo_floor(age / 110) % 2 == 0
        if sv.calloutRainbow and not died then
            local red, green, blue = PS.Rainbow(now / 1400 + self.seed)
            local mix = self.rainbow or { 1, 1, 1, 1 }
            self.rainbow = mix
            mix[1], mix[2], mix[3] = red, green, blue
            self.callout:SetColors(mix, c.textOutline)
        else
            self.callout:SetColors(flash and (died and c.diedFlash or c.ultedFlash) or (died and c.died or c.ulted), c.textOutline)
        end
    end
end

-- Builds what a fight will need, a little at a time. Returns true when there was something left to do.
function Row:Prepare(sv)
    self.ready = self.ready or 0
    if self.ready >= 4 then return false end
    self.ready = self.ready + 1
    if self.ready == 1 then
        self.callout:Prepare(zo_min(14, zo_max(#sv.ultedText, #sv.diedText)))
    elseif self.ready == 2 then
        self.name:Prepare(16)
    elseif self.ready == 3 then
        self.health:Prepare(#sv.offlineText)
        for i = 1, 2 do self.ults[i].text:Prepare(sv.ultText == "points" and 3 or 2) end
    else
        for i = 1, 2 do PS.PrepareEffects(self.ults[i], sv) end
    end
    return true
end

function Row:SetHidden(hidden)
    self.root:SetHidden(hidden)
    if hidden then self.member = nil end
end
