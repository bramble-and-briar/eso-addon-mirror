--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/State.lua -- 五态判定

    ══════════════════════════════════════════════════════════════
    五种状态
    ══════════════════════════════════════════════════════════════

        1  PENDING_DIG       待挖掘      已占卜，可去挖
        2  PENDING_SCRY      待占卜      有线索，未占卜
        3  BASIC            基础古物    不需要线索就能挖
        4  DUG               已挖过      挖过，当前没线索
        5  NEVER_DUG         未挖过      从没挖过，也没线索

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

State.PENDING_DIG     = 1
State.PENDING_SCRY    = 2
State.BASIC  = 3
State.DUG             = 4
State.NEVER_DUG       = 5

--- 排序优先级：数字越小越靠前
State.PRIORITY = {
    [State.PENDING_DIG]    = 1,
    [State.PENDING_SCRY]   = 2,
    [State.BASIC] = 3,
    [State.DUG]            = 4,
    [State.NEVER_DUG]      = 5,
}

------------------------------------------------------------
-- 判定
------------------------------------------------------------

--- 判定一条古物的状态。
---
--- @param rec table Scanner 产出的记录
--- @return number 状态常量
function State.Get(rec)
    if type(rec) ~= "table" then return State.NEVER_DUG end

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
        return State.PENDING_DIG
    end

    -- ── 有线索但还没占卜 ──
    if haveLead then
        return State.PENDING_SCRY
    end

    -- ── 没线索：看挖过没 ──
    if recovered > 0 then
        return State.DUG
    end

    return State.NEVER_DUG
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
    if state == State.PENDING_DIG then
        return { color = "E58B27", nameKey = "LEADS_STATE_PENDING_DIG" }
    elseif state == State.PENDING_SCRY then
        return { color = "3A92FF", nameKey = "LEADS_STATE_PENDING_SCRY" }
    elseif state == State.BASIC then
        return { color = "2DC50E", nameKey = "LEADS_STATE_BASIC" }
    elseif state == State.DUG then
        return { color = "A0A0A0", nameKey = "LEADS_STATE_DUG" }
    end
    return { color = "707070", nameKey = "LEADS_STATE_NEVER_DUG" }
end
