--[[
    Aethluna Antiquities Assistant
    Core/Callback.lua -- 轻量事件总线
--]]

local Addon = AethlunaAA
------------------------------------------------------------
-- 事件总线
--
-- 挂在 Addon.Core 下，未来各模块共用同一套事件机制。
-- 模块自己的事件用带前缀的名字（如 "AM_RECORD_ADDED"）避免冲突。
------------------------------------------------------------
local Events          = {}
local CallbackManager = {}

Addon.Core.events          = Events
Addon.Core.callbackManager = CallbackManager

local lastEventId = 0

local function AddEvent(eventName)
    lastEventId = lastEventId + 1
    Events[eventName] = lastEventId
    CallbackManager[lastEventId] = {}
end

-- 数据变更
AddEvent("RECORD_ADDED")
AddEvent("RECORD_UPDATED")
AddEvent("RECORD_DELETED")
AddEvent("DATA_CLEARED")
AddEvent("MERGED_DATA_LOADED")

-- 设置变更
AddEvent("SETTING_CHANGED")

-- 地图/显示
AddEvent("MAP_CHANGED")
AddEvent("MAP_MODE_CHANGED")
AddEvent("PIN_FILTER_CHANGED")

-- 检测
AddEvent("EXCAVATION_STARTED")
AddEvent("EXCAVATION_ENDED")

-- 古物线索
--
-- LEAD_ACQUIRED  拿到新线索（由古物线索模块监听游戏事件后转发）
-- ZONE_CHANGED   玩家换了地图/区域
AddEvent("LEAD_ACQUIRED")
AddEvent("ZONE_CHANGED")

CallbackManager.callbacks = CallbackManager

function CallbackManager.RegisterCallback(event, callback)
    assert(event, "AAA callback: event is nil")
    assert(callback, "AAA callback: callback is nil")
    local list = CallbackManager[event]
    if not list then return false end
    for _, entry in ipairs(list) do
        if entry == callback then return true end
    end
    table.insert(list, callback)
    return true
end

function CallbackManager.UnregisterCallback(event, callback)
    local list = CallbackManager[event]
    if not list then return false end
    for index, entry in ipairs(list) do
        if entry == callback then
            table.remove(list, index)
            return true
        end
    end
    return false
end

function CallbackManager.FireCallbacks(event, ...)
    local list = CallbackManager[event]
    if not list then return end
    -- 逆序遍历，允许回调在内部注销自身
    for index = #list, 1, -1 do
        local callback = list[index]
        if callback then
            local ok, err = pcall(callback, event, ...)
            if not ok then
                d(string.format("|cff5555AAA callback error [%s]: %s|r", tostring(event), tostring(err)))
            end
        end
    end
end

-- 别名，便于习惯 EVENT_MANAGER 风格
CallbackManager.RegisterForEvent = CallbackManager.RegisterCallback