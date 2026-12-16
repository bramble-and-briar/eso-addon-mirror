--[[
    Aethluna Antiquities Assistant
    Data/Index.lua -- 空间索引（均匀网格），供地图/罗盘/3D 渲染快速查询

    均匀网格空间索引：
      - 每 100 米一个格子，40 x 40 共 1600 格
      - 近邻查询只扫周围 3x3 或 (2r+1)^2 格，避免 O(n^2)
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap

local Index = {}
M.RegisterModule("index", Index)

local CallbackManager = Addon.Core.callbackManager
local Events          = Addon.Core.events

Index.DIVISION_WIDTH = 100
Index.NUM_DIVISIONS  = 40
Index.TOTAL_DIVISIONS = Index.NUM_DIVISIONS * Index.NUM_DIVISIONS

function Index.Initialize()
    Index.maps = {}   -- [mapName] = { records = {...}, divisions = { [idx] = {record,...} } }

    CallbackManager.RegisterForEvent(Events.RECORD_ADDED, function(_, mapName)
        Index.Invalidate(mapName)
    end)
    CallbackManager.RegisterForEvent(Events.RECORD_UPDATED, function(_, mapName)
        Index.Invalidate(mapName)
    end)
    CallbackManager.RegisterForEvent(Events.RECORD_DELETED, function(_, mapName)
        Index.Invalidate(mapName)
    end)
    CallbackManager.RegisterForEvent(Events.DATA_CLEARED, function(_, mapName)
        if mapName then
            Index.maps[mapName] = nil
        else
            Index.maps = {}
        end
    end)
    CallbackManager.RegisterForEvent(Events.SETTING_CHANGED, function(_, setting)
        if setting == "showMergedData" or setting == "dedupeRadius" then
            Index.Invalidate()
        end
    end)
end

function Index.Invalidate(mapName)
    -- 防御：Storage 可能在 Index.Initialize 之前就调用这里
    -- （LoadMergedData 早于模块初始化顺序），
    -- 此时 maps 还不存在，先补一个空表再操作。
    if type(Index.maps) ~= "table" then
        Index.maps = {}
    end

    if mapName then
        Index.maps[mapName] = nil
    else
        Index.maps = {}
    end
end

function Index.Rebuild()
    Index.maps = {}
end

local function DivisionIndex(x, y)
    local divX = math.floor(x / Index.DIVISION_WIDTH)
    local divY = math.floor(y / Index.DIVISION_WIDTH)
    local index = (divX + divY * Index.NUM_DIVISIONS) % Index.TOTAL_DIVISIONS
    return index, divX, divY
end

--- 取某张地图的索引表（按需构建）
function Index.GetMapIndex(mapName)
    if not mapName then return nil end

    local entry = Index.maps[mapName]
    if entry then return entry end

    local records = M.storage.GetRecords(mapName)
    if not records or #records == 0 then
        entry = { records = {}, divisions = {} }
        Index.maps[mapName] = entry
        return entry
    end

    local divisions = {}
    for _, record in ipairs(records) do
        local index = DivisionIndex(record.x, record.y)
        local bucket = divisions[index]
        if not bucket then
            bucket = {}
            divisions[index] = bucket
        end
        table.insert(bucket, record)
    end

    entry = { records = records, divisions = divisions }
    Index.maps[mapName] = entry
    return entry
end

--- 遍历半径内的记录
--- @param mapName string
--- @param x number 中心点
--- @param y number 中心点
--- @param radius number 半径（米）
--- @param callback function(record, distance)
function Index.ForRecordsInRange(mapName, x, y, radius, callback)
    local entry = Index.GetMapIndex(mapName)
    if not entry then return end

    local centerIndex, divX, divY = DivisionIndex(x, y)
    local range = math.ceil(radius / Index.DIVISION_WIDTH)
    local radiusSq = radius * radius

    for i = divX - range, divX + range do
        for j = divY - range, divY + range do
            local index = (i + j * Index.NUM_DIVISIONS) % Index.TOTAL_DIVISIONS
            local bucket = entry.divisions[index]
            if bucket then
                for _, record in ipairs(bucket) do
                    local dx = record.x - x
                    local dy = record.y - y
                    local distSq = dx * dx + dy * dy
                    if distSq <= radiusSq then
                        callback(record, math.sqrt(distSq))
                    end
                end
            end
        end
    end
end

--- 遍历某张地图的全部记录
function Index.ForAllRecords(mapName, callback)
    local entry = Index.GetMapIndex(mapName)
    if not entry then return end
    for _, record in ipairs(entry.records) do
        callback(record)
    end
end