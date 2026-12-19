--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Zones.lua -- 可考古区域清单

    ══════════════════════════════════════════════════════════════
    为什么不能直接用扫描结果里的区域
    ══════════════════════════════════════════════════════════════

    扫描结果里只有"有古物的区域"，但玩家可能想筛一个当前没扫到
    古物的区域。而且区域清单需要稳定的顺序（按名称排序）。

    ══════════════════════════════════════════════════════════════
    哪些区域算"可考古"
    ══════════════════════════════════════════════════════════════

    直接从扫描结果收集 zoneId 就够了：

        古物只存在于可考古区域，
        所以"扫描结果里出现过的 zoneId"天然就是可考古区域集合。

    这样不需要硬编码任何区域 ID，游戏新增地图自动包含，
    也不会混进地下城 / 试炼 / PvP 这些没有古物的区域。

    ══════════════════════════════════════════════════════════════
    "当前区域"的解析
    ══════════════════════════════════════════════════════════════

    古物的 GetAntiquityZoneId 返回的可能是子区域（比如某城市的某个区），
    而玩家当前所在的区域也要上溯到根，两者才能对上。

    例：玩家在"阿蒂姆"，古物的 zoneId 也是"阿蒂姆"，
    但阿蒂姆的父区域是"夏暮岛"。这里统一上溯到根区域比较。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads
local Utils = Addon.Core.utils

local Zones = {}
M.RegisterModule("zones", Zones)

--- 直接调用游戏 API。
---
--- API 不存在时返回 nil（调用方有默认值兜底），
--- 存在时直接调用——参数问题和返回值问题应当暴露出来，
--- 而不是被 pcall 静默吞掉。
local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    return fn(...)
end

------------------------------------------------------------
-- 当前区域
------------------------------------------------------------

--- 取玩家当前所在区域的根 ID。
---
--- 沿 GetParentZoneId 一路上溯，直到父区域等于自己。
---
--- @return number|nil
function Zones.GetCurrentRootZoneId()
    -- 优先用玩家当前所在区域
    --
    -- GetCurrentMapZoneIndex 只在【打开地图】时才有值，
    -- 不在地图界面时返回 nil，会让「当前区域」筛选筛掉所有记录
    -- （这就是必须手动点「全部区域」才出数据的原因）。
    --
    -- GetUnitZoneIndex("player") 随时可用，是玩家真实所在地。
    local zoneIndex = SafeCall(GetUnitZoneIndex, "player")
    if not zoneIndex then
        zoneIndex = SafeCall(GetCurrentMapZoneIndex)
    end
    if not zoneIndex then return nil end

    local zoneId = SafeCall(GetZoneId, zoneIndex)
    if not zoneId then return nil end

    -- 上溯到根，最多 10 层防死循环
    for _ = 1, 10 do
        local parent = SafeCall(GetParentZoneId, zoneId)
        if not parent or parent == zoneId then break end
        zoneId = parent
    end

    return zoneId
end

--- 把任意 zoneId 上溯到根区域。
---
--- @param zoneId number
--- @return number
function Zones.ToRoot(zoneId)
    if type(zoneId) ~= "number" then return zoneId end

    local current = zoneId
    for _ = 1, 10 do
        local parent = SafeCall(GetParentZoneId, current)
        if not parent or parent == current then break end
        current = parent
    end
    return current
end

------------------------------------------------------------
-- 区域清单
------------------------------------------------------------

local cache = { list = nil, dirty = true }

--- 从扫描结果收集所有可考古区域。
---
--- @param records table Scanner.GetRecords() 的结果
--- @return table 数组，每项 { zoneId = number, name = string }
function Zones.BuildList(records)
    if type(records) ~= "table" then return {} end

    local seen = {}
    local list = {}

    for _, rec in ipairs(records) do
        local zid = rec.zoneId
        if type(zid) == "number" and zid > 0 and not seen[zid] then
            seen[zid] = true

            local name = SafeCall(GetZoneNameById, zid)
            if type(name) ~= "string" or name == "" then
                name = "?"
            end

            list[#list + 1] = { zoneId = zid, name = name }
        end
    end

    -- 按名称排序
    --
    -- ESO 的字符串 < 是 locale-aware 的（内部走 strcoll），
    -- 中文客户端下会自动按拼音排，不需要额外做拼音表。
    table.sort(list, function(a, b)
        return a.name < b.name
    end)

    return list
end

--- 取区域清单（带缓存）。
---
--- @param records table Scanner.GetRecords() 的结果
--- @return table
function Zones.GetList(records)
    -- 没传数据时不走缓存
    --
    -- 之前的问题：第一次展开下拉时 S.allRecords 还是 nil，
    -- BuildList(nil) 返回空表，然后被缓存下来（dirty=false）。
    -- 之后即使数据加载好了，缓存也不会失效，
    -- 所以「全部区域 / 当前区域」之外一个区域都不显示，
    -- 必须手动点一次「全部区域」触发重建才出来。
    --
    -- 现在：records 为空就直接返回空表，不写缓存。
    if type(records) ~= "table" or #records == 0 then
        return {}
    end

    if cache.dirty or not cache.list then
        cache.list = Zones.BuildList(records)
        cache.dirty = false
    end
    return cache.list
end

--- 标记缓存失效。
function Zones.Invalidate()
    cache.dirty = true
end

function Zones.Initialize()
    cache.dirty = true
    cache.list  = nil
end

------------------------------------------------------------
-- 区域名查询
------------------------------------------------------------

------------------------------------------------------------
-- 古物 ID 兜底
--
-- 极少数古物的 GetAntiquityZoneId 返回 0（拿不到区域），
-- 这些古物不属于任何常规可考古区域，通常绑定在特定地点或阵营剧情上。
-- 这里按【古物 ID】硬编码兜底，ID 与客户端语言无关。
--
-- 新增条目只需在表里加一行：
--     [古物ID] = "本地化键名",
------------------------------------------------------------

Zones.ANTIQUITY_ZONE_OVERRIDES = {
    -- 103 = 加布里埃尔的证明之瓶
    --   考古初始任务奖励，位于西天际的古文物协会，
    --   GetAntiquityZoneId 对它返回 0。
    [103] = "LEADS_ZONE_WESTERN_SKYRIM_CIRCLE",
}

--- 按古物 ID 取兜底区域名。
---
--- @param antiquityId number
--- @return string|nil 本地化后的区域名；无兜底时返回 nil
function Zones.GetZoneOverride(antiquityId)
    if type(antiquityId) ~= "number" then return nil end

    local key = Zones.ANTIQUITY_ZONE_OVERRIDES[antiquityId]
    if not key then return nil end

    local name = Utils.GetString(key)
    -- GetString 找不到键时会回退成键名本身，判一下避免显示键名
    if type(name) == "string" and name ~= "" and name ~= key then
        return name
    end
    return nil
end

--- 取区域显示名。
---
--- @param zoneId number
--- @param antiquityId number|nil 传入时会先查 ID 兜底
--- @return string
function Zones.GetName(zoneId, antiquityId)
    -- zoneId 无效时先看古物 ID 兜底
    if type(zoneId) ~= "number" or zoneId <= 0 then
        local override = Zones.GetZoneOverride(antiquityId)
        if override then return override end
        return Utils.GetString("LEADS_ZONE_UNKNOWN")
    end

    local name = SafeCall(GetZoneNameById, zoneId)
    if type(name) == "string" and name ~= "" then return name end

    -- zoneId 有效但查不到名字，也走兜底
    local override = Zones.GetZoneOverride(antiquityId)
    if override then return override end

    return Utils.GetString("LEADS_ZONE_UNKNOWN")
end
