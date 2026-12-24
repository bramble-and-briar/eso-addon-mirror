--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Filter.lua -- 五维筛选与排序

    ══════════════════════════════════════════════════════════════
    筛选模型
    ══════════════════════════════════════════════════════════════

    五个筛选项，各自独立：

        区域      全部区域 / 当前区域 / 具体区域（多选）
        品质      全部品质 / 具体品质（多选）
        类型      全部类型 / 具体类型（多选）
        状态      全部状态 / 具体状态（多选）
        到期      全部时间 / 具体档位（多选）

    筛选结果 = 五个条件同时满足（交集）

    每个筛选项内部是多选，彼此是并集。

    ══════════════════════════════════════════════════════════════
    互斥规则
    ══════════════════════════════════════════════════════════════

    所有维度统一："全部XX" 与其他选项互斥：
        勾"全部"   → 清空其他
        勾其他     → 取消"全部"

    区域维度有三类，三者完全互斥：
        全部区域 / 当前区域 / 具体区域（可多选）
    任意时刻只有一类生效。

    ══════════════════════════════════════════════════════════════
    筛选状态的数据结构
    ══════════════════════════════════════════════════════════════

        filters = {
            zoneAll     = false,          -- 全部区域
            zoneCurrent = true,           -- 当前区域（默认）
            zones       = { [zoneId] = true },   -- 具体区域
            qualityAll  = true,
            qualities   = { [0] = true, ... },
            typeAll     = true,
            types       = { ["item:61"] = true, ... },
            stateAll    = true,
            states      = { [1] = true, ... },
            expiryAll   = true,
            expiries    = { [1] = true, ... },
        }

    全部区域/当前区域/具体区域 三者是"区域维度"的三种表达，
    只要任一表达能命中就通过。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Filter = {}
M.RegisterModule("filter", Filter)

------------------------------------------------------------
-- 新建筛选状态
------------------------------------------------------------

--- 创建默认筛选状态。
---
--- 默认值：
---     区域     当前区域
---     品质     全部
---     类型     全部
---     状态     全部
---     到期     全部
---
--- @return table
function Filter.NewState()
    return {
        zoneAll     = false,
        zoneCurrent = true,
        zones       = {},

        qualityAll  = true,
        qualities   = {},

        typeAll     = true,
        types       = {},

        stateAll    = true,
        states      = {},

        expiryAll   = true,
        expiries    = {},

        -- 搜索关键词（空字符串 = 不限制）
        --
        -- 匹配规则见 PassesKeyword：
        --   古物名包含关键词，或
        --   古物是套装类且套装名包含关键词
        keyword     = "",
    }
end

------------------------------------------------------------
-- 置顶项互斥
------------------------------------------------------------

--- 切换"全部XX"。
---
--- 勾上时清空同维度的其他选项。
function Filter.ToggleAll(filters, dimension, on)
    if dimension == "zone" then
        filters.zoneAll     = on
        filters.zoneCurrent = false
        filters.zones       = {}
    elseif dimension == "quality" then
        filters.qualityAll = on
        filters.qualities  = {}
    elseif dimension == "type" then
        filters.typeAll = on
        filters.types   = {}
    elseif dimension == "state" then
        filters.stateAll = on
        filters.states   = {}
    elseif dimension == "expiry" then
        filters.expiryAll = on
        filters.expiries  = {}
    end
end

--- 切换"当前区域"。
---
--- 三类互斥：全部区域 / 当前区域 / 具体区域
---   勾当前区域 → 清空全部区域标记 + 清空具体区域列表
function Filter.ToggleCurrentZone(filters, on)
    filters.zoneCurrent = on
    if on then
        filters.zoneAll = false
        filters.zones   = {}
    elseif type(filters.zones) == "table" and next(filters.zones) ~= nil then
        -- 保留了具体区域选择时，当前区域只是取消，不切换到全部。
        filters.zoneAll = false
    else
        -- 取消当前区域且没有具体区域时，回退到全部区域，
        -- 否则界面会显示「全部区域」但列表为空。
        filters.zones = {}
        filters.zoneAll = true
    end
end

-----------------------------------------------------------
-- 取消最后一个选项时自动回到「全部」
--
-- 为什么需要：
--   取消某维度最后一个勾选后，如果只把该项置 nil，
--   状态会变成「全部=关 + 具体项=空」，
--   筛选结果为空（所有记录都不通过）。
--
--   但界面上按钮会因为「列表为空」而显示「全部XX」，
--   看起来像是已经回到全部，实际却什么都没显示 ——
--   玩家必须手动再点一次「全部XX」才能恢复。
--
--   所以在取消时检查：如果该维度已经空了，就把「全部」打开。
-----------------------------------------------------------

--- 某个维度是否还有具体选项被选中。
local function HasAny(t)
    for _ in pairs(t) do return true end
    return false
end

--- 切换一个具体区域。
---
--- 三类互斥：全部区域 / 当前区域 / 具体区域
---   勾具体区域 → 关掉全部区域 + 关掉当前区域
---   取消到空了 → 回到全部区域（避免界面显示全部、实际全空）
function Filter.ToggleZone(filters, zoneId, on)
    if on then
        filters.zoneAll     = false
        filters.zoneCurrent = false
        filters.zones[zoneId] = true
    else
        filters.zones[zoneId] = nil
        if not HasAny(filters.zones) then
            filters.zoneAll = true
        end
    end
end

--- 切换一个品质。
function Filter.ToggleQuality(filters, quality, on)
    if on then
        filters.qualityAll = false
        filters.qualities[quality] = true
    else
        filters.qualities[quality] = nil
        -- 取消到空了 → 回到「全部」
        if not HasAny(filters.qualities) then
            filters.qualityAll = true
        end
    end
end

--- 切换一个类型。
function Filter.ToggleType(filters, typeKey, on)
    if on then
        filters.typeAll = false
        filters.types[typeKey] = true
    else
        filters.types[typeKey] = nil
        if not HasAny(filters.types) then
            filters.typeAll = true
        end
    end
end

--- 切换一个状态。
function Filter.ToggleState(filters, state, on)
    if on then
        filters.stateAll = false
        filters.states[state] = true
    else
        filters.states[state] = nil
        if not HasAny(filters.states) then
            filters.stateAll = true
        end
    end
end

--- 切换一个到期档位。
function Filter.ToggleExpiry(filters, tierId, on)
    if on then
        filters.expiryAll = false
        filters.expiries[tierId] = true
    else
        filters.expiries[tierId] = nil
        if not HasAny(filters.expiries) then
            filters.expiryAll = true
        end
    end
end

------------------------------------------------------------
-- 筛选判定
------------------------------------------------------------

--- 区域维度是否通过。
local function PassesZone(filters, rec, currentZoneId)
    if filters.zoneAll then return true end

    -- 当前区域
    --
    -- ⚠ 拿不到当前区域 ID 时【不要】筛掉记录：
    --   那会让「当前区域」模式下界面全空，
    --   玩家必须手动点「全部区域」才能看到东西（这是之前的 bug）。
    --   拿不到就当作不限制。
    if filters.zoneCurrent then
        if not currentZoneId then return true end

        local recRoot = M.zones and M.zones.ToRoot(rec.zoneId) or rec.zoneId
        if recRoot == currentZoneId then return true end
    end

    -- 具体区域
    if filters.zones[rec.zoneId] then return true end

    return false
end

--- 品质维度是否通过。
local function PassesQuality(filters, rec)
    if filters.qualityAll then return true end
    return filters.qualities[rec.quality] == true
end

--- 类型维度是否通过。
local function PassesType(filters, rec)
    if filters.typeAll then return true end
    return filters.types[rec.typeKey] == true
end

--- 状态维度是否通过。
local function PassesState(filters, rec)
    if filters.stateAll then return true end
    return filters.states[rec.state] == true
end

--- 到期维度是否通过。
---
--- 没有线索的古物没有到期时间，只在"全部时间"下通过。
local function PassesExpiry(filters, rec)
    if filters.expiryAll then return true end
    if not rec.expiryTier then return false end
    return filters.expiries[rec.expiryTier] == true
end

------------------------------------------------------------
-- 应用筛选
------------------------------------------------------------

--- 对记录应用全部筛选条件。
---
--- 传入的 records 必须已经带好派生字段（state / typeKey / expiryTier）。
---
--- @param records table 已增强的记录数组
--- @param filters table 筛选状态
--- @return table 过滤后的数组
--- 关键词是否通过。
---
--- 匹配范围：
---   · 古物名包含关键词
---   · 古物属于套装类型时，套装名包含关键词
---
--- 不区分大小写；关键词为空时一律通过。
local function PassesKeyword(filters, rec)
    local kw = filters.keyword
    if type(kw) ~= "string" or kw == "" then return true end

    kw = kw:lower()

    local name = rec.name
    if type(name) == "string" and name:lower():find(kw, 1, true) then
        return true
    end

    -- 套装名只在套装类古物上匹配
    if rec.isSet and type(rec.setName) == "string"
       and rec.setName:lower():find(kw, 1, true) then
        return true
    end

    return false
end

function Filter.Apply(records, filters)
    local result = {}

    if type(records) ~= "table" or type(filters) ~= "table" then
        return result
    end

    local currentZoneId = nil
    if filters.zoneCurrent and M.zones then
        currentZoneId = M.zones.GetCurrentRootZoneId()
    end

    for _, rec in ipairs(records) do
        if PassesZone(filters, rec, currentZoneId)
           and PassesQuality(filters, rec)
           and PassesType(filters, rec)
           and PassesState(filters, rec)
           and PassesExpiry(filters, rec)
           and PassesKeyword(filters, rec) then
            result[#result + 1] = rec
        end
    end

    return result
end

------------------------------------------------------------
-- 排序
------------------------------------------------------------

--- 排序键定义。
Filter.SORT_KEYS = { "state", "name", "zone", "quality", "type" }

--- 按状态排序（默认）。
---
--- 优先级：待挖 → 待占 → 基础古物 → 已挖·套装未齐 → 已挖过 → 未挖过
--- 同状态内：有到期时间的按剩余时间升序，否则按品质降序。
local function SortByState(a, b)
    local pa = M.state.PRIORITY[a.state] or 99
    local pb = M.state.PRIORITY[b.state] or 99
    if pa ~= pb then return pa < pb end

    -- 都有到期时间：快的在前
    if a.remaining and b.remaining then
        if a.remaining ~= b.remaining then
            return a.remaining < b.remaining
        end
    elseif a.remaining then
        return true
    elseif b.remaining then
        return false
    end

    -- 品质高的在前
    if a.quality ~= b.quality then
        return a.quality > b.quality
    end

    -- 稳定兜底
    return a.id < b.id
end

--- 各排序键的比较函数。
local SORTERS = {
    state   = SortByState,
    name    = function(a, b) return a.name < b.name end,
    zone    = function(a, b)
        local za = a.zoneName or ""
        local zb = b.zoneName or ""
        if za ~= zb then return za < zb end
        return a.name < b.name
    end,
    quality = function(a, b)
        if a.quality ~= b.quality then return a.quality > b.quality end
        return a.name < b.name
    end,
    type    = function(a, b)
        local ta = a.typeName or ""
        local tb = b.typeName or ""
        if ta ~= tb then return ta < tb end
        return a.name < b.name
    end,
}

--- 对列表排序。
---
--- @param list table 记录数组
--- @param key string 排序键（state / name / zone / quality / type）
--- @param desc boolean 是否反向
function Filter.Sort(list, key, desc)
    local fn = SORTERS[key] or SORTERS.state

    if desc then
        table.sort(list, function(a, b) return fn(b, a) end)
    else
        table.sort(list, fn)
    end
end
