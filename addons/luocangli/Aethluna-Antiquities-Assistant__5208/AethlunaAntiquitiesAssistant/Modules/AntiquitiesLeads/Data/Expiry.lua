--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Expiry.lua -- 到期时间分档

    ══════════════════════════════════════════════════════════════
    六个档位
    ══════════════════════════════════════════════════════════════

        1  1 小时内      深红   CC0000
        2  1 天内        红     FF6666
        3  7 天内        橙     E58B27
        4  30 天内       黄     FFFF66
        5  90 天内       绿    2DC50E
        6  90 天以上     灰绿   8FBC8F

    颜色从深红到灰绿渐变，越接近过期颜色越警示。
    档位边界按实际使用习惯设定：1 小时 / 1 天 / 3 天 / 7 天 / 30 天 / 90 天。

    ══════════════════════════════════════════════════════════════
    统一使用
    ══════════════════════════════════════════════════════════════

    列表的剩余时间列、筛选项、设置面板下拉、切图提示，
    全部走这里的分档函数，保证颜色和档位判定完全一致。

    ══════════════════════════════════════════════════════════════
    剩余时间必须现算
    ══════════════════════════════════════════════════════════════

    扫描时存的是绝对过期时刻（expiresAt = 扫描时刻 + 剩余秒数），
    这里拿 过期时刻 - 当前时刻 现算，避免缓存下来的秒数越来越不准。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads
local Utils = Addon.Core.utils

local Expiry = {}
M.RegisterModule("expiry", Expiry)

------------------------------------------------------------
-- 档位定义
--
-- upper 是开区间上界（秒）。最后一个档位 upper = nil 表示无上限。
------------------------------------------------------------

Expiry.TIERS = {
    { id = 1, upper = 3600,      color = "CC0000", locKey = "LEADS_TIER_1H" },
    { id = 2, upper = 86400,     color = "FF6666", locKey = "LEADS_TIER_1D" },
    { id = 3, upper = 259200,    color = "FFA500", locKey = "LEADS_TIER_3D" },
    { id = 4, upper = 604800,    color = "E58B27", locKey = "LEADS_TIER_7D" },
    { id = 5, upper = 2592000,   color = "FFFF66", locKey = "LEADS_TIER_30D" },
    { id = 6, upper = 7776000,   color = "2DC50E", locKey = "LEADS_TIER_90D" },
    { id = 7, upper = nil,       color = "8FBC8F", locKey = "LEADS_TIER_90D_PLUS" },
}

--- 菜单里可选的档位（去掉 90 天内 / 90 天以上）。
---
--- 这两个档位在设置面板的下拉里不显示 —— 它们代表的时间跨度太长，
--- 作为「过期提示」的阈值没有实际意义。
--- 但列表的剩余时间列、筛选下拉、切图提示仍然用完整的 TIERS，
--- 所以这里单独维护一份「菜单可选」的子集。
Expiry.MENU_TIERS = {
    { id = 1, upper = 3600,    color = "CC0000", locKey = "LEADS_TIER_1H" },
    { id = 2, upper = 86400,   color = "FF6666", locKey = "LEADS_TIER_1D" },
    { id = 3, upper = 259200,  color = "FFA500", locKey = "LEADS_TIER_3D" },
    { id = 4, upper = 604800,  color = "E58B27", locKey = "LEADS_TIER_7D" },
    { id = 5, upper = 2592000, color = "FFFF66", locKey = "LEADS_TIER_30D" },
}

------------------------------------------------------------
-- 分档
------------------------------------------------------------

--- 根据剩余秒数取档位信息。
---
--- @param seconds number|nil 剩余秒数，nil 表示没有到期时间
--- @return table|nil 档位定义（含 id / color / locKey）
function Expiry.GetTier(seconds)
    if type(seconds) ~= "number" or seconds < 0 then return nil end

    for _, tier in ipairs(Expiry.TIERS) do
        if tier.upper == nil then return tier end
        if seconds < tier.upper then return tier end
    end

    return Expiry.TIERS[#Expiry.TIERS]
end

--- 根据档位 id 取档位定义。
function Expiry.GetTierById(tierId)
    for _, tier in ipairs(Expiry.TIERS) do
        if tier.id == tierId then return tier end
    end
    return nil
end

------------------------------------------------------------
-- 剩余时间计算
------------------------------------------------------------

--- 计算一条记录当前的剩余秒数。
---
--- @param rec table Scanner 产出的记录
--- @return number|nil
function Expiry.GetRemaining(rec)
    if type(rec) ~= "table" then return nil end
    if not rec.haveLead then return nil end
    if type(rec.ttl) ~= "number" then return nil end

    -- 用扫描时刻推算绝对过期时间，再和当前时刻比
    local expiresAt = (rec.scannedAt or 0) + rec.ttl
    local remaining = expiresAt - GetTimeStamp()

    if remaining < 0 then remaining = 0 end
    return remaining
end

------------------------------------------------------------
-- 格式化
------------------------------------------------------------

--- 把剩余秒数格式化成可读文本。
---
--- 精度按剩余量自动选择：
---     < 1 小时     "45 分钟"       / "45 min"
---     < 1 天       "18 小时 30 分"  / "18 hr 30 min"
---     >= 1 天      "2 天 5 小时"    / "2 d 5 hr"
---     >= 30 天     "125 天"         / "125 d"
---
--- 单位文字走本地化，中英客户端各显示各的。
---
--- @param seconds number|nil
--- @return string
function Expiry.Format(seconds)
    if type(seconds) ~= "number" then return "—" end
    if seconds <= 0 then return Utils.GetString("LEADS_TIME_EXPIRED") end

    local d = math.floor(seconds / 86400)
    local h = math.floor((seconds % 86400) / 3600)
    local m = math.floor((seconds % 3600) / 60)

    if d >= 30 then
        return Utils.GetString("LEADS_TIME_DAYS", d)
    end
    if d > 0 then
        -- 不足 30 天：天 + 小时 + 分（不足 1 天的那部分也带分钟）
        return Utils.GetString("LEADS_TIME_DAYS_HOURS_MINS", d, h, m)
    end
    if h > 0 then
        return Utils.GetString("LEADS_TIME_HOURS_MINS", h, m)
    end
    return Utils.GetString("LEADS_TIME_MINS", m)
end

--- 带颜色的剩余时间文本。
---
--- @param seconds number|nil
--- @return string
function Expiry.FormatColored(seconds)
    local tier = Expiry.GetTier(seconds)
    local text = Expiry.Format(seconds)
    if not tier then return text end
    return string.format("|c%s%s|r", tier.color, text)
end

--- 取档位的本地化名称。
---
--- @param tierId number
--- @return string
function Expiry.GetTierName(tierId)
    local tier = Expiry.GetTierById(tierId)
    if not tier then return "?" end
    return Addon.Core.utils.GetString(tier.locKey)
end
