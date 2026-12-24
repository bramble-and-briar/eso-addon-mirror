local ME = AllinOne
local GS = {}
ME.GroupShare = GS
GS.featureName = "Group Sharing"

--------------------------------------------------
-- Config
--------------------------------------------------
local EVENT_NAME     = ME.name .. "_GroupShare"
local MESSAGE_STATUS = 1
local MESSAGE_LAYOUT = 2
local MESSAGE_LAYOUT_MORE = 3
local LAYOUT_SLOTS_FIRST = 6
local LAYOUT_SLOTS_MORE = 7
local HASH_SIZE = 16777216
local MAX_SECONDS = 2047
local SECONDS_LOW = 16
local SECONDS_LOW_AT = 134217728
local SECONDS_HIGH_AT = 16777216
local TOKEN_SIZE = 64
local TICK_MS        = 1000
local SEND_COMBAT_MS = 2000
local SEND_IDLE_MS   = 5000
local HEARTBEAT_MS   = 15000
local EXPIRE_MS      = 45000
local NAME_CACHE_MAX = 64
local PRUNE_TICKS    = 30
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
local layout   = nil
local pendingMore = {}
local layoutToken = 0
local lastSent = nil
local lastTime = 0
local ticking  = false
local warned   = false
local channel  = false
local own      = {}
local nameCache = {}
local nameCount = 0
local pruneCount = 0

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

local function MakeName(name, mode, r, g, b)
    if mode == "rainbow" then return Rainbow(name) end
    if mode == "custom" and r then
        return "|c" .. ZO_ColorDef:New(r, g, b):ToHex() .. name .. "|r"
    end
    return name
end

function GS.ColorName(name, mode, r, g, b)
    if type(name) ~= "string" then return "" end
    if mode ~= "rainbow" and mode ~= "custom" then return name end
    local entry = nameCache[name]
    if entry and entry.mode == mode and entry.r == r and entry.g == g and entry.b == b then
        return entry.text
    end
    if not entry then
        if nameCount >= NAME_CACHE_MAX then
            nameCache = {}
            nameCount = 0
        end
        entry = {}
        nameCache[name] = entry
        nameCount = nameCount + 1
    end
    entry.mode, entry.r, entry.g, entry.b = mode, r, g, b
    entry.text = MakeName(name, mode, r, g, b)
    return entry.text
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
    local info = ME.Meter:Stats()
    local color = sv.meterNameCustom
    local s = own
    s.ult      = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE) or 0
    s.ult1     = UltId(HOTBAR_CATEGORY_PRIMARY)
    s.ult2     = UltId(HOTBAR_CATEGORY_BACKUP)
    s.cost1    = UltCost(HOTBAR_CATEGORY_PRIMARY)
    s.cost2    = UltCost(HOTBAR_CATEGORY_BACKUP)
    s.mag      = Percent(mag, magMax)
    s.stam     = Percent(stam, stamMax)
    s.camp     = GS.CampLocked()
    s.dps      = zo_floor(info.dps)
    s.hps      = zo_floor(info.hps)
    s.raw      = zo_floor(info.raw)
    s.damage   = info.damage
    s.healing  = info.healing
    s.seconds  = zo_round(info.length)
    s.nameMode = sv.meterNameColor or "default"
    s.r        = type(color) == "table" and color.r or 1
    s.g        = type(color) == "table" and color.g or 1
    s.b        = type(color) == "table" and color.b or 1
    s.shared   = true
    return s
end

local function Pack(s)
    local seconds = s.seconds <= MAX_SECONDS and s.seconds or 0
    local v1 = zo_min(s.ult, 1023)
        + s.mag * 1024
        + s.stam * 131072
        + (s.camp and 1 or 0) * 16777216
        + (NAME_MODES[s.nameMode] or 0) * 33554432
        + (seconds % SECONDS_LOW) * SECONDS_LOW_AT
    local v4 = zo_min(s.cost1, 4095) + zo_min(s.cost2, 4095) * 4096
        + zo_floor(seconds / SECONDS_LOW) * SECONDS_HIGH_AT
    local rgb = zo_floor(s.r * 255 + 0.5) * 65536 + zo_floor(s.g * 255 + 0.5) * 256 + zo_floor(s.b * 255 + 0.5)
    local effective = 100
    if s.raw > 0 then effective = zo_clamp(zo_floor(s.hps / s.raw * 100 + 0.5), 0, 100) end
    return { v1, s.ult1, s.ult2, v4, s.dps, s.raw, rgb + effective * 16777216 }
end

local function Unpack(out, v1, v2, v3, v4, v5, v6, v7)
    v1, v4, v7 = v1 or 0, v4 or 0, v7 or 0
    local seconds = zo_floor(v1 / SECONDS_LOW_AT) + zo_floor(v4 / SECONDS_HIGH_AT) * SECONDS_LOW
    local ult, rest = Split(v1, 1024)
    local mag; mag, rest = Split(rest, 128)
    local stam; stam, rest = Split(rest, 128)
    local camp; camp, rest = Split(rest, 2)
    local mode = rest % 4
    local cost1, cost2 = Split(v4, 4096)
    local rgb = v7 % 16777216
    local effective = zo_min(zo_floor(v7 / 16777216), 100)
    local raw = v6 or 0
    out.ult      = ult
    out.ult1     = v2 or 0
    out.ult2     = v3 or 0
    out.cost1    = cost1
    out.cost2    = cost2 % 4096
    out.mag      = zo_min(mag, 100)
    out.stam     = zo_min(stam, 100)
    out.camp     = camp == 1
    out.dps      = v5 or 0
    out.hps      = zo_floor(raw * effective / 100)
    out.raw      = raw
    out.damage   = seconds > 0 and out.dps * seconds or nil
    out.healing  = seconds > 0 and out.hps * seconds or nil
    out.nameMode = NAME_MODE_KEYS[mode] or "default"
    out.r        = zo_floor(rgb / 65536) / 255
    out.g        = (zo_floor(rgb / 256) % 256) / 255
    out.b        = (rgb % 256) / 255
    out.shared   = true
    return out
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
    local entry = members[name]
    if not entry then
        entry = { data = {} }
        members[name] = entry
    end
    entry.time = Now()
    Unpack(entry.data, ...)
    if ME.GroupFrames and ME.GroupFrames.MarkDirty then ME.GroupFrames:MarkDirty(unitTag) end
end

local function PruneMembers()
    local now = Now()
    for name, entry in pairs(members) do
        if now - entry.time > EXPIRE_MS then members[name] = nil end
    end
end

function GS:WarnHolder(holder)
    if warned then return end
    warned = true
    local name = holder or OTHER_LIBRARY
    local text = "Group Sharing is off because " .. name .. " is on. To use it, turn off " .. name .. " in Add-Ons."
    if name == OTHER_LIBRARY then text = text .. " " .. ME:TipWarn("Add-ons that need it turn off too.") end
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. text)
end

--------------------------------------------------
-- Raid Layout
--------------------------------------------------
function GS.NameHash(name)
    local hash = 5381
    name = tostring(name or ""):lower()
    for i = 1, #name do
        hash = (hash * 33 + string.byte(name, i)) % HASH_SIZE
    end
    if hash == 0 then hash = 1 end
    return hash
end

local function PackEntry(token, entry)
    return token * 33554432 + (entry.column == 2 and 1 or 0) * HASH_SIZE + entry.hash
end

local function UnpackEntry(value)
    if not value or value <= 0 then return nil end
    local token = zo_floor(value / 33554432)
    local rest = value % 33554432
    return token, (zo_floor(rest / HASH_SIZE) == 1) and 2 or 1, rest % HASH_SIZE
end

local function AddEntries(target, token, ...)
    for i = 1, select("#", ...) do
        local entryToken, column, hash = UnpackEntry((select(i, ...)))
        if entryToken == token and hash then target[hash] = column end
    end
end

local function NotifyLayout()
    if ME.GroupFrames and ME.GroupFrames.OnLayoutChanged then ME.GroupFrames:OnLayoutChanged() end
end

local function IsLeader(unitTag)
    return unitTag and IsUnitGroupLeader(unitTag)
end

local function OnLayout(unitTag, header, ...)
    if not IsLeader(unitTag) or AreUnitsEqual(unitTag, "player") then return end
    header = header or 0
    local token = header % TOKEN_SIZE
    local count = zo_floor(header / TOKEN_SIZE)
    if count == 0 then
        layout = nil
        pendingMore = {}
        NotifyLayout()
        return
    end
    local columns = {}
    AddEntries(columns, token, ...)
    if pendingMore[token] then
        for hash, column in pairs(pendingMore[token]) do columns[hash] = column end
    end
    for key in pairs(pendingMore) do
        if key ~= token then pendingMore[key] = nil end
    end
    layout = { token = token, columns = columns }
    NotifyLayout()
end

local function OnLayoutMore(unitTag, ...)
    if not IsLeader(unitTag) or AreUnitsEqual(unitTag, "player") then return end
    local first = select(1, ...)
    local token = UnpackEntry(first)
    if not token then return end
    pendingMore[token] = pendingMore[token] or {}
    AddEntries(pendingMore[token], token, ...)
    if layout and layout.token == token then
        AddEntries(layout.columns, token, ...)
        NotifyLayout()
    end
end

function GS:LayoutColumn(displayName)
    if not layout or not displayName then return nil end
    return layout.columns[GS.NameHash(displayName)]
end

function GS:HasLayout()
    return layout ~= nil
end

function GS:SendLayout(entries)
    local lib = Lib()
    if not lib or not self:IsActive() then return false end
    layoutToken = layoutToken % (TOKEN_SIZE - 1) + 1
    local token = layoutToken
    if not entries or #entries == 0 then
        layout = nil
        lib:SendGroupMessage(MESSAGE_LAYOUT, 0)
        NotifyLayout()
        return true
    end
    local first, more = {}, {}
    local columns = {}
    for i = 1, #entries do
        local entry = entries[i]
        entry.hash = GS.NameHash(entry.name)
        columns[entry.hash] = entry.column
        local packed = PackEntry(token, entry)
        if #first < LAYOUT_SLOTS_FIRST then
            first[#first + 1] = packed
        elseif #more < LAYOUT_SLOTS_MORE then
            more[#more + 1] = packed
        end
    end
    local header = token + #entries * TOKEN_SIZE
    lib:SendGroupMessage(MESSAGE_LAYOUT, header, unpack(first))
    if #more > 0 then lib:SendGroupMessage(MESSAGE_LAYOUT_MORE, unpack(more)) end
    layout = { token = token, columns = columns }
    NotifyLayout()
    return true
end

function GS:ClearLayout()
    if self:IsActive() then return self:SendLayout({}) end
    layout = nil
    NotifyLayout()
    return false
end

function GS:StartChannel()
    if channel then return true end
    local lib = Lib()
    if not lib then return false end
    local ok, holder = lib:StartGroupChannel()
    if ok then
        channel = true
        lib:RegisterGroupMessage(MESSAGE_STATUS, OnStatus)
        lib:RegisterGroupMessage(MESSAGE_LAYOUT, OnLayout)
        lib:RegisterGroupMessage(MESSAGE_LAYOUT_MORE, OnLayoutMore)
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
    local now = Now()
    local wait = IsUnitInCombat("player") and SEND_COMBAT_MS or SEND_IDLE_MS
    local match = ME.Versus and ME.Versus.match
    if match and match.game.live and not IsUnitInCombat("player") then wait = HEARTBEAT_MS end
    if not force and now - lastTime < wait then return end
    local values = Pack(self:OwnStatus())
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
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Tick", TICK_MS, function()
            pruneCount = pruneCount + 1
            if pruneCount >= PRUNE_TICKS then
                pruneCount = 0
                PruneMembers()
            end
            GS:Send()
        end)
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
    if not IsUnitGrouped("player") then
        members = {}
        if layout then
            layout = nil
            NotifyLayout()
        end
    end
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
            type    = "toggle",
            name    = "Group Sharing",
            preset  = "YES_NO",
            default = GS.defaults.groupShareEnabled,
            tooltip = function()
                return "Sends your info to group members who use " .. ME:Brand("All In One") .. ", and shows theirs:\n"
                    .. ME:Bullets({ ME:GameIcon("ultimate") .. "Ult", "Magicka and stamina", "DPS and HPS", "Camp lock", "Name color" })
                    .. "\n\n" .. ME:TipName("Group Frames") .. ", the " .. ME:TipName("DPS / HPS Meter") .. ", the multiplayer games and build sharing need it.\n\n"
                    .. GS:StatusText() .. "\n\n"
                    .. ME:TipWarn("Only one add-on library can use the group channel at a time. If " .. OTHER_LIBRARY .. " is on, Group Sharing stays off.")
                    .. "\n\n" .. ME.SAVED_ACCOUNT_TIP .. "\n\n" .. ME:DefaultTip("No")
            end,
            getFunc = function() return SV().groupShareEnabled end,
            setFunc = function(val)
                SV().groupShareEnabled = val
                GS:Refresh()
                local panel = ME.settingsPanel
                if panel and panel.Refresh then panel:Refresh() end
            end,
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
