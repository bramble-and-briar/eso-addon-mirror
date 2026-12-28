-- One group member's card.
local PGU = PixelGroupUlt
local floor = math.floor
local PCT_W = 26   -- width of "100%"
local PTS_W = 20   -- width of "500"
local DIST_W = 29  -- width of "118m"

local HP_ROOM = { percent = 26, value = 34, both = 66, none = 0 }
local WHITE = { 1, 1, 1, 1 }

local Card = {}
Card.__index = Card

function PGU.NewCard(root)
    local c = setmetatable({ cache = {}, shown = true }, Card)
    local w = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
    c.w = w
    c.bg = PGU.Texture(w, "white", 1)
    c.panel = PGU.NewNine(w, "panel", 2)
    c.accent = PGU.NewNine(w, "accent", 3, true)
    c.crown = PGU.Texture(w, "crown", 7)
    c.name = PGU.NewText(w, 6)
    c.dist = PGU.NewText(w, 6)
    c.ulted = PGU.NewText(w, 6)

    c.hpBack = PGU.Texture(w, "white", 2)
    c.hpFill = PGU.Texture(w, "stripe", 3)
    c.hpShine = PGU.Texture(w, "white", 4)
    c.hpShade = PGU.Texture(w, "white", 4)
    c.shield = PGU.Texture(w, "white", 5)
    c.shieldLost = PGU.Texture(w, "white", 4)
    c.shieldTip = PGU.Texture(w, "white", 5)
    c.hpFrame = PGU.NewNine(w, "bar", 5)
    c.hpText = PGU.NewText(w, 6)

    c.ult = {}
    for i = 1, 2 do
        c.ult[i] = {
            edge = PGU.Texture(w, "white", 3),
            icon = PGU.Texture(w, "white", 4),
            cover = PGU.Texture(w, "white", 5),     -- the part still charging
            pct = PGU.NewText(w, 6),
        }
    end
    c.points = PGU.NewText(w, 6)

    c.res = {}
    for i = 1, 2 do
        c.res[i] = { edge = {}, back = PGU.Texture(w, "white", 4), fill = PGU.Texture(w, "white", 5), shine = PGU.Texture(w, "white", 6), text = PGU.NewText(w, 7) }
        -- Four thin lines, so a see-through background really is see-through.
        for n = 1, 4 do c.res[i].edge[n] = PGU.Texture(w, "white", 3) end
    end
    return c
end

function PGU.HasBottomRow()
    local sv = PGU.sv
    return sv.showIcons or sv.ultPercent == "beside" or sv.points == "row" or sv.showResources
end

-- Height of the ultimate and resource row.
function PGU.RowHeight()
    local sv = PGU.sv
    local text = 0
    if sv.ultPercent == "beside" then text = sv.ultTextSize end
    if sv.points == "row" or PGU.MetresInRow() then text = zo_max(text, sv.nameSize) end
    return zo_max(9, zo_ceil(text * .07) + 2, sv.showIcons and sv.ultIcon or 0, sv.showResources and sv.resBar * 2 or 0)
end

function PGU.CardHeight()
    local sv = PGU.sv
    local foot = sv.cardStyle == "slim" and 3 or 4
    return PGU.BarTop() + sv.barHeight + (PGU.HasBottomRow() and (2 + PGU.RowHeight() + foot) or foot)
end

function PGU.BarTop()
    return PGU.sv.cardStyle == "slim" and 3 or 7 + zo_ceil(PGU.sv.nameSize * .07)
end

-- A slim card has one line for name, health and points, so the metres move down to the icons.
function PGU.MetresInRow()
    local sv = PGU.sv
    return sv.cardStyle == "slim" and sv.points == "top" and sv.showDistance
end

-- Where the resource bars start.
local function UltWidth()
    local sv = PGU.sv
    local each = (sv.showIcons and sv.ultIcon + 2 or 0) + (sv.ultPercent == "beside" and PCT_W * sv.ultTextSize / 100 + 4 or 0)
    return 6 + each * 2 + 1 + (sv.points == "row" and PTS_W * sv.nameSize / 100 + 4 or 0) + (PGU.MetresInRow() and DIST_W * sv.nameSize / 100 + 4 or 0)
end

-- The chosen width, or wider if the resource bars would be squeezed out.
function PGU.CardWidth()
    local sv = PGU.sv
    return zo_ceil(zo_max(sv.width, sv.showResources and UltWidth() + 40 + 6 or UltWidth()))
end

-- Places everything that depends on settings rather than on the player.
function Card:Layout(x, y)
    local sv, c = PGU.sv, PGU.sv.c
    local W, H, BH = PGU.CardWidth(), PGU.CardHeight(), sv.barHeight
    local w = self.w
    self.cache = {}

    local nf, hf, uf, rf = sv.nameSize / 100, sv.hpTextSize / 100, sv.ultTextSize / 100, sv.resTextSize / 100
    for _, t in ipairs({ self.name, self.dist, self.ulted, self.points }) do t.factor = nf end
    self.hpText.factor = hf
    for i = 1, 2 do self.res[i].text.factor = rf end

    PGU.Place(w, w:GetParent(), x, y, W, H)
    PGU.Place(self.bg, w, 1, 1, W - 2, H - 2)
    PGU.TintBack(self.bg, c.bg, sv.bgOpacity)
    self.panel:Place(0, 0, W, H)
    self.panel:Color(c.border)
    self.accent:Place(0, 0, W, H)
    self.accent:Color(c.accent)

    -- health
    local bx, by, bw = 3, PGU.BarTop(), W - 6
    self.fillW = bw - 4
    self.barX, self.barY = bx + 2, by + 2
    PGU.Place(self.hpBack, w, bx + 1, by + 1, bw - 2, BH - 2)
    PGU.TintBack(self.hpBack, c.barBg, sv.barBgOpacity)
    PGU.Tint(self.hpShine, { 1, 1, 1, .35 })
    PGU.Tint(self.hpShade, { 0, 0, 0, .28 })
    PGU.Tint(self.shield, c.shield, sv.shieldOpacity / 100)
    PGU.Tint(self.shieldLost, c.shield, sv.shieldOpacity / 100)
    PGU.Tint(self.shieldTip, { 1, 1, 1, 1 }, sv.shieldOpacity / 100)
    self.hpFrame:Place(bx, by, bw, BH)
    self.hpFrame:Color(c.accent)
    self.hpText.color = nil
    self.hpText:Color(c.hpText)
    local slim, textY = sv.cardStyle == "slim", by + floor((BH - 7 * hf) / 2)
    local corner = W - (slim and 8 or 6)
    self.corner = sv.points == "top" and corner - PTS_W * nf - 5 or corner
    self.hpText:Place(slim and self.corner or W / 2, textY, slim and 1 or .5)
    self.slim, self.W = slim, W
    self.nameY = slim and by + floor((BH - 7 * nf) / 2) or 4
    self.points.color = nil
    self.points:Color(c.points)
    if sv.points == "top" then self.points:Place(corner, self.nameY, 1) end
    self.hpFill:SetTexture("PixelGroupUlt/textures/" .. (sv.stripes and "stripe" or "white") .. ".dds")

    -- ultimates
    local ry, cx = by + BH + 2, 6
    local RH, ICON, R = PGU.RowHeight(), sv.ultIcon, sv.resBar
    local iy, ty, sy = ry + floor((RH - ICON) / 2), ry + floor((RH - 7 * uf) / 2), ry + floor((RH - R * 2) / 2)
    local ny = ry + floor((RH - 7 * nf) / 2)
    -- The number on the icon never gets wider than the icon.
    local iconF = zo_min(uf, (ICON - 2) / 13)
    for i = 1, 2 do
        local u = self.ult[i]
        u.pct.factor = sv.ultPercent == "icon" and iconF or uf
        u.edge:SetHidden(not sv.showIcons)
        u.icon:SetHidden(not sv.showIcons)
        if sv.showIcons then
            PGU.Place(u.edge, w, cx, iy, ICON, ICON)
            PGU.Place(u.icon, w, cx + 1, iy + 1, ICON - 2, ICON - 2)
            cx = cx + ICON + 2
        end
        u.cover:SetHidden(true)
        if sv.ultPercent == "icon" and sv.showIcons then
            u.pct:Place(cx - 2 - ICON / 2, iy + (ICON - 7 * iconF) / 2, .5)
            u.x, u.y = cx - 2 - ICON + 1, iy + 1
        elseif sv.ultPercent == "beside" then
            u.pct:Place(cx, ty, 0)
            cx = cx + PCT_W * uf + 4
        end
    end
    cx = cx + 1
    self.metresX = nil
    if PGU.MetresInRow() then
        self.dist:Place(cx + DIST_W * nf, ny, 1)
        self.metresX = cx
        cx = cx + DIST_W * nf + 4
    end
    if sv.points == "row" then
        self.points:Place(cx + PTS_W * nf, ny, 1)
        cx = cx + PTS_W * nf + 4
    end

    -- resources take whatever room is left on the right
    cx = zo_ceil(cx)
    local rw = W - 6 - cx
    self.resW = rw - 2
    self.resOK = sv.showResources and rw >= 10
    self.resText = self.resOK and sv.resNumbers and R >= 7 * rf + 1
    for i = 1, 2 do
        local r, y2 = self.res[i], sy + (i - 1) * R
        for _, t in ipairs({ r.back, r.fill, r.shine }) do t:SetHidden(not self.resOK) end
        for _, t in ipairs(r.edge) do t:SetHidden(not self.resOK) end
        if self.resOK then
            PGU.Place(r.edge[1], w, cx, y2, rw, 1)
            PGU.Place(r.edge[2], w, cx, y2 + R - 1, rw, 1)
            PGU.Place(r.edge[3], w, cx, y2 + 1, 1, R - 2)
            PGU.Place(r.edge[4], w, cx + rw - 1, y2 + 1, 1, R - 2)
            for _, t in ipairs(r.edge) do PGU.Tint(t, { 0, 0, 0, 1 }) end
            PGU.Place(r.back, w, cx + 1, y2 + 1, rw - 2, R - 2)
            PGU.TintBack(r.back, c.barBg, sv.barBgOpacity)
            PGU.Tint(r.fill, i == 1 and c.stam or c.mag)
            PGU.Tint(r.shine, { 1, 1, 1, .4 })
            r.x, r.y = cx + 1, y2 + 1
            r.text:Place(cx + rw - 3, y2 + (R - 7 * rf) / 2, 1)
        end
    end
end

function Card:Changed(key, value)
    if self.cache[key] ~= value then
        self.cache[key] = value
        return true
    end
end

function Card:SetShown(shown)
    if self.shown ~= shown then
        self.shown = shown
        self.w:SetHidden(not shown)
    end
end

local function Short(n)
    if n >= 1000 then return string.format("%.1fk", floor(n / 100) / 10) end
    return tostring(n)
end

local function HealthText(m, frac)
    if not m.online then return "OFFLINE" end
    if m.dead then return m.rez and "REVIVING" or "DEAD" end
    local style = PGU.sv.hpText
    local extra = PGU.sv.shieldNumber and (m.shield or 0) > 0 and "+" .. Short(m.shield) or nil
    local pct = zo_max(frac > 0 and 1 or 0, floor(frac * 100 + .0001)) .. "%"
    if style == "percent" then return extra and pct .. " " .. extra or pct end
    if style == "value" then return Short(m.hp) .. (extra and " " .. extra or "") end
    if style == "both" then return Short(m.hp) .. " " .. pct .. (extra and " " .. extra or "") end
    return extra or ""
end

function PGU.UltPercent(points, cost)
    if not cost or cost <= 0 then return nil end
    return zo_min(100, floor(points / cost * 100))
end

function Card:Update(m)
    local sv, c = PGU.sv, PGU.sv.c
    self:SetShown(true)

    -- name and crown
    local crown = m.leader and sv.showCrown
    local ulted = sv.showUlted and m.ulted
    local frac = (m.dead or not m.online or m.hpMax <= 0) and 0 or zo_min(1, m.hp / m.hpMax)
    self.hpText:Set(HealthText(m, frac))
    local nf, hf, cs = sv.nameSize / 100, sv.hpTextSize / 100, sv.crownSize / 100
    local nx, right = crown and 8 + 17 * cs or 6, self.corner
    if self.slim then
        -- The name shares the bar with the health text. Room is kept for "100%" so nothing jumps.
        nx, right = nx + 2, self.corner - zo_max(HP_ROOM[sv.hpText], PGU.TextWidth(self.hpText.text)) * hf - 5
    end
    local dist = sv.showDistance and not m.leader and m.online and m.dist or nil
    -- ULTED! goes right after the name. A long name borrows the space of the metres meanwhile.
    local ultedW = ulted and PGU.TextWidth("ULTED!") * nf + 5 or 0
    if ulted and dist and not self.metresX and nx + PGU.TextWidth(m.name) * nf + ultedW + PGU.TextWidth(dist .. "m") * nf + 5 > right then dist = nil end
    if not self.metresX and self:Changed("distX", right) then self.dist:Place(right, self.nameY, 1) end
    self.dist:Set(dist and zo_min(self.metresX and 999 or 9999, dist) .. "m" or "")
    if dist then self.dist:Color(dist > sv.crownRange and c.far or c.near) end
    local room = dist and not self.metresX and PGU.TextWidth(self.dist.text) * nf + 5 or 0
    room = room + ultedW
    if self:Changed("name", m.name .. (crown and "*" or "") .. (m.leader and "L" or "") .. room .. ":" .. right .. (ulted and "U" or "")) then
        self.crown:SetHidden(not crown)
        if crown then PGU.Place(self.crown, self.w, nx - 3 - 17 * cs, self.nameY + 3.5 * nf - .5 - 6 * cs, 17 * cs, 12 * cs) end
        self.name.text = m.name
        self.name:Color(m.leader and c.leader or c.name)
        self.name:Place(nx, self.nameY, 0, right - nx - room)
        self.ulted.text = ulted and "ULTED!" or ""
        self.ulted:Place(nx + zo_min(PGU.TextWidth(m.name) * nf, right - nx - room) + 5, self.nameY, 0)
        self.ulted:Color(c.ulted)
    end

    -- ultimates
    local anyReady = false
    local onIcon = sv.ultPercent == "icon" and sv.showIcons
    for i = 1, 2 do
        local u, id = self.ult[i], m.ultId[i]
        local pct = id ~= 0 and PGU.UltPercent(m.points or 0, m.ultCost[i]) or nil
        local ready = pct == 100 and m.online and not m.dead
        anyReady = anyReady or ready
        if self:Changed("icon" .. i, id) and id ~= 0 then u.icon:SetTexture(GetAbilityIcon(id)) end
        if self:Changed("state" .. i, id == 0 and "none" or ready and "ready" or "wait") then
            u.icon:SetHidden(not sv.showIcons or id == 0)
            PGU.Tint(u.icon, (ready or onIcon) and { 1, 1, 1, 1 } or { .55, .55, .6, 1 })
            PGU.Tint(u.edge, ready and c.ready or (id == 0 and { .16, .13, .22, 1 } or { 0, 0, 0, 1 }))
            u.pct:Color(ready and c.ready or onIcon and WHITE or c.charging)
        end
        if onIcon then
            -- The icon fills from the bottom as the ultimate charges. At 100% it is clear, with a bright edge.
            local size = sv.ultIcon - 2
            local cover = pct and size - floor(size * pct / 100) or 0
            if self:Changed("cover" .. i, cover) then
                u.cover:SetHidden(cover == 0)
                if cover > 0 then
                    PGU.Place(u.cover, self.w, u.x, u.y, size, cover)
                    PGU.Tint(u.cover, { 0, 0, 0, .68 })
                end
            end
            u.pct:Set(pct and (pct < 100 and tostring(pct) or "") or "--")
        else
            u.pct:Set(sv.ultPercent == "beside" and (pct and pct .. "%" or "--") or "")
        end
    end
    self.points:Set(sv.points ~= "none" and (m.points and tostring(m.points) or "--") or "")

    -- health
    local fill = frac > 0 and zo_max(1, floor(self.fillW * frac + .5)) or 0
    if self:Changed("fill", fill) then
        local h = sv.barHeight - 4
        for _, t in ipairs({ self.hpFill, self.hpShine, self.hpShade }) do t:SetHidden(fill == 0) end
        PGU.Place(self.hpFill, self.w, self.barX, self.barY, fill, h)
        self.hpFill:SetTextureCoords(0, fill / zo_max(256, self.fillW), 0, h / 256)
        PGU.Place(self.hpShine, self.w, self.barX, self.barY, fill, 1)
        PGU.Place(self.hpShade, self.w, self.barX, self.barY + h - 2, fill, 2)
    end
    -- Shield: as long as the part of max health it is worth. It starts where health ends and covers
    -- the missing health at full height. What does not fit there lies as a strip over the end of the health.
    local shield = sv.shield and m.online and not m.dead and m.hpMax > 0 and m.shield or 0
    local sw = shield > 0 and zo_max(2, floor(self.fillW * zo_min(1, shield / m.hpMax) + .5)) or 0
    if self:Changed("shield", sw .. ":" .. fill) then
        local h = sv.barHeight - 4
        local sh = zo_min(sv.shieldHeight, h)
        local lost, strip, from = 0, sw, 0
        if sv.shieldPlace == "lost" then
            lost = zo_min(sw, self.fillW - fill)
            strip = sw - lost
            from = fill - strip
        end
        self.shieldLost:SetHidden(lost == 0)
        self.shield:SetHidden(strip == 0)
        self.shieldTip:SetHidden(sw == 0)
        if lost > 0 then PGU.Place(self.shieldLost, self.w, self.barX + fill, self.barY, lost, h) end
        if strip > 0 then PGU.Place(self.shield, self.w, self.barX + from, self.barY, strip, sh) end
        if sw > 0 then PGU.Place(self.shieldTip, self.w, self.barX + from + sw - 1, self.barY, 1, lost > 0 and h or sh) end
    end
    if self:Changed("hpColor", sv.readyTintsHealth and anyReady) then
        PGU.Tint(self.hpFill, self.cache.hpColor and c.hpReady or c.hp)
    end
    -- resources
    if self.resOK then
        for i = 1, 2 do
            local r, f = self.res[i], i == 1 and m.stam or m.mag
            local rw = (f and m.online and not m.dead) and floor(self.resW * zo_min(1, f) + .5) or 0
            if self:Changed("res" .. i, rw) then
                r.fill:SetHidden(rw == 0)
                r.shine:SetHidden(rw == 0)
                if rw > 0 then
                    PGU.Place(r.fill, self.w, r.x, r.y, rw, sv.resBar - 2)
                    PGU.Place(r.shine, self.w, r.x, r.y, rw, 1)
                end
            end
            local alive = m.online and not m.dead
            r.text:Set(self.resText and alive and (f and floor(zo_min(1, f) * 100 + .5) .. "%" or "--") or "")
        end
    end

    if not self.resOK then
        for i = 1, 2 do self.res[i].text:Set("") end
    end

    local alpha = sv.opacity / 100
    if not m.online or not m.inRange then alpha = alpha * sv.rangeFade / 100 end
    if self:Changed("alpha", alpha) then self.w:SetAlpha(alpha) end
end
