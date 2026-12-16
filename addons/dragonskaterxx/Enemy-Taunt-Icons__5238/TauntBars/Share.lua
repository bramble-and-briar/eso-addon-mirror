--[[
  Group messages through LibGroupBroadcast (optional): "I have the taunt on the enemy with marker
  3, 14.2 seconds left". Names the tank with certainty, and shows taunts to members who are too
  far away for the game to tell them.

  A message is 30 bits, sent once per taunt (again if the enemy's marker becomes known
  later). Only members with the addon notice any of this.
]]
local TB = TauntBars
local S = {}
TB.Share = S

-- Leave nil for local-only operation. To restore sharing, use a reserved numeric
-- ID here and restore LibGroupBroadcast>=95 in the manifest's OptionalDependsOn.
S.PROTOCOL_ID = nil

local HELLO, TAUNT = 0, 1
local protocol
local helloAt
S.status = "off (local only)"
S.sharers = {} -- [account name] = last heard

local function OnData(unitTag, data)
    local m = TB.Roster.FromTag(unitTag)
    if not m or m.me then return end
    if not S.sharers[m.key] then
        -- someone new: let them know about me as well
        helloAt = helloAt or TB.Now() + 1 + math.random() * 3
    end
    S.sharers[m.key] = TB.Now()
    TB.Fact("messages received")
    if data.kind == TAUNT and TB.sv.enabled then
        TB.Taunts.OnAnnounce(m.key, data.marker, data.left, data.enemy)
    end
end

function S.Init()
    if not S.PROTOCOL_ID then return end
    local LGB = LibGroupBroadcast
    if not LGB then S.status = "LibGroupBroadcast is not installed"; return end
    local ok, err = pcall(function()
        local handler = LGB:RegisterHandler(TB.name)
        handler:SetDisplayName(TB.displayName)
        handler:SetDescription("Tells your group which enemies you have taunted.")
        local p = handler:DeclareProtocol(S.PROTOCOL_ID, "TauntBars")
        p:SetDisplayName("Taunts")
        p:SetDescription("Who has the taunt on which enemy, and for how long.")
        p:AddField(LGB.CreateNumericField("kind", { minValue = 0, maxValue = 1 }))
        p:AddField(LGB.CreateNumericField("marker", { minValue = 0, maxValue = 8 }))
        p:AddField(LGB.CreateNumericField("left", { minValue = 0, maxValue = 25, precision = 0.1 }))
        p:AddField(LGB.CreateNumericField("enemy", { minValue = 0, maxValue = 4095 }))
        p:AddField(LGB.CreateNumericField("tall", { minValue = 0, maxValue = 31 })) -- not used any more; stays so that older versions can still read the messages
        p:OnData(OnData)
        if p:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = false }) then protocol = p end
    end)
    S.status = protocol and "ready" or ("could not start: " .. tostring(err or "protocol refused"))
end

function S.IsOn()
    return protocol ~= nil and TB.sv.share and TB.sv.enabled and protocol:IsEnabled() and IsUnitGrouped("player")
end

function S.IsSharer(key) return S.sharers[key] ~= nil end

-- taunts by players without the addon: the first member with the addon (by name) marks those enemies
function S.IsDeputy()
    local me = TB.Roster.me
    if not me then return true end
    for key in pairs(S.sharers) do
        if key:lower() < me.key:lower() then return false end
    end
    return true
end

local function Send(kind, marker, left, hash)
    local ok, sent = pcall(protocol.Send, protocol, {
        kind = kind, marker = marker, left = TB.Clamp(math.floor(left * 10 + 0.5) / 10, 0, 25), enemy = hash, tall = 0,
    })
    if ok and sent then TB.Fact("messages sent") end
end

function S.GroupChanged()
    if not protocol then return end
    for key in pairs(S.sharers) do
        if not TB.Roster.byKey[key] then S.sharers[key] = nil end
    end
    helloAt = TB.Now() + 2 + math.random() * 4
end

-- ten times a second
function S.Tick(now)
    if not protocol then return end
    if helloAt and now >= helloAt then
        helloAt = nil
        if S.IsOn() then Send(HELLO, 0, 0, 0) end
    end
    if TB.Taunts.count == 0 or not S.IsOn() then return end
    for _, u in pairs(TB.Taunts.units) do
        if u.who == "me" and not u.lostAt and (u.marker or now >= (u.announceAt or 0)) and now - (u.sentAt or 0) > 0.5 then
            local m = u.marker or 0
            if u.sentFinish ~= u.finish or u.sentMarker ~= m then
                u.sentFinish, u.sentMarker, u.sentAt = u.finish, m, now
                Send(TAUNT, m, u.finish - now, u.hash)
            end
        end
    end
end
