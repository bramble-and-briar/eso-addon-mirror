-- ImperialBars (deo Imperial UI Suite)
if ImperialUI.Use("ImperialBars") then
-- Imperial Bars
-- Raspored kao u igri: health u sredini gore, magicka levo i stamina desno ispod nje,
-- a izmedju njih imperijalni medaljon sa dijamantom. Tacni brojevi (npr. 18,250 / 24,000).

ImperialBars = ImperialBars or {}
local IB = ImperialBars
IB.name = "ImperialBars"

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

-- geometrija teksture okvira trake (bar_frame.dds je 1024 x 128)
local TEX_W, TEX_H = 1024, 128
local WIN_X0, WIN_X1, WIN_Y0, WIN_Y1 = 70, 954, 34, 94  -- providan prozor za traku
local MEDAL_K = 1.9   -- velicina medaljona u odnosu na visinu trake
local GAP_K   = 0.8   -- razmak izmedju magicke i stamine u odnosu na medaljon
local ROW_K   = 0.9   -- koliko je donji red nizi od health trake

local TEX = "ImperialUISuite/textures/bars/"
local FONT = "$(BOLD_FONT)|%d|soft-shadow-thick"

local defaults = {
    point       = BOTTOM,
    relPoint    = BOTTOM,
    x           = 0,
    y           = -118,
    width       = 350,       -- sirina jedne trake (visina se racuna sama)
    format      = "curmax",  -- "cur" | "curmax" | "full"
    showText    = true,
    smooth      = true,      -- traka se glatko puni / prazni
    locked      = true,
    hideDefault = true,      -- sakrij standardne trake iz igre
    -- traka mete (onoga koga nisanis)
    target        = true,
    targetLocked  = true,
    targetPoint   = TOP,
    targetRel     = TOP,
    targetX       = 0,
    targetY       = 86,
    companion      = true,    -- traka za companiona (ime i health)
    compLocked     = true,
    compPoint      = CENTER,
    compRel        = CENTER,
    compX          = -430,
    compY          = 230,
    compWidth      = 240,
    targetWidth   = 380,
    targetHideDefault = true,  -- sakrij standardnu traku mete iz igre
    targetNameSize = 20,       -- velicina imena mete
    targetInfoSize = 14,       -- velicina reda ispod imena (nivo, CP, @ime...)
    -- tvoji DoT efekti na meti
    dots      = true,
    dotSize   = 30,        -- velicina ikonice
    dotMax    = 8,         -- najvise ikonica u redu
    dotPos    = "below",   -- "below" = ispod trake mete, "above" = iznad imena
    dotSoon   = 3,         -- poslednjih ovoliko sekundi broj je priguseno narandzast
    merchant  = true,
    combatReticle = true,  -- nisan pocrveni kad si u borbi      -- "Trgovac" pored imena NPC-a koji prodaje/kupuje
    taunt     = true,      -- taunt na tebi: stit sa odbrojavanjem pored imena mete
    shield    = true,      -- damage shield preko health trake
}

-- anchor: odakle se traka puni (health se skuplja ka sredini,
-- magicka i stamina ostaju prikacene uz sredinu ekrana)
local BAR_DEFS = {
    { key = "health",  powerType = COMBAT_MECHANIC_FLAGS_HEALTH,  fill = TEX .. "fill_health.dds",  anchor = "center" },
    { key = "magicka", powerType = COMBAT_MECHANIC_FLAGS_MAGICKA, fill = TEX .. "fill_magicka.dds", anchor = "right" },
    { key = "stamina", powerType = COMBAT_MECHANIC_FLAGS_STAMINA, fill = TEX .. "fill_stamina.dds", anchor = "left" },
}

IB.bars = {}
IB.byType = {}

------------------------------------------------------------
-- Pomocne funkcije
------------------------------------------------------------
local function Print(msg)
    d("|cC9A55A[Imperial Bars]|r " .. msg)
end

local function FormatValue(cur, max)
    local fmt = IB.sv.format
    local c = ZO_CommaDelimitNumber(cur)
    if fmt == "cur" then return c end
    local m = ZO_CommaDelimitNumber(max)
    if fmt == "full" then
        local pct = (max > 0) and zo_round(cur / max * 100) or 0
        return string.format("%s / %s  (%d%%)", c, m, pct)
    end
    return c .. " / " .. m
end

------------------------------------------------------------
-- Iscrtavanje trake
------------------------------------------------------------
local function ApplyFill(bar)
    local pct = zo_clamp(bar.shown or 0, 0, 1)
    local w = bar.width * pct
    if w < 1 then
        bar.fill:SetHidden(true)
        return
    end
    bar.fill:SetHidden(false)
    bar.fill:SetWidth(w)
    bar.fill:ClearAnchors()
    -- secemo teksturu umesto da je sabijamo, da ogrebotine ostanu na mestu
    local anchor = bar.def.anchor
    if anchor == "left" then
        bar.fill:SetAnchor(LEFT, bar.track, LEFT, 0, 0)
        bar.fill:SetTextureCoords(0, pct, 0, 1)
    elseif anchor == "right" then
        bar.fill:SetAnchor(RIGHT, bar.track, RIGHT, 0, 0)
        bar.fill:SetTextureCoords(1 - pct, 1, 0, 1)
    else
        local m = (1 - pct) / 2
        bar.fill:SetAnchor(CENTER, bar.track, CENTER, 0, 0)
        bar.fill:SetTextureCoords(m, 1 - m, 0, 1)
    end
end

-- stit (damage shield) na tebi
IB.shieldValue = 0

local function BarText(bar)
    return FormatValue(bar.cur or 0, bar.max or 0)   -- stit se vidi samo graficki
end

local function SetBarValue(bar, cur, max)
    bar.cur, bar.max = cur or 0, max or 0
    bar.target = (bar.max > 0) and zo_clamp(bar.cur / bar.max, 0, 1) or 0
    if not IB.sv.smooth or bar.shown == nil then
        bar.shown = bar.target
    end
    ApplyFill(bar)
    bar.label:SetText(BarText(bar))
    if bar.def.key == "health" and IB.UpdateShield then IB.UpdateShield() end
end

local function OnUpdate(_, time)
    if not IB.sv.smooth then return end
    local dt = time - (IB.lastTime or time)
    IB.lastTime = time
    local k = math.min(1, dt * 10)
    for _, bar in ipairs(IB.bars) do
        if bar.target and bar.shown and math.abs(bar.target - bar.shown) > 0.001 then
            bar.shown = bar.shown + (bar.target - bar.shown) * k
            ApplyFill(bar)
        end
    end
end

------------------------------------------------------------
-- Raspored i velicina
------------------------------------------------------------
function IB.Layout()
    local sv = IB.sv
    local bw = sv.width                  -- sirina jedne trake (sa okvirom)
    local bh = TEX_H * bw / TEX_W        -- visina jedne trake (sa okvirom)
    local medal = bh * MEDAL_K
    local gap = medal * GAP_K
    local rowY = bh * ROW_K
    local totalW = bw * 2 + gap
    local totalH = math.max(rowY + bh, rowY + bh / 2 + medal / 2)

    IB.tlw:SetDimensions(totalW, totalH)
    IB.tlw:ClearAnchors()
    IB.tlw:SetAnchor(sv.point, GuiRoot, sv.relPoint, sv.x, sv.y)

    -- pozicije okvira: health gore u sredini, magicka levo dole, stamina desno dole
    local pos = {
        health  = { (totalW - bw) / 2, 0 },
        magicka = { 0, rowY },
        stamina = { bw + gap, rowY },
    }

    local wx = WIN_X0 * bw / TEX_W
    local wy = WIN_Y0 * bh / TEX_H
    local ww = (WIN_X1 - WIN_X0) * bw / TEX_W
    local wh = (WIN_Y1 - WIN_Y0) * bh / TEX_H
    local fontSize = math.max(10, math.floor(wh * 0.85))

    for _, bar in ipairs(IB.bars) do
        local p = pos[bar.def.key]
        bar.width = ww

        bar.frame:ClearAnchors()
        bar.frame:SetAnchor(TOPLEFT, IB.tlw, TOPLEFT, p[1], p[2])
        bar.frame:SetDimensions(bw, bh)

        bar.track:ClearAnchors()
        bar.track:SetAnchor(TOPLEFT, IB.tlw, TOPLEFT, p[1] + wx, p[2] + wy)
        bar.track:SetDimensions(ww, wh)

        bar.fill:SetHeight(wh)

        bar.label:ClearAnchors()
        bar.label:SetAnchor(CENTER, bar.track, CENTER, 0, 0)
        bar.label:SetFont(string.format(FONT, fontSize))
        bar.label:SetHidden(not sv.showText)

        ApplyFill(bar)
        bar.label:SetText(BarText(bar))
    end

    IB.medal:ClearAnchors()
    IB.medal:SetAnchor(CENTER, IB.tlw, TOPLEFT, totalW / 2, rowY + bh / 2)
    IB.medal:SetDimensions(medal, medal)
end

function IB.RefreshAll()
    for _, bar in ipairs(IB.bars) do
        local cur, _, effectiveMax = GetUnitPower("player", bar.def.powerType)
        bar.shown = nil
        SetBarValue(bar, cur, effectiveMax)
    end
end

------------------------------------------------------------
-- Pomeranje
------------------------------------------------------------
function IB.SetLocked(locked)
    IB.sv.locked = locked
    IB.tlw:SetMovable(not locked)
    IB.tlw:SetMouseEnabled(not locked)
    IB.moveBg:SetHidden(locked)
end

local function OnMoveStop(self)
    local _, point, _, relPoint, x, y = self:GetAnchor(0)
    local sv = IB.sv
    sv.point, sv.relPoint, sv.x, sv.y = point, relPoint, x, y
end

------------------------------------------------------------
-- Standardne trake iz igre
------------------------------------------------------------
local defaultHidden = false
local function HideDefaultBars()
    if defaultHidden or not IB.sv.hideDefault then return end
    if PLAYER_ATTRIBUTE_BARS_FRAGMENT then
        HUD_SCENE:RemoveFragment(PLAYER_ATTRIBUTE_BARS_FRAGMENT)
        HUD_UI_SCENE:RemoveFragment(PLAYER_ATTRIBUTE_BARS_FRAGMENT)
    end
    if ZO_PlayerAttribute then
        ZO_PlayerAttribute:SetHidden(true)
    end
    defaultHidden = true
end

------------------------------------------------------------
-- Dogadjaji
------------------------------------------------------------
local function OnPowerUpdate(_, _, _, powerType, value, max, effectiveMax)
    local bar = IB.byType[powerType]
    if bar then
        SetBarValue(bar, value, effectiveMax or max)
    end
end

------------------------------------------------------------
-- Stit preko health trake: svetla zlatno-bela traka, smanjuje se kad te udaraju
------------------------------------------------------------
local function ShieldUI()
    if IB.shieldUI then return IB.shieldUI end
    local u = {}
    u.fill = WM:CreateControl(nil, IB.tlw, CT_TEXTURE)
    u.fill:SetColor(0.96, 0.92, 0.78, 0.5)
    u.fill:SetDrawLayer(DL_CONTROLS)
    u.fill:SetDrawLevel(3)
    u.top = WM:CreateControl(nil, IB.tlw, CT_TEXTURE)
    u.top:SetColor(1, 0.97, 0.86, 0.95)
    u.top:SetDrawLayer(DL_CONTROLS)
    u.top:SetDrawLevel(4)
    u.bottom = WM:CreateControl(nil, IB.tlw, CT_TEXTURE)
    u.bottom:SetColor(0.85, 0.72, 0.42, 0.95)
    u.bottom:SetDrawLayer(DL_CONTROLS)
    u.bottom:SetDrawLevel(4)
    IB.shieldUI = u
    return u
end

function IB.UpdateShield()
    if not IB.tlw then return end
    local bar = IB.byType[COMBAT_MECHANIC_FLAGS_HEALTH]
    if not bar or not bar.track then return end
    local u = ShieldUI()
    local value = IB.sv.shield and IB.shieldValue or 0
    local maxHP = bar.max or 0
    if value <= 0 or maxHP <= 0 then
        u.fill:SetHidden(true); u.top:SetHidden(true); u.bottom:SetHidden(true)
        return
    end
    local w = (bar.width or bar.track:GetWidth()) * zo_clamp(value / maxHP, 0, 1)
    local h = bar.track:GetHeight()
    u.fill:ClearAnchors()
    u.fill:SetAnchor(LEFT, bar.track, LEFT, 0, 0)   -- stit se puni s leva na desno
    u.fill:SetDimensions(w, h)
    u.top:ClearAnchors()
    u.top:SetAnchor(TOPLEFT, u.fill, TOPLEFT, 0, 0)
    u.top:SetAnchor(TOPRIGHT, u.fill, TOPRIGHT, 0, 0)
    u.top:SetHeight(math.max(1, math.floor(h * 0.15)))
    u.bottom:ClearAnchors()
    u.bottom:SetAnchor(BOTTOMLEFT, u.fill, BOTTOMLEFT, 0, 0)
    u.bottom:SetAnchor(BOTTOMRIGHT, u.fill, BOTTOMRIGHT, 0, 0)
    u.bottom:SetHeight(math.max(1, math.floor(h * 0.12)))
    u.fill:SetHidden(false); u.top:SetHidden(false); u.bottom:SetHidden(false)
end

local function SetShield(value)
    IB.shieldValue = math.max(0, value or 0)
    local bar = IB.byType[COMBAT_MECHANIC_FLAGS_HEALTH]
    if bar then bar.label:SetText(BarText(bar)) end
    IB.UpdateShield()
end

local function IsShieldVisual(visual)
    return ATTRIBUTE_VISUAL_POWER_SHIELDING and visual == ATTRIBUTE_VISUAL_POWER_SHIELDING
end

local function OnVisualAdded(_, unitTag, visual, _, _, _, value)
    if unitTag == "player" and IsShieldVisual(visual) then SetShield(value) end
end

local function OnVisualUpdated(_, unitTag, visual, _, _, _, _, newValue)
    if unitTag == "player" and IsShieldVisual(visual) then SetShield(newValue) end
end

local function OnVisualRemoved(_, unitTag, visual)
    if unitTag == "player" and IsShieldVisual(visual) then SetShield(0) end
end

function IB.ReadShield()
    if not GetUnitAttributeVisualizerEffectInfo or not ATTRIBUTE_VISUAL_POWER_SHIELDING then return end
    local value = GetUnitAttributeVisualizerEffectInfo("player", ATTRIBUTE_VISUAL_POWER_SHIELDING,
        STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH)
    SetShield(value or 0)
end

function IB.InitShield()
    EM:RegisterForEvent(IB.name .. "_ShieldAdd", EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, OnVisualAdded)
    EM:AddFilterForEvent(IB.name .. "_ShieldAdd", EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(IB.name .. "_ShieldUpd", EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, OnVisualUpdated)
    EM:AddFilterForEvent(IB.name .. "_ShieldUpd", EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(IB.name .. "_ShieldRem", EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, OnVisualRemoved)
    EM:AddFilterForEvent(IB.name .. "_ShieldRem", EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, REGISTER_FILTER_UNIT_TAG, "player")
end

local function OnPlayerActivated()
    HideDefaultBars()
    IB.RefreshAll()
    IB.ReadShield()
end

------------------------------------------------------------
-- Traka mete: zuto neutralni, zeleno prijatelji (igraci i NPC), crveno neprijatelji
------------------------------------------------------------
local TARGET_FILL = {
    hostile  = TEX .. "fill_health.dds",   -- crveno
    neutral  = TEX .. "fill_neutral.dds",  -- zuto
    friendly = TEX .. "fill_stamina.dds",  -- zeleno
}

local function TargetKind()
    local r = GetUnitReaction("reticleover")
    if r == UNIT_REACTION_HOSTILE then return "hostile" end
    if r == UNIT_REACTION_NEUTRAL then return "neutral" end
    return "friendly"   -- prijateljski NPC (questovi, trgovci) i igraci iz tvoje alijanse
end


local function TargetLabel(parent, font, c)
    local l = WM:CreateControl(nil, parent, CT_LABEL)
    l:SetFont(font)
    l:SetColor(c[1], c[2], c[3], 1)
    l:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLayer(DL_OVERLAY)
    l:SetDrawLevel(5)
    return l
end

function IB.CreateTarget()
    local w = WM:CreateTopLevelWindow("ImperialBarsTarget")
    IB.tw = w
    w:SetClampedToScreen(true)
    w:SetHidden(true)
    w:SetHandler("OnMoveStop", function(self)
        local _, point, _, rel, x, y = self:GetAnchor(0)
        local sv = IB.sv
        sv.targetPoint, sv.targetRel, sv.targetX, sv.targetY = point, rel, x, y
    end)

    local t = { def = { anchor = "center" } }
    IB.tbar = t
    t.track = WM:CreateControl(nil, w, CT_TEXTURE)
    t.track:SetTexture(TEX .. "track.dds")
    t.track:SetDrawLayer(DL_BACKGROUND)
    t.track:SetDrawLevel(1)
    t.track:SetAlpha(0.92)
    t.fill = WM:CreateControl(nil, w, CT_TEXTURE)
    t.fill:SetDrawLayer(DL_CONTROLS)
    t.fill:SetDrawLevel(1)
    t.frame = WM:CreateControl(nil, w, CT_TEXTURE)
    t.frame:SetTexture(TEX .. "bar_frame.dds")
    t.frame:SetDrawLayer(DL_OVERLAY)
    t.frame:SetDrawLevel(1)
    t.label = TargetLabel(w, string.format(FONT, 14), { 0.96, 0.92, 0.81 })
    t.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    IB.tName = TargetLabel(w, "$(ANTIQUE_FONT)|20|soft-shadow-thick", { 0.97, 0.92, 0.80 })
    IB.tSub = TargetLabel(w, "$(MEDIUM_FONT)|14|soft-shadow-thin", { 0.85, 0.77, 0.56 })
end

function IB.LayoutTarget()
    local sv, w, t = IB.sv, IB.tw, IB.tbar
    if not w then return end
    local bw = sv.targetWidth
    local bh = TEX_H * bw / TEX_W
    local nameH = sv.targetNameSize + sv.targetInfoSize + 10
    IB.tName:SetFont(string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", sv.targetNameSize))
    IB.tSub:SetFont(string.format("$(MEDIUM_FONT)|%d|soft-shadow-thin", sv.targetInfoSize))
    w:SetDimensions(bw, bh + nameH)
    w:ClearAnchors()
    w:SetAnchor(sv.targetPoint, GuiRoot, sv.targetRel, sv.targetX, sv.targetY)
    w:SetMovable(not sv.targetLocked)
    w:SetMouseEnabled(not sv.targetLocked)

    IB.tName:ClearAnchors()
    IB.tName:SetAnchor(TOP, w, TOP, 0, 0)
    IB.tSub:ClearAnchors()
    IB.tSub:SetAnchor(TOP, IB.tName, BOTTOM, 0, -2)

    t.frame:ClearAnchors()
    t.frame:SetAnchor(TOPLEFT, w, TOPLEFT, 0, nameH)
    t.frame:SetDimensions(bw, bh)
    local wx = WIN_X0 * bw / TEX_W
    local wy = WIN_Y0 * bh / TEX_H
    local ww = (WIN_X1 - WIN_X0) * bw / TEX_W
    local wh = (WIN_Y1 - WIN_Y0) * bh / TEX_H
    t.width = ww
    t.track:ClearAnchors()
    t.track:SetAnchor(TOPLEFT, w, TOPLEFT, wx, nameH + wy)
    t.track:SetDimensions(ww, wh)
    t.fill:SetHeight(wh)
    t.label:ClearAnchors()
    t.label:SetAnchor(CENTER, t.track, CENTER, 0, 0)
    t.label:SetFont(string.format(FONT, math.max(10, math.floor(wh * 0.85))))
end

-- Trgovci: prepoznajemo ih po tituli ispod imena (GetUnitCaption), na EN/DE/FR klijentu
local GUILD_TRADER_WORDS = { "guild trader", "gildenhändler", "marchand de guilde" }
local MERCHANT_WORDS = {
    -- english
    "merchant", "trader", "vendor", "grocer", "general goods", "blacksmith", "clothier", "woodworker",
    "enchanter", "alchemist", "brewer", "chef", "cook", "mystic", "armorer", "weaponsmith", "carpenter",
    "fence", "magus", "furnisher", "furnishings", "stablemaster", "innkeeper", "pawnbroker", "fishmonger",
    "tailor", "leatherworker", "provisioner", "mastercraft mediator", "outlaw refuge",
    -- deutsch
    "händler", "hehler", "schmied", "schneider", "schreiner", "verzauberer", "brauer", "koch",
    "mystiker", "stallmeister", "einrichter", "wirt",
    -- français
    "marchand", "receleur", "forgeron", "tailleur", "menuisier", "enchanteur", "alchimiste",
    "brasseur", "cuisinier", "mystique", "écuyer", "aubergiste",
}

local function HasWord(caption, words)
    for _, w in ipairs(words) do
        if caption:find(w, 1, true) then return true end
    end
    return false
end

-- vraca "Trgovac", "Trgovac ceha" ili nil
function IB.MerchantTag(unit)
    if IsUnitPlayer(unit) or not GetUnitCaption then return nil end
    local caption = GetUnitCaption(unit)
    if not caption or caption == "" then return nil end
    caption = zo_strlower and zo_strlower(caption) or caption:lower()
    if HasWord(caption, GUILD_TRADER_WORDS) then return "Guild Trader" end
    if HasWord(caption, MERCHANT_WORDS) then return "Merchant" end
    return nil
end

function IB.UpdateTarget()
    local w, t = IB.tw, IB.tbar
    if not w then return end
    if not IB.sv.target or not DoesUnitExist("reticleover") then
        w:SetHidden(true)
        return
    end
    local cur, _, max = GetUnitPower("reticleover", COMBAT_MECHANIC_FLAGS_HEALTH)
    if not max or max <= 0 then
        w:SetHidden(true)
        return
    end
    local kind = TargetKind()
    t.fill:SetTexture(TARGET_FILL[kind])
    t.shown = zo_clamp(cur / max, 0, 1)
    ApplyFill(t)
    t.label:SetText(ZO_CommaDelimitNumber(cur) .. " / " .. ZO_CommaDelimitNumber(max))

    local isPlayer = IsUnitPlayer("reticleover")
    local name = zo_strformat("<<C:1>>", GetUnitName("reticleover"))
    local tag = IB.sv.merchant and IB.MerchantTag("reticleover")
    if tag then name = name .. "  |cE8C872" .. tag .. "|r" end
    IB.tName:SetText(name)
    local parts = {}
    local level = GetUnitLevel("reticleover")
    if level and level > 0 then table.insert(parts, "Level " .. level) end
    local cp = GetUnitChampionPoints and GetUnitChampionPoints("reticleover") or 0
    if cp and cp > 0 then table.insert(parts, "CP " .. cp) end
    if isPlayer then
        local display = GetUnitDisplayName and GetUnitDisplayName("reticleover") or ""
        if display ~= "" then table.insert(parts, display) end
    end
    if IsUnitDead("reticleover") then table.insert(parts, "dead") end
    IB.tSub:SetText(table.concat(parts, "  -  "))

    -- prikazuj samo kad je HUD na ekranu
    local hudShown = not SCENE_MANAGER or SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    w:SetHidden(not hudShown)
end

local function HideDefaultTarget()
    if not IB.sv.targetHideDefault then return end
    local frame = UNIT_FRAMES and UNIT_FRAMES.GetFrame and UNIT_FRAMES:GetFrame("reticleover")
    if frame and frame.SetHiddenForReason then
        frame:SetHiddenForReason("ImperialBars", true)
    elseif ZO_TargetUnitFramereticleover then
        ZO_TargetUnitFramereticleover:SetAlpha(0)
    end
end

------------------------------------------------------------
-- Tvoji DoT efekti na meti: ikonice sa odbrojavanjem uz traku mete
------------------------------------------------------------
IB.dots = {}
local DOT_GOLD = { 0.97, 0.89, 0.66 }
local DOT_SOON = { 0.90, 0.60, 0.32 }

local function GetDot(i)
    local d = IB.dots[i]
    if d then return d end
    local w = IB.tw
    d = {}
    d.border = WM:CreateControl(nil, w, CT_TEXTURE)
    d.border:SetColor(0.10, 0.06, 0.03, 1)
    d.border:SetDrawLayer(DL_CONTROLS)
    d.border:SetDrawLevel(1)
    d.gold = WM:CreateControl(nil, w, CT_TEXTURE)
    d.gold:SetColor(0.79, 0.65, 0.35, 1)
    d.gold:SetDrawLayer(DL_CONTROLS)
    d.gold:SetDrawLevel(2)
    d.icon = WM:CreateControl(nil, w, CT_TEXTURE)
    d.icon:SetDrawLayer(DL_CONTROLS)
    d.icon:SetDrawLevel(3)
    d.time = WM:CreateControl(nil, w, CT_LABEL)
    d.time:SetDrawLayer(DL_OVERLAY)
    d.time:SetDrawLevel(6)
    d.time:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    d.stack = WM:CreateControl(nil, w, CT_LABEL)
    d.stack:SetDrawLayer(DL_OVERLAY)
    d.stack:SetDrawLevel(6)
    d.stack:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    d.stack:SetColor(1, 1, 1, 1)
    IB.dots[i] = d
    return d
end

local function HideDot(d)
    d.border:SetHidden(true); d.gold:SetHidden(true); d.icon:SetHidden(true)
    d.time:SetHidden(true); d.stack:SetHidden(true)
end

------------------------------------------------------------
-- Taunt: da li je meta tauntovana na tebe i koliko jos
------------------------------------------------------------
local TAUNT_IDS = { [38254] = true }            -- "Taunt"
local IMMUNE_IDS = { [52788] = true }           -- "Taunt Immunity"

function IB.IsTauntEffect(name, abilityId)
    if abilityId and TAUNT_IDS[abilityId] then return true end
    name = zo_strformat("<<1>>", name or "")
    return name == "Taunt"
end

local function IsImmuneEffect(name, abilityId)
    if abilityId and IMMUNE_IDS[abilityId] then return true end
    name = zo_strformat("<<1>>", name or "")
    return name == "Taunt Immunity"
end

local function TauntUI()
    if IB.taunt then return IB.taunt end
    local w = IB.tw
    local t = {}
    t.border = WM:CreateControl(nil, w, CT_TEXTURE)
    t.border:SetColor(0.10, 0.06, 0.03, 1)
    t.border:SetDrawLayer(DL_CONTROLS); t.border:SetDrawLevel(1)
    t.gold = WM:CreateControl(nil, w, CT_TEXTURE)
    t.gold:SetColor(0.85, 0.70, 0.38, 1)
    t.gold:SetDrawLayer(DL_CONTROLS); t.gold:SetDrawLevel(2)
    t.icon = WM:CreateControl(nil, w, CT_TEXTURE)
    t.icon:SetDrawLayer(DL_CONTROLS); t.icon:SetDrawLevel(3)
    t.label = WM:CreateControl(nil, w, CT_LABEL)
    t.label:SetDrawLayer(DL_OVERLAY); t.label:SetDrawLevel(6)
    t.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    -- zlatni obod oko trake mete dok je taunt na tebi
    t.edges = {}
    for i = 1, 4 do
        local e = WM:CreateControl(nil, w, CT_TEXTURE)
        e:SetColor(1.0, 0.84, 0.42, 1)
        e:SetDrawLayer(DL_OVERLAY); e:SetDrawLevel(2)
        t.edges[i] = e
    end
    IB.taunt = t
    return t
end

local function ShowTaunt(t, show)
    t.border:SetHidden(not show); t.gold:SetHidden(not show); t.icon:SetHidden(not show); t.label:SetHidden(not show)
end

function IB.UpdateTaunt()
    if not IB.tw then return end
    local t = TauntUI()
    local sv = IB.sv
    local tauntLeft, tauntIcon, immuneLeft, immuneIcon
    if sv.taunt and not IB.tw:IsHidden() and DoesUnitExist("reticleover") then
        local now = GetFrameTimeSeconds()
        for i = 1, GetNumBuffs("reticleover") do
            local name, started, ending, _, _, icon, _, _, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo("reticleover", i)
            if ending and ending > now then
                if castByPlayer and IB.IsTauntEffect(name, abilityId) then
                    tauntLeft, tauntIcon = ending - now, icon
                elseif IsImmuneEffect(name, abilityId) then
                    immuneLeft, immuneIcon = ending - now, icon
                end
            end
        end
    end

    local left = tauntLeft or immuneLeft
    if not left then
        ShowTaunt(t, false)
        for _, e in ipairs(t.edges) do e:SetHidden(true) end
        return
    end

    local now = GetFrameTimeSeconds()
    local pulse = 0.775 + 0.225 * math.cos(now * 2 * math.pi * 1.2)
    local size = math.max(18, math.floor(sv.targetNameSize * 1.1))

    t.border:ClearAnchors()
    t.border:SetAnchor(LEFT, IB.tName, RIGHT, 10, 0)
    t.border:SetDimensions(size + 4, size + 4)
    t.gold:ClearAnchors(); t.gold:SetAnchor(CENTER, t.border, CENTER, 0, 0); t.gold:SetDimensions(size + 2, size + 2)
    t.icon:ClearAnchors(); t.icon:SetAnchor(CENTER, t.border, CENTER, 0, 0); t.icon:SetDimensions(size - 2, size - 2)
    t.icon:SetTexture((tauntLeft and tauntIcon) or immuneIcon or "")
    t.label:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", math.max(12, math.floor(sv.targetNameSize * 0.85))))
    t.label:ClearAnchors()
    t.label:SetAnchor(LEFT, t.border, RIGHT, 5, 0)

    local text = left < 10 and string.format("%.1f", left) or tostring(math.ceil(left))
    if tauntLeft then
        t.label:SetText("Taunt " .. text)
        if left <= sv.dotSoon then
            t.label:SetColor(0.90, 0.60, 0.32, 1); t.label:SetAlpha(pulse)
        else
            t.label:SetColor(1.0, 0.86, 0.45, 1); t.label:SetAlpha(1)
        end
        t.icon:SetDesaturation(0)
    else
        t.label:SetText("Immune " .. text)
        t.label:SetColor(0.75, 0.72, 0.68, 1); t.label:SetAlpha(1)
        t.icon:SetDesaturation(1)
    end
    ShowTaunt(t, true)

    -- zlatni obod oko trake mete (samo dok je taunt na tebi)
    local f = IB.tbar.frame
    local e = t.edges
    for _, x in ipairs(e) do x:ClearAnchors() end
    e[1]:SetAnchor(BOTTOMLEFT, f, TOPLEFT, 0, 0); e[1]:SetAnchor(BOTTOMRIGHT, f, TOPRIGHT, 0, 0); e[1]:SetHeight(2)
    e[2]:SetAnchor(TOPLEFT, f, BOTTOMLEFT, 0, 0); e[2]:SetAnchor(TOPRIGHT, f, BOTTOMRIGHT, 0, 0); e[2]:SetHeight(2)
    e[3]:SetAnchor(TOPRIGHT, f, TOPLEFT, 0, -2); e[3]:SetAnchor(BOTTOMRIGHT, f, BOTTOMLEFT, 0, 2); e[3]:SetWidth(2)
    e[4]:SetAnchor(TOPLEFT, f, TOPRIGHT, 0, -2); e[4]:SetAnchor(BOTTOMLEFT, f, BOTTOMRIGHT, 0, 2); e[4]:SetWidth(2)
    for _, x in ipairs(e) do
        x:SetHidden(not tauntLeft)
        x:SetAlpha(0.55 + 0.45 * pulse)
    end
end

function IB.UpdateDots()
    local sv = IB.sv
    local count = 0
    if sv.dots and IB.tw and not IB.tw:IsHidden() and DoesUnitExist("reticleover") then
        local now = GetFrameTimeSeconds()
        local list = {}
        for i = 1, GetNumBuffs("reticleover") do
            local name, started, ending, _, stacks, icon, _, _, _, _, abilityId, _, castByPlayer = GetUnitBuffInfo("reticleover", i)
            if castByPlayer and started and ending and ending > started and ending > now and icon and icon ~= ""
                and not IB.IsTauntEffect(name, abilityId) then
                table.insert(list, { left = ending - now, icon = icon, stacks = stacks or 0 })
            end
        end
        table.sort(list, function(a, b) return a.left < b.left end)
        count = math.min(#list, sv.dotMax)

        local size, gap = sv.dotSize, 4
        local rowW = count * size + (count - 1) * gap
        local pulse = 0.775 + 0.225 * math.cos(now * 2 * math.pi * 1.2)
        local fontSize = math.max(10, math.floor(size * 0.5))
        for i = 1, count do
            local e, d = list[i], GetDot(i)
            local x = -rowW / 2 + (i - 1) * (size + gap) + size / 2
            local anchorTo, point, relPoint, y
            if sv.dotPos == "above" then
                anchorTo, point, relPoint, y = IB.tName, BOTTOM, TOP, -4 - fontSize
            else
                anchorTo, point, relPoint, y = IB.tbar.frame, TOP, BOTTOM, 2
            end
            d.border:ClearAnchors()
            d.border:SetAnchor(point, anchorTo, relPoint, x, y)
            d.border:SetDimensions(size + 4, size + 4)
            d.gold:ClearAnchors()
            d.gold:SetAnchor(CENTER, d.border, CENTER, 0, 0)
            d.gold:SetDimensions(size + 2, size + 2)
            d.icon:ClearAnchors()
            d.icon:SetAnchor(CENTER, d.border, CENTER, 0, 0)
            d.icon:SetDimensions(size - 2, size - 2)
            d.icon:SetTexture(e.icon)

            d.time:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", fontSize))
            d.time:ClearAnchors()
            if sv.dotPos == "above" then
                d.time:SetAnchor(BOTTOM, d.border, TOP, 0, 1)
            else
                d.time:SetAnchor(TOP, d.border, BOTTOM, 0, -1)
            end
            d.time:SetText(e.left < 10 and string.format("%.1f", e.left) or tostring(math.ceil(e.left)))
            if e.left <= sv.dotSoon then
                d.time:SetColor(DOT_SOON[1], DOT_SOON[2], DOT_SOON[3], 1)
                d.time:SetAlpha(pulse)
            else
                d.time:SetColor(DOT_GOLD[1], DOT_GOLD[2], DOT_GOLD[3], 1)
                d.time:SetAlpha(1)
            end

            d.stack:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", math.max(9, math.floor(size * 0.38))))
            d.stack:ClearAnchors()
            d.stack:SetAnchor(BOTTOMRIGHT, d.icon, BOTTOMRIGHT, 1, 2)
            d.stack:SetText(e.stacks > 1 and tostring(e.stacks) or "")

            d.border:SetHidden(false); d.gold:SetHidden(false); d.icon:SetHidden(false)
            d.time:SetHidden(false); d.stack:SetHidden(e.stacks <= 1)
        end
    end
    for i = count + 1, #IB.dots do HideDot(IB.dots[i]) end
end

function IB.InitTarget()
    IB.CreateTarget()
    IB.LayoutTarget()
    HideDefaultTarget()
    EM:RegisterForEvent(IB.name .. "_Target", EVENT_RETICLE_TARGET_CHANGED, IB.UpdateTarget)
    EM:RegisterForEvent(IB.name .. "_TargetHP", EVENT_POWER_UPDATE, IB.UpdateTarget)
    EM:AddFilterForEvent(IB.name .. "_TargetHP", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, "reticleover",
        REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    EM:RegisterForEvent(IB.name .. "_TargetDeath", EVENT_UNIT_DEATH_STATE_CHANGED, IB.UpdateTarget)
    EM:AddFilterForEvent(IB.name .. "_TargetDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
    -- sakrij traku mete kad se otvori meni (i vrati kad se zatvori)
    EM:RegisterForUpdate(IB.name .. "_TargetHud", 250, function()
        if IB.tw and not IB.tw:IsHidden() then IB.UpdateTarget() end
    end)
    -- DoT ikonice se osvezavaju 10 puta u sekundi (zbog desetinki)
    EM:RegisterForUpdate(IB.name .. "_Dots", 100, function()
        IB.UpdateDots()
        IB.UpdateTaunt()
    end)
end


------------------------------------------------------------
-- Companion: ime i health u maloj imperijalnoj traci
------------------------------------------------------------
local COMP = "companion"

function IB.CreateCompanion()
    local w = WM:CreateTopLevelWindow("ImperialBarsCompanion")
    IB.cw = w
    w:SetClampedToScreen(true)
    w:SetHidden(true)
    w:SetHandler("OnMoveStop", function(self)
        local _, point, _, rel, x, y = self:GetAnchor(0)
        local sv = IB.sv
        sv.compPoint, sv.compRel, sv.compX, sv.compY = point, rel, x, y
    end)

    -- vidljiva pozadina dok je traka otkljucana
    IB.cMoveBg = WM:CreateControl(nil, w, CT_TEXTURE)
    IB.cMoveBg:SetDrawLayer(DL_BACKGROUND)
    IB.cMoveBg:SetDrawLevel(0)
    IB.cMoveBg:SetColor(0.79, 0.65, 0.35, 0.25)
    IB.cMoveBg:SetAnchorFill(w)

    local c = { def = { anchor = "left" } }
    IB.cbar = c
    c.track = WM:CreateControl(nil, w, CT_TEXTURE)
    c.track:SetTexture(TEX .. "track.dds")
    c.track:SetDrawLayer(DL_BACKGROUND)
    c.track:SetDrawLevel(1)
    c.track:SetAlpha(0.92)
    c.fill = WM:CreateControl(nil, w, CT_TEXTURE)
    c.fill:SetTexture(TEX .. "fill_health.dds")
    c.fill:SetDrawLayer(DL_CONTROLS)
    c.fill:SetDrawLevel(1)
    c.frame = WM:CreateControl(nil, w, CT_TEXTURE)
    c.frame:SetTexture(TEX .. "bar_frame.dds")
    c.frame:SetDrawLayer(DL_OVERLAY)
    c.frame:SetDrawLevel(1)
    c.label = TargetLabel(w, string.format(FONT, 12), { 0.96, 0.92, 0.81 })
    c.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    IB.cName = TargetLabel(w, "$(ANTIQUE_FONT)|17|soft-shadow-thick", { 0.97, 0.92, 0.80 })
end

function IB.LayoutCompanion()
    local sv, w, c = IB.sv, IB.cw, IB.cbar
    if not w then return end
    local bw = sv.compWidth
    local bh = TEX_H * bw / TEX_W
    local nameH = 20
    w:SetDimensions(bw, bh + nameH)
    w:ClearAnchors()
    w:SetAnchor(sv.compPoint, GuiRoot, sv.compRel, sv.compX, sv.compY)
    w:SetMovable(not sv.compLocked)
    w:SetMouseEnabled(not sv.compLocked)
    IB.cMoveBg:SetHidden(sv.compLocked)

    IB.cName:ClearAnchors()
    IB.cName:SetAnchor(BOTTOM, c.frame, TOP, 0, 6)
    c.frame:ClearAnchors()
    c.frame:SetAnchor(TOPLEFT, w, TOPLEFT, 0, nameH)
    c.frame:SetDimensions(bw, bh)
    local wx = WIN_X0 * bw / TEX_W
    local wy = WIN_Y0 * bh / TEX_H
    local ww = (WIN_X1 - WIN_X0) * bw / TEX_W
    local wh = (WIN_Y1 - WIN_Y0) * bh / TEX_H
    c.width = ww
    c.track:ClearAnchors()
    c.track:SetAnchor(TOPLEFT, w, TOPLEFT, wx, nameH + wy)
    c.track:SetDimensions(ww, wh)
    c.fill:SetHeight(wh)
    c.label:ClearAnchors()
    c.label:SetAnchor(CENTER, c.track, CENTER, 0, 0)
    c.label:SetFont(string.format(FONT, math.max(10, math.floor(wh * 0.85))))
    IB.UpdateCompanion()
end

function IB.UpdateCompanion()
    local sv, w, c = IB.sv, IB.cw, IB.cbar
    if not w then return end
    local hudShown = not SCENE_MANAGER or SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local exists = DoesUnitExist(COMP)
    -- otkljucana traka se vidi i bez companiona, da bi mogla da se namesti
    if not sv.companion or not hudShown or (not exists and sv.compLocked) then
        w:SetHidden(true)
        return
    end
    w:SetHidden(false)
    if not exists then
        IB.cName:SetText("Companion")
        c.shown = 1
        ApplyFill(c)
        c.label:SetText("")
        return
    end
    local cur, _, max = GetUnitPower(COMP, COMBAT_MECHANIC_FLAGS_HEALTH)
    cur, max = cur or 0, max or 0
    c.shown = (max > 0) and zo_clamp(cur / max, 0, 1) or 0
    ApplyFill(c)
    local name = zo_strformat("<<C:1>>", GetUnitName(COMP))
    if IsUnitDead(COMP) then
        name = name .. "  |cE0574Adown|r"
        c.label:SetText("")
    else
        c.label:SetText(ZO_CommaDelimitNumber(cur) .. " / " .. ZO_CommaDelimitNumber(max))
    end
    IB.cName:SetText(name)
end

function IB.InitCompanion()
    IB.CreateCompanion()
    IB.LayoutCompanion()
    EM:RegisterForEvent(IB.name .. "_CompHP", EVENT_POWER_UPDATE, IB.UpdateCompanion)
    EM:AddFilterForEvent(IB.name .. "_CompHP", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, COMP,
        REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    -- companion dolazi i odlazi (prizivanje, zone), a meniji sakrivaju HUD
    EM:RegisterForUpdate(IB.name .. "_Comp", 250, IB.UpdateCompanion)
end

------------------------------------------------------------
-- Komande: /ibars
------------------------------------------------------------
local function PrintHelp()
    Print("Commands:")
    d("  /ibars unlock     - unlock and move the frame (press . for the cursor)")
    d("  /ibars lock       - lock the frame")
    d("  /ibars size 350   - width of one bar (everything else adjusts)")
    d("  /ibars format cur | curmax | full")
    d("     cur = 18,250   curmax = 18,250 / 24,000   full = with percent")
    d("  /ibars text on | off     - numbers on the bars")
    d("  /ibars smooth on | off   - smooth bar filling")
    d("  /ibars default on | off  - default game bars (needs /reloadui)")
    d("  /ibars reset      - reset the frame position and size")
    d("  /ibars target on | off      - target bar (yellow neutral, green friendly, red hostile)")
    d("  /ibars target unlock | lock - move the target bar")
    d("  /ibars target 380           - target bar width")
    d("  /ibars target name 26       - target name size")
    d("  /ibars target info 18       - size of the line under the name (level, CP, @name)")
    d("  /ibars target default       - show / hide the default target frame")
    d("  /ibars target reset         - reset the target bar position")
    d("  /ibars dots on | off        - your DoTs on the target (icons with countdown)")
    d("  /ibars dots below | above   - below the target bar or above the name")
    d("  /ibars dots size 30         - icon size")
    d("  /ibars dots max 8           - max icons in a row")
    d("  /ibars companion on | off   - companion bar (name and health)")
    d("  /ibars companion unlock | lock - move the companion bar")
    d("  /ibars companion 240        - companion bar width")
    d("  /ibars companion reset      - reset the companion bar position")
    d("  /ibars reticle on | off     - crosshair turns red in combat")
    d("  /ibars merchant on | off    - \"Merchant\" tag next to vendor names")
    d("  /ibars taunt on | off       - taunt on you: icon with countdown next to the target name")
    d("  /ibars shield on | off      - damage shield over the health bar")
end

local function HandleSlash(args)
    local cmd, val, extra = zo_strsplit(" ", args or "")
    cmd = cmd and string.lower(cmd) or ""
    local num = tonumber(val)
    local sv = IB.sv

    if cmd == "unlock" then
        IB.SetLocked(false)
        Print("Unlocked. Press . (period) to get the cursor and drag the frame.")
    elseif cmd == "lock" then
        IB.SetLocked(true)
        Print("Locked.")
    elseif (cmd == "size" or cmd == "width") and num then
        sv.width = zo_clamp(math.floor(num), 150, 900)
        IB.Layout()
    elseif cmd == "format" and (val == "cur" or val == "curmax" or val == "full") then
        sv.format = val
        IB.Layout()
    elseif cmd == "text" and (val == "on" or val == "off") then
        sv.showText = (val == "on")
        IB.Layout()
    elseif cmd == "smooth" and (val == "on" or val == "off") then
        sv.smooth = (val == "on")
        IB.RefreshAll()
    elseif cmd == "default" and (val == "on" or val == "off") then
        sv.hideDefault = (val == "off")
        Print("Saved. Type /reloadui to apply.")
    elseif cmd == "shield" and (val == "on" or val == "off") then
        sv.shield = (val == "on")
        Print("Shield over health bar: " .. (sv.shield and "on" or "off"))
        SetShield(IB.shieldValue)
    elseif cmd == "companion" then
        local sub = val and string.lower(val) or ""
        if sub == "on" or sub == "off" then
            sv.companion = (sub == "on")
            Print("Companion bar: " .. (sv.companion and "on" or "off"))
        elseif sub == "unlock" or sub == "lock" then
            sv.compLocked = (sub == "lock")
            Print(sv.compLocked and "Companion bar locked."
                or "Companion bar unlocked. Press . (period) and drag it.")
        elseif sub == "reset" then
            sv.compPoint, sv.compRel, sv.compX, sv.compY = defaults.compPoint, defaults.compRel, defaults.compX, defaults.compY
            sv.compWidth = defaults.compWidth
            Print("Companion bar reset to its default position.")
        elseif tonumber(sub) then
            sv.compWidth = zo_clamp(math.floor(tonumber(sub)), 120, 600)
        end
        IB.LayoutCompanion()
    elseif cmd == "reticle" and (val == "on" or val == "off") then
        sv.combatReticle = (val == "on")
        Print("Red crosshair in combat: " .. (sv.combatReticle and "on" or "off"))
    elseif cmd == "merchant" and (val == "on" or val == "off") then
        sv.merchant = (val == "on")
        Print("Merchant tag: " .. (sv.merchant and "on" or "off"))
        IB.UpdateTarget()
    elseif cmd == "taunt" and (val == "on" or val == "off") then
        sv.taunt = (val == "on")
        Print("Taunt on target: " .. (sv.taunt and "on" or "off"))
        IB.UpdateTaunt()
    elseif cmd == "dots" then
        local sub = val and string.lower(val) or ""
        if sub == "on" or sub == "off" then
            sv.dots = (sub == "on")
            Print("DoTs on target: " .. (sv.dots and "on" or "off"))
        elseif sub == "above" or sub == "below" then
            sv.dotPos = sub
            Print(sub == "above" and "DoTs are above the target name." or "DoTs are below the target bar.")
        elseif sub == "size" and tonumber(extra) then
            sv.dotSize = zo_clamp(math.floor(tonumber(extra)), 16, 64)
        elseif sub == "max" and tonumber(extra) then
            sv.dotMax = zo_clamp(math.floor(tonumber(extra)), 1, 16)
        else
            Print("/ibars dots on | off | above | below | size 30 | max 8")
        end
        IB.UpdateDots()
    elseif cmd == "target" then
        local sub = val and string.lower(val) or ""
        if sub == "on" or sub == "off" then
            sv.target = (sub == "on")
            Print("Target bar: " .. (sv.target and "on" or "off"))
        elseif sub == "unlock" or sub == "lock" then
            sv.targetLocked = (sub == "lock")
            Print(sv.targetLocked and "Target bar locked." or "Target bar unlocked. Target something, press . (period) and drag it.")
        elseif sub == "default" then
            sv.targetHideDefault = not sv.targetHideDefault
            Print("Default target frame: " .. (sv.targetHideDefault and "hidden" or "shown") .. ". Type /reloadui.")
        elseif sub == "name" and tonumber(extra) then
            sv.targetNameSize = zo_clamp(math.floor(tonumber(extra)), 10, 48)
        elseif sub == "info" and tonumber(extra) then
            sv.targetInfoSize = zo_clamp(math.floor(tonumber(extra)), 8, 36)
        elseif tonumber(sub) then
            sv.targetWidth = zo_clamp(math.floor(tonumber(sub)), 150, 900)
        elseif sub == "reset" then
            sv.targetPoint, sv.targetRel, sv.targetX, sv.targetY = defaults.targetPoint, defaults.targetRel, defaults.targetX, defaults.targetY
            sv.targetWidth = defaults.targetWidth
            sv.targetNameSize, sv.targetInfoSize = defaults.targetNameSize, defaults.targetInfoSize
        end
        IB.LayoutTarget()
        IB.UpdateTarget()
    elseif cmd == "reset" then
        sv.point, sv.relPoint, sv.x, sv.y = defaults.point, defaults.relPoint, defaults.x, defaults.y
        sv.width = defaults.width
        IB.SetLocked(true)
        IB.Layout()
        Print("Frame reset to its default position.")
    else
        PrintHelp()
    end
end

------------------------------------------------------------
-- Pokretanje
------------------------------------------------------------
------------------------------------------------------------
-- Nisan u borbi: nisan na sredini ekrana pocrveni dok si u borbi
------------------------------------------------------------
local RETICLE_NORMAL = { 1, 1, 1 }
local RETICLE_COMBAT = { 0.92, 0.16, 0.12 }
IB.reticleCol = { 1, 1, 1 }

local function ReticleControls()
    return { _G["ZO_ReticleContainerReticle"] }
end

function IB.UpdateReticle()
    local want = (IB.sv.combatReticle and IsUnitInCombat("player")) and RETICLE_COMBAT or RETICLE_NORMAL
    local c = IB.reticleCol
    -- blag prelaz boje (oko pola sekunde)
    for i = 1, 3 do
        local diff = want[i] - c[i]
        if math.abs(diff) < 0.02 then c[i] = want[i] else c[i] = c[i] + diff * 0.35 end
    end
    for _, ctrl in ipairs(ReticleControls()) do
        if ctrl.SetColor then ctrl:SetColor(c[1], c[2], c[3], 1) end
    end
end

function IB.InitReticle()
    EM:RegisterForEvent(IB.name .. "_Reticle", EVENT_PLAYER_COMBAT_STATE, IB.UpdateReticle)
    -- igra ponekad sama vrati boju nisana, zato je stalno osvezavamo
    EM:RegisterForUpdate(IB.name .. "_Reticle", 50, IB.UpdateReticle)
end

local function Initialize()
    IB.sv = ZO_SavedVars:NewAccountWide("ImperialBars_SV", 2, nil, defaults)

    local tlw = WM:CreateTopLevelWindow("ImperialBarsWindow")
    IB.tlw = tlw
    tlw:SetClampedToScreen(true)
    tlw:SetHidden(true)
    tlw:SetHandler("OnMoveStop", OnMoveStop)
    tlw:SetHandler("OnUpdate", OnUpdate)

    -- vidljiva pozadina dok je okvir otkljucan
    IB.moveBg = WM:CreateControl(nil, tlw, CT_TEXTURE)
    IB.moveBg:SetDrawLayer(DL_BACKGROUND)
    IB.moveBg:SetDrawLevel(0)
    IB.moveBg:SetColor(0.79, 0.65, 0.35, 0.25)
    IB.moveBg:SetAnchorFill(tlw)

    for _, def in ipairs(BAR_DEFS) do
        local bar = { def = def, cur = 0, max = 0 }

        bar.track = WM:CreateControl(nil, tlw, CT_TEXTURE)
        bar.track:SetTexture(TEX .. "track.dds")
        bar.track:SetDrawLayer(DL_BACKGROUND)
        bar.track:SetDrawLevel(1)
        bar.track:SetAlpha(0.92)

        bar.fill = WM:CreateControl(nil, tlw, CT_TEXTURE)
        bar.fill:SetTexture(def.fill)
        bar.fill:SetDrawLayer(DL_CONTROLS)
        bar.fill:SetDrawLevel(1)

        bar.label = WM:CreateControl(nil, tlw, CT_LABEL)
        bar.label:SetDrawLayer(DL_OVERLAY)
        bar.label:SetDrawLevel(5)
        bar.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        bar.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        bar.label:SetColor(0.96, 0.92, 0.81, 1)

        -- zlatni okvir trake ide preko nje
        bar.frame = WM:CreateControl(nil, tlw, CT_TEXTURE)
        bar.frame:SetTexture(TEX .. "bar_frame.dds")
        bar.frame:SetDrawLayer(DL_OVERLAY)
        bar.frame:SetDrawLevel(1)

        table.insert(IB.bars, bar)
        IB.byType[def.powerType] = bar
    end

    -- imperijalni medaljon izmedju magicke i stamine
    IB.medal = WM:CreateControl(nil, tlw, CT_TEXTURE)
    IB.medal:SetTexture(TEX .. "medallion.dds")
    IB.medal:SetDrawLayer(DL_OVERLAY)
    IB.medal:SetDrawLevel(3)

    IB.Layout()
    IB.SetLocked(IB.sv.locked)

    -- prikazuj samo na HUD-u, ne u menijima
    local fragment = ZO_HUDFadeSceneFragment:New(tlw)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)

    EM:RegisterForEvent(IB.name, EVENT_POWER_UPDATE, OnPowerUpdate)
    EM:AddFilterForEvent(IB.name, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(IB.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)

    SLASH_COMMANDS["/ibars"] = HandleSlash

    IB.InitShield()
    IB.InitTarget()
    IB.InitReticle()
    IB.InitCompanion()
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= "ImperialUISuite" or not ImperialUI.IsOn("ImperialBars") then return end
    EM:UnregisterForEvent(IB.name, EVENT_ADD_ON_LOADED)
    Initialize()
end

EM:RegisterForEvent(IB.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

end
