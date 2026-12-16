--[[
  Tamriel Splits — group sync for the "time in instance" clock
  Uses LibGroupBroadcast (optional). Every group member who has Tamriel Splits + LibGroupBroadcast
  shares how long they've been in the current instance; everyone adopts the EARLIEST entry,
  so the instance clock shows the time since the first person ported in.

  Protocol ID 510 is reserved for Tamriel Splits on https://wiki.esoui.com/LibGroupBroadcast_IDs
]]

local TS = TamrielSplits
local EM = EVENT_MANAGER

-- IMPORTANT: if the fields sent below ever change, use a NEW id and name. Clients on different
-- versions then simply ignore each other's messages, instead of LibGroupBroadcast failing with
-- "Attempt to read past end of buffer" while decoding a message with a different layout.
--   v1 (450, "TamrielSplitsInstanceTime")  zone, elapsed
--   v2 (452, "TamrielSplitsInstanceTime2") zone, elapsed, gen   (testing IDs, not reserved)
--   510 = official reserved ID, same fields as v2
local PROTOCOL_ID   = 510                          -- reserved for Tamriel Splits
local PROTOCOL_NAME = "TamrielSplitsInstanceTime2"
local BROADCAST_EVERY_MS = 30000

local sync = {}
TS.GroupSync = sync

-- Small number identifying the instance (zone + difficulty), so times from other places are ignored.
-- "Reset generation": 0 for a normal entry; set when someone uses /splits newinstance.
-- A newer generation always wins, so a reset spreads to the whole group and old times can't come back.
local GEN_MAX = 1048575
function sync.NewGeneration()
    return math.max(1, GetTimeStamp() % GEN_MAX)
end

local function ZoneHash(key)
    local h = 0
    for i = 1, #key do h = (h * 31 + key:byte(i)) % 65536 end
    return h
end

function sync.Available() return sync.proto ~= nil end
function sync.Enabled() return sync.proto ~= nil and TS.sv.shareInstanceTime ~= false end

function sync.Broadcast()
    if not sync.Enabled() or not TS.instance or not IsUnitGrouped("player") then return end
    local elapsed = TS.InstanceElapsed()
    if not elapsed then return end
    pcall(function()
        sync.proto:Send({ zone = ZoneHash(TS.instance.key), elapsed = math.floor(elapsed / 1000), gen = TS.instance.gen or 0 },
            { isRelevantInCombat = false, replaceQueuedMessages = true })
    end)
end

local function OnData(unitTag, data)
    if not TS.sv.shareInstanceTime and TS.sv.shareInstanceTime ~= nil then return end
    if AreUnitsEqual and AreUnitsEqual(unitTag, "player") then return end
    -- Only trust times from people in the same copy of the instance (not an old, reset one).
    if IsGroupMemberInSameInstanceAsPlayer and not IsGroupMemberInSameInstanceAsPlayer(unitTag) then return end
    local inst = TS.instance
    if not inst or type(data) ~= "table" or data.zone ~= ZoneHash(inst.key) then return end
    local elapsedMs = (data.elapsed or 0) * 1000
    local theirStart = GetGameTimeMilliseconds() - elapsedMs
    local theirGen, myGen = data.gen or 0, inst.gen or 0
    if theirGen < myGen then return end             -- sent before a reset: stale
    local isReset = theirGen > myGen                -- someone reset the clock: take their time as-is
    -- Otherwise only move to an earlier entry (they've been here longer than us).
    if isReset or theirStart < inst.startMs - 1500 then
        inst.startMs = theirStart
        inst.gen = theirGen
        inst.from = GetUnitDisplayName(unitTag)
        if TS.sv.instance and TS.sv.instance.key == inst.key then
            TS.sv.instance.wallStart = GetTimeStamp() - (data.elapsed or 0)
            TS.sv.instance.from = inst.from
            TS.sv.instance.gen = theirGen
        end
        if isReset then
            d(string.format(TS.Tag() .. " %s reset the instance clock.", inst.from or "A groupmate"))
        end
        if TS.UI_InstanceTick then TS.UI_InstanceTick() end
    end
end

function TS.GroupSync_Init()
    local LGB = LibGroupBroadcast
    if not LGB then return end
    local ok, err = pcall(function()
        local handler = LGB:RegisterHandler("TamrielSplits")
        handler:SetDisplayName("Tamriel Splits")
        handler:SetDescription("Shares how long you've been in the current instance, so everyone's instance clock counts from when the first person entered.")
        local proto = handler:DeclareProtocol(PROTOCOL_ID, PROTOCOL_NAME)
        proto:AddField(LGB.CreateNumericField("zone", { minValue = 0, maxValue = 65535 }))
        proto:AddField(LGB.CreateNumericField("elapsed", { minValue = 0, maxValue = 262143, trimValues = true }))
        proto:AddField(LGB.CreateNumericField("gen", { minValue = 0, maxValue = GEN_MAX, trimValues = true }))
        proto:OnData(OnData)
        proto:Finalize({ isRelevantInCombat = false, replaceQueuedMessages = true })
        sync.proto = proto
    end)
    if not ok then
        sync.error = tostring(err)
        return
    end
    EM:RegisterForUpdate(TS.name .. "_GroupSync", BROADCAST_EVERY_MS, sync.Broadcast)
    -- Someone new in the group: tell them how long we've been here.
    EM:RegisterForEvent(TS.name .. "_GroupSync", EVENT_GROUP_MEMBER_JOINED, function()
        zo_callLater(sync.Broadcast, 3000)
    end)
end

-- Called when you enter a new instance.
function sync.OnEnteredInstance()
    if sync.Enabled() then zo_callLater(sync.Broadcast, 3000) end
end

-- Called by /splits newinstance: tell the group right away.
function sync.OnReset()
    if sync.Enabled() then sync.Broadcast() end
end
