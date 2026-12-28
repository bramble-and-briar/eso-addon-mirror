local ME = AllinOne
local GF = ME.GroupFrames
local Shared = GF.share

--------------------------------------------------
-- Frames
--------------------------------------------------
function Shared.CreateFrame(index, parent)
    local name = "AllinOne_GroupFrame" .. index
    local f = { index = index }
    f.control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)

    f.box = ME:CreateScreenBox(name .. "Box", f.control, 0)
    f.box.control:SetAnchorFill(f.control)
    if f.box.SetGlow then f.box:SetGlow(Shared.CARD_GLOW) end

    f.icon1 = Shared.Texture(name .. "Icon1", f.control, 2)
    f.icon2 = Shared.Texture(name .. "Icon2", f.control, 2)
    f.cover1 = Shared.Solid(name .. "Cover1", f.control, 3, { 0, 0, 0, Shared.COVER_ALPHA })
    f.cover2 = Shared.Solid(name .. "Cover2", f.control, 3, { 0, 0, 0, Shared.COVER_ALPHA })

    f.crown = Shared.Texture(name .. "Crown", f.control, 6)
    f.crown:SetTexture(Shared.LEADER_ICON)


    f.name = Shared.Label(name .. "Name", f.control, TEXT_ALIGN_LEFT)
    f.text = Shared.Label(name .. "Text", f.control, TEXT_ALIGN_RIGHT)

    f.healthBg = Shared.Solid(name .. "HealthBg", f.control, 2, { 0.08, 0.08, 0.08, 0.9 })
    f.health = Shared.Solid(name .. "Health", f.control, 3, { 1, 1, 1, 1 })
    f.rainbow = {}
    for i = 1, Shared.RAINBOW_SLICES do
        local slice = Shared.Texture(name .. "Rainbow" .. i, f.control, 3)
        slice:SetTexture("")
        slice:SetHidden(true)
        f.rainbow[i] = slice
    end
    f.shield = Shared.Solid(name .. "Shield", f.control, 4, Shared.SHIELD_COLOR)
    f.trauma = Shared.Solid(name .. "Trauma", f.control, 4, Shared.TRAUMA_COLOR)

    f.magBg = Shared.Solid(name .. "MagBg", f.control, 2, { 0, 0, 0, 1 })
    f.mag = Shared.Solid(name .. "Mag", f.control, 3, Shared.MAG_COLOR)
    f.stamBg = Shared.Solid(name .. "StamBg", f.control, 2, { 0, 0, 0, 1 })
    f.stam = Shared.Solid(name .. "Stam", f.control, 3, Shared.STAM_COLOR)

    f.control:SetHidden(true)
    return f
end

local function LabelWidth(label, text)
    return zo_ceil(label:GetStringWidth(text) / GetUIGlobalScale())
end

local function SetExtra(f, extra)
    if f.extra == extra then return end
    f.extra = extra
    f.box.control:ClearAnchors()
    f.box.control:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.left and -extra or 0, 0)
    f.box.control:SetAnchor(BOTTOMRIGHT, f.control, BOTTOMRIGHT, f.left and 0 or extra, 0)
end

local function PlaceRate(f, alone)
    if f.rateAlone == alone then return end
    f.rateAlone = alone
    f.rate:ClearAnchors()
    f.rate:SetAnchor(CENTER, f.control, LEFT, alone and f.rateAloneX or f.rateX, f.textDrop)
end

local function LayoutNumbers(f, size, width, pad)
    local k = size / Shared.BASE_SIZE
    if not f.rate then
        local name = "AllinOne_GroupFrame" .. f.index
        f.rate = Shared.Label(name .. "Rate", f.control, TEXT_ALIGN_CENTER)
        f.amount = Shared.Label(name .. "Amount", f.control, TEXT_ALIGN_CENTER)
        f.divider = Shared.Solid(name .. "Divider", f.control, 6, Shared.DIVIDER_COLOR)
    end
    local font = Shared.Font(zo_max(10, zo_floor(Shared.NUMBER_SIZE * k + 0.5)))
    local gap = zo_max(4, zo_floor(Shared.NUMBER_GAP * k + 0.5))
    f.rate:SetFont(font)
    f.amount:SetFont(font)
    local rateW = LabelWidth(f.rate, "888.8K")
    local amountW = LabelWidth(f.amount, "88.88M")
    f.rateExtra = gap * 2 + rateW - pad
    f.fullExtra = gap * 4 + rateW + Shared.DIVIDER_W + amountW - pad
    local rateX = (f.left and -f.fullExtra or width - pad) + gap
    local dividerX = rateX + rateW + gap
    local amountX = dividerX + Shared.DIVIDER_W + gap
    f.rateX = rateX + zo_floor(rateW / 2)
    f.rateAloneX = f.left and (pad - gap - rateW + zo_floor(rateW / 2)) or f.rateX
    f.rateAlone = nil
    f.divider:ClearAnchors()
    f.divider:SetAnchor(LEFT, f.control, LEFT, dividerX, 0)
    f.divider:SetDimensions(Shared.DIVIDER_W, zo_floor(Shared.DIVIDER_H * k + 0.5))
    f.amount:ClearAnchors()
    f.amount:SetAnchor(CENTER, f.control, LEFT, amountX + zo_floor(amountW / 2), f.textDrop)
end

function Shared.LayoutFrame(f, size, magStam, numbers, left)
    local k = size / Shared.BASE_SIZE
    local pad = zo_max(2, zo_floor(Shared.SIDE_PAD * k + 0.5))
    local barW = zo_floor(Shared.BAR_W * k + 0.5)
    local barH = zo_floor(Shared.BAR_H * k + 0.5)
    local icon = zo_floor(Shared.ICON_SIZE * k + 0.5)
    local iconGap = 0
    local height = zo_max(barH + 4, zo_floor(Shared.CARD_H * k + 0.5))
    local padY = zo_floor((height - barH) / 2)
    local width = pad * 2 + barW + icon * 2

    f.control:SetDimensions(width, height)
    f.corner = zo_max(3, zo_floor(Shared.CARD_CORNER * k + 0.5))
    f.crownSize = zo_max(10, zo_floor(Shared.CROWN_SIZE * k + 0.5))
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

    f.text:SetFont(Shared.Font(zo_max(10, zo_floor(Shared.TEXT_SIZE * k + 0.5))))
    f.textInset = inset
    f.textDrop = zo_floor(Shared.TEXT_DROP * k + 0.5)
    f.text:SetHeight(barH)

    f.name:SetFont(Shared.Font(size))
    f.name:SetHeight(barH)
    f.nameX = pad + inset
    f.namePad = pad

    local line = zo_max(2, zo_floor(Shared.LINE_H * k + 0.5))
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
    f.numbers = numbers
    f.left = left
    if f.extra then
        f.extra = nil
        SetExtra(f, 0)
    end
    if numbers then LayoutNumbers(f, size, width, pad) end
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

Shared.effectFrames = {}
Shared.effecting = false

function Shared.RainbowAt(position)
    position = position - zo_floor(position)
    local scaled = position * #Shared.RAINBOW_COLORS
    local index = zo_floor(scaled)
    local blend = scaled - index
    local a = Shared.RAINBOW_COLORS[index + 1]
    local b = Shared.RAINBOW_COLORS[(index + 1) % #Shared.RAINBOW_COLORS + 1]
    return a[1] + (b[1] - a[1]) * blend, a[2] + (b[2] - a[2]) * blend, a[3] + (b[3] - a[3]) * blend
end

function Shared.HideRainbow(f)
    for i = 1, #f.rainbow do f.rainbow[i]:SetHidden(true) end
end

local function SetSmall(fill, width, pct, visible)
    fill:SetHidden(not visible or pct <= 0)
    fill:SetWidth(zo_max(1, zo_floor(width * zo_clamp(pct, 0, 1))))
end

local function FillNumbers(f, d)
    if not f.rate then return end
    local share = d.share
    local rate, amount
    if f.numbers and share and not d.offline and GF:NumbersShowing() then
        local healer = d.role == LFG_ROLE_HEAL
        if not d.role or d.role == LFG_ROLE_INVALID then healer = (share.raw or 0) > (share.dps or 0) end
        if (share.dps or 0) > 0 or (share.hps or 0) > 0 or (share.raw or 0) > 0 then
            local rateColor = healer and Shared.HPS_COLOR or Shared.DPS_COLOR
            local amountColor = healer and Shared.HEALING_COLOR or Shared.DAMAGE_COLOR
            rate = healer and share.hps or share.dps
            amount = healer and share.healing or share.damage
            f.rate:SetText(Shared.Short(rate or 0))
            f.rate:SetColor(rateColor[1], rateColor[2], rateColor[3], 1)
            if amount then
                f.amount:SetText(Shared.TotalText(amount))
                f.amount:SetColor(amountColor[1], amountColor[2], amountColor[3], 1)
            end
            f.rate:SetHidden(false)
            f.amount:SetHidden(amount == nil)
            f.divider:SetHidden(amount == nil)
            PlaceRate(f, amount == nil)
            SetExtra(f, amount and f.fullExtra or f.rateExtra)
            return
        end
    end
    f.rate:SetHidden(true)
    f.amount:SetHidden(true)
    f.divider:SetHidden(true)
    SetExtra(f, 0)
end

function GF:FillFrame(f, d)
    local sv = Shared.SV()
    f.control:SetHidden(false)

    f.crown:SetHidden(not d.leader)
    f.crown:ClearAnchors()
    f.crown:SetAnchor(TOPLEFT, f.healthBg, TOPLEFT, f.nameX - f.barX, 0)

    if d.dead then
        local c = Shared.NAME_DEAD
        if d.ressing then c = Shared.NAME_RESSING elseif d.pending then c = Shared.NAME_PENDING end
        f.name:SetText(d.plainName or d.name)
        f.name:SetColor(c[1], c[2], c[3], 1)
    else
        f.name:SetText(d.name)
        f.name:SetColor(1, 1, 1, d.offline and 0.5 or 1)
    end

    local edge = d.camp and Shared.EDGE_CAMP or Shared.EDGE_NORMAL
    if d.camp then
        f.box:SetEdgeColor(edge[1], edge[2], edge[3], 1)
    else
        ME:ClearScreenEdge(f.box, edge[1], edge[2], edge[3], 1)
    end
    ME:StyleScreenBox(f.box, (tonumber(sv.gfOpacity) or Shared.DEFAULTS.gfOpacity) / 100, f.corner)

    local alpha = 1
    if d.offline then alpha = 0.7 elseif d.outOfRange then alpha = 0.4 end
    f.control:SetAlpha(alpha)

    local share = d.share
    local hasUlt = share and ((share.ult1 or 0) ~= 0 or (share.ult2 or 0) ~= 0) and not d.offline
    local pct1, pct2 = 0, 0
    local texture1, texture2 = d.roleIcon, d.classIcon
    if hasUlt then
        pct1 = Shared.UltPercent(share.ult, share.cost1)
        pct2 = Shared.UltPercent(share.ult, share.cost2)
        if share.ult1 > 0 then texture1 = GetAbilityIcon(share.ult1) end
        if share.ult2 > 0 then texture2 = GetAbilityIcon(share.ult2) end
    end
    texture1, texture2 = texture1 or "", texture2 or ""
    f.icon1:SetTexture(texture1)
    f.icon2:SetTexture(texture2)
    f.icon1:SetHidden(texture1 == "")
    f.icon2:SetHidden(texture2 == "")
    local iconAlpha = d.offline and 0.5 or 1
    if hasUlt and share.ult1 > 0 then
        f.icon1:SetColor(1, 1, 1, iconAlpha)
    else
        f.icon1:SetColor(d.roleR or 1, d.roleG or 1, d.roleB or 1, iconAlpha)
    end
    if hasUlt and share.ult2 > 0 then
        f.icon2:SetColor(1, 1, 1, iconAlpha)
    else
        f.icon2:SetColor(d.classR or 1, d.classG or 1, d.classB or 1, iconAlpha)
    end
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
    local middle = f.barY + zo_floor(barH / 2) + f.textDrop
    f.text:ClearAnchors()
    f.text:SetAnchor(RIGHT, f.control, TOPLEFT, f.barX + f.barW - f.textInset, middle)
    f.name:ClearAnchors()
    f.name:SetAnchor(LEFT, f.control, TOPLEFT, f.nameX + (d.leader and f.crownSize or 0), middle)
    f.name:SetAnchor(RIGHT, f.text, LEFT, -f.namePad * 2, 0, ANCHOR_CONSTRAINS_X)

    local max = d.healthMax or 0
    local healthPct = 0
    if not d.dead and not d.offline and max > 0 then healthPct = zo_clamp((d.health or 0) / max, 0, 1) end
    local hr, hg, hb = Shared.ColorOf(ready and sv.gfUltColor or sv.gfHealthColor, Shared.DEFAULTS.gfHealthColor)
    local healthW = zo_max(1, zo_floor(f.barW * healthPct))
    f.health:SetCenterColor(hr, hg, hb, 1)
    f.health:ClearAnchors()
    f.health:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.barX, f.barY)
    f.health:SetDimensions(healthW, barH)

    local effect = sv.gfUltEffect or Shared.DEFAULTS.gfUltEffect
    local eligible = effect ~= "none" and (d.you or sv.gfEffectOn == "everyone") and not d.offline
    local animate = eligible and ready and healthPct > 0
    if effect ~= "none" and sv.gfEffectOn == "watched" and not d.you and hasUlt and not d.offline then
        local watched = self.watchSet or {}
        local hit1 = share.ult1 > 0 and pct1 >= 1 and watched[Shared.UltName(share.ult1) or ""]
        local hit2 = share.ult2 > 0 and pct2 >= 1 and watched[Shared.UltName(share.ult2) or ""]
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
    f.healthW = healthW
    f.health:SetHidden(healthPct <= 0 or f.effect == "rainbow")
    if f.effect == "rainbow" then
        local sliceW = healthW / Shared.RAINBOW_SLICES
        for i = 1, Shared.RAINBOW_SLICES do
            local slice = f.rainbow[i]
            local left = zo_floor((i - 1) * sliceW)
            local right = zo_floor(i * sliceW)
            slice:ClearAnchors()
            slice:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.barX + left, f.barY)
            slice:SetDimensions(zo_max(1, right - left), barH)
            slice:SetHidden(right <= left)
        end
    else
        Shared.HideRainbow(f)
    end
    if animate or f.pulseIcon1 or f.pulseIcon2 then
        Shared.effectFrames[f] = true
    else
        Shared.effectFrames[f] = nil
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

    FillNumbers(f, d)

    local text = ""
    local mode = sv.gfText
    if mode == "health" then
        if not d.dead and not d.offline and max > 0 then text = Shared.Short(d.health) .. "/" .. Shared.Short(max) end
    elseif hasUlt then
        if mode == "ultPoints" then
            text = tostring(share.ult)
        elseif share.ult >= Shared.MAX_ULT then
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
    if f.textShown ~= text then
        f.textShown = text
        f.text:SetText(text)
    end
end

local function OwnName()
    local name = ZO_GetPrimaryPlayerNameFromUnitTag("player") or GetUnitName("player")
    if ME.Meter and ME.Meter.NameText then return ME.Meter:NameText(name), name end
    return name, name
end

function Shared.LiveData(tag, index)
    local d = Shared.liveData[tag]
    if not d then
        d = {}
        Shared.liveData[tag] = d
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
    d.shield     = Shared.VisualValue(tag, ATTRIBUTE_VISUAL_POWER_SHIELDING)
    d.trauma     = Shared.VisualValue(tag, ATTRIBUTE_VISUAL_TRAUMA)
    d.roleIcon, d.roleR, d.roleG, d.roleB = Shared.RoleIcon(online and role or nil, GetUnitAlliance(tag))
    d.classIcon, d.classR, d.classG, d.classB = Shared.ClassIcon(GetUnitClassId(tag))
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

function Shared.PreviewData(p)
    local max = 30000
    local classIcon, classR, classG, classB = Shared.ClassIcon(p.classId)
    local share = nil
    if p.ult then
        share = {
            ult = p.ult, ult1 = OwnUlt(HOTBAR_CATEGORY_PRIMARY), ult2 = OwnUlt(HOTBAR_CATEGORY_BACKUP),
            cost1 = p.cost1, cost2 = p.cost2, mag = p.mag, stam = p.stam, camp = p.camp,
            dps = p.dps, hps = p.hps, damage = p.damage, healing = p.healing,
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
        roleIcon   = Shared.RoleIcon(p.role),
        roleR      = 1,
        roleG      = 1,
        roleB      = 1,
        classIcon  = classIcon,
        classR     = classR,
        classG     = classG,
        classB     = classB,
        camp       = p.camp,
        share      = share,
        role       = p.role,
        you        = p.you,
    }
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
    local sv = Shared.SV()
    local hud = LibUser562:IsHudShowing()
    local active = sv.gfShow and hud and Shared.ZoneAllowed()
    local tag = active and LeaderTag() or nil
    local x, y, z, px, py, pz
    if tag then x, y, z, px, py, pz = Positions(tag) end

    local gx, gy, gz
    if sv.gfLeaderMarker and x then gx, gy, gz = WorldPositionToGuiRender3DPosition(x, y, z) end
    if gx and gy and gz then
        local heading = GetPlayerCameraHeading()
        if heading > math.pi then heading = heading - 2 * math.pi end
        self.marker:Set3DRenderSpaceOrigin(gx, gy + (tonumber(sv.gfMarkerHeight) or Shared.DEFAULTS.gfMarkerHeight), gz)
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
    arrow:SetTransformOffset((px - sx) / 100, (py + Shared.ARROW_LIFT) / 100, (pz - sz) / 100)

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
    if not self.panel then return end
    local sv = Shared.SV()
    local want = sv.gfShow and (sv.gfLeaderMarker or sv.gfLeaderArrow)
    if want == Shared.pointing then
        if not want then self:UpdatePointers() end
        return
    end
    Shared.pointing = want
    if want then
        EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Pointer", Shared.POINTER_MS, function() GF:UpdatePointers() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Pointer")
    end
    self:UpdatePointers()
end
