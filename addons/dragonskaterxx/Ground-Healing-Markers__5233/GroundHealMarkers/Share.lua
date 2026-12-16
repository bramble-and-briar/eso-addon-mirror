--[[
  Sharing markers with the group (1.6.0)

  Only the caster's own client knows exactly where an area was placed. When you
  place one, its spot, size, facing and time left go to your group through
  LibGroupBroadcast, which uses ESO's official group data channel (no internet,
  no map pings). Group members who have this addon draw it exactly where you put
  it, just like their own.

  Without LibGroupBroadcast everything else keeps working; you just don't send or
  receive shared markers.

  One message is 18 bytes:
    format 2 bits · ability id 20 · x 21 · y 17 · z 21 (2 cm steps)
    · facing 8 (1.4°) · radius 9 (0.1 m) · time left 10 (0.1 s)
    · the caster's look: color 3 x 6 · fill 5 · outline 6 (0-200%) · glow 5
]]
local GHM = GroundHealMarkers
local Share = {}
GHM.Share = Share

--[[ GROUP SHARING IS OFF (1.6.4).
     To turn it on, put a LibGroupBroadcast protocol id (0-511) here, nothing else needed.
     Before publishing, reserve the id on https://wiki.esoui.com/LibGroupBroadcast_IDs
     (pick a free block of 10, add rows for the protocol "GroundHealMarkers" and the handler
     "GroundHealMarkers"). Everyone in a group needs the same id.
     While this is nil: nothing is registered with LibGroupBroadcast, nothing is sent or
     received, and the "Group members' abilities" settings are hidden. ]]
Share.PROTOCOL_ID = nil

function Share.IsOn()
    return type(Share.PROTOCOL_ID) == "number" and Share.PROTOCOL_ID >= 0 and Share.PROTOCOL_ID <= 511
end

Share.PROTOCOL_NAME = "GroundHealMarkers"
local FORMAT = 2            -- bump when the message layout changes; other formats are ignored (2: + look)
local SHARER_MEMORY_MS = 10 * 60 * 1000

-- value ranges (world centimetres). The largest zones stay well inside these.
local XZ_MIN, XZ_STEP, XZ_BITS = -200000, 2, 21
local Y_MIN, Y_STEP, Y_BITS = -100000, 2, 17
local XZ_MAX = XZ_MIN + XZ_STEP * (2 ^ XZ_BITS - 1)
local Y_MAX = Y_MIN + Y_STEP * (2 ^ Y_BITS - 1)
local TWO_PI = 2 * math.pi

Share.available = false
Share.status = "off in this version"
Share.sent, Share.received, Share.failed = 0, 0, 0
Share.sharers = {} -- [character name] = game time (ms) of their last message

local protocol

local function Round(v) return math.floor(v + 0.5) end
local function Clamp(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end

function Share.NormName(name)
    return zo_strformat(SI_UNIT_NAME, name or "")
end

-- has this group member sent us markers lately (so they have the addon and share)?
function Share.IsSharer(name)
    local t = Share.sharers[name]
    return t ~= nil and GetGameTimeMilliseconds() - t < SHARER_MEMORY_MS
end

local function OnData(unitTag, data)
    Share.received = Share.received + 1
    if data.format ~= FORMAT then return end
    if AreUnitsEqual(unitTag, "player") then return end
    local name = Share.NormName(GetUnitName(unitTag))
    Share.sharers[name] = GetGameTimeMilliseconds()
    Share.lastFrom = name
    if GHM.OnSharedMarker then GHM.OnSharedMarker(unitTag, name, data) end
end

local function Declare(LGB)
    local handler = LGB:RegisterHandler(GHM.name)
    if not handler then return nil, "could not register with LibGroupBroadcast" end
    if handler.SetDisplayName then handler:SetDisplayName(GHM.displayName) end
    if handler.SetDescription then
        handler:SetDescription("Shares where you place ground heals and other areas, so group members see them exactly.")
    end
    local p = handler:DeclareProtocol(Share.PROTOCOL_ID, Share.PROTOCOL_NAME)
    if p.SetDisplayName then p:SetDisplayName("Marker positions") end
    if p.SetDescription then p:SetDescription("Where your areas are placed, how big they are and how long they last.") end
    local N = LGB.CreateNumericField
    p:AddField(N("format", { minValue = 0, maxValue = 3 }))
    p:AddField(N("ability", { minValue = 0, maxValue = 2 ^ 20 - 1 }))
    p:AddField(N("x", { minValue = XZ_MIN, maxValue = XZ_MAX, precision = XZ_STEP }))
    p:AddField(N("y", { minValue = Y_MIN, maxValue = Y_MAX, precision = Y_STEP }))
    p:AddField(N("z", { minValue = XZ_MIN, maxValue = XZ_MAX, precision = XZ_STEP }))
    p:AddField(N("yaw", { minValue = 0, maxValue = 255 }))
    p:AddField(N("radius", { minValue = 0, maxValue = 511 }))
    p:AddField(N("duration", { minValue = 0, maxValue = 1023 }))
    -- how the caster draws it (format 2): color, fill, outline (up to 200%), glow
    p:AddField(N("red", { minValue = 0, maxValue = 63 }))
    p:AddField(N("green", { minValue = 0, maxValue = 63 }))
    p:AddField(N("blue", { minValue = 0, maxValue = 63 }))
    p:AddField(N("fill", { minValue = 0, maxValue = 31 }))
    p:AddField(N("line", { minValue = 0, maxValue = 63 }))
    p:AddField(N("glow", { minValue = 0, maxValue = 31 }))
    p:OnData(OnData)
    -- needed in fights; every marker matters, so a new one doesn't drop one still waiting to go out
    if not p:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = false }) then
        return nil, "the library rejected the message layout"
    end
    return p
end

function Share.Init()
    if not Share.IsOn() then
        Share.status = "off in this version"
        return
    end
    Share.status = "LibGroupBroadcast is not installed"
    local LGB = LibGroupBroadcast
    if not LGB or type(LGB.RegisterHandler) ~= "function" then return end
    local ok, p, err = pcall(Declare, LGB)
    if ok and p then
        protocol = p
        Share.available = true
        Share.status = "ready"
    else
        Share.status = "unavailable: " .. tostring(ok and err or p)
    end
end

-- send one of your own markers (called when it's placed, or when a windup skill fires)
function Share.SendMarker(m)
    local sv = GHM.sv
    if not protocol or not sv or not sv.shareOwn or m.isAlly or m.skill.personal then return false end
    if not IsUnitGrouped("player") then return false end
    if protocol.IsEnabled and not protocol:IsEnabled() then
        Share.status = "sending is turned off in LibGroupBroadcast's settings"
        return false
    end
    local abilityId = m.abilityId
    if not abilityId or abilityId <= 0 then abilityId = m.skill.ids and m.skill.ids[1] end
    if not abilityId or abilityId <= 0 or abilityId >= 2 ^ 20 then return false end
    local x, y, z = m.x0 or m.x, m.y, m.z0 or m.z
    if x < XZ_MIN or x > XZ_MAX or z < XZ_MIN or z > XZ_MAX or y < Y_MIN or y > Y_MAX then
        Share.failed = Share.failed + 1
        return false
    end
    local size = m.shape == "rect" and m.length or m.radius
    local left = (m.expires - GetGameTimeMilliseconds()) / 1000
    local r, g, b, fill, line, glow = GHM.GetMarkerLook(m)
    local ok = protocol:Send({
        red = Clamp(Round(r * 63), 0, 63),
        green = Clamp(Round(g * 63), 0, 63),
        blue = Clamp(Round(b * 63), 0, 63),
        fill = Clamp(Round(fill * 31), 0, 31),
        line = Clamp(Round(line / 2 * 63), 0, 63),
        glow = Clamp(Round(glow * 31), 0, 31),
        format = FORMAT,
        ability = abilityId,
        x = x, y = y, z = z,
        yaw = Round(((m.yaw or 0) % TWO_PI) / TWO_PI * 256) % 256,
        radius = Clamp(Round(size * 10), 0, 511),
        duration = Clamp(Round(left * 10), 0, 1023),
    })
    if ok then Share.sent = Share.sent + 1 else Share.failed = Share.failed + 1 end
    return ok
end

-- turn received numbers back into marker values
function Share.Decode(data)
    local yaw = (data.yaw or 0) / 256 * TWO_PI
    return {
        abilityId = data.ability,
        x = data.x, y = data.y, z = data.z,
        yaw = yaw, fwdX = math.sin(yaw), fwdZ = math.cos(yaw),
        size = (data.radius or 0) / 10,
        duration = (data.duration or 0) / 10,
        look = {
            r = (data.red or 0) / 63, g = (data.green or 0) / 63, b = (data.blue or 0) / 63,
            fill = (data.fill or 0) / 31, line = (data.line or 0) / 63 * 2, glow = (data.glow or 0) / 31,
        },
    }
end
