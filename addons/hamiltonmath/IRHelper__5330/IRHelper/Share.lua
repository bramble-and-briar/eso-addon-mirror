-- Automatic sharing between everyone running IR Helper, via LibGroupBroadcast.
-- Only the aim direction is sent for a sighting: every client already knows
-- where its group members are standing.
local IRH = IRHelper
local Share = {}
IRH.Share = Share

-- Listed for IR Helper on https://wiki.esoui.com/LibGroupBroadcast_IDs.
-- Everyone in the group must use the same numbers.
Share.SIGHT_ID, Share.SPOT_ID, Share.HEALTH_ID = 311, 312, 313

local KINDS = { "protector", "llothis" }
local SEND_GAP = { protector = 2, llothis = 1 } -- seconds, to stay within limits
local TWO_PI = 2 * math.pi
local lastSent = {}
local sight, spot, health

local function OnHealth(unitTag, data)
    if not IRH.S.fighting or AreUnitsEqual(unitTag, "player") then return end
    local m = IRH.S.mini[data.kind]
    if m and m.active then m.hp = m.maxHp * data.percent / 100 end
end

local function OnSighting(unitTag, data)
    if not IRH.S.fighting or AreUnitsEqual(unitTag, "player") then return end
    local _, x, _, z = GetUnitRawWorldPosition(unitTag)
    IRH.AddSighting(data.kind, GetUnitName(unitTag), x, z, data.heading / 100, IRH.Now())
end

local function OnSpot(unitTag, data)
    if AreUnitsEqual(unitTag, "player") then return end
    IRH.sv.spots[data.spot] = { x = data.x, z = data.z }
    d("[IRH] " .. IRH.SPOT_NAMES[data.spot] .. " received from " .. GetUnitName(unitTag))
end

function Share.Init()
    local LGB = LibGroupBroadcast
    if not LGB then return end
    local handler = LGB:RegisterHandler("IRHelper")
    if not handler then return end

    sight = handler:DeclareProtocol(Share.SIGHT_ID, "IRHelperSighting")
    sight:AddField(LGB.CreateEnumField("kind", KINDS))
    sight:AddField(LGB.CreateNumericField("heading", { minValue = 0, maxValue = 629 }))
    sight:OnData(OnSighting)
    if not sight:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = true }) then sight = nil end

    health = handler:DeclareProtocol(Share.HEALTH_ID, "IRHelperHealth")
    health:AddField(LGB.CreateEnumField("kind", IRH.MINI_KEYS))
    health:AddField(LGB.CreateNumericField("percent", { minValue = 0, maxValue = 100 }))
    health:OnData(OnHealth)
    if not health:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = false }) then health = nil end

    spot = handler:DeclareProtocol(Share.SPOT_ID, "IRHelperSpot")
    spot:AddField(LGB.CreateEnumField("spot", IRH.SPOTS))
    spot:AddField(LGB.CreateNumericField("x", { minValue = -8388608, maxValue = 8388607, trimValues = true }))
    spot:AddField(LGB.CreateNumericField("z", { minValue = -8388608, maxValue = 8388607, trimValues = true }))
    spot:OnData(OnSpot)
    if not spot:Finalize({ isRelevantInCombat = false, replaceQueuedMessages = false }) then spot = nil end
end

function Share.Ready() return sight ~= nil end

function Share.SendSighting(kind, heading, now)
    if not sight or not IsUnitGrouped("player") then return end
    if now - (lastSent[kind] or -100) < SEND_GAP[kind] then return end
    lastSent[kind] = now
    sight:Send({ kind = kind, heading = math.floor((heading % TWO_PI) * 100 + 0.5) })
end

function Share.SendHealth(kind, percent, now)
    if not health or not IsUnitGrouped("player") then return end
    local key = "hp" .. kind
    if now - (lastSent[key] or -100) < 2 then return end
    lastSent[key] = now
    health:Send({ kind = kind, percent = math.floor(percent + 0.5) })
end

-- /irh share : send your six saved spots so nobody else has to walk the room
function Share.SendSpots()
    if not spot then d("[IRH] Sharing needs LibGroupBroadcast.") return end
    if not IsUnitGrouped("player") then d("[IRH] You are not in a group.") return end
    local n = 0
    for _, key in ipairs(IRH.SPOTS) do
        local s = IRH.sv.spots[key]
        if s and spot:Send({ spot = key, x = s.x, z = s.z }) then n = n + 1 end
    end
    d("[IRH] Sending " .. n .. " spots to the group.")
end
