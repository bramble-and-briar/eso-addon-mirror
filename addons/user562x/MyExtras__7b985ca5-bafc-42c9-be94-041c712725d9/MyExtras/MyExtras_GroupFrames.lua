local ME = MyExtras
local GF = {}
ME.GroupFrames = GF

--------------------------------------------------
-- Config
--------------------------------------------------
local EVENT_NAME    = ME.name .. "_GroupFrames"
local MAX_MEMBERS   = 12
local FLUSH_MS      = 100
local DEAD_TICKS    = 3
local SAFETY_TICKS  = 50
local REBUILD_MS    = 100
local POINTER_MS    = 0
local MOVE_SPEED    = 500
local SCALE_SPEED   = 10
local SIZE_MIN      = 14
local SIZE_MAX      = 40
local ARROW_LIFT    = 50
local BASE_SIZE     = 20
local BAR_W         = 191
local BAR_H         = 29
local ICON_SIZE     = 28
local SIDE_PAD      = 3
local CARD_H        = 36
local CARD_GAP      = 4
local CARD_CORNER   = 6
local CROWN_SIZE    = 20
local COVER_ALPHA   = 200 / 255
local EFFECT_MS     = 33
local PULSE_BASE_MS = 4500
local RAINBOW_BASE_MS = 9000
local RAINBOW_SLICES = 14
local RAINBOW_COLORS = {
    { 1, 0.13, 0.13 }, { 1, 0.6, 0 }, { 1, 0.93, 0 }, { 0.2, 0.87, 0.2 },
    { 0, 0.8, 0.8 }, { 0.2, 0.6, 1 }, { 0.73, 0.27, 0.93 },
}
local LINE_H        = 4
local TEXT_SIZE     = 18
local MAX_ULT       = 500
local MARKER_SIZE   = 3

local LEADER_ICON = "EsoUI/Art/UnitFrames/Gamepad/gp_Group_Leader.dds"

local NAME_DEAD    = { 1, 0.25, 0.25 }
local NAME_RESSING = { 1, 0.9, 0.2 }
local NAME_PENDING = { 0.3, 1, 0.3 }
local EDGE_NORMAL  = { 0.55, 0.55, 0.55 }
local EDGE_CAMP    = { 1, 0.15, 0.15 }

local SHIELD_COLOR = { 1, 1, 1, 0.45 }
local TRAUMA_COLOR = { 0.45, 0.1, 0.55, 0.85 }
local MAG_COLOR    = { 0.008, 0.322, 0.780, 1 }
local STAM_COLOR   = { 0, 1, 0, 1 }

local SCOPED = {
    gfShow          = false,
    gfPvpOnly       = false,
    gfHideGame      = true,
    gfColumns       = 2,
    gfOrder         = "myextras",
    gfRaidColumn1   = {},
    gfWatch         = {},
    gfMagStam       = false,
    gfText          = "ultPercent",
    gfFont          = "EsoUI/Common/Fonts/FTN57.otf",
    gfSize          = 20,
    gfStretch       = 100,
    gfPosX          = 40,
    gfPosY          = 260,
    gfOpacity       = 100,
    gfHealthColor   = { r = 0.62, g = 0.13, b = 0.13, a = 1 },
    gfUltColor      = { r = 0.12, g = 0.70, b = 0.65, a = 1 },
    gfUltEffect     = "none",
    gfEffectOn      = "me",
    gfPulseSpeed    = 10,
    gfRainbowSpeed  = 10,
    gfLeaderMarker  = false,
    gfMarkerHeight  = 4,
    gfLeaderArrow   = false,
}
GF.defaults = SCOPED
local DEFAULTS = SCOPED

local scope = ME:NewScope("groupFramesCharSettings")
scope:AddDefaults(SCOPED, "groupFrames")

GF.columnChoices = {
    { name = "1 Column",  value = 1 },
    { name = "2 Columns", value = 2 },
}

GF.orderChoices = {
    { name = "Game's Default",   value = "game"     },
    { name = "MyExtras Default", value = "myextras" },
    { name = "Crown's Layout",     value = "lead" },
}

local ROLE_RANK = {
    [LFG_ROLE_TANK] = 1,
    [LFG_ROLE_HEAL] = 2,
}

GF.effectChoices = {
    { name = "None",    value = "none"    },
    { name = "Pulse",   value = "pulse"   },
    { name = "Rainbow", value = "rainbow" },
}

GF.effectOnChoices = {
    { name = "Only Me",           value = "me"       },
    { name = "Everyone",          value = "everyone" },
    { name = "Watched Ultimates", value = "watched"  },
}

GF.textChoices = {
    { name = "Ultimate Percent", value = "ultPercent" },
    { name = "Ultimate Points",  value = "ultPoints"  },
    { name = "Health",           value = "health"     },
}

local PREVIEW = {
    { name = "Group Member 1",  leader = true, you = true, role = LFG_ROLE_TANK, classId = 1,   health = 1,    ult = 500, cost1 = 250, cost2 = 200, mag = 60,  stam = 90 },
    { name = "Group Member 2",  role = LFG_ROLE_HEAL, classId = 6,   health = 0.8, shield = 0.3, ult = 120, cost1 = 250, cost2 = 175, mag = 85, stam = 40 },
    { name = "Group Member 3",  role = LFG_ROLE_DPS,  classId = 117, health = 0.55, trauma = 0.15, ult = 210, cost1 = 200, cost2 = 250, mag = 30, stam = 70 },
    { name = "Group Member 4",  role = LFG_ROLE_DPS,  classId = 3,   dead = true },
    { name = "Group Member 5",  role = LFG_ROLE_DPS,  classId = 2,   dead = true, ressing = true },
    { name = "Group Member 6",  role = LFG_ROLE_HEAL, classId = 4,   dead = true, pending = true },
    { name = "Group Member 7",  role = LFG_ROLE_DPS,  classId = 5,   health = 0.9, outOfRange = true },
    { name = "Group Member 8",  role = LFG_ROLE_DPS,  classId = 1,   offline = true },
    { name = "Group Member 9",  role = LFG_ROLE_DPS,  classId = 6,   health = 0.7, camp = true, ult = 75, cost1 = 150, cost2 = 150, mag = 50, stam = 50 },
    { name = "Group Member 10", role = LFG_ROLE_TANK, classId = 117, health = 0.95 },
    { name = "Group Member 11", role = LFG_ROLE_DPS,  classId = 3,   health = 0.35, ult = 300, cost1 = 250, cost2 = 250, mag = 15, stam = 95 },
    { name = "Group Member 12", role = LFG_ROLE_DPS,  classId = 2,   health = 0.65, shield = 0.5 },
}

GF.preview = false
GF.moving  = false

local listening    = false
local ticking      = false
local pointing     = false
local hidingGame   = false
local frames       = {}
local tagFrames    = {}
local visuals      = {}
local memberCount  = 0
local dirty        = {}
local liveData     = {}
local flushCount   = 0
local layoutKey    = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return scope:Settings()
end

local function Font(size)
    return string.format("%s|%d|thick-outline", SV().gfFont, size)
end

local function SampleFont()
    return string.format("%s|40|soft-shadow-thick", SV().gfFont)
end

local function ColorOf(c, fallback)
    if type(c) ~= "table" then c = fallback end
    return c.r or 1, c.g or 1, c.b or 1
end

local function Short(value)
    value = zo_floor((value or 0) + 0.5)
    if value >= 1000000 then return string.format("%.1fM", value / 1000000) end
    if value >= 1000 then return string.format("%.1fK", value / 1000) end
    return tostring(value)
end

local function Solid(name, parent, level, color)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    c:SetEdgeTexture("", 1, 1, 1, 0)
    c:SetEdgeColor(0, 0, 0, 0)
    c:SetCenterColor(color[1], color[2], color[3], color[4] or 1)
    c:SetDrawLevel(level)
    return c
end

local function Texture(name, parent, level)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    c:SetDrawLevel(level)
    return c
end

local function Label(name, parent, align)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    c:SetHorizontalAlignment(align)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    c:SetColor(1, 1, 1, 1)
    c:SetDrawLevel(6)
    return c
end

local CHAT_TAG = "Group"
local MAX_COLUMN = 6

local function Say(text)
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. text)
end

local function UltName(abilityId)
    if not abilityId or abilityId <= 0 then return nil end
    local name = GetAbilityName(abilityId)
    if not name or name == "" then return nil end
    return ZO_CachedStrFormat("<<1>>", name)
end

local function WatchSet()
    local set = {}
    local list = SV().gfWatch
    if type(list) == "table" then
        for i = 1, #list do set[list[i]] = true end
    end
    return set
end

local function ByRole(a, b)
    local rankA = ROLE_RANK[a.role] or 3
    local rankB = ROLE_RANK[b.role] or 3
    if rankA ~= rankB then return rankA < rankB end
    return (a.index or 0) < (b.index or 0)
end

local function RoleIcon(role, alliance)
    if role and role ~= LFG_ROLE_INVALID then
        local icon = ZO_GetGamepadRoleIcon(role)
        if icon then return icon end
    end
    return ZO_GetAllianceSymbolIcon(alliance or GetUnitAlliance("player")) or ""
end

local function ClassIcon(classId)
    return ZO_GetGamepadClassIcon(classId) or ""
end

local function UltPercent(points, cost)
    if not cost or cost <= 0 then return 0 end
    return zo_min(points / cost, 1)
end

local function ZoneAllowed()
    if not SV().gfPvpOnly then return true end
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

local function VisualValue(tag, visual)
    local cached = visuals[tag] and visuals[tag][visual]
    if cached then return cached end
    local value = GetUnitAttributeVisualizerEffectInfo(tag, visual, STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH)
    return value or 0
end

--------------------------------------------------
-- Frames
--------------------------------------------------
local function CreateFrame(index, parent)
    local name = "MyExtras_GroupFrame" .. index
    local f = { index = index }
    f.control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)

    f.box = ME:CreateRoundBox(name .. "Box", f.control, 0)
    f.box.control:SetAnchorFill(f.control)

    f.icon1 = Texture(name .. "Icon1", f.control, 2)
    f.icon2 = Texture(name .. "Icon2", f.control, 2)
    f.cover1 = Solid(name .. "Cover1", f.control, 3, { 0, 0, 0, COVER_ALPHA })
    f.cover2 = Solid(name .. "Cover2", f.control, 3, { 0, 0, 0, COVER_ALPHA })

    f.crown = Texture(name .. "Crown", f.control, 6)
    f.crown:SetTexture(LEADER_ICON)


    f.name = Label(name .. "Name", f.control, TEXT_ALIGN_LEFT)
    f.text = Label(name .. "Text", f.control, TEXT_ALIGN_RIGHT)

    f.healthBg = Solid(name .. "HealthBg", f.control, 1, { 0.08, 0.08, 0.08, 0.9 })
    f.health = Solid(name .. "Health", f.control, 2, { 1, 1, 1, 1 })
    f.rainbow = {}
    for i = 1, RAINBOW_SLICES do
        local slice = Texture(name .. "Rainbow" .. i, f.control, 2)
        slice:SetTexture("")
        slice:SetHidden(true)
        f.rainbow[i] = slice
    end
    f.shield = Solid(name .. "Shield", f.control, 4, SHIELD_COLOR)
    f.trauma = Solid(name .. "Trauma", f.control, 4, TRAUMA_COLOR)

    f.magBg = Solid(name .. "MagBg", f.control, 2, { 0, 0, 0, 1 })
    f.mag = Solid(name .. "Mag", f.control, 3, MAG_COLOR)
    f.stamBg = Solid(name .. "StamBg", f.control, 2, { 0, 0, 0, 1 })
    f.stam = Solid(name .. "Stam", f.control, 3, STAM_COLOR)

    f.control:SetHidden(true)
    return f
end

local function LayoutFrame(f, size, magStam)
    local k = size / BASE_SIZE
    local pad = zo_max(2, zo_floor(SIDE_PAD * k + 0.5))
    local barW = zo_floor(BAR_W * k + 0.5)
    local barH = zo_floor(BAR_H * k + 0.5)
    local icon = zo_floor(ICON_SIZE * k + 0.5)
    local iconGap = 0
    local height = zo_max(barH + 4, zo_floor(CARD_H * k + 0.5))
    local padY = zo_floor((height - barH) / 2)
    local width = pad * 2 + barW + icon * 2

    f.control:SetDimensions(width, height)
    f.box:SetCorner(zo_max(3, zo_floor(CARD_CORNER * k + 0.5)))
    f.crownSize = zo_max(10, zo_floor(CROWN_SIZE * k + 0.5))
    f.crown:SetDimensions(f.crownSize, f.crownSize)

    f.barX, f.barY, f.barW, f.barH = pad, padY, barW, barH
    f.healthBg:ClearAnchors()
    f.healthBg:SetAnchor(TOPLEFT, f.control, TOPLEFT, pad, padY)
    f.healthBg:SetDimensions(barW, barH)

    f.icon1:SetDimensions(icon, icon)
    f.icon1:ClearAnchors()
    f.icon1:SetAnchor(TOPLEFT, f.control, TOPLEFT, pad + barW + iconGap, padY)
    f.icon2:SetDimensions(icon, icon)
    f.icon2:ClearAnchors()
    f.icon2:SetAnchor(TOPLEFT, f.icon1, TOPRIGHT, iconGap, 0)
    f.cover1:ClearAnchors()
    f.cover1:SetAnchor(TOPLEFT, f.icon1, TOPLEFT, 0, 0)
    f.cover2:ClearAnchors()
    f.cover2:SetAnchor(TOPLEFT, f.icon2, TOPLEFT, 0, 0)
    f.iconSize = icon

    local inset = zo_floor(barH * 0.3)

    f.text:SetFont(Font(zo_max(10, zo_floor(TEXT_SIZE * k + 0.5))))
    f.textInset = inset
    f.text:SetHeight(barH)

    f.name:SetFont(Font(size))
    f.name:SetHeight(barH)
    f.nameX = pad + inset
    f.namePad = pad

    local line = zo_max(2, zo_floor(LINE_H * k + 0.5))
    local lineW = barW
    f.smallW = lineW
    f.smallTotal = line * 2 + 1
    local bottom = padY + barH
    local pieces = {
        { f.stamBg, f.stam, bottom - line * 2 - 1, line + 1 },
        { f.magBg,  f.mag,  bottom - line,         line },
    }
    for i = 1, #pieces do
        local bg, fill, top, bgHeight = pieces[i][1], pieces[i][2], pieces[i][3], pieces[i][4]
        bg:ClearAnchors()
        bg:SetAnchor(TOPLEFT, f.control, TOPLEFT, pad, top)
        bg:SetDimensions(lineW, bgHeight)
        bg:SetDrawLevel(4)
        fill:ClearAnchors()
        fill:SetAnchor(BOTTOMLEFT, bg, BOTTOMLEFT, 0, 0)
        fill:SetHeight(line)
        fill:SetDrawLevel(5)
        bg:SetHidden(not magStam)
    end
    f.magStam = magStam
    return width, height
end

local function SetCover(cover, iconSize, pct, visible)
    if not visible or pct >= 1 then
        cover:SetHidden(true)
        return
    end
    cover:SetHidden(false)
    cover:SetDimensions(iconSize, zo_max(1, zo_floor(iconSize * (1 - pct))))
end

local effectFrames = {}
local effecting = false

local function RainbowAt(position)
    position = position - zo_floor(position)
    local scaled = position * #RAINBOW_COLORS
    local index = zo_floor(scaled)
    local blend = scaled - index
    local a = RAINBOW_COLORS[index + 1]
    local b = RAINBOW_COLORS[(index + 1) % #RAINBOW_COLORS + 1]
    return a[1] + (b[1] - a[1]) * blend, a[2] + (b[2] - a[2]) * blend, a[3] + (b[3] - a[3]) * blend
end

local function HideRainbow(f)
    for i = 1, #f.rainbow do f.rainbow[i]:SetHidden(true) end
end

local function SetSmall(fill, width, pct, visible)
    fill:SetHidden(not visible or pct <= 0)
    fill:SetWidth(zo_max(1, zo_floor(width * zo_clamp(pct, 0, 1))))
end

function GF:FillFrame(f, d)
    local sv = SV()
    f.control:SetHidden(false)

    f.crown:SetHidden(not d.leader)
    f.crown:ClearAnchors()
    f.crown:SetAnchor(TOPLEFT, f.healthBg, TOPLEFT, f.nameX - f.barX, 0)

    if d.dead then
        local c = NAME_DEAD
        if d.ressing then c = NAME_RESSING elseif d.pending then c = NAME_PENDING end
        f.name:SetText(d.plainName or d.name)
        f.name:SetColor(c[1], c[2], c[3], 1)
    else
        f.name:SetText(d.name)
        f.name:SetColor(1, 1, 1, d.offline and 0.5 or 1)
    end

    local edge = d.camp and EDGE_CAMP or EDGE_NORMAL
    f.box:SetEdgeColor(edge[1], edge[2], edge[3], 1)
    f.box:SetFillColor(0, 0, 0, (tonumber(sv.gfOpacity) or DEFAULTS.gfOpacity) / 100)

    local alpha = 1
    if d.offline then alpha = 0.7 elseif d.outOfRange then alpha = 0.4 end
    f.control:SetAlpha(alpha)

    local share = d.share
    local hasUlt = share and ((share.ult1 or 0) ~= 0 or (share.ult2 or 0) ~= 0) and not d.offline
    local pct1, pct2 = 0, 0
    local texture1, texture2 = d.roleIcon, d.classIcon
    if hasUlt then
        pct1 = UltPercent(share.ult, share.cost1)
        pct2 = UltPercent(share.ult, share.cost2)
        if share.ult1 > 0 then texture1 = GetAbilityIcon(share.ult1) end
        if share.ult2 > 0 then texture2 = GetAbilityIcon(share.ult2) end
    end
    texture1, texture2 = texture1 or "", texture2 or ""
    f.icon1:SetTexture(texture1)
    f.icon2:SetTexture(texture2)
    f.icon1:SetHidden(texture1 == "")
    f.icon2:SetHidden(texture2 == "")
    local iconAlpha = d.offline and 0.5 or 1
    f.icon1:SetColor(1, 1, 1, iconAlpha)
    f.icon2:SetColor(1, 1, 1, iconAlpha)
    SetCover(f.cover1, f.iconSize, pct1, hasUlt and share.ult1 ~= 0)
    SetCover(f.cover2, f.iconSize, pct2, hasUlt and share.ult2 ~= 0)

    local ready = false
    if hasUlt then
        local big = zo_max(share.cost1 or 0, share.cost2 or 0)
        ready = big > 0 and share.ult >= big
    end

    local showSmall = f.magStam and share ~= nil and not d.offline
    f.magBg:SetHidden(not showSmall)
    f.stamBg:SetHidden(not showSmall)
    local barH = showSmall and (f.barH - f.smallTotal) or f.barH
    local middle = f.barY + zo_floor(barH / 2) + (showSmall and 2 or 0)
    f.text:ClearAnchors()
    f.text:SetAnchor(RIGHT, f.control, TOPLEFT, f.barX + f.barW - f.textInset, middle)
    f.name:ClearAnchors()
    f.name:SetAnchor(LEFT, f.control, TOPLEFT, f.nameX + (d.leader and f.crownSize or 0), middle)
    f.name:SetAnchor(RIGHT, f.text, LEFT, -f.namePad * 2, 0, ANCHOR_CONSTRAINS_X)

    local max = d.healthMax or 0
    local healthPct = 0
    if not d.dead and not d.offline and max > 0 then healthPct = zo_clamp((d.health or 0) / max, 0, 1) end
    local hr, hg, hb = ColorOf(ready and sv.gfUltColor or sv.gfHealthColor, DEFAULTS.gfHealthColor)
    local healthW = zo_max(1, zo_floor(f.barW * healthPct))
    f.health:SetCenterColor(hr, hg, hb, 1)
    f.health:ClearAnchors()
    f.health:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.barX, f.barY)
    f.health:SetDimensions(healthW, barH)

    local effect = sv.gfUltEffect or DEFAULTS.gfUltEffect
    local eligible = effect ~= "none" and (d.you or sv.gfEffectOn == "everyone") and not d.offline
    local animate = eligible and ready and healthPct > 0
    if effect ~= "none" and sv.gfEffectOn == "watched" and not d.you and hasUlt and not d.offline then
        local watched = self.watchSet or {}
        local hit1 = share.ult1 > 0 and pct1 >= 1 and watched[UltName(share.ult1) or ""]
        local hit2 = share.ult2 > 0 and pct2 >= 1 and watched[UltName(share.ult2) or ""]
        animate = (hit1 or hit2) and healthPct > 0 or false
        eligible = false
    end
    f.effect = animate and effect or nil
    f.pulseIcon1 = eligible and not ready and hasUlt and share.ult1 > 0 and pct1 >= 1
    f.pulseIcon2 = eligible and not ready and hasUlt and share.ult2 > 0 and pct2 >= 1
    local ec = f.effectColor
    if not ec then
        ec = {}
        f.effectColor = ec
    end
    ec[1], ec[2], ec[3] = hr, hg, hb
    f.healthW, f.healthH = healthW, barH
    f.health:SetHidden(healthPct <= 0 or f.effect == "rainbow")
    if f.effect == "rainbow" then
        local sliceW = healthW / RAINBOW_SLICES
        for i = 1, RAINBOW_SLICES do
            local slice = f.rainbow[i]
            local left = zo_floor((i - 1) * sliceW)
            local right = zo_floor(i * sliceW)
            slice:ClearAnchors()
            slice:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.barX + left, f.barY)
            slice:SetDimensions(zo_max(1, right - left), barH)
            slice:SetHidden(right <= left)
        end
    else
        HideRainbow(f)
    end
    if animate or f.pulseIcon1 or f.pulseIcon2 then
        effectFrames[f] = true
    else
        effectFrames[f] = nil
    end

    local shieldPct = (max > 0 and not d.dead) and zo_clamp((d.shield or 0) / max, 0, 1) or 0
    f.shield:SetHidden(shieldPct <= 0)
    f.shield:ClearAnchors()
    f.shield:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.barX, f.barY)
    f.shield:SetDimensions(zo_max(1, zo_floor(f.barW * shieldPct)), barH)

    local traumaPct = (max > 0 and not d.dead) and zo_clamp((d.trauma or 0) / max, 0, healthPct) or 0
    f.trauma:SetHidden(traumaPct <= 0)
    f.trauma:ClearAnchors()
    f.trauma:SetAnchor(TOPRIGHT, f.control, TOPLEFT, f.barX + zo_floor(f.barW * healthPct), f.barY)
    f.trauma:SetDimensions(zo_max(1, zo_floor(f.barW * traumaPct)), barH)

    SetSmall(f.mag, f.smallW, share and (share.mag or 0) / 100 or 0, showSmall)
    SetSmall(f.stam, f.smallW, share and (share.stam or 0) / 100 or 0, showSmall)

    local text = ""
    local mode = sv.gfText
    if mode == "health" then
        if not d.dead and not d.offline and max > 0 then text = Short(d.health) .. "/" .. Short(max) end
    elseif hasUlt then
        if mode == "ultPoints" then
            text = tostring(share.ult)
        elseif share.ult >= MAX_ULT then
            text = "|cE0B0FFMaxed|r"
        else
            local over1 = (share.cost1 or 0) > 0 and zo_floor(share.ult / share.cost1 * 100) or nil
            local over2 = (share.cost2 or 0) > 0 and zo_floor(share.ult / share.cost2 * 100) or nil
            if over1 and over2 then
                text = over1 .. "/" .. over2 .. "%"
            elseif over1 or over2 then
                text = (over1 or over2) .. "%"
            end
        end
    end
    f.text:SetText(text)
end

local function OwnName()
    local name = ZO_GetPrimaryPlayerNameFromUnitTag("player") or GetUnitName("player")
    if ME.Meter and ME.Meter.NameText then return ME.Meter:NameText(name), name end
    return name, name
end

local function LiveData(tag, index)
    local d = liveData[tag]
    if not d then
        d = {}
        liveData[tag] = d
    end
    local health, healthMax = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    local share = ME.GroupShare and ME.GroupShare:Get(tag) or nil
    local plain = ZO_GetPrimaryPlayerNameFromUnitTag(tag) or GetUnitName(tag)
    local name = plain
    local you = AreUnitsEqual(tag, "player")
    if you then
        name, plain = OwnName()
    elseif share then
        name = ME.GroupShare.ColorName(plain, share.nameMode, share.r, share.g, share.b)
    end
    local dead = IsUnitDead(tag)
    local online = IsUnitOnline(tag)
    local role = GetGroupMemberSelectedRole(tag)
    d.name       = name
    d.plainName  = plain
    d.leader     = IsUnitGroupLeader(tag)
    d.offline    = not online
    d.outOfRange = not IsUnitInGroupSupportRange(tag)
    d.dead       = dead
    d.ressing    = dead and IsUnitBeingResurrected(tag)
    d.pending    = dead and DoesUnitHaveResurrectPending(tag)
    d.health     = health or 0
    d.healthMax  = healthMax or 0
    d.shield     = VisualValue(tag, ATTRIBUTE_VISUAL_POWER_SHIELDING)
    d.trauma     = VisualValue(tag, ATTRIBUTE_VISUAL_TRAUMA)
    d.roleIcon   = online and RoleIcon(role, GetUnitAlliance(tag)) or (ZO_GetAllianceSymbolIcon(GetUnitAlliance(tag)) or "")
    d.classIcon  = ClassIcon(GetUnitClassId(tag))
    d.camp       = share and share.camp or false
    d.share      = share
    d.role       = role
    d.you        = you
    d.displayName = GetUnitDisplayName(tag)
    d.tag        = tag
    if index then d.index = index end
    return d
end

local ULT_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

local function OwnUlt(hotbar)
    if GetSlotType(ULT_SLOT, hotbar) ~= ACTION_TYPE_ABILITY then return 0 end
    return GetSlotBoundId(ULT_SLOT, hotbar) or 0
end

local function PreviewData(p)
    local max = 30000
    local share = nil
    if p.ult then
        share = {
            ult = p.ult, ult1 = OwnUlt(HOTBAR_CATEGORY_PRIMARY), ult2 = OwnUlt(HOTBAR_CATEGORY_BACKUP),
            cost1 = p.cost1, cost2 = p.cost2, mag = p.mag, stam = p.stam, camp = p.camp,
        }
        if share.ult1 == 0 and share.ult2 == 0 then share.ult1 = -1 end
    end
    return {
        name       = p.name,
        plainName  = p.name,
        leader     = p.leader,
        offline    = p.offline,
        outOfRange = p.outOfRange,
        dead       = p.dead,
        ressing    = p.ressing,
        pending    = p.pending,
        health     = (p.health or 0) * max,
        healthMax  = max,
        shield     = (p.shield or 0) * max,
        trauma     = (p.trauma or 0) * max,
        roleIcon   = RoleIcon(p.role),
        classIcon  = ClassIcon(p.classId),
        camp       = p.camp,
        share      = share,
        role       = p.role,
        you        = p.you,
    }
end

--------------------------------------------------
-- Panel
--------------------------------------------------
local function PulseWave(now)
    local speed = zo_clamp(tonumber(SV().gfPulseSpeed) or DEFAULTS.gfPulseSpeed, 1, 10)
    return 0.5 + 0.5 * math.sin(now / (PULSE_BASE_MS / speed) * 2 * math.pi)
end

local function AnimateFrame(f, now)
    if f.effect == "pulse" then
        local bright = 0.75 + 0.7 * PulseWave(now)
        local c = f.effectColor
        f.health:SetCenterColor(zo_min(c[1] * bright, 1), zo_min(c[2] * bright, 1), zo_min(c[3] * bright, 1), 1)
    elseif f.effect == "rainbow" then
        local speed = zo_clamp(tonumber(SV().gfRainbowSpeed) or DEFAULTS.gfRainbowSpeed, 1, 10)
        local phase = now / (RAINBOW_BASE_MS / speed)
        local barW = f.barW
        local sliceW = f.healthW / RAINBOW_SLICES
        for i = 1, RAINBOW_SLICES do
            local slice = f.rainbow[i]
            local left = (i - 1) * sliceW / barW + phase
            local right = i * sliceW / barW + phase
            local lr, lg, lb = RainbowAt(left)
            local rr, rg, rb = RainbowAt(right)
            slice:SetVertexColors(VERTEX_POINTS_TOPLEFT + VERTEX_POINTS_BOTTOMLEFT, lr, lg, lb, 1)
            slice:SetVertexColors(VERTEX_POINTS_TOPRIGHT + VERTEX_POINTS_BOTTOMRIGHT, rr, rg, rb, 1)
        end
    end
    if f.pulseIcon1 or f.pulseIcon2 then
        local shade = 0.45 + 0.55 * PulseWave(now)
        if f.pulseIcon1 then f.icon1:SetColor(shade, shade, shade, 1) end
        if f.pulseIcon2 then f.icon2:SetColor(shade, shade, shade, 1) end
    end
end

function GF:AnimateEffect()
    if self.panel:IsHidden() or next(effectFrames) == nil then
        self:StopEffect()
        return
    end
    local now = GetGameTimeMilliseconds()
    for f in pairs(effectFrames) do
        if f.control:IsHidden() then
            effectFrames[f] = nil
        else
            AnimateFrame(f, now)
        end
    end
end

function GF:StopEffect()
    if not effecting then return end
    effecting = false
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Effect")
end

function GF:UpdateEffect()
    local want = next(effectFrames) ~= nil and not self.panel:IsHidden()
    if not want then
        self:StopEffect()
        return
    end
    if not effecting then
        effecting = true
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Effect", EFFECT_MS, function() GF:AnimateEffect() end)
    end
    self:AnimateEffect()
end

function GF:CreatePanel()
    local block = WINDOW_MANAGER:CreateTopLevelWindow("MyExtras_GroupFramesPanel")
    block:SetDrawLayer(DL_BACKGROUND)
    block:SetDrawTier(DT_LOW)
    block:SetMouseEnabled(false)
    block:SetDimensions(10, 10)
    block:SetHidden(true)
    self.panel = block
    for i = 1, MAX_MEMBERS do frames[i] = CreateFrame(i, block) end

    local arrowTop = WINDOW_MANAGER:CreateTopLevelWindow("MyExtras_GroupArrowPanel")
    arrowTop:SetDrawLayer(DL_BACKGROUND)
    arrowTop:SetMouseEnabled(false)
    self.arrowTop = arrowTop
    local arrow = WINDOW_MANAGER:CreateControlFromVirtual("MyExtras_GroupArrow", arrowTop, "MyExtras_LeaderArrow")
    arrow.container = arrow:GetNamedChild("Div")
    arrow.chevron = arrow.container:GetNamedChild("Chevron")
    arrow.textDiv = arrow.container:GetNamedChild("Div")
    arrow.text = arrow.textDiv:GetNamedChild("Text")
    arrow:SetAnchor(CENTER, GuiRoot, CENTER)
    arrow:SetTransformNormalizedOriginPoint(0.5, 0.5)
    arrow:SetScale(1 / 100)
    arrow:SetTransformRotation(-math.pi / 2, 0, 0)
    arrow.container:SetTransformOffset(0, -1, 0)
    arrow.textDiv:SetTransformRotation(math.pi / 2, 0, 0)
    arrow.chevron:SetTransformOffset(0, 0, -0.25)
    arrow.chevron:SetTextureRotation(math.pi, 0.5, 0.5)
    arrow:SetHidden(true)
    self.arrow = arrow

    local markerTop = WINDOW_MANAGER:CreateTopLevelWindow("MyExtras_GroupMarkerPanel")
    markerTop:SetDrawLayer(DL_BACKGROUND)
    markerTop:SetMouseEnabled(false)
    markerTop:SetHidden(true)
    self.markerTop = markerTop
    local marker = Texture("MyExtras_GroupMarker", markerTop, 1)
    marker:SetTexture(LEADER_ICON)
    marker:Create3DRenderSpace()
    marker:Set3DLocalDimensions(MARKER_SIZE, MARKER_SIZE)
    marker:Set3DRenderSpaceUsesDepthBuffer(false)
    marker:Set3DRenderSpaceOrigin(0, 0, 0)
    marker:SetHidden(true)
    self.marker = marker
end

function GF:Layout(count, places)
    if not self.panel then return end
    local sv = SV()
    local size = sv.gfSize or DEFAULTS.gfSize
    local magStam = sv.gfMagStam == true
    local placeKey = {}
    for i = 1, MAX_MEMBERS do
        local place = places and places[i]
        if not place then place = { 0, i - 1 } end
        placeKey[i] = place[1] .. "." .. place[2]
    end
    local key = table.concat({ size, tostring(magStam), count, sv.gfFont, table.concat(placeKey, ",") }, ":")
    if key == layoutKey then return end
    layoutKey = key

    local gap = zo_max(2, zo_floor(CARD_GAP * size / BASE_SIZE + 0.5))
    local width, height = 0, 0
    local maxColumn, maxRow = 0, 0
    for i = 1, MAX_MEMBERS do
        local f = frames[i]
        width, height = LayoutFrame(f, size, magStam)
        local place = places and places[i] or { 0, i - 1 }
        f.control:ClearAnchors()
        f.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, place[1] * (width + gap), place[2] * (height + gap))
        if i <= count then
            maxColumn = zo_max(maxColumn, place[1])
            maxRow = zo_max(maxRow, place[2])
        end
    end
    local usedColumns, rows = maxColumn + 1, maxRow + 1
    self.panel:SetDimensions(usedColumns * width + (usedColumns - 1) * gap, rows * height + (rows - 1) * gap)
end

function GF:Arrange(list)
    local sv = SV()
    local order = sv.gfOrder or DEFAULTS.gfOrder
    local columns = zo_clamp(tonumber(sv.gfColumns) or DEFAULTS.gfColumns, 1, 2)
    if order == "game" and #list <= STANDARD_GROUP_SIZE_THRESHOLD then columns = 1 end

    local share = ME.GroupShare
    if order == "lead" and columns == 2 and share and share:HasLayout() and not (self.preview or self.moving) then
        local split = { {}, {} }
        local loose = {}
        for i = 1, #list do
            local entry = list[i]
            local column = share:LayoutColumn(entry.displayName)
            if column then
                split[column][#split[column] + 1] = entry
            else
                loose[#loose + 1] = entry
            end
        end
        table.sort(loose, ByRole)
        for i = 1, #loose do
            local target = (#split[1] <= #split[2]) and split[1] or split[2]
            target[#target + 1] = loose[i]
        end
        table.sort(split[1], ByRole)
        table.sort(split[2], ByRole)
        local ordered, places = {}, {}
        for column = 1, 2 do
            for row = 1, #split[column] do
                ordered[#ordered + 1] = split[column][row]
                places[#ordered] = { column - 1, row - 1 }
            end
        end
        return ordered, places
    end

    if order ~= "game" then table.sort(list, ByRole) end
    local places = {}
    for i = 1, #list do
        if columns == 1 then
            places[i] = { 0, i - 1 }
        else
            places[i] = { (i - 1) % 2, zo_floor((i - 1) / 2) }
        end
    end
    return list, places
end

function GF:OnLayoutChanged()
    layoutKey = nil
    self:Render()
end

function GF:ApplyPosition()
    if not self.panel then return end
    local sv = SV()
    self.panel:ClearAnchors()
    self.panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.gfPosX, sv.gfPosY)
    ME:ApplyStretch(self.panel, sv.gfStretch, 0, 0)
end

function GF:Render()
    if not self.panel then return end
    local preview = self.preview or self.moving
    local list = {}
    tagFrames = {}
    if preview then
        for i = 1, #PREVIEW do
            list[i] = PreviewData(PREVIEW[i])
            list[i].index = i
        end
    elseif IsUnitGrouped("player") then
        for i = 1, zo_min(GetGroupSize(), MAX_MEMBERS) do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then
                list[#list + 1] = LiveData(tag, i)
            end
        end
    end
    self.watchSet = WatchSet()
    local places
    list, places = self:Arrange(list)
    for i = 1, #list do
        local tag = list[i].tag
        frames[i].tag = tag
        if tag then tagFrames[tag] = frames[i] end
    end
    memberCount = #list
    self:Layout(zo_max(memberCount, 1), places)
    for i = 1, MAX_MEMBERS do
        local f = frames[i]
        if list[i] then
            self:FillFrame(f, list[i])
        else
            f.control:SetHidden(true)
            f.tag = nil
            f.effect = nil
            HideRainbow(f)
            f.pulseIcon1, f.pulseIcon2 = false, false
            effectFrames[f] = nil
        end
    end
    self:UpdateEffect()
end

function GF:UpdateTag(tag)
    if self.preview or self.moving then return end
    local f = tagFrames[tag]
    if not f then
        for t, frame in pairs(tagFrames) do
            if AreUnitsEqual(t, tag) then f = frame tag = t break end
        end
    end
    if f and DoesUnitExist(tag) then self:FillFrame(f, LiveData(tag)) end
end

function GF:MarkDirty(tag)
    if type(tag) == "string" then dirty[tag] = true end
end

function GF:Flush()
    if self.preview or self.moving then return end
    flushCount = flushCount + 1
    if flushCount >= SAFETY_TICKS then
        flushCount = 0
        for tag in pairs(tagFrames) do dirty[tag] = true end
    elseif flushCount % DEAD_TICKS == 0 then
        for tag in pairs(tagFrames) do
            if IsUnitDead(tag) then dirty[tag] = true end
        end
    end
    if next(dirty) == nil then return end
    local changed = false
    for tag in pairs(dirty) do
        dirty[tag] = nil
        self:UpdateTag(tag)
        changed = true
    end
    if changed then self:UpdateEffect() end
end

--------------------------------------------------
-- Leader
--------------------------------------------------
local function LeaderTag()
    if not IsUnitGrouped("player") then return nil end
    local tag = GetGroupLeaderUnitTag()
    if not tag or tag == "" or AreUnitsEqual(tag, "player") then return nil end
    if not DoesUnitExist(tag) or not IsUnitOnline(tag) then return nil end
    return tag
end

local function Positions(tag)
    local zone, x, y, z = GetUnitRawWorldPosition(tag)
    local playerZone, px, py, pz = GetUnitRawWorldPosition("player")
    if not zone or zone ~= playerZone then return nil end
    return x, y, z, px, py, pz
end

function GF:UpdatePointers()
    local sv = SV()
    local hud = LibUser562:IsHudShowing()
    local active = sv.gfShow and hud and ZoneAllowed()
    local tag = active and LeaderTag() or nil
    local x, y, z, px, py, pz
    if tag then x, y, z, px, py, pz = Positions(tag) end

    local gx, gy, gz
    if sv.gfLeaderMarker and x then gx, gy, gz = WorldPositionToGuiRender3DPosition(x, y, z) end
    if gx and gy and gz then
        local heading = GetPlayerCameraHeading()
        if heading > math.pi then heading = heading - 2 * math.pi end
        self.marker:Set3DRenderSpaceOrigin(gx, gy + (tonumber(sv.gfMarkerHeight) or DEFAULTS.gfMarkerHeight), gz)
        self.marker:Set3DRenderSpaceOrientation(0, heading, 0)
        self.marker:SetHidden(false)
        self.markerTop:SetHidden(false)
    else
        self.marker:SetHidden(true)
        self.markerTop:SetHidden(true)
    end

    if sv.gfLeaderArrow and x then
        self:PlaceArrow(x, y, z, px, py, pz)
    else
        self.arrow:SetHidden(true)
    end
end

function GF:PlaceArrow(tx, ty, tz, px, py, pz)
    local arrow = self.arrow
    local sx, sy, sz = GuiRender3DPositionToWorldPosition(0, 0, 0)
    if not (sx and sy and sz) then
        arrow:SetHidden(true)
        return
    end
    arrow:SetTransformOffset((px - sx) / 100, (py + ARROW_LIFT) / 100, (pz - sz) / 100)

    local yaw = zo_atan2(tx - px, tz - pz)
    arrow:SetTransformRotation(-math.pi / 2, yaw, 0)
    arrow.textDiv:SetTransformRotation(math.pi / 2, 0, -yaw)

    local fx, fy, fz = GetCameraForward(SPACE_WORLD)
    local faceYaw = zo_atan2(fx, fz) - math.pi
    local facePitch = zo_atan2(fy, zo_sqrt(fx * fx + fz * fz))
    arrow.text:SetTransformRotation(facePitch, faceYaw, 0)

    local distance = zo_distance3D(px, py, pz, tx, ty, tz)
    local meters = zo_floor(distance / 100)
    if arrow.meters ~= meters then
        arrow.meters = meters
        arrow.text:SetText(meters .. "m")
    end
    arrow:SetAlpha(zo_clamp(distance / 700 - 3 / 7, 0, 1))
    arrow.chevron:SetTransformScale(zo_clamp(distance / 4000 + 0.5, 0, 1))
    arrow:SetHidden(false)
end

function GF:UpdatePointing()
    local sv = SV()
    local want = sv.gfShow and (sv.gfLeaderMarker or sv.gfLeaderArrow)
    if want == pointing then
        if not want then self:UpdatePointers() end
        return
    end
    pointing = want
    if want then
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Pointer", POINTER_MS, function() GF:UpdatePointers() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Pointer")
    end
    self:UpdatePointers()
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
function GF:ShouldShow()
    if self.preview or self.moving then return true end
    local sv = SV()
    if not sv.gfShow then return false end
    if not (LibUser562:IsHudShowing() or ME.placing == true) then return false end
    if not IsUnitGrouped("player") then return false end
    return ZoneAllowed()
end

function GF:SetGameFramesHidden(hidden)
    local groups = rawget(_G, "ZO_UnitFramesGroups")
    if not groups then return end
    if hidden then
        hidingGame = true
        groups:SetHidden(true)
    elseif hidingGame then
        hidingGame = false
        groups:SetHidden(false)
    end
end

function GF:UpdateVisibility()
    if not self.panel then return end
    local show = self:ShouldShow()
    if show then self:Render() end
    self.panel:SetHidden(not show)
    self:UpdateEffect()
    local sv = SV()
    local live = sv.gfShow and IsUnitGrouped("player") and ZoneAllowed()
    self:SetGameFramesHidden(live and sv.gfHideGame == true)
    self:UpdateTicking(show)
    self:UpdatePointing()
end

function GF:UpdateTicking(show)
    local tick = show and not (self.preview or self.moving)
    if tick == ticking then return end
    ticking = tick
    if tick then
        flushCount = 0
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Tick", FLUSH_MS, function() GF:Flush() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Tick")
    end
end

--------------------------------------------------
-- Events
--------------------------------------------------
local function QueueRebuild()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Rebuild")
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Rebuild", REBUILD_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Rebuild")
        visuals = {}
        dirty = {}
        GF:UpdateVisibility()
    end)
end

local function OnTagEvent(_, tag)
    if type(tag) == "string" then dirty[tag] = true end
end

local function OnOwnPower()
    dirty.player = true
end

local function OnVisual(eventCode, tag, visual, _, attribute, _, a, b, c, d)
    if attribute ~= ATTRIBUTE_HEALTH then return end
    if visual ~= ATTRIBUTE_VISUAL_POWER_SHIELDING and visual ~= ATTRIBUTE_VISUAL_TRAUMA then return end
    visuals[tag] = visuals[tag] or {}
    if eventCode == EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED then
        visuals[tag][visual] = 0
    elseif eventCode == EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED then
        visuals[tag][visual] = b or 0
    else
        visuals[tag][visual] = a or 0
    end
    dirty[tag] = true
end

local STRUCTURE_EVENTS = {
    EVENT_GROUP_UPDATE, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_LEADER_UPDATE,
    EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_GROUP_MEMBER_CONNECTED_STATUS, EVENT_UNIT_CREATED, EVENT_UNIT_DESTROYED,
    EVENT_ZONE_CHANGED,
}

local TAG_EVENTS = { EVENT_GROUP_SUPPORT_RANGE_UPDATE, EVENT_UNIT_DEATH_STATE_CHANGED }

local OWN_EVENTS = { EVENT_ACTION_SLOT_UPDATED, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED }

local OWN_POWERS = { COMBAT_MECHANIC_FLAGS_ULTIMATE, COMBAT_MECHANIC_FLAGS_MAGICKA, COMBAT_MECHANIC_FLAGS_STAMINA }

local VISUAL_EVENTS = { EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED }

function GF:UpdateListening()
    local listen = SV().gfShow == true
    if listen == listening then return end
    listening = listen
    for i = 1, #STRUCTURE_EVENTS do
        local name = EVENT_NAME .. "Structure" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, STRUCTURE_EVENTS[i], QueueRebuild)
        else
            EVENT_MANAGER:UnregisterForEvent(name, STRUCTURE_EVENTS[i])
        end
    end
    for i = 1, #TAG_EVENTS do
        local name = EVENT_NAME .. "Tag" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, TAG_EVENTS[i], OnTagEvent)
        else
            EVENT_MANAGER:UnregisterForEvent(name, TAG_EVENTS[i])
        end
    end
    for i = 1, #VISUAL_EVENTS do
        local name = EVENT_NAME .. "Visual" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, VISUAL_EVENTS[i], OnVisual)
            EVENT_MANAGER:AddFilterForEvent(name, VISUAL_EVENTS[i], REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        else
            EVENT_MANAGER:UnregisterForEvent(name, VISUAL_EVENTS[i])
        end
    end
    local power = EVENT_NAME .. "Power"
    if listen then
        EVENT_MANAGER:RegisterForEvent(power, EVENT_POWER_UPDATE, OnTagEvent)
        EVENT_MANAGER:AddFilterForEvent(power, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG_PREFIX, "group",
            REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    else
        EVENT_MANAGER:UnregisterForEvent(power, EVENT_POWER_UPDATE)
    end
    for i = 1, #OWN_EVENTS do
        local name = EVENT_NAME .. "Slot" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, OWN_EVENTS[i], OnOwnPower)
        else
            EVENT_MANAGER:UnregisterForEvent(name, OWN_EVENTS[i])
        end
    end
    for i = 1, #OWN_POWERS do
        local name = EVENT_NAME .. "Own" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, EVENT_POWER_UPDATE, OnOwnPower)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_POWER_UPDATE,
                REGISTER_FILTER_UNIT_TAG, "player",
                REGISTER_FILTER_POWER_TYPE, OWN_POWERS[i])
        else
            EVENT_MANAGER:UnregisterForEvent(name, EVENT_POWER_UPDATE)
        end
    end
end

--------------------------------------------------
-- Preview
--------------------------------------------------
function GF:OnPlacing()
    self:UpdateVisibility()
end

function GF:SetPreview(value)
    self.preview = value == true
    layoutKey = nil
    self:UpdateVisibility()
end

function GF:RegisterScenes()
    LibUser562:WatchHud(function() GF:UpdateVisibility() end)
end

function GF:Refresh()
    layoutKey = nil
    self:UpdateListening()
    self:ApplyPosition()
    self:UpdateVisibility()
end

--------------------------------------------------
-- Move
--------------------------------------------------
function GF:StartMove()
    if self.moving then return end
    self.movePreview = self.preview
    self.moving = true
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        moveSpeed   = MOVE_SPEED,
        scaleSpeed  = SCALE_SPEED,
        sizeMin     = SIZE_MIN,
        sizeMax     = SIZE_MAX,
        defaults    = { x = DEFAULTS.gfPosX, y = DEFAULTS.gfPosY, size = DEFAULTS.gfSize },
        getPosition = function() return SV().gfPosX, SV().gfPosY end,
        setPosition = function(x, y)
            local sv = SV()
            sv.gfPosX, sv.gfPosY = x, y
            GF:ApplyPosition()
        end,
        getSize    = function() return SV().gfSize end,
        setSize    = function(size)
            SV().gfSize = size
            GF:Render()
        end,
        getStretch = function() return SV().gfStretch or 100 end,
        setStretch = function(percent)
            SV().gfStretch = percent
            ME:ApplyStretch(GF.panel, percent, 0, 0)
        end,
        onShow = function()
            ME:SetPlacing(true)
            layoutKey = nil
            GF:UpdateVisibility()
        end,
        onHide = function()
            GF.moving = false
            ME:SetPlacing(false)
            if GF.movePreview then
                GF.movePreview = false
                GF:SetPreview(true)
            else
                layoutKey = nil
                GF:UpdateVisibility()
            end
        end,
    })
    if not started then self.moving = false end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function GF:GetPreviewControls()
    local list = {}
    if self.panel then list[#list + 1] = self.panel end
    return list
end

local COLORS_IN_USE = "Already used on the bar: white (shields), purple (trauma), bright green (stamina) and dark blue (magicka). "
    .. "Pick a color that's different from these so they stand out."

local function ColorOption(name, key, tooltip, isUlt)
    local details = COLORS_IN_USE
    if isUlt then details = details:gsub(" so they stand out%.", ", and from your Health Color, so they stand out.") end
    return {
        type    = "colorpicker",
        name    = ME.RainbowText(name),
        default = SCOPED[key],
        tooltip = tooltip,
        details = details,
        getFunc = function()
            local r, g, b = ColorOf(SV()[key], SCOPED[key])
            return r, g, b, 1
        end,
        setFunc = function(r, g, b)
            SV()[key] = { r = r, g = g, b = b, a = 1 }
            GF:Render()
        end,
    }
end

function GF:GroupChoices()
    local choices = {}
    if not IsUnitGrouped("player") then return choices end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) then
            local display = GetUnitDisplayName(tag)
            local name = ZO_GetPrimaryPlayerNameFromUnitTag(tag) or display
            choices[#choices + 1] = { name = name, value = display }
        end
    end
    return choices
end

function GF:UltChoices()
    local names = {}
    local saved = SV().gfWatch
    if type(saved) == "table" then
        for i = 1, #saved do names[saved[i]] = true end
    end
    local share = ME.GroupShare
    if share and IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            local data = tag and share:Get(tag)
            if data then
                local first, second = UltName(data.ult1), UltName(data.ult2)
                if first then names[first] = true end
                if second then names[second] = true end
            end
        end
    end
    local choices = {}
    for name in pairs(names) do choices[#choices + 1] = { name = name, value = name } end
    table.sort(choices, function(a, b) return a.name < b.name end)
    return choices
end

function GF:SendRaidLayout()
    local share = ME.GroupShare
    if not IsUnitGrouped("player") then
        Say("You're not in a group.")
        return
    end
    if not IsUnitGroupLeader("player") then
        Say("You need crown to send a raid layout.")
        return
    end
    if not (share and share:IsActive()) then
        Say("Turn on Group Sharing to send a raid layout.")
        return
    end
    local picked = {}
    local saved = SV().gfRaidColumn1
    if type(saved) == "table" then
        for i = 1, #saved do picked[saved[i]] = true end
    end
    local entries = {}
    local first = 0
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) then
            local display = GetUnitDisplayName(tag)
            local column = 2
            if picked[display] and first < MAX_COLUMN then
                column = 1
                first = first + 1
            end
            entries[#entries + 1] = { name = display, column = column }
        end
    end
    share:SendLayout(entries)
    Say("Raid layout sent. " .. first .. " in Column 1, " .. (#entries - first) .. " in Column 2.")
end

function GF:ClearRaidLayout()
    local share = ME.GroupShare
    if not IsUnitGroupLeader("player") then
        Say("You need crown to clear the raid layout.")
        return
    end
    if share then share:ClearLayout() end
    Say("Raid layout cleared.")
end

function GF:GetOptions()
    local function IsOff() return not SV().gfShow end
    local function Sample()
        return "Group Member 1", SampleFont(), 1, 1, 1
    end

    return {
        {
            type    = "submenu",
            name    = "Group Frames",
            tooltip = function()
                return "Your own group frames with health, shields, ultimates, magicka and stamina.\n\n" .. ME:SavedTip(scope, "groupFrames")
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = SCOPED.gfShow,
                    tooltip = "Shows your own group frames when you're in a group. "
                           .. "Ultimates, magicka, stamina and camp lock need Group Sharing on for you and them.",
                    details = "|cFF4040Red name|r: dead.\n"
                           .. "|cFFE633Yellow name|r: being resurrected.\n"
                           .. "|c4DFF4DGreen name|r: resurrection pending.\n"
                           .. "Faded: out of range.\n"
                           .. "Dimmed: offline.\n"
                           .. "|cFF2626Red border|r: camp locked in Cyrodiil.\n"
                           .. "Health bar in your Ult Ready Color: their ultimate is ready.",
                    getFunc = function() return SV().gfShow end,
                    setFunc = function(val)
                        SV().gfShow = val
                        GF:Refresh()
                    end,
                },
                ME:CharacterOption(scope, "groupFrames", function() GF:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Preview",
                    tooltip = "Shows 12 sample group members here so you can see your changes. "
                           .. "Stays on until you turn it off or leave the settings.",
                    getFunc = function() return GF.preview end,
                    setFunc = function(val) GF:SetPreview(val) end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = "Move them with the left stick. Right stick up and down scales them, left and right stretches them wider or narrower.",
                    func       = function() GF:StartMove() end,
                },
                {
                    type     = "toggle",
                    name     = "PvP Only",
                    preset   = "YES_NO",
                    default  = SCOPED.gfPvpOnly,
                    tooltip  = "Only shows them in Cyrodiil, Imperial City and Battlegrounds.",
                    disabled = IsOff,
                    getFunc  = function() return SV().gfPvpOnly end,
                    setFunc  = function(val)
                        SV().gfPvpOnly = val
                        GF:Refresh()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Hide Game Group Frames",
                    preset   = "YES_NO",
                    default  = SCOPED.gfHideGame,
                    tooltip  = "Hides the game's own group frames while yours are on.",
                    disabled = IsOff,
                    getFunc  = function() return SV().gfHideGame end,
                    setFunc  = function(val)
                        SV().gfHideGame = val
                        GF:UpdateVisibility()
                    end,
                },
                {
                    type    = "submenu",
                    name    = "Layout",
                    tooltip = "Columns, order, frame text, and magicka and stamina.",
                    options = {
                        {
                            type     = "dropdown",
                            name     = "Columns",
                            choices  = self.columnChoices,
                            default  = SCOPED.gfColumns,
                            tooltip  = "How your group is laid out. Default is 2 Columns.",
                            details  = "1 Column: everyone in one list.\n"
                                    .. "2 Columns: up to 6 in each.",
                            getFunc  = function() return zo_clamp(tonumber(SV().gfColumns) or SCOPED.gfColumns, 1, 2) end,
                            setFunc  = function(val)
                                SV().gfColumns = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Order",
                            choices  = self.orderChoices,
                            default  = SCOPED.gfOrder,
                            tooltip  = "The order your group is shown in. Default is MyExtras Default.",
                            details  = "Game's Default: the same order and places as the game's group frames, so you and players on the game's frames see everyone in the same spot. "
                                    .. "With 4 or fewer, it's one list.\n\n"
                                    .. "MyExtras Default: tanks first, then healers, then everyone else. "
                                    .. "With 2 columns, the first tank goes at the top of Column 1 and the second at the top of Column 2, then healers and everyone else the same way.\n\n"
                                    .. "Crown's Layout: the columns whoever has crown sets in Raid Layout. "
                                    .. "Until they send one, it works like MyExtras Default. Needs 2 Columns and Group Sharing on.",
                            getFunc  = function() return SV().gfOrder end,
                            setFunc  = function(val)
                                SV().gfOrder = val
                                GF:OnLayoutChanged()
                            end,
                        },
                        {
                            type    = "submenu",
                            name    = "Raid Layout",
                            tooltip = "For whoever has crown: pick who goes in Column 1 and send it to your group. Everyone else goes in Column 2.",
                            options = {
                                {
                                    type     = "checklist",
                                    name     = "Column 1",
                                    choices  = function() return GF:GroupChoices() end,
                                    default  = {},
                                    tooltip  = "Who goes in Column 1. Pick up to " .. MAX_COLUMN .. ". Everyone else goes in Column 2.",
                                    details  = "Lists everyone in your group right now. "
                                            .. "Players who join later go in whichever column has fewer players until you send a new layout.",
                                    getFunc  = function()
                                        local saved = SV().gfRaidColumn1
                                        return type(saved) == "table" and saved or {}
                                    end,
                                    setFunc  = function(values)
                                        local kept = {}
                                        if type(values) == "table" then
                                            for i = 1, #values do
                                                if #kept < MAX_COLUMN then kept[#kept + 1] = values[i] end
                                            end
                                            if #values > MAX_COLUMN then
                                                Say("Column 1 holds " .. MAX_COLUMN .. " players. Only the first " .. MAX_COLUMN .. " were kept.")
                                            end
                                        end
                                        SV().gfRaidColumn1 = kept
                                    end,
                                },
                                {
                                    type       = "button",
                                    name       = "Send Layout",
                                    buttonText = "Send Layout",
                                    tooltip    = "Sends your layout to everyone in your group who uses MyExtras with Group Sharing on and Order set to Crown's Layout. "
                                              .. "You need crown to send it.",
                                    func       = function() GF:SendRaidLayout() end,
                                },
                                {
                                    type       = "button",
                                    name       = "Clear Layout",
                                    buttonText = "Clear Layout",
                                    tooltip    = "Clears the layout for your whole group. Their frames go back to MyExtras Default.",
                                    func       = function() GF:ClearRaidLayout() end,
                                },
                            },
                        },
                        {
                            type     = "dropdown",
                            name     = "Frame Text",
                            tooltip  = "What shows on the right of each name. Default is Ultimate Percent.",
                            details  = "Ultimate Percent: how full their front and back bar ultimates are, like 80/45%. Goes past 100% when they have more than enough, like 163/272%. Shows Maxed at 500.\n"
                                    .. "Ultimate Points: their ultimate points.\n"
                                    .. "Health: their health.",
                            choices  = self.textChoices,
                            default  = SCOPED.gfText,
                            getFunc  = function() return SV().gfText end,
                            setFunc  = function(val)
                                SV().gfText = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "toggle",
                            name     = "Show Magicka and Stamina",
                            preset   = "YES_NO",
                            default  = SCOPED.gfMagStam,
                            tooltip  = "Shows thin magicka and stamina lines along the bottom of each health bar. Only for group members with Group Sharing on.",
                            getFunc  = function() return SV().gfMagStam end,
                            setFunc  = function(val)
                                SV().gfMagStam = val
                                GF:Render()
                            end,
                        },
                    },
                },
                {
                    type    = "submenu",
                    name    = "Crown",
                    tooltip = "A marker over whoever has crown and an arrow that points to them.",
                    options = {
                        {
                            type     = "toggle",
                            name     = "Crown Marker",
                            preset   = "YES_NO",
                            default  = SCOPED.gfLeaderMarker,
                            tooltip  = "Puts a crown icon above whoever has crown, so you can find them. You can see it through walls.",
                            disabled = IsOff,
                            getFunc  = function() return SV().gfLeaderMarker end,
                            setFunc  = function(val)
                                SV().gfLeaderMarker = val
                                GF:UpdatePointing()
                            end,
                        },
                        {
                            type     = "slider",
                            name     = "Marker Height",
                            min      = 1, max = 12, step = 1,
                            default  = SCOPED.gfMarkerHeight,
                            tooltip  = "How high the crown icon floats above them, in meters. Default is " .. SCOPED.gfMarkerHeight .. ".",
                            disabled = function() return not SV().gfShow or not SV().gfLeaderMarker end,
                            getFunc  = function() return SV().gfMarkerHeight end,
                            setFunc  = function(val) SV().gfMarkerHeight = val end,
                        },
                        {
                            type     = "toggle",
                            name     = "Crown Arrow",
                            preset   = "YES_NO",
                            default  = SCOPED.gfLeaderArrow,
                            tooltip  = "Shows an arrow on the ground around your character that points to whoever has crown, with how far away they are. "
                                    .. "It fades out when you're close to them.",
                            disabled = IsOff,
                            getFunc  = function() return SV().gfLeaderArrow end,
                            setFunc  = function(val)
                                SV().gfLeaderArrow = val
                                GF:UpdatePointing()
                            end,
                        },
                    },
                },
                {
                    type    = "submenu",
                    name    = "Ult Ready",
                    tooltip = "How bars look when an ultimate is ready.",
                    options = {
                        ColorOption("Ult Ready Color", "gfUltColor", "The health bar turns this color when that member's ultimate is ready.", true),
                        {
                            type     = "dropdown",
                            name     = "Your Ult Ready Effect",
                            choices  = self.effectChoices,
                            default  = SCOPED.gfUltEffect,
                            tooltip  = "What your bar does when your ultimates are ready. Default is None.",
                            details  = "None: your bar turns your Ult Ready Color.\n"
                                    .. "Pulse: your bar brightens and dims.\n"
                                    .. ME.RainbowText("Rainbow") .. ": colors slide across your bar.\n\n"
                                    .. "When one ultimate is ready, its icon pulses. When both are ready, the whole bar pulses or goes rainbow.",
                            getFunc  = function() return SV().gfUltEffect end,
                            setFunc  = function(val)
                                SV().gfUltEffect = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Effect Shows On",
                            choices  = self.effectOnChoices,
                            default  = SCOPED.gfEffectOn,
                            tooltip  = "Whose bars pulse or go rainbow. Default is Only Me.",
                            details  = "Only Me: just your bar.\n"
                                    .. "Everyone: every group member whose ultimates are ready. Handy for raid leads calling ultimates.\n"
                                    .. "Watched Ultimates: your bar, plus members whose ultimate is one you picked in Watched Ultimates, like your warhorns.\n\n"
                                    .. "Other members only show if they have Group Sharing on.",
                            disabled = function() return SV().gfUltEffect == "none" end,
                            getFunc  = function() return SV().gfEffectOn end,
                            setFunc  = function(val)
                                SV().gfEffectOn = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "checklist",
                            name     = "Watched Ultimates",
                            choices  = function() return GF:UltChoices() end,
                            default  = {},
                            tooltip  = "Which ultimates make a member's bar pulse or go rainbow when Effect Shows On is Watched Ultimates.",
                            details  = "Lists the ultimates your group has slotted right now, plus any you've already picked. "
                                    .. "Pick each morph you want, like Aggressive Horn and Sturdy Horn. Only works for members with Group Sharing on.",
                            disabled = function() return SV().gfUltEffect == "none" or SV().gfEffectOn ~= "watched" end,
                            getFunc  = function()
                                local saved = SV().gfWatch
                                return type(saved) == "table" and saved or {}
                            end,
                            setFunc  = function(values)
                                SV().gfWatch = type(values) == "table" and values or {}
                                GF:Render()
                            end,
                        },
                        {
                            type     = "slider",
                            name     = "Pulse Speed",
                            min      = 1, max = 10, step = 1,
                            default  = SCOPED.gfPulseSpeed,
                            tooltip  = "How fast bars and ultimate icons pulse. 1 is the slowest, 10 is the fastest. Default is " .. SCOPED.gfPulseSpeed .. ".",
                            disabled = function() return SV().gfUltEffect == "none" end,
                            getFunc  = function() return SV().gfPulseSpeed end,
                            setFunc  = function(val) SV().gfPulseSpeed = val end,
                        },
                        {
                            type     = "slider",
                            name     = "Rainbow Speed",
                            min      = 1, max = 10, step = 1,
                            default  = SCOPED.gfRainbowSpeed,
                            tooltip  = "How fast the colors slide across the bar. 1 is the slowest, 10 is the fastest. Default is " .. SCOPED.gfRainbowSpeed .. ".",
                            disabled = function() return SV().gfUltEffect ~= "rainbow" end,
                            getFunc  = function() return SV().gfRainbowSpeed end,
                            setFunc  = function(val) SV().gfRainbowSpeed = val end,
                        },
                    },
                },
                {
                    type    = "submenu",
                    name    = "Appearance",
                    tooltip = "Font, health color and background for your group frames.",
                    options = {
                        {
                            type    = "dropdown",
                            name    = "Font",
                            tooltip = "Some fonts look bigger or smaller than others. Default is Gamepad Medium.",
                            choices = ME.FONT_CHOICES,
                            default = SCOPED.gfFont,
                            sample  = Sample,
                            getFunc = function() return SV().gfFont end,
                            setFunc = function(val)
                                SV().gfFont = val
                                layoutKey = nil
                                GF:Render()
                                GF:ApplyPosition()
                            end,
                        },
                        ColorOption("Health Color", "gfHealthColor", "The color of each health bar.", false),
                        {
                            type    = "slider",
                            name    = "Background Opacity",
                            min     = 0, max = 100, step = 5,
                            default = SCOPED.gfOpacity,
                            tooltip = "Default is " .. SCOPED.gfOpacity .. ".",
                            getFunc = function() return SV().gfOpacity end,
                            setFunc = function(val)
                                SV().gfOpacity = val
                                GF:Render()
                            end,
                        },
                    },
                },
            },
        },
    }
end

function GF:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function GF:Init()
    self:CreatePanel()
    self:RegisterScenes()
    self:Refresh()
end

function GF:OnPlayerActivated()
    visuals = {}
    self:Refresh()
end

function GF:ResetSkipKeys()
    return scope:ResetSkipKeys()
end

function GF:OnReset()
    scope:ResetCharacter()
    self.preview = false
    self:Refresh()
end

ME:RegisterFeature(GF)
