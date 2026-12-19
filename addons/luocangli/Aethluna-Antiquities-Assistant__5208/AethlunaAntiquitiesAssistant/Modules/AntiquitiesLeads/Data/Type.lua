--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Type.lua -- 古物类型反推

    ══════════════════════════════════════════════════════════════
    为什么需要"反推"
    ══════════════════════════════════════════════════════════════

    游戏没有 GetAntiquityType() 这种直接接口。
    类型只能从"这条古物给什么奖励"倒着推：

        套装古物   → GetAntiquitySetId > 0，显示套装名
        单件古物   → 看奖励载体：
                      物品   → GetItemLinkItemType
                      收藏品 → GetCollectibleCategoryType

    ══════════════════════════════════════════════════════════════
    返回值设计
    ══════════════════════════════════════════════════════════════

    返回 (key, name) 两个值：

        key   稳定标识，如 "item:61"，用于筛选比较、存档
        name  本地化显示名，如 "家具"，用于界面

    key 跨语言稳定，name 跟随客户端语言变化。

    ══════════════════════════════════════════════════════════════
    为什么用数值枚举而不是字符串
    ══════════════════════════════════════════════════════════════

    有插件用 GetString 把枚举转成本地化字符串，再拿字符串比对。
    这种做法在中文客户端下会失效（翻译一改就对不上）。

    这里全部用数值枚举比较，跨语言稳定，游戏更新也自动适配。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Type = {}
M.RegisterModule("type", Type)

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
-- 类型 key 常量
--
-- 单件古物用 "item:<ItemType>" 或 "coll:<CategoryType>" 的形式，
-- 套装古物统一用 "set"（具体是哪个套装由 setName 区分）。
------------------------------------------------------------

Type.KEY_SET   = "set"
Type.KEY_OTHER = "other"

------------------------------------------------------------
-- 类型反推
------------------------------------------------------------

--- 反推一条古物的类型。
---
--- @param id number 古物 ID
--- @param setId number|nil 已知的套装 ID（可选，避免重复查询）
--- @param setName string|nil 已知的套装名（可选）
--- @return string key  稳定标识
--- @return string name 本地化显示名
function Type.Get(id, setId, setName)
    if type(id) ~= "number" then
        return Type.KEY_OTHER, "?"
    end

    -- ── 套装古物：类型就是套装名 ──
    if setId == nil then
        setId = SafeCall(GetAntiquitySetId, id) or 0
    end

    if setId and setId > 0 then
        if setName == nil then
            setName = SafeCall(GetAntiquitySetName, setId)
        end
        if type(setName) == "string" and setName ~= "" then
            return Type.KEY_SET, setName
        end
        -- 套装 ID 有但取不到名字，归入其他
        return Type.KEY_OTHER, "?"
    end

    -- ── 单件古物：看奖励 ──
    local rewardId = SafeCall(GetAntiquityRewardId, id)
    if not rewardId or rewardId == 0 then
        return Type.KEY_OTHER, "?"
    end

    local rewardType = SafeCall(GetRewardType, rewardId)

    -- 奖励是物品
    if rewardType == REWARD_ENTRY_TYPE_ITEM then
        local link = SafeCall(GetItemRewardItemLink, rewardId)
        if type(link) == "string" and link ~= "" then
            local itemType = SafeCall(GetItemLinkItemType, link)
            if type(itemType) == "number" then
                local name = SafeCall(GetString, "SI_ITEMTYPE", itemType)
                return "item:" .. itemType, (type(name) == "string" and name) or "?"
            end
        end
    end

    -- 奖励是收藏品
    if rewardType == REWARD_ENTRY_TYPE_COLLECTIBLE then
        local collId = SafeCall(GetCollectibleRewardCollectibleId, rewardId)
        if type(collId) == "number" and collId > 0 then
            local cat = SafeCall(GetCollectibleCategoryType, collId)
            if type(cat) == "number" then
                local name = SafeCall(GetString, "SI_COLLECTIBLECATEGORYTYPE", cat)
                return "coll:" .. cat, (type(name) == "string" and name) or "?"
            end
        end
    end

    return Type.KEY_OTHER, "?"
end

------------------------------------------------------------
-- 筛选选项的候选类型
--
-- 固定列出古物实际会用到的 10 种单件类型 + 套装一项。
-- 用固定清单而不是动态收集，是为了让下拉框每次都一样，
-- 不会因为这次扫描没扫到某种类型就少一项。
------------------------------------------------------------

--- 单件类型清单：{ key = ..., itemType = ... } 或 { key = ..., collCat = ... }
Type.SINGLE_TYPES = {
    -- 物品类（GetItemLinkItemType）
    { key = "item:61", itemType = ITEMTYPE_FURNISHING,        locKey = "LEADS_TYPE_FURNISHING" },
    { key = "item:56", itemType = ITEMTYPE_TREASURE,          locKey = "LEADS_TYPE_TREASURE" },
    { key = "item:18", itemType = ITEMTYPE_CONTAINER,         locKey = "LEADS_TYPE_CONTAINER" },
    { key = "item:8",  itemType = ITEMTYPE_RACIAL_STYLE_MOTIF, locKey = "LEADS_TYPE_MOTIF" },

    -- 收藏品类（GetCollectibleCategoryType）
    { key = "coll:10", collCat = COLLECTIBLE_CATEGORY_TYPE_HAT,               locKey = "LEADS_TYPE_HAT" },
    { key = "coll:15", collCat = COLLECTIBLE_CATEGORY_TYPE_FACIAL_ACCESSORY,  locKey = "LEADS_TYPE_FACIAL_ACCESSORY" },
    { key = "coll:17", collCat = COLLECTIBLE_CATEGORY_TYPE_HEAD_MARKING,      locKey = "LEADS_TYPE_HEAD_MARKING" },
    { key = "coll:18", collCat = COLLECTIBLE_CATEGORY_TYPE_BODY_MARKING,      locKey = "LEADS_TYPE_BODY_MARKING" },
    { key = "coll:21", collCat = COLLECTIBLE_CATEGORY_TYPE_EMOTE,             locKey = "LEADS_TYPE_EMOTE" },
}

--- 判断一个类型 key 是否属于套装
function Type.IsSetKey(key)
    return key == Type.KEY_SET
end
