local L = LibUser562

--------------------------------------------------
-- Group Channel
--------------------------------------------------
local EVENT_NAME   = "LibUser562_GroupChannel"
local HEADER       = 562
local MAX_ID       = 255
local MAX_VALUES   = 7
local MAX_VALUE    = 2147483647
local FLUSH_MS     = 200
local OTHER_LIBRARY = "LibGroupBroadcast"

local authKey   = nil
local holder    = nil
local started   = false
local flushing  = false
local callbacks = {}
local queue     = {}
local order     = {}
local stream    = {}

local function Clean(value)
    value = tonumber(value) or 0
    value = math.floor(value)
    if value < 0 then return 0 end
    if value > MAX_VALUE then return MAX_VALUE end
    return value
end

local function Clear()
    queue = {}
    order = {}
    stream = {}
end

local function StopFlush()
    if not flushing then return end
    flushing = false
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Flush")
end

local function Flush()
    if not authKey or not IsUnitGrouped("player") then
        Clear()
        StopFlush()
        return
    end
    if #order == 0 and #stream == 0 then
        StopFlush()
        return
    end
    if GetGroupAddOnDataBroadcastCooldownRemainingMS() > 0 then return end
    if #stream > 0 and (#order == 0 or stream.turn) then
        stream.turn = false
        local entry = stream[1]
        local result = BroadcastAddOnDataToGroup(authKey, HEADER * 256 + entry.id,
            entry[1], entry[2], entry[3], entry[4], entry[5], entry[6], entry[7])
        if result == GROUP_ADD_ON_DATA_BROADCAST_RESULT_INVALID_GROUP then
            Clear()
        elseif result ~= GROUP_ADD_ON_DATA_BROADCAST_RESULT_ON_COOLDOWN then
            table.remove(stream, 1)
        end
        if #order == 0 and #stream == 0 then StopFlush() end
        return
    end
    stream.turn = true
    local id = table.remove(order, 1)
    local values = queue[id]
    queue[id] = nil
    if values then
        local result = BroadcastAddOnDataToGroup(authKey, HEADER * 256 + id,
            values[1], values[2], values[3], values[4], values[5], values[6], values[7])
        if result == GROUP_ADD_ON_DATA_BROADCAST_RESULT_ON_COOLDOWN then
            queue[id] = values
            table.insert(order, 1, id)
        elseif result == GROUP_ADD_ON_DATA_BROADCAST_RESULT_INVALID_GROUP then
            Clear()
        end
    end
    if #order == 0 and #stream == 0 then StopFlush() end
end

local function StartFlush()
    if flushing then return end
    flushing = true
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Flush", FLUSH_MS, Flush)
end

local function OnReceived(_, unitTag, data1, ...)
    if type(data1) ~= "number" then return end
    if math.floor(data1 / 256) ~= HEADER then return end
    local list = callbacks[data1 % 256]
    if not list then return end
    for i = 1, #list do
        pcall(list[i], unitTag, ...)
    end
end

function L:StartGroupChannel()
    if started then return authKey ~= nil, holder end
    started = true
    if rawget(_G, OTHER_LIBRARY) ~= nil then
        holder = OTHER_LIBRARY
        return false, holder
    end
    if type(RegisterForGroupAddOnDataBroadcastAuthKey) ~= "function" then
        return false, nil
    end
    local key, registeredName = RegisterForGroupAddOnDataBroadcastAuthKey(L.name)
    if key then
        authKey = key
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_ADD_ON_DATA_RECEIVED, OnReceived)
    else
        holder = registeredName
    end
    return authKey ~= nil, holder
end

function L:IsGroupChannelReady()
    return authKey ~= nil
end

function L:GetGroupChannelHolder()
    return holder
end

function L:RegisterGroupMessage(id, callback)
    id = math.floor(tonumber(id) or 0)
    if id < 1 or id > MAX_ID or type(callback) ~= "function" then return false end
    callbacks[id] = callbacks[id] or {}
    local list = callbacks[id]
    list[#list + 1] = callback
    return true
end

function L:SendGroupMessage(id, ...)
    if not authKey or not IsUnitGrouped("player") then return false end
    id = math.floor(tonumber(id) or 0)
    if id < 1 or id > MAX_ID then return false end
    local values = {}
    for i = 1, MAX_VALUES do
        values[i] = Clean((select(i, ...)))
    end
    if not queue[id] then order[#order + 1] = id end
    queue[id] = values
    StartFlush()
    return true
end

function L:SendGroupMessageInOrder(id, ...)
    if not authKey or not IsUnitGrouped("player") then return false end
    id = math.floor(tonumber(id) or 0)
    if id < 1 or id > MAX_ID then return false end
    local entry = { id = id }
    for i = 1, MAX_VALUES do
        entry[i] = Clean((select(i, ...)))
    end
    stream[#stream + 1] = entry
    StartFlush()
    return true
end

function L:GetGroupMessagesWaiting()
    return #stream + #order
end
