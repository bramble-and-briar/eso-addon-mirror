-- Strendant's Runes - setup window (/runes)
-- Left: general + ring settings. Middle: the ring as a radial menu (top = front).
-- Right: the selected slot's rune.

local R = StrendantsRunes
local WM = WINDOW_MANAGER
local TEX = R.TEX

local W, H = 1100, 850
local FONT, SMALL, HEAD = "ZoFontGame", "ZoFontGameSmall", "ZoFontWinH4"
local TXT = { 0.92, 0.90, 0.84 }
local DIM = { 0.60, 0.58, 0.52 }
local ACC = { 0.95, 0.78, 0.35 }

local refreshers = {}
local UI_TAB = "layout"
local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end

local n = 0
local function Name(kind) n = n + 1 return "StrendantsRunesUI" .. kind .. n end

local function Clamp(v, lo, hi) return R.Clamp(v, lo, hi) end
local function Ring() return R.P.rings[R.selRing] end
local function Rune() local ring = Ring() return ring and ring.slots[R.selSlot] end
-- for setters: the selected rune, or a throwaway table when the slot is empty
local function RuneW() return Rune() or { list = {}, color = { 1, 1, 1 } } end
local function Changed() R.InvalidateCaches(); R.RefreshSetup() end

---------------------------------------------------------------------------
-- Small widget kit (plain controls only, no templates)
---------------------------------------------------------------------------

local function Label(parent, text, x, y, w, h, font, align, col)
    local l = WM:CreateControl(Name("L"), parent, CT_LABEL)
    l:SetFont(font or FONT)
    l:SetText(text or "")
    local c = col or TXT
    l:SetColor(c[1], c[2], c[3], 1)
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    l:SetDimensions(w or 200, h or 24)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLevel(3)
    return l
end

local function Box(parent, x, y, w, h, a, edge)
    local b = WM:CreateControl(Name("B"), parent, CT_BACKDROP)
    b:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    b:SetDimensions(w, h)
    b:SetCenterColor(0, 0, 0, a or 0.5)
    b:SetEdgeTexture("", 1, 1, 1)
    local e = edge or 0.35
    b:SetEdgeColor(e, e, e * 0.9, 0.9)
    b:SetDrawLevel(1)
    return b
end

local function Button(parent, text, x, y, w, h, onClick)
    assert(type(text) == "string" and type(x) == "number", "Button(parent, text, x, y, w, h, onClick)")
    local b = Box(parent, x, y, w, h, 0.65, 0.5)
    b:SetMouseEnabled(true)
    b.label = Label(b, text, 0, 0, w, h, FONT, TEXT_ALIGN_CENTER)
    b:SetHandler("OnMouseEnter", function() b:SetCenterColor(0.30, 0.24, 0.10, 0.85) end)
    b:SetHandler("OnMouseExit", function() b:SetCenterColor(0, 0, 0, 0.65) end)
    b:SetHandler("OnMouseDown", function() end)
    b:SetHandler("OnMouseUp", function(_, button, upInside) if upInside then onClick(button) end end)
    return b
end

-- "< value >": left click = next, right click = previous
-- [<] value [>]: arrows step back / forward, a click on the value steps forward,
-- right click steps back, the mouse wheel works too
local function Cycle(parent, x, y, w, label, options, get, set, lw)
    lw = lw or 120                  -- label width
    Label(parent, label, x, y, lw, 26)
    local bw = 28
    local function step(dir)
        local opts = type(options) == "function" and options() or options
        if #opts == 0 then return end
        local cur = 1
        for i, o in ipairs(opts) do if o[1] == get() then cur = i end end
        set(opts[(cur - 1 + dir) % #opts + 1][1])
        Changed()
    end
    Button(parent, "<", x + lw, y, bw, 26, function() step(-1) end)
    local mid = Button(parent, "", x + lw + bw + 4, y, w - lw - 2 * bw - 8, 26, function(button)
        step(button == MOUSE_BUTTON_INDEX_RIGHT and -1 or 1)
    end)
    Button(parent, ">", x + w - bw, y, bw, 26, function() step(1) end)
    mid:SetHandler("OnMouseWheel", function(_, delta) step(delta > 0 and -1 or 1) end)
    OnRefresh(function()
        local opts = type(options) == "function" and options() or options
        local text = "-"
        for _, o in ipairs(opts) do if o[1] == get() then text = o[2] end end
        mid.label:SetText(text)
    end)
    return mid
end

local function Check(parent, x, y, w, label, get, set)
    local b
    b = Button(parent, "", x, y, w, 26, function() set(not get()); Changed() end)
    b.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    b.label:SetAnchor(TOPLEFT, b, TOPLEFT, 8, 0)
    OnRefresh(function() b.label:SetText((get() and "[x]  " or "[  ]  ") .. label) end)
    return b
end

-- a hover hint on depth buffer checkboxes (keeps the button's own hover colour)
local DEPTH_TIP = "Walls and the character hide it when they are in front.\n"
    .. "Works only with Sub-sampling quality High, at the monitor's\n"
    .. "native resolution and without DLSS / upscaling.\nChanges apply at once."
-- a hover hint on any control that has OnMouseEnter / OnMouseExit (keeps its own handlers)
local function TipOn(b, text)
    if not b then return b end
    local enter, exit = b:GetHandler("OnMouseEnter"), b:GetHandler("OnMouseExit")
    b:SetMouseEnabled(true)
    b:SetHandler("OnMouseEnter", function(...)
        if enter then enter(...) end
        pcall(function()
            InitializeTooltip(InformationTooltip, b, BOTTOM, 0, -6)
            SetTooltipText(InformationTooltip, text)
        end)
    end)
    b:SetHandler("OnMouseExit", function(...)
        if exit then exit(...) end
        pcall(function() ClearTooltip(InformationTooltip) end)
    end)
    return b
end

local function DepthTip(b, extra)
    local text = extra and (DEPTH_TIP .. "\n" .. extra) or DEPTH_TIP
    local enter, exit = b:GetHandler("OnMouseEnter"), b:GetHandler("OnMouseExit")
    b:SetHandler("OnMouseEnter", function(...)
        if enter then enter(...) end
        pcall(function()
            InitializeTooltip(InformationTooltip, b, BOTTOM, 0, -6)
            SetTooltipText(InformationTooltip, text)
        end)
    end)
    b:SetHandler("OnMouseExit", function(...)
        if exit then exit(...) end
        pcall(function() ClearTooltip(InformationTooltip) end)
    end)
    return b
end

local function Slider(parent, x, y, w, label, min, max, step, fmt, get, set)
    local lbl = Label(parent, label, x, y, w - 80, 22)
    local val = Label(parent, "", x + w - 80, y, 80, 22, FONT, TEXT_ALIGN_RIGHT, ACC)
    local track = Box(parent, x, y + 24, w, 12, 0.8, 0.45)
    track.lbl, track.val = lbl, val
    track:SetMouseEnabled(true)
    local fill = WM:CreateControl(Name("F"), track, CT_BACKDROP)
    fill:SetAnchor(TOPLEFT, track, TOPLEFT, 1, 1)
    fill:SetDimensions(1, 10)
    fill:SetCenterColor(ACC[1], ACC[2], ACC[3], 0.85)
    fill:SetEdgeColor(0, 0, 0, 0)
    fill:SetDrawLevel(2)
    local function show(v)
        local f = (v - min) / (max - min)
        fill:SetWidth(math.max(1, (w - 2) * Clamp(f, 0, 1)))
        val:SetText(string.format(fmt, v))
    end
    local function fromMouse()
        local mx = GetUIMousePosition()
        local f = Clamp((mx - track:GetLeft()) / w, 0, 1)
        local v = min + f * (max - min)
        v = math.floor(v / step + 0.5) * step
        v = Clamp(v, min, max)
        if v ~= get() then set(v); show(v) end
    end
    track:SetHandler("OnMouseDown", function() track.drag = true; fromMouse() end)
    track:SetHandler("OnMouseUp", function() track.drag = false; Changed() end)
    track:SetHandler("OnUpdate", function() if track.drag then fromMouse() end end)
    track:SetHandler("OnMouseWheel", function(_, delta)
        set(Clamp(get() + (delta > 0 and step or -step), min, max)); show(get())
    end)
    OnRefresh(function() show(get()) end)
    return track
end

-- hide / show a slider with its label and value
local function ShowSlider(track, show)
    track:SetHidden(not show)
    track.lbl:SetHidden(not show)
    track.val:SetHidden(not show)
end

local function Edit(parent, x, y, w, onEnter)
    local bg = Box(parent, x, y, w, 26, 0.85, 0.45)
    local e
    local ok = pcall(function() e = WM:CreateControlFromVirtual(Name("E"), bg, "ZO_DefaultEditForBackdrop") end)
    if not ok or not e then
        e = WM:CreateControl(Name("E"), bg, CT_EDITBOX)
        e:SetFont(FONT)
        e:SetColor(1, 1, 1, 1)
    end
    e:ClearAnchors()
    e:SetAnchor(TOPLEFT, bg, TOPLEFT, 6, 2)
    e:SetDimensions(w - 12, 22)
    e:SetMaxInputChars(80)
    e:SetMouseEnabled(true)
    e:SetHandler("OnEnter", function(self) onEnter(self:GetText()); self:LoseFocus() end)
    e:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    bg:SetMouseEnabled(true)
    bg:SetHandler("OnMouseUp", function() e:TakeFocus() end)
    return e
end

local function Icon(parent, x, y, size, file)
    local t = WM:CreateControl(Name("T"), parent, CT_TEXTURE)
    t:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    t:SetDimensions(size, size)
    if file then t:SetTexture(file) end
    t:SetDrawLevel(2)
    return t
end

-- the shared palette (API.lua): presets, the last used, copy / paste, the game's picker
local function ShowColorPicker(col, onPick, title)
    R.API.PickColor(col, onPick, title or "Rune colour")
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local win, fragment, scene
local StopSpin, ApplyFraming, ApplyView, ShiftCamera
local SCENE_NAME = "StrendantsRunesSetup"
local slotUI = {}
local diag = {}
local panels = {}
local alertRows, alertScroll = {}, 0
local ALERT_ROWS = 9

local function SubPanel(parent, x, y, w, h)
    local p = WM:CreateControl(Name("P"), parent, CT_CONTROL)
    p:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    p:SetDimensions(w, h)
    return p
end

local function BuildLeft(p)
    local x, w = 16, 320
    Label(p, "GENERAL", x, 56, 110, 26, HEAD, nil, ACC)
    -- hide the runes: on a mount, during a roll dodge (3.20: own switch, on by default)
    Label(p, "Hide:", x + 108, 56, 38, 26, SMALL, nil, DIM)
    TipOn(Check(p, x + 146, 56, 84, "Mount", function() return R.P.hideMounted end,
        function(v) R.P.hideMounted = v end), "Hide the runes while riding.")
    TipOn(Check(p, x + 234, 56, 86, "Dodge", function() return R.P.hideDodge ~= false end,
        function(v) R.P.hideDodge = v end), "Hide the runes during a roll dodge\n(with the hide effect below).")
    Cycle(p, x, 86, w, "Show", { { "never", "Never" }, { "always", "Always" }, { "combat", "Only in combat" } },
        function() return R.P.show end, function(v) R.P.show = v end)
    Cycle(p, x, 118, w, "Hide effect", { { "fade", "Quick fade" }, { "sparks", "Burst into sparks" } },
        function() return R.P.hideFx end, function(v) R.P.hideFx = v end)

    local copyId
    Cycle(p, x, 150, w - 80, "Copy from", function()
        local o = {}
        for _, c in ipairs(R.OtherCharacters()) do o[#o + 1] = { c.id, c.name } end
        if #o > 0 and not copyId then copyId = o[1][1] end
        return o
    end, function() return copyId end, function(v) copyId = v end)
    local copyBtn = Button(p, "Copy", x + w - 74, 150, 74, 26, function()
        if copyId then R.CopyFrom(copyId); Changed(); R.Say("Settings copied.") end
    end)
    copyBtn:SetDrawLevel(2)

    -- presets: sets of rings to switch between, each with its own HUD button look
    Label(p, "PRESET", x, 186, 100, 26, HEAD, nil, ACC)
    Cycle(p, x, 216, w, "Preset", function()
        local o = {}
        for i, pr in ipairs(R.P.presets) do o[#o + 1] = { i, pr.name } end
        return o
    end, function() return R.P.preset end, function(v) R.SwitchPreset(v) end)
    local nameEdit = Edit(p, x, 248, w - 160, function(text)
        if text and text:match("%S") then
            R.P.presets[R.P.preset].name = text:match("^%s*(.-)%s*$")
            Changed()
            if R.RefreshHud then R.RefreshHud() end
        end
    end)
    Button(p, "New", x + w - 154, 248, 74, 26, function() R.NewPreset() end)
    Button(p, "Del", x + w - 74, 248, 74, 26, function() R.DeletePreset() end)
    OnRefresh(function() nameEdit:SetText(R.P.presets[R.P.preset].name or "") end)
    local function Btn() return R.P.presets[R.P.preset].btn end
    Cycle(p, x, 280, w, "Button bg", R.BTN_BGS,
        function() return Btn().bg end, function(v) Btn().bg = v; if R.RefreshHud then R.RefreshHud() end end)
    local btnSyms = {}
    for _, e in ipairs(R.SYMBOLS) do btnSyms[#btnSyms + 1] = { e[1], e[2] } end
    Cycle(p, x, 312, w - 48, "Button symbol", btnSyms,
        function() return Btn().symbol end, function(v) Btn().symbol = v; if R.RefreshHud then R.RefreshHud() end end)
    local pbBox = Box(p, x + w - 40, 312, 40, 26, 1, 0.6)
    pbBox:SetMouseEnabled(true)
    local pbFill = WM:CreateControl(Name("S"), pbBox, CT_BACKDROP)
    pbFill:SetAnchor(TOPLEFT, pbBox, TOPLEFT, 3, 3)
    pbFill:SetDimensions(34, 20)
    pbFill:SetEdgeColor(0, 0, 0, 0)
    pbFill:SetDrawLevel(2)
    pbBox:SetHandler("OnMouseDown", function() end)
    pbBox:SetHandler("OnMouseUp", function(_, _, upInside)
        if not upInside then return end
        local col = Btn().color
        ShowColorPicker(col, function(r, g, b)
            col[1], col[2], col[3] = r, g, b
            R.RefreshSetup()
            if R.RefreshHud then R.RefreshHud() end
        end)
    end)
    OnRefresh(function() local c = Btn().color; pbFill:SetCenterColor(c[1], c[2], c[3], 1) end)

    Label(p, "RING", x, 350, 100, 26, HEAD, nil, ACC)
    local ringLabel = Label(p, "", x + 40, 380, 140, 26, FONT, TEXT_ALIGN_CENTER)
    Button(p, "<", x, 380, 36, 26, function()
        R.selRing = (R.selRing - 2) % #R.P.rings + 1; R.selSlot = 1; Changed()
    end)
    Button(p, ">", x + 184, 380, 36, 26, function()
        R.selRing = R.selRing % #R.P.rings + 1; R.selSlot = 1; Changed()
    end)
    Button(p, "+", x + 226, 380, 44, 26, function()
        if #R.P.rings >= R.MAX_RINGS then R.Say("At most " .. R.MAX_RINGS .. " rings.") return end
        local ring = R.NewRing()
        ring.height = Clamp(Ring().height + 0.4, 0, 3)
        table.insert(R.P.rings, ring)
        R.selRing, R.selSlot = #R.P.rings, 1
        Changed()
    end)
    Button(p, "Del", x + 276, 380, 44, 26, function()
        if #R.P.rings <= 1 then R.Say("The last ring cannot be deleted.") return end
        table.remove(R.P.rings, R.selRing)
        R.selRing, R.selSlot = math.min(R.selRing, #R.P.rings), 1
        Changed()
    end)
    OnRefresh(function() ringLabel:SetText(string.format("Ring %d / %d", R.selRing, #R.P.rings)) end)

    -- two tabs for the ring: Layout and Motion
    local tabs = {}
    local function Tab(key, label, tx)
        tabs[key] = Button(p, label, tx, 412, 61, 26, function() UI_TAB = key; R.RefreshSetup() end)
    end
    Tab("layout", "Layout", x)
    Tab("motion", "Motion", x + 65)
    Tab("offset", "Offset", x + 130)
    Tab("bars", "Bars", x + 195)
    local lay = SubPanel(p, x, 446, w, 380)
    local mot = SubPanel(p, x, 446, w, 380)
    local bars = SubPanel(p, x, 446, w, 380)
    local offP = SubPanel(p, x, 446, w, 380)
    OnRefresh(function()
        local cur = UI_TAB or "layout"
        if not tabs[cur] then cur = "layout"; UI_TAB = cur end     -- (3.20: the Band tab is gone)
        lay:SetHidden(cur ~= "layout")
        mot:SetHidden(cur ~= "motion")
        bars:SetHidden(cur ~= "bars")
        offP:SetHidden(cur ~= "offset")
        for key, b in pairs(tabs) do
            local on = key == cur
            b.label:SetColor(on and ACC[1] or DIM[1], on and ACC[2] or DIM[2], on and ACC[3] or DIM[3], 1)
        end
    end)

    Check(lay, 0, 0, w, "Ring enabled", function() return Ring().enabled end, function(v) Ring().enabled = v end)
    Cycle(lay, 0, 32, w, "Turns with", { { "character", "Character" }, { "camera", "Camera" },
        { "cloak", "On the cloak (Celestial Cloaks)" } },
        function() return Ring().follow end, function(v) Ring().follow = v end)
    Cycle(lay, 0, 64, w, "Runes face", { { "upright", "Stand upright" }, { "outward", "Stand, face out" }, { "camera", "Face camera" } },
        function() return Ring().facing or "upright" end, function(v) Ring().facing = v end)
    Slider(lay, 0, 98, w, "Height above ground", 0, 3, 0.05, "%.2f m",
        function() return Ring().height end, function(v) Ring().height = v end)
    Slider(lay, 0, 142, w, "Diameter", 0.4, 5, 0.05, "%.2f m",
        function() return Ring().diameter end, function(v) Ring().diameter = v end)
    Slider(lay, 0, 186, w, "Gap away from camera", 0, 170, 5, "%d deg",
        function() return Ring().gap end, function(v) Ring().gap = v end)
    Slider(lay, 0, 230, w, "Rune size", 0.05, 0.8, 0.01, "%.2f m",
        function() return Ring().size end, function(v) Ring().size = v end)
    Slider(lay, 0, 274, w, "Number of slots", R.MIN_SLOTS, R.MAX_SLOTS, 1, "%d",
        function() return Ring().count end, function(v)
            Ring().count = v
            if R.selSlot > v then R.selSlot = v end
        end)
    TipOn(Check(lay, w - 86, 318, 86, "Glow", function() return Ring().glow == true end,
        function(v) Ring().glow = v end),
        "A soft glow behind each rune of this ring (brighter while lit).\n"
        .. "Costs a third more sprites. Not on effect rings.")
    DepthTip(Check(lay, 0, 318, w - 92, "Walls and character cover runes", function() return Ring().depth end,
        function(v) Ring().depth = v end),
        "Each rune is a square to the game: runes of this ring can cut\nsquare holes into each other (the nearer ones are drawn last).")
    local contentOpts = { { "", "Slots (chosen runes)" } }
    for _, k in ipairs(R.EFFECT_KINDS) do contentOpts[#contentOpts + 1] = k end
    Cycle(lay, 0, 350, w, "Content", contentOpts, function() return Ring().auto or "" end,
        function(v) Ring().auto = (v ~= "") and v or nil end)

    Cycle(bars, 0, 0, w, "Show", { { "always", "Always" }, { "bars", "Per bar" } },
        function() return Ring().barMode or "always" end, function(v) Ring().barMode = v end)
    local perBar = SubPanel(bars, 0, 40, w, 200)
    Slider(perBar, 0, 0, w, "When front bar is active", 0, 100, 5, "%d %%",
        function() return Ring().frontAlpha or 100 end, function(v) Ring().frontAlpha = v end)
    Slider(perBar, 0, 44, w, "When back bar is active", 0, 100, 5, "%d %%",
        function() return Ring().backAlpha or 100 end, function(v) Ring().backAlpha = v end)
    Label(perBar, "Opacity of this ring for each bar.\n0 % hides it, 100 % shows it fully.", 0, 94, w, 40, SMALL, nil, DIM)
    OnRefresh(function() perBar:SetHidden((Ring().barMode or "always") ~= "bars") end)


    Cycle(mot, 0, 0, w, "Ring plane", { { "horizontal", "Horizontal" }, { "vertical", "Vertical" } },
        function() return Ring().plane or "horizontal" end, function(v) Ring().plane = v end)
    Slider(mot, 0, 34, w, "Tilt forward / back", -60, 60, 1, "%d deg",
        function() return Ring().tiltF or 0 end, function(v) Ring().tiltF = v end)
    Slider(mot, 0, 78, w, "Tilt sideways", -60, 60, 1, "%d deg",
        function() return Ring().tiltS or 0 end, function(v) Ring().tiltS = v end)
    Check(mot, 0, 124, w, "Runes tilt with the ring", function() return Ring().runesTilt end,
        function(v) Ring().runesTilt = v end)
    Slider(mot, 0, 158, w, "Spin", -180, 180, 5, "%d deg/s",
        function() return Ring().spin or 0 end, function(v) Ring().spin = v end)
    Cycle(mot, 0, 202, w, "Spin when", { { "always", "Always" }, { "combat", "Only in combat" } },
        function() return Ring().spinWhen or "always" end, function(v) Ring().spinWhen = v end)
    Slider(mot, 0, 236, w, "Spin boost on alert", 1, 5, 0.5, "x %.1f",
        function() return Ring().spinBoost or 1 end, function(v) Ring().spinBoost = v end)
    TipOn(Check(mot, 0, 278, w - 150, "Return home when it stops", function() return Ring().spinHome ~= false end,
        function(v) Ring().spinHome = v end),
        "When the spin stops (spin 0, or out of combat with \"Only in combat\"),\n"
        .. "the runes glide back so slot 1 is in front again.")
    Button(mot, "Reset position", w - 140, 278, 140, 26, function()
        if R.ResetRingSpin then R.ResetRingSpin(Ring()) end
    end)
    Label(mot, "Vertical: stands like a wheel, the gap faces the ground,\ntilts are not used. Negative spin turns the other way.\nThe boost applies while any alert rune is lit.",
        0, 312, w, 66, SMALL, nil, DIM)
end

local function BuildDiagram(p)
    local cx, cy, rad = 556, 370, 190
    diag.cx, diag.cy, diag.rad = cx, cy, rad
    local ring = Icon(p, cx - rad / 0.94, cy - rad / 0.94, 2 * rad / 0.94, TEX .. "guide.dds")
    ring:SetColor(1, 1, 1, 0.35)
    diag.top = Label(p, "", cx - 150, cy - rad - 62, 300, 24, FONT, TEXT_ALIGN_CENTER, ACC)
    diag.bottom = Label(p, "", cx - 150, cy + rad + 36, 300, 24, FONT, TEXT_ALIGN_CENTER, ACC)
    diag.hint = Label(p, "", cx - 120, cy - 30, 240, 60, SMALL, TEXT_ALIGN_CENTER, DIM)

    for si = 1, R.MAX_SLOTS do
        local s = {}
        s.base = Icon(p, 0, 0, 52, TEX .. "slot.dds")
        s.base:SetMouseEnabled(true)
        s.glow = Icon(p, 0, 0, 86, TEX .. "glow.dds")
        s.glow:SetBlendMode(TEX_BLEND_MODE_ADD)
        s.icon = Icon(p, 0, 0, 44, TEX .. "bg_sq_frame.dds")
        s.sym = Icon(p, 0, 0, 47, TEX .. "sym_z1.dds")
        s.num = Label(p, tostring(si), 0, 0, 24, 16, SMALL, TEXT_ALIGN_CENTER, DIM)
        s.base:SetHandler("OnMouseUp", function(_, button, upInside)
            if not upInside then return end
            R.selSlot = si
            if button == MOUSE_BUTTON_INDEX_RIGHT then Ring().slots[si] = nil end
            Changed()
        end)
        slotUI[si] = s
    end

    OnRefresh(function()
        local rg = Ring()
        local cam = rg.follow == "camera"
        local vert = rg.plane == "vertical"
        if vert then
            diag.top:SetText("TOP")
            diag.bottom:SetText("GROUND  (the gap side)")
            diag.hint:SetText("Vertical ring: stands like a wheel.\nDim slots are in the faded gap.")
        else
            diag.top:SetText(cam and "AWAY FROM CAMERA" or "FRONT  (where the character faces)")
            diag.bottom:SetText(cam and "TOWARD CAMERA" or "BEHIND THE BACK")
            diag.hint:SetText(cam and "Dim slots are in the faded gap." or "The gap is always on the side\naway from the camera.")
        end
        local halfGap = math.rad(Clamp(rg.gap, 0, 170) / 2)
        for si = 1, R.MAX_SLOTS do
            local s = slotUI[si]
            local used = si <= rg.count
            for _, c in pairs({ s.base, s.glow, s.icon, s.sym, s.num }) do c:SetHidden(not used) end
            if used then
                local ang = (si - 1) / rg.count * 2 * math.pi
                local x, y = cx + math.sin(ang) * rad, cy - math.cos(ang) * rad
                local function place(c, size) c:ClearAnchors(); c:SetAnchor(CENTER, p, TOPLEFT, x, y); c:SetDimensions(size, size) end
                place(s.base, 52); place(s.glow, 86); place(s.icon, 44); place(s.sym, math.floor(44 * R.SYMBOL_SCALE + 0.5))
                s.num:ClearAnchors(); s.num:SetAnchor(CENTER, p, TOPLEFT, x + math.sin(ang) * 40, y - math.cos(ang) * 40)
                local fade = 1
                if cam or vert then
                    local phi = ang > math.pi and 2 * math.pi - ang or ang
                    if vert then phi = math.pi - phi end          -- measured from the bottom
                    if halfGap <= 0 then fade = 1
                    elseif phi <= halfGap then fade = 0
                    elseif phi < math.pi / 2 then fade = (phi - halfGap) / (math.pi / 2 - halfGap) end
                end
                local a = 0.3 + 0.7 * fade
                local slots, ghosts = R.EffectiveSlots(rg)
                local rune = slots[si]
                if ghosts[si] then a = a * 0.4 end
                local sel = si == R.selSlot
                s.base:SetColor(sel and ACC[1] or 1, sel and ACC[2] or 1, sel and ACC[3] or 1, sel and 1 or 0.45)
                if rune then
                    local d = R.TYPE_DEFAULT[rune.type]
                    -- the symbol alone: a flask with a symbol, or an effect (effect rings)
                    local symOnly = (R.FLASK[rune.type] and rune.symbol) or not d
                    if d then s.icon:SetTexture(TEX .. (R.FLASK[rune.type] and "flask" or ("bg_" .. d.bg)) .. ".dds") end
                    s.icon:SetColor(rune.color[1], rune.color[2], rune.color[3], a)
                    s.icon:SetHidden(symOnly and true or false)
                    if rune.symbol then
                        s.sym:SetTexture(TEX .. "sym_" .. rune.symbol .. ".dds")
                        s.sym:SetColor(rune.color[1], rune.color[2], rune.color[3], a)
                        s.sym:SetHidden(false)
                    else
                        s.sym:SetHidden(true)
                    end
                    s.glow:SetColor(rune.color[1], rune.color[2], rune.color[3], (sel and 0.8 or 0.35) * a)
                    s.glow:SetHidden(false)
                else
                    s.icon:SetHidden(true)
                    s.sym:SetHidden(true)
                    s.glow:SetHidden(true)
                end
            end
        end
    end)
end

local function SkillButtons(p, x, y)
    local btns = {}
    for bi, cat in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for k = 0, 5 do
            local slot = 3 + k
            local bx, by = x + k * 46, y + (bi - 1) * 46
            local frame = Box(p, bx, by, 42, 42, 0.8, 0.4)
            frame:SetMouseEnabled(true)
            local ic = Icon(frame, 1, 1, 40)
            frame:SetHandler("OnMouseUp", function(_, _, upInside)
                if not upInside then return end
                local ok, id = pcall(GetSlotBoundId, slot, cat)
                if ok and id and id > 0 then
                    local rune = RuneW()
                    rune.abilityId = id
                    rune.abilityName = GetAbilityName(id)
                    rune.match = ""
                    rune.icon = nil
                    if rune.trigger == "hit" then rune.procId = id end
                    Changed()
                end
            end)
            btns[#btns + 1] = { frame = frame, icon = ic, slot = slot, cat = cat }
        end
    end
    OnRefresh(function()
        local rune = Rune()
        for _, b in ipairs(btns) do
            local okT, tex = pcall(GetSlotTexture, b.slot, b.cat)
            local okI, id = pcall(GetSlotBoundId, b.slot, b.cat)
            local has = okT and tex and tex ~= ""
            b.icon:SetHidden(not has)
            if has then b.icon:SetTexture(tex) end
            local sel = rune and okI and id and id == rune.abilityId
            b.frame:SetEdgeColor(sel and ACC[1] or 0.4, sel and ACC[2] or 0.4, sel and ACC[3] or 0.36, 1)
        end
    end)
end

local function BuildSlotRight(p)
    local x, w = 790, 294
    local title = Label(p, "", x, 56, w, 26, HEAD, nil, ACC)
    OnRefresh(function() title:SetText(string.format("SLOT %d", R.selSlot)) end)

    local typeOpts = { { "", "- empty -" } }
    for _, t in ipairs(R.TYPES) do typeOpts[#typeOpts + 1] = { t, R.TYPE_LABEL[t] } end
    Cycle(p, x, 86, w - 44, "Rune type", typeOpts,
        function() local r = Rune() return r and r.type or "" end,
        function(v) Ring().slots[R.selSlot] = (v ~= "") and R.NewRune(v) or nil end)

    -- everything below needs a rune
    local body = SubPanel(p, x, 118, w, 680)
    panels.body = body
    local symRow = SubPanel(body, 0, 0, w, 30)
    panels.symRow = symRow
    local symOpts = {}
    for _, e in ipairs(R.SYMBOLS) do symOpts[#symOpts + 1] = { e[1], e[2] } end   -- the preview shows the shape
    local flaskOpts = { { "flask", "Flask" } }
    for _, o in ipairs(symOpts) do flaskOpts[#flaskOpts + 1] = o end
    Cycle(symRow, 0, 0, w - 44, "Symbol", function()
            local r = Rune()
            return (r and R.FLASK[r.type]) and flaskOpts or symOpts
        end,
        function() local r = Rune() if r and R.FLASK[r.type] then return r.symbol or "flask" end return r and r.symbol end,
        function(v) RuneW().symbol = (v ~= "flask") and v or nil end)
    -- type preview (background or flask) next to "Rune type"; symbol preview alone next to "Symbol"
    local previewBg = Icon(p, x + w - 37, 82, 34, TEX .. "bg_sq_frame.dds")
    local preview = Icon(body, w - 37, -6, 38, TEX .. "sym_z1.dds")

    local lookP = SubPanel(body, 0, 32, w, 80)
    panels.look = lookP
    Label(lookP, "Color", 0, 0, 120, 26)
    local swatchBox = Box(lookP, 120, 0, 60, 26, 1, 0.6)
    swatchBox:SetMouseEnabled(true)
    local swatch = WM:CreateControl(Name("S"), swatchBox, CT_BACKDROP)
    swatch:SetAnchor(TOPLEFT, swatchBox, TOPLEFT, 3, 3)
    swatch:SetDimensions(54, 20)
    swatch:SetEdgeColor(0, 0, 0, 0)
    swatch:SetDrawLevel(2)
    swatchBox:SetHandler("OnMouseUp", function(_, _, upInside)
        if not upInside then return end
        local rune = Rune()
        if not rune then return end
        ShowColorPicker(rune.color, function(r, g, b)
            rune.color[1], rune.color[2], rune.color[3] = r, g, b
            R.RefreshSetup()
        end)
    end)
    Button(lookP, "Default", 190, 0, 104, 26, function()
        local rune = Rune()
        if not rune then return end
        local d = R.TYPE_DEFAULT[rune.type]
        rune.color = R.Copy(d.color)
        rune.symbol = d.symbol
        rune.aActive, rune.aInactive = 100, 10
        if R.RESOURCE[rune.type] then
            rune.lit, rune.blink = R.RESOURCE_DEFAULT[rune.type][1], R.RESOURCE_DEFAULT[rune.type][2]
        end
        Changed()
    end)
    -- palette (shared by all characters): click = use, right click = store the rune's color
    Label(lookP, "Palette", 0, 34, 70, 26, SMALL, nil, DIM)
    local pal = {}
    for i = 1, R.PALETTE_SIZE do
        local bx = 70 + (i - 1) * 22.4
        local frame = Box(lookP, bx, 36, 20, 22, 1, 0.5)
        frame:SetMouseEnabled(true)
        local fill = WM:CreateControl(Name("P"), frame, CT_BACKDROP)
        fill:SetAnchor(TOPLEFT, frame, TOPLEFT, 2, 2)
        fill:SetDimensions(16, 18)
        fill:SetEdgeColor(0, 0, 0, 0)
        fill:SetDrawLevel(2)
        frame:SetHandler("OnMouseDown", function() end)
        frame:SetHandler("OnMouseUp", function(_, button, upInside)
            if not upInside then return end
            local rune = Rune()
            local palette = R.Palette()
            if not rune then return end
            if button == MOUSE_BUTTON_INDEX_RIGHT then
                palette[i] = R.Copy(rune.color)
            else
                rune.color = R.Copy(palette[i])
            end
            Changed()
        end)
        pal[i] = fill
    end
    OnRefresh(function()
        local palette = R.Palette()
        for i, fill in ipairs(pal) do
            local c = palette[i]
            fill:SetCenterColor(c[1], c[2], c[3], 1)
        end
    end)
    Label(lookP, "click = use, right click = store this rune's color", 0, 60, w, 16, SMALL, nil, DIM)
    local blockLook = Label(body, "Looks like your stamina rune, or your magicka rune\nwhen blocking costs magicka (frost staff with\nTri Focus, Stormweaver's Cavort), and blinks with it.",
        0, 0, w, 100, SMALL, nil, ACC)
    panels.blockLook = blockLook

    Slider(body, 0, 114, w, "Opacity when active", 0, 100, 5, "%d %%",
        function() local r = Rune() return r and r.aActive or 100 end, function(v) RuneW().aActive = v end)
    panels.inactive = Slider(body, 0, 158, w, "Opacity when inactive", 0, 100, 5, "%d %%",
        function() local r = Rune() return r and r.aInactive or 10 end, function(v) RuneW().aInactive = v end)
    panels.bgAlpha = Slider(body, 0, 202, w, "Background opacity", 0, 100, 5, "%d %%",
        function() local r = Rune() return r and r.aBg or 50 end, function(v) RuneW().aBg = v end)
    Check(body, 0, 248, w, "Mirror across the ring", function() local r = Rune() return r and r.mirror end,
        function(v) RuneW().mirror = v end)

    OnRefresh(function()
        local rune = Rune()
        if not rune then return end
        swatch:SetCenterColor(rune.color[1], rune.color[2], rune.color[3], 1)
        local flask = R.FLASK[rune.type]
        previewBg:SetTexture(TEX .. (flask and "flask" or ("bg_" .. R.TYPE_DEFAULT[rune.type].bg)) .. ".dds")
        previewBg:SetColor(rune.color[1], rune.color[2], rune.color[3], 1)
        previewBg:SetHidden(false)
        preview:SetHidden(not rune.symbol)
        if rune.symbol then preview:SetTexture(TEX .. "sym_" .. rune.symbol .. ".dds") end
        preview:SetColor(rune.color[1], rune.color[2], rune.color[3], 1)
    end)

    -- resource
    local res = SubPanel(body, 0, 284, w, 200)
    panels.resource = res
    Slider(res, 0, 0, w, "Light up at or below", 1, 100, 1, "%d %%",
        function() local r = Rune() return r and r.lit or 30 end, function(v) RuneW().lit = v end)
    Slider(res, 0, 46, w, "Blink at or below", 0, 100, 1, "%d %%",
        function() local r = Rune() return r and r.blink or 10 end, function(v) RuneW().blink = v end)
    Label(res, "0 % = never blink.", 0, 92, w, 22, SMALL, nil, DIM)

    -- ultimate / potion / quickslot
    local simple = SubPanel(body, 0, 284, w, 200)
    panels.simple = simple
    local simpleText = Label(simple, "", 0, 0, w, 60, SMALL, nil, DIM)
    local ultBox = SubPanel(simple, 0, 64, w, 40)
    Cycle(ultBox, 0, 0, w, "Source", R.ULT_SOURCES,
        function() local r = Rune() return r and r.src or "active" end, function(v) RuneW().src = v end)
    local lowBox = SubPanel(simple, 0, 64, w, 140)
    Slider(lowBox, 0, 0, w, "Red outline at or below", 0, 100, 1, "%d",
        function() local r = Rune() return r and r.low or R.POTION_LOW end, function(v) RuneW().low = v end)
    Label(lowBox, "0 = never.", 0, 46, w, 22, SMALL, nil, DIM)
    local fillBox = SubPanel(lowBox, 0, 72, w, 50)
    Slider(fillBox, 0, 0, w, "Opacity of the filling", 0, 100, 5, "%d %%",
        function() local r = Rune() return r and r.aFill or 80 end, function(v) RuneW().aFill = v end)
    OnRefresh(function()
        local r = Rune()
        local k = r and r.type
        ultBox:SetHidden(k ~= "ultimate")
        lowBox:SetHidden(not (k == "potion" or k == "quickslot"))
        fillBox:SetHidden(k ~= "potion")
        if k == "ultimate" then
            simpleText:SetText("Lights up when the ultimate can be used.\nAs a werewolf: fills with your ultimate, lit for\nRampage, blinks when the ultimate is about to run out.")
        elseif k == "potion" then
            simpleText:SetText("Lights up when the potion in your quickslot\nis ready to drink; fills up while it cools down.")
        elseif k == "quickslot" then
            simpleText:SetText("The item in your quickslot, its own icon on\nthe background. Lights up when it is ready.")
        end
    end)

    -- proc / dot
    local proc = SubPanel(body, 0, 284, w, 460)
    panels.proc = proc
    local procInfo = Label(proc, "", 0, 0, w, 34, SMALL, nil, ACC)
    Label(proc, "Click a skill (front bar, back bar):", 0, 34, w, 22, SMALL, nil, DIM)
    SkillButtons(proc, 0, 58)
    local chosenIcon = Icon(proc, 0, 156, 32)
    local chosen = Label(proc, "", 40, 156, w - 40, 32, FONT, nil, ACC)
    local matchLabel = Label(proc, "Name override (buff / effect name or id):", 0, 196, w, 22, SMALL, nil, DIM)
    local matchEdit = Edit(proc, 0, 220, w, function(text)
        local r = RuneW()
        if r.type == "proc" and r.trigger == "hit" then
            local id = tonumber(text or "")
            r.procId = id
            if id then r.abilityName = GetAbilityName(id); r.icon = GetAbilityIcon(id) end
        else
            r.match = text or ""
        end
        Changed()
    end)
    Label(proc, "Press Enter to save. Leave empty to use the skill name.", 0, 248, w, 22, SMALL, nil, DIM)
    -- 3.20: proc rune: buff or your own hit (set procs), how long, blinking, catching
    local procSet = SubPanel(proc, 0, 280, w, 150)
    Cycle(procSet, 0, 0, w, "Trigger", R.PROC_TRIGGERS,
        function() local r = Rune() return r and r.trigger or "buff" end,
        function(v) RuneW().trigger = v end, 90)
    local half = math.floor(w / 2) - 6
    local durSlider = Slider(procSet, 0, 32, half, "Lit for", 1, 30, 0.5, "%.1f s",
        function() local r = Rune() return r and r.dur or R.PROC_DUR end, function(v) RuneW().dur = v end)
    Slider(procSet, half + 12, 32, half, "Blink", 0, 5, 0.5, "%.1f s",
        function() local r = Rune() return r and r.blinkLast or R.PROC_BLINK end, function(v) RuneW().blinkLast = v end)
    local catchBtn = Button(procSet, "Catch a proc", 0, 76, 130, 26, function()
        -- a second click stops it (it used to start over and throw away what was caught)
        if R.Catching and R.Catching() then
            if R.StopCatch then R.StopCatch() end
        elseif R.StartCatch then R.StartCatch() end
        R.RefreshSetup()
    end)
    TipOn(catchBtn, string.format("For %d s, every new buff on you and every new hit of yours\n"
        .. "(not your slotted skills or light / heavy attacks) is listed here.\n"
        .. "Fight a target dummy until your set procs, then click its icon.\n"
        .. "Click again to stop early.", R.CATCH_SECS))
    local catchText = Label(procSet, "", 138, 76, w - 138, 26, SMALL, nil, DIM)
    local caught = {}
    for i = 1, 7 do
        local frame = Box(procSet, (i - 1) * 42, 108, 38, 38, 0.8, 0.4)
        frame:SetMouseEnabled(true)
        local ic = Icon(frame, 1, 1, 36)
        local entry
        frame:SetHandler("OnMouseUp", function(_, _, upInside)
            if not (upInside and entry) then return end
            local r = RuneW()
            r.abilityName, r.icon = entry.name, entry.icon
            if entry.kind == "buff" then
                r.trigger, r.match, r.abilityId, r.procId = "buff", tostring(entry.id), nil, nil
            else
                r.trigger, r.procId, r.abilityId, r.match = "hit", entry.id, nil, ""
            end
            Changed()
        end)
        frame:SetHandler("OnMouseEnter", function()
            if not entry then return end
            pcall(function()
                InitializeTooltip(InformationTooltip, frame, BOTTOM, 0, -6)
                SetTooltipText(InformationTooltip, string.format("%s\n%s, id %d\nClick: use it for this rune.",
                    entry.name, entry.kind == "buff" and "Buff on you" or "Your hit", entry.id))
            end)
        end)
        frame:SetHandler("OnMouseExit", function() pcall(function() ClearTooltip(InformationTooltip) end) end)
        caught[i] = { frame = frame, icon = ic, set = function(e) entry = e end }
    end
    local cdBox = SubPanel(proc, 0, 284, w, 90)
    Slider(cdBox, 0, 0, w, "Cooldown", 0, 60, 0.5, "%.1f s",
        function() local r = Rune() return r and r.cd or 0 end, function(v) RuneW().cd = v end)
    Label(cdBox, "0 = use the game's cooldown. Otherwise: seconds\nfrom the moment you use the skill.", 0, 44, w, 40, SMALL, nil, DIM)
    OnRefresh(function()
        local r = Rune()
        if not r or not R.SKILL_RUNE[r.type] then return end
        if r.type == "dot" then
            procInfo:SetText("Lights up when the DoT is NOT running - time to recast.")
        elseif r.type == "cooldown" then
            procInfo:SetText("Lights up when the skill is off cooldown.")
        end
        cdBox:SetHidden(r.type ~= "cooldown")
        local isProc = r.type == "proc"
        local hit = isProc and r.trigger == "hit"
        procSet:SetHidden(not isProc)
        local icon = r.icon or (r.abilityId and GetAbilityIcon(r.abilityId))
        chosenIcon:SetHidden(not icon or icon == "")
        if icon and icon ~= "" then chosenIcon:SetTexture(icon) end
        local name = (r.abilityName and r.abilityName ~= "") and r.abilityName or nil
        if hit then
            chosen:SetText(r.procId and string.format("%s (%d)", name or "?", r.procId) or "no hit chosen")
            matchLabel:SetText("Ability id of your hit (or click a skill / caught icon):")
            matchEdit:SetText(r.procId and tostring(r.procId) or "")
        else
            chosen:SetText(name or "no skill chosen")
            matchLabel:SetText("Name override (buff / effect name or id):")
            matchEdit:SetText(r.match or "")
        end
        if isProc then
            procInfo:SetText(hit and "Lights up for a while after your hit (set proc)."
                or "Lights up while the proc (buff) is on you.")
            ShowSlider(durSlider, hit)
            local list = R.CatchList and R.CatchList() or {}
            local catching = R.Catching and R.Catching()
            catchBtn.label:SetText(catching and "Stop catching" or "Catch a proc")
            catchText:SetText(catching and string.format("catching... %d found", #list)
                or (#list > 0 and "click an icon to use it" or "nothing caught yet"))
            for i, cb in ipairs(caught) do
                local e = list[i]
                cb.set(e)
                cb.frame:SetHidden(not e)
                if e then cb.icon:SetTexture((e.icon and e.icon ~= "") and e.icon or "/esoui/art/icons/icon_missing.dds") end
                local sel = e and ((e.kind == "hit" and hit and r.procId == e.id)
                    or (e.kind == "buff" and not hit and r.match == tostring(e.id)))
                cb.frame:SetEdgeColor(sel and ACC[1] or 0.4, sel and ACC[2] or 0.4, sel and ACC[3] or 0.36, 1)
            end
        end
    end)

    -- 3.20: block
    local blk = SubPanel(body, 0, 284, w, 270)
    panels.block = blk
    Label(blk, "Shown only while you block (and during Shield Wall).\nA blocked hit shakes it and throws sparks.", 0, 0, w, 40, SMALL, nil, ACC)
    Slider(blk, 0, 44, w, "Fade in", 0, 1, 0.05, "%.2f s",
        function() local r = Rune() return r and r.fadeIn or R.BLOCK_DEFAULT.fadeIn end, function(v) RuneW().fadeIn = v end)
    Slider(blk, 0, 88, w, "Fade out", 0, 1, 0.05, "%.2f s",
        function() local r = Rune() return r and r.fadeOut or R.BLOCK_DEFAULT.fadeOut end, function(v) RuneW().fadeOut = v end)
    Slider(blk, 0, 132, w, "Sparks per blocked hit", 0, 20, 1, "%d",
        function() local r = Rune() return r and r.sparks or R.BLOCK_DEFAULT.sparks end, function(v) RuneW().sparks = v end)
    Slider(blk, 0, 176, w, "Spark size", 50, 200, 10, "%d %%",
        function() local r = Rune() return r and r.sparkSize or R.BLOCK_DEFAULT.sparkSize end, function(v) RuneW().sparkSize = v end)
    Slider(blk, 0, 220, w, "Shake", 0, 200, 10, "%d %%",
        function() local r = Rune() return r and r.shake or R.BLOCK_DEFAULT.shake end, function(v) RuneW().shake = v end)

    -- alert
    local al = SubPanel(body, 0, 284, w, 460)
    panels.alert = al
    Slider(al, 0, 0, w, "Stays lit for", 1, 30, 1, "%d s",
        function() local r = Rune() return r and r.secs or 5 end, function(v) RuneW().secs = v end)
    Label(al, "Enemy abilities (mouse wheel scrolls):", 0, 44, w, 22, SMALL, nil, DIM)
    local listBox = Box(al, 0, 68, w, ALERT_ROWS * 26 + 8, 0.6, 0.35)
    listBox:SetMouseEnabled(true)
    listBox:SetHandler("OnMouseWheel", function(_, delta)
        alertScroll = alertScroll - (delta > 0 and 1 or -1)
        R.RefreshSetup()
    end)
    for i = 1, ALERT_ROWS do
        local row = {}
        local y = 4 + (i - 1) * 26
        row.check = Button(listBox, "", 4, y, w - 44, 24, function()
            local e = (RuneW().list or {})[alertScroll + i]
            if e then e.on = not e.on; Changed() end
        end)
        row.check.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        row.check.label:SetAnchor(TOPLEFT, row.check, TOPLEFT, 8, 0)
        row.del = Button(listBox, "x", w - 36, y, 30, 24, function()
            local list = RuneW().list
            if not list then return end
            if list[alertScroll + i] then table.remove(list, alertScroll + i); Changed() end
        end)
        alertRows[i] = row
    end
    local addEdit = Edit(al, 0, 68 + ALERT_ROWS * 26 + 16, w - 70, function() end)
    Button(al, "Add", w - 64, 68 + ALERT_ROWS * 26 + 16, 64, 26, function()
        local text = addEdit:GetText()
        if text and text:match("%S") then
            table.insert(RuneW().list, { name = text:match("^%s*(.-)%s*$"), on = true })
            addEdit:SetText("")
            alertScroll = math.max(0, #RuneW().list - ALERT_ROWS)
            Changed()
        end
    end)
    Label(al, "Name (part of it is enough) or ability id.", 0, 68 + ALERT_ROWS * 26 + 46, w, 22, SMALL, nil, DIM)
    OnRefresh(function()
        local r = Rune()
        if not r or r.type ~= "alert" then return end
        alertScroll = Clamp(alertScroll, 0, math.max(0, #r.list - ALERT_ROWS))
        for i, row in ipairs(alertRows) do
            local e = r.list[alertScroll + i]
            row.check:SetHidden(not e)
            row.del:SetHidden(not e)
            if e then row.check.label:SetText((e.on and "[x]  " or "[  ]  ") .. e.name) end
        end
    end)

    -- food / drink
    local food = SubPanel(body, 0, 284, w, 320)
    panels.food = food
    Label(food, "Lights up when no food or drink buff is active.", 0, 0, w, 24, SMALL, nil, ACC)
    Label(food, "Buff name (optional, if your food is not found):", 0, 30, w, 22, SMALL, nil, DIM)
    local foodEdit = Edit(food, 0, 54, w, function(text) RuneW().match = text or ""; Changed() end)
    Label(food, "Press Enter to save. /runes buffs lists your buffs\nand marks the ones counted as food.", 0, 84, w, 40, SMALL, nil, DIM)
    Slider(food, 0, 130, w, "Also after entering a zone", 0, 120, 5, "%d s",
        function() local r = Rune() return r and r.zoneSecs or R.FOOD_ZONE_SECS end, function(v) RuneW().zoneSecs = v end)
    Label(food, "It lights up only in combat and this long after\nentering a zone. 0 = only in combat.", 0, 174, w, 40, SMALL, nil, DIM)
    Slider(food, 0, 218, w, "Red outline at or below", 0, 50, 1, "%d",
        function() local r = Rune() return r and r.low or R.FOOD_LOW end, function(v) RuneW().low = v end)
    local lastFood = Label(food, "", 0, 264, w, 40, SMALL, nil, DIM)
    OnRefresh(function()
        local r = Rune()
        if r and r.type == "food" then
            foodEdit:SetText(r.match or "")
            local link = R.P and R.P.lastFood
            if link and link ~= "" then
                local n = R.FoodCount and R.FoodCount()
                local name = (GetItemLinkName and GetItemLinkName(link)) or "?"
                if zo_strformat then name = zo_strformat("<<1>>", name) end
                lastFood:SetText(string.format("Last food: %s, %s in your bag.", name, n and tostring(n) or "?"))
            else
                lastFood:SetText("Last food: not known yet - eat something.")
            end
        end
    end)

    -- crowd control
    local cc = SubPanel(body, 0, 284, w, 460)
    panels.cc = cc
    Label(cc, "Blinks while the effect is on you,\nthen glows during the immunity.", 0, 0, w, 40, SMALL, nil, ACC)
    local ccRows = {}
    for i, k in ipairs(R.CC_KINDS) do
        local key = k[1]
        local note = k[4] > 0 and string.format("lit %d s", k[4]) or (k[3] > 0 and string.format("+%d s immunity", k[3]) or "")
        local row = Button(cc, "", 0, 46 + (i - 1) * 28, w, 26, function()
            local r = RuneW()
            r.kinds = r.kinds or {}
            r.kinds[key] = not r.kinds[key]
            Changed()
        end)
        row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        row.label:SetAnchor(TOPLEFT, row, TOPLEFT, 8, 0)
        local right = Label(row, note, w - 128, 0, 120, 26, SMALL, TEXT_ALIGN_RIGHT, DIM)
        ccRows[#ccRows + 1] = { row = row, key = key, text = k[2], right = right }
    end
    OnRefresh(function()
        local r = Rune()
        if not r or r.type ~= "cc" then return end
        for _, e in ipairs(ccRows) do
            local on = r.kinds and r.kinds[e.key]
            e.row.label:SetText((on and "[x]  " or "[  ]  ") .. e.text)
        end
    end)

    local emptyText = Label(p, "Empty slot. Choose a rune type above.\nRight click a slot in the ring to clear it.",
        x, 130, w, 60, SMALL, nil, DIM)

    OnRefresh(function()
        local r = Rune()
        local k = r and r.type
        body:SetHidden(not r)
        previewBg:SetHidden(not r)
        emptyText:SetHidden(r ~= nil)
        panels.resource:SetHidden(not (k and R.RESOURCE[k]))
        panels.simple:SetHidden(not (k == "ultimate" or k == "potion" or k == "quickslot"))
        panels.symRow:SetHidden(k == "quickslot" or k == "block")
        panels.look:SetHidden(k == "block")
        panels.blockLook:SetHidden(k ~= "block")
        ShowSlider(panels.inactive, k ~= "block")
        ShowSlider(panels.bgAlpha, k ~= "block")
        panels.block:SetHidden(k ~= "block")
        panels.proc:SetHidden(not (k and R.SKILL_RUNE[k]))
        panels.alert:SetHidden(k ~= "alert")
        panels.food:SetHidden(k ~= "food")
        panels.cc:SetHidden(k ~= "cc")
    end)
end

-- Character view while the setup is open: framed on the left like in the inventory
-- (drag to turn the character), or the normal game camera. Mouse wheel tries the game zoom.
local framed = false
local spinning = false
StopSpin = function()
    if spinning then
        spinning = false
        pcall(EndItemPreviewSpin)
    end
end
-- "shift camera": while the setup is open, the 3rd person horizontal camera offset is moved so
-- the character stands left of the window; the player's own value is put back when it closes
-- (and on the next login, if the game was closed with the setup open).
local function CamGet(id)
    if not id then return nil end
    local ok, v = pcall(GetSetting, SETTING_TYPE_CAMERA, id)
    if ok then return v end
end
local function CamSet(id, v)
    if id and v ~= nil then pcall(SetSetting, SETTING_TYPE_CAMERA, id, tostring(v)) end
end
ShiftCamera = function(on)
    local HO = CAMERA_SETTING_THIRD_PERSON_HORIZONTAL_OFFSET
    local HM = CAMERA_SETTING_THIRD_PERSON_HORIZONTAL_POSITION_MULTIPLIER
    if not HO or not R.P then return end
    if on then
        if not R.P.camRestore then R.P.camRestore = { ho = CamGet(HO), hm = CamGet(HM) } end
        CamSet(HO, R.P.camShift or 0.8)
        CamSet(HM, 1)
    elseif R.P.camRestore then
        CamSet(HO, R.P.camRestore.ho)
        CamSet(HM, R.P.camRestore.hm)
        R.P.camRestore = nil
    end
end
R.RestoreCamera = function() ShiftCamera(false) end

ApplyView = function()
    if not R.setupOpen then return end
    ApplyFraming()
    ShiftCamera((R.P.view or "shift") == "shift")
end

ApplyFraming = function()
    if not scene then return end
    local want = R.P.view == "frame"
    if want == framed then return end
    for _, f in ipairs({ FRAME_PLAYER_FRAGMENT, FRAME_TARGET_STANDARD_RIGHT_PANEL_FRAGMENT }) do
        if f then
            if want then scene:AddFragment(f) else scene:RemoveFragment(f) end
        end
    end
    framed = want
end

-- An effect ring's whitelist (right column): every effect of the ring's kind with its game icon
-- (once seen), a tick, the family's symbol (shared by a buff and its debuff counterpart) and a preview.
-- Effects seen on you without a duration (passives, sets) are greyed out: they are never shown.
local function BuildEffects(p)
    local w = 294
    local kindOf = { buffs = "buff", debuffs = "debuff", status = "status" }
    local function Kind() local r = Ring() return r and kindOf[r.auto or ""] end
    local title = Label(p, "", 0, 0, w, 26, HEAD, nil, ACC)
    OnRefresh(function()
        local k = Kind()
        title:SetText(k == "buff" and "BUFFS" or (k == "debuff" and "DEBUFFS" or "STATUS EFFECTS"))
    end)
    Label(p, "Colour", 0, 30, 120, 26)
    local swatch = Box(p, 120, 30, 60, 26, 1, 0.6)
    swatch:SetMouseEnabled(true)
    swatch:SetHandler("OnMouseUp", function(_, _, upInside)
        local k = Kind()
        if not (upInside and k) then return end
        local es = R.EffectSettings()
        ShowColorPicker(es.colors[k], function(r, g, b) es.colors[k] = { r, g, b }; Changed() end)
    end)
    OnRefresh(function()
        local k = Kind()
        local c = k and R.EffectSettings().colors[k] or { 1, 1, 1 }
        swatch:SetCenterColor(c[1], c[2], c[3], 1)
    end)

    -- the selected slot: pinned to one effect (always that place), or Auto (filled in order)
    local function PinOpts()
        local k = Kind()
        local o = { { "", "Auto (by order)" } }
        if k == "status" then
            for _, st in ipairs(R.STATUSES) do o[#o + 1] = { "status:" .. st.key, st.label } end
        elseif k then
            for _, f in ipairs(R.EFFECT_FAMILIES) do
                if f[k] then o[#o + 1] = { k .. ":" .. f.key, table.concat(f[k], " / ") } end
            end
        end
        return o
    end
    local pinLabel = Label(p, "", 0, 64, 60, 26)
    OnRefresh(function() pinLabel:SetText(string.format("Slot %d", R.selSlot)) end)
    Cycle(p, -60, 64, w + 60, "", PinOpts,
        function() local r = Ring() return r and r.pins and r.pins[R.selSlot] or "" end,
        function(v)
            local r = Ring()
            r.pins = r.pins or {}
            -- one effect in one slot only
            for si, key in pairs(r.pins) do if key == v then r.pins[si] = nil end end
            r.pins[R.selSlot] = (v ~= "") and v or nil
        end)

    local symOpts = { { false, "NONE" } }
    for _, e in ipairs(R.SYMBOLS) do symOpts[#symOpts + 1] = { e[1], e[2] } end
    local ROW = 28
    local lists = {}
    local function List(kind)
        local lp = SubPanel(p, 0, 100, w, 560)
        lists[kind] = lp
        local entries = {}
        if kind == "status" then
            for _, st in ipairs(R.STATUSES) do entries[#entries + 1] = { key = "status:" .. st.key, symKey = "status:" .. st.key, label = st.label } end
        else
            for _, f in ipairs(R.EFFECT_FAMILIES) do
                local names = f[kind]
                if names then
                    entries[#entries + 1] = { key = kind .. ":" .. f.key, symKey = f.key, label = table.concat(names, " / ") }
                end
            end
        end
        for i, e in ipairs(entries) do
            local y = (i - 1) * ROW
            local icon = Icon(lp, 0, y + 1, 24, nil)
            local chk = Check(lp, 28, y, 138, e.label,
                function() return R.EffectSettings().show[e.key] == true end,
                function(v) R.EffectSettings().show[e.key] = v end)
            Cycle(lp, 170 - 120, y, 120 + 92, "", symOpts,
                function() local v = R.EffectSymbol(e.symKey) return v or false end,
                function(v) R.EffectSettings().sym[e.symKey] = v end)
            local prev = Icon(lp, 268, y, 26, nil)
            OnRefresh(function()
                local es = R.EffectSettings()
                local ic = es.icons[e.key]
                icon:SetHidden(not ic)
                if ic then icon:SetTexture(ic) end
                local perm = es.perm[e.key]
                local on = es.show[e.key] == true
                chk.label:SetText((on and "[x]  " or "[  ]  ") .. e.label .. (perm and "  (passive)" or ""))
                local c = perm and DIM or TXT
                chk.label:SetColor(c[1], c[2], c[3], 1)
                local sym = R.EffectSymbol(e.symKey)
                prev:SetHidden(not sym)
                if sym then
                    prev:SetTexture(TEX .. "sym_" .. sym .. ".dds")
                    local col = es.colors[kind]
                    prev:SetColor(col[1], col[2], col[3], on and 1 or 0.35)
                end
            end)
        end
    end
    List("buff"); List("debuff"); List("status")
    OnRefresh(function()
        local k = Kind()
        for kind, lp in pairs(lists) do lp:SetHidden(kind ~= k) end
    end)

    Slider(p, 0, 666, w, "Blink the last", 0, 10, 0.5, "%.1f s",
        function() return R.EffectSettings().blinkLast end, function(v) R.EffectSettings().blinkLast = v end)
    Slider(p, 0, 710, w, "... of effects lasting at least", 0, 60, 1, "%d s",
        function() return R.EffectSettings().blinkMin end, function(v) R.EffectSettings().blinkMin = v end)
    Label(p, "Click a slot to pin an effect to it. The rest fill the free slots in this order. Diamond = major, circle = minor.",
        0, 750, w, 40, SMALL, nil, DIM)
end

local function BuildRight(p)
    local slotP = SubPanel(p, 0, 0, W, H)
    BuildSlotRight(slotP)
    local effP = SubPanel(p, 790, 56, 294, 792)
    BuildEffects(effP)
    OnRefresh(function()
        local r = Ring()
        local auto = r and r.auto ~= nil and r.auto ~= ""
        slotP:SetHidden(auto)
        effP:SetHidden(not auto)
    end)
end

-- a screen-wide layer under the setup window: drag turns the character, wheel zooms
local function BuildRotateLayer()
    local layer = WM:CreateTopLevelWindow("StrendantsRunesRotate")
    layer:SetAnchorFill(GuiRoot)
    layer:SetDrawLayer(DL_BACKGROUND)
    layer:SetDrawTier(DT_LOW)
    layer:SetDrawLevel(0)
    layer:SetMouseEnabled(true)
    layer:SetHidden(true)
    local function CanSpin()
        if not framed or not CanSpinPreviewCharacter then return false end
        local ok, can = pcall(CanSpinPreviewCharacter)
        return ok and can
    end
    layer:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and CanSpin() then
            spinning = pcall(BeginItemPreviewSpin)
        end
    end)
    layer:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then StopSpin() end
    end)
    layer:SetHandler("OnMouseEnter", function() layer.inside = true end)
    layer:SetHandler("OnMouseExit", function()
        layer.inside = false
        pcall(function() WM:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end)
    end)
    layer:SetHandler("OnUpdate", function()
        if not layer.inside then return end
        local want = (spinning or CanSpin()) and MOUSE_CURSOR_ROTATE or MOUSE_CURSOR_DO_NOT_CARE
        if want ~= layer.cursor then
            layer.cursor = want
            pcall(function() WM:SetMouseCursor(want) end)
        end
    end)
    layer:SetHandler("OnMouseWheel", function(_, delta)
        local fn = delta > 0 and CameraZoomIn or CameraZoomOut
        if fn then pcall(fn) end
    end)
    R.rotFragment = ZO_SimpleSceneFragment:New(layer)
end

local function Build()
    BuildRotateLayer()
    win = WM:CreateTopLevelWindow("StrendantsRunesSetup")
    win:SetDimensions(W, H)
    win:SetAnchor(RIGHT, GuiRoot, RIGHT, -20, 0)
    win:SetMouseEnabled(false)
    win:SetMovable(false)
    win:SetClampedToScreen(true)
    win:SetDrawLayer(DL_BACKGROUND)
    win:SetDrawTier(DT_LOW)          -- stay below the color picker and other dialogs
    win:SetDrawLevel(10)             -- above the rotate layer
    win:SetHidden(true)

    local bg = Box(win, 0, 0, W, H, 0.88, 0.55)
    bg:SetMouseEnabled(false)
    bg:SetDrawLevel(0)

    -- title bar = drag handle
    local bar = Box(win, 4, 4, W - 280, 44, 0.35, 0.2)
    bar:SetMouseEnabled(true)
    bar:SetHandler("OnMouseDown", function()
        local mx, my = GetUIMousePosition()
        bar.dx, bar.dy = mx - win:GetLeft(), my - win:GetTop()
        bar.drag = true
    end)
    bar:SetHandler("OnMouseUp", function() bar.drag = false end)
    bar:SetHandler("OnUpdate", function()
        if not bar.drag then return end
        local mx, my = GetUIMousePosition()
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mx - bar.dx, my - bar.dy)
    end)
    Label(win, "STRENDANT'S RUNES", 16, 10, 400, 34, "ZoFontWinH2", nil, ACC)
    local VIEWS = { { "shift", "View: shift camera" }, { "frame", "View: framed" }, { "off", "View: unchanged" } }
    local viewBtn
    viewBtn = Button(win, "", 330, 12, 270, 30, function(button)
        local cur = 1
        for i, v in ipairs(VIEWS) do if v[1] == (R.P.view or "shift") then cur = i end end
        local step = (button == MOUSE_BUTTON_INDEX_RIGHT) and -1 or 1
        R.P.view = VIEWS[(cur - 1 + step) % #VIEWS + 1][1]
        ApplyView()
        Changed()
    end)
    viewBtn:SetDrawLevel(2)
    OnRefresh(function()
        for _, v in ipairs(VIEWS) do if v[1] == (R.P.view or "shift") then viewBtn.label:SetText(v[2]) end end
    end)
    local hudBox = Check(win, W - 490, 12, 210, "HUD buttons", function() return R.P.hud.show end,
        function(v) R.P.hud.show = v; R.RefreshHud() end)
    hudBox:SetDrawLevel(2)
    Button(win, "X", W - 46, 10, 34, 30, function() R.CloseSetup() end)
    local compassBox = Check(win, W - 270, 12, 216, "Compass lights", function() return R.P.compass end, function(v) R.P.compass = v end)
    compassBox:SetDrawLevel(2)

    BuildLeft(win)
    BuildDiagram(win)
    Slider(win, 360, 624, 185, "Compass diameter", 1, 20, 0.5, "%.1f m",
        function() return R.P.compassDiameter or 7 end, function(v) R.P.compassDiameter = v end)
    Slider(win, 565, 624, 185, "Compass height", 0, 3, 0.05, "%.2f m",
        function() return R.P.compassHeight or 1 end, function(v) R.P.compassHeight = v end)
    Slider(win, 360, 680, 185, "Spark size", 0.25, 3, 0.05, "x %.2f",
        function() return R.P.sparkSize or 1 end, function(v) R.P.sparkSize = v end)
    -- which compass lights to show, each label in its light's colour
    local CK = { { "waypoint", "Waypoint", "waypoint" }, { "rally", "Rally", "rally" }, { "leader", "Leader", "leader" },
                 { "quest", "Quest", "quest" }, { "flags", "BG flags", "flag" } }
    for i, e in ipairs(CK) do
        local b = Button(win, e[2], 360 + (i - 1) * 79, 806, 75, 26, function()
            local show = R.P.compassShow or {}
            R.P.compassShow = show
            show[e[1]] = (show[e[1]] == false)
            Changed()
        end)
        OnRefresh(function()
            local on = not (R.P.compassShow and R.P.compassShow[e[1]] == false)
            local c = R.COMPASS_COLOR[e[3]]
            if on then b.label:SetColor(c[1], c[2], c[3], 1) else b.label:SetColor(DIM[1], DIM[2], DIM[3], 0.6) end
            b.label:SetText(on and e[2] or (e[2] .. " (off)"))
        end)
    end
    Cycle(win, 360, 730, 200, "Perf.", { { "quality", "Quality" }, { "balanced", "Balanced" }, { "light", "Light" } },
        function() return R.P.perf or "balanced" end, function(v) R.P.perf = v end, 44)
    local boldOpts = { { 0, "Never" } }
    for _, px in ipairs({ 24, 32, 40, 48, 60, 72, 90 }) do boldOpts[#boldOpts + 1] = { px, "< " .. px .. " px" } end
    TipOn(Cycle(win, 565, 730, 185, "Bold", boldOpts,
        function() return R.P.boldBelow or 60 end, function(v) R.P.boldBelow = v end, 44),
        "Runes smaller than this on screen switch to bold, simpler\n"
        .. "textures, and below 1.6x this to ones with thicker lines:\n"
        .. "thin lines break up and flicker when drawn small.\n"
        .. "/runes debug shows how big your runes are now.")
    Label(win, "Quality: every frame. Balanced: fades 30x/s. Light: 15x/s, no glow.",
        360, 757, 390, 18, SMALL, nil, DIM)
    DepthTip(Check(win, 360, 777, 200, "Walls hide compass lights", function() return R.P.compassDepth end,
        function(v) R.P.compassDepth = v end))
    TipOn(Check(win, 565, 777, 185, "Hide game compass", function() return R.P.hideGameCompass end,
        function(v) R.P.hideGameCompass = v; R.ApplyGameCompass() end),
        "Hides the game's compass bar at the top of the screen\n(the boss's health bar stays).")
    Slider(win, 565, 680, 185, "Camera shift (view)", -1, 1, 0.05, "%.2f",
        function() return R.P.camShift or 0.8 end, function(v) R.P.camShift = v; ApplyView() end)
    BuildRight(win)     -- slot editor, or the whitelist of an effect ring

    fragment = ZO_SimpleSceneFragment:New(win)
    -- own scene, like the game's menus: clicking the world does not close it, Esc or X does
    if ZO_Scene then
        scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
        scene:AddFragment(fragment)
        -- frame the character on the left of the window (like the inventory does)
        if R.rotFragment then scene:AddFragment(R.rotFragment) end
        ApplyFraming()
        -- keep the HUD buttons visible, so their sparks can play while the menu opens
        if R.hudFragment then scene:AddFragment(R.hudFragment) end
        if R.worldFragment then scene:AddFragment(R.worldFragment) end
        -- the cloak stays visible here, so runes placed on it can be tuned
        if StrendantsCloaks and StrendantsCloaks.worldFragment then scene:AddFragment(StrendantsCloaks.worldFragment) end
        if type(FRAGMENT_GROUP) == "table" and FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW then
            scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
        elseif MOUSE_UI_MODE_FRAGMENT then
            scene:AddFragment(MOUSE_UI_MODE_FRAGMENT)
        end
        scene:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_SHOWING then
                R.setupOpen = true
                R.RefreshSetup()
                ApplyView()
            elseif newState == SCENE_HIDDEN then
                R.setupOpen = false
                StopSpin()
                ShiftCamera(false)
            end
        end)
    else
        -- fallback: cursor mode of the HUD
        if fragment.SetConditional then fragment:SetConditional(function() return R.setupOpen end) end
        HUD_UI_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_HIDDEN and R.setupOpen then
                R.setupOpen = false
                fragment:Refresh()
            end
        end)
    end
end

function R.RefreshSetup()
    if not win or not R.P then return end
    R.selRing = Clamp(R.selRing or 1, 1, #R.P.rings)
    R.selSlot = Clamp(R.selSlot or 1, 1, Ring().count)
    for _, fn in ipairs(refreshers) do fn() end
end

function R.OpenSetup()
    if not win then Build() end
    R.setupOpen = true
    R.RefreshSetup()
    if scene then
        SCENE_MANAGER:Show(SCENE_NAME)
    elseif SCENE_MANAGER:IsShowing("hudui") then
        fragment:Refresh()
    else
        SCENE_MANAGER:Show("hudui")
    end
end

function R.CloseSetup()
    R.setupOpen = false
    if scene then
        SCENE_MANAGER:Hide(SCENE_NAME)
        return
    end
    if fragment then fragment:Refresh() end
    SCENE_MANAGER:Show("hud")
end

---------------------------------------------------------------------------
-- HUD buttons ("launchers"): a row per add-on - Strendant's Celestial Cloaks above, Runes, Strendant's
-- HUD below (API.AddLauncher). In a row a big button (click = its setup, hold = it charges up and
-- switches the add-on off / on, drag = move the whole group) and small ones for its presets.
-- Shown only while the cursor is out (Enter for the chat, or the cursor key), and in the setup.
---------------------------------------------------------------------------

local hud
local MAIN_SIZE, SMALL_SIZE, HUD_GAP = 64, 40, 6
local ROW = MAIN_SIZE + HUD_GAP
local HOLD_TIME = 0.6           -- seconds to hold a big button to switch its add-on off / on
local MAX_PRESET_BUTTONS = 8
local MAIN_LOOK = { bg = "ci_rays", symbol = "k4", color = { 0.95, 0.78, 0.35 } }

local function Tip(ctrl, text)
    pcall(function()
        InitializeTooltip(InformationTooltip, ctrl, BOTTOM, 0, -6)
        SetTooltipText(InformationTooltip, text)
    end)
end
local function NoTip() pcall(function() ClearTooltip(InformationTooltip) end) end

local function HudButton(size)
    local b = WM:CreateControl(Name("H"), hud.win, CT_CONTROL)
    b:SetDimensions(size, size)
    b:SetMouseEnabled(true)
    b.bg = WM:CreateControl(Name("HB"), b, CT_TEXTURE)
    b.bg:SetAnchor(CENTER, b, CENTER, 0, 0)
    b.bg:SetDimensions(size, size)
    b.sym = WM:CreateControl(Name("HS"), b, CT_TEXTURE)
    b.sym:SetAnchor(CENTER, b, CENTER, 0, 0)
    local ss = math.floor(size * R.SYMBOL_SCALE + 0.5)
    b.sym:SetDimensions(ss, ss)
    b.sym:SetDrawLevel(2)
    b.size = size
    return b
end

-- the texture level by the button's size on screen (thin / middle / bold, as the runes in the world)
local LOD_SUFFIX = { [0] = "", [1] = "", [2] = "_b" }     -- 3.20: the plain name is the 128 px texture (no thin full size any more)
local function ButtonSuffix(b)
    local limit = (R.P and R.P.boldBelow) or 60
    if limit <= 0 or not R.LodFor then return "" end
    local px = b.size * ((GetUIGlobalScale and GetUIGlobalScale()) or 1)
    return LOD_SUFFIX[R.LodFor(0, px, limit)] or ""
end

local function Look(b, look, alpha)
    local sfx = ButtonSuffix(b)
    b.bg:SetTexture(TEX .. "bg_" .. look.bg .. sfx .. ".dds")
    b.sym:SetTexture(TEX .. "sym_" .. look.symbol .. sfx .. ".dds")
    local c = look.color
    b.bg:SetColor(c[1], c[2], c[3], alpha * 0.6)
    b.sym:SetColor(c[1], c[2], c[3], alpha)
end

-- the add-ons' rows. A launcher: { id, order (Cloaks -1, Runes 0, HUD 1), name, look = { bg, symbol,
-- color }, Click(), Hold(), IsOff(), Presets() -> { { name, look }, ... } or nil, Active() -> index,
-- Choose(i) }
R.launchers = R.launchers or {}
local function Sorted()
    local out = {}
    for _, l in pairs(R.launchers) do out[#out + 1] = l end
    table.sort(out, function(a, b) return (a.order or 0) < (b.order or 0) end)
    return out
end
-- (the saved position is the Runes row's: rows above it go above it)
local function RowsAbove(list)
    local n = 0
    for _, l in ipairs(list) do if (l.order or 0) < 0 then n = n + 1 end end
    return n
end
local function SavePos()
    local list = Sorted()
    R.P.hud.x, R.P.hud.y = hud.win:GetLeft(), hud.win:GetTop() + RowsAbove(list) * ROW
end

local function Burst(row)
    local c = row.launcher.look.color
    for i = 1, 28 do
        local sp = hud.sparks[i]
        if not sp then
            sp = WM:CreateControl(Name("HP"), hud.win, CT_TEXTURE)
            sp:SetTexture(TEX .. "spark.dds")
            sp:SetBlendMode(TEX_BLEND_MODE_ADD)
            sp:SetDrawLevel(3)
            hud.sparks[i] = sp
        end
        local ang = math.random() * 2 * math.pi
        local speed = 90 + math.random() * 170
        sp.x, sp.y, sp.at = 0, 0, row.main
        sp.vx, sp.vy = math.cos(ang) * speed, math.sin(ang) * speed - 40
        sp.life, sp.max = 0, 0.45 + math.random() * 0.45
        sp.size = 6 + math.random() * 10
        sp:SetColor(c[1], c[2], c[3], 1)
        sp.live = true
        sp:SetHidden(false)
    end
end
local function UpdateSparks(dt)
    local drag = math.exp(-2.5 * dt)
    for _, sp in ipairs(hud.sparks) do
        if sp.live then
            sp.life = sp.life + dt
            if sp.life >= sp.max then
                sp.live = false
                sp:SetHidden(true)
            else
                sp.vx, sp.vy = sp.vx * drag, sp.vy * drag + 60 * dt
                sp.x, sp.y = sp.x + sp.vx * dt, sp.y + sp.vy * dt
                local k = 1 - sp.life / sp.max
                local size = sp.size * (0.4 + 0.6 * k)
                sp:ClearAnchors()
                sp:SetAnchor(CENTER, sp.at, CENTER, sp.x, sp.y)
                sp:SetDimensions(size, size)
                sp:SetAlpha(k ^ 1.5)
            end
        end
    end
end

local function MainAlpha(l) return (l.IsOff and l.IsOff()) and 0.35 or 1 end

-- a row's big button: click = setup, hold = off / on (charging glow, then sparks), drag = move
local function NewRow()
    local row = { small = {} }
    local main = HudButton(MAIN_SIZE)
    row.main = main
    local glow = WM:CreateControl(Name("HG"), hud.win, CT_TEXTURE)
    glow:SetTexture(TEX .. "glow.dds")
    glow:SetBlendMode(TEX_BLEND_MODE_ADD)
    glow:SetAnchor(CENTER, main, CENTER, 0, 0)
    glow:SetDrawLevel(0)
    glow:SetHidden(true)
    row.glow = glow
    local function ResetCharge()
        glow:SetHidden(true)
        Look(main, row.launcher.look, MainAlpha(row.launcher))
    end
    main:SetHandler("OnMouseDown", function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local mx, my = GetUIMousePosition()
        main.down, main.moved, main.fired = true, false, false
        main.t0 = GetFrameTimeSeconds()
        main.sx, main.sy = mx, my
        main.dx, main.dy = mx - hud.win:GetLeft(), my - hud.win:GetTop()
    end)
    main:SetHandler("OnUpdate", function()
        if not main.down then return end
        local now = GetFrameTimeSeconds()
        local mx, my = GetUIMousePosition()
        if not main.moved and math.abs(mx - main.sx) + math.abs(my - main.sy) > 5 then
            main.moved = true
            ResetCharge()
        end
        if main.moved then
            hud.win:ClearAnchors()
            hud.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mx - main.dx, my - main.dy)
        elseif not main.fired then
            -- charging: the button lights up and its glow swells
            local p = Clamp((now - main.t0) / HOLD_TIME, 0, 1)
            if p > 0.08 then
                local gs = MAIN_SIZE * (1.1 + 1.4 * p)
                glow:SetDimensions(gs, gs)
                local c = row.launcher.look.color
                glow:SetColor(c[1], c[2], c[3], 0.15 + 0.85 * p)
                glow:SetHidden(false)
                Look(main, row.launcher.look, 1)
                main.sym:SetColor(1, 1 - 0.2 * (1 - p), 0.6 + 0.4 * p, 1)
            end
            if p >= 1 then
                main.fired = true
                ResetCharge()
                Burst(row)
                if row.launcher.Hold then row.launcher.Hold() end
                R.RefreshHud()
            end
        end
    end)
    main:SetHandler("OnMouseUp", function(_, button, upInside)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or not main.down then return end
        main.down = false
        if main.moved then
            SavePos()
        elseif not main.fired then
            ResetCharge()
            if upInside and row.launcher.Click then row.launcher.Click() end
        end
    end)
    main:SetHandler("OnMouseEnter", function()
        Tip(main, (row.launcher.name or "") .. "\nClick: setup\nHold: off / on\nDrag: move")
    end)
    main:SetHandler("OnMouseExit", NoTip)
    return row
end

function R.RefreshHud()
    if not hud or not R.P then return end
    local P = R.P
    local list = Sorted()
    hud.win:SetHidden(not P.hud.show)
    hud.win:ClearAnchors()
    hud.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, P.hud.x or 60, (P.hud.y or 300) - RowsAbove(list) * ROW)
    local width = MAIN_SIZE
    for r, l in ipairs(list) do
        local row = hud.rows[r]
        if not row then row = NewRow(); hud.rows[r] = row end
        row.launcher = l
        local y = (r - 1) * ROW
        row.main:ClearAnchors()
        row.main:SetAnchor(TOPLEFT, hud.win, TOPLEFT, 0, y)
        row.main:SetHidden(false)
        Look(row.main, l.look, MainAlpha(l))
        local presets = l.Presets and l.Presets() or {}
        local active = l.Active and l.Active() or 0
        local n = math.min(#presets, MAX_PRESET_BUTTONS)
        for i = 1, n do
            local b = row.small[i]
            if not b then
                b = HudButton(SMALL_SIZE)
                b:SetHandler("OnMouseUp", function(_, button, upInside)
                    if upInside and button == MOUSE_BUTTON_INDEX_LEFT and row.launcher.Choose then
                        row.launcher.Choose(i)
                        R.RefreshHud()
                    end
                end)
                b:SetHandler("OnMouseEnter", function()
                    local pr = row.launcher.Presets and row.launcher.Presets() or {}
                    Tip(b, pr[i] and pr[i].name or "")
                end)
                b:SetHandler("OnMouseExit", NoTip)
                row.small[i] = b
            end
            b:ClearAnchors()
            b:SetAnchor(TOPLEFT, hud.win, TOPLEFT, MAIN_SIZE + HUD_GAP + (i - 1) * (SMALL_SIZE + HUD_GAP), y + (MAIN_SIZE - SMALL_SIZE) / 2)
            Look(b, presets[i].look, i == active and 1 or 0.45)
            b:SetHidden(false)
        end
        for i = n + 1, #row.small do row.small[i]:SetHidden(true) end
        width = math.max(width, MAIN_SIZE + n * (SMALL_SIZE + HUD_GAP))
    end
    for r = #list + 1, #hud.rows do
        local row = hud.rows[r]
        row.main:SetHidden(true); row.glow:SetHidden(true)
        for _, b in ipairs(row.small) do b:SetHidden(true) end
    end
    hud.win:SetDimensions(width, #list * ROW - HUD_GAP)
end

-- Runes' own row
R.launchers.runes = {
    id = "runes", order = 0, name = "Strendant's Runes", look = MAIN_LOOK,
    Click = function() R.OpenSetup() end,
    Hold = function()
        R.P.off = not R.P.off
        R.Say(R.P.off and "Runes off." or "Runes on.")
    end,
    IsOff = function() return R.P and R.P.off end,
    Presets = function()
        local out = {}
        for i, pr in ipairs(R.P.presets) do out[i] = { name = pr.name, look = pr.btn } end
        return out
    end,
    Active = function() return R.P.preset end,
    Choose = function(i) R.SwitchPreset(i) end,
}

function R.InitHud()
    hud = { rows = {}, sparks = {} }
    local win = WM:CreateTopLevelWindow("StrendantsRunesHud")
    win:SetMouseEnabled(false)
    win:SetMovable(false)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_MEDIUM)
    hud.win = win
    local lastT
    win:SetHandler("OnUpdate", function()
        local now = GetFrameTimeSeconds()
        local dt = lastT and math.min(now - lastT, 0.1) or 0
        lastT = now
        UpdateSparks(dt)
    end)

    -- only while the cursor is out (the HUD's cursor scene: Enter for the chat, or the cursor key),
    -- not over the plain game; and in the Runes setup (added there)
    local frag = ZO_SimpleSceneFragment:New(win)
    HUD_UI_SCENE:AddFragment(frag)
    R.hudFragment = frag
    R.RefreshHud()
end
