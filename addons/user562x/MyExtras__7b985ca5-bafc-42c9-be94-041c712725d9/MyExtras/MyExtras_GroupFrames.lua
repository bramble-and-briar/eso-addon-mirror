local ME = MyExtras
local GF = {}
ME.GroupFrames = GF

--------------------------------------------------
-- Config
--------------------------------------------------
local EVENT_NAME    = ME.name .. "_GroupFrames"
local HIDE_REASON   = ME.name .. "_GroupFrames"
local MAX_MEMBERS   = 12
local TICK_MS       = 250
local REBUILD_MS    = 100
local POINTER_MS    = 20
local MOVE_SPEED    = 500
local SCALE_SPEED   = 10
local SIZE_MIN      = 12
local SIZE_MAX      = 32
local ARROW_MIN     = 24
local ARROW_MAX     = 128
local FRAME_W       = 15
local FRAME_H       = 2.9
local FRAME_GAP     = 0.3
local COLUMN_GAP    = 0.6
local MAX_ULT       = 500
local MARKER_SIZE   = 1.5
local MARKER_HEIGHT = 3.2

local LEADER_ICON = "EsoUI/Art/UnitFrames/Gamepad/gp_Group_Leader.dds"
local ARROW_ICON  = "EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds"

local NAME_DEAD    = { 1, 0.25, 0.25 }
local NAME_RESSING = { 1, 0.9, 0.2 }
local NAME_PENDING = { 0.3, 1, 0.3 }
local EDGE_NORMAL  = { 0.55, 0.55, 0.55 }
local EDGE_CAMP    = { 1, 0.15, 0.15 }

local SHIELD_COLOR = { 1, 1, 1, 0.45 }
local TRAUMA_COLOR = { 0.45, 0.1, 0.55, 0.85 }
local MAG_COLOR    = { 0.2, 0.45, 0.95, 1 }
local STAM_COLOR   = { 0.2, 0.75, 0.35, 1 }

local SCOPED = {
    gfShow          = false,
    gfPvpOnly       = false,
    gfHideGame      = true,
    gfColumns       = 2,
    gfMagStam       = true,
    gfText          = "ultPercent",
    gfFont          = "EsoUI/Common/Fonts/FTN57.otf",
    gfSize          = 18,
    gfStretch       = 100,
    gfPosX          = 40,
    gfPosY          = 260,
    gfOpacity       = 100,
    gfHealthColor   = { r = 0.62, g = 0.13, b = 0.13, a = 1 },
    gfUltColor      = { r = 0.18, g = 0.50, b = 0.85, a = 1 },
    gfLeaderMarker  = false,
    gfLeaderArrow   = false,
    gfArrowX        = 960,
    gfArrowY        = 260,
    gfArrowSize     = 48,
    gfArrowStretch  = 100,
}
GF.defaults = SCOPED
local DEFAULTS = SCOPED

local scope = ME:NewScope("groupFramesCharSettings")
scope:AddDefaults(SCOPED, "groupFrames")

GF.textChoices = {
    { name = "Ultimate Percent", value = "ultPercent" },
    { name = "Ultimate Points",  value = "ultPoints"  },
    { name = "Health",           value = "health"     },
}

local PREVIEW = {
    { name = "Group Member 1",  leader = true, role = LFG_ROLE_TANK, classId = 1,   health = 1,    ult = 500, cost1 = 250, cost2 = 200, mag = 60,  stam = 90 },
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
GF.movingArrow = false

local hudShowing   = { hud = false, hudui = false }
local listening    = false
local ticking      = false
local pointing     = false
local hidingGame   = false
local frames       = {}
local tagFrames    = {}
local visuals      = {}
local memberCount  = 0
local layoutKey    = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return scope:Settings()
end

local function Font(size)
    return string.format("%s|%d|soft-shadow-thick", SV().gfFont, size)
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
    f.cover1 = Solid(name .. "Cover1", f.control, 3, { 0, 0, 0, 0.65 })
    f.cover2 = Solid(name .. "Cover2", f.control, 3, { 0, 0, 0, 0.65 })

    f.crown = Texture(name .. "Crown", f.control, 6)
    f.crown:SetTexture(LEADER_ICON)

    f.name = Label(name .. "Name", f.control, TEXT_ALIGN_LEFT)
    f.text = Label(name .. "Text", f.control, TEXT_ALIGN_RIGHT)

    f.healthBg = ME:CreateRoundBox(name .. "HealthBg", f.control, 1)
    f.healthBg:SetFillColor(0.08, 0.08, 0.08, 0.9)
    f.healthBg:SetEdgeColor(0, 0, 0, 0)
    f.health = ME:CreateRoundBox(name .. "Health", f.control, 2)
    f.health:SetEdgeColor(0, 0, 0, 0)
    f.shield = Solid(name .. "Shield", f.control, 4, SHIELD_COLOR)
    f.trauma = Solid(name .. "Trauma", f.control, 4, TRAUMA_COLOR)

    f.magBg = Solid(name .. "MagBg", f.control, 2, { 0.08, 0.08, 0.08, 0.9 })
    f.mag = Solid(name .. "Mag", f.control, 3, MAG_COLOR)
    f.stamBg = Solid(name .. "StamBg", f.control, 2, { 0.08, 0.08, 0.08, 0.9 })
    f.stam = Solid(name .. "Stam", f.control, 3, STAM_COLOR)

    f.control:SetHidden(true)
    return f
end

local function LayoutFrame(f, size, magStam)
    local width = zo_floor(size * FRAME_W)
    local height = zo_floor(size * FRAME_H)
    local pad = zo_max(2, zo_floor(size * 0.25))
    local icon = height - pad * 2
    local right = zo_floor(pad * 1.5)

    f.control:SetDimensions(width, height)
    f.box:SetCorner(zo_max(4, zo_floor(size * 0.6)))

    f.icon1:SetDimensions(icon, icon)
    f.icon1:ClearAnchors()
    f.icon1:SetAnchor(TOPLEFT, f.control, TOPLEFT, pad, pad)
    f.icon2:SetDimensions(icon, icon)
    f.icon2:ClearAnchors()
    f.icon2:SetAnchor(TOPLEFT, f.icon1, TOPRIGHT, zo_floor(pad / 2), 0)
    f.cover1:ClearAnchors()
    f.cover1:SetAnchor(TOPLEFT, f.icon1, TOPLEFT, 0, 0)
    f.cover2:ClearAnchors()
    f.cover2:SetAnchor(TOPLEFT, f.icon2, TOPLEFT, 0, 0)
    f.iconSize = icon

    local x = pad * 2 + zo_floor(pad / 2) + icon * 2
    f.crown:SetDimensions(size, size)
    f.crown:ClearAnchors()
    f.crown:SetAnchor(TOPLEFT, f.control, TOPLEFT, x, pad)

    f.text:SetFont(Font(size))
    f.text:ClearAnchors()
    f.text:SetAnchor(TOPRIGHT, f.control, TOPRIGHT, -right, pad)
    f.text:SetHeight(size)

    f.name:SetFont(Font(size))
    f.nameX = x
    f.namePad = pad
    f.nameShift = size + zo_floor(pad / 2)
    f.name:SetHeight(size)

    local barTop = pad + zo_floor(size * 1.2)
    local barH = magStam and zo_floor(size * 0.75) or zo_floor(size * 0.95)
    local barW = width - x - right
    f.barX, f.barY, f.barW, f.barH = x, barTop, barW, barH

    f.healthBg.control:ClearAnchors()
    f.healthBg.control:SetAnchor(TOPLEFT, f.control, TOPLEFT, x, barTop)
    f.healthBg.control:SetDimensions(barW, barH)
    f.healthBg:SetCorner(zo_floor(barH / 2))
    f.health:SetCorner(zo_floor(barH / 2))

    local smallTop = barTop + barH + zo_max(1, zo_floor(size * 0.15))
    local smallH = zo_max(2, zo_floor(size * 0.22))
    local gap = zo_max(2, zo_floor(size * 0.2))
    local half = zo_floor((barW - gap) / 2)
    f.smallW = half
    local pieces = { { f.magBg, f.mag, x }, { f.stamBg, f.stam, x + half + gap } }
    for i = 1, #pieces do
        local bg, fill, left = pieces[i][1], pieces[i][2], pieces[i][3]
        bg:ClearAnchors()
        bg:SetAnchor(TOPLEFT, f.control, TOPLEFT, left, smallTop)
        bg:SetDimensions(half, smallH)
        fill:ClearAnchors()
        fill:SetAnchor(TOPLEFT, bg, TOPLEFT, 0, 0)
        fill:SetHeight(smallH)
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

local function SetSmall(fill, width, pct, visible)
    fill:SetHidden(not visible or pct <= 0)
    fill:SetWidth(zo_max(1, zo_floor(width * zo_clamp(pct, 0, 1))))
end

function GF:FillFrame(f, d)
    local sv = SV()
    f.control:SetHidden(false)

    f.crown:SetHidden(not d.leader)
    f.name:ClearAnchors()
    local nameX = f.nameX + (d.leader and f.nameShift or 0)
    f.name:SetAnchor(TOPLEFT, f.control, TOPLEFT, nameX, f.namePad)
    f.name:SetAnchor(TOPRIGHT, f.text, TOPLEFT, -f.namePad, 0, ANCHOR_CONSTRAINS_X)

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
    if hasUlt then
        pct1 = UltPercent(share.ult, share.cost1)
        pct2 = UltPercent(share.ult, share.cost2)
        f.icon1:SetTexture(share.ult1 > 0 and GetAbilityIcon(share.ult1) or d.roleIcon)
        f.icon2:SetTexture(share.ult2 > 0 and GetAbilityIcon(share.ult2) or d.classIcon)
    else
        f.icon1:SetTexture(d.roleIcon)
        f.icon2:SetTexture(d.classIcon)
    end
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

    local max = d.healthMax or 0
    local healthPct = 0
    if not d.dead and not d.offline and max > 0 then healthPct = zo_clamp((d.health or 0) / max, 0, 1) end
    local hr, hg, hb = ColorOf(ready and sv.gfUltColor or sv.gfHealthColor, DEFAULTS.gfHealthColor)
    f.health:SetFillColor(hr, hg, hb, 1)
    f.health:SetHidden(healthPct <= 0)
    f.health.control:ClearAnchors()
    f.health.control:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.barX, f.barY)
    f.health.control:SetDimensions(zo_max(zo_floor(f.barW * healthPct), f.barH), f.barH)

    local shieldPct = (max > 0 and not d.dead) and zo_clamp((d.shield or 0) / max, 0, 1) or 0
    f.shield:SetHidden(shieldPct <= 0)
    f.shield:ClearAnchors()
    f.shield:SetAnchor(TOPLEFT, f.control, TOPLEFT, f.barX, f.barY)
    f.shield:SetDimensions(zo_max(1, zo_floor(f.barW * shieldPct)), f.barH)

    local traumaPct = (max > 0 and not d.dead) and zo_clamp((d.trauma or 0) / max, 0, healthPct) or 0
    f.trauma:SetHidden(traumaPct <= 0)
    f.trauma:ClearAnchors()
    f.trauma:SetAnchor(TOPRIGHT, f.control, TOPLEFT, f.barX + zo_floor(f.barW * healthPct), f.barY)
    f.trauma:SetDimensions(zo_max(1, zo_floor(f.barW * traumaPct)), f.barH)

    local showSmall = f.magStam and share ~= nil and not d.offline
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
        elseif (share.cost2 or 0) > 0 and (share.cost1 or 0) > 0 then
            text = zo_floor(pct1 * 100) .. "/" .. zo_floor(pct2 * 100) .. "%"
        else
            text = zo_floor(zo_max(pct1, pct2) * 100) .. "%"
        end
    end
    f.text:SetText(text)
end

local function OwnName()
    local name = ZO_GetPrimaryPlayerNameFromUnitTag("player") or GetUnitName("player")
    if ME.Meter and ME.Meter.NameText then return ME.Meter:NameText(name), name end
    return name, name
end

local function LiveData(tag)
    local health, healthMax = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    local share = ME.GroupShare and ME.GroupShare:Get(tag) or nil
    local plain = ZO_GetPrimaryPlayerNameFromUnitTag(tag) or GetUnitName(tag)
    local name = plain
    if AreUnitsEqual(tag, "player") then
        name, plain = OwnName()
    elseif share then
        name = ME.GroupShare.ColorName(plain, share.nameMode, share.r, share.g, share.b)
    end
    local dead = IsUnitDead(tag)
    return {
        name       = name,
        plainName  = plain,
        leader     = IsUnitGroupLeader(tag),
        offline    = not IsUnitOnline(tag),
        outOfRange = not IsUnitInGroupSupportRange(tag),
        dead       = dead,
        ressing    = dead and IsUnitBeingResurrected(tag),
        pending    = dead and DoesUnitHaveResurrectPending(tag),
        health     = health or 0,
        healthMax  = healthMax or 0,
        shield     = VisualValue(tag, ATTRIBUTE_VISUAL_POWER_SHIELDING),
        trauma     = VisualValue(tag, ATTRIBUTE_VISUAL_TRAUMA),
        roleIcon   = RoleIcon(GetGroupMemberSelectedRole(tag), GetUnitAlliance(tag)),
        classIcon  = ClassIcon(GetUnitClassId(tag)),
        camp       = share and share.camp or false,
        share      = share,
    }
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
    }
end

--------------------------------------------------
-- Panel
--------------------------------------------------
function GF:CreatePanel()
    local block = WINDOW_MANAGER:CreateTopLevelWindow("MyExtras_GroupFramesPanel")
    block:SetDrawLayer(DL_BACKGROUND)
    block:SetDrawTier(DT_LOW)
    block:SetMouseEnabled(false)
    block:SetDimensions(10, 10)
    block:SetHidden(true)
    self.panel = block
    for i = 1, MAX_MEMBERS do frames[i] = CreateFrame(i, block) end

    local arrowPanel = WINDOW_MANAGER:CreateTopLevelWindow("MyExtras_GroupArrowPanel")
    arrowPanel:SetDrawLayer(DL_BACKGROUND)
    arrowPanel:SetDrawTier(DT_LOW)
    arrowPanel:SetMouseEnabled(false)
    arrowPanel:SetHidden(true)
    self.arrowPanel = arrowPanel
    local arrow = Texture("MyExtras_GroupArrow", arrowPanel, 1)
    arrow:SetTexture(ARROW_ICON)
    arrow:SetAnchor(TOP, arrowPanel, TOP, 0, 0)
    self.arrow = arrow
    local distance = Label("MyExtras_GroupArrowDistance", arrowPanel, TEXT_ALIGN_CENTER)
    distance:SetAnchor(TOP, arrow, BOTTOM, 0, 0)
    self.distance = distance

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

function GF:Layout(count)
    if not self.panel then return end
    local sv = SV()
    local size = sv.gfSize or DEFAULTS.gfSize
    local columns = zo_clamp(tonumber(sv.gfColumns) or DEFAULTS.gfColumns, 1, 4)
    local magStam = sv.gfMagStam == true
    local key = table.concat({ size, columns, tostring(magStam), count, sv.gfFont }, ":")
    if key == layoutKey then return end
    layoutKey = key

    local rows = zo_max(1, zo_ceil(count / columns))
    local gap = zo_max(2, zo_floor(size * FRAME_GAP))
    local columnGap = zo_max(4, zo_floor(size * COLUMN_GAP))
    local width, height = 0, 0
    for i = 1, MAX_MEMBERS do
        local f = frames[i]
        width, height = LayoutFrame(f, size, magStam)
        local column = zo_floor((i - 1) / rows)
        local row = (i - 1) % rows
        f.control:ClearAnchors()
        f.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, column * (width + columnGap), row * (height + gap))
    end
    local usedColumns = zo_max(1, zo_min(columns, zo_ceil(count / rows)))
    self.panel:SetDimensions(usedColumns * width + (usedColumns - 1) * columnGap, rows * height + (rows - 1) * gap)
end

function GF:ApplyPosition()
    if not self.panel then return end
    local sv = SV()
    self.panel:ClearAnchors()
    self.panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.gfPosX, sv.gfPosY)
    ME:ApplyStretch(self.panel, sv.gfStretch, 0, 0)

    self.arrowPanel:ClearAnchors()
    self.arrowPanel:SetAnchor(CENTER, GuiRoot, TOPLEFT, sv.gfArrowX, sv.gfArrowY)
    local size = sv.gfArrowSize or DEFAULTS.gfArrowSize
    self.arrow:SetDimensions(size, size)
    self.distance:SetFont(Font(zo_max(14, zo_floor(size * 0.4))))
    self.distance:SetDimensions(size * 3, zo_floor(size * 0.5))
    self.arrowPanel:SetDimensions(size * 3, size + zo_floor(size * 0.5))
    ME:ApplyStretch(self.arrowPanel, sv.gfArrowStretch)
end

function GF:Render()
    if not self.panel then return end
    local preview = self.preview or self.moving
    local list = {}
    tagFrames = {}
    if preview then
        for i = 1, #PREVIEW do list[i] = PreviewData(PREVIEW[i]) end
    elseif IsUnitGrouped("player") then
        for i = 1, zo_min(GetGroupSize(), MAX_MEMBERS) do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then
                list[#list + 1] = LiveData(tag)
                tagFrames[tag] = frames[#list]
                frames[#list].tag = tag
            end
        end
    end
    memberCount = #list
    self:Layout(zo_max(memberCount, 1))
    for i = 1, MAX_MEMBERS do
        local f = frames[i]
        if list[i] then
            self:FillFrame(f, list[i])
        else
            f.control:SetHidden(true)
            f.tag = nil
        end
    end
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
    local hud = hudShowing.hud or hudShowing.hudui
    local active = sv.gfShow and hud and ZoneAllowed()
    local tag = active and LeaderTag() or nil
    local x, y, z, px, py, pz
    if tag then x, y, z, px, py, pz = Positions(tag) end

    local gx, gy, gz
    if sv.gfLeaderMarker and x then gx, gy, gz = WorldPositionToGuiRender3DPosition(x, y, z) end
    if gx and gy and gz then
        local heading = GetPlayerCameraHeading()
        if heading > math.pi then heading = heading - 2 * math.pi end
        self.marker:Set3DRenderSpaceOrigin(gx, gy + MARKER_HEIGHT, gz)
        self.marker:Set3DRenderSpaceOrientation(0, heading, 0)
        self.marker:SetHidden(false)
        self.markerTop:SetHidden(false)
    else
        self.marker:SetHidden(true)
        self.markerTop:SetHidden(true)
    end

    if self.movingArrow or self.preview then
        self.arrow:SetTextureRotation(-math.pi / 4, 0.5, 0.5)
        self.distance:SetText("45m")
        self.arrowPanel:SetHidden(not (self.movingArrow or sv.gfLeaderArrow))
    elseif sv.gfLeaderArrow and x then
        local fx, _, fz = GetCameraForward(SPACE_WORLD)
        local rotation = zo_atan2(fx, fz) - zo_atan2(x - px, z - pz)
        self.arrow:SetTextureRotation(rotation, 0.5, 0.5)
        local meters = zo_floor(zo_distance3D(px, py, pz, x, y, z) / 100)
        self.distance:SetText(meters .. "m")
        self.arrowPanel:SetHidden(false)
    else
        self.arrowPanel:SetHidden(true)
    end
end

function GF:UpdatePointing()
    local sv = SV()
    local want = (sv.gfShow and (sv.gfLeaderMarker or sv.gfLeaderArrow)) or self.movingArrow or self.preview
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
    if not (hudShowing.hud or hudShowing.hudui or ME.placing == true) then return false end
    if not IsUnitGrouped("player") then return false end
    return ZoneAllowed()
end

function GF:SetGameFramesHidden(hidden)
    if hidden == hidingGame then return end
    if not (UNIT_FRAMES and UNIT_FRAMES.SetGroupAndRaidFramesHiddenForReason) then return end
    hidingGame = hidden
    UNIT_FRAMES:SetGroupAndRaidFramesHiddenForReason(HIDE_REASON, hidden)
end

function GF:UpdateVisibility()
    if not self.panel then return end
    local show = self:ShouldShow()
    if show then self:Render() end
    self.panel:SetHidden(not show)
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
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Tick", TICK_MS, function() GF:Render() end)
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
        GF:UpdateVisibility()
    end)
end

local function OnTagEvent(_, tag)
    if type(tag) == "string" then GF:UpdateTag(tag) end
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
    GF:UpdateTag(tag)
end

local STRUCTURE_EVENTS = {
    EVENT_GROUP_UPDATE, EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_LEADER_UPDATE,
    EVENT_GROUP_MEMBER_ROLE_CHANGED, EVENT_GROUP_MEMBER_CONNECTED_STATUS, EVENT_UNIT_CREATED, EVENT_UNIT_DESTROYED,
    EVENT_ZONE_CHANGED,
}

local TAG_EVENTS = { EVENT_GROUP_SUPPORT_RANGE_UPDATE, EVENT_UNIT_DEATH_STATE_CHANGED }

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
    local names = { "hud", "hudui" }
    for i = 1, #names do
        local sceneName = names[i]
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if scene then
            hudShowing[sceneName] = scene:IsShowing()
            scene:RegisterCallback("StateChange", function(oldState, newState)
                hudShowing[sceneName] = newState == SCENE_SHOWING or newState == SCENE_SHOWN
                GF:UpdateVisibility()
            end)
        end
    end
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
    if self.moving or self.movingArrow then return end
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

function GF:StartArrowMove()
    if self.moving or self.movingArrow then return end
    self.movingArrow = true
    local started = LibUser562:StartMove({
        controls    = { self.arrowPanel },
        moveSpeed   = MOVE_SPEED,
        scaleSpeed  = SCALE_SPEED * 2,
        sizeMin     = ARROW_MIN,
        sizeMax     = ARROW_MAX,
        defaults    = { x = DEFAULTS.gfArrowX, y = DEFAULTS.gfArrowY, size = DEFAULTS.gfArrowSize },
        getPosition = function() return SV().gfArrowX, SV().gfArrowY end,
        setPosition = function(x, y)
            local sv = SV()
            sv.gfArrowX, sv.gfArrowY = x, y
            GF:ApplyPosition()
        end,
        getSize    = function() return SV().gfArrowSize end,
        setSize    = function(size)
            SV().gfArrowSize = size
            GF:ApplyPosition()
        end,
        getStretch = function() return SV().gfArrowStretch or 100 end,
        setStretch = function(percent)
            SV().gfArrowStretch = percent
            ME:ApplyStretch(GF.arrowPanel, percent)
        end,
        onShow = function()
            ME:SetPlacing(true)
            GF:UpdatePointing()
        end,
        onHide = function()
            GF.movingArrow = false
            ME:SetPlacing(false)
            GF:UpdatePointing()
        end,
    })
    if not started then self.movingArrow = false end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function GF:GetPreviewControls()
    local list = {}
    if self.panel then list[#list + 1] = self.panel end
    if self.arrowPanel then list[#list + 1] = self.arrowPanel end
    return list
end

local function ColorOption(name, key, tooltip)
    return {
        type    = "colorpicker",
        name    = ME.RainbowText(name),
        default = SCOPED[key],
        tooltip = tooltip,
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
                    type     = "slider",
                    name     = "Columns",
                    min      = 1, max = 4, step = 1,
                    default  = SCOPED.gfColumns,
                    tooltip  = "How many columns your group is split into. Default is " .. SCOPED.gfColumns .. ".",
                    getFunc  = function() return SV().gfColumns end,
                    setFunc  = function(val)
                        SV().gfColumns = val
                        GF:Render()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Show Magicka and Stamina",
                    preset   = "YES_NO",
                    default  = SCOPED.gfMagStam,
                    tooltip  = "Shows small magicka and stamina bars under each health bar. Only for group members with Group Sharing on.",
                    getFunc  = function() return SV().gfMagStam end,
                    setFunc  = function(val)
                        SV().gfMagStam = val
                        GF:Render()
                    end,
                },
                {
                    type     = "dropdown",
                    name     = "Frame Text",
                    tooltip  = "What shows on the right of each name. Default is Ultimate Percent.",
                    details  = "Ultimate Percent: how full their front and back bar ultimates are, like 80/100%. Shows Maxed at 500.\n"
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
                    name     = "Leader Marker",
                    preset   = "YES_NO",
                    default  = SCOPED.gfLeaderMarker,
                    tooltip  = "Puts a crown above your group leader's head so you can find them. You can see it through walls.",
                    disabled = IsOff,
                    getFunc  = function() return SV().gfLeaderMarker end,
                    setFunc  = function(val)
                        SV().gfLeaderMarker = val
                        GF:UpdatePointing()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Leader Arrow",
                    preset   = "YES_NO",
                    default  = SCOPED.gfLeaderArrow,
                    tooltip  = "Shows an arrow that points to your group leader, with how far away they are.",
                    disabled = IsOff,
                    getFunc  = function() return SV().gfLeaderArrow end,
                    setFunc  = function(val)
                        SV().gfLeaderArrow = val
                        GF:UpdatePointing()
                    end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale Leader Arrow",
                    buttonText = "Move / Scale",
                    tooltip    = "Move the leader arrow with the left stick. Right stick up and down scales it.",
                    func       = function() GF:StartArrowMove() end,
                },
                {
                    type    = "submenu",
                    name    = "Appearance",
                    tooltip = "Font, colors and background for your group frames.",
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
                        ColorOption("Health Color", "gfHealthColor", "The color of each health bar."),
                        ColorOption("Ult Ready Color", "gfUltColor", "The health bar turns this color when that member's ultimate is ready."),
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
