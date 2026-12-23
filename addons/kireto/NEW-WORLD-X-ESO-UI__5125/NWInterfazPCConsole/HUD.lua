-- HUD: barras apiladas (magia / aguante / salud), nivel o Campeón,
-- habilidades (botones nativos, más chicos y sin marcos) y consumibles.
-- No toca la brújula, el menú superior ni el rastreador de misiones.
local NWUI = NWInterfazPCConsole
local HUD = {}
NWUI.HUD = HUD

local WM = WINDOW_MANAGER
local C, F = NWUI.C, NWUI.F

local P_HEALTH  = COMBAT_MECHANIC_FLAGS_HEALTH  or POWERTYPE_HEALTH
local P_MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA
local P_STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA

-- La rueda de objetos rápidos usa las casillas 1–8 de su propia categoría.
-- Mismo orden que Bandits UI, para que tus atajos sigan coincidiendo.
local QS_CAT   = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local QS_MAP   = { 4, 3, 2, 1, 8, 7, 6, 5 }
local QS_MAX   = 8
local BTN_BASE = 50 -- tamaño base de un botón de acción (modo teclado)
-- Con mando los botones del juego son más grandes (actionbutton.xml):
-- habilidades 64, definitiva 70. Se escala desde ese tamaño.
local function Base(isUlt)
    if IsInGamepadPreferredMode() then return isUlt and 70 or 64 end
    return BTN_BASE
end
local KEY_ROOM = 22 -- espacio bajo los botones para la tecla
local CHAMPION_ICON = "EsoUI/Art/Champion/champion_icon_32.dds"

local FILL = {
    health      = {0.72, 0.13, 0.12, 1},
    magicka     = {0.16, 0.38, 0.82, 1},
    stamina_nw  = {0.86, 0.68, 0.14, 1},
    stamina_eso = {0.30, 0.62, 0.20, 1},
}

local bars, animating = {}, {}
HUD.powerBars = bars
local lastT

local function QSlot(i) return QS_MAP[i] or i end

-- =====================================================================
-- Barras
-- =====================================================================
local function CreateBar(parent, key)
    local c = WM:CreateControl("NWUIC_Bar_" .. key, parent, CT_CONTROL)
    c.key = key
    c.border, c.bg = NWUI.FlatBox(c, {0.05, 0.05, 0.06, 0.88}, C.black, 1)
    c.fill = NWUI.Tex(c, FILL.health, 2)
    c.fill:SetAnchor(TOPLEFT, c, TOPLEFT, 1, 1)
    c.fill:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, 1, -1)
    c.fill:SetWidth(0)
    c.shield = NWUI.Tex(c, {0.93, 0.93, 1, 0.45}, 3)
    c.shield:SetAnchor(TOPLEFT, c, TOPLEFT, 1, 1)
    c.shield:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, 1, -1)
    c.shield:SetHidden(true)
    c.label = NWUI.Label(c, F.barSmall, C.text, "")
    c.label:SetAnchor(CENTER, c, CENTER, 0, 0)
    c.cur, c.max, c.shown, c.target = 0, 1, 0, 0
    return c
end

local function RenderBar(b)
    b.fill:SetWidth(math.max(0, (b:GetWidth() - 2) * b.shown))
end

local function SetBarValue(b, cur, max)
    b.cur = cur or 0
    b.max = (max and max > 0) and max or 1
    b.target = zo_clamp(b.cur / b.max, 0, 1)
    if NWUI.sv.hud.showBarText then
        if b.key == "health" then
            b.label:SetText(ZO_CommaDelimitNumber(b.cur) .. " / " .. ZO_CommaDelimitNumber(b.max))
        else
            b.label:SetText(ZO_CommaDelimitNumber(b.cur))
        end
    else
        b.label:SetText("")
    end
    animating[b] = true
end

local function OnUpdate(_, t)
    local dt = lastT and (t - lastT) or 0.016
    lastT = t
    local k = math.min(1, dt * 14)
    for b in pairs(animating) do
        b.shown = b.shown + (b.target - b.shown) * k
        if math.abs(b.target - b.shown) < 0.002 then
            b.shown = b.target
            animating[b] = nil
        end
        RenderBar(b)
    end
end

local function UpdateShield()
    local h = bars[P_HEALTH]
    if not h then return end
    local val = 0
    local v = GetUnitAttributeVisualizerEffectInfo("player",
        ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION, ATTRIBUTE_HEALTH, P_HEALTH)
    if v then val = v end
    if val > 0 then
        h.shield:SetWidth((h:GetWidth() - 2) * zo_clamp(val / (h.max or 1), 0, 1))
        h.shield:SetHidden(false)
    else
        h.shield:SetHidden(true)
    end
end

-- =====================================================================
-- Efectos del juego en la barra de vida (como la barra original):
--   armadura rota / aumentada, daño aumentado / reducido, regeneración
--   aumentada / reducida, inquebrantable y posesión.
-- Se usan los mismos avisos del juego (EVENT_UNIT_ATTRIBUTE_VISUAL_*) y sus
-- texturas. Todo se dibuja DENTRO de la barra de vida (bajo el número), así
-- no toca la barra de aguante de arriba ni la de experiencia de abajo, y no
-- cambia el tamaño, el color ni los números de ninguna barra.
-- No incluye el cambio de tamaño por vida máxima (alteraría las barras).
-- =====================================================================
local FX_ART = "EsoUI/Art/UnitAttributeVisualizer/"
local FX_ARROW_W, FX_ARROW_MS = 16, 1200
local hpfx

local function FXValue(visual, stat)
    local v = GetUnitAttributeVisualizerEffectInfo("player", visual, stat, ATTRIBUTE_HEALTH, P_HEALTH)
    return v or 0
end

local function Pulse(ctrl, lo, hi, ms)
    local tl = ANIMATION_MANAGER:CreateTimeline()
    local a = tl:InsertAnimation(ANIMATION_ALPHA, ctrl)
    a:SetAlphaValues(lo, hi)
    a:SetDuration(ms)
    tl:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
    return tl
end

-- capa que ocupa el interior de la barra (dentro del borde)
local function Layer(parent, level)
    local c = WM:CreateControl(NWUI.UID("NWUIC_HUD_FX"), parent, CT_CONTROL)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    c:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, 0)
    c:SetHidden(true)
    c.level = level
    return c
end

local function FillTex(layer, file, level)
    local t = NWUI.Tex(layer, nil, level or layer.level)
    t:SetTexture(FX_ART .. file)
    t:SetAnchorFill(layer)
    return t
end

-- marco de 4 líneas pegado al interior de la barra
local function Ring(layer, color, inset, thick)
    for i = 1, 4 do
        local e = NWUI.Tex(layer, color, layer.level)
        if i == 1 then e:SetAnchor(TOPLEFT, layer, TOPLEFT, inset, inset); e:SetAnchor(TOPRIGHT, layer, TOPRIGHT, -inset, inset); e:SetHeight(thick)
        elseif i == 2 then e:SetAnchor(BOTTOMLEFT, layer, BOTTOMLEFT, inset, -inset); e:SetAnchor(BOTTOMRIGHT, layer, BOTTOMRIGHT, -inset, -inset); e:SetHeight(thick)
        elseif i == 3 then e:SetAnchor(TOPLEFT, layer, TOPLEFT, inset, inset); e:SetAnchor(BOTTOMLEFT, layer, BOTTOMLEFT, inset, -inset); e:SetWidth(thick)
        else e:SetAnchor(TOPRIGHT, layer, TOPRIGHT, -inset, inset); e:SetAnchor(BOTTOMRIGHT, layer, BOTTOMRIGHT, -inset, -inset); e:SetWidth(thick) end
    end
end

function HUD.CreateHealthFX(h)
    local box = WM:CreateControl("NWUIC_HUD_HealthFX", h, CT_CONTROL)
    box:SetAnchor(TOPLEFT, h, TOPLEFT, 1, 1)
    box:SetAnchor(BOTTOMRIGHT, h, BOTTOMRIGHT, -1, -1)
    hpfx = { box = box }

    -- debajo del número (las etiquetas van en el nivel 8)
    local down = Layer(box, 4)                         -- daño reducido: sombra oscura
    NWUI.Tex(down, {0.10, 0.00, 0.12, 0.35}, 4):SetAnchorFill(down)
    Ring(down, {0.30, 0.05, 0.32, 0.95}, 0, 2)
    down.anim = Pulse(down, 0.55, 1, 700)

    local crack = Layer(box, 5)                        -- armadura rota
    crack.cracks = FillTex(crack, "attributeBar_dynamic_decreasedArmor_standard.dds", 5)
    crack.glow = FillTex(crack, "attributeBar_dynamic_decreasedArmor_standard_glow.dds", 6)
    local tl = ANIMATION_MANAGER:CreateTimeline()      -- igual que el juego: aparece y destella
    local a1 = tl:InsertAnimation(ANIMATION_ALPHA, crack.cracks)
    a1:SetAlphaValues(0, 1); a1:SetDuration(100)
    local a2 = tl:InsertAnimation(ANIMATION_ALPHA, crack.glow)
    a2:SetAlphaValues(0, 1); a2:SetDuration(100)
    local a3 = tl:InsertAnimation(ANIMATION_ALPHA, crack.glow, 350)
    a3:SetAlphaValues(1, 0); a3:SetDuration(1000)
    crack.anim = tl

    local unw = Layer(box, 5)                          -- inquebrantable
    FillTex(unw, "attributeBar_dynamic_invulnerable.dds", 5)
    unw.anim = Pulse(unw, 0.6, 1, 800)

    local pos = Layer(box, 5)                          -- posesión
    FillTex(pos, "attributeBar_dynamic_possession.dds", 5)
    FillTex(pos, "attributeBar_dynamic_possessionGlow.dds", 6)
    pos.anim = Pulse(pos, 0.6, 1, 900)

    local armor = Layer(box, 6)                        -- armadura aumentada: marco metálico
    Ring(armor, {0.80, 0.82, 0.86, 0.95}, 0, 2)
    Ring(armor, {0.25, 0.26, 0.30, 0.90}, 2, 1)

    local up = Layer(box, 7)                           -- daño aumentado: halo dorado
    Ring(up, {0.98, 0.80, 0.36, 1}, 3, 2)
    up.anim = Pulse(up, 0.45, 1, 600)

    local arrows = Layer(box, 7)                       -- regeneración: flechas
    arrows.list = {}
    for i = 1, 2 do
        local t = NWUI.Tex(arrows, nil, 7)
        t:SetTexture(FX_ART .. "attributeBar_arrow.dds")
        t:SetDimensions(FX_ARROW_W, FX_ARROW_W)
        arrows.list[i] = t
    end

    hpfx.down, hpfx.crack, hpfx.unw, hpfx.pos = down, crack, unw, pos
    hpfx.armor, hpfx.up, hpfx.arrows = armor, up, arrows
end

-- Flechas como las del juego: desde el centro hacia fuera (regeneración
-- aumentada) o desde los bordes hacia el centro (reducida), con fundido.
local function ArrowStep()
    local ar = hpfx and hpfx.arrows
    if not (ar and ar.fxOn) then
        EVENT_MANAGER:UnregisterForUpdate("NWUIC_HUD_HPArrows")
        return
    end
    local half = hpfx.box:GetWidth() / 2
    local p = (GetFrameTimeMilliseconds() % FX_ARROW_MS) / 1000
    local alpha = 0
    if p < 1 then
        if p < 0.15 then alpha = 0
        elseif p < 0.5 then alpha = (p - 0.15) / 0.35
        elseif p < 0.85 then alpha = 1 - (p - 0.5) / 0.35 end
    else
        p = 1
    end
    local travel = math.max(0, half - FX_ARROW_W - 3)
    local outward = ar.dir > 0
    local d = outward and (p * travel) or ((1 - p) * travel)
    local left, right = ar.list[1], ar.list[2]
    left:ClearAnchors(); right:ClearAnchors()
    left:SetAnchor(RIGHT, hpfx.box, CENTER, -d, 1)
    right:SetAnchor(LEFT, hpfx.box, CENTER, d, 1)
    -- la textura apunta a la izquierda; la derecha va en espejo
    if outward then
        left:SetTextureCoords(0, 1, 0, 1); right:SetTextureCoords(1, 0, 0, 1)
    else
        left:SetTextureCoords(1, 0, 0, 1); right:SetTextureCoords(0, 1, 0, 1)
    end
    left:SetAlpha(alpha * 0.9); right:SetAlpha(alpha * 0.9)
end

-- estado propio (IsHidden también es true si la barra está oculta)
local function Toggle(layer, on)
    on = on and true or false
    if on == (layer.fxOn == true) then return false end
    layer.fxOn = on
    layer:SetHidden(not on)
    if layer.anim then
        if on then layer.anim:PlayFromStart() else layer.anim:Stop() end
    end
    return true
end

function HUD.UpdateHealthFX()
    if not hpfx then return end
    local on = NWUI.sv.hud.healthEffects ~= false
    local armor = FXValue(ATTRIBUTE_VISUAL_INCREASED_STAT, STAT_ARMOR_RATING) + FXValue(ATTRIBUTE_VISUAL_DECREASED_STAT, STAT_ARMOR_RATING)
    local power = FXValue(ATTRIBUTE_VISUAL_INCREASED_STAT, STAT_POWER) + FXValue(ATTRIBUTE_VISUAL_DECREASED_STAT, STAT_POWER)
    local regen = FXValue(ATTRIBUTE_VISUAL_INCREASED_REGEN_POWER, STAT_HEALTH_REGEN_COMBAT) + FXValue(ATTRIBUTE_VISUAL_DECREASED_REGEN_POWER, STAT_HEALTH_REGEN_COMBAT)
    local unw = FXValue(ATTRIBUTE_VISUAL_UNWAVERING_POWER, STAT_MITIGATION)
    local pos = FXValue(ATTRIBUTE_VISUAL_POSSESSION, STAT_MITIGATION)
    Toggle(hpfx.crack, on and armor < 0)
    Toggle(hpfx.armor, on and armor > 0)
    Toggle(hpfx.up, on and power > 0)
    Toggle(hpfx.down, on and power < 0)
    Toggle(hpfx.unw, on and unw > 0)
    Toggle(hpfx.pos, on and pos > 0)
    local ar = hpfx.arrows
    ar.dir = regen > 0 and 1 or -1
    if Toggle(ar, on and regen ~= 0) and regen ~= 0 then
        EVENT_MANAGER:RegisterForUpdate("NWUIC_HUD_HPArrows", 0, ArrowStep)
    end
end
HUD.HealthFX = function() return hpfx end

local function RefreshPowers()
    for ptype, b in pairs(bars) do
        local cur, max, eff = GetUnitPower("player", ptype)
        SetBarValue(b, cur, eff or max)
        b.shown = b.target
        RenderBar(b)
    end
    UpdateShield()
end
HUD.RefreshPowers = RefreshPowers

-- Las barras se fían de los avisos del juego, pero a veces uno no llega
-- (al morir, al reaparecer o con un menú abierto) y la barra se quedaba a
-- medias o con un trozo de color. Esto vuelve a leer el valor real del
-- juego y corrige solo la barra que no coincida (con su animación normal;
-- de golpe si "snap"). Es muy barato: 3 lecturas.
function HUD.SyncPowers(snap)
    for ptype, b in pairs(bars) do
        local cur, max, eff = GetUnitPower("player", ptype)
        local m = (eff and eff > 0) and eff or max
        if cur ~= b.cur or ((m and m > 0) and m or 1) ~= b.max then
            SetBarValue(b, cur, m)
            if snap then b.shown = b.target; RenderBar(b) end
        elseif snap and b.shown ~= b.target then
            b.shown = b.target
            RenderBar(b)
        end
    end
    UpdateShield()
end

-- =====================================================================
-- Nivel / Campeón (número grande) dentro del marco de imagen
-- =====================================================================
-- Marco del nivel: imagen propia (textures/nivel_marco.dds, 885x132 dentro
-- de una textura de 1024x256) y, detrás, el fondo negro translúcido en
-- degradado recortado con la forma del hexágono (textures/nivel_fondo.dds).
local LEVEL_FRAME = "NWInterfazPCConsole/textures/nivel_marco.dds"
local LEVEL_BG    = "NWInterfazPCConsole/textures/nivel_fondo.dds"
local IMG_W, TEX_W, TEX_H = 885, 1024, 256
-- Solo se usa la parte del hexágono (filas 0-109): la línea dorada con rombo
-- que había debajo se sustituye por la barra de experiencia.
local IMG_H = 110
local HEX_H, HEX_CY = 109, 54          -- alto del hexágono y su centro (px de la imagen)
local HEX_FLAT_W = 285                 -- ancho del tramo recto del hexágono (px de la imagen)
local WIDEST_LEVEL = "3,600"           -- número más ancho posible (Campeón máximo)

function HUD.UpdateLevel()
    local lv = HUD.level
    if not lv then return end
    local s = NWUI.sv.hud
    lv:SetHidden(not s.showLevel)
    local size = s.levelSize or 18
    -- escala: alto del hexágono = levelSize + 16
    local k = (size + 16) / HEX_H
    local iconSize = math.floor(HEX_H * k * 0.70 + 0.5)
    lv.icon:SetDimensions(iconSize, iconSize)
    -- número casi del alto del icono, pero siempre cabe "3,600" dentro del hexágono
    local inner = HEX_FLAT_W * k - 8
    if lv.fitFor ~= size then
        local fs = math.floor(iconSize * 0.95 + 0.5)
        while fs > 10 do
            lv.label:SetFont(NWUI.FB .. "|" .. fs .. "|soft-shadow-thick")
            lv.label:SetText(ZO_CommaDelimitNumber(3600))
            if iconSize + 3 + (lv.label:GetTextWidth() or 0) <= inner then break end
            fs = fs - 1
        end
        lv.fitFor, lv.fontSize = size, fs
    end
    lv.label:SetFont(NWUI.FB .. "|" .. lv.fontSize .. "|soft-shadow-thick")
    local W, H = math.floor(IMG_W * k + 0.5), math.floor(IMG_H * k + 0.5)
    lv:SetDimensions(W, H)
    -- offset vertical del centro del hexágono respecto al centro del control
    local dy = (HEX_CY - IMG_H / 2) * k

    local level = GetUnitLevel("player")
    local isCP = IsUnitChampion("player") or level >= GetMaxLevel()
    lv.icon:ClearAnchors()
    lv.label:ClearAnchors()
    if isCP then
        lv.label:SetText(ZO_CommaDelimitNumber(GetPlayerChampionPointsEarned()))
        lv.icon:SetHidden(false)
        local tw = lv.label:GetTextWidth() or 0
        local contentW = iconSize + 3 + tw
        lv.icon:SetAnchor(LEFT, lv, CENTER, -contentW / 2, dy)
        lv.label:SetAnchor(LEFT, lv.icon, RIGHT, 3, 0)
    else
        lv.label:SetText(tostring(level))
        lv.icon:SetHidden(true)
        lv.label:SetAnchor(CENTER, lv, CENTER, 0, dy)
    end
end

-- =====================================================================
-- Barra de experiencia: fina, dorada, con un marco del mismo estilo que la
-- placa del nivel (textures/xp_marco.dds: punta izq. | tramo | punta der.).
-- Muestra lo que falta para el siguiente nivel o, con Campeón, para el
-- siguiente punto de Campeón. El relleno lleva un degradado que se desvanece
-- a la izquierda y es dorado brillante en la punta.
-- =====================================================================
local XP_TEX = "NWInterfazPCConsole/textures/xp_marco.dds"
local XP_H, XP_CAP, XP_BAR = 8, 4, 3   -- alto del marco, ancho de cada punta, alto de la barra
local XP_GAP = 3                       -- separación arriba (salud) y abajo (placa)

local function XPProgress()
    local level = GetUnitLevel("player") or 1
    if IsUnitChampion("player") or level >= GetMaxLevel() then
        local cp = GetPlayerChampionPointsEarned()
        local cur = GetPlayerChampionXP()
        local max = GetNumChampionXPInChampionPoint(cp)
        if not max or max <= 0 then return 1 end
        return zo_clamp(cur / max, 0, 1)
    end
    local cur, max = GetUnitXP("player"), GetUnitXPMax("player")
    if not max or max <= 0 then return 0 end
    return zo_clamp(cur / max, 0, 1)
end
HUD.XPProgress = XPProgress

function HUD.CreateXP(g)
    local xp = WM:CreateControl("NWUIC_HUD_XP", g, CT_CONTROL)
    local function piece(u0, u1)
        local t = NWUI.Tex(xp, nil, 0)
        t:SetTexture(XP_TEX)
        t:SetTextureCoords(u0, u1, 0, 1)
        return t
    end
    xp.left  = piece(0, 16 / 64)
    xp.mid   = piece(30 / 64, 34 / 64)
    xp.right = piece(48 / 64, 1)
    xp.track = NWUI.Tex(xp, {0.09, 0.08, 0.06, 1}, 1)
    xp.fill  = NWUI.Tex(xp, nil, 2)
    xp.tip   = NWUI.Tex(xp, {1, 0.94, 0.78, 1}, 3)
    xp.shown, xp.target = 0, 0
    HUD.xp = xp
end

local function SetXPFill(p)
    local xp = HUD.xp
    xp.shown = p
    local g = HUD.barsGroup
    local w = math.max(0, ((g and g:GetWidth()) or 0) - 2 * XP_CAP)
    local fw = math.floor(w * p + 0.5)
    xp.fill:SetHidden(fw < 1)
    xp.tip:SetHidden(fw < 3)
    xp.fill:SetWidth(math.max(1, fw))
end

local function XPStep()
    local xp = HUD.xp
    local now = GetFrameTimeMilliseconds()
    local t = zo_clamp((now - xp.t0) / 350, 0, 1)
    local e = 1 - (1 - t) * (1 - t)
    SetXPFill(xp.from + (xp.target - xp.from) * e)
    if t >= 1 then EVENT_MANAGER:UnregisterForUpdate("NWUIC_HUD_XPAnim") end
end

function HUD.UpdateXP(instant)
    local xp = HUD.xp
    if not xp then return end
    local p = XPProgress()
    xp.target = p
    if instant or p < xp.shown or xp:IsHidden() then
        EVENT_MANAGER:UnregisterForUpdate("NWUIC_HUD_XPAnim")
        SetXPFill(p)
        return
    end
    xp.from, xp.t0 = xp.shown, GetFrameTimeMilliseconds()
    EVENT_MANAGER:RegisterForUpdate("NWUIC_HUD_XPAnim", 0, XPStep)
end

function HUD.LayoutXP()
    local xp, g, lv = HUD.xp, HUD.barsGroup, HUD.level
    if not (xp and g) then return end
    local s = NWUI.sv.hud
    local on = s.showXP ~= false
    xp:SetHidden(not on)
    xp:ClearAnchors()
    -- el panel oscuro de las barras sobresale 2 px: la separación se mide desde él
    xp:SetAnchor(TOPLEFT, g, BOTTOMLEFT, 0, 2 + XP_GAP)
    xp:SetAnchor(TOPRIGHT, g, BOTTOMRIGHT, 0, 2 + XP_GAP)
    xp:SetHeight(XP_H)
    xp.left:ClearAnchors();  xp.left:SetAnchor(TOPLEFT, xp, TOPLEFT, 0, 0);  xp.left:SetDimensions(XP_CAP, XP_H)
    xp.right:ClearAnchors(); xp.right:SetAnchor(TOPRIGHT, xp, TOPRIGHT, 0, 0); xp.right:SetDimensions(XP_CAP, XP_H)
    xp.mid:ClearAnchors()
    xp.mid:SetAnchor(TOPLEFT, xp.left, TOPRIGHT, 0, 0)
    xp.mid:SetAnchor(BOTTOMRIGHT, xp.right, BOTTOMLEFT, 0, 0)
    local inset = XP_CAP
    xp.track:ClearAnchors()
    xp.track:SetAnchor(LEFT, xp, LEFT, inset, 0)
    xp.track:SetAnchor(RIGHT, xp, RIGHT, -inset, 0)
    xp.track:SetHeight(XP_BAR)
    xp.fill:ClearAnchors()
    xp.fill:SetAnchor(TOPLEFT, xp.track, TOPLEFT, 0, 0)
    xp.fill:SetHeight(XP_BAR)
    -- degradado horizontal: izquierda casi transparente, punta dorada
    NWUI.SetColor(xp.fill, {0.94, 0.80, 0.47, 1})
    if xp.fill.SetGradientColors and ORIENTATION_HORIZONTAL then
        xp.fill:SetGradientColors(ORIENTATION_HORIZONTAL, 0.43, 0.31, 0.16, 0.16, 0.94, 0.80, 0.47, 1)
    end
    xp.tip:ClearAnchors()
    xp.tip:SetAnchor(TOPRIGHT, xp.fill, TOPRIGHT, 0, 0)
    xp.tip:SetDimensions(2, XP_BAR)
    -- la placa del nivel cuelga debajo, con la misma separación
    if lv then
        lv:ClearAnchors()
        if on then
            lv:SetAnchor(TOP, xp, BOTTOM, 0, XP_GAP)
        else
            lv:SetAnchor(TOP, g, BOTTOM, 0, 2 + XP_GAP)
        end
    end
    HUD.UpdateXP(true)
end

-- =====================================================================
-- Botones nativos: localizar y aplanar (sin marcos)
-- =====================================================================
local function SlotObj(n)
    local b = ZO_ActionBar_GetButton(n)
    if b and b.slot then return b end
end

local function SlotCtrl(n)
    local b = SlotObj(n)
    if b then return b.slot end
    return _G["ActionButton" .. n]
end

local function QuickslotCtrl()
    if QuickslotButton then return QuickslotButton end
    local n = (ACTION_BAR_FIRST_UTILITY_BAR_SLOT or 8) + 1
    return _G["ActionButton" .. n]
end
HUD.QuickslotCtrl = QuickslotCtrl

-- Marco plano (línea gris oscura) alrededor de un botón, dibujado en la capa
-- del HUD y ANCLADO a sus bordes: si cambias el tamaño, el marco lo sigue.
local ICON_BORDER = {0.30, 0.30, 0.32, 1}
local frames = {}

local function FrameFor(target, inset)
    if not (target and HUD.tlw) then return end
    inset = inset or 0
    local f = frames[target]
    if not f then
        f = WM:CreateControl(NWUI.UID("NWUIC_IconFrame"), HUD.tlw, CT_CONTROL)
        f.edges = {}
        for i = 1, 4 do f.edges[i] = NWUI.Tex(f, ICON_BORDER, 1) end
        frames[target] = f
    end
    local t = NWUI.sv.hud.iconBorder or 2
    local e = f.edges
    f:ClearAnchors()
    f:SetAnchor(TOPLEFT, target, TOPLEFT, inset - t, inset - t)
    f:SetAnchor(BOTTOMRIGHT, target, BOTTOMRIGHT, t - inset, t - inset)
    for _, edge in ipairs(e) do edge:ClearAnchors(); NWUI.SetColor(edge, ICON_BORDER) end
    e[1]:SetAnchor(TOPLEFT, f, TOPLEFT, 0, 0);       e[1]:SetAnchor(TOPRIGHT, f, TOPRIGHT, 0, 0);       e[1]:SetHeight(t)
    e[2]:SetAnchor(BOTTOMLEFT, f, BOTTOMLEFT, 0, 0); e[2]:SetAnchor(BOTTOMRIGHT, f, BOTTOMRIGHT, 0, 0); e[2]:SetHeight(t)
    e[3]:SetAnchor(TOPLEFT, f, TOPLEFT, 0, 0);       e[3]:SetAnchor(BOTTOMLEFT, f, BOTTOMLEFT, 0, 0);   e[3]:SetWidth(t)
    e[4]:SetAnchor(TOPRIGHT, f, TOPRIGHT, 0, 0);     e[4]:SetAnchor(BOTTOMRIGHT, f, BOTTOMRIGHT, 0, 0); e[4]:SetWidth(t)
    f:SetHidden(t <= 0)
    return f
end
HUD.FrameFor = FrameFor

-- Quita los marcos del juego y de Bandits UI que se veían desfasados al agrandar
local function Flatten(c, obj)
    if not (c and NWUI.sv.hud.flatAbilities) then return end
    local btn = (obj and obj.button) or (c.GetNamedChild and c:GetNamedChild("Button"))
    if btn then
        btn:SetNormalTexture("")
        btn:SetPressedTexture("")
    end
    if c.GetNamedChild then
        -- "Backdrop": marco de los botones en modo mando
        -- "FillAnimationLeft/Right": relleno de la definitiva del modo mando, que
        -- se sale 37 px a cada lado del botón y taparía la habilidad de al lado
        for _, suffix in ipairs({ "Frame", "Border", "Edge", "Backdrop", "FillAnimationLeft", "FillAnimationRight" }) do
            local f = c:GetNamedChild(suffix)
            if f and f.SetAlpha then f:SetAlpha(0) end
        end
        local ic = c:GetNamedChild("IconControl") -- marco de Bandits UI
        if ic then
            if ic.SetEdgeColor then ic:SetEdgeColor(0, 0, 0, 0) end
            if ic.SetCenterColor then ic:SetCenterColor(0, 0, 0, 0) end
        end
    end
    -- antiguos bordes internos (versión 1.1): se ocultan
    if type(c.nwuiEdges) == "table" then
        for _, e in ipairs(c.nwuiEdges) do e:SetHidden(true) end
    end
end

-- Icono real del botón (el botón tiene margen alrededor del icono: el marco
-- se dibuja pegado al icono para que el cuadro sea más chico)
local function IconOf(c, b)
    -- ActionButton guarda su icono en .icon (esoui/ingame/actionbar/actionbutton.lua)
    return (b and b.icon) or c:GetNamedChild("Icon") or c
end
HUD.IconOf = IconOf

-- Margen entre el borde del botón y su icono, como fracción del tamaño.
-- Se mide una vez (fuera del giro de cambio de barra, que encoge el icono)
-- y se recuerda; 0 si todavía no se puede medir.
local insetCache = setmetatable({}, { __mode = "k" })
local function IconInset(c, b)
    if not c then return 0 end
    if insetCache[c] then return insetCache[c] end
    local ic = IconOf(c, b)
    if ic == c then return 0 end
    local cw, iw, ih = c:GetWidth(), ic:GetWidth(), ic:GetHeight()
    if cw <= 0 or iw <= 0 or iw > cw or math.abs(iw - ih) > 1 then return 0 end -- icono girando: no medir
    local r = (cw - iw) / (2 * cw)
    if r > 0.2 then return 0 end
    if not (HUD.swap and HUD.swap.t0) then insetCache[c] = r end
    return r
end
HUD.IconInset = IconInset

function HUD.FlattenAll()
    for n = 3, 8 do
        local b = SlotObj(n)
        local c = b and b.slot or _G["ActionButton" .. n]
        Flatten(c, b)
        if NWUI.sv.hud.moveActionBar and c then
            local size = (n == 8) and NWUI.sv.hud.ultSize or NWUI.sv.hud.abilitySize
            FrameFor(c, IconInset(c, b) * size)
        end
    end
    -- el botón del objeto activo ya no se ve (la selección está en la fila)
    Flatten(QuickslotCtrl())
end

-- =====================================================================
-- Al morir, el juego oculta su barra de habilidades (está en la lista de
-- fragmentos que no se ven estando muerto). Los marcos del addon son
-- propios y se quedaban vacíos: mientras estás muerto se dibujan dentro los
-- mismos iconos (y teclas) con las texturas del juego. No se toca la barra
-- del juego. Al revivir se quitan y vuelve a verse la del juego.
-- =====================================================================
local function DeadParts(f)
    if not f.deadIcon then
        f.deadIcon = NWUI.Tex(f, nil, 0)
        f.deadKey = NWUI.Label(f, F.key, C.text, "")
        f.deadCount = NWUI.Label(f, F.count, C.text, "")
    end
    local t = NWUI.sv.hud.iconBorder or 2
    f.deadIcon:ClearAnchors()
    f.deadIcon:SetAnchor(TOPLEFT, f, TOPLEFT, t, t)
    f.deadIcon:SetAnchor(BOTTOMRIGHT, f, BOTTOMRIGHT, -t, -t)
    f.deadKey:ClearAnchors()
    f.deadKey:SetAnchor(TOP, f, BOTTOM, 0, 1)
    f.deadCount:ClearAnchors()
    f.deadCount:SetAnchor(BOTTOMRIGHT, f, BOTTOMRIGHT, -t - 2, -t + 1)
end

local function ShowDead(f, tex, key, count)
    DeadParts(f)
    local has = tex ~= nil and tex ~= ""
    f.deadIcon:SetTexture(has and tex or "")
    f.deadIcon:SetHidden(not has)
    f.deadKey:SetText(key or "")
    f.deadKey:SetHidden(not (has and key and key ~= ""))
    f.deadCount:SetText((count and count > 0) and tostring(count) or "")
    f.deadCount:SetHidden(not (has and count and count > 0))
end

local function HideDead(f)
    if f and f.deadIcon then
        f.deadIcon:SetHidden(true)
        f.deadKey:SetHidden(true)
        f.deadCount:SetHidden(true)
    end
end

function HUD.UpdateDeadIcons()
    if not HUD.tlw then return end
    local dead = IsUnitDead("player") and NWUI.sv.hud.moveActionBar
    local hotbar = GetActiveHotbarCategory()
    for n = 3, 8 do
        local b = SlotObj(n)
        local c = b and b.slot or _G["ActionButton" .. n]
        local f = c and frames[c]
        if f then
            if dead then
                local key = b and b.buttonText and b.buttonText:GetText() or nil
                ShowDead(f, GetSlotTexture(n, hotbar), key)
            else
                HideDead(f)
            end
        end
    end
    local q = QuickslotCtrl()
    local f = q and frames[q]
    if f then
        if dead then
            local slot = GetCurrentQuickslot()
            local cat = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
            ShowDead(f, GetSlotTexture(slot, cat), nil, GetSlotItemCount(slot, cat))
        else
            HideDead(f)
        end
    end
end

-- =====================================================================
-- Icono del tipo de arma: diseño propio (estilo New World con armas de ESO)
-- dentro del recuadro rectangular con degradado, línea y muesca.
-- Con dos armas distintas de una mano manda la de la mano derecha (ranura
-- principal). Con escudo, siempre "espada y escudo". Una sola arma de una
-- mano usa el icono doble de su tipo.
-- =====================================================================
local TEX = "NWInterfazPCConsole/textures/"
local WB_BG = TEX .. "nw_arma_fondo.dds"
local WB_U, WB_V = 0.6875, 0.71875           -- zona usada de la textura del recuadro
local WB_RATIO = 88 / 46                      -- ancho / alto del recuadro
local WB_GROW = 56 / 46                       -- recuadro activo: 56 px de alto por cada 46 del marco
local WB_GAP = 6                              -- separación hasta la habilidad 1
local WB_RESERVE = 8                          -- hueco que reservaba 1.4.1 (las habilidades no se mueven)
-- zona del icono en unidades del recuadro de 88 × 46: ancho, alto y borde derecho
local ZONE_ACTIVE = { 72, 40, 77 }
local ZONE_BACK = { 64, 34, 70 }
local ICON_FADE_MS = 120                      -- fundido del icono al cambiar de barra
local SIDE_GAP = 32                           -- separación de los bloques a las barras
-- archivo, coordenadas usadas (u, v) y proporción ancho/alto del dibujo
local WEAPON_TEX = {
    doble_espada    = { 1.0, 0.5703125, 1.7534 },
    doble_hacha     = { 1.0, 0.734375,  1.3617 },
    doble_mazo      = { 1.0, 0.60546875, 1.6516 },
    doble_daga      = { 1.0, 0.83203125, 1.2019 },
    escudo_y_espada = { 1.0, 0.59375,   1.6842 },
    mandoble        = { 1.0, 0.58984375, 1.6954 },
    hacha_2_manos   = { 1.0, 0.64453125, 1.5515 },
    mazo_2_manos    = { 1.0, 0.5546875, 1.8028 },
    arco            = { 1.0, 0.625,     1.6 },
    baston          = { 1.0, 0.609375,  1.6410 },
}
local ONE_HAND = {
    [WEAPONTYPE_SWORD]  = "doble_espada",
    [WEAPONTYPE_AXE]    = "doble_hacha",
    [WEAPONTYPE_HAMMER] = "doble_mazo",
    [WEAPONTYPE_DAGGER] = "doble_daga",
}
local OTHER = {
    [WEAPONTYPE_TWO_HANDED_SWORD]  = "mandoble",
    [WEAPONTYPE_TWO_HANDED_AXE]    = "hacha_2_manos",
    [WEAPONTYPE_TWO_HANDED_HAMMER] = "mazo_2_manos",
    [WEAPONTYPE_BOW]               = "arco",
    [WEAPONTYPE_FIRE_STAFF]        = "baston",
    [WEAPONTYPE_FROST_STAFF]       = "baston",
    [WEAPONTYPE_LIGHTNING_STAFF]   = "baston",
    [WEAPONTYPE_HEALING_STAFF]     = "baston",
}
HUD.WEAPON_TEX = WEAPON_TEX

local function PairSlots(pair)
    if pair == ACTIVE_WEAPON_PAIR_BACKUP then
        return EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF
    end
    return EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND
end

local function WeaponTypeAt(slot)
    local t = GetItemWeaponType(BAG_WORN, slot)
    if t ~= WEAPONTYPE_NONE then return t end
end

-- mt: tipo en la mano derecha (principal); ot: en la mano izquierda
local function ComputeIcon(mt, ot)
    if ot == WEAPONTYPE_SHIELD then return "escudo_y_espada" end
    if mt then return ONE_HAND[mt] or OTHER[mt] end
    if ot then return ONE_HAND[ot] or OTHER[ot] end
end
HUD.ComputeIcon = ComputeIcon

local function HasWorn(slot)
    return HasItemInSlot(BAG_WORN, slot)
end

-- Mientras el juego cambia de armas puede informar "sin arma" un instante;
-- se guarda el último icono bueno de cada par y solo se quita si de verdad
-- no hay nada equipado en esas manos.
local iconCache = {}
HUD.iconCache = iconCache
function HUD.WeaponIcons(pair)
    local mainSlot, offSlot = PairSlots(pair)
    local key = ComputeIcon(WeaponTypeAt(mainSlot), WeaponTypeAt(offSlot))
    if key then
        iconCache[pair] = key
        return key
    end
    if not HasWorn(mainSlot) and not HasWorn(offSlot) then
        iconCache[pair] = nil
        return nil
    end
    return iconCache[pair]
end

local function ActivePair()
    return (GetActiveWeaponPairInfo())
end

local function OtherPair(p)
    return p == ACTIVE_WEAPON_PAIR_BACKUP and ACTIVE_WEAPON_PAIR_MAIN or ACTIVE_WEAPON_PAIR_BACKUP
end

-- Categoría de la barra inactiva (la del otro par de armas)
local function InactiveCategory()
    local prim, back = HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP
    local act = GetActiveHotbarCategory()
    if act == prim then return back end
    if act == back then return prim end
    -- hombre lobo / sobrecarga: se muestra la barra del par de armas actual
    return ActivePair() == ACTIVE_WEAPON_PAIR_BACKUP and back or prim
end

local function WeaponBox(parent, name, zone)
    local c = WM:CreateControl(name, parent, CT_CONTROL)
    c.zone = zone
    c.bg = NWUI.Tex(c, nil, 0)
    c.bg:SetTexture(WB_BG)
    c.bg:SetTextureCoords(0, WB_U, 0, WB_V)
    c.bg:SetAnchorFill(c)
    c.icon = NWUI.Tex(c, nil, 3)
    return c
end

-- Coloca el icono en su zona (medidas en un recuadro de 88 × 46, a escala),
-- alineado a la derecha junto a la muesca.
local function PlaceWeaponIcon(c, key)
    local t = WEAPON_TEX[key]
    if not t then return end
    local H = c:GetHeight()
    if c.cKey == key and c.cH == H then return end   -- ya está puesto
    c.cKey, c.cH = key, H
    local s = H / 46
    local z = c.zone or ZONE_BACK
    local zw, zh = z[1] * s, z[2] * s
    local h = zh
    local w = h * t[3]
    if w > zw then w = zw; h = w / t[3] end
    c.icon:SetTexture(TEX .. "nw_arma_" .. key .. ".dds")
    c.icon:SetTextureCoords(0, t[1], 0, t[2])
    c.icon:SetDimensions(w, h)
    c.icon:ClearAnchors()
    c.icon:SetAnchor(RIGHT, c, LEFT, z[3] * s, 0)
end

local function SetWeaponBox(c, pair)
    if not c then return end
    local key = HUD.WeaponIcons(pair)
    if not key then
        -- sin dato ahora mismo: se conserva lo que ya se mostraba, salvo que
        -- de verdad no haya armas equipadas en ese par
        local m, o = PairSlots(pair)
        if c.lastIcon and (HasWorn(m) or HasWorn(o)) then key = c.lastIcon end
    end
    c.lastIcon = key
    -- estado propio: IsHidden() del juego también dice "oculto" cuando la
    -- ventana padre lo está (al abrir el inventario), y no sirve para decidir
    c.hasIcon = key ~= nil
    c.icon:SetHidden(not key)
    if key then PlaceWeaponIcon(c, key) end
end

-- Solo el icono del arma activa (rápido y aislado: si otra parte falla, este
-- se sigue actualizando)
function HUD.RefreshWeaponBox()
    local wb = HUD.weaponBox
    if not wb then return end
    local s = NWUI.sv.hud
    SetWeaponBox(wb, ActivePair())
    local ours = s.moveActionBar
    wb:SetHidden(not (ours and s.weaponIcon ~= false and wb.hasIcon))
    if not (HUD.swap and HUD.swap.t0) then wb:SetScale(1); wb:SetAlpha(1) end
end

-- =====================================================================
-- Barra inactiva (arriba, más chica) — solo dibujo, no se puede pulsar
-- =====================================================================
local BACK_SCALE = 0.62
local BACK_GAP   = 6     -- separación vertical entre barra inactiva y activa

local function CreateBackSlot(parent, i)
    local c = WM:CreateControl("NWUIC_BackSlot" .. i, parent, CT_CONTROL)
    c.bg = NWUI.Tex(c, {0.03, 0.03, 0.03, 0.82}, 0)
    c.bg:SetAnchorFill(c)
    c.icon = NWUI.Tex(c, nil, 2)
    c.edges = select(2, NWUI.EdgeBox(c, {0, 0, 0, 0}, ICON_BORDER, NWUI.LinePx(1)))
    return c
end

local function NewSweep(parent)
    local cd = WM:CreateControl(NWUI.UID("NWUIC_Sweep"), parent, CT_COOLDOWN)
    cd:SetFillColor(0, 0, 0, 0.78)
    cd:SetDrawLevel(9)
    cd:SetHidden(true)
    return cd
end

local UpdateBackBarRaw
function HUD.UpdateBackBar()
    UpdateBackBarRaw()
    HUD.lastBackT = GetFrameTimeMilliseconds()
end

UpdateBackBarRaw = function()
    local r = HUD.backRow
    if not r then return end
    local s = NWUI.sv.hud
    local cat = InactiveCategory()
    local any = false
    for i, c in ipairs(r.slots) do
        local n = i + 2
        local tex = GetSlotTexture(n, cat)
        if type(tex) == "string" and tex ~= "" then
            if c.cTex ~= tex then c.cTex = tex; c.icon:SetTexture(tex) end
            c.icon:SetHidden(false)
            any = true
        else
            c.icon:SetHidden(true)
        end
    end
    SetWeaponBox(r.weapon, OtherPair(ActivePair()))
    if not any and r.weapon.hasIcon then any = true end
    local ours = s.moveActionBar
    local hide = not (ours and s.backBar ~= false and any)
    r:SetHidden(hide)
    r.weapon:SetHidden(hide)
    if not (HUD.swap and HUD.swap.t0) then r:SetScale(1); r:SetAlpha(1) end
    HUD.RefreshWeaponBox()
end

function HUD.LayoutBackBar()
    local s = NWUI.sv.hud
    local r, h = HUD.backRow, HUD.abilities
    if not (r and h) then return end
    local sz, usz, gap = s.abilitySize, s.ultSize, s.abilityGap
    local bsz = math.floor(sz * BACK_SCALE + 0.5)
    local busz = math.floor(usz * BACK_SCALE + 0.5)
    local bgap = math.max(2, math.floor(gap * BACK_SCALE + 0.5))
    local bww = math.floor(bsz * WB_RATIO + 0.5)
    local W = bww + bsz * 5 + bgap * 6 + bgap + busz
    r:SetDimensions(W, math.max(bsz, busz))
    r.baseX = HUD.rowCenterX or 0
    r:ClearAnchors()
    r:SetAnchor(BOTTOM, h, TOP, r.baseX, -BACK_GAP)
    -- caja del arma inactiva, luego 5 habilidades y la definitiva. La caja va
    -- fuera de la fila (fija en su sitio): no se mueve ni se encoge con la
    -- animación del cambio de barra
    r.weapon:SetDimensions(bww, bsz)
    r.weapon:ClearAnchors()
    r.weapon:SetAnchor(BOTTOMLEFT, h, TOP, r.baseX - W / 2, -BACK_GAP)
    local prev
    for i, c in ipairs(r.slots) do
        local d = (i == 6) and busz or bsz
        c:SetDimensions(d, d)
        c:ClearAnchors()
        if prev then
            c:SetAnchor(BOTTOMLEFT, prev, BOTTOMRIGHT, (i == 6) and bgap * 2 or bgap, 0)
        else
            c:SetAnchor(BOTTOMLEFT, r, BOTTOMLEFT, bww + bgap, 0)
        end
        c.icon:ClearAnchors()
        c.icon:SetAnchor(TOPLEFT, c, TOPLEFT, 1, 1)
        c.icon:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -1, -1)
        prev = c
    end
    -- icono del arma activa, a la izquierda de la primera habilidad
    local wb, first = HUD.weaponBox, SlotCtrl(3)
    if wb then
        local t = s.iconBorder or 2
        local inPx = (first and IconInset(first, SlotObj(3)) or 0) * sz
        -- 56 px de alto por cada 46 del marco de las habilidades; forma de
        -- New World (88:46). Crece hacia el hueco junto a las barras: la fila
        -- de habilidades se queda donde estaba en 1.4.1
        local fh = math.floor(sz - 2 * inPx + 2 * t + 0.5)
        local wh = math.floor(fh * WB_GROW + 0.5)
        local ww = math.floor(wh * WB_RATIO + 0.5)
        wb:SetDimensions(ww, wh)
        HUD.firstIn, HUD.wbW = inPx, ww
        HUD.wbReserve = math.floor(fh * WB_RATIO + 0.5) + WB_RESERVE
        -- anclado a NUESTRO contenedor (no al botón del juego, que el juego
        -- recoloca al abrir y cerrar ventanas): 6 px antes del marco de la
        -- habilidad 1 y alineado arriba con los marcos
        HUD.wbX, HUD.wbY = inPx - t - WB_GAP, -KEY_ROOM - inPx + t + (wh - fh)
        HUD.AnchorWeaponBox()
        if wb.lastIcon then PlaceWeaponIcon(wb, wb.lastIcon) end
    end
    HUD.UpdateBackBar()
end

-- =====================================================================
-- Tiempos de habilidades (propuesta 3 ajustada)
--   Barra activa: es el PROPIO número del juego (ActionButton.timerText),
--   solo cambiado de sitio (abajo, dentro del recuadro), en negrita, blanco
--   y amarillo cuando el juego marca que está por terminar. En los últimos
--   2 s el recuadro brilla en amarillo.
--   Barra inactiva: el número va arriba de cada habilidad, fuera del
--   recuadro. Sale del mismo temporizador del juego (ZO_ActionBarTimer,
--   que guarda cuándo termina en endTimeMS) y se escribe en el mismo
--   momento en que el juego lo actualiza (cada fotograma, solo mientras
--   dura). No hay temporizador propio: mismo tiempo de reacción que el
--   juego, y las teclas no pasan por aquí.
--   Se ven solo con los ajustes del juego: Combate › Temporizadores de la
--   barra de habilidades (y Fila trasera para la barra inactiva).
-- =====================================================================
local TIMER_WHITE = { 1, 1, 1, 1 }
local TIMER_YELLOW = { 1, 0.82, 0.29, 1 }
local TIMER_GLOW_S = 2
local timerButtons = {}   -- botón del juego (barra activa) -> ranura 3..8

local timerFonts = {}
local function TimerFont(size)
    local f = timerFonts[size]
    if not f then f = NWUI.FB .. "|" .. size .. "|thick-outline"; timerFonts[size] = f end
    return f
end

-- el juego da los decimales por debajo de su umbral de "por terminar"
local function TimerText(secs)
    return ZO_FormatTimeShowUnitOverThresholdShowDecimalUnderThreshold(secs, ZO_ONE_MINUTE_IN_SECONDS,
        ZO_EFFECT_EXPIRATION_IMMINENCE_THRESHOLD_S, TIME_FORMAT_STYLE_SHOW_LARGEST_UNIT)
end

local function IsImminent(secs)
    return secs < ZO_EFFECT_EXPIRATION_IMMINENCE_THRESHOLD_S or secs <= TIMER_GLOW_S
end

-- brillo amarillo (latiendo) sobre el recuadro del addon
local function SetTimerGlow(c, on)
    local f = c and frames[c]
    if not f then return end
    if on and not f.glow then
        local g = WM:CreateControl(NWUI.UID("NWUIC_TimerGlow"), f, CT_CONTROL)
        g:SetAnchorFill(f)
        g.edges = {}
        for i = 1, 4 do g.edges[i] = NWUI.Tex(g, TIMER_YELLOW, 3) end
        g.anim = ANIMATION_MANAGER:CreateTimeline()
        local a = g.anim:InsertAnimation(ANIMATION_ALPHA, g)
        a:SetAlphaValues(0.35, 1)
        a:SetDuration(450)
        g.anim:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
        g:SetHidden(true)
        f.glow = g
    end
    local g = f.glow
    if not g then return end
    if on then
        local t = math.max(NWUI.sv.hud.iconBorder or 2, 1) + 1
        local e = g.edges
        for _, edge in ipairs(e) do edge:ClearAnchors() end
        e[1]:SetAnchor(TOPLEFT, g, TOPLEFT, 0, 0);       e[1]:SetAnchor(TOPRIGHT, g, TOPRIGHT, 0, 0);       e[1]:SetHeight(t)
        e[2]:SetAnchor(BOTTOMLEFT, g, BOTTOMLEFT, 0, 0); e[2]:SetAnchor(BOTTOMRIGHT, g, BOTTOMRIGHT, 0, 0); e[2]:SetHeight(t)
        e[3]:SetAnchor(TOPLEFT, g, TOPLEFT, 0, 0);       e[3]:SetAnchor(BOTTOMLEFT, g, BOTTOMLEFT, 0, 0);   e[3]:SetWidth(t)
        e[4]:SetAnchor(TOPRIGHT, g, TOPRIGHT, 0, 0);     e[4]:SetAnchor(BOTTOMRIGHT, g, BOTTOMRIGHT, 0, 0); e[4]:SetWidth(t)
        if g:IsControlHidden() then g:SetHidden(false); g.anim:PlayFromStart() end
    elseif not g:IsControlHidden() then
        g.anim:Stop()
        g:SetHidden(true)
    end
end

local function AnchorTimerText(b)
    local n = timerButtons[b]
    if not (n and b.timerText) then return end
    b.timerText:ClearAnchors()
    b.timerText:SetAnchor(BOTTOM, IconOf(b.slot, b), BOTTOM, 0, -1)
end

-- Un botón de habilidad que el juego creó o cambió después de colocar los
-- tiempos (al cambiar de barra, por ejemplo): se le da el mismo estilo
local function EnsureTimerButton(b)
    if timerButtons[b] then return true end
    local n = b and b.slot and b.slot.slotNum
    if not (n and n >= 3 and n <= 8 and b.timerText and NWUI.sv.hud.moveActionBar) then return false end
    timerButtons[b] = n
    local s = NWUI.sv.hud
    local sz = (n == 8) and s.ultSize or s.abilitySize
    b.timerText:SetFont(TimerFont(math.max(12, math.floor(sz * 0.36 + 0.5))))
    AnchorTimerText(b)
    return true
end
HUD.EnsureTimerButton = EnsureTimerButton

-- estado del número de la barra activa: 0 nada, 1 blanco, 2 amarillo,
-- 3 amarillo y brillo. Solo se toca algo cuando cambia de estado.
function HUD.TimerState(b, force)
    if not timerButtons[b] then return end
    local state = 0
    if b.endTimeMS and b.showTimer then
        local secs = (b.endTimeMS - GetFrameTimeMilliseconds()) / 1000
        if secs > 0 then
            state = secs <= TIMER_GLOW_S and 3 or (IsImminent(secs) and 2 or 1)
        end
    end
    if state == b.nwTimerState and not force then return end
    b.nwTimerState = state
    if b.timerText then NWUI.SetColor(b.timerText, state >= 2 and TIMER_YELLOW or TIMER_WHITE) end
    SetTimerGlow(b.slot, state == 3)
end

-- Red de seguridad (cada segundo): un número de tiempo que ya terminó no se
-- queda a la vista, y las acumulaciones se vuelven a leer
-- Habilidades que cambian de icono con sus acumulaciones (Latigazo de
-- poder, etc.): a veces el botón del juego se quedaba con el icono de antes
-- al acabarse. Si el icono del botón no es el que da el juego para esa
-- casilla (GetSlotTexture, el mismo que pone el juego), se pone el bueno.
-- Una comparación de texto por casilla; no se hace durante el cambio de barra.
function HUD.FixSlotIcons()
    if HUD.swap and HUD.swap.t0 then return end
    local cat = GetActiveHotbarCategory()
    for b, n in pairs(timerButtons) do
        if b.icon and GetSlotType(n, cat) == ACTION_TYPE_ABILITY then
            local tex = GetSlotTexture(n, cat)
            if type(tex) == "string" and tex ~= "" and string.lower(b.icon:GetTextureFileName() or "") ~= string.lower(tex) then
                HUD.iconFixes = (HUD.iconFixes or 0) + 1
                b.icon:SetTexture(tex)
                if b.cooldownIcon then b.cooldownIcon:SetTexture(tex) end
            end
        end
    end
end

function HUD.TimerWatchdog()
    local now = GetFrameTimeMilliseconds()
    for b in pairs(timerButtons) do
        local t = b.timerText
        if t and not t:IsControlHidden() and not (b.showTimer and b.endTimeMS and b.endTimeMS > now) then
            t:SetHidden(true)
            HUD.TimerState(b, true)
        end
    end
    HUD.RefreshBuffStacks()
end

function HUD.StyleTimers()
    local s = NWUI.sv.hud
    if not s.moveActionBar then return end
    for n = 3, 8 do
        local b = SlotObj(n)
        if b and b.timerText then
            timerButtons[b] = n
            local sz = (n == 8) and s.ultSize or s.abilitySize
            b.timerText:SetFont(TimerFont(math.max(12, math.floor(sz * 0.36 + 0.5))))
            AnchorTimerText(b)
            HUD.TimerState(b, true)
            HUD.ProcState(b)
        end
    end
    -- números de la barra inactiva
    local r = HUD.backRow
    if r then
        local bsz = math.floor(s.abilitySize * BACK_SCALE + 0.5)
        local fsize = math.max(11, math.floor(bsz * 0.5 + 0.5))
        local font = TimerFont(fsize)
        -- la caja del texto es más alta que los números: se baja un poco
        -- para que queden cerca del icono, con unos 3 px de aire visibles
        local drop = math.floor(fsize * 0.3 + 0.5)
        for _, c in ipairs(r.slots) do
            if not c.timer then
                c.timer = NWUI.Label(c, font, TIMER_WHITE, "")
                c.timer:SetHidden(true)
            end
            c.timer:SetFont(font)
            c.timer:ClearAnchors()
            c.timer:SetAnchor(BOTTOM, c, TOP, 0, drop)
        end
    end
end

-- Acumulaciones (p. ej. Latigazo fulminante del caballero dragón): el
-- número que el juego da con SetStackCount, en negrita, arriba a la derecha
-- dentro del recuadro, encima de todo. Mismas reglas que el juego: solo con
-- acumulaciones y con los temporizadores del juego activados. El número del
-- juego queda transparente para que no salga doble.
-- Acumulaciones que el juego no manda a la casilla, para todas las clases:
--  1) un efecto del jugador de esa misma habilidad (mismo id o nombre):
--     Determinación despiadada, Concentración siniestra, Armamento ligado...
--  2) un efecto del jugador que la propia descripción de la habilidad nombra:
--     Crux en Tallador del destino o Runas cortantes, Furia hirviente en
--     Latigazo fundido...
--  3) un efecto de esa habilidad puesto por ti en tu objetivo: el sangrado
--     de Trinchar, que se acumula en el enemigo
local descCache = {}
local function DescOf(id)
    local d = descCache[id]
    if not d then
        d = (GetAbilityDescription(id) or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        descCache[id] = d
    end
    return d
end

-- Efectos con acumulaciones de una unidad. En un repaso de todas las
-- casillas se leen UNA vez y sirven para las 6 (antes se leían todos los
-- efectos por cada casilla, hasta 10 veces por segundo en combate).
local buffNames = {}      -- nombre del juego -> nombre limpio
local shared              -- { player = {...}, reticleover = {...} } durante un repaso
local function StackedBuffs(unit)
    local list = shared and shared[unit]
    if list then return list end
    list = {}
    for i = 1, GetNumBuffs(unit) do
        local buffName, _, _, _, stacks, _, _, _, _, _, buffId, _, castByPlayer = GetUnitBuffInfo(unit, i)
        if stacks and stacks > 0 then
            local n = buffNames[buffName]
            if not n then n = zo_strformat(SI_ABILITY_NAME, buffName); buffNames[buffName] = n end
            list[#list + 1] = { id = buffId, name = n, stacks = stacks, mine = castByPlayer }
        end
    end
    if shared then shared[unit] = list end
    return list
end

local function ScanStacks(unit, id, name, desc, mineOnly)
    local byDesc = 0
    for _, e in ipairs(StackedBuffs(unit)) do
        if not mineOnly or e.mine then
            if e.id == id or e.name == name then return e.stacks end
            if desc and byDesc == 0 and #e.name >= 4 and desc:find(e.name, 1, true) then byDesc = e.stacks end
        end
    end
    return byDesc
end

local abilityNames = {}
local function ReadBuffStacks(slotNum)
    local id = GetSlotBoundId(slotNum, GetActiveHotbarCategory())
    if not id or id == 0 then return 0 end
    local name = abilityNames[id]
    if not name then name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id)); abilityNames[id] = name end
    local n = ScanStacks("player", id, name, DescOf(id), false)
    if n > 0 then return n end
    if DoesUnitExist("reticleover") then
        return ScanStacks("reticleover", id, name, nil, true)
    end
    return 0
end
-- en un repaso, cada casilla se busca una vez (la usan el número y el brillo)
local function BuffStacks(slotNum)
    if not shared then return ReadBuffStacks(slotNum) end
    local n = shared[slotNum]
    if not n then n = ReadBuffStacks(slotNum); shared[slotNum] = n end
    return n
end
HUD.BuffStacks = BuffStacks

-- Repasa las acumulaciones de todas las casillas (al cambiar un efecto del
-- jugador o la barra activa)
function HUD.RefreshBuffStacks()
    shared = {}
    for b in pairs(timerButtons) do
        HUD.StackState(b, b.nwGameStack, true)
        HUD.ProcState(b)
    end
    shared = nil
end

function HUD.StackState(b, count, fromBuffs)
    if not EnsureTimerButton(b) then return end
    if not fromBuffs then b.nwGameStack = count or 0 end
    local f = b.slot and frames[b.slot]
    if not f then return end
    if not f.stack then
        -- dentro del propio botón del juego (su ventana se dibuja encima de la
        -- del HUD: colgado del marco, el icono lo tapaba)
        f.stack = NWUI.Label(b.slot, TimerFont(14), TIMER_WHITE, "")
        -- por encima de todo lo del botón, también del brillo que sale
        -- cuando la habilidad está lista
        f.stack:SetDrawTier(DT_HIGH)
        f.stack:SetDrawLayer(DL_OVERLAY)
        f.stack:SetDrawLevel(50)
        f.stack:SetHidden(true)
    end
    local n = timerButtons[b]
    local s = NWUI.sv.hud
    local sz = (n == 8) and s.ultSize or s.abilitySize
    local font = TimerFont(math.max(11, math.floor(sz * 0.3 + 0.5)))
    if f.stack.cFont ~= font then f.stack.cFont = font; f.stack:SetFont(font) end
    local t = s.iconBorder or 2
    if f.stack.cT ~= t then
        f.stack.cT = t
        f.stack:ClearAnchors()
        f.stack:SetAnchor(TOPRIGHT, f, TOPRIGHT, -t - 2, t)
    end
    if b.stackCountText then b.stackCountText:SetAlpha(0) end
    -- el número del juego solo mientras el juego lo muestra (si lo deja de
    -- mostrar, el nuestro también se va: no se queda pegado)
    local game = b.stackCountText
    local show = (b.nwGameStack or 0) > 0 and b.showTimer and not (game and game:IsControlHidden())
    if not show then
        -- sin número del juego: el de las pilas del efecto, si lo hay
        count = BuffStacks(timerButtons[b])
        show = count > 0
    else
        count = b.nwGameStack
    end
    if show then
        f.stack:SetText(tostring(count))
        f.stack:SetHidden(false)
    else
        f.stack:SetHidden(true)
    end
    -- con acumulaciones nuevas (o sin ellas) el brillo se revisa al momento
    if not fromBuffs then HUD.ProcState(b) end
end

-- Habilidades que cambian al llegar a sus acumulaciones o al activarse
-- (Latigazo fulminante con 3 de furia, Fragmentos de cristal, etc.): es el
-- efecto del propio juego (ActionButton:UpdateActivationHighlight, que
-- decide con ActionSlotHasActivationHighlight y usa la animación que da
-- GetSlotTexture). Vale para TODAS las clases sin listas propias: el juego
-- dice cuándo y cuál. Se copia tal cual (misma textura, 64 cuadros a 30
-- por segundo) encima del icono, en la capa del addon, y el del juego queda
-- transparente para que no salga doble. Los iconos que se reemplazan
-- (p. ej. Concentración sombría -> Voluntad del asesino) ya los cambia el
-- juego en el propio botón.
-- Habilidades que solo se pueden lanzar del todo al llegar a sus
-- acumulaciones: el brillo de "lista" solo sale con las acumulaciones
-- necesarias (Concentración siniestra y Resolución despiadada 5,
-- Determinación despiadada 4)
local STACK_READY = { [61902] = 5, [61927] = 5, [61919] = 4 }
HUD.STACK_READY = STACK_READY

-- Habilidades que se cargan con acumulaciones (las de todas las clases:
-- Latigazo de poder / volcánico del caballero dragón con sus 5, Armamento
-- ligado, Crux del Arcanista, Furia hirviente...): brillan mientras tienen
-- acumulaciones para usar, aunque el juego no encienda su brillo en la
-- casilla. El brillo es el de la propia habilidad (el que da el juego con
-- GetSlotTexture: el de fuego en las del caballero dragón, etc.). Las de la
-- lista de arriba, solo con las acumulaciones que necesitan.
local DEFAULT_PROC_TEX = "EsoUI/Art/ActionBar/abilityHighlightAnimation.dds"

local function SlotStacks(b, n)
    local g = b.nwGameStack or 0
    if g > 0 and b.showTimer then return g end
    return BuffStacks(n)
end

-- Lo mismo que decide el juego (ActionButton:UpdateActivationHighlight) más
-- las acumulaciones: true = brilla, y la textura del brillo
local function ProcWanted(b, n, src)
    local cat = GetActiveHotbarCategory()
    if GetSlotType(n, cat) ~= ACTION_TYPE_ABILITY then return false end
    if b.useFailure or b.showingCooldown then return false end
    local id = GetSlotBoundId(n, cat)
    local need = STACK_READY[id]
    local stacks = SlotStacks(b, n)
    local game = not src:IsControlHidden() or ActionSlotHasActivationHighlight(n, cat)
    local want
    if need then
        want = stacks >= need
    else
        want = game or stacks > 0
    end
    if not want then return false end
    local tex = not src:IsControlHidden() and src:GetTextureFileName() or nil
    if type(tex) ~= "string" or tex == "" then
        local _, _, anim = GetSlotTexture(n, cat)
        tex = anim
    end
    if type(tex) ~= "string" or tex == "" then tex = DEFAULT_PROC_TEX end
    return true, tex
end

function HUD.ProcState(b)
    local n = timerButtons[b]
    if not n then return end
    local src = b.activationHighlight
    local f = b.slot and frames[b.slot]
    if not (src and f) then return end
    if not f.proc then
        -- dentro del propio botón del juego y por encima de su icono (como el
        -- número de acumulaciones): colgado del marco del addon quedaba
        -- debajo del icono y no se veía
        f.proc = NWUI.Tex(b.slot, nil, 40)
        f.proc:SetDrawTier(DT_HIGH)
        f.proc:SetDrawLayer(DL_OVERLAY)
        f.proc:SetDrawLevel(40)
        f.proc:SetHidden(true)
        -- como en el juego: suma luz (el negro del dibujo no tapa el icono)
        f.proc:SetBlendMode(TEX_BLEND_MODE_ADD)
        f.proc.tl = ANIMATION_MANAGER:CreateTimeline()
        local a = f.proc.tl:InsertAnimation(ANIMATION_TEXTURE, f.proc)
        a:SetImageData(64, 1)
        a:SetFramerate(30)
        f.proc.tl:SetPlaybackType(ANIMATION_PLAYBACK_LOOP, LOOP_INDEFINITELY)
    end
    local p = f.proc
    local t = NWUI.sv.hud.iconBorder or 2
    if p.cT ~= t then
        p.cT = t
        p:ClearAnchors()
        p:SetAnchor(TOPLEFT, f, TOPLEFT, t, t)
        p:SetAnchor(BOTTOMRIGHT, f, BOTTOMRIGHT, -t, -t)
    end
    src:SetAlpha(0)
    local show, tex = ProcWanted(b, n, src)
    if show then
        if p.cTex ~= tex then p.cTex = tex; p:SetTexture(tex) end
        if p:IsControlHidden() then
            p:SetHidden(false)
            p.tl:PlayFromStart()
        elseif not p.tl:IsPlaying() then
            -- visible pero sin moverse: se veía la tira entera, oscura
            p.tl:PlayFromStart()
        end
    elseif not p:IsControlHidden() then
        p.tl:Stop()
        p:SetHidden(true)
    end
end

-- Barra inactiva: se lee el tiempo con las MISMAS funciones y en el MISMO
-- aviso que usa el juego (EVENT_ACTION_SLOT_EFFECT_UPDATE ->
-- GetActionSlotEffectTimeRemaining / Duration de la barra inactiva) y se
-- cuenta cada fotograma solo mientras quede algún tiempo. Se ve con el
-- ajuste del juego "Temporizadores de la barra de habilidades" (no hace
-- falta la fila trasera del juego: el addon ya tiene la suya).
local MIN_SHOWN_MS = 1000   -- igual que el juego: no muestra efectos de menos de 1 s
local backEnd = {}          -- ranura 3..8 -> fin (ms) del efecto en la barra inactiva

local function BackTimersOn()
    local s = NWUI.sv.hud
    return s.moveActionBar and s.backBar ~= false and GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR_TIMERS)
end

local function BackTick()
    local r = HUD.backRow
    local now = GetFrameTimeMilliseconds()
    local any = false
    for n = 3, 8 do
        local c = r and r.slots[n - 2]
        local lbl = c and c.timer
        if lbl then
            local fin = backEnd[n]
            local secs = fin and (fin - now) / 1000
            if not secs or secs <= 0 then
                backEnd[n] = nil
                lbl.cStep = nil
                if not lbl:IsControlHidden() then lbl:SetHidden(true); lbl.cText = nil end
            else
                any = true
                -- el texto solo puede cambiar cada 0,05 s (muestra décimas):
                -- entre medias no se vuelve a armar en cada fotograma
                local step = math.floor(secs * 20)
                if lbl.cStep ~= step then
                    lbl.cStep = step
                    local text = TimerText(secs)
                    if lbl.cText ~= text then lbl.cText = text; lbl:SetText(text) end
                    local yel = IsImminent(secs)
                    if lbl.cYel ~= yel then lbl.cYel = yel; NWUI.SetColor(lbl, yel and TIMER_YELLOW or TIMER_WHITE) end
                    if lbl:IsControlHidden() then lbl:SetHidden(false) end
                end
            end
        end
    end
    if not any then EVENT_MANAGER:UnregisterForUpdate("NWUIC_HUD_BackTimers") end
end
HUD.BackTick = BackTick

-- lee una ranura (o todas) de la barra inactiva
function HUD.ReadBackTimer(n)
    if not BackTimersOn() then
        for k in pairs(backEnd) do backEnd[k] = nil end
        BackTick()
        return
    end
    local cat = InactiveCategory()
    local from, to = n or 3, n or 8
    local now = GetFrameTimeMilliseconds()
    for i = from, to do
        local left = GetActionSlotEffectTimeRemaining(i, cat) or 0
        if left > MIN_SHOWN_MS then backEnd[i] = now + left else backEnd[i] = nil end
    end
    BackTick()
    if next(backEnd) then EVENT_MANAGER:RegisterForUpdate("NWUIC_HUD_BackTimers", 0, BackTick) end
end

-- el juego dibuja su propia fila pequeña de la barra inactiva si tienes la
-- "fila trasera"; el addon ya tiene la suya: la del juego queda transparente
-- (sigue funcionando por dentro)
function HUD.BackTimer(t)
    local s = NWUI.sv.hud
    if t.slot then t.slot:SetAlpha((s.moveActionBar and s.backBar ~= false) and 0 or 1) end
end

function HUD.AnchorWeaponBox()
    local wb, h = HUD.weaponBox, HUD.abilities
    if not (wb and h) then return end
    local dy = (HUD.swap and HUD.swap.dy) or 0
    wb:ClearAnchors()
    wb:SetAnchor(BOTTOMRIGHT, h, BOTTOMLEFT, HUD.wbX or 0, (HUD.wbY or -KEY_ROOM) + dy)
end

-- /nwui pilas: qué habilidades hay en la barra y qué efectos del jugador
-- tienen acumulaciones (para ver por qué una no muestra su número)
function HUD.DiagStacks()
    local out = {}
    local hotbar = GetActiveHotbarCategory()
    local btnOf = {}
    for b, n in pairs(timerButtons) do btnOf[n] = b end
    for n = 3, 8 do
        local id = GetSlotBoundId(n, hotbar)
        if id and id ~= 0 then
            local b = btnOf[n]
            local f = b and b.slot and frames[b.slot]
            local game = b and b.stackCountText
            local _, _, procTex = GetSlotTexture(n, hotbar)
            out[#out + 1] = string.format("casilla %d: %s (id %d) juego=%s%s addon=%s brillo=%s (juego=%s, %s)", n,
                zo_strformat(SI_ABILITY_NAME, GetAbilityName(id)), id, tostring(b and b.nwGameStack or "-"),
                (game and not game:IsHidden()) and "" or " (oculto)",
                (f and f.stack and not f.stack:IsHidden()) and f.stack:GetText() or "-",
                (f and f.proc and not f.proc:IsHidden()) and "sí" or "no",
                tostring(ActionSlotHasActivationHighlight(n, hotbar)),
                tostring(procTex):match("([^/]+)%.dds$") or "-")
        end
    end
    local found = 0
    for i = 1, GetNumBuffs("player") do
        local name, _, _, _, stacks, _, _, _, _, _, id = GetUnitBuffInfo("player", i)
        if stacks and stacks > 0 then
            found = found + 1
            out[#out + 1] = string.format("efecto: %s (id %d) pilas=%d", zo_strformat(SI_ABILITY_NAME, name), id or 0, stacks)
        end
    end
    if found == 0 then out[#out + 1] = "ningún efecto del jugador tiene pilas ahora" end
    if DoesUnitExist("reticleover") then
        for i = 1, GetNumBuffs("reticleover") do
            local name, _, _, _, stacks, _, _, _, _, _, id, _, mine = GetUnitBuffInfo("reticleover", i)
            if stacks and stacks > 0 and mine then
                out[#out + 1] = string.format("en el objetivo: %s (id %d) pilas=%d", zo_strformat(SI_ABILITY_NAME, name), id or 0, stacks)
            end
        end
    end
    return out
end

-- /nwui arma: estado del icono del arma (para encontrar por qué no se ve)
function HUD.DiagWeapon()
    local out, wb = {}, HUD.weaponBox
    local function add(k, v) out[#out + 1] = k .. "=" .. tostring(v) end
    if not wb then return { "sin icono de arma" } end
    add("par", ActivePair())
    add("icono", HUD.WeaponIcons(ActivePair()))
    local function own(c) if c.IsControlHidden then return c:IsControlHidden() end return c:IsHidden() end
    add("oculto", own(wb)); add("conIcono", wb.hasIcon)
    add("alfa", wb:GetAlpha()); add("escala", wb.GetScale and wb:GetScale())
    add("x", wb.GetLeft and math.floor(wb:GetLeft())); add("y", wb.GetTop and math.floor(wb:GetTop()))
    add("tam", wb:GetWidth()); add("hudOculto", HUD.tlw and HUD.tlw:IsHidden())
    add("animando", HUD.swap and HUD.swap.t0 ~= nil)
    local now = GetFrameTimeMilliseconds() or 0
    add("tick", HUD.lastTickT and (now - HUD.lastTickT) or "nunca")
    add("refresco", HUD.lastBackT and (now - HUD.lastBackT) or "nunca")
    local m, o = PairSlots(ActivePair())
    add("tipos", tostring((WeaponTypeAt(m))) .. "/" .. tostring((WeaponTypeAt(o))))
    add("equipado", tostring((HasWorn(m))) .. "/" .. tostring((HasWorn(o))))
    local lines = { table.concat(out, "  ") }
    HUD.RefreshWeaponBox()
    lines[#lines + 1] = "refrescado: oculto=" .. tostring(own(wb))
    return lines
end

-- La flecha del juego que indicaba la barra activa se oculta (la sustituye el
-- icono del arma). Se usa alfa 0 porque el juego la vuelve a mostrar sola.
local function HideSwapArrow()
    ZO_ActionBar1WeaponSwap:SetAlpha(0)
    ZO_ActionBar1WeaponSwapLock:SetAlpha(0)
end
HUD.HideSwapArrow = HideSwapArrow

-- =====================================================================
-- Animación al cambiar de barra/arma
--   - la barra que queda inactiva sube y se encoge hasta su sitio
--   - la nueva barra activa baja un poco y aparece
--   - el icono del arma hace un pequeño "pop"
--   - (versión con barrido) todas las casillas se oscurecen y se van
--     iluminando con un barrido circular en el sentido del reloj
-- =====================================================================
local SWAP_MS = 220
local swap = { t0 = nil, dy = 0 }
HUD.swap = swap

local function EaseOut(x) x = 1 - x; return 1 - x * x * x end

local function ApplyActiveOffset()
    local s = NWUI.sv.hud
    if not s.moveActionBar then return end
    local first, h = SlotCtrl(3), HUD.abilities
    if first and h then
        first:ClearAnchors()
        first:SetAnchor(BOTTOMLEFT, h, BOTTOMLEFT, 0, -KEY_ROOM + (swap.dy or 0))
    end
    HUD.AnchorWeaponBox()
end

local function SetActiveAlpha(a)
    for n = 3, 8 do
        local c = SlotCtrl(n)
        if c and c.SetAlpha then c:SetAlpha(a) end
    end
end

local function SwapStep()
    local r = HUD.backRow
    if not (swap.t0 and r) then return end
    local now = GetFrameTimeMilliseconds() or 0
    local p = math.min(1, math.max(0, (now - swap.t0) / SWAP_MS))
    local e = EaseOut(p)
    -- barra inactiva: parte de la posición/tamaño de la activa
    local k = swap.fromScale + (1 - swap.fromScale) * e
    r:SetScale(k)
    r:ClearAnchors()
    r:SetAnchor(BOTTOM, HUD.abilities, TOP, r.baseX or 0, -BACK_GAP + swap.fromDY * (1 - e))
    r:SetAlpha(0.55 + 0.45 * e)
    -- barra activa: baja desde un poco más arriba y aparece
    swap.dy = -swap.rise * (1 - e)
    ApplyActiveOffset()
    SetActiveAlpha(0.35 + 0.65 * e)
    -- recuadros del arma: fijos; solo el icono nuevo aparece con un fundido
    local wb, bw = HUD.weaponBox, r.weapon
    local fe = math.min(1, math.max(0, (now - swap.t0) / ICON_FADE_MS))
    if wb then wb.icon:SetAlpha(0.25 + 0.75 * fe) end
    if bw then bw.icon:SetAlpha(0.25 + 0.75 * fe) end
    if p >= 1 then
        swap.t0, swap.dy = nil, 0
        r:SetScale(1); r:SetAlpha(1)
        ApplyActiveOffset()
        SetActiveAlpha(1)
        if wb then wb.icon:SetAlpha(1) end
        if bw then bw.icon:SetAlpha(1) end
        EVENT_MANAGER:UnregisterForUpdate("NWUIC_HUD_Swap")
    end
end

-- ---------------------------------------------------------------------
-- Estilo New World: la barra que entra sale de su sitio arriba (pequeña),
-- se ilumina en blanco, baja y crece hasta la fila activa; al llegar el
-- blanco se desvanece y la barra que sale aparece arriba, pequeña.
-- Se dibuja con copias de los iconos (los botones del juego no se escalan)
-- y dura ~0,36 s; solo se actualiza mientras dura.
-- ---------------------------------------------------------------------
local NW_FLY_MS, NW_FADE_MS = 170, 190
local NW_WASH = 0.7                            -- blanco sobre los iconos
local ghost                                    -- copias que vuelan
local flash = setmetatable({}, { __mode = "k" }) -- blanco sobre cada botón

local function Rect(c)
    if not c then return nil end
    local l, t, w, h = c:GetLeft(), c:GetTop(), c:GetWidth(), c:GetHeight()
    if not (l and t and w and h) or w <= 0 or h <= 0 then return nil end
    return { l, t, w, h }
end

local function Lerp(a, b, e) return a + (b - a) * e end

-- Grosor del marco de una copia: de la barra de arriba (1 px) al de la fila
-- activa (el "Borde de los iconos" de los ajustes), para que al llegar sea
-- idéntica al botón del juego con tu diseño
local function GhostBorder(g, th)
    local e = g.edges
    e[1]:SetHeight(th); e[2]:SetHeight(th); e[3]:SetWidth(th); e[4]:SetWidth(th)
    g.icon:ClearAnchors()
    g.icon:SetAnchor(TOPLEFT, g, TOPLEFT, th, th)
    g.icon:SetAnchor(BOTTOMRIGHT, g, BOTTOMRIGHT, -th, -th)
end

local function GhostSlots()
    if ghost then return ghost end
    ghost = {}
    for i = 1, 6 do
        local c = CreateBackSlot(HUD.abilities, "G" .. i)
        c.icon:SetAnchor(TOPLEFT, c, TOPLEFT, 1, 1)
        c.icon:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -1, -1)
        c.wash = NWUI.Tex(c, { 1, 1, 1, 1 }, 4)
        c.wash:SetAnchorFill(c.icon)
        c:SetHidden(true)
        ghost[i] = c
    end
    return ghost
end

local function FlashOf(c)
    local f = flash[c]
    if not f then
        f = NWUI.Tex(c, { 1, 1, 1, 1 }, 15)
        f:SetAnchorFill(IconOf(c))
        f:SetHidden(true)
        flash[c] = f
    end
    return f
end

local function SetNativeAlpha(a)
    for n = 3, 8 do
        local c = SlotCtrl(n)
        if c then
            c:SetAlpha(a)
            if frames[c] then frames[c]:SetAlpha(a) end
        end
    end
end

local function SetFlash(a)
    for n = 3, 8 do
        local c = SlotCtrl(n)
        if c then
            local f = FlashOf(c)
            f:SetAlpha(a)
            f:SetHidden(a <= 0)
        end
    end
end

local function NWEnd()
    swap.t0, swap.nw = nil, nil
    if ghost then for _, g in ipairs(ghost) do g:SetHidden(true) end end
    SetNativeAlpha(1)
    SetFlash(0)
    local r = HUD.backRow
    if r then r:SetScale(1); r:SetAlpha(1) end
    if HUD.weaponBox then HUD.weaponBox.icon:SetAlpha(1) end
    if r and r.weapon then r.weapon.icon:SetAlpha(1) end
    EVENT_MANAGER:UnregisterForUpdate("NWUIC_HUD_Swap")
end

local function NWStep()
    if not (swap.t0 and swap.nw) then return end
    local now = GetFrameTimeMilliseconds() or 0
    local dt = now - swap.t0
    local r = HUD.backRow
    if dt < NW_FLY_MS then
        -- 1) vuela: de la fila de arriba (pequeña) a la activa, en blanco
        local e = EaseOut(math.max(0, dt) / NW_FLY_MS)
        for i, g in ipairs(ghost) do
            local a, b = swap.nw.from[i], swap.nw.to[i]
            if a and b and not g.off then
                g:ClearAnchors()
                g:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, Lerp(a[1], b[1], e), Lerp(a[2], b[2], e))
                g:SetDimensions(Lerp(a[3], b[3], e), Lerp(a[4], b[4], e))
                GhostBorder(g, Lerp(swap.nw.th0, swap.nw.th1, e))
                g:SetHidden(false)
            end
        end
        if r then r:SetAlpha(0) end
    else
        -- 2) ya en su sitio: se quita el blanco y aparece la barra de arriba
        if not swap.nw.landed then
            swap.nw.landed = true
            for _, g in ipairs(ghost) do g:SetHidden(true) end
            SetNativeAlpha(1)
        end
        local e = EaseOut(math.min(1, (dt - NW_FLY_MS) / NW_FADE_MS))
        SetFlash(NW_WASH * (1 - e))
        if r then r:SetAlpha(e) end
        if dt >= NW_FLY_MS + NW_FADE_MS then NWEnd() end
    end
    local fe = math.min(1, math.max(0, dt / ICON_FADE_MS))
    if HUD.weaponBox then HUD.weaponBox.icon:SetAlpha(0.25 + 0.75 * fe) end
    if r and r.weapon then r.weapon.icon:SetAlpha(0.25 + 0.75 * fe) end
end

-- Antes de que la barra inactiva cambie de iconos: dónde estaba cada uno
local function NWStart()
    local r = HUD.backRow
    local g = GhostSlots()
    local from, to = {}, {}
    for i, c in ipairs(r.slots) do
        local n = i + 2
        local native = SlotCtrl(n)
        local icon = native and IconOf(native, SlotObj(n))
        local tex = icon and icon:GetTextureFileName()
        if type(tex) ~= "string" or tex == "" then tex = GetSlotTexture(n, GetActiveHotbarCategory()) end
        from[i] = Rect(c)
        local ir = Rect(icon)
        -- al llegar, el marco de la copia coincide con el del botón
        local t = NWUI.sv.hud.iconBorder or 2
        to[i] = ir and { ir[1] - t, ir[2] - t, ir[3] + 2 * t, ir[4] + 2 * t } or nil
        g[i].off = not (from[i] and to[i] and type(tex) == "string" and tex ~= "")
        if not g[i].off then g[i].icon:SetTexture(tex) end
        g[i].wash:SetAlpha(NW_WASH)
        g[i].icon:SetHidden(g[i].off)
        g[i]:SetHidden(true)
    end
    swap.nw = { from = from, to = to, th0 = NWUI.LinePx(1), th1 = math.max(NWUI.sv.hud.iconBorder or 2, 0) }
    SetNativeAlpha(0)
    SetFlash(NW_WASH)
end
HUD.NWEnd = NWEnd

function HUD.SweepEnabled()
    return NWUI.BUILD_SWEEP == true and NWUI.sv.hud.swapSweep ~= false
end

local sweepRun = 0
local function StartSweeps()
    if not HUD.SweepEnabled() then return end
    local ms = NWUI.sv.hud.swapSweepMs or 1000
    local list = {}
    for n = 3, 8 do
        local c = SlotCtrl(n)
        if c then
            -- el barrido va dentro del propio botón para quedar encima del icono
            local cd = HUD.activeSweeps[c]
            if not cd then
                cd = NewSweep(c)
                if cd then
                    cd:SetDrawLevel(20)
                    cd:SetAnchorFill(IconOf(c))
                end
                HUD.activeSweeps[c] = cd
            end
            if cd then list[#list + 1] = cd end
        end
    end
    for _, c in ipairs(HUD.backRow.slots) do
        if c.sweep then list[#list + 1] = c.sweep end
    end
    for _, cd in ipairs(list) do
        cd:SetHidden(false)
        cd:StartCooldown(ms, ms, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
    end
    -- dos cambios de barra seguidos: solo el último oculta el barrido (antes
    -- el aviso del primero cortaba el del segundo a medias)
    sweepRun = sweepRun + 1
    local run = sweepRun
    zo_callLater(function()
        if run ~= sweepRun then return end
        for _, cd in ipairs(list) do cd:SetHidden(true) end
    end, ms + 30)
end

function HUD.PlaySwap()
    local s = NWUI.sv.hud
    local r = HUD.backRow
    if not (r and HUD.abilities) then return end
    -- un cambio a mitad de otro: el anterior se termina al momento
    if swap.nw then NWEnd() end
    if s.swapAnim ~= false and s.moveActionBar and s.swapNW ~= false and not r:IsHidden() then
        NWStart()
        HUD.UpdateBackBar()
        swap.dy = 0
        ApplyActiveOffset()
        swap.t0 = GetFrameTimeMilliseconds() or 0
        EVENT_MANAGER:RegisterForUpdate("NWUIC_HUD_Swap", 0, NWStep)
        NWStep()
        StartSweeps()
        return
    end
    HUD.UpdateBackBar()
    if s.swapAnim ~= false and s.moveActionBar then
        local sz = s.abilitySize
        local bsz = math.floor(sz * BACK_SCALE + 0.5)
        swap.fromScale = sz / math.max(1, bsz)
        swap.fromDY = BACK_GAP + KEY_ROOM + sz - bsz -- desde la fila activa
        swap.rise = math.floor(sz * 0.35 + 0.5)
        swap.t0 = GetFrameTimeMilliseconds() or 0
        EVENT_MANAGER:RegisterForUpdate("NWUIC_HUD_Swap", 0, SwapStep)
        SwapStep()
    end
    StartSweeps()
end

-- =====================================================================
-- Habilidades (solo tamaño y posición)
-- =====================================================================
function HUD.LayoutAbilities()
    local s = NWUI.sv.hud
    local h = HUD.abilities
    if not h then return end
    local sz, usz, gap = s.abilitySize, s.ultSize, s.abilityGap
    h:SetDimensions(5 * sz + 6 * gap + usz, math.max(sz, usz) + KEY_ROOM)
    HUD.LayoutBackBar()
    if not s.moveActionBar then return end

    -- La separación es el hueco VISIBLE entre los marcos (que van pegados al
    -- icono): se descuenta el margen interno del botón y el grosor del marco.
    local t = s.iconBorder or 2
    local prev, prevIn, firstIn
    local x = 0 -- borde derecho del último botón, medido desde la izquierda del contenedor
    for n = 3, 7 do
        local c = SlotCtrl(n)
        if c then
            c:SetScale(sz / Base())
            c:ClearAnchors()
            local inPx = IconInset(c, SlotObj(n)) * sz
            if prev then
                local off = gap + 2 * t - prevIn - inPx
                c:SetAnchor(BOTTOMLEFT, prev, BOTTOMRIGHT, off, 0)
                x = x + off + sz
            else
                c:SetAnchor(BOTTOMLEFT, h, BOTTOMLEFT, 0, -KEY_ROOM + (swap.dy or 0))
                x, firstIn = sz, inPx
            end
            prev, prevIn = c, inPx
        end
    end
    local ult = SlotCtrl(8)
    local lastIn = prevIn or 0
    if ult and prev then
        ult:SetScale(usz / Base(true))
        ult:ClearAnchors()
        local inPx = IconInset(ult, SlotObj(8)) * usz
        local off = gap * 2 + 2 * t - prevIn - inPx
        ult:SetAnchor(BOTTOMLEFT, prev, BOTTOMRIGHT, off, 0)
        x, lastIn = x + off + usz, inPx
        -- LB + RB de la definitiva (modo mando): juntos debajo del botón,
        -- en el mismo sitio que las teclas de las demás habilidades
        local lk, rk = ult:GetNamedChild("LeftKeybind"), ult:GetNamedChild("RightKeybind")
        if lk and rk then
            lk:ClearAnchors(); rk:ClearAnchors()
            lk:SetDimensions(26, 26); rk:SetDimensions(26, 26)
            lk:SetAnchor(TOPRIGHT, ult, BOTTOM, -1, -4)
            rk:SetAnchor(TOPLEFT, ult, BOTTOM, 1, -4)
        end
    end
    -- ancho real de la fila y su centro visual (de marco a marco)
    if x > 0 then
        h:SetWidth(x)
        local vl, vr = (firstIn or 0) - t, x - lastIn + t
        -- el bloque visible empieza en el recuadro del arma (si se muestra)
        if s.weaponIcon ~= false and HUD.wbW then vl = vl - WB_GAP - HUD.wbW end
        HUD.rowCenterX = (vl + vr) / 2 - x / 2
    end
    HideSwapArrow()
    ZO_ActionBar1KeybindBG:SetHidden(true)
    HUD.FlattenAll()
    HUD.LayoutBackBar()
end

-- =====================================================================
-- Consumibles: 4 recuadros; el activo con borde dorado grueso, su
-- enfriamiento y la tecla debajo de él (sin icono grande encima)
-- =====================================================================
function NWUI.SelectQuickslot(i)
    NWUI.Call("SetCurrentQuickslot", QSlot(i))
end

local function CreateQS(parent, i)
    local c = WM:CreateControl("NWUIC_QS" .. i, parent, CT_CONTROL)
    c.border, c.bg = NWUI.FlatBox(c, C.slotEmpty, ICON_BORDER, 2)
    -- línea negra fina por fuera del borde dorado (solo en el seleccionado)
    c.outline = {}
    for k = 1, 4 do c.outline[k] = NWUI.Tex(c, C.black, 0) end
    local o = c.outline
    o[1]:SetAnchor(BOTTOMLEFT, c, TOPLEFT, -1, 0);    o[1]:SetAnchor(BOTTOMRIGHT, c, TOPRIGHT, 1, 0);    o[1]:SetHeight(1)
    o[2]:SetAnchor(TOPLEFT, c, BOTTOMLEFT, -1, 0);    o[2]:SetAnchor(TOPRIGHT, c, BOTTOMRIGHT, 1, 0);    o[2]:SetHeight(1)
    o[3]:SetAnchor(TOPRIGHT, c, TOPLEFT, 0, 0);       o[3]:SetAnchor(BOTTOMRIGHT, c, BOTTOMLEFT, 0, 0);  o[3]:SetWidth(1)
    o[4]:SetAnchor(TOPLEFT, c, TOPRIGHT, 0, 0);       o[4]:SetAnchor(BOTTOMLEFT, c, BOTTOMRIGHT, 0, 0);  o[4]:SetWidth(1)
    c.icon = NWUI.Tex(c, nil, 3)
    c.icon:SetAnchor(TOPLEFT, c, TOPLEFT, 3, 3)
    c.icon:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -3, -3)
    c.count = NWUI.Label(c, F.count, C.text, "")
    c.count:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -3, 0)
    -- enfriamiento del objeto (antes lo mostraba el icono grande de arriba)
    c.cd = WM:CreateControl("NWUIC_QS" .. i .. "CD", c, CT_COOLDOWN)
    c.cd:SetFillColor(0, 0, 0, 0.78)
    c.cd:SetDrawLevel(4)
    c.cd:SetAnchor(TOPLEFT, c, TOPLEFT, 3, 3)
    c.cd:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -3, -3)
    c.cd:SetHidden(true)
    c.count:SetDrawLevel(5)
    c.index = i
    c:SetMouseEnabled(true)
    c:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then NWUI.SelectQuickslot(self.index) end
    end)
    c:SetHandler("OnMouseEnter", function(self)
        local slot = QSlot(self.index)
        local link = GetSlotItemLink(slot, QS_CAT)
        if link ~= "" then
            InitializeTooltip(ItemTooltip, self, BOTTOM, 0, -6, TOP)
            ItemTooltip:SetLink(link)
        else
            local name = GetSlotName(slot, QS_CAT)
            if name ~= "" then
                InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -6, TOP)
                SetTooltipText(InformationTooltip, zo_strformat("<<1>>", name))
            end
        end
    end)
    c:SetHandler("OnMouseExit", function()
        ClearTooltip(ItemTooltip)
        ClearTooltip(InformationTooltip)
    end)
    return c
end

-- Enfriamiento en el recuadro seleccionado (pociones, etc.)
local cdToken = 0
function HUD.UpdateQSCooldown()
    if not HUD.qsSlots then return end
    local current = GetCurrentQuickslot()
    for i, c in ipairs(HUD.qsSlots) do
        local show = false
        if QSlot(i) == current and not c:IsControlHidden() then
            local remain, duration, global, globalType = GetSlotCooldownInfo(current, QS_CAT)
            -- como el juego (ActionButton:UpdateCooldown): la espera de 1 s
            -- entre habilidades no cuenta; sin esto el objeto se oscurecía
            -- cada vez que lanzabas una habilidad
            if global and not (globalType == ACTION_TYPE_COLLECTIBLE and GetSlotType(current, QS_CAT) == ACTION_TYPE_COLLECTIBLE) then
                duration = 0
            end
            if duration and duration > 0 and remain and remain > 0 then
                show = true
                -- el mismo enfriamiento ya en marcha no se reinicia
                local fin = GetFrameTimeMilliseconds() + remain
                if not (c.cdEnd and math.abs(c.cdEnd - fin) < 100 and c.cdDur == duration) then
                    c.cdEnd, c.cdDur = fin, duration
                    c.cd:StartCooldown(remain, duration, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
                    cdToken = cdToken + 1
                    local token = cdToken
                    zo_callLater(function()
                        if token == cdToken then c.cd:SetHidden(true); c.cdEnd = nil end
                    end, remain + 30)
                end
            end
        end
        if not show then c.cdEnd = nil end
        c.cd:SetHidden(not show)
    end
end

function HUD.UpdateConsumables()
    if not HUD.qsSlots then return end
    local current = GetCurrentQuickslot()
    local sel
    for i, c in ipairs(HUD.qsSlots) do
        local slot = QSlot(i)
        local tex = GetSlotTexture(slot, QS_CAT)
        if tex ~= "" then
            c.icon:SetTexture(tex)
            c.icon:SetHidden(false)
            local count = GetSlotItemCount(slot, QS_CAT)
            if count and count > 0 then
                c.count:SetText(tostring(count))
            elseif count == 0 then
                c.count:SetText("0")
            else
                c.count:SetText("")
            end
            c.icon:SetDesaturation(count == 0 and 1 or 0)
        else
            c.icon:SetHidden(true)
            c.count:SetText("")
        end
        local on = current == slot and not c:IsControlHidden()
        NWUI.SetColor(c.border, on and C.gold or ICON_BORDER)
        local b = on and 3 or 2
        c.bg:ClearAnchors()
        c.bg:SetAnchor(TOPLEFT, c, TOPLEFT, b, b)
        c.bg:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -b, -b)
        for _, e in ipairs(c.outline) do e:SetHidden(not on) end
        if on then sel = c end
    end
    -- la tecla va debajo del seleccionado (o centrada si no hay ninguno)
    if HUD.qsKey then
        HUD.qsKey:ClearAnchors()
        if sel then
            HUD.qsKey:SetAnchor(TOP, sel, BOTTOM, 0, 4)
        else
            HUD.qsKey:SetAnchor(TOP, HUD.qsRow, BOTTOM, 0, 4)
        end
    end
    HUD.UpdateQSCooldown()
    -- Respaldo del recuadro del objeto activo (si no se encontró el botón nativo)
    if HUD.qsCurrent and not HUD.qsCurrent:IsControlHidden() then
        local tex = GetSlotTexture(current, QS_CAT)
        if tex ~= "" then
            HUD.qsCurrent.icon:SetTexture(tex)
            HUD.qsCurrent.icon:SetHidden(false)
            local count = GetSlotItemCount(current, QS_CAT)
            HUD.qsCurrent.count:SetText(count and tostring(count) or "")
        else
            HUD.qsCurrent.icon:SetHidden(true)
            HUD.qsCurrent.count:SetText("")
        end
    end
end

-- Texto de la tecla del objeto rápido, tomado del botón nativo (y se oculta ahí)
-- Oculta SIEMPRE las letras de tecla (Q, Y, etc.) dibujadas sobre los botones
-- de arriba (objeto activo y compañero). Se busca en todo el botón y se vuelve
-- a aplicar periódicamente, porque el juego las redibuja.
local keyCache = {}

local function IsKeyText(t)
    if type(t) ~= "string" or t == "" then return false end
    -- con mando la tecla es un icono (marcas |k ... |k o |t ... |t)
    if t:find("|k", 1, true) or t:find("|t", 1, true) then return true end
    return not t:find("^%s*[%d,%.]+%s*$") and #t <= 14
end

local keyLabels = {}   -- etiquetas ya identificadas como "letra de tecla"

local function HideKeyLabels(btn)
    if not btn then return end
    local function walk(c, depth)
        if depth > 4 then return end
        for i = 1, c:GetNumChildren() do
            local ch = c:GetChild(i)
            if ch then
                if ch:GetType() == CT_LABEL then
                    local t = ch:GetText()
                    if IsKeyText(t) then
                        keyCache[btn] = t
                        keyLabels[ch] = true
                        ch:SetText("")
                    end
                    if keyLabels[ch] then ch:SetAlpha(0) end
                end
                walk(ch, depth + 1)
            end
        end
    end
    walk(btn, 0)
end
HUD.HideKeyLabels = HideKeyLabels

local function QuickslotKeyText(q)
    if q then HideKeyLabels(q) end
    return (q and keyCache[q]) or "Q"
end
-- Tecla asignada a los objetos rápidos (para mostrarla en el inventario)
function HUD.QuickslotKey()
    local t = QuickslotKeyText(QuickslotButton)
    return t ~= "" and t or "Q"
end

-- Botón de la definitiva del compañero (solo existe con un compañero invocado)
local function CompanionCtrl()
    local b = ZO_ActionBar_GetButton(ACTION_BAR_ULTIMATE_SLOT_INDEX + 1, HOTBAR_CATEGORY_COMPANION)
    if b and b.slot and b.slot ~= SlotCtrl(8) then return b.slot end
    return CompanionUltimateButton
end

local function CompanionActive()
    return HasActiveCompanion()
end

-- =====================================================================
-- Estamina de la montura: encima de los objetos rápidos, solo montado
-- =====================================================================
local MOUNT_ICON = "EsoUI/Art/Icons/ServiceMapPins/servicepin_stable.dds"
local MOUNT_H, MOUNT_BAR_H, MOUNT_PCT_W = 22, 10, 36

-- Color: el del aguante de la paleta elegida, o el aguante de otra paleta
function HUD.MountColor()
    local p = NWUI.BAR_PALETTES[NWUI.sv.hud.mountColor or 0]
    return p and p.stamina or NWUI.BarFill("stamina")
end

local function MountOn()
    return NWUI.sv.hud.mountBar ~= false and IsMounted()
end

local function CreateMount(parent)
    local m = WM:CreateControl("NWUIC_HUD_Mount", parent, CT_CONTROL)
    m:SetHeight(MOUNT_H)
    m.icon = NWUI.Tex(m, nil, 2)
    m.icon:SetTexture(MOUNT_ICON)
    m.icon:SetDimensions(MOUNT_H, MOUNT_H)
    m.icon:SetAnchor(LEFT, m, LEFT, 0, 0)
    m.pct = NWUI.Label(m, NWUI.FB .. "|13|soft-shadow-thick", C.text, "")
    m.pct:SetAnchor(RIGHT, m, RIGHT, 0, 0)
    local bar = WM:CreateControl("NWUIC_HUD_MountBar", m, CT_CONTROL)
    bar:SetHeight(MOUNT_BAR_H)
    bar:SetAnchor(LEFT, m.icon, RIGHT, 4, 0)
    bar:SetAnchor(RIGHT, m, RIGHT, -MOUNT_PCT_W, 0)
    m.bar = bar
    m.edge = NWUI.Tex(bar, C.headerLine, 1)
    m.edge:SetAnchorFill(bar)
    m.track = NWUI.Tex(bar, { 0.04, 0.04, 0.05, 1 }, 2)
    m.track:SetAnchor(TOPLEFT, bar, TOPLEFT, 1, 1)
    m.track:SetAnchor(BOTTOMRIGHT, bar, BOTTOMRIGHT, -1, -1)
    m.fill = NWUI.Tex(bar, HUD.MountColor(), 3)
    m.fill:SetAnchor(TOPLEFT, bar, TOPLEFT, 1, 1)
    m.fill:SetHeight(MOUNT_BAR_H - 2)
    m:SetHidden(true)
    return m
end

function HUD.UpdateMount()
    local m = HUD.mount
    if not m then return end
    local on = MountOn()
    m:SetHidden(not on)
    if not on then return end
    local cur, max = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA)
    local pct = (max and max > 0) and zo_clamp((cur or 0) / max, 0, 1) or 0
    NWUI.SetColor(m.fill, HUD.MountColor())
    local w = math.floor((m.bar:GetWidth() - 2) * pct + 0.5)
    m.fill:SetWidth(math.max(0, w))
    m.fill:SetHidden(w <= 0)
    m.pct:SetText(string.format("%d%%", math.floor(pct * 100 + 0.5)))
end

function HUD.LayoutConsumables()
    local s = NWUI.sv.hud
    local h = HUD.consumables
    if not h then return end
    local n = s.consumablesEnabled and s.consumableCount or 0
    local sz, gap, cur = s.consumableSize, 4, s.quickslotSize
    local rowW = math.max(1, n * (sz + gap) - gap)
    local W = math.max(rowW, cur)
    h:SetDimensions(W, cur + 6 + sz + 4 + KEY_ROOM)

    local row = HUD.qsRow
    row:ClearAnchors()
    row:SetDimensions(rowW, sz)
    row:SetAnchor(BOTTOM, h, BOTTOM, 0, -KEY_ROOM)
    for i = 1, QS_MAX do
        local c = HUD.qsSlots[i]
        if i <= n then
            c:SetHidden(false)
            c:SetDimensions(sz, sz)
            c:ClearAnchors()
            c:SetAnchor(TOPLEFT, row, TOPLEFT, (i - 1) * (sz + gap), 0)
        else
            c:SetHidden(true)
        end
    end

    -- montura: centrada encima de la fila, del ancho de los objetos rápidos
    local m = HUD.mount
    local mountUp = 0
    if m then
        m:ClearAnchors()
        m:SetWidth(math.max(rowW, 150))
        m:SetAnchor(BOTTOM, row, TOP, 0, -5)
        if MountOn() then mountUp = MOUNT_H + 4 end
    end

    local q = QuickslotCtrl()
    local useNative = q and s.moveActionBar
    local comp = CompanionCtrl()
    local withComp = useNative and comp and CompanionActive()
    HUD.qsCurrent:SetHidden(true)
    if useNative then
        -- El botón del objeto activo del juego sigue ahí (la tecla funciona
        -- igual: la gestiona el juego), pero invisible y sin ratón: el
        -- objeto activo se ve en la fila con el borde dorado.
        q:SetScale(cur / Base())
        q:ClearAnchors()
        q:SetAnchor(BOTTOM, row, TOP, 0, -6)
        q:SetAlpha(0)
        local qb = q:GetNamedChild("Button")
        if qb then qb:SetMouseEnabled(false) end
        HUD.qHidden = true
        if frames[q] then frames[q]:SetHidden(true) end
        if withComp then
            -- definitiva del compañero: centrada encima de la fila
            comp:SetScale(cur / Base(true))
            comp:ClearAnchors()
            comp:SetAnchor(BOTTOM, row, TOP, 0, -6 - mountUp)
            Flatten(comp)
        end
    elseif q and HUD.qHidden then
        -- barra del juego en su sitio: se le devuelve su botón
        q:SetAlpha(1)
        local qb = q:GetNamedChild("Button")
        if qb then qb:SetMouseEnabled(true) end
        HUD.qHidden = false
    end
    if comp then
        HideKeyLabels(comp)
        local f = withComp and FrameFor(comp) or nil
        if not withComp and HUD.compFrame then HUD.compFrame:SetHidden(true) end
        HUD.compFrame = f or HUD.compFrame
    end
    HUD.qsKey.label:SetText(QuickslotKeyText(useNative and q or nil))
    HUD.qsKey:SetWidth(math.max(20, HUD.qsKey.label:GetTextWidth() + 10))
    HUD.UpdateConsumables()
    HUD.UpdateMount()
end

-- =====================================================================
-- Disposición general
-- =====================================================================
function HUD.LayoutBars()
    local s = NWUI.sv.hud
    local g = HUD.barsGroup
    local w, hh, rh, gap = s.barWidth, s.healthHeight, s.resourceHeight, 3
    g:SetDimensions(w, rh * 2 + hh + gap * 2)
    local mag, sta, hp = bars[P_MAGICKA], bars[P_STAMINA], bars[P_HEALTH]
    mag:ClearAnchors()
    mag:SetAnchor(TOPLEFT, g, TOPLEFT, 0, 0)
    mag:SetAnchor(TOPRIGHT, g, TOPRIGHT, 0, 0)
    mag:SetHeight(rh)
    sta:ClearAnchors()
    sta:SetAnchor(TOPLEFT, mag, BOTTOMLEFT, 0, gap)
    sta:SetAnchor(TOPRIGHT, mag, BOTTOMRIGHT, 0, gap)
    sta:SetHeight(rh)
    hp:ClearAnchors()
    hp:SetAnchor(TOPLEFT, sta, BOTTOMLEFT, 0, gap)
    hp:SetAnchor(TOPRIGHT, sta, BOTTOMRIGHT, 0, gap)
    hp:SetHeight(hh)

    -- Tipografía de los números de las barras: la del diseño nuevo
    -- (fonts/NWBarras.slug, DejaVu Sans Condensed Bold) o la del juego.
    local face, big, small
    if s.barFont ~= "eso" then
        face = "NWInterfazPCConsole/fonts/NWBarras.slug"
        big = (hh >= 26 and 16) or (hh >= 18 and 14) or 11
        small = (rh >= 17 and 13) or (rh >= 15 and 12) or (rh >= 11 and 10) or 8
    else
        face = NWUI.FB
        big = (hh >= 26 and 17) or (hh >= 18 and 15) or 11
        small = (rh >= 17 and 14) or (rh >= 15 and 13) or (rh >= 11 and 11) or 9
    end
    hp.label:SetFont(face .. "|" .. big .. "|soft-shadow-thick")
    mag.label:SetFont(face .. "|" .. small .. "|soft-shadow-thick")
    sta.label:SetFont(face .. "|" .. small .. "|soft-shadow-thick")

    -- separación entre barras: fondo oscuro detrás + borde fino en cada barra
    local border = (s.barBorder == "gold") and C.headerLine or {0.32, 0.32, 0.34, 1}
    for _, b in pairs(bars) do NWUI.SetColor(b.border, border) end
    g.back:ClearAnchors()
    g.back:SetAnchor(TOPLEFT, g, TOPLEFT, -2, -2)
    g.back:SetAnchor(BOTTOMRIGHT, g, BOTTOMRIGHT, 2, 2)

    -- paleta elegida en Ajustes (el texto de las barras no cambia)
    NWUI.SetColor(hp.fill, NWUI.BarFill("health"))
    NWUI.SetColor(mag.fill, NWUI.BarFill("magicka"))
    NWUI.SetColor(sta.fill, NWUI.BarFill("stamina"))
    for _, b in pairs(bars) do RenderBar(b) end
    HUD.LayoutXP()
end

function HUD.LayoutAll()
    if not HUD.tlw then return end
    HUD.LayoutBars()
    HUD.LayoutAbilities()
    HUD.LayoutConsumables()
    HUD.UpdateLevel()
    for _, m in ipairs(NWUI.movables) do
        if m.isHUD then NWUI.ApplyPosition(m) end
    end
    RefreshPowers()
    HUD.UpdateDeadIcons()
    HUD.StyleTimers()
end

function HUD.SetUnlocked(state)
    if not HUD.tlw then return end
    HUD.tlw:SetDrawTier(state and DT_HIGH or HUD.baseTier)
    if HUD.qsSlots then
        for _, c in ipairs(HUD.qsSlots) do c:SetMouseEnabled(not state) end
    end
end

local function HideDefaultBars()
    for _, scene in ipairs(NWUI.HudScenes()) do scene:RemoveFragment(PLAYER_ATTRIBUTE_BARS_FRAGMENT) end
    ZO_PlayerAttribute:SetHidden(true)
end

local function Resize(key, delta, min, max, step)
    local s = NWUI.sv.hud
    s[key] = zo_clamp((s[key] or min) + delta * (step or 2), min, max)
end

-- =====================================================================
-- Inicio
-- =====================================================================
function HUD.Init()
    local s = NWUI.sv.hud
    if not s.enabled then return end

    local tlw = WM:CreateTopLevelWindow("NWUIC_HUD")
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetMouseEnabled(false)
    HUD.tlw = tlw
    HUD.baseTier = tlw:GetDrawTier()

    -- Barras apiladas
    local g = WM:CreateControl("NWUIC_HUD_Bars", tlw, CT_CONTROL)
    HUD.barsGroup = g
    g.back = NWUI.Tex(g, {0, 0, 0, 0.72}, 0)
    bars[P_MAGICKA] = CreateBar(g, "magicka")
    bars[P_STAMINA] = CreateBar(g, "stamina")
    bars[P_HEALTH]  = CreateBar(g, "health")
    HUD.CreateHealthFX(bars[P_HEALTH])

    -- Barra de experiencia (debajo de la salud)
    HUD.CreateXP(g)

    -- Nivel (plano, número grande)
    local lv = WM:CreateControl("NWUIC_HUD_Level", g, CT_CONTROL)
    -- fondo negro translúcido en degradado (forma del hexágono) y marco dorado encima
    lv.bg = NWUI.Tex(lv, nil, 0)
    lv.bg:SetTexture(LEVEL_BG)
    lv.bg:SetTextureCoords(0, IMG_W / TEX_W, 0, IMG_H / TEX_H)
    lv.bg:SetAnchorFill(lv)
    NWUI.Gradient(lv.bg, {0, 0, 0, 0.66}, {0, 0, 0, 0.40})
    lv.frame = NWUI.Tex(lv, nil, 1)
    lv.frame:SetTexture(LEVEL_FRAME)
    lv.frame:SetTextureCoords(0, IMG_W / TEX_W, 0, IMG_H / TEX_H)
    lv.frame:SetAnchorFill(lv)
    lv.icon = NWUI.Tex(lv, nil, 3)
    lv.icon:SetTexture(CHAMPION_ICON)
    lv.label = NWUI.Label(lv, F.level, {0.93, 0.82, 0.58, 1}, "")
    HUD.level = lv

    -- Habilidades
    HUD.abilities = WM:CreateControl("NWUIC_HUD_Abilities", tlw, CT_CONTROL)
    -- barra inactiva (arriba) e icono del arma activa (a la izquierda)
    local back = WM:CreateControl("NWUIC_HUD_BackBar", tlw, CT_CONTROL)
    back.weapon = WeaponBox(tlw, "NWUIC_HUD_BackWeapon", ZONE_BACK)
    back.slots = {}
    for i = 1, 6 do
        local c = CreateBackSlot(back, i)
        c.sweep = NewSweep(c)
        if c.sweep then c.sweep:SetAnchorFill(c) end
        back.slots[i] = c
    end
    HUD.backRow = back
    HUD.weaponBox = WeaponBox(tlw, "NWUIC_HUD_Weapon", ZONE_ACTIVE)
    HUD.activeSweeps = {}

    -- Consumibles
    local cons = WM:CreateControl("NWUIC_HUD_Consumables", tlw, CT_CONTROL)
    HUD.consumables = cons
    HUD.qsRow = WM:CreateControl("NWUIC_HUD_QSRow", cons, CT_CONTROL)
    HUD.qsSlots = {}
    for i = 1, QS_MAX do HUD.qsSlots[i] = CreateQS(HUD.qsRow, i) end
    local key = WM:CreateControl("NWUIC_HUD_QSKey", cons, CT_CONTROL)
    key:SetHeight(18)
    NWUI.FlatBox(key, {0.03, 0.03, 0.03, 0.92}, {0.38, 0.38, 0.38, 1}, 1)
    key.label = NWUI.Label(key, F.key, C.text, "Q")
    key.label:SetAnchor(CENTER, key, CENTER, 0, 0)
    HUD.qsKey = key
    HUD.mount = CreateMount(cons)
    local curBox = WM:CreateControl("NWUIC_HUD_QSCurrent", cons, CT_CONTROL)
    NWUI.FlatBox(curBox, C.slotEmpty, ICON_BORDER, 2)
    curBox.icon = NWUI.Tex(curBox, nil, 3)
    curBox.icon:SetAnchor(TOPLEFT, curBox, TOPLEFT, 3, 3)
    curBox.icon:SetAnchor(BOTTOMRIGHT, curBox, BOTTOMRIGHT, -3, -3)
    curBox.count = NWUI.Label(curBox, F.count, C.text, "")
    curBox.count:SetAnchor(BOTTOMRIGHT, curBox, BOTTOMRIGHT, -3, 0)
    curBox:SetHidden(true)
    HUD.qsCurrent = curBox

    HUD.LayoutBars()
    HUD.LayoutAbilities()
    HUD.LayoutConsumables()

    local m1 = NWUI.RegisterMovable(g, "hud_bars", function(c)
        c:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -70)
    end, NWUI.T("mv_bars"), false, function(delta, shift)
        if shift then Resize("healthHeight", delta, 12, 48, 1) else Resize("barWidth", delta, 200, 800, 10) end
        HUD.LayoutAll()
    end)
    local m2 = NWUI.RegisterMovable(HUD.abilities, "hud_abilities", function(c)
        -- misma posición que en 1.4.1 (32 px + recuadro de 88 + 8); el
        -- recuadro, ahora más grande, ocupa parte de ese hueco
        local t = NWUI.sv.hud.iconBorder or 2
        c:SetAnchor(BOTTOMLEFT, HUD.barsGroup, BOTTOMRIGHT, SIDE_GAP + (HUD.wbReserve or 96) + t - (HUD.firstIn or 0), KEY_ROOM)
    end, NWUI.T("h_abil"), false, function(delta)
        Resize("abilitySize", delta, 30, 96, 2)
        NWUI.sv.hud.ultSize = NWUI.sv.hud.abilitySize
        HUD.LayoutAll()
    end)
    local m3 = NWUI.RegisterMovable(cons, "hud_consumables", function(c)
        c:SetAnchor(BOTTOMRIGHT, HUD.barsGroup, BOTTOMLEFT, -SIDE_GAP, KEY_ROOM)
    end, NWUI.T("h_cons"), false, function(delta, shift)
        if shift then Resize("quickslotSize", delta, 30, 90, 2) else Resize("consumableSize", delta, 26, 80, 2) end
        HUD.LayoutAll()
    end)
    m1.isHUD, m2.isHUD, m3.isHUD = true, true, true

    -- Texto al morir ("Elige ubicación para revivir", recapitulación, tiempo
    -- de espera en Cyrodiil...). Es del juego (ZO_Death) y sale abajo del todo,
    -- encima de las barras. Se ancla a un marco propio que se mueve en el modo
    -- edición como el resto del HUD. Solo se cambia su ancla: los botones de
    -- revivir siguen siendo del juego.
    local death = WM:CreateControl("NWUIC_HUD_Death", tlw, CT_CONTROL)
    death:SetDimensions(ZO_Death:GetWidth(), ZO_Death:GetHeight())
    local m4 = NWUI.RegisterMovable(death, "hud_death", function(c)
        c:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -16)   -- donde lo pone el juego
    end, NWUI.T("mv_death"), false)
    m4.isHUD = true
    ZO_Death:ClearAnchors()
    ZO_Death:SetAnchor(CENTER, death, CENTER, 0, 0)
    HUD.death = death

    tlw:SetHandler("OnUpdate", OnUpdate)

    -- vuelve a ocultar las letras Q / Y si el juego las redibuja
    EVENT_MANAGER:RegisterForUpdate("NWUIC_HUD_KeyHide", 1000, function()
        HUD.lastTickT = GetFrameTimeMilliseconds()
        if not NWUI.sv.hud.moveActionBar then return end
        if not HUD.swap.t0 then HUD.UpdateBackBar() end   -- (incluye el icono del arma activa)
        HideSwapArrow()
        HideKeyLabels(QuickslotCtrl())
        local c = CompanionCtrl()
        if c then HideKeyLabels(c) end
    end)

    -- capa de dibujo por encima de las ventanas del juego del HUD, para que la
    -- barra del juego no tape el icono del arma al volver de un menú
    if DL_CONTROLS and tlw.SetDrawLayer then tlw:SetDrawLayer(DL_CONTROLS) end
    HUD.fragment = NWUI.SafeFragment(tlw, 200)
    -- al volver de un menú (o del mapa, la muerte...) las barras se ponen al
    -- día con el valor real del juego, sin animación
    HUD.fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then lastT = nil; HUD.SyncPowers(true) end
    end)
    HUD.fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWN or newState == SCENE_FRAGMENT_SHOWING then
            HUD.LayoutBackBar()
            NWUI.Throttle("NWUIC_HUD_BackLayout", 250, HUD.LayoutBackBar)
        end
    end)
    NWUI.AddToHud(HUD.fragment)

    if s.hideDefaultBars then HideDefaultBars() end

    -- Eventos
    NWUI.On("NWUIC_Power", "EVENT_POWER_UPDATE", function(_, unitTag, _, powerType, value, max, effMax)
        local b = bars[powerType]
        if b then
            SetBarValue(b, value, effMax or max)
            if powerType == P_HEALTH then UpdateShield() end
        end
    end, REGISTER_FILTER_UNIT_TAG, "player")
    for _, ev in ipairs({ "EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED", "EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED", "EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED" }) do
        NWUI.On("NWUIC_Shield_" .. ev, ev, UpdateShield, REGISTER_FILTER_UNIT_TAG, "player")
    end
    NWUI.On("NWUIC_Level", "EVENT_LEVEL_UPDATE", HUD.UpdateLevel, REGISTER_FILTER_UNIT_TAG, "player")
    NWUI.On("NWUIC_CPGain", "EVENT_CHAMPION_POINT_GAINED", HUD.UpdateLevel)
    NWUI.On("NWUIC_XP", "EVENT_EXPERIENCE_UPDATE", function() HUD.UpdateXP() end, REGISTER_FILTER_UNIT_TAG, "player")
    NWUI.On("NWUIC_XPLevel", "EVENT_LEVEL_UPDATE", function() HUD.UpdateXP(true) end, REGISTER_FILTER_UNIT_TAG, "player")
    NWUI.On("NWUIC_XPCP", "EVENT_CHAMPION_POINT_GAINED", function() HUD.UpdateXP(true) end)
    NWUI.On("NWUIC_XPAct", "EVENT_PLAYER_ACTIVATED", function() HUD.UpdateXP(true) end)
    -- efectos del juego en la barra de vida (ver HUD.UpdateHealthFX)
    for _, ev in ipairs({ "EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED", "EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED", "EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED" }) do
        NWUI.On("NWUIC_HPFX_" .. ev, ev, HUD.UpdateHealthFX, REGISTER_FILTER_UNIT_TAG, "player")
    end
    NWUI.On("NWUIC_HPFXAct", "EVENT_PLAYER_ACTIVATED", HUD.UpdateHealthFX)
    NWUI.On("NWUIC_CPUpd", "EVENT_CHAMPION_POINT_UPDATE", HUD.UpdateLevel)

    local function Relayout() NWUI.Throttle("NWUIC_HUD_Relayout", 60, HUD.LayoutAll) end
    NWUI.On("NWUIC_HUD_Act", "EVENT_PLAYER_ACTIVATED", function()
        HUD.LayoutAll()
        zo_callLater(Relayout, 800)
    end)
    NWUI.On("NWUIC_HUD_Pad", "EVENT_GAMEPAD_PREFERRED_MODE_CHANGED", Relayout)
    -- iconos de la barra mientras estás muerto (ver HUD.UpdateDeadIcons)
    NWUI.On("NWUIC_HUD_Dead", "EVENT_PLAYER_DEAD", HUD.UpdateDeadIcons)
    -- morir / revivir / cargar: las barras se ponen al día con el juego
    for _, ev in ipairs({ "EVENT_PLAYER_DEAD", "EVENT_PLAYER_ALIVE", "EVENT_PLAYER_REINCARNATED", "EVENT_PLAYER_ACTIVATED" }) do
        NWUI.On("NWUIC_HUD_Sync_" .. ev, ev, function()
            HUD.SyncPowers(true)
            -- y otra vez un momento después (el juego termina de mandar valores)
            zo_callLater(function() HUD.SyncPowers(false) end, 600)
        end)
    end
    -- red de seguridad: cada segundo se compara con el juego (3 lecturas)
    EVENT_MANAGER:RegisterForUpdate("NWUIC_HUD_SyncPowers", 1000, function()
        HUD.SyncPowers(false)
        HUD.TimerWatchdog()
        HUD.FixSlotIcons()
    end)
    NWUI.On("NWUIC_HUD_Alive", "EVENT_PLAYER_ALIVE", HUD.UpdateDeadIcons)
    NWUI.On("NWUIC_HUD_AllBars", "EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED", function()
        Relayout()
        HUD.UpdateConsumables()
    end)
    for _, ev in ipairs({ "EVENT_ACTIVE_COMPANION_STATE_CHANGED", "EVENT_COMPANION_ACTIVATED", "EVENT_COMPANION_DEACTIVATED" }) do
        NWUI.On("NWUIC_HUD_" .. ev, ev, function() NWUI.Throttle("NWUIC_HUD_Comp", 200, HUD.LayoutAll) end)
    end
    NWUI.On("NWUIC_HUD_Pair", "EVENT_ACTIVE_WEAPON_PAIR_CHANGED", function()
        NWUI.Throttle("NWUIC_HUD_Flat", 50, HUD.FlattenAll)
        if HUD.ready then HUD.PlaySwap() else HUD.UpdateBackBar() end
        zo_callLater(HUD.UpdateBackBar, 120)
    end)
    local function Back() NWUI.Throttle("NWUIC_HUD_Back", 80, HUD.UpdateBackBar) end
    NWUI.On("NWUIC_HUD_ActiveBar", "EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED", Back)
    NWUI.On("NWUIC_HUD_SlotUpd", "EVENT_ACTION_SLOT_UPDATED", Back)
    NWUI.On("NWUIC_HUD_HotbarUpd", "EVENT_HOTBAR_SLOT_UPDATED", Back)
    -- (sin los avisos de desgaste y de carga del arma, continuos en combate)
    NWUI.On("NWUIC_HUD_Worn", "EVENT_INVENTORY_SINGLE_SLOT_UPDATE", Back, REGISTER_FILTER_BAG_ID, BAG_WORN,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    NWUI.On("NWUIC_HUD_Ready", "EVENT_PLAYER_ACTIVATED", function()
        HUD.ready = false
        zo_callLater(function() HUD.ready = true; HUD.UpdateBackBar() end, 1500)
    end)

    local function QS() NWUI.Throttle("NWUIC_HUD_QS", 100, HUD.UpdateConsumables) end
    NWUI.On("NWUIC_QS_Active", "EVENT_ACTIVE_QUICKSLOT_CHANGED", QS)
    NWUI.On("NWUIC_QS_CD", "EVENT_ACTION_UPDATE_COOLDOWNS", HUD.UpdateQSCooldown)
    NWUI.On("NWUIC_QS_Slot", "EVENT_ACTION_SLOT_UPDATED", QS)
    NWUI.On("NWUIC_QS_Inv", "EVENT_INVENTORY_SINGLE_SLOT_UPDATE", QS, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)

    -- Si el juego vuelve a colocar o redibujar los botones, los recolocamos y aplanamos
    if ActionButton and SecurePostHook then
        if ActionButton.ApplyAnchor then SecurePostHook(ActionButton, "ApplyAnchor", Relayout) end
        if ActionButton.HandleSlotChanged then
            SecurePostHook(ActionButton, "HandleSlotChanged", function(self)
                if self and self.slot then Flatten(self.slot, self) end
            end)
        end
        if ActionButton.ApplyStyle then SecurePostHook(ActionButton, "ApplyStyle", Relayout) end
        -- tiempos de habilidades: se sigue al propio temporizador del juego
        local function Tick(self) HUD.TimerState(self) end
        if ActionButton.UpdateTimer then SecurePostHook(ActionButton, "UpdateTimer", Tick) end
        if ActionButton.SetTimer then
            SecurePostHook(ActionButton, "SetTimer", function(self)
                -- el número siempre abajo, aunque el botón sea nuevo
                if EnsureTimerButton(self) then AnchorTimerText(self) end
                Tick(self)
            end)
        end
        if ActionButton.UpdateActivationHighlight then
            SecurePostHook(ActionButton, "UpdateActivationHighlight", function(self) HUD.ProcState(self) end)
        end
        if ActionButton.SetStackCount then
            SecurePostHook(ActionButton, "SetStackCount", function(self, count) HUD.StackState(self, count) end)
        end
        if ActionButton.RefreshTimerTextAnchor then
            SecurePostHook(ActionButton, "RefreshTimerTextAnchor", function(self) AnchorTimerText(self) end)
        end
    end
    if ZO_ActionBarTimer and SecurePostHook then
        SecurePostHook(ZO_ActionBarTimer, "SetFillBar", function(self) HUD.BackTimer(self) end)
    end
    -- tiempos de la barra inactiva: el mismo aviso que usa el juego
    NWUI.On("NWUIC_HUD_BackEff", "EVENT_ACTION_SLOT_EFFECT_UPDATE", function(_, hotbar, slot)
        if hotbar == InactiveCategory() and slot >= 3 and slot <= 8 then HUD.ReadBackTimer(slot) end
    end)
    NWUI.On("NWUIC_HUD_BackClr", "EVENT_ACTION_SLOT_EFFECTS_CLEARED", function() HUD.ReadBackTimer() end)
    -- al cambiar de barra, la inactiva es otra: se leen sus 6 ranuras
    NWUI.On("NWUIC_HUD_BackSwap", "EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED", function() HUD.ReadBackTimer() end)
    -- acumulaciones que llegan como efecto del jugador (solo los del jugador:
    -- el juego filtra el resto)
    -- como mucho cada 100 ms, aunque los efectos cambien sin parar en combate
    local stacksPending = false
    local function QueueStacks()
        if stacksPending then return end
        stacksPending = true
        zo_callLater(function()
            stacksPending = false
            HUD.RefreshBuffStacks()
            HUD.FixSlotIcons()
        end, 100)
    end
    NWUI.On("NWUIC_HUD_BuffStacks", "EVENT_EFFECT_CHANGED", QueueStacks, REGISTER_FILTER_UNIT_TAG, "player")
    NWUI.On("NWUIC_HUD_BuffStacksTarget", "EVENT_EFFECT_CHANGED", QueueStacks, REGISTER_FILTER_UNIT_TAG, "reticleover")
    NWUI.On("NWUIC_HUD_BuffStacksTargetNew", "EVENT_RETICLE_TARGET_CHANGED", QueueStacks)
    NWUI.On("NWUIC_HUD_BuffStacksBar", "EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED", QueueStacks)
    NWUI.On("NWUIC_HUD_BuffStacksSlot", "EVENT_ACTION_SLOT_UPDATED", QueueStacks)
    -- montura: al subir o bajar se recoloca; su estamina, solo la del jugador
    NWUI.On("NWUIC_HUD_Mounted", "EVENT_MOUNTED_STATE_CHANGED", function() HUD.LayoutConsumables() end)
    NWUI.On("NWUIC_HUD_MountPower", "EVENT_POWER_UPDATE", function() HUD.UpdateMount() end,
        REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA, REGISTER_FILTER_UNIT_TAG, "player")
    NWUI.On("NWUIC_HUD_BackPair", "EVENT_ACTIVE_WEAPON_PAIR_CHANGED", function() HUD.ReadBackTimer() end)
    -- al cambiar los ajustes del juego (temporizadores sí/no)
    NWUI.On("NWUIC_HUD_TimerSet", "EVENT_INTERFACE_SETTING_CHANGED", function()
        zo_callLater(function() HUD.StyleTimers(); HUD.ReadBackTimer() end, 0)
    end)

    -- Con la opción del juego "Barra de acción: Automático" el juego oculta
    -- las habilidades fuera de combate (esoui/ingame/contextual/contextual.lua).
    -- No se fuerza nada: se avisa una vez por sesión de dónde cambiarlo.
    NWUI.On("NWUIC_BarAuto", "EVENT_PLAYER_ACTIVATED", function()
        EVENT_MANAGER:UnregisterForEvent("NWUIC_BarAuto", EVENT_PLAYER_ACTIVATED)
        if s.moveActionBar and tonumber(GetSetting(SETTING_TYPE_UI, UI_SETTING_SHOW_ACTION_BAR)) == ACTION_BAR_SETTING_CHOICE_AUTOMATIC then
            d("|cC9A35E[NEW WORLD x ESO UI P/C]|r " .. NWUI.T("bar_auto"))
        end
    end)
end
