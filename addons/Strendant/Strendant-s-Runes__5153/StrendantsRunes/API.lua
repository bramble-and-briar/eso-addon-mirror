-- Strendant's Runes - public API (StrendantsRunes.API)
--
-- Other addons (Strendant's Celestial Cloaks, Strendant's HUD) use only what is here,
-- never the inside of Runes, so Runes can change without breaking them.
-- Check API.VERSION before using something added later.
--
--   local API = StrendantsRunes and StrendantsRunes.API
--   if API then ... end
--
-- VERSION 1
--   API.Texture(name)              full path of a Runes texture ("bg_ci_frame", "sym_z1", "glow" ...);
--                                  sym_ / bg_ / pie_ / outline_ are 128 px (3.20: the thin full-size ones
--                                  are gone) and have a bold 64 px variant (name .. "_b")
--   API.Symbols()                  { { code, label }, ... }   (a copy)
--   API.Backgrounds()              { { code, label }, ... }   background shapes, e.g. "ci_frame"
--   API.SymbolScale()              symbol sprite size / background size inside one rune
--   API.TypeLook(kind)             bg, symbol, { r, g, b } of a rune type (copy), or nil
--   API.IsFlask(kind)              potion / food runes are drawn as a flask
--   API.InCombat()                 the player is in combat (as Runes sees it)
--   API.IsSetupOpen()              the /runes window is open
--   API.OpenSetup()                open the /runes window
--   API.WorldFragment()            scene fragment of the 3D runes (add it to your own scene)
--   API.IsShowing()                Runes shows its runes right now (on, show mode, combat, setup)
--   API.CloakRing(out)             the ring placed on the cloak: ringIndex, enabled, size, count;
--                                  out[1..count] = { file, color, alpha, type, symbol } (read only)
--   API.RuneFile(rune)             texture name a rune is drawn with (symbol, flask or background)
--   API.NewRune2D(name, parent)    a 2D rune for the screen, see Rune2D below
--
-- VERSION 2
--   API.EffectLook(effectName)     for a Major / Minor effect or a status effect: kind ("buff" /
--                                  "debuff" / "status"), tier (2 major, 1 minor, 0 status), symbol,
--                                  shown (ticked in the Runes whitelist), colour { r, g, b }; else nil
-- VERSION 3
--   API.HealthRuneLook()           the look of your health rune (the biggest), or the default one
-- VERSION 4
--   API.QuestTargets(out)          the tracked quest's targets on the current map: out[i] = { x, y } (0..1)
-- VERSION 5
--   API.PickColor(col, onPick, title)   a colour: the game's colour picker (3.20; before, a palette
--                                  window): col = { r, g, b } now, onPick(r, g, b) on a choice
--   API.AddLauncher(def)           a row of buttons by the Runes button (shown while the cursor is out):
--                                  def = { id, order (< 0 above Runes, > 0 below), name, look = { bg,
--                                  symbol, color }, Click(), Hold(), IsOff(), Presets() -> { { name, look } },
--                                  Active() -> index, Choose(i) }; Presets / Active / Choose optional
--   API.RefreshLaunchers()         draw the buttons again (after a preset or the off state changed)

local R = StrendantsRunes
local API = { VERSION = 5 }
R.API = API

local function Clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end

local BACKGROUNDS = {
    { "ci_frame", "Circle, frame" }, { "ci_rays", "Circle, rays" }, { "ci_text", "Circle, inscription" }, { "ci_neg", "Circle, negative" },
    { "sq_frame", "Square, frame" }, { "sq_rays", "Square, rays" }, { "sq_text", "Square, inscription" }, { "sq_neg", "Square, negative" },
    { "di_frame", "Diamond, frame" }, { "di_rays", "Diamond, rays" }, { "di_text", "Diamond, inscription" }, { "di_neg", "Diamond, negative" },
}

function API.Texture(name) return R.TEX .. name .. ".dds" end
function API.SymbolScale() return R.SYMBOL_SCALE end
function API.IsFlask(kind) return R.FLASK[kind] == true end
function API.InCombat() return R.st and R.st.combat or false end
function API.IsSetupOpen() return R.setupOpen == true end
function API.OpenSetup() if R.OpenSetup then R.OpenSetup() end end
function API.WorldFragment() return R.worldFragment end

function API.Symbols()
    local o = {}
    for i, e in ipairs(R.SYMBOLS) do o[i] = { e[1], e[2] } end
    return o
end

function API.Backgrounds()
    local o = {}
    for i, e in ipairs(BACKGROUNDS) do o[i] = { e[1], e[2] } end
    return o
end

function API.TypeLook(kind)
    local d = R.TYPE_DEFAULT[kind]
    if not d then return nil end
    return d.bg, d.symbol, { d.color[1], d.color[2], d.color[3] }
end

-- v3: the look of your health rune (the biggest one in your rings), or the default health rune:
-- { symbol, bg, color, lit, blink, aActive, aInactive, aBg } - lit / blink in percent, alphas 0..100
function API.HealthRuneLook()
    local best, bestSize
    if R.P and R.P.rings then
        for _, ring in ipairs(R.P.rings) do
            if ring.enabled ~= false and not ring.auto then
                for _, rune in pairs(ring.slots or {}) do
                    if type(rune) == "table" and rune.type == "health" and (not bestSize or (ring.size or 0) > bestSize) then
                        best, bestSize = rune, ring.size or 0
                    end
                end
            end
        end
    end
    local d = R.TYPE_DEFAULT.health
    local r = best or {}
    local c = r.color or d.color
    return {
        symbol = (best and best.symbol) or d.symbol, bg = d.bg, color = { c[1], c[2], c[3] },
        lit = r.lit or R.RESOURCE_DEFAULT.health[1], blink = r.blink or R.RESOURCE_DEFAULT.health[2],
        aActive = r.aActive or 100, aInactive = r.aInactive or 10, aBg = r.aBg or 50,
    }
end

function API.QuestTargets(out)
    out = out or {}
    for i = #out, 1, -1 do out[i] = nil end
    local list = R.QuestList and R.QuestList() or {}
    for i, e in ipairs(list) do out[i] = { e[1], e[2] } end
    return out
end

function API.IsShowing()
    if R.setupOpen then return true end
    local P = R.P
    if not P or P.off then return false end
    return P.show == "always" or (P.show == "combat" and API.InCombat())
end

function API.RuneFile(rune)
    if rune.symbol then return "sym_" .. rune.symbol end
    if R.FLASK[rune.type] then return "flask" end
    local d = R.TYPE_DEFAULT[rune.type]
    return "bg_" .. (d and d.bg or "ci_frame")
end

-- the ring set to follow the cloak (the enabled one first); its filled slots, mirrors included,
-- at most 8. Returns nil without a profile, false when no ring is on the cloak.
function API.CloakRing(out)
    local P = R.P
    if not (P and P.rings) then return nil end
    local ri, ring
    for i, rg in ipairs(P.rings) do
        if rg.follow == "cloak" and (rg.enabled or not ring) then
            ri, ring = i, rg
            if rg.enabled then break end
        end
    end
    if not ring then return false end
    local slots = R.EffectiveSlots and R.EffectiveSlots(ring) or ring.slots
    local n = 0
    for si = 1, ring.count do
        local rune = slots[si]
        if rune and n < 8 then
            n = n + 1
            if out then
                local e = out[n] or {}
                out[n] = e
                e.file = API.RuneFile(rune)
                e.color = rune.color or { 1, 1, 1 }
                e.alpha = Clamp((rune.aActive or 100) / 100, 0, 1)
                e.type, e.symbol = rune.type, rune.symbol
            end
        end
    end
    return ri, ring.enabled and true or false, ring.size or 0.35, n
end

function API.EffectLook(effectName)
    local p = R.ParseEffect(effectName)
    if not p then return nil end
    local es = R.EffectSettings()
    return p.kind, p.tier, R.EffectSymbol(p.symKey), es.show[p.key] == true, es.colors[p.kind], p.order
end

---------------------------------------------------------------------------
-- Rune2D: a rune on the screen (HUD elements). Background shape, an optional symbol,
-- a clockwise fill of the background, an outline (single or double). Every setter only
-- touches the game when its value changes, so calling them every frame is cheap.
--
--   local r = API.NewRune2D("MyAddonTargetRune", parentControl)
--   r:SetSize(64); r:SetLook("di_frame", "z5"); r:SetColor(1, 0.4, 0.4)
--   r:SetFill(0.75); r:SetOutline(2); r:SetAlpha(1)
--   r:Control():SetAnchor(CENTER, GuiRoot, TOP, 0, 80)
--
--   SetSize(px)                    background size in UI pixels (the symbol is a bit larger)
--   SetLook(bg, symbol)            bg = "ci_frame" ... (see API.Backgrounds) or nil = the symbol alone,
--                                  symbol = "z1" ... or nil
--   SetColor(r, g, b)              colour of the whole rune
--   SetAlpha(a)                    0..1 for the whole rune
--   SetBgAlpha(empty, filled)      background opacity of the unfilled / filled part (default 0.2 / 0.6)
--   SetFill(f)                     0..1 filled clockwise from the top, nil = full
--   SetOutline(n, r, g, b, a)      0 = none, 1 = single, 2 = double; colour defaults to the rune's
--   SetMarks(major, minor)         no background: diamond = major, small circle = minor (instead of the outline)
--   SetHidden(hidden)
--   SetDrawLevel(base)             parts draw at base .. base + 3 (default 0)
--   Control()                      the root control, for anchors and parenting
---------------------------------------------------------------------------

local Rune2D = {}
Rune2D.__index = Rune2D

-- outline lines (outline_ci / _sq / _di: a thin line at 0.94 of the texture's half-size), placed
-- just outside the ornament of each shape: { single, double } as a fraction of the rune's half-size
local OUTLINE_LINE = 0.94
local OUTLINE_AT = { ci = { 0.745, 0.815 }, sq = { 0.79, 0.86 }, di = { 0.98, 1.06 } }

local function Tex(name, parent, level)
    local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    t:SetAnchor(CENTER, parent, CENTER, 0, 0)
    t:SetDrawLevel(level)
    t:SetHidden(true)
    return t
end

-- the radial fill: a cooldown control drawing the background texture clockwise. If the game
-- refuses it, a plain texture whose opacity follows the fill is used instead.
local function NewFill(name, parent)
    local ok, cd = pcall(function()
        local c = WINDOW_MANAGER:CreateControl(name, parent, CT_COOLDOWN)
        c:SetAnchor(CENTER, parent, CENTER, 0, 0)
        c:SetDrawLevel(2)
        assert(c.SetTexture and c.SetFillColor and c.StartFixedCooldown)
        -- a fixed (not running) radial fill, as the game's own infamy and Tel Var meters do;
        -- TIME_REMAINING makes it grow clockwise
        c:StartFixedCooldown(1, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_REMAINING, false)
        return c
    end)
    if ok and cd then return cd, true end
    return Tex(name .. "T", parent, 2), false
end

function API.NewRune2D(name, parent)
    local root = WINDOW_MANAGER:CreateControl(name, parent or GuiRoot, CT_CONTROL)
    root:SetDimensions(1, 1)
    local o = setmetatable({
        root = root, size = 0, bg = nil, symbol = nil, r = 1, g = 1, b = 1, a = 1,
        bgEmpty = 0.2, bgFull = 0.6, fill = 1, outline = 0, oc = nil, hidden = false, level = 0,
    }, Rune2D)
    o.out2 = Tex(name .. "O2", root, 0)
    o.out1 = Tex(name .. "O1", root, 0)
    o.track = Tex(name .. "Bg", root, 1)
    o.fillCtl, o.radial = NewFill(name .. "Fill", root)
    o.sym = Tex(name .. "Sym", root, 3)
    return o
end

function Rune2D:Control() return self.root end

-- a texture of this rune in its level (128 px / bold "_b", by its size on screen)
local LOD_SUFFIX = { [0] = "", [1] = "", [2] = "_b" }     -- 3.20: the plain name is the 128 px texture (no thin full size any more)
function Rune2D:T(name) return API.Texture(name .. LOD_SUFFIX[self.lod or 0]) end

-- the level by size on screen (Runes' "bold below" setting, the same levels as the 3D runes)
function Rune2D:CheckSmall()
    local limit = (R.P and R.P.boldBelow) or 60
    local px = self.size * ((GetUIGlobalScale and GetUIGlobalScale()) or 1)
    local lod = limit > 0 and R.LodFor and R.LodFor(self.lod or 0, px, limit) or 0
    if lod == (self.lod or 0) then return end
    self.lod = lod
    self.small = lod == 2
    -- every texture again in the other variant
    if self.bg then
        local file = self:T("bg_" .. self.bg)
        self.track:SetTexture(file)
        self.fillCtl:SetTexture(file)
    end
    if self.symbol then self.sym:SetTexture(self:T("sym_" .. self.symbol)) end
    if self.marks then
        self.out1:SetTexture(self:T("outline_ci"))
        self.out2:SetTexture(self:T("outline_di"))
    elseif self.shape then
        self.out1:SetTexture(self:T("outline_" .. self.shape))
        self.out2:SetTexture(self:T("outline_" .. self.shape))
    end
end

-- draw levels of the parts start at base (outline, background, fill, symbol = base .. base + 3);
-- raise it when the rune sits on top of other controls of the same window
function Rune2D:SetDrawLevel(base)
    base = base or 0
    if base == self.level then return end
    self.level = base
    self.out2:SetDrawLevel(base)
    self.out1:SetDrawLevel(base)
    self.track:SetDrawLevel(base + 1)
    self.fillCtl:SetDrawLevel(base + 2)
    self.sym:SetDrawLevel(base + 3)
end

function Rune2D:Apply()
    -- a rune is a background, a symbol, or both (no background: the symbol alone, e.g. effects)
    local hide = self.hidden or (not self.bg and not self.symbol) or self.a <= 0.003
    local noBg = not self.bg
    local r, g, b, a = self.r, self.g, self.b, self.a
    local f = self.fill
    -- background: the unfilled part dim, the filled part brighter
    self.track:SetHidden(hide or noBg)
    self.track:SetColor(r, g, b, a * self.bgEmpty)
    if self.radial then
        self.fillCtl:SetHidden(hide or noBg or f <= 0.001)
        self.fillCtl:SetFillColor(r, g, b, a * self.bgFull)
        self.fillCtl:StartFixedCooldown(f, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_REMAINING, false)
    else
        self.fillCtl:SetHidden(hide or noBg)
        self.fillCtl:SetColor(r, g, b, a * (self.bgEmpty + (self.bgFull - self.bgEmpty) * f))
    end
    self.sym:SetHidden(hide or not self.symbol)
    self.sym:SetColor(r, g, b, a)
    local oc = self.oc
    local or_, og, ob, oa = oc and oc[1] or r, oc and oc[2] or g, oc and oc[3] or b, (oc and oc[4] or 0.9) * a
    if self.marks then
        self.out1:SetHidden(hide or self.marks % 2 == 0)
        self.out2:SetHidden(hide or self.marks < 2)
    else
        self.out1:SetHidden(hide or self.outline < 1)
        self.out2:SetHidden(hide or self.outline < 2)
    end
    self.out1:SetColor(or_, og, ob, oa)
    self.out2:SetColor(or_, og, ob, oa)
end

function Rune2D:SetSize(px)
    px = math.floor(px + 0.5)
    if px == self.size then self:CheckSmall() return end
    self.size = px
    self.root:SetDimensions(px, px)
    self.track:SetDimensions(px, px)
    self.fillCtl:SetDimensions(px, px)
    local ss = math.floor(px * R.SYMBOL_SCALE + 0.5)
    self.sym:SetDimensions(ss, ss)
    self:LayoutOutline()
    self:CheckSmall()
end

-- the outline's size follows the rune's size and shape
function Rune2D:LayoutOutline()
    if self.marks then
        local o1, o2 = math.floor(self.size * R.MARK_MINOR + 0.5), math.floor(self.size * R.MARK_MAJOR + 0.5)
        self.out1:SetDimensions(o1, o1)
        self.out2:SetDimensions(o2, o2)
        return
    end
    local at = OUTLINE_AT[self.shape or "ci"]
    local o1 = math.floor(self.size * at[1] / OUTLINE_LINE + 0.5)
    local o2 = math.floor(self.size * at[2] / OUTLINE_LINE + 0.5)
    self.out1:SetDimensions(o1, o1)
    self.out2:SetDimensions(o2, o2)
end

function Rune2D:SetLook(bg, symbol)
    if bg == self.bg and symbol == self.symbol and self.shape then return end
    if not bg and self.shape ~= "ci" and not self.marks then
        self.shape = "ci"
        self.out1:SetTexture(self:T("outline_ci"))
        self.out2:SetTexture(self:T("outline_ci"))
        self:LayoutOutline()
    end
    if bg ~= self.bg then
        self.bg = bg
        if bg then
            local file = self:T("bg_" .. bg)
            self.track:SetTexture(file)
            self.fillCtl:SetTexture(file)
            local shape = bg:sub(1, 2)
            if not OUTLINE_AT[shape] then shape = "ci" end
            if shape ~= self.shape then
                self.shape = shape
                self.out1:SetTexture(self:T("outline_" .. shape))
                self.out2:SetTexture(self:T("outline_" .. shape))
                self:LayoutOutline()
            end
        end
    end
    if symbol ~= self.symbol then
        self.symbol = symbol
        if symbol then self.sym:SetTexture(self:T("sym_" .. symbol)) end
    end
    self:Apply()
end

function Rune2D:SetColor(r, g, b)
    if r == self.r and g == self.g and b == self.b then return end
    self.r, self.g, self.b = r, g, b
    self:Apply()
end

function Rune2D:SetAlpha(a)
    a = Clamp(a or 1, 0, 1)
    if a == self.a then return end
    self.a = a
    self:Apply()
end

function Rune2D:SetBgAlpha(empty, filled)
    if empty == self.bgEmpty and filled == self.bgFull then return end
    self.bgEmpty, self.bgFull = empty or 0.2, filled or 0.6
    self:Apply()
end

function Rune2D:SetFill(f)
    f = Clamp(f or 1, 0, 1)
    -- 1/200 steps: smooth to the eye, no work for changes nobody can see
    f = math.floor(f * 200 + 0.5) / 200
    if f == self.fill then return end
    self.fill = f
    self:Apply()
end

function Rune2D:SetOutline(n, r, g, b, a)
    n = n or 0
    local oc = r and { r, g, b, a or 0.9 } or nil
    local same = n == self.outline and ((oc == nil and self.oc == nil)
        or (oc and self.oc and oc[1] == self.oc[1] and oc[2] == self.oc[2] and oc[3] == self.oc[3] and oc[4] == self.oc[4]))
    if same then return end
    self.outline, self.oc = n, oc
    self:Apply()
end

-- marks for a rune without a background (effects): a diamond = major, a small circle = minor, both = both.
-- Replaces SetOutline while set; SetMarks(nil) goes back to the outline.
function Rune2D:SetMarks(major, minor)
    local m = (minor and 1 or 0) + (major and 2 or 0)        -- out1 = the circle (minor), out2 = the diamond (major)
    if self.marks == m then return end
    self.marks = m
    self.out1:SetTexture(self:T("outline_ci"))
    self.out2:SetTexture(self:T("outline_di"))
    local o1, o2 = math.floor(self.size * R.MARK_MINOR + 0.5), math.floor(self.size * R.MARK_MAJOR + 0.5)
    self.out1:SetDimensions(o1, o1)
    self.out2:SetDimensions(o2, o2)
    self.shape = "marks"
    self:Apply()
end

function Rune2D:SetHidden(hidden)
    hidden = hidden and true or false
    if hidden == self.hidden then return end
    self.hidden = hidden
    self:Apply()
end

---------------------------------------------------------------------------
-- v5: a colour. 3.20: the game's own colour picker with a row of stored colours under it (the
-- palette shared by all characters, as in the Runes setup): click = put it in the picker,
-- right click = store the picker's colour there. (The palette window of 3.17 - 3.19 could not be
-- clicked in game, only dragged; the row is part of the game's picker window instead.)
local WMp = WINDOW_MANAGER
local strip, stripFills, ours = nil, {}, false
local function Picker()
    return COLOR_PICKER or (SYSTEMS and SYSTEMS.GetObject and SYSTEMS:GetObject("colorPicker"))
end
local function PaintStrip()
    if not strip then return end
    local pal = R.Palette()
    for i, fill in ipairs(stripFills) do
        local c = pal[i]
        fill:SetCenterColor(c[1], c[2], c[3], 1)
    end
end
local function BuildStrip(cp)
    if strip or not (cp and cp.control and WMp) then return end
    local root = cp.control
    local n = R.PALETTE_SIZE
    local SW, GAP = 24, 4
    local w = 12 + n * (SW + GAP) - GAP + 12
    -- The picker window sizes itself to its children (resize to fit descendants). A child anchored
    -- under its bottom edge makes a loop (bottom <- row <- bottom): "Too many anchors processed".
    -- So the row stays a child (clicks work like the window's own) but is left out of that sizing.
    -- If the game lacks that call, the row becomes its own top-level window above the picker.
    local child = root.SetExcludeFromResizeToFitExtents ~= nil
    if child then
        strip = WMp:CreateControl("StrendantsRunesPickerPalette", root, CT_BACKDROP)
        strip:SetExcludeFromResizeToFitExtents(true)
    else
        local top = WMp:CreateTopLevelWindow("StrendantsRunesPickerPaletteTop")
        top:SetDrawTier(DT_HIGH)
        top:SetDrawLayer(DL_OVERLAY)
        top:SetDrawLevel(10)
        strip = WMp:CreateControl("StrendantsRunesPickerPalette", top, CT_BACKDROP)
        -- follows the picker: hidden with it (runs only while the row is shown)
        strip:SetHandler("OnUpdate", function(self)
            if root:IsHidden() then self:SetHidden(true) end
        end)
    end
    strip:SetAnchor(TOP, root, BOTTOM, 0, 6)
    strip:SetDimensions(w, 58)
    strip:SetCenterColor(0.05, 0.05, 0.07, 0.96)
    strip:SetEdgeTexture("", 1, 1, 1)
    strip:SetEdgeColor(0.85, 0.75, 0.5, 0.8)
    strip:SetMouseEnabled(true)
    strip:SetHandler("OnMouseDown", function() end)
    local tip = WMp:CreateControl("StrendantsRunesPickerPaletteTip", strip, CT_LABEL)
    tip:SetAnchor(TOPLEFT, strip, TOPLEFT, 12, 4)
    tip:SetFont("$(MEDIUM_FONT)|13|soft-shadow-thin")
    tip:SetColor(0.65, 0.65, 0.65, 1)
    tip:SetText("Palette: click = use, right click = store the colour above")
    for i = 1, n do
        local frame = WMp:CreateControl("StrendantsRunesPickerPaletteF" .. i, strip, CT_BACKDROP)
        frame:SetAnchor(TOPLEFT, strip, TOPLEFT, 12 + (i - 1) * (SW + GAP), 24)
        frame:SetDimensions(SW, SW)
        frame:SetCenterColor(0, 0, 0, 0.6)
        frame:SetEdgeTexture("", 1, 1, 1)
        frame:SetEdgeColor(0.9, 0.85, 0.7, 0.7)
        frame:SetDrawLevel(2)
        frame:SetMouseEnabled(true)
        local fill = WMp:CreateControl("StrendantsRunesPickerPaletteC" .. i, frame, CT_BACKDROP)
        fill:SetAnchor(TOPLEFT, frame, TOPLEFT, 3, 3)
        fill:SetDimensions(SW - 6, SW - 6)
        fill:SetEdgeColor(0, 0, 0, 0)
        fill:SetDrawLevel(3)
        frame:SetHandler("OnMouseDown", function() end)
        frame:SetHandler("OnMouseUp", function(_, button, upInside)
            if not upInside then return end
            local pal = R.Palette()
            if button == MOUSE_BUTTON_INDEX_RIGHT then
                local ok, r, g, b = pcall(cp.GetColors, cp)
                if ok and r then pal[i] = { r, g, b } end
                PaintStrip()
            else
                local c = pal[i]
                pcall(cp.SetColor, cp, c[1], c[2], c[3])
            end
        end)
        stripFills[i] = fill
    end
    -- the game opens this picker for its own things too: the row only shows when we opened it
    local hook = SecurePostHook or ZO_PostHook
    if hook then
        pcall(hook, cp, "Show", function()
            if strip then strip:SetHidden(not ours) end
            ours = false
        end)
    end
end

function API.PickColor(col, onPick, title)
    col = col or { 1, 1, 1 }
    local cp = Picker()
    if not cp then
        if R.Say then R.Say("The game's colour picker is not available here.") end
        return
    end
    pcall(BuildStrip, cp)
    if strip and R.sv then PaintStrip() end
    ours = true
    -- (no alpha: our colours are RGB, the picker then hides its alpha slider)
    cp:Show(function(r, g, b) if onPick then onPick(r, g, b) end end, col[1] or 1, col[2] or 1, col[3] or 1, nil, title or "")
    if strip then strip:SetHidden(false) end
    ours = false
end
API.ClosePalette = function() end       -- (kept for add-ons that call it)

function API.AddLauncher(def)
    if type(def) ~= "table" or not def.id or def.id == "runes" then return end
    R.launchers = R.launchers or {}
    R.launchers[def.id] = def
    if R.RefreshHud then R.RefreshHud() end
end
function API.RefreshLaunchers() if R.RefreshHud then R.RefreshHud() end end
