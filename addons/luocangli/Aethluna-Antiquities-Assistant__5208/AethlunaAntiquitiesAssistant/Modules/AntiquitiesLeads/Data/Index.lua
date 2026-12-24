--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Index.lua -- 增强记录构建

    ══════════════════════════════════════════════════════════════
    职责
    ══════════════════════════════════════════════════════════════

    Scanner 只取原始 API 数据。这里在原始数据上补算派生字段：

        state        六态判定结果
        typeKey      类型稳定标识（筛选比较用）
        typeName     类型本地化名（显示用）
        zoneName     区域名
        expiryTier   到期档位 id
        remaining    当前剩余秒数（每次刷新现算）

    派生字段和原始记录合并成"增强记录"，供筛选、排序、渲染使用。

    ══════════════════════════════════════════════════════════════
    为什么派生字段不缓存
    ══════════════════════════════════════════════════════════════

    state / typeKey / typeName / zoneName 都是静态的，缓存没问题。

    remaining 每秒都在变，必须现算。expiryTier 依赖 remaining，
    所以也要现算。

    实现上：静态派生字段在 Scanner 缓存失效时重建一次，
    remaining / expiryTier 每次 Build 时重算。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Index = {}
M.RegisterModule("index", Index)

------------------------------------------------------------
-- 构建增强记录
------------------------------------------------------------

--- 把原始记录增强成带派生字段的记录。
---
--- @param records table Scanner 产出的原始记录
--- @return table 增强后的记录数组
function Index.Build(records)
    local result = {}

    if type(records) ~= "table" then return result end

    -- 先算类型：既用于记录展示，也用于识别每个区域的起始古物。
    -- 提前算好可避免 BuildZoneStarters 再重复调用一遍 Type.Get。
    local typeKeys, typeNames = {}, {}
    for _, rec in ipairs(records) do
        local typeKey, typeName = M.type.Get(rec.id, rec.setId, rec.setName)
        typeKeys[rec] = typeKey
        typeNames[rec] = typeName
    end

    local setMinRecovered = M.state.BuildSetMinRecovered(records)
    local basicIds = M.state.BuildBasicIds(records, typeKeys)

    for _, rec in ipairs(records) do
        -- 状态
        local state = M.state.Get(rec, setMinRecovered, basicIds)

        -- 类型（套装直接用记录里的 setName，避免重复查询）
        local typeKey = typeKeys[rec]
        local typeName = typeNames[rec]

        -- 区域名
        -- 传 rec.id：zoneId 拿不到时按古物 ID 兜底（如 103 加布里埃尔的证明之瓶）
        local zoneName = M.zones.GetName(rec.zoneId, rec.id)

        -- 剩余时间与档位（现算）
        local remaining = M.expiry.GetRemaining(rec)
        local tier = M.expiry.GetTier(remaining)

        local enriched = {
            -- 原始字段
            id          = rec.id,
            name        = rec.name,
            zoneId      = rec.zoneId,
            quality     = rec.quality,
            setId       = rec.setId,
            setName     = rec.setName,
            isSet       = rec.isSet,
            haveLead    = rec.haveLead,
            goals       = rec.goals,
            recovered   = rec.recovered,
            repeatable  = rec.repeatable,
            loreTotal   = rec.loreTotal,
            loreGot     = rec.loreGot,
            ttl         = rec.ttl,
            scannedAt   = rec.scannedAt,

            -- 派生字段
            state       = state,
            stateInfo   = M.state.GetDisplay(state),
            typeKey     = typeKey,
            typeName    = typeName,
            zoneName    = zoneName,
            remaining   = remaining,
            expiryTier  = tier and tier.id or nil,
            expiryColor = tier and tier.color or nil,

            -- ── 排序专用字段 ──
            --
            -- ZO_TableOrderingFunction 按字段名取值，
            -- 字段名必须和 XML 表头的排序键（ZO_SortHeader_Initialize 第 3 参）
            -- 完全一致，否则取到 nil 会导致排序无效。
            --
            -- 表头排序键：name / state / settype / zone / time
            --
            -- state 用 stateRank 而不是 state 本身：
            --   状态编号不是显示优先级；顺序是「待挖 → 待占 → 基础 → 套装未齐 → 已挖 → 未挖」，
            --   直接按编号排会和预期不符。stateRank 是优先级数字，
            --   这样状态列也能走 ZO_TableOrderingFunction（自动支持正反排序）。
            stateRank   = M.state.PRIORITY[state] or 99,
            settype     = typeName,
            zone        = zoneName,

            -- time 只是给 ZO_TableOrderingFunction 兜底用的。
            -- 实际排序走 Window.lua 里针对 time 的自定义分支：
            -- 「无到期」要永远排最后，而这里用 999999999 填充在反序时会跑到最前。
            time        = remaining or 999999999,
        }

        result[#result + 1] = enriched
    end

    return result
end

--- 取全部增强记录。
---
--- @return table
function Index.GetAll()
    local records = M.scanner.GetRecords()
    return Index.Build(records)
end

------------------------------------------------------------
-- 统计
------------------------------------------------------------

--- 按状态统计数量。
---
--- @param records table 增强记录
--- @return table { [state] = count }
function Index.CountByState(records)
    local counts = {}

    if type(records) ~= "table" then return counts end

    for _, rec in ipairs(records) do
        counts[rec.state] = (counts[rec.state] or 0) + 1
    end

    return counts
end
