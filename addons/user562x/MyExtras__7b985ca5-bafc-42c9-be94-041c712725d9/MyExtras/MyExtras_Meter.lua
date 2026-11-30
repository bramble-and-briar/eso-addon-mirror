local ME = MyExtras
local MT = {}
ME.Meter = MT

--------------------------------------------------
-- Config
--------------------------------------------------
local EVENT_NAME  = ME.name .. "_Meter"
local TICK_MS     = 500
local MOVE_SPEED  = 500
local SCALE_SPEED = 10
local SIZE_MIN    = 14
local SIZE_MAX    = 40
local ROW_HEIGHT  = 1.7
local ROW_WIDTH   = 15
local ROW_GAP     = 0.3
local ICON_SCALE  = 0.7
local BOX_PAD     = 0.4
local CHAT_TAG    = "Meter"
local END_CHECK_MS = 150
local END_RETRY_MS = 500
local DEAD_HOLD_MS = 4000

local DAMAGE_RESULTS = {
    [ACTION_RESULT_DAMAGE]            = true,
    [ACTION_RESULT_CRITICAL_DAMAGE]   = true,
    [ACTION_RESULT_DOT_TICK]          = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE]    = true,
    [ACTION_RESULT_DAMAGE_SHIELDED]   = true,
    [ACTION_RESULT_PRECISE_DAMAGE]    = true,
    [ACTION_RESULT_WRECKING_DAMAGE]   = true,
}

local HEAL_RESULTS = {
    [ACTION_RESULT_HEAL]              = true,
    [ACTION_RESULT_CRITICAL_HEAL]     = true,
    [ACTION_RESULT_HOT_TICK]          = true,
    [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}

local OWN_UNITS = {
    [COMBAT_UNIT_TYPE_PLAYER]           = true,
    [COMBAT_UNIT_TYPE_PLAYER_PET]       = true,
    [COMBAT_UNIT_TYPE_PLAYER_COMPANION] = true,
}

local RAINBOW = { "FF2222", "FF9900", "FFEE00", "33DD33", "00CCCC", "3399FF", "BB44EE" }

local PREVIEW = { seconds = 83, dps = 45200, hps = 12100, raw = 18400, damage = 3751600, healing = 1004300 }

local PREVIEW_GROUP = {
    { name = "Group Member 1", dps = 61800, hps = 2100,  raw = 3000,  classId = 1,   role = LFG_ROLE_DPS  },
    { name = "Group Member 2", dps = 38400, hps = 900,   raw = 1500,  classId = 117, role = LFG_ROLE_DPS  },
    { name = "Group Member 3", dps = 9800,  hps = 1200,  raw = 2600,  classId = 4,   role = LFG_ROLE_TANK },
    { name = "Group Member 4", dps = 4200,  hps = 24600, raw = 39800, classId = 6,   role = LFG_ROLE_HEAL },
}

local SECTIONS = { "dps", "hps" }
local SECTION_UNITS = { dps = "DPS", hps = "HPS" }
local SECTION_COLORS = { dps = "meterDpsColor", hps = "meterHpsColor" }

local SCOPED = {
    meterShow              = false,
    meterSolo              = "auto",
    meterTimer             = true,
    meterHideAfter         = 10,
    meterSummary           = false,
    meterGroup             = false,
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

local ACCOUNT = {
    meterNameColor  = "default",
    meterNameCustom = { r = 1, g = 1, b = 1, a = 1 },
}

MT.defaults = {}
for key, value in pairs(SCOPED) do MT.defaults[key] = value end
for key, value in pairs(ACCOUNT) do MT.defaults[key] = value end
local DEFAULTS = MT.defaults

local scope = ME:NewScope("meterCharSettings")
scope:AddDefaults(SCOPED, "meter")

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

local ticking    = false
local listening  = false
local lingering  = false

local fight = { active = false, hit = false, start = nil, last = nil, damage = 0, healing = 0, raw = 0 }
local snapshot = nil
local lingerUntil = 0
local endToken = 0

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return scope:Settings()
end

local function AccountSV()
    return ME.savedVariables or ACCOUNT
end

local function Now()
    return GetGameTimeMilliseconds()
end

local function TextFont(size)
    return string.format("%s|%d|soft-shadow-thick", SV().meterFont, size)
end

local function SampleFont()
    return string.format("%s|40|soft-shadow-thick", SV().meterFont)
end

local function ColorOf(c, fallback)
    if type(c) ~= "table" then c = fallback end
    return c.r or 1, c.g or 1, c.b or 1
end

local function Hex(r, g, b)
    return ZO_ColorDef:New(r, g, b):ToHex()
end

local function Short(value)
    value = zo_floor((value or 0) + 0.5)
    if value >= 1000000 then return string.format("%.2fM", value / 1000000) end
    if value >= 1000 then return string.format("%.1fK", value / 1000) end
    return tostring(value)
end

local function Clock(seconds)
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
    local sv = AccountSV()
    local mode = sv.meterNameColor
    if mode ~= "rainbow" and mode ~= "custom" then return name end
    local r, g, b = ColorOf(sv.meterNameCustom, ACCOUNT.meterNameCustom)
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

local function PlayerName()
    local name = ZO_GetPrimaryPlayerNameFromUnitTag("player")
    if type(name) ~= "string" or name == "" then name = GetUnitName("player") end
    return name
end

local function ClassIcon(classId)
    return ZO_GetGamepadClassIcon(classId or GetUnitClassId("player")) or ""
end

local function FightSeconds()
    if not fight.start then return 0 end
    local finish = fight.last
    if not finish or finish <= fight.start then finish = Now() end
    return zo_max(1, (finish - fight.start) / 1000)
end

local live = {}
local EMPTY_INFO = { seconds = 0, dps = 0, hps = 0, raw = 0, damage = 0, healing = 0 }

local function LiveInfo(final)
    local seconds = FightSeconds()
    local clock = seconds
    if not final then clock = (Now() - fight.start) / 1000 end
    local info = final and {} or live
    info.seconds = clock
    info.dps     = fight.damage / seconds
    info.hps     = fight.healing / seconds
    info.raw     = fight.raw / seconds
    info.damage  = fight.damage
    info.healing = fight.healing
    return info
end

local function CurrentInfo()
    if fight.active and fight.hit then return LiveInfo(false) end
    if snapshot then return snapshot end
    return EMPTY_INFO
end

local function RoleIcon(role, classId)
    if role and role ~= LFG_ROLE_INVALID then
        local icon = ZO_GetGamepadRoleIcon(role)
        if icon and icon ~= "" then return icon end
    end
    return ClassIcon(classId)
end

local function IsHealing(entry)
    return (entry.raw or 0) > (entry.dps or 0)
end

local function OwnRole()
    if IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and AreUnitsEqual(tag, "player") then return GetGroupMemberSelectedRole(tag) end
        end
    end
    return GetSelectedLFGRole()
end

--------------------------------------------------
-- Panel
--------------------------------------------------
local function CreateRow(name, parent)
    local row = {}
    row.control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)

    row.bg = ME:CreateRoundBox(name .. "Bg", row.control, 0)
    row.bg.control:SetAnchorFill(row.control)
    row.bg:SetFillColor(0, 0, 0, 0.55)
    for i = 1, #row.bg.edge do row.bg.edge[i]:SetDrawLevel(3) end

    row.bar = ME:CreateRoundBox(name .. "Bar", row.control, 1)
    row.bar:SetEdgeColor(0, 0, 0, 0)

    row.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row.control, CT_TEXTURE)
    row.icon:SetDrawLevel(5)

    row.name = WINDOW_MANAGER:CreateControl(name .. "Name", row.control, CT_LABEL)
    row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.name:SetColor(1, 1, 1, 1)
    row.name:SetDrawLevel(5)

    row.value = WINDOW_MANAGER:CreateControl(name .. "Value", row.control, CT_LABEL)
    row.value:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    row.value:SetColor(1, 1, 1, 1)
    row.value:SetDrawLevel(5)
    return row
end

function MT:CreatePanel()
    local panel = WINDOW_MANAGER:CreateTopLevelWindow("MyExtras_MeterPanel")
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetDrawTier(DT_LOW)
    panel:SetMouseEnabled(false)
    panel:SetDimensions(10, 10)
    panel:SetHidden(true)
    self.panel = panel

    local box = ME:CreateRoundBox("MyExtras_MeterBox", panel, 0)
    box:SetHidden(true)
    self.box = box

    local header = WINDOW_MANAGER:CreateControl("MyExtras_MeterHeader", panel, CT_LABEL)
    header:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    header:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    header:SetColor(1, 1, 1, 1)
    header:SetDrawLevel(5)
    self.header = header

    local total = WINDOW_MANAGER:CreateControl("MyExtras_MeterTotal", panel, CT_LABEL)
    total:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    total:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    total:SetColor(1, 1, 1, 1)
    total:SetDrawLevel(5)
    self.total = total

    local divider = WINDOW_MANAGER:CreateControl("MyExtras_MeterDivider", panel, CT_BACKDROP)
    divider:SetEdgeTexture("", 1, 1, 1, 0)
    divider:SetEdgeColor(0, 0, 0, 0)
    divider:SetCenterColor(0.55, 0.55, 0.55, 0.8)
    divider:SetDrawLevel(5)
    divider:SetHidden(true)
    self.divider = divider

    self.rows = { dps = {}, hps = {} }
    self.counts = { dps = -1, hps = -1 }
end

function MT:GetRow(key, index)
    local list = self.rows[key]
    if not list[index] then
        list[index] = CreateRow("MyExtras_Meter" .. key .. index, self.panel)
    end
    return list[index]
end

local function LayoutRow(row, width, height, size)
    local corner = zo_floor(height / 2)
    row.control:SetDimensions(width, height)
    row.bg:SetCorner(corner)
    row.bar:SetCorner(corner)
    row.height = height
    row.width = width

    local iconSize = zo_floor(height * ICON_SCALE)
    local inset = zo_floor(height * 0.35)
    row.icon:SetDimensions(iconSize, iconSize)
    row.icon:ClearAnchors()
    row.icon:SetAnchor(LEFT, row.control, LEFT, inset, 0)

    row.value:SetFont(TextFont(size))
    row.value:ClearAnchors()
    row.value:SetAnchor(RIGHT, row.control, RIGHT, -inset - zo_floor(corner / 3), 0)

    row.name:SetFont(TextFont(size))
    row.name:ClearAnchors()
    row.name:SetAnchor(LEFT, row.icon, RIGHT, zo_floor(size * 0.35), 0)
    row.name:SetAnchor(RIGHT, row.value, LEFT, -zo_floor(size * 0.5), 0, ANCHOR_CONSTRAINS_X)
end

function MT:Layout(counts)
    if not self.panel then return end
    counts = counts or self.counts
    local sv = SV()
    local size = sv.meterSize or DEFAULTS.meterSize
    local width = zo_floor(size * ROW_WIDTH)
    local height = zo_floor(size * ROW_HEIGHT)
    local gap = zo_max(2, zo_floor(size * ROW_GAP))

    local y = 0
    local inset = zo_floor(height * 0.35)
    self.header:SetFont(TextFont(zo_floor(size * 0.9)))
    self.header:ClearAnchors()
    self.header:SetHidden(not sv.meterTimer)
    self.total:SetFont(TextFont(zo_floor(size * 0.9)))
    self.total:ClearAnchors()
    self.total:SetHidden(not sv.meterTimer)
    if sv.meterTimer then
        self.header:SetAnchor(TOPRIGHT, self.panel, TOPRIGHT, -inset, 0)
        self.total:SetAnchor(TOPLEFT, self.panel, TOPLEFT, inset, 0)
        y = zo_floor(size * 1.3)
    end

    local shown = 0
    self.divider:SetHidden(true)
    for s = 1, #SECTIONS do
        local key = SECTIONS[s]
        local count = zo_max(counts[key] or 0, 0)
        local list = self.rows[key]
        if count > 0 and shown > 0 then
            local line = zo_max(2, zo_floor(size * 0.12))
            self.divider:ClearAnchors()
            self.divider:SetAnchor(TOPLEFT, self.panel, TOPLEFT, zo_floor(height * 0.35), y + gap)
            self.divider:SetDimensions(width - zo_floor(height * 0.7), line)
            self.divider:SetHidden(false)
            y = y + gap * 3 + line
        end
        for i = 1, zo_max(count, #list) do
            local row = (i <= count) and self:GetRow(key, i) or list[i]
            row.control:SetHidden(i > count)
            if i <= count then
                LayoutRow(row, width, height, size)
                row.control:ClearAnchors()
                row.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, 0, y)
                y = y + height + gap
                shown = shown + 1
            end
        end
    end
    if shown > 0 then y = y - gap end
    self.panel:SetDimensions(width, zo_max(y, 1))
    self.layoutSize = size
    self:ApplyBox()
end

function MT:ApplyBox()
    if not self.box then return end
    local sv = SV()
    local show = sv.meterBackground == true
    self.box:SetHidden(not show)
    if not show then return end
    local size = sv.meterSize or DEFAULTS.meterSize
    local pad = zo_max(4, zo_floor(size * BOX_PAD))
    local opacity = tonumber(sv.meterBackgroundOpacity) or DEFAULTS.meterBackgroundOpacity
    self.box:SetFillColor(0, 0, 0, opacity / 100)
    self.box:SetCorner(zo_max(6, zo_floor(size * ROW_HEIGHT / 2) + pad))
    self.box.control:ClearAnchors()
    self.box.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, -pad, -pad)
    self.box.control:SetAnchor(BOTTOMRIGHT, self.panel, BOTTOMRIGHT, pad, pad)
end

function MT:ApplyPosition()
    if not self.panel then return end
    local sv = SV()
    self.panel:ClearAnchors()
    self.panel:SetAnchor(CENTER, GuiRoot, TOPLEFT, sv.meterPosX, sv.meterPosY)
    ME:ApplyStretch(self.panel, sv.meterStretch)
end

local function FillRow(row, value, top, text, color)
    local r, g, b = ColorOf(color, SCOPED.meterDpsColor)
    row.bar:SetFillColor(r, g, b, 0.9)
    local pct = 0
    if top > 0 then pct = zo_clamp(value / top, 0, 1) end
    local width = zo_floor((row.width or 0) * pct)
    local minimum = (row.height or 0)
    row.bar:SetHidden(pct <= 0)
    row.bar.control:ClearAnchors()
    row.bar.control:SetAnchor(TOPLEFT, row.control, TOPLEFT, 0, 0)
    row.bar.control:SetDimensions(zo_max(width, minimum), row.height or 0)
    row.value:SetText(text)
end

local SORT_KEYS = { dps = "dps", hps = "raw" }

local function ValueText(key, entry)
    if key == "hps" then
        return Short(entry.hps or 0) .. " / " .. Short(entry.raw or 0) .. " HPS"
    end
    return Short(entry.dps or 0) .. " DPS"
end

function MT:Stats()
    local info = CurrentInfo()
    return info.dps, info.hps, info.raw
end

function MT:ShowsGroup()
    return SV().meterGroup == true and ME.GroupShare ~= nil
end

local ownEntry = { own = true }
local entryPool = {}
local result = { dps = {}, hps = {} }
local members = {}

local function ByDps(a, b) return (a.dps or 0) > (b.dps or 0) end
local function ByRaw(a, b) return (a.raw or 0) > (b.raw or 0) end
local SORTERS = { dps = ByDps, hps = ByRaw }

local function PoolEntry(i)
    local entry = entryPool[i]
    if not entry then
        entry = {}
        entryPool[i] = entry
    end
    return entry
end

local function ClearList(list)
    for i = #list, 1, -1 do list[i] = nil end
end

function MT:Entries(info)
    local own = ownEntry
    own.name = self:NameText(PlayerName())
    own.icon = RoleIcon(OwnRole(), GetUnitClassId("player"))
    own.dps, own.hps, own.raw = info.dps, info.hps, info.raw
    ClearList(members)
    members[1] = own
    local group = false
    if self:ShowsGroup() then
        if self.preview or self.moving then
            group = true
            for i = 1, #PREVIEW_GROUP do
                local p = PREVIEW_GROUP[i]
                local entry = PoolEntry(i)
                entry.name, entry.icon = p.name, RoleIcon(p.role, p.classId)
                entry.dps, entry.hps, entry.raw = p.dps, p.hps, p.raw
                members[#members + 1] = entry
            end
        elseif IsUnitGrouped("player") then
            group = true
            local used = 0
            for i = 1, GetGroupSize() do
                local tag = GetGroupUnitTagByIndex(i)
                if tag and not AreUnitsEqual(tag, "player") then
                    local data = ME.GroupShare:Get(tag)
                    if data and ((data.dps or 0) > 0 or (data.raw or 0) > 0) then
                        local name = ZO_GetPrimaryPlayerNameFromUnitTag(tag) or GetUnitName(tag)
                        used = used + 1
                        local entry = PoolEntry(used)
                        entry.name = ME.GroupShare.ColorName(name, data.nameMode, data.r, data.g, data.b)
                        entry.icon = RoleIcon(GetGroupMemberSelectedRole(tag), GetUnitClassId(tag))
                        entry.dps, entry.hps, entry.raw = data.dps, data.hps, data.raw
                        members[#members + 1] = entry
                    end
                end
            end
        end
    end

    ClearList(result.dps)
    ClearList(result.hps)
    if group then
        for i = 1, #members do
            local entry = members[i]
            local key = IsHealing(entry) and "hps" or "dps"
            result[key][#result[key] + 1] = entry
        end
    else
        local mode = SV().meterSolo or SCOPED.meterSolo
        if mode == "auto" then mode = IsHealing(own) and "hps" or "dps" end
        if mode == "dps" or mode == "both" then result.dps[1] = own end
        if mode == "hps" or mode == "both" then result.hps[1] = own end
    end
    for s = 1, #SECTIONS do
        local key = SECTIONS[s]
        table.sort(result[key], SORTERS[key])
    end
    return result
end

function MT:Render()
    if not self.panel then return end
    local sv = SV()
    local info
    if self.preview or self.moving then
        info = PREVIEW
    else
        info = CurrentInfo()
    end

    self.header:SetText(Clock(info.seconds))

    local entries = self:Entries(info)
    if #entries.dps == 0 and #entries.hps > 0 then
        self.total:SetText(Short(info.healing or 0) .. " healing")
    else
        self.total:SetText(Short(info.damage or 0) .. " damage")
    end
    local size = sv.meterSize or DEFAULTS.meterSize
    if #entries.dps ~= self.counts.dps or #entries.hps ~= self.counts.hps or size ~= self.layoutSize then
        self.counts.dps, self.counts.hps = #entries.dps, #entries.hps
        self:Layout(self.counts)
    end

    for s = 1, #SECTIONS do
        local key = SECTIONS[s]
        do
            local section = entries[key]
            local sortKey = SORT_KEYS[key]
            local top = section[1] and section[1][sortKey] or 0
            for i = 1, #section do
                local entry = section[i]
                local row = self:GetRow(key, i)
                row.icon:SetTexture(entry.icon or "")
                row.icon:SetHidden((entry.icon or "") == "")
                row.name:SetText(entry.name)
                FillRow(row, entry[sortKey] or 0, top, ValueText(key, entry), sv[SECTION_COLORS[key]])
            end
        end
    end
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
function MT:ShouldShow()
    if self.preview or self.moving then return true end
    local sv = SV()
    if not sv.meterShow then return false end
    if not (LibUser562:IsHudShowing() or ME.placing == true) then return false end
    return (fight.active and fight.hit) or lingering
end

function MT:UpdateVisibility()
    if not self.panel then return end
    local show = self:ShouldShow()
    if show then self:Render() end
    self.panel:SetHidden(not show)
    self:UpdateTicking()
end

function MT:UpdateTicking()
    local tick = not self.panel:IsHidden() and fight.active and fight.hit and not (self.preview or self.moving)
    if tick == ticking then return end
    ticking = tick
    if tick then
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Tick", TICK_MS, function() MT:Render() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Tick")
    end
end

function MT:StopLinger()
    lingering = false
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Linger")
end

function MT:LingerFor(ms)
    self:StopLinger()
    if ms <= 0 then return end
    lingering = true
    lingerUntil = Now() + ms
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Linger", ms, function()
        MT:StopLinger()
        MT:UpdateVisibility()
    end)
end

function MT:StartLinger()
    local seconds = tonumber(SV().meterHideAfter) or DEFAULTS.meterHideAfter
    self:LingerFor(seconds * 1000)
end

--------------------------------------------------
-- Fights
--------------------------------------------------
function MT:StartFight()
    endToken = endToken + 1
    fight.active  = true
    fight.hit     = false
    fight.start   = Now()
    fight.last    = nil
    fight.damage  = 0
    fight.healing = 0
    fight.raw     = 0
    self:UpdateVisibility()
end

function MT:Summary(info)
    local parts = {}
    if fight.damage > 0 then
        parts[#parts + 1] = Short(info.dps) .. " DPS (" .. Short(fight.damage) .. " damage)"
    end
    if fight.raw > 0 then
        parts[#parts + 1] = Short(info.hps) .. " HPS (" .. Short(info.raw) .. " raw)"
    end
    if #parts == 0 then return end
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. Clock(info.seconds) .. " fight. " .. table.concat(parts, ", ") .. ".")
end

function MT:EndFight()
    if not fight.active then return end
    endToken = endToken + 1
    fight.active = false
    if fight.hit then
        snapshot = LiveInfo(true)
        if SV().meterSummary then self:Summary(snapshot) end
        self:StartLinger()
    elseif lingering then
        self:LingerFor(lingerUntil - Now())
    end
    self:Render()
    self:UpdateVisibility()
end

local function BossInProgress()
    local total, max = 0, 0
    for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
        local tag = "boss" .. i
        if DoesUnitExist(tag) and not IsUnitDead(tag) then
            local current, maximum = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
            total = total + (current or 0)
            max = max + (maximum or 0)
        end
    end
    return total > 0 and total < max
end

local function GroupStillFighting()
    if not IsUnitGrouped("player") then return false end
    if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") and IsUnitOnline(tag) and IsUnitInCombat(tag) then
            return true
        end
    end
    return false
end

local function ShouldEnd()
    if IsUnitInCombat("player") then return false end
    if GroupStillFighting() then return false end
    if IsUnitDeadOrReincarnating("player") and fight.last and Now() - fight.last < DEAD_HOLD_MS then return false end
    if BossInProgress() then return false end
    return true
end

function MT:WaitAndMaybeEnd()
    endToken = endToken + 1
    local token = endToken
    local function Check()
        if token ~= endToken or not fight.active then return end
        if ShouldEnd() then
            MT:EndFight()
        elseif not IsUnitInCombat("player") then
            zo_callLater(Check, END_RETRY_MS)
        end
    end
    zo_callLater(Check, END_CHECK_MS)
end

local function OnCombatEvent(_, result, isError, _, _, _, _, sourceType, _, targetType, hitValue, _, _, _, _, _, _, overflow)
    hitValue = hitValue or 0
    overflow = overflow or 0
    if isError or hitValue + overflow <= 0 then return end
    if not OWN_UNITS[sourceType] then return end
    local damage = DAMAGE_RESULTS[result]
    local heal = HEAL_RESULTS[result]
    if not (damage or heal) then return end
    if damage and OWN_UNITS[targetType] then return end
    if not fight.active then
        if not IsUnitInCombat("player") then return end
        MT:StartFight()
    end
    fight.last = Now()
    if damage then
        fight.damage = fight.damage + hitValue
    else
        fight.healing = fight.healing + hitValue
        fight.raw = fight.raw + hitValue + overflow
    end
    if not fight.hit then
        fight.hit = true
        MT:StopLinger()
        MT:Render()
        MT:UpdateVisibility()
    end
end

local function OnCombatState(_, inCombat)
    if inCombat then
        if fight.active then
            endToken = endToken + 1
        else
            MT:StartFight()
        end
    else
        MT:WaitAndMaybeEnd()
    end
end

function MT:UpdateListening()
    local listen = SV().meterShow == true
    if listen == listening then return end
    listening = listen
    local units = { player = COMBAT_UNIT_TYPE_PLAYER, pet = COMBAT_UNIT_TYPE_PLAYER_PET, companion = COMBAT_UNIT_TYPE_PLAYER_COMPANION }
    if listen then
        for key, unitType in pairs(units) do
            local name = EVENT_NAME .. "Combat" .. key
            EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnCombatEvent)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, unitType,
                REGISTER_FILTER_IS_ERROR, false)
        end
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "State", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
        if IsUnitInCombat("player") and not fight.active then self:StartFight() end
    else
        for key in pairs(units) do
            EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Combat" .. key, EVENT_COMBAT_EVENT)
        end
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "State", EVENT_PLAYER_COMBAT_STATE)
        fight.active = false
        self:StopLinger()
    end
end

--------------------------------------------------
-- Preview
--------------------------------------------------
function MT:OnPlacing()
    self:UpdateVisibility()
end

function MT:SetPreview(value)
    self.preview = value == true
    self:Render()
    self:UpdateVisibility()
end

function MT:RegisterScenes()
    LibUser562:WatchHud(function() MT:UpdateVisibility() end)
end

function MT:Refresh()
    self:UpdateListening()
    self:ApplyPosition()
    self:Layout()
    self:Render()
    self:UpdateVisibility()
end

--------------------------------------------------
-- Move
--------------------------------------------------
function MT:StartMove()
    if self.moving then return end
    self.movePreview = self.preview
    self.moving = true
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        moveSpeed   = MOVE_SPEED,
        scaleSpeed  = SCALE_SPEED,
        sizeMin     = SIZE_MIN,
        sizeMax     = SIZE_MAX,
        defaults    = {
            x    = DEFAULTS.meterPosX,
            y    = DEFAULTS.meterPosY,
            size = DEFAULTS.meterSize,
        },
        getPosition = function() return SV().meterPosX, SV().meterPosY end,
        setPosition = function(x, y)
            local sv = SV()
            sv.meterPosX, sv.meterPosY = x, y
            MT:ApplyPosition()
        end,
        getSize    = function() return SV().meterSize end,
        setSize    = function(size)
            SV().meterSize = size
            MT:Layout()
            MT:Render()
        end,
        getStretch = function() return SV().meterStretch or 100 end,
        setStretch = function(percent)
            SV().meterStretch = percent
            ME:ApplyStretch(MT.panel, percent)
        end,
        onShow = function()
            ME:SetPlacing(true)
            MT:Render()
            MT:UpdateVisibility()
        end,
        onHide = function()
            MT.moving = false
            ME:SetPlacing(false)
            if MT.movePreview then
                MT.movePreview = false
                MT:SetPreview(true)
            else
                MT:Render()
                MT:UpdateVisibility()
            end
        end,
    })
    if not started then self.moving = false end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function MT:GetPreviewControls()
    if self.panel then return { self.panel } end
    return {}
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
            MT:Render()
        end,
    }
end

function MT:GetOptions()
    local function IsOff() return not SV().meterShow end

    local function Sample()
        return MT:NameText(PlayerName()) .. "   " .. Short(PREVIEW.dps) .. " DPS", SampleFont(), 1, 1, 1
    end

    return {
        {
            type    = "submenu",
            name    = "DPS / HPS Meter",
            tooltip = function()
                return "Shows your damage and healing per second during a fight.\n\n" .. ME:SavedTip(scope, "meter")
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = SCOPED.meterShow,
                    tooltip = "Shows your DPS and HPS on screen when combat starts. Counts your damage and healing, including your pets and companion.",
                    getFunc = function() return SV().meterShow end,
                    setFunc = function(val)
                        SV().meterShow = val
                        MT:Refresh()
                    end,
                },
                ME:CharacterOption(scope, "meter", function() MT:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Preview",
                    tooltip = "Shows the meter here with sample numbers so you can see your changes. "
                           .. "Stays on until you turn it off or leave the settings.",
                    getFunc = function() return MT.preview end,
                    setFunc = function(val) MT:SetPreview(val) end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = "Move it with the left stick. Right stick up and down scales it, left and right stretches it wider or narrower.",
                    func       = function() MT:StartMove() end,
                },
                {
                    type     = "dropdown",
                    name     = "Solo Shows",
                    tooltip  = "What the meter shows for you when you're solo or Show Group is off. Default is Auto.",
                    details  = "Auto: your DPS, or your HPS when your raw healing is higher than your damage.\n"
                            .. "DPS: always your DPS.\n"
                            .. "HPS: always your HPS.\n"
                            .. "Both: your DPS and HPS.\n\n"
                            .. "HPS shows as effective / raw. Effective leaves out overhealing, raw includes it.",
                    choices  = self.soloChoices,
                    default  = SCOPED.meterSolo,
                    disabled = IsOff,
                    getFunc  = function() return SV().meterSolo end,
                    setFunc  = function(val)
                        SV().meterSolo = val
                        MT:Render()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Show Fight Info",
                    preset   = "YES_NO",
                    default  = SCOPED.meterTimer,
                    tooltip  = "Shows your total damage and how long the fight has lasted above the meter.",
                    details  = "When only your HPS shows, it shows your total healing instead. Healing totals leave out overhealing.",
                    disabled = IsOff,
                    getFunc  = function() return SV().meterTimer end,
                    setFunc  = function(val)
                        SV().meterTimer = val
                        MT:Layout()
                        MT:Render()
                    end,
                },
                {
                    type     = "slider",
                    name     = "Hide After Combat",
                    min      = 0, max = 60, step = 1,
                    default  = SCOPED.meterHideAfter,
                    tooltip  = "How many seconds the meter stays on screen after combat ends, so you can read your numbers. "
                            .. "0 hides it right away. Default is " .. SCOPED.meterHideAfter .. ".",
                    disabled = IsOff,
                    getFunc  = function() return SV().meterHideAfter end,
                    setFunc  = function(val) SV().meterHideAfter = val end,
                },
                {
                    type     = "toggle",
                    name     = "Show Group",
                    preset   = "YES_NO",
                    default  = SCOPED.meterGroup,
                    tooltip  = "Also shows group members who use MyExtras, ranked by DPS and HPS. Needs Group Sharing on for you and them.",
                    details  = "Each fight, anyone whose raw healing is higher than their damage shows under HPS. Everyone else shows under DPS. "
                            .. "The icon shows the role they picked.",
                    disabled = IsOff,
                    getFunc  = function() return SV().meterGroup end,
                    setFunc  = function(val)
                        SV().meterGroup = val
                        MT:Render()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Fight Summary",
                    preset   = "YES_NO",
                    default  = SCOPED.meterSummary,
                    tooltip  = "Posts your fight time, DPS and HPS in chat when combat ends. Only you can see it.",
                    disabled = IsOff,
                    getFunc  = function() return SV().meterSummary end,
                    setFunc  = function(val) SV().meterSummary = val end,
                },
                {
                    type    = "submenu",
                    name    = "Appearance",
                    tooltip = "Font, name color, bar colors and background for the meter.",
                    options = {
                        {
                            type    = "dropdown",
                            name    = "Font",
                            tooltip = "Some fonts look bigger or smaller than others. Default is Gamepad Medium.",
                            choices = ME.FONT_CHOICES,
                            default = SCOPED.meterFont,
                            sample  = Sample,
                            getFunc = function() return SV().meterFont end,
                            setFunc = function(val)
                                SV().meterFont = val
                                MT:Layout()
                                MT:Render()
                            end,
                        },
                        {
                            type    = "dropdown",
                            name    = "Name Color",
                            tooltip = "The color of your name on the meter.",
                            details = function()
                                return "Default: white.\n"
                                    .. "Custom: the color you pick in Custom Name Color.\n"
                                    .. ME.RainbowText("Rainbow") .. ": every letter a different color.\n\n"
                                    .. ME.SAVED_ACCOUNT_TIP
                            end,
                            choices = self.nameChoices,
                            default = ACCOUNT.meterNameColor,
                            sample  = Sample,
                            getFunc = function() return AccountSV().meterNameColor end,
                            setFunc = function(val)
                                AccountSV().meterNameColor = val
                                MT:Render()
                            end,
                        },
                        {
                            type     = "colorpicker",
                            name     = ME.RainbowText("Custom Name Color"),
                            default  = ACCOUNT.meterNameCustom,
                            tooltip  = "Your name's color when Name Color is Custom.",
                            disabled = function() return AccountSV().meterNameColor ~= "custom" end,
                            sample   = Sample,
                            getFunc  = function()
                                local r, g, b = ColorOf(AccountSV().meterNameCustom, ACCOUNT.meterNameCustom)
                                return r, g, b, 1
                            end,
                            setFunc  = function(r, g, b)
                                AccountSV().meterNameCustom = { r = r, g = g, b = b, a = 1 }
                                MT:Render()
                            end,
                        },
                        ColorOption("DPS Bar Color", "meterDpsColor", "The color of your DPS bar."),
                        ColorOption("HPS Bar Color", "meterHpsColor", "The color of your HPS bar."),
                        {
                            type    = "toggle",
                            name    = "Background",
                            preset  = "YES_NO",
                            default = SCOPED.meterBackground,
                            tooltip = "Puts a black box behind the meter so it's easier to read.",
                            getFunc = function() return SV().meterBackground end,
                            setFunc = function(val)
                                SV().meterBackground = val
                                MT:ApplyBox()
                            end,
                        },
                        {
                            type     = "slider",
                            name     = "Background Opacity",
                            min      = 0, max = 100, step = 5,
                            default  = SCOPED.meterBackgroundOpacity,
                            tooltip  = "Default is " .. SCOPED.meterBackgroundOpacity .. ".",
                            disabled = function() return not SV().meterBackground end,
                            getFunc  = function() return SV().meterBackgroundOpacity end,
                            setFunc  = function(val)
                                SV().meterBackgroundOpacity = val
                                MT:ApplyBox()
                            end,
                        },
                    },
                },
            },
        },
    }
end

function MT:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function MT:Init()
    self:CreatePanel()
    self:RegisterScenes()
    self:Refresh()
end

function MT:OnPlayerActivated()
    self:Refresh()
end

function MT:ResetSkipKeys()
    return scope:ResetSkipKeys()
end

function MT:OnReset()
    scope:ResetCharacter()
    self.preview = false
    self:Refresh()
end

ME:RegisterFeature(MT)
