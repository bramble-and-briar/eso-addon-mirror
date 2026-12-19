-- The cute theme every window shares: colours, rounded shapes, buttons, animations and
-- friendly wording. Colours and shapes first, then the moving parts (all of which the
-- "Cute animations" setting turns off).
local SBR = ScoreboardRemastered
local T = {}
SBR.Theme = T

local WM = WINDOW_MANAGER

---------------------------------------------------------------------------
-- colours
---------------------------------------------------------------------------
local function Hex(rgb)
    return string.format("%02X%02X%02X", math.floor(rgb[1] * 255 + 0.5), math.floor(rgb[2] * 255 + 0.5), math.floor(rgb[3] * 255 + 0.5))
end
local COLORS
function T.Colors()
    if not COLORS then
        COLORS = {
            normal = { SBR.HexToRGB("E3D3F2") },   -- lilac: list text, labels
            selected = { SBR.HexToRGB("FFFFFF") }, -- selected / important values
            disabled = { SBR.HexToRGB("7D6C93") }, -- empty cells
            dim = { SBR.HexToRGB("B7A4CE") },      -- captions
            title = { SBR.HexToRGB("FFD9EC") },
            pink = { SBR.HexToRGB("FF9CCB") },
            lavender = { SBR.HexToRGB("B9A2FF") },
            butter = { SBR.HexToRGB("FFE39A") },
            mint = { SBR.HexToRGB("A8F0C0") },
            rose = { SBR.HexToRGB("FF9DA8") },
            fight = { SBR.HexToRGB("FFD9A8") },    -- peach
            vs = { SBR.HexToRGB("A8DEFF") },       -- baby blue
            panelTop = { SBR.HexToRGB("3A2358") }, -- plum, fading to indigo
            panelWon = { SBR.HexToRGB("6A3370") }, -- rosy plum
            panelBottom = { SBR.HexToRGB("17122F") },
        }
        COLORS.normalHex, COLORS.selectedHex, COLORS.disabledHex = Hex(COLORS.normal), Hex(COLORS.selected), Hex(COLORS.disabled)
    end
    return COLORS
end
local Colors = T.Colors

function T.Paint(control, rgb, a) control:SetColor(rgb[1], rgb[2], rgb[3], a or 1) end

function T.Mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, (a[4] or 1) + ((b[4] or 1) - (a[4] or 1)) * t }
end
function T.Alpha(rgb, a) return { rgb[1], rgb[2], rgb[3], a } end
-- a team's colour, softened towards white
function T.Pastel(hex) return T.Mix({ SBR.HexToRGB(hex or "FFFFFF") }, { 1, 1, 1 }, 0.35) end
function T.PastelHex(hex) return Hex(T.Pastel(hex)) end
local Paint, Mix, Alpha = T.Paint, T.Mix, T.Alpha

-- how a result looks and reads, everywhere
T.RESULT = {
    won = { text = "Victory!", rgb = Colors().mint }, lost = { text = "Defeat", rgb = Colors().rose },
    tie = { text = "It's a draw!", rgb = Colors().butter }, left = { text = "Left early", rgb = Colors().dim },
    unknown = { text = "Unfinished", rgb = Colors().dim },
}

-- art/ is the add-on's own; everything white in it is tinted in code
local ART = "ScoreboardRemastered/art/"
T.TEX = {
    heart = ART .. "heart.dds",
    crown = ART .. "crown.dds",
    star = ART .. "star.dds",
    sparkle = ART .. "sparkle.dds",
    corner = ART .. "corner.dds",
    cornerRing = ART .. "corner_ring.dds",
    cap = ART .. "cap.dds",
    circle = ART .. "circle.dds",
}
local TEX = T.TEX

function T.InlineIcon(texture, size) return zo_iconFormat(texture, size, size) end
-- between the parts of a line
T.DOT = "  |cFF9CCB•|r  "

---------------------------------------------------------------------------
-- shapes
---------------------------------------------------------------------------
local counter = 0
local function NextName(kind)
    counter = counter + 1
    return string.format("SBR_T_%s%d", kind, counter)
end

local function Texture(parent, path, level)
    local t = WM:CreateControl(NextName("Tex"), parent, CT_TEXTURE)
    if path then t:SetTexture(path) end
    t:SetColor(1, 1, 1, 1)
    if level then t:SetDrawLevel(level) end
    return t
end

-- A full-screen dim behind a window: deep plum rather than black.
function T.CreateDim(parent, alpha)
    local t = Texture(parent)
    t:SetColor(0.07, 0.03, 0.13, alpha or 0.62)
    t:SetAnchorFill(parent)
    return t
end

-- A rounded panel filling `parent`: a vertical gradient with a soft pink-to-lavender
-- outline. Built from plain fills and corner textures, so it's sharp at any size.
local PANEL_RADIUS, PANEL_LINE = 24, 2
local PANEL_ALPHA = 0.97

function T.CreatePanel(parent)
    local R, L = PANEL_RADIUS, PANEL_LINE
    local function piece(texture)
        return Texture(parent, texture)
    end
    -- { control, band }: which slice of the panel's height the piece covers
    local fills, lines = {}, {}
    local function corner(list, texture, point, flipX, flipY)
        local t = piece(texture)
        t:SetDimensions(R, R)
        t:SetAnchor(point, parent, point, 0, 0)
        t:SetTextureCoords(flipX and 1 or 0, flipX and 0 or 1, flipY and 1 or 0, flipY and 0 or 1)
        list[#list + 1] = { t, flipY and "low" or "high" }
    end
    local function corners(list, texture)
        corner(list, texture, TOPLEFT, false, false)
        corner(list, texture, TOPRIGHT, true, false)
        corner(list, texture, BOTTOMLEFT, false, true)
        corner(list, texture, BOTTOMRIGHT, true, true)
    end
    local function rect(list, band, p1, x1, y1, p2, x2, y2)
        local t = piece()
        t:SetAnchor(TOPLEFT, parent, p1, x1, y1)
        t:SetAnchor(BOTTOMRIGHT, parent, p2, x2, y2)
        list[#list + 1] = { t, band }
    end
    corners(fills, TEX.corner)
    rect(fills, "high", TOPLEFT, R, 0, TOPRIGHT, -R, R)
    rect(fills, "middle", TOPLEFT, 0, R, BOTTOMRIGHT, 0, -R)
    rect(fills, "low", BOTTOMLEFT, R, -R, BOTTOMRIGHT, -R, 0)
    corners(lines, TEX.cornerRing)
    rect(lines, "high", TOPLEFT, R, 0, TOPRIGHT, -R, L)
    rect(lines, "middle", TOPLEFT, 0, R, BOTTOMLEFT, L, -R)
    rect(lines, "middle", TOPRIGHT, -L, R, BOTTOMRIGHT, 0, -R)
    rect(lines, "low", BOTTOMLEFT, R, -L, BOTTOMRIGHT, -R, 0)

    local panel = { height = 0 }
    -- each piece gets its own slice of the gradient, so the joins don't show
    function panel:Paint(height, tint)
        tint = tint or Colors().panelTop
        if self.height == height and self.tint and self.tint[1] == tint[1] and self.tint[2] == tint[2] and self.tint[3] == tint[3] then return end
        self.height, self.tint = height, tint
        local edge = math.min(0.5, R / math.max(1, height))
        local bands = { high = { 0, edge }, middle = { edge, 1 - edge }, low = { 1 - edge, 1 } }
        local function paint(list, top, bottom)
            for _, p in ipairs(list) do
                local a, b = Mix(top, bottom, bands[p[2]][1]), Mix(top, bottom, bands[p[2]][2])
                SBR.Gradient(p[1], a, b)
            end
        end
        paint(fills, Alpha(tint, PANEL_ALPHA), Alpha(Colors().panelBottom, PANEL_ALPHA))
        paint(lines, Alpha(Colors().pink, 0.95), Alpha(Colors().lavender, 0.6))
    end
    return panel
end

T.STRIP_W = 12 -- the rounded, coloured end of a pill

-- A horizontal pill with round ends, filling `parent` minus a small gap below.
function T.CreatePill(parent, gap)
    local function cap(flip)
        local t = Texture(parent, TEX.cap)
        t:SetTextureCoords(flip and 1 or 0, flip and 0 or 1, 0, 1)
        t:SetAnchor(flip and TOPRIGHT or TOPLEFT, parent, flip and TOPRIGHT or TOPLEFT, 0, 0)
        return t
    end
    local pill = { left = cap(false), right = cap(true), body = Texture(parent) }
    pill.body:SetAnchor(TOPLEFT, parent, TOPLEFT, T.STRIP_W, 0)
    pill.body:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -T.STRIP_W, -gap)
    function pill:SetHeight(h)
        self.left:SetDimensions(T.STRIP_W, h - gap)
        self.right:SetDimensions(T.STRIP_W, h - gap)
    end
    -- capColor: the left end (nil = same as the body)
    function pill:Paint(a, b, capColor)
        capColor = capColor or a
        self.left:SetColor(capColor[1], capColor[2], capColor[3], capColor[4] or 1)
        self.right:SetColor(b[1], b[2], b[3], b[4])
        SBR.Gradient(self.body, a, b, true)
    end
    return pill
end

-- A rounded box filling `parent`, with a two-colour gradient in either direction.
-- Paint() needs the size, so each piece gets its own slice of the gradient.
function T.CreateRound(parent, level)
    local round = {}
    local corners, rects = {}, {}
    for i, point in ipairs({ TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT }) do
        local right, low = i % 2 == 0, i > 2
        local t = Texture(parent, TEX.corner, level)
        t:SetAnchor(point, parent, point, 0, 0)
        t:SetTextureCoords(right and 1 or 0, right and 0 or 1, low and 1 or 0, low and 0 or 1)
        corners[i] = t
    end
    for i = 1, 3 do rects[i] = Texture(parent, nil, level) end

    local function Place(r)
        if round.radius == r then return end
        round.radius = r
        for _, t in ipairs(corners) do t:SetDimensions(r, r) end
        for _, t in ipairs(rects) do t:ClearAnchors() end
        rects[1]:SetAnchor(TOPLEFT, parent, TOPLEFT, r, 0)
        rects[1]:SetAnchor(BOTTOMRIGHT, parent, TOPRIGHT, -r, r)
        rects[2]:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, r)
        rects[2]:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, -r)
        rects[3]:SetAnchor(TOPLEFT, parent, BOTTOMLEFT, r, -r)
        rects[3]:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -r, 0)
    end

    -- a, b: { r, g, b, alpha }; b nil = one colour. horizontal: a = left, b = right
    function round:Paint(w, h, radius, a, b, horizontal)
        b = b or a
        local r = math.min(radius, w / 2, h / 2)
        Place(r)
        local e = r / math.max(1, horizontal and w or h)
        local function fill(t, from, to) SBR.Gradient(t, Mix(a, b, from), Mix(a, b, to), horizontal) end
        for i, t in ipairs(corners) do
            local far
            if horizontal then far = i % 2 == 0 else far = i > 2 end
            fill(t, far and 1 - e or 0, far and 1 or e)
        end
        if horizontal then
            fill(rects[1], e, 1 - e)
            fill(rects[2], 0, 1)
            fill(rects[3], e, 1 - e)
        else
            fill(rects[1], 0, e)
            fill(rects[2], e, 1 - e)
            fill(rects[3], 1 - e, 1)
        end
    end
    return round
end

-- A rounded progress bar. Set(fraction, rgb, id): with an id it grows from empty.
function T.CreateBar(parent, w, h, level)
    local bar = WM:CreateControl(NextName("Bar"), parent, CT_CONTROL)
    bar:SetDimensions(w, h)
    bar.track = T.CreateRound(bar, level)
    bar.fillBox = WM:CreateControl(NextName("Fill"), bar, CT_CONTROL)
    bar.fillBox:SetAnchor(TOPLEFT, bar, TOPLEFT, 0, 0)
    bar.fill = T.CreateRound(bar.fillBox, level and level + 1)
    function bar:Set(fraction, rgb, id, delay)
        local width, height = w, h
        self.track:Paint(width, height, height / 2, { 0.05, 0.02, 0.12, 0.6 })
        local full = zo_clamp(fraction or 0, 0, 1) * width
        self.fillBox:SetHidden(full <= 0)
        local function show(t)
            local fw = math.max(height, full * t)
            self.fillBox:SetDimensions(fw, height)
            self.fill:Paint(fw, height, height / 2, Alpha(Mix(rgb, Colors().pink, 0.45), 1), Alpha(rgb, 1), true)
        end
        local key = "bar" .. self:GetName()
        if id and full > 0 then
            T.Tween(key, 600, show, delay)
        else
            T.Cancel(key)
            show(1)
        end
    end
    return bar
end

-- A pill-shaped button for mouse windows, with its own hover and click colours.
function T.CreateButton(parent, text, width, onClick, height)
    height = height or 28
    local b = WM:CreateControl(NextName("Button"), parent, CT_CONTROL)
    b:SetDimensions(width, height)
    b:SetMouseEnabled(true)
    local round = T.CreateRound(b)
    local label = WM:CreateControl(NextName("ButtonText"), b, CT_LABEL)
    label:SetFont("ZoFontGame")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchorFill(b)
    label:SetText(text)
    Paint(label, Colors().title)
    b.label = label
    local function look(strength)
        round:Paint(width, height, height / 2, Alpha(Colors().pink, strength), Alpha(Colors().lavender, strength * 0.8))
    end
    look(0.30)
    b:SetHandler("OnMouseEnter", function()
        look(0.55)
        Paint(label, Colors().selected)
    end)
    b:SetHandler("OnMouseExit", function()
        look(0.30)
        Paint(label, Colors().title)
    end)
    b:SetHandler("OnMouseDown", function() look(0.75) end)
    b:SetHandler("OnMouseUp", function(_, button, upInside)
        look(upInside and 0.55 or 0.30)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
            if SOUNDS and SOUNDS.DEFAULT_CLICK then PlaySound(SOUNDS.DEFAULT_CLICK) end
            onClick(b)
        end
    end)
    return b
end

function T.CreateCloseButton(parent, onClick)
    local b = T.CreateButton(parent, "×", 24, onClick, 24)
    b:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -9, 9)
    return b
end

---------------------------------------------------------------------------
-- animations
---------------------------------------------------------------------------
function T.Animated() return not (SBR.sv and SBR.sv.cuteAnimations == false) end

local TICKER = SBR.name .. "_Theme"
local tweens, running = {}, false

local function EaseOut(t) return 1 - (1 - t) * (1 - t) * (1 - t) end
-- overshoots a little, then settles
local function EaseBounce(t)
    local u = t - 1
    return 1 + 2.7 * u * u * u + 1.7 * u * u
end
local function Linear(t) return t end

local function Tick()
    local now = GetGameTimeMilliseconds()
    -- a tween may start or replace others while it runs: work from a copy
    local list = {}
    for id, tw in pairs(tweens) do list[#list + 1] = { id, tw } end
    for _, item in ipairs(list) do
        local id, tw = item[1], item[2]
        if tweens[id] == tw then
            local t = (now - tw.start) / tw.ms
            if t >= 1 then
                tweens[id] = nil
                tw.fn(1)
            elseif t >= 0 then
                tw.fn(tw.ease(t))
            end
        end
    end
    if next(tweens) == nil then
        EVENT_MANAGER:UnregisterForUpdate(TICKER)
        running = false
    end
end

-- fn(0..1) every frame for ms, after an optional delay; always ends on fn(1). A new
-- tween with the same id replaces the old one. Nothing runs while nothing moves.
function T.Tween(id, ms, fn, delay, ease)
    if not T.Animated() then
        tweens[id] = nil
        fn(1)
        return
    end
    tweens[id] = { start = GetGameTimeMilliseconds() + (delay or 0), ms = ms, fn = fn, ease = ease or EaseOut }
    fn(0)
    if not running then
        running = true
        EVENT_MANAGER:RegisterForUpdate(TICKER, 0, Tick)
    end
end

-- Stop without finishing (the control is being used for something else).
function T.Cancel(id) tweens[id] = nil end

-- A window springs open. The frame must be anchored by its centre.
function T.PopIn(id, frame, scale)
    T.Tween(id, 260, function(t)
        frame:SetScale(scale * (0.93 + 0.07 * t))
        frame:SetAlpha(math.max(0, math.min(1, t * 1.4)))
    end, 0, EaseBounce)
end

-- list rows arrive one after another
function T.Cascade(id, controls)
    for i, c in ipairs(controls) do
        T.Tween(id .. i, 240, function(t) c:SetAlpha(t) end, (i - 1) * 40)
    end
end

-- The number in a text runs up from zero: "57%", "+1.25k" and "2.31" all work. Text
-- without a number is just set.
function T.CountUp(label, text, delay)
    local before, number, after = text:match("^(%D-)(%d+%.?%d*)(.*)$")
    local value = tonumber(number)
    if not value then
        T.SetText(label, text)
        return
    end
    local decimals = #(number:match("%.(%d*)$") or "")
    T.Tween("count" .. label:GetName(), 700, function(t)
        label:SetText(t >= 1 and text or string.format("%s%." .. decimals .. "f%s", before, value * t, after))
    end, delay)
end
-- for labels that may still be counting
function T.SetText(label, text)
    T.Cancel("count" .. label:GetName())
    label:SetText(text)
end

-- one heartbeat: the control swells and settles
function T.Beat(control, size)
    T.Tween("beat" .. control:GetName(), 380, function(t)
        local s = size * (1 + 0.35 * math.sin(math.pi * t))
        control:SetDimensions(s, s)
    end)
end

-- Textures that fade in and out while their window is on screen.
function T.Twinkle(parent, textures)
    for i, t in ipairs(textures) do
        if ANIMATION_MANAGER and ANIMATION_ALPHA then
            t.twinkle = ANIMATION_MANAGER:CreateTimeline()
            local fade = t.twinkle:InsertAnimation(ANIMATION_ALPHA, t, 0)
            fade:SetAlphaValues(0.2, 1)
            fade:SetDuration(900 + i * 170) -- each at its own pace
            t.twinkle:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
        end
    end
    parent:SetHandler("OnEffectivelyShown", function()
        for _, t in ipairs(textures) do
            if t.twinkle and T.Animated() then t.twinkle:PlayFromStart() end
        end
    end)
    parent:SetHandler("OnEffectivelyHidden", function()
        for _, t in ipairs(textures) do if t.twinkle then t.twinkle:Stop() end end
    end)
end

-- defs: { x, y, size, texture, colour } measured from the parent's top left
function T.CreateSparkles(parent, defs)
    local list = {}
    for i, d in ipairs(defs) do
        local t = Texture(parent, TEX[d[4]])
        if d[5] then Paint(t, Colors()[d[5]]) end
        t:SetDimensions(d[3], d[3])
        t:SetAnchor(CENTER, parent, TOPLEFT, d[1], d[2])
        list[i] = t
    end
    T.Twinkle(parent, list)
    return list
end

-- Hearts, stars and sparkles drift down over a window for a few seconds.
local CONFETTI, CONFETTI_MS = 24, 4200
function T.Confetti(parent, w, h)
    if not T.Animated() then return end
    local bits = parent.confetti
    if not bits then
        bits = {}
        local kinds = { { "heart" }, { "star", "butter" }, { "sparkle", "lavender" }, { "heart" }, { "sparkle", "title" } }
        for i = 1, CONFETTI do
            local kind = kinds[(i - 1) % #kinds + 1]
            local t = Texture(parent, TEX[kind[1]], 30)
            if kind[2] then Paint(t, Colors()[kind[2]]) end
            local size = 12 + (i * 7) % 13
            t:SetDimensions(size, size)
            t:SetHidden(true)
            -- spread evenly but out of order, each with its own start and sway
            t.x, t.wait, t.sway = ((i * 11) % CONFETTI + 0.5) / CONFETTI, ((i * 5) % 12) / 12 * 0.35, i * 1.7
            bits[i] = t
        end
        parent.confetti = bits
    end
    T.Tween("confetti" .. parent:GetName(), CONFETTI_MS, function(t)
        for _, b in ipairs(bits) do
            local p = (t - b.wait) / 0.65
            local on = p > 0 and p < 1
            b:SetHidden(not on)
            if on then
                b:ClearAnchors()
                b:SetAnchor(CENTER, parent, TOPLEFT, 30 + (w - 60) * b.x + 18 * math.sin(p * 7 + b.sway), 14 + (h - 40) * p)
                b:SetAlpha(math.min(1, p * 8, (1 - p) * 3))
                b:SetTextureRotation(0.4 * math.sin(p * 6 + b.sway))
            end
        end
    end, 0, Linear)
end

---------------------------------------------------------------------------
-- words
---------------------------------------------------------------------------
local CHEERS = {
    won = { "You were wonderful!", "That was so pretty!", "Cake for everyone!", "Purrfect teamwork!", "Absolutely sparkling!" },
    lost = { "Hugs! Next one's yours.", "You tried so hard!", "Shake it off, sweetie.", "Still adorable.", "Snack break, then revenge?" },
    tie = { "Best friends now?", "Too evenly cute!", "Cookies for everybody!" },
    left = { "See you soon!" },
}
-- the same match always gets the same line
function T.Cheer(result, seed)
    local list = CHEERS[result]
    if not list then return "Good game!" end
    seed = tostring(seed or "")
    local sum = 0
    for i = 1, #seed do sum = sum + seed:byte(i) end
    return list[sum % #list + 1]
end

-- cuter names for the titles in Data/Report.lua (saved matches keep the plain ones)
local TITLES = {
    Slayer = "Fierce Kitten", Vanguard = "Little Firecracker", Lifeline = "Guardian Angel", Wingman = "Best Buddy",
    ["Objective runner"] = "Busy Bee", Medalist = "Shiny Collector", Unbreakable = "Tough Cookie",
}
function T.Title(title) return title and (TITLES[title] or title) end

ScoreboardRemastered.Mark("UI/Theme.lua")
