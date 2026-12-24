--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/State.lua -- 六态判定

    ══════════════════════════════════════════════════════════════
    六种状态
    ══════════════════════════════════════════════════════════════

        1  PENDING_EXCAVATION       待挖掘      已占卜，可去挖
        2  PENDING_SCRY      待占卜      有线索，未占卜
        3  BASIC            基础古物    区域起始古物；非待挖掘时归入此档
        4  EXCAVATED               已挖过      挖过，当前没线索
        5  NEVER_EXCAVATED         未挖过      从没挖过，也没线索
        6  EXCAVATED_SET_PENDING   已挖·套装未齐  套装件，挖掘次数高于同套装中至少一件其他部件，当前没线索

    ══════════════════════════════════════════════════════════════
    判定优先级
    ══════════════════════════════════════════════════════════════

    goals > 0 必须最先判断：

        已占卜意味着挖掘点已经标好，下一步就是去挖，
        不管有没有线索都属于"待挖掘"。

    HaveLead 优先于 recovered：

        可重复的古物挖过之后又拿到新线索时，
        recovered > 0 和 haveLead = true 会同时成立。
        这时应该算"有线索"（状态 2），而不是"已挖过"。

    ══════════════════════════════════════════════════════════════
    关于 IsAntiquityRepeatable
    ══════════════════════════════════════════════════════════════

    API 对少数古物返回的值不准确。

    可以修正的方向：挖过不止一次 → 必然是可重复的。
    反向（说可重复但实际不可）无法从 API 判断。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local State = {}
M.RegisterModule("state", State)

------------------------------------------------------------
-- 状态常量
------------------------------------------------------------

State.PENDING_EXCAVATION     = 1
State.PENDING_SCRY    = 2
State.BASIC  = 3
State.EXCAVATED             = 4
State.NEVER_EXCAVATED       = 5
-- 新状态使用新编号，避免影响已保存的筛选状态（筛选按数字存）
State.EXCAVATED_SET_PENDING = 6

--- 排序优先级：数字越小越靠前
State.PRIORITY = {
    [State.PENDING_EXCAVATION]    = 1,
    [State.PENDING_SCRY]   = 2,
    [State.BASIC] = 3,
    [State.EXCAVATED_SET_PENDING] = 4,
    [State.EXCAVATED]            = 5,
    [State.NEVER_EXCAVATED]      = 6,
}

--- 区域起始古物判定用的类型/品质常量。
--- 对应 Type.SINGLE_TYPES 里的财宝类型（item:56）和绿色品质（1）。
State.STARTER_TYPE_KEY = "item:56"
State.STARTER_QUALITY  = 1

--- 基础古物动态修复表（按 ID 维护）。
---
--- 最终基础古物 ID 表 = 游戏内满足区域起始古物规则的 ID
---                      - BASIC_EXCLUDE_IDS + BASIC_SUPPLEMENT_IDS
---
--- 排除表：满足规则，但不想算基础古物的 ID。
State.BASIC_EXCLUDE_IDS = {
    -- [123] = true,
}

--- 补充表：不满足规则，但想算基础古物的 ID。
State.BASIC_SUPPLEMENT_IDS = {
    [751] = true,
    -- [456] = true,
}

------------------------------------------------------------
-- 判定
------------------------------------------------------------

--- 统计每个套装内的最低挖掘次数。
---
--- “已挖·套装未齐”采用 B 规则：同一套装内，只要某件的挖掘次数
--- 高于至少一件其他部件（即高于套装最低值）就算。
---
--- @param records table
--- @return table [setId] = minRecovered
function State.BuildSetMinRecovered(records)
    local minBySet = {}
    if type(records) ~= "table" then return minBySet end

    for _, rec in ipairs(records) do
        if type(rec) == "table" and rec.isSet
           and type(rec.setId) == "number" and rec.setId > 0 then
            local r = tonumber(rec.recovered) or 0
            local m = minBySet[rec.setId]
            if m == nil or r < m then
                minBySet[rec.setId] = r
            end
        end
    end

    return minBySet
end

--- 统计每个区域的起始古物。
---
--- 规则：同一区域里，类型为财宝、品质为绿色、ID 最小的古物
--- 视作该区域的起始古物。
---
--- @param records table Scanner 产出的记录
--- @param typeKeys table|nil [rec] = typeKey；不传时现查 Type.Get
--- @return table [zoneId] = 起始古物 ID
function State.BuildZoneStarters(records, typeKeys)
    local starters = {}
    if type(records) ~= "table" then return starters end

    for _, rec in ipairs(records) do
        if type(rec) == "table"
           and type(rec.zoneId) == "number" and rec.zoneId > 0
           and type(rec.id) == "number"
           and rec.quality == State.STARTER_QUALITY then
            local typeKey = typeKeys and typeKeys[rec]
            if typeKey == nil and M.type and type(M.type.Get) == "function" then
                typeKey = M.type.Get(rec.id, rec.setId, rec.setName)
            end

            if typeKey == State.STARTER_TYPE_KEY then
                local current = starters[rec.zoneId]
                if current == nil or rec.id < current then
                    starters[rec.zoneId] = rec.id
                end
            end
        end
    end

    return starters
end

--- 计算最终的基础古物 ID 表。
---
--- 最终表 = 游戏内满足区域起始古物规则的 ID
---          - 排除表 + 补充表
---
--- 结果会缓存到 State.basicIds，供 State.IsBasic(id) 使用。
---
--- @param records table Scanner 产出的记录
--- @param typeKeys table|nil [rec] = typeKey；不传时现查 Type.Get
--- @return table [id] = true
function State.BuildBasicIds(records, typeKeys)
    local starters = State.BuildZoneStarters(records, typeKeys)
    local basicIds = {}

    for _, id in pairs(starters) do
        if not State.BASIC_EXCLUDE_IDS[id] then
            basicIds[id] = true
        end
    end

    for id, enabled in pairs(State.BASIC_SUPPLEMENT_IDS) do
        if enabled then
            basicIds[id] = true
        end
    end

    State.basicIds = basicIds
    return basicIds
end

--- 判断某个古物 ID 是否属于最终的基础古物表。
---
--- @param id number 古物 ID
--- @param basicIds table|nil 可选的最终基础古物表；不传时用最近一次 BuildBasicIds 的结果
--- @return boolean
function State.IsBasic(id, basicIds)
    if type(id) ~= "number" then return false end
    basicIds = basicIds or State.basicIds
    return basicIds ~= nil and basicIds[id] == true
end

--- 判定一条古物的状态。
---
--- @param rec table Scanner 产出的记录
--- @param setMinRecovered table|nil State.BuildSetMinRecovered 的结果
---        不传时无法判断“已挖·套装未齐”，套装件按普通已挖过处理
--- @param basicIds table|nil State.BuildBasicIds 的结果
--- @return number 状态常量
function State.Get(rec, setMinRecovered, basicIds)
    if type(rec) ~= "table" then return State.NEVER_EXCAVATED end

    local haveLead   = rec.haveLead
    local goals      = rec.goals     or 0
    local recovered  = rec.recovered or 0

    -- ── 已占卜：不管有没有线索，都是待挖掘 ──
    --
    -- goals > 0 表示已经占卜出挖掘点了，下一步就是去挖。
    -- 这个判断要放在最前面：
    --   基础古物常常「没有线索但已经占卜」，
    --   如果先判 haveLead，这类会被错判成已挖过/未挖过。
    if goals > 0 then
        return State.PENDING_EXCAVATION
    end

    -- ── 基础古物：只要不是待挖掘，都归入基础古物 ──
    if basicIds ~= nil and State.IsBasic(rec.id, basicIds) then
        return State.BASIC
    end

    -- ── 有线索但还没占卜 ──
    if haveLead then
        return State.PENDING_SCRY
    end

    -- ── 没线索：看挖过没 ──
    if recovered > 0 then
        -- B 规则：套装件只要挖掘次数高于套装内至少一件其他部件，
        -- 就说明它领先于套装进度，正在等待其余部件。
        if rec.isSet and type(rec.setId) == "number" and rec.setId > 0
           and type(setMinRecovered) == "table" then
            local minRecovered = setMinRecovered[rec.setId]
            if minRecovered ~= nil and recovered > minRecovered then
                return State.EXCAVATED_SET_PENDING
            end
        end
        return State.EXCAVATED
    end

    return State.NEVER_EXCAVATED
end

--- 修正 IsAntiquityRepeatable 的反向错误。
---
--- ZOS 偶尔对"实际可重复"的古物返回 false。
--- 挖过不止一次就是铁证，直接改判。
---
--- @param rec table Scanner 产出的记录
--- @return boolean
function State.IsRepeatable(rec)
    if type(rec) ~= "table" then return false end
    if rec.repeatable then return true end

    -- 挖过多次 → 必然是重复的
    if (rec.recovered or 0) > 1 then return true end

    return false
end

------------------------------------------------------------
-- 显示用的元数据
------------------------------------------------------------

--- 状态显示信息。
---
--- @param state number 状态常量
--- @return table { color = string, nameKey = string }
function State.GetDisplay(state)
    if state == State.PENDING_EXCAVATION then
        return { color = "EECA2A", nameKey = "LEADS_STATE_PENDING_EXCAVATION" }
    elseif state == State.PENDING_SCRY then
        return { color = "A02EF7", nameKey = "LEADS_STATE_PENDING_SCRY" }
    elseif state == State.BASIC then
        return { color = "3A92FF", nameKey = "LEADS_STATE_BASIC" }
    elseif state == State.EXCAVATED_SET_PENDING then
        return { color = "2DC50E", nameKey = "LEADS_STATE_EXCAVATED_SET_PENDING" }
    elseif state == State.EXCAVATED then
        return { color = "FFFFFF", nameKey = "LEADS_STATE_EXCAVATED" }
    end
    return { color = "707070", nameKey = "LEADS_STATE_NEVER_EXCAVATED" }
end
