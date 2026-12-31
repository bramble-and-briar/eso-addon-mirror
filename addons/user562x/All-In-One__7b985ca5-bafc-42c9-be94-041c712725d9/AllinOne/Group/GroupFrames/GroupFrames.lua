local ME = AllinOne
local GF = {}
ME.GroupFrames = GF
GF.share = {}
local Shared = GF.share

--------------------------------------------------
-- Config
--------------------------------------------------
Shared.EVENT_NAME    = ME.name .. "_GroupFrames"
Shared.MAX_MEMBERS   = 12
Shared.FLUSH_MS      = 100
Shared.DEAD_TICKS    = 3
Shared.SAFETY_TICKS  = 50
local REBUILD_MS    = 100
Shared.POINTER_MS    = 0
Shared.MOVE_SPEED    = 500
Shared.SCALE_SPEED   = 10
Shared.SIZE_MIN      = 14
Shared.SIZE_MAX      = 40
Shared.ARROW_LIFT    = 50
Shared.BASE_SIZE     = 20
Shared.BAR_W         = 191
Shared.BAR_H         = 36
Shared.ICON_SIZE     = 28
Shared.SIDE_PAD      = 4
Shared.STRIP_H       = 25
Shared.STRIP_SIZE    = 20
Shared.STRIP_DROP    = 5
Shared.CARD_GAP      = 4
Shared.CARD_CORNER   = 6
Shared.CARD_GLOW     = 0.15
Shared.CROWN_SIZE    = 20
Shared.CROWN_GAP     = 3
Shared.ICON_DIM      = 55 / 255
Shared.EFFECT_MS     = 33
Shared.PULSE_BASE_MS = 4500
Shared.RAINBOW_BASE_MS = 9000
Shared.RAINBOW_SLICES = 14
Shared.RAINBOW_COLORS = {
    { 1, 0.13, 0.13 }, { 1, 0.6, 0 }, { 1, 0.93, 0 }, { 0.2, 0.87, 0.2 },
    { 0, 0.8, 0.8 }, { 0.2, 0.6, 1 }, { 0.73, 0.27, 0.93 },
}
Shared.LINE_H        = 4
Shared.TEXT_SIZE     = 18
Shared.MAX_ULT       = 500
Shared.MARKER_SIZE   = 3
Shared.TEXT_DROP     = 5

Shared.LEADER_ICON = "EsoUI/Art/UnitFrames/Gamepad/gp_Group_Leader.dds"

Shared.NAME_DEAD    = { 1, 0.25, 0.25 }
Shared.NAME_RESSING = { 1, 0.9, 0.2 }
Shared.NAME_PENDING = { 0.3, 1, 0.3 }
Shared.EDGE_NORMAL  = { 0.55, 0.55, 0.55 }
Shared.EDGE_CAMP    = { 1, 0.15, 0.15 }

Shared.SHIELD_COLOR = { 1, 1, 1, 0.45 }
Shared.TRAUMA_COLOR = { 0.45, 0.1, 0.55, 0.85 }
Shared.MAG_COLOR    = { 0.008, 0.322, 0.780, 1 }
Shared.STAM_COLOR   = { 0, 1, 0, 1 }
Shared.TRACK_COLOR  = { 0.08, 0.08, 0.08, 0.9 }

Shared.SCOPED = {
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
GF.defaults = Shared.SCOPED
Shared.DEFAULTS = Shared.SCOPED

Shared.scope = ME:NewScope("groupFramesCharSettings")
Shared.scope:AddDefaults(Shared.SCOPED, "groupFrames")

GF.columnChoices = {
    { name = "1 Column",  value = 1 },
    { name = "2 Columns", value = 2 },
}

GF.orderChoices = {
    { name = "Game's Default",   value = "game"     },
    { name = "All In One Default", value = "myextras" },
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
    { name = "Watched Ults", value = "watched"  },
}

GF.textChoices = {
    { name = "Ult %", value = "ultPercent" },
    { name = "Ult Points",  value = "ultPoints"  },
    { name = "Health",           value = "health"     },
}

Shared.PREVIEW_TOTAL = 18300000

Shared.PREVIEW = {
    { name = "Group Member 1",  leader = true, you = true, role = LFG_ROLE_TANK, classId = 1,   health = 1,    ult = 500, cost1 = 250, cost2 = 200, mag = 60,  stam = 90, dps = 9800, damage = 813400 },
    { name = "Group Member 2",  role = LFG_ROLE_HEAL, classId = 6,   health = 0.8, shield = 0.3, ult = 120, cost1 = 250, cost2 = 175, mag = 85, stam = 40, hps = 24600, raw = 39800, healing = 2041800 },
    { name = "Group Member 3",  marker = TARGET_MARKER_TYPE_TWO, role = LFG_ROLE_DPS,  classId = 117, health = 0.55, trauma = 0.15, ult = 210, cost1 = 200, cost2 = 250, mag = 30, stam = 70, dps = 61800, damage = 5129400 },
    { name = "Group Member 4",  role = LFG_ROLE_DPS,  classId = 3,   dead = true },
    { name = "Group Member 5",  role = LFG_ROLE_DPS,  classId = 2,   dead = true, ressing = true },
    { name = "Group Member 6",  role = LFG_ROLE_HEAL, classId = 4,   dead = true, pending = true },
    { name = "Group Member 7",  role = LFG_ROLE_DPS,  classId = 5,   health = 0.9, outOfRange = true },
    { name = "Group Member 8",  role = LFG_ROLE_DPS,  classId = 1,   offline = true },
    { name = "Group Member 9",  role = LFG_ROLE_DPS,  classId = 6,   health = 0.7, camp = true, ult = 75, cost1 = 150, cost2 = 150, mag = 50, stam = 50, dps = 54900, damage = 4556700 },
    { name = "Group Member 10", role = LFG_ROLE_TANK, classId = 117, health = 0.95 },
    { name = "Group Member 11", role = LFG_ROLE_DPS,  classId = 3,   health = 0.35, ult = 300, cost1 = 250, cost2 = 250, mag = 15, stam = 95, dps = 47100, damage = 3909300 },
    { name = "Group Member 12", role = LFG_ROLE_DPS,  classId = 2,   health = 0.65, shield = 0.5 },
}

GF.preview = false
GF.moving  = false
GF.numbersPreview = false

local listening    = false
Shared.ticking      = false
Shared.pointing     = false
Shared.hidingGame   = false
Shared.frames       = {}
Shared.tagFrames    = {}
local visuals      = {}
Shared.memberCount  = 0
Shared.dirty        = {}
Shared.liveData     = {}
Shared.flushCount   = 0
Shared.layoutKey    = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
function Shared.SV()
    return Shared.scope:Settings()
end

function Shared.Opacity()
    return (tonumber(Shared.SV().gfOpacity) or Shared.DEFAULTS.gfOpacity) / 100
end

function Shared.Font(size)
    return string.format("%s|%d|thick-outline", Shared.SV().gfFont, size)
end

function Shared.SampleFont()
    return string.format("%s|40|soft-shadow-thick", Shared.SV().gfFont)
end

function Shared.ColorOf(c, fallback)
    if type(c) ~= "table" then c = fallback end
    return c.r or 1, c.g or 1, c.b or 1
end

function Shared.Short(value)
    value = zo_floor((value or 0) + 0.5)
    if value >= 1000000 then return string.format("%.1fM", value / 1000000) end
    if value >= 1000 then return string.format("%.1fK", value / 1000) end
    return tostring(value)
end

function Shared.TotalText(value)
    value = zo_floor((value or 0) + 0.5)
    if value >= 1000000000 then return string.format("%.2fB", value / 1000000000) end
    if value >= 100000000 then return string.format("%.1fM", value / 1000000) end
    if value >= 1000000 then return string.format("%.2fM", value / 1000000) end
    if value >= 1000 then return string.format("%.0fK", value / 1000) end
    return tostring(value)
end

function Shared.Solid(name, parent, level, color)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    c:SetEdgeTexture("", 1, 1, 1, 0)
    c:SetEdgeColor(0, 0, 0, 0)
    c:SetCenterColor(color[1], color[2], color[3], color[4] or 1)
    c:SetDrawLevel(level)
    return c
end

function Shared.Texture(name, parent, level)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    c:SetDrawLevel(level)
    return c
end

function Shared.Label(name, parent, align)
    local c = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    c:SetHorizontalAlignment(align)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    c:SetColor(1, 1, 1, 1)
    c:SetDrawLevel(6)
    return c
end

local CHAT_TAG = "Group"
Shared.MAX_COLUMN = 6

function Shared.Say(text)
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. text)
end

function Shared.UltName(abilityId)
    if not abilityId or abilityId <= 0 then return nil end
    local name = GetAbilityName(abilityId)
    if not name or name == "" then return nil end
    return ZO_CachedStrFormat("<<1>>", name)
end

function Shared.WatchSet()
    local set = {}
    local list = Shared.SV().gfWatch
    if type(list) == "table" then
        for i = 1, #list do set[list[i]] = true end
    end
    return set
end

function Shared.ByRole(a, b)
    local rankA = ROLE_RANK[a.role] or 3
    local rankB = ROLE_RANK[b.role] or 3
    if rankA ~= rankB then return rankA < rankB end
    return (a.index or 0) < (b.index or 0)
end

function Shared.RoleIcon(role, alliance)
    if role and role ~= LFG_ROLE_INVALID then
        local icon = ZO_GetGamepadRoleIcon(role)
        if icon then return icon, 1, 1, 1 end
    end
    alliance = alliance or GetUnitAlliance("player")
    local r, g, b = ME:AllianceColor(alliance)
    return ZO_GetAllianceSymbolIcon(alliance) or "", r, g, b
end

function Shared.ClassIcon(classId)
    local r, g, b = ME:ClassColor(classId)
    return ZO_GetGamepadClassIcon(classId) or "", r, g, b
end

function Shared.UltPercent(points, cost)
    if not cost or cost <= 0 then return 0 end
    return zo_min(points / cost, 1)
end

function Shared.ZoneAllowed()
    if not Shared.SV().gfPvpOnly then return true end
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

function Shared.VisualValue(tag, visual)
    local cached = visuals[tag] and visuals[tag][visual]
    if cached then return cached end
    local value = GetUnitAttributeVisualizerEffectInfo(tag, visual, STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH)
    return value or 0
end

--------------------------------------------------
-- Events
--------------------------------------------------
local function QueueRebuild()
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Rebuild")
    EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Rebuild", REBUILD_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Rebuild")
        visuals = {}
        Shared.dirty = {}
        GF:UpdateVisibility()
    end)
end

local function OnTagEvent(_, tag)
    if type(tag) == "string" then Shared.dirty[tag] = true end
end

local function OnMarkers()
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then Shared.dirty[tag] = true end
    end
end

local function OnOwnPower()
    Shared.dirty.player = true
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
    Shared.dirty[tag] = true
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
    local listen = Shared.SV().gfShow == true
    if listen == listening then return end
    listening = listen
    for i = 1, #STRUCTURE_EVENTS do
        local name = Shared.EVENT_NAME .. "Structure" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, STRUCTURE_EVENTS[i], QueueRebuild)
        else
            EVENT_MANAGER:UnregisterForEvent(name, STRUCTURE_EVENTS[i])
        end
    end
    for i = 1, #TAG_EVENTS do
        local name = Shared.EVENT_NAME .. "Tag" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, TAG_EVENTS[i], OnTagEvent)
        else
            EVENT_MANAGER:UnregisterForEvent(name, TAG_EVENTS[i])
        end
    end
    for i = 1, #VISUAL_EVENTS do
        local name = Shared.EVENT_NAME .. "Visual" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, VISUAL_EVENTS[i], OnVisual)
            EVENT_MANAGER:AddFilterForEvent(name, VISUAL_EVENTS[i], REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
        else
            EVENT_MANAGER:UnregisterForEvent(name, VISUAL_EVENTS[i])
        end
    end
    local markers = Shared.EVENT_NAME .. "Markers"
    if listen then
        EVENT_MANAGER:RegisterForEvent(markers, EVENT_TARGET_MARKER_UPDATE, OnMarkers)
    else
        EVENT_MANAGER:UnregisterForEvent(markers, EVENT_TARGET_MARKER_UPDATE)
    end
    local power = Shared.EVENT_NAME .. "Power"
    if listen then
        EVENT_MANAGER:RegisterForEvent(power, EVENT_POWER_UPDATE, OnTagEvent)
        EVENT_MANAGER:AddFilterForEvent(power, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG_PREFIX, "group",
            REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    else
        EVENT_MANAGER:UnregisterForEvent(power, EVENT_POWER_UPDATE)
    end
    for i = 1, #OWN_EVENTS do
        local name = Shared.EVENT_NAME .. "Slot" .. i
        if listen then
            EVENT_MANAGER:RegisterForEvent(name, OWN_EVENTS[i], OnOwnPower)
        else
            EVENT_MANAGER:UnregisterForEvent(name, OWN_EVENTS[i])
        end
    end
    for i = 1, #OWN_POWERS do
        local name = Shared.EVENT_NAME .. "Own" .. i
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
-- Lifecycle
--------------------------------------------------
function GF:Init()
    self:RegisterScenes()
    self:Refresh()
end

function GF:OnPlayerActivated()
    visuals = {}
    self:Refresh()
end

function GF:ResetSkipKeys()
    return Shared.scope:ResetSkipKeys()
end

function GF:OnReset()
    Shared.scope:ResetCharacter()
    self.preview = false
    self:Refresh()
end
