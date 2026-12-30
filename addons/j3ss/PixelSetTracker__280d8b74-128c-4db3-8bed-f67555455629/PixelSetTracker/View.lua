-- Pixel Set Tracker: drawing.
local P = PixelSetTracker
local WM = WINDOW_MANAGER
local FONT = "PixelSetTracker/media/glyphs.dds"
local G = P.glyphs

local root, solo
local panels, soloPanels = {}, {}
local awake = true
local lastText, lastFrame = 0, 0

------------------------------------------------------------------ pixel text
-- Each letter is a small textured square from media/glyphs.dds.
local Text = {}
Text.__index = Text

local function NewText(parent)
    local c = WM:CreateControl(nil, parent, CT_CONTROL)
    local label = WM:CreateControl(nil, c, CT_LABEL)
    label:SetAnchor(LEFT, c, LEFT, 0, 0)
    label:SetHidden(true)
    label:SetDrawLevel(2)
    return setmetatable({ c = c, label = label, tex = {}, used = 0, w = 0 }, Text)
end

local function Letters(str)
    local out, plain = {}, true
    for ch in str:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        out[#out + 1] = ch
        if not G.map[ch] then plain = false end
    end
    return out, plain
end

local function Measure(letters, px)
    local w = 0
    for _, ch in ipairs(letters) do w = w + G.map[ch][2] * px end
    return w
end

-- size is the height of a capital letter
function Text:Set(str, color, maxWidth, size)
    local px = size / G.cap
    if str == self.str and px == self.px and maxWidth == self.max then
        if color ~= self.color then self:Color(color) end
        return
    end
    self.str, self.px, self.max = str, px, maxWidth
    local letters, plain = Letters(str)
    local height = G.height * px
    self.label:SetHidden(plain)
    if not plain then
        -- Alphabets the pixel font does not cover use the game's own font.
        for i = 1, self.used do self.tex[i]:SetHidden(true) end
        self.used = 0
        self.label:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", math.floor(size * 1.3)))
        self.label:SetWidth(0)
        self.label:SetText(str)
        self.w = self.label:GetTextWidth()
        if maxWidth and self.w > maxWidth then
            self.w = maxWidth
            self.label:SetWidth(maxWidth)
            self.label:SetMaxLineCount(1)
        end
    else
        if maxWidth and Measure(letters, px) > maxWidth then
            local dots = 2 * G.map["."][2] * px
            while #letters > 1 and Measure(letters, px) + dots > maxWidth do letters[#letters] = nil end
            if letters[#letters] == " " then letters[#letters] = nil end
            letters[#letters + 1] = "."
            letters[#letters + 1] = "."
        end
        local x, n = 0, 0
        for _, ch in ipairs(letters) do
            local g = G.map[ch]
            if ch ~= " " then
                n = n + 1
                local t = self.tex[n]
                if not t then
                    t = WM:CreateControl(nil, self.c, CT_TEXTURE)
                    t:SetTexture(FONT)
                    t:SetDrawLevel(2)
                    self.tex[n] = t
                end
                local col, row = g[1] % G.cols, math.floor(g[1] / G.cols)
                local cw, chh = g[3], G.height
                local u, v = col * G.cellW, row * G.cellH
                t:SetTextureCoords(u / G.texW, (u + cw) / G.texW, v / G.texH, (v + chh) / G.texH)
                t:ClearAnchors()
                t:SetAnchor(TOPLEFT, self.c, TOPLEFT, x - px, 0)
                t:SetDimensions(cw * px, height)
                t:SetHidden(false)
            end
            x = x + g[2] * px
        end
        for i = n + 1, self.used do self.tex[i]:SetHidden(true) end
        self.used, self.w = n, x
    end
    self.c:SetDimensions(self.w, height)
    self:Color(color)
end

function Text:Color(color)
    self.color = color
    local r, g, b, a = unpack(color)
    for i = 1, self.used do self.tex[i]:SetColor(r, g, b, a) end
    self.label:SetColor(r, g, b, a)
end

------------------------------------------------------------------ pieces
local function Rect(parent, level)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetDrawLevel(level or 0)
    return t
end

local function Place(control, parent, x, y, w, h)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(w, h)
end

local function NewRow(panel)
    local row = { c = WM:CreateControl(nil, panel.c, CT_CONTROL), shown = 0 }
    row.name = NewText(row.c)
    row.time = NewText(row.c)
    row.bar = WM:CreateControl(nil, row.c, CT_CONTROL)
    row.track = Rect(row.bar, 0)
    row.fill = Rect(row.bar, 1)
    row.shine = { Rect(row.bar, 2), Rect(row.bar, 2) }
    row.tip = Rect(row.bar, 2)
    row.edge = {}
    for i = 1, 4 do row.edge[i] = Rect(row.bar, 3) end
    return row
end

local function NewPanel(parent)
    local p = { c = WM:CreateControl(nil, parent, CT_CONTROL), rows = {} }
    p.back = Rect(p.c)
    p.icon = Rect(p.c, 1)
    p.title = NewText(p.c)
    p.count = NewText(p.c)
    p.line = Rect(p.c, 1)
    p.corner = {}
    for i = 1, 4 do
        p.corner[i] = Rect(p.c, 3)
        p.corner[i]:SetTexture(FONT)
    end
    return p
end

------------------------------------------------------------------ preview data
local SAMPLE_GROUP = {
    { id = -2, name = "Powerful Assault", icon = "/esoui/art/icons/ability_warrior_030.dds", group = true },
    { id = -3, name = "Rallying Cry", icon = "/esoui/art/icons/ability_healer_030.dds", group = true },
}
local SAMPLE_SOLO = {
    { id = -1, name = "Rush of Agony", icon = "/esoui/art/icons/ability_mage_065.dds", max = 5, pieces = 5 },
}
local SAMPLE_NAMES = { "@You", "@Luna", "@Pixel", "@Tank", "@Healer", "@Scout", "@Mage", "@Archer", "@Rogue", "@Knight", "@Bard", "@Sorc" }

local function Data()
    if not P.preview then return P.sets, P.units end
    local units, sets, group, own = {}, {}, false, false
    for i, name in ipairs(SAMPLE_NAMES) do units[i] = { tag = i, name = i == 1 and P.units[1] and P.units[1].name or name } end
    for _, set in ipairs(P.sets) do
        sets[#sets + 1] = set
        if set.group then group = true else own = true end
    end
    if not group then for _, set in ipairs(SAMPLE_GROUP) do sets[#sets + 1] = set end end
    if not own and P.sv.solo then sets[#sets + 1] = SAMPLE_SOLO[1] end
    return sets, units
end

local function Best(set, i, unit, now)
    if not P.preview then return P.Best(set.id, unit.tag, now) end
    local length = 6 + i * 2
    local s = now - ((now + i * 1.7) % length)
    if not set.group then
        if now - s < 3 then return "on", s, s + 3, 0 end
        return "cd", s, s + length, 0
    end
    if i % 4 ~= 0 then return "on", s, s + length, 0 end
end

------------------------------------------------------------------ colours
local function Hue(h)
    h = (h % 1) * 6
    local x = 1 - math.abs(h % 2 - 1)
    local r, g, b = 0, 0, 0
    if h < 1 then r, g = 1, x elseif h < 2 then r, g = x, 1 elseif h < 3 then g, b = 1, x
    elseif h < 4 then g, b = x, 1 elseif h < 5 then r, b = x, 1 else r, b = 1, x end
    -- softened, so it sits with the pixel colours instead of glaring
    return 0.18 + r * 0.8, 0.18 + g * 0.8, 0.18 + b * 0.8
end

local function Mix(a, b, t)
    return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

local GOOD, MID, LOW = { 0.35, 0.85, 0.30 }, { 0.95, 0.80, 0.25 }, { 0.92, 0.25, 0.25 }
P.GOLDEN = 0.381966 -- steps round the colour wheel so neighbours never look alike

function P.SetColor(set)
    local own = P.sv.setColors[set.id]
    if own then return own end
    local index = math.abs(set.id) % 31
    for i, id in ipairs(P.watchList) do
        if id == set.id then index = i end
    end
    local r, g, b = Hue(0.77 + (index - 1) * P.GOLDEN)
    return { r, g, b, 1 }
end

-- Left and right colour of one bar at this moment.
local function BarColors(p, r, kind, part, now)
    local sv = P.sv
    local base = p.own and sv.cSolo or sv.cBar
    local second = sv.cBar2
    local r1, g1, b1, r2, g2, b2
    if kind == "cd" then
        r1, g1, b1 = unpack(sv.cCool)
        return r1, g1, b1, r1, g1, b1
    end
    local mode = sv.colorMode
    if mode == "rainbow" then
        local h = now * 0.12 * sv.speed / 100 + r * 0.06
        r1, g1, b1 = Hue(h)
        r2, g2, b2 = Hue(h + 0.3)
        return r1, g1, b1, r2, g2, b2
    elseif mode == "set" then
        base = p.color
    elseif mode == "player" then
        local a, b, c = Hue(0.77 + (r - 1) * P.GOLDEN)
        base = { a, b, c }
    elseif mode == "time" then
        if part > 0.5 then base = { Mix(MID, GOOD, part * 2 - 1) } else base = { Mix(LOW, MID, part * 2) } end
    end
    if mode ~= "one" then second = { Mix(base, { 1, 1, 1 }, 0.45) } end
    r1, g1, b1 = base[1], base[2], base[3]
    r2, g2, b2 = r1, g1, b1
    if sv.effect == "flow" then
        local t = now * 2.2 * sv.speed / 100 + r * 0.4
        r1, g1, b1 = Mix(base, second, 0.5 + 0.5 * math.sin(t))
        r2, g2, b2 = Mix(base, second, 0.5 + 0.5 * math.sin(t + 2.2))
    elseif sv.blend then
        r2, g2, b2 = second[1], second[2], second[3]
    end
    return r1, g1, b1, r2, g2, b2
end

------------------------------------------------------------------ layout
local function LinesFor(set, units)
    if not set.group then return 1 end
    return math.min(P.preview and 4 or #units, P.sv.maxLines)
end

local function LayoutRow(row, y, w, textH, h, one, pad)
    local sv = P.sv
    row.c:SetHidden(false)
    Place(row.c, row.c:GetParent(), pad, y, w, textH + h)
    row.name.c:SetHidden(textH == 0)
    row.time.c:SetHidden(textH == 0)
    row.name.c:ClearAnchors()
    row.name.c:SetAnchor(TOPLEFT, row.c, TOPLEFT, 0, 0)
    row.time.c:ClearAnchors()
    row.time.c:SetAnchor(TOPRIGHT, row.c, TOPRIGHT, 0, 0)
    row.bar:SetHidden(not sv.showBar)
    Place(row.bar, row.c, 0, textH, w, h)
    -- The outline stops one step short of each corner, which rounds it off.
    local e = row.edge
    Place(e[1], row.bar, one, 0, w - 2 * one, one)
    Place(e[2], row.bar, one, h - one, w - 2 * one, one)
    Place(e[3], row.bar, 0, one, one, h - 2 * one)
    Place(e[4], row.bar, w - one, one, one, h - 2 * one)
    for i = 1, 4 do
        e[i]:SetHidden(not sv.showOutline)
        e[i]:SetColor(unpack(sv.cLine))
    end
    local inset = sv.showOutline and 2 * one or 0
    row.inset, row.fillMax, row.fillH, row.one = inset, w - 2 * inset, math.max(1, h - 2 * inset), one
    Place(row.track, row.bar, inset, inset, row.fillMax, row.fillH)
    row.track:SetColor(unpack(sv.cTrack))
    Place(row.fill, row.bar, inset, inset, 0, row.fillH)
end

-- Lays out one window: the group panels, or your own small ones.
-- Every measurement is multiplied by that window's size setting.
local function LayoutWindow(window, list, sets, units)
    local sv = P.sv
    local own = window == solo
    local k = (own and sv.soloSize or sv.size) / 100
    local columns = own and sv.soloColumns or sv.columns
    local width = zo_round((own and sv.soloWidth or sv.width) * k)
    local size = sv.textSize * k
    local px = size / G.cap
    local textH = math.ceil(G.height * px)
    local one = math.max(1, zo_round(k))
    local pad, gap = zo_round(8 * k), zo_round(sv.gap * k)
    local barH = math.max(5 * one, zo_round(sv.barHeight * k))
    local iconSize = math.max(textH, math.floor(size * 1.9))
    local headH = iconSize + pad
    local rowH = (own and 0 or textH) + (sv.showBar and barH + zo_round(4 * k) or 0)

    local x, y, tallest, total = 0, 0, 0, 0
    for i, set in ipairs(sets) do
        local p = list[i]
        if not p then
            p = NewPanel(window)
            list[i] = p
        end
        local n = LinesFor(set, units)
        local h = headH + n * rowH + zo_round(6 * k)
        if i > 1 and (i - 1) % columns == 0 then
            x, y, tallest = 0, y + tallest + gap, 0
        end
        if p.set ~= set then
            for _, row in ipairs(p.rows) do row.shown = 0 end
        end
        p.set, p.n, p.width, p.own, p.size, p.pad = set, n, width, own, size, pad
        p.color = P.SetColor(set)
        p.c:SetHidden(false)
        Place(p.c, window, x, y, width, h)
        Place(p.back, p.c, 0, 0, width, h)
        p.back:SetColor(unpack(sv.cBack))

        local left = pad
        local showIcon = sv.showIcon and set.icon ~= nil
        p.icon:SetHidden(not showIcon)
        if showIcon then
            p.icon:SetTexture(set.icon)
            Place(p.icon, p.c, pad / 2, pad / 2, iconSize, iconSize)
            left = iconSize + zo_round(10 * k)
        end
        p.left = left
        p.title.c:ClearAnchors()
        p.title.c:SetAnchor(TOPLEFT, p.c, TOPLEFT, left, (pad + iconSize - textH) / 2)
        p.count.c:ClearAnchors()
        p.count.c:SetAnchor(TOPRIGHT, p.c, TOPRIGHT, -pad, (pad + iconSize - textH) / 2)
        p.line:SetHidden(not sv.showDivider)
        Place(p.line, p.c, 0, headH - one, width, one)
        p.line:SetColor(1, 1, 1, 0.15)

        local cs = G.corner * px
        for q = 1, 4 do
            local t = p.corner[q]
            t:SetHidden(not sv.showCorners)
            local right, low = q == 2 or q == 4, q > 2
            local u, v = G.cornerX / G.texW, G.cornerY / G.texH
            local u2, v2 = (G.cornerX + G.corner) / G.texW, (G.cornerY + G.corner) / G.texH
            t:SetTextureCoords(right and u2 or u, right and u or u2, low and v2 or v, low and v or v2)
            Place(t, p.c, right and width - cs / 2 or -cs / 2, (low and h or headH) - cs / 2, cs, cs)
            t:SetColor(unpack(sv.cCorner))
        end

        for r = 1, n do
            p.rows[r] = p.rows[r] or NewRow(p)
            LayoutRow(p.rows[r], headH + zo_round(3 * k) + (r - 1) * rowH, width - 2 * pad, own and 0 or textH, barH, one, pad)
        end
        for r = n + 1, #p.rows do p.rows[r].c:SetHidden(true) end

        x = x + width + gap
        tallest = math.max(tallest, h)
        total = math.max(total, y + h)
    end
    for i = #sets + 1, #list do
        list[i].c:SetHidden(true)
        list[i].set = nil
    end

    local cols = math.max(1, math.min(columns, #sets))
    window:SetDimensions(cols * width + (cols - 1) * gap, math.max(total, 1))
    window:SetMovable(not sv.locked)
    window:SetMouseEnabled(not sv.locked)
    P.PlaceWindow(own)
end

function P.PlaceWindow(own)
    local w = own and solo or root
    w:ClearAnchors()
    w:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, zo_round(own and P.sv.soloX or P.sv.x), zo_round(own and P.sv.soloY or P.sv.y))
end

function P.WindowSize(own)
    local w = own and solo or root
    return w:GetWidth(), w:GetHeight()
end

function P.Layout()
    if not root then return end
    local sets, units = Data()
    local group, own = {}, {}
    for _, set in ipairs(sets) do
        local list = set.group and group or own
        list[#list + 1] = set
    end
    LayoutWindow(root, panels, group, units)
    LayoutWindow(solo, soloPanels, own, units)
    P.Wake()
    P.UpdateVisible()
end

------------------------------------------------------------------ drawing
local function TimeText(left)
    if left >= 60 then return string.format("%d:%02d", math.floor(left / 60), math.floor(left % 60)) end
    if left >= 10 then return string.format("%d", math.floor(left)) end
    return string.format("%.1f", left)
end

-- Moves one bar towards where it should be. Returns true while it still has somewhere to go.
local function DrawBar(p, r, row, kind, part, now, dt)
    local sv = P.sv
    local want = part
    if sv.motion == "fill" and kind and kind ~= "aura" then want = 1 - part end
    local gapLeft = want - row.shown
    if sv.smooth and math.abs(gapLeft) > 0.002 then
        -- Glides instead of jumping when a buff is refreshed or lost.
        row.shown = row.shown + gapLeft * math.min(1, dt * 12)
    else
        row.shown, gapLeft = want, 0
    end
    if kind then row.kind, row.part = kind, part end
    local w = row.fillMax * row.shown
    local visible = w >= 0.5
    row.fill:SetHidden(not visible)
    local shine, tip = false, false
    if visible then
        local x = 0
        if sv.motion == "right" then x = row.fillMax - w elseif sv.motion == "center" then x = (row.fillMax - w) / 2 end
        local inset, h = row.inset, row.fillH
        Place(row.fill, row.bar, inset + x, inset, w, h)
        local r1, g1, b1, r2, g2, b2 = BarColors(p, r, row.kind, row.part or 1, now)
        local alpha = 1
        if sv.effect == "pulse" and row.kind ~= "cd" then
            alpha = 0.82 + 0.18 * math.sin(now * 5 * sv.speed / 100 + r * 0.5)
        end
        row.fill:SetGradientColors(ORIENTATION_HORIZONTAL, r1, g1, b1, alpha, r2, g2, b2, alpha)

        if sv.effect == "shine" and row.kind ~= "cd" then
            local half = row.fillMax * 0.09
            if w > half * 3 then
                shine = true
                local travel = (now * 0.55 * sv.speed / 100 + r * 0.13) % 1.5
                local at = (w - half * 2) * math.min(travel, 1)
                shine = travel < 1
                local bright = 0.6 * math.sin(math.min(travel, 1) * math.pi)
                Place(row.shine[1], row.bar, inset + x + at, inset, half, h)
                Place(row.shine[2], row.bar, inset + x + at + half, inset, half, h)
                row.shine[1]:SetGradientColors(ORIENTATION_HORIZONTAL, 1, 1, 1, 0, 1, 1, 1, bright)
                row.shine[2]:SetGradientColors(ORIENTATION_HORIZONTAL, 1, 1, 1, bright, 1, 1, 1, 0)
            end
        end
        if sv.tip and row.kind ~= "aura" and w > row.one * 4 then
            tip = true
            local t = row.one * 2
            Place(row.tip, row.bar, inset + (sv.motion == "right" and x or x + w - t), inset, t, h)
            row.tip:SetColor(1, 1, 1, 0.75)
        end
    end
    row.shine[1]:SetHidden(not shine)
    row.shine[2]:SetHidden(not shine)
    row.tip:SetHidden(not tip)
    return gapLeft ~= 0
end

local function DrawList(list, units, now, dt, words)
    local sv = P.sv
    local busy = P.preview
    local moving = sv.smooth and (sv.effect ~= "none" or sv.colorMode == "rainbow")
    for _, p in ipairs(list) do
        local set = p.set
        if set then
            local up = 0
            local headText, headColor
            for r = 1, p.n do
                local row, unit = p.rows[r], units[r]
                if unit then
                    local kind, s, e, stacks = Best(set, r, unit, now)
                    local part = 0
                    if kind == "aura" then
                        part, up = 1, up + 1
                        busy = busy or moving
                    elseif kind then
                        busy = true
                        if e > s then part = zo_clamp((e - now) / (e - s), 0, 1) end
                        if kind == "on" then up = up + 1 end
                    end
                    if sv.showBar and DrawBar(p, r, row, kind, part, now, dt) then busy = true end
                    if words then
                        local cooling = kind == "cd"
                        local text = sv.idle
                        if kind == "aura" then
                            text = "ON"
                        elseif kind then
                            text = TimeText(math.max(0, e - now))
                            if stacks and stacks > 1 then text = stacks .. "x " .. text end
                        end
                        local color = cooling and sv.cCool or sv.cTime
                        if p.own then
                            -- Small box: the timer takes the place of the piece count while it runs.
                            if kind then headText, headColor = text, color end
                        else
                            row.time:Set(text, color, nil, p.size)
                            row.name:Set(unit.name, sv.cName, p.width - 3 * p.pad - row.time.w, p.size)
                        end
                    end
                end
            end
            if words then
                p.count:Set(headText or (p.own and set.pieces .. "/" .. set.max or up .. "/" .. p.n), headColor or sv.cCount, nil, p.size)
                p.title:Set(set.name, sv.colorMode == "set" and sv.nameMatch and p.color or sv.cSet, p.width - p.left - 2 * p.pad - p.count.w, p.size)
            end
        end
    end
    return busy
end

function P.Wake()
    awake = true
    lastText = 0
end

local function OnUpdate()
    if not awake then return end
    local now = P.Now()
    local words = now - lastText >= 0.1
    if not words and not P.sv.smooth then return end
    local dt = zo_clamp(now - lastFrame, 0, 0.1)
    lastFrame = now
    if words then lastText = now end
    local _, units = Data()
    local a = DrawList(panels, units, now, dt, words)
    local b = DrawList(soloPanels, units, now, dt, words)
    -- Sleeps when nothing is running, so an idle tracker costs nothing.
    if words and not (a or b) then awake = false end
end

------------------------------------------------------------------ showing and hiding
local function OnHud()
    return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
end

function P.UpdateVisible()
    if not root then return end
    local sv = P.sv
    local show = P.preview
    if not show then
        local pvp = IsPlayerInAvAWorld() or IsActiveWorldBattleground()
        show = #P.sets > 0 and OnHud()
            and ((pvp and sv.pvp) or (not pvp and sv.pve))
            and (not sv.combatOnly or IsUnitInCombat("player"))
    end
    root:SetHidden(not show)
    solo:SetHidden(not show)
end

function P.SetPreview(on)
    P.preview = on
    root:SetDrawTier(on and DT_HIGH or DT_LOW)
    solo:SetDrawTier(on and DT_HIGH or DT_LOW)
    P.Layout()
end

local function NewWindow(name, keyX, keyY)
    local w = WM:CreateTopLevelWindow(name)
    w:SetClampedToScreen(true)
    w:SetHidden(true)
    w:SetDrawTier(DT_LOW)
    w:SetHandler("OnMoveStop", function()
        P.sv[keyX], P.sv[keyY] = math.floor(w:GetLeft()), math.floor(w:GetTop())
    end)
    return w
end

function P.CreateView()
    root = NewWindow("PixelSetTrackerWindow", "x", "y")
    solo = NewWindow("PixelSetTrackerSolo", "soloX", "soloY")
    root:SetHandler("OnUpdate", OnUpdate)
    local function Changed() P.UpdateVisible() end
    HUD_SCENE:RegisterCallback("StateChange", Changed)
    HUD_UI_SCENE:RegisterCallback("StateChange", Changed)
end
