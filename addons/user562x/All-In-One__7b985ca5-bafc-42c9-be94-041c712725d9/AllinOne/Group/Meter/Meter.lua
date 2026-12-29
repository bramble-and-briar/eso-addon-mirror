local ME = AllinOne
local MT = {}
ME.Meter = MT
MT.featureName = "DPS / HPS Meter"
MT.share = {}
local Shared = MT.share

--------------------------------------------------
-- Config
--------------------------------------------------
Shared.EVENT_NAME  = ME.name .. "_Meter"
Shared.TICK_MS     = 500
Shared.MOVE_SPEED  = 500
Shared.SCALE_SPEED = 10
Shared.SIZE_MIN    = 14
Shared.SIZE_MAX    = 40
Shared.ROW_HEIGHT  = 1.7
Shared.ROW_WIDTH   = 15
Shared.ROW_GAP     = 0.3
Shared.ICON_SCALE  = 0.7
Shared.BOX_PAD     = 0.4
Shared.CHAT_TAG    = "Meter"
Shared.END_CHECK_MS = 150
Shared.END_RETRY_MS = 500
Shared.DEAD_HOLD_MS = 4000

Shared.DAMAGE_RESULTS = {
    [ACTION_RESULT_DAMAGE]            = true,
    [ACTION_RESULT_CRITICAL_DAMAGE]   = true,
    [ACTION_RESULT_DOT_TICK]          = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE]    = true,
    [ACTION_RESULT_DAMAGE_SHIELDED]   = true,
    [ACTION_RESULT_PRECISE_DAMAGE]    = true,
    [ACTION_RESULT_WRECKING_DAMAGE]   = true,
}

Shared.HEAL_RESULTS = {
    [ACTION_RESULT_HEAL]              = true,
    [ACTION_RESULT_CRITICAL_HEAL]     = true,
    [ACTION_RESULT_HOT_TICK]          = true,
    [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}

Shared.OWN_UNITS = {
    [COMBAT_UNIT_TYPE_PLAYER]           = true,
    [COMBAT_UNIT_TYPE_PLAYER_PET]       = true,
    [COMBAT_UNIT_TYPE_PLAYER_COMPANION] = true,
}

local RAINBOW = { "FF2222", "FF9900", "FFEE00", "33DD33", "00CCCC", "3399FF", "BB44EE" }

Shared.PREVIEW = { seconds = 83, dps = 45200, hps = 12100, raw = 18400, damage = 3751600, healing = 1004300, share = 28 }

Shared.PREVIEW_GROUP = {
    { name = "Group Member 1", dps = 61800, hps = 2100,  raw = 3000,  classId = 1,   role = LFG_ROLE_DPS  },
    { name = "Group Member 2", dps = 38400, hps = 900,   raw = 1500,  classId = 117, role = LFG_ROLE_DPS  },
    { name = "Group Member 3", dps = 9800,  hps = 1200,  raw = 2600,  classId = 4,   role = LFG_ROLE_TANK },
    { name = "Group Member 4", dps = 4200,  hps = 24600, raw = 39800, classId = 6,   role = LFG_ROLE_HEAL },
}

Shared.SECTIONS = { "dps", "hps" }
Shared.SECTION_COLORS = { dps = "meterDpsColor", hps = "meterHpsColor" }

Shared.SCOPED = {
    meterShow              = false,
    meterWhere             = "meter",
    meterSolo              = "auto",
    meterTimer             = true,
    meterHideAfter         = 10,
    meterSummary           = false,
    meterGroup             = false,
    meterShare             = true,
    meterHidePvP           = true,
    meterFont              = "EsoUI/Common/Fonts/FTN57.otf",
    meterSize              = 22,
    meterStretch           = 100,
    meterPosX              = 300,
    meterPosY              = 400,
    meterBackground        = true,
    meterBackgroundOpacity = 100,
    meterDpsColor          = { r = 0.20, g = 0.55, b = 0.25, a = 1 },
    meterHpsColor          = { r = 0.20, g = 0.55, b = 0.25, a = 1 },
}

Shared.ACCOUNT = {
    meterNameColor  = "default",
    meterNameCustom = { r = 1, g = 1, b = 1, a = 1 },
}

MT.defaults = {}
for key, value in pairs(Shared.SCOPED) do MT.defaults[key] = value end
for key, value in pairs(Shared.ACCOUNT) do MT.defaults[key] = value end
Shared.DEFAULTS = MT.defaults

Shared.scope = ME:NewScope("meterCharSettings")
Shared.scope:AddDefaults(Shared.SCOPED, "meter")

MT.whereChoices = {
    { name = "Meter",        value = "meter"  },
    { name = "Group Frames", value = "frames" },
}

MT.soloChoices = {
    { name = "Auto", value = "auto" },
    { name = "DPS",  value = "dps"  },
    { name = "HPS",  value = "hps"  },
    { name = "Both", value = "both" },
}

MT.nameChoices = {
    { name = "Default", value = "default" },
    { name = "Custom",  value = "custom"  },
    { name = "Rainbow", value = "rainbow" },
}

MT.preview = false
MT.moving  = false

Shared.ticking    = false
Shared.listening  = false
Shared.lingering  = false
Shared.numbersOn  = false

Shared.fight = { active = false, hit = false, start = nil, last = nil, damage = 0, healing = 0, raw = 0, group = 0, enemies = {}, pending = {} }
Shared.snapshot = nil
Shared.lingerUntil = 0
Shared.endToken = 0

--------------------------------------------------
-- Helpers
--------------------------------------------------
function Shared.SV()
    return Shared.scope:Settings()
end

function Shared.AccountSV()
    return ME.savedVariables or Shared.ACCOUNT
end

function Shared.Now()
    return GetGameTimeMilliseconds()
end

function Shared.TextFont(size)
    return string.format("%s|%d|soft-shadow-thick", Shared.SV().meterFont, size)
end

function Shared.SampleFont()
    return string.format("%s|40|soft-shadow-thick", Shared.SV().meterFont)
end

function Shared.ColorOf(c, fallback)
    if type(c) ~= "table" then c = fallback end
    return c.r or 1, c.g or 1, c.b or 1
end

local function Hex(r, g, b)
    return ZO_ColorDef:New(r, g, b):ToHex()
end

function Shared.Short(value)
    value = zo_floor((value or 0) + 0.5)
    if value >= 1000000 then return string.format("%.2fM", value / 1000000) end
    if value >= 1000 then return string.format("%.1fK", value / 1000) end
    return tostring(value)
end

function Shared.Clock(seconds)
    seconds = zo_max(0, zo_floor(seconds or 0))
    return string.format("%d:%02d", zo_floor(seconds / 60), seconds % 60)
end

local function Rainbow(text)
    local out = {}
    local idx = 1
    for ch in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
        if ch == " " then
            out[#out + 1] = ch
        else
            out[#out + 1] = "|c" .. RAINBOW[((idx - 1) % #RAINBOW) + 1] .. ch .. "|r"
            idx = idx + 1
        end
    end
    return table.concat(out)
end

local ownName = { }

function MT:NameText(name)
    local sv = Shared.AccountSV()
    local mode = sv.meterNameColor
    if mode ~= "rainbow" and mode ~= "custom" then return name end
    local r, g, b = Shared.ColorOf(sv.meterNameCustom, Shared.ACCOUNT.meterNameCustom)
    local c = ownName
    if c.name == name and c.mode == mode and c.r == r and c.g == g and c.b == b then return c.text end
    c.name, c.mode, c.r, c.g, c.b = name, mode, r, g, b
    if mode == "rainbow" then
        c.text = Rainbow(name)
    else
        c.text = "|c" .. Hex(r, g, b) .. name .. "|r"
    end
    return c.text
end

function Shared.PlayerName()
    local name = ZO_GetPrimaryPlayerNameFromUnitTag("player")
    if type(name) ~= "string" or name == "" then name = GetUnitName("player") end
    return name
end

local function ClassIcon(classId)
    classId = classId or GetUnitClassId("player")
    local r, g, b = ME:ClassColor(classId)
    return ZO_GetGamepadClassIcon(classId) or "", r, g, b
end

local function FightSeconds()
    if not Shared.fight.start then return 0 end
    local finish = Shared.fight.last
    if not finish or finish <= Shared.fight.start then finish = Shared.Now() end
    return zo_max(1, (finish - Shared.fight.start) / 1000)
end

local live = {}
local EMPTY_INFO = { seconds = 0, length = 0, dps = 0, hps = 0, raw = 0, damage = 0, healing = 0 }

function Shared.LiveInfo(final)
    local seconds = FightSeconds()
    local clock = seconds
    if not final then clock = (Shared.Now() - Shared.fight.start) / 1000 end
    local info = final and {} or live
    info.seconds = clock
    info.length  = seconds
    info.dps     = Shared.fight.damage / seconds
    info.hps     = Shared.fight.healing / seconds
    info.raw     = Shared.fight.raw / seconds
    info.damage  = Shared.fight.damage
    info.healing = Shared.fight.healing
    local total = Shared.fight.damage + Shared.fight.group
    info.total   = (Shared.fight.group > 0 and total > 0) and total or nil
    info.share   = info.total and (Shared.fight.damage / total * 100) or nil
    return info
end

function Shared.CurrentInfo()
    if Shared.fight.active and Shared.fight.hit then return Shared.LiveInfo(false) end
    if Shared.fight.active and not Shared.lingering then return EMPTY_INFO end
    if Shared.snapshot then return Shared.snapshot end
    return EMPTY_INFO
end

function Shared.RoleIcon(role, classId)
    if role and role ~= LFG_ROLE_INVALID then
        local icon = ZO_GetGamepadRoleIcon(role)
        if icon and icon ~= "" then return icon, 1, 1, 1 end
    end
    return ClassIcon(classId)
end

function Shared.IsHealing(entry)
    return (entry.raw or 0) > (entry.dps or 0)
end

function Shared.OwnRole()
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and AreUnitsEqual(tag, "player") then return GetGroupMemberSelectedRole(tag) end
        end
    end
    return GetSelectedLFGRole()
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function MT:Init()
    self:RegisterScenes()
    self:Refresh()
end

function MT:OnPlayerActivated()
    self:CheckPlace()
    self:Refresh()
    self:UpdateGroupListening()
end

function MT:ResetSkipKeys()
    return Shared.scope:ResetSkipKeys()
end

function MT:OnReset()
    Shared.scope:ResetCharacter()
    self.preview = false
    self:Refresh()
end
