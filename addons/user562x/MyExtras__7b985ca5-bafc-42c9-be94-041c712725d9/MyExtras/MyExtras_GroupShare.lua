local ME = MyExtras
local GS = {}
ME.GroupShare = GS

--------------------------------------------------
-- Config
--------------------------------------------------
local EVENT_NAME     = ME.name .. "_GroupShare"
local MESSAGE_STATUS = 1
local TICK_MS        = 1000
local SEND_COMBAT_MS = 2000
local SEND_IDLE_MS   = 5000
local HEARTBEAT_MS   = 15000
local EXPIRE_MS      = 45000
local CHAT_TAG       = "Group"
local ULT_SLOT       = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
local OTHER_LIBRARY  = "LibGroupBroadcast"

local NAME_MODES = { default = 0, custom = 1, rainbow = 2 }
local NAME_MODE_KEYS = { [0] = "default", [1] = "custom", [2] = "rainbow" }

local RAINBOW = { "FF2222", "FF9900", "FFEE00", "33DD33", "00CCCC", "3399FF", "BB44EE" }

GS.defaults = {
    groupShareEnabled = false,
}

local members  = {}
local lastSent = nil
local lastTime = 0
local ticking  = false
local warned   = false
local channel  = false

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return ME.savedVariables or GS.defaults
end

local function Now()
    return GetGameTimeMilliseconds()
end

local function Lib()
    local lib = rawget(_G, "LibUser562")
    if lib and type(lib.StartGroupChannel) == "function" then return lib end
    return nil
end

local function Split(value, size)
    return value % size, zo_floor(value / size)
end

local function Percent(current, max)
    if not max or max <= 0 then return 0 end
    return zo_clamp(zo_floor((current or 0) / max * 100 + 0.5), 0, 100)
end

local function UltId(hotbar)
    if GetSlotType(ULT_SLOT, hotbar) ~= ACTION_TYPE_ABILITY then return 0 end
    return GetSlotBoundId(ULT_SLOT, hotbar) or 0
end

local function UltCost(hotbar)
    if GetSlotType(ULT_SLOT, hotbar) ~= ACTION_TYPE_ABILITY then return 0 end
    return GetSlotAbilityCost(ULT_SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, hotbar) or 0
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

function GS.ColorName(name, mode, r, g, b)
    if type(name) ~= "string" then return "" end
    if mode == "rainbow" then return Rainbow(name) end
    if mode == "custom" and r then
        return "|c" .. ZO_ColorDef:New(r, g, b):ToHex() .. name .. "|r"
    end
    return name
end

function GS.CampLocked()
    local respawn = GetNextForwardCampRespawnTime and GetNextForwardCampRespawnTime() or 0
    return respawn > Now()
end

--------------------------------------------------
-- Status
--------------------------------------------------
function GS:OwnStatus()
    local sv = SV()
    local mag, magMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
    local stam, stamMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
    local dps, hps, raw = 0, 0, 0
    if ME.Meter and ME.Meter.Stats then dps, hps, raw = ME.Meter:Stats() end
    local color = sv.meterNameCustom
    if type(color) ~= "table" then color = { r = 1, g = 1, b = 1 } end
    return {
        ult      = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE) or 0,
        ult1     = UltId(HOTBAR_CATEGORY_PRIMARY),
        ult2     = UltId(HOTBAR_CATEGORY_BACKUP),
        cost1    = UltCost(HOTBAR_CATEGORY_PRIMARY),
        cost2    = UltCost(HOTBAR_CATEGORY_BACKUP),
        mag      = Percent(mag, magMax),
        stam     = Percent(stam, stamMax),
        camp     = GS.CampLocked(),
        dps      = zo_floor(dps or 0),
        hps      = zo_floor(hps or 0),
        raw      = zo_floor(raw or 0),
        nameMode = sv.meterNameColor or "default",
        r        = color.r or 1,
        g        = color.g or 1,
        b        = color.b or 1,
        shared   = true,
    }
end

local function Pack(s)
    local v1 = zo_min(s.ult, 1023)
        + s.mag * 1024
        + s.stam * 131072
        + (s.camp and 1 or 0) * 16777216
        + (NAME_MODES[s.nameMode] or 0) * 33554432
    local v4 = zo_min(s.cost1, 4095) + zo_min(s.cost2, 4095) * 4096
    local rgb = zo_floor(s.r * 255 + 0.5) * 65536 + zo_floor(s.g * 255 + 0.5) * 256 + zo_floor(s.b * 255 + 0.5)
    local effective = 100
    if s.raw > 0 then effective = zo_clamp(zo_floor(s.hps / s.raw * 100 + 0.5), 0, 100) end
    return { v1, s.ult1, s.ult2, v4, s.dps, s.raw, rgb + effective * 16777216 }
end

local function Unpack(v1, v2, v3, v4, v5, v6, v7)
    v1, v4, v7 = v1 or 0, v4 or 0, v7 or 0
    local ult, rest = Split(v1, 1024)
    local mag; mag, rest = Split(rest, 128)
    local stam; stam, rest = Split(rest, 128)
    local camp; camp, rest = Split(rest, 2)
    local mode = rest % 4
    local cost1, cost2 = Split(v4, 4096)
    local rgb = v7 % 16777216
    local effective = zo_min(zo_floor(v7 / 16777216), 100)
    local raw = v6 or 0
    return {
        ult      = ult,
        ult1     = v2 or 0,
        ult2     = v3 or 0,
        cost1    = cost1,
        cost2    = cost2 % 4096,
        mag      = zo_min(mag, 100),
        stam     = zo_min(stam, 100),
        camp     = camp == 1,
        dps      = v5 or 0,
        hps      = zo_floor(raw * effective / 100),
        raw      = raw,
        nameMode = NAME_MODE_KEYS[mode] or "default",
        r        = zo_floor(rgb / 65536) / 255,
        g        = (zo_floor(rgb / 256) % 256) / 255,
        b        = (rgb % 256) / 255,
        shared   = true,
    }
end

local function Same(a, b)
    if not a or not b then return false end
    for i = 1, #a do
        if a[i] ~= b[i] then return false end
    end
    return true
end

function GS:Get(unitTag)
    if not unitTag or not DoesUnitExist(unitTag) then return nil end
    if AreUnitsEqual(unitTag, "player") then return self:OwnStatus() end
    local entry = members[GetUnitDisplayName(unitTag)]
    if not entry then return nil end
    if Now() - entry.time > EXPIRE_MS then return nil end
    return entry.data
end

--------------------------------------------------
-- Channel
--------------------------------------------------
function GS:IsEnabled()
    return SV().groupShareEnabled == true
end

function GS:IsActive()
    return self:IsEnabled() and channel
end

function GS:Holder()
    local lib = Lib()
    if lib and lib.GetGroupChannelHolder then return lib:GetGroupChannelHolder() end
    return nil
end

local function OnStatus(unitTag, ...)
    if not unitTag or AreUnitsEqual(unitTag, "player") then return end
    local name = GetUnitDisplayName(unitTag)
    if not name or name == "" then return end
    members[name] = { time = Now(), data = Unpack(...) }
end

function GS:WarnHolder(holder)
    if warned then return end
    warned = true
    local name = holder or OTHER_LIBRARY
    local text = "Group Sharing is off because " .. name .. " is using the group channel. "
        .. "Only one can use it at a time. To use Group Sharing, turn off " .. name .. " in Add-Ons."
    if name == OTHER_LIBRARY then text = text .. " This also turns off the addons that need it." end
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. text)
end

function GS:StartChannel()
    if channel then return true end
    local lib = Lib()
    if not lib then return false end
    local ok, holder = lib:StartGroupChannel()
    if ok then
        channel = true
        lib:RegisterGroupMessage(MESSAGE_STATUS, OnStatus)
    else
        self:WarnHolder(holder)
    end
    return channel
end

--------------------------------------------------
-- Sending
--------------------------------------------------
function GS:Send(force)
    if not self:IsActive() or not IsUnitGrouped("player") then return end
    local values = Pack(self:OwnStatus())
    local now = Now()
    local wait = IsUnitInCombat("player") and SEND_COMBAT_MS or SEND_IDLE_MS
    local changed = not Same(values, lastSent)
    if not force then
        if changed and now - lastTime < wait then return end
        if not changed and now - lastTime < HEARTBEAT_MS then return end
    end
    local lib = Lib()
    if lib and lib:SendGroupMessage(MESSAGE_STATUS, unpack(values)) then
        lastSent = values
        lastTime = now
    end
end

function GS:UpdateTicking()
    local tick = self:IsActive() and IsUnitGrouped("player")
    if tick == ticking then return end
    ticking = tick
    if tick then
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Tick", TICK_MS, function() GS:Send() end)
        self:Send(true)
    else
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Tick")
    end
end

function GS:Refresh()
    if self:IsEnabled() then self:StartChannel() end
    self:UpdateTicking()
end

local function OnGroupChanged()
    GS:UpdateTicking()
    if not IsUnitGrouped("player") then members = {} end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function GS:StatusText()
    if not self:IsEnabled() then return "Status: Off." end
    if channel then return "Status: On." end
    local holder = self:Holder()
    if holder then
        return "Status: Off. " .. holder .. " is using the group channel. Turn it off in Add-Ons to use Group Sharing."
    end
    return "Status: Off. The group channel isn't available."
end

function GS:GetOptions()
    return {
        {
            type    = "submenu",
            name    = "Group Sharing",
            tooltip = "Shares your ultimate, magicka, stamina, DPS, HPS, camp lock and name color with group members who use MyExtras, and shows theirs.\n\n"
                   .. ME.SAVED_ACCOUNT_TIP,
            options = {
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = GS.defaults.groupShareEnabled,
                    tooltip = "Shares your ultimate, magicka, stamina, DPS, HPS, camp lock and name color with group members who use MyExtras, and shows theirs. "
                           .. "Group Frames and the DPS / HPS Meter use it.",
                    details = function()
                        return GS:StatusText() .. "\n\n"
                            .. "Only one addon library can use the group channel at a time. "
                            .. "If " .. OTHER_LIBRARY .. " is on, Group Sharing stays off. "
                            .. "Turning off " .. OTHER_LIBRARY .. " also turns off the addons that need it."
                    end,
                    getFunc = function() return SV().groupShareEnabled end,
                    setFunc = function(val)
                        SV().groupShareEnabled = val
                        GS:Refresh()
                        local panel = ME.settingsPanel
                        if panel and panel.Refresh then panel:Refresh() end
                    end,
                },
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function GS:Init()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Group", EVENT_GROUP_UPDATE, OnGroupChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Joined", EVENT_GROUP_MEMBER_JOINED, OnGroupChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Left", EVENT_GROUP_MEMBER_LEFT, OnGroupChanged)
end

function GS:OnPlayerActivated()
    self:Refresh()
    if self:IsActive() then self:Send(true) end
end

function GS:OnReset()
    self:Refresh()
end

ME:RegisterFeature(GS)
