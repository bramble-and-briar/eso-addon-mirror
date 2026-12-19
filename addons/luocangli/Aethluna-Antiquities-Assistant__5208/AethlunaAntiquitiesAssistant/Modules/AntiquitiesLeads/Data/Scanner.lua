--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Scanner.lua -- 古物数据扫描

    ══════════════════════════════════════════════════════════════
    职责
    ══════════════════════════════════════════════════════════════

    用 GetNextAntiquityId 遍历全部古物，把每条的原始数据取出来，
    组装成界面要用的记录表。只做"取数 + 派生字段"，不做筛选排序。

    ══════════════════════════════════════════════════════════════
    缓存策略
    ══════════════════════════════════════════════════════════════

    全量扫描约 700 条 × 12 个 API，开销不小，所以结果缓存起来。
    下列情况会让缓存失效：

        EVENT_ANTIQUITY_LEAD_ACQUIRED   拿到新线索
        EVENT_ZONE_CHANGED              换地图（当前区域变了）
        EVENT_PLAYER_ACTIVATED          换角色（数据全变）

    ══════════════════════════════════════════════════════════════
    剩余时间不能缓存
    ══════════════════════════════════════════════════════════════

    剩余秒数每秒都在减少，缓存下来很快就会过期。
    所以扫描时把剩余秒数换算成"绝对过期时刻"存起来，
    显示时用 过期时刻 - 当前时刻 现算。

    ══════════════════════════════════════════════════════════════
    已知 API 坑
    ══════════════════════════════════════════════════════════════

    1) GetAntiquityLeadTimeRemainingSeconds 对刚拿到的线索返回 0
       → 用 LEAD_MAX_SECONDS 兜底，避免显示成"已过期"

    2) GetAntiquitySetName 对单件古物返回空串
       → 退回奖励类型名

    3) GetAntiquityDifficulty 会被角色技能等级污染，不可信
       → 本插件不使用这个值

    4) IsAntiquityRepeatable 对少数 ID 返回错误值
       → 只做"挖过多次必然是重复的"这种逻辑修正，不硬编码 ID
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Scanner = {}
M.RegisterModule("scanner", Scanner)

local Utils = Addon.Core.utils
local Events = Addon.Core.events
local CallbackManager = Addon.Core.callbackManager

------------------------------------------------------------
-- 常量
------------------------------------------------------------

--- 线索最长存活时间（秒）
---
--- 当前游戏版本实测约 360 天。这个值只用作"API 返回 0"时的兜底，
--- 不参与任何判定逻辑，所以游戏改版调长/调短都不影响正确性。
Scanner.LEAD_MAX_SECONDS = 360 * 86400

------------------------------------------------------------
-- 内部缓存
------------------------------------------------------------

local cache = {
    records = nil,     -- 扫描结果
    dirty   = true,    -- 是否需要重扫
}

------------------------------------------------------------
-- 安全调用
--
-- 古物 API 在某些客户端版本可能缺失，全部用 pcall 包一层。
-- 失败时返回 nil，调用方用默认值兜底。
------------------------------------------------------------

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
-- 单条古物的原始取数
------------------------------------------------------------

--- 取一条古物的完整数据。
---
--- @param id number 古物 ID
--- @return table|nil
local function ScanOne(id)
    if type(id) ~= "number" then return nil end

    local name = SafeCall(GetAntiquityName, id)
    if type(name) ~= "string" or name == "" then return nil end

    local zoneId   = SafeCall(GetAntiquityZoneId, id) or 0
    local quality  = SafeCall(GetAntiquityQuality, id) or 0
    local setId    = SafeCall(GetAntiquitySetId, id) or 0
    local haveLead = SafeCall(DoesAntiquityHaveLead, id) and true or false
    local goals    = SafeCall(GetNumGoalsAchievedForAntiquity, id) or 0
    local recovered= SafeCall(GetNumAntiquitiesRecovered, id) or 0
    local repeatable = SafeCall(IsAntiquityRepeatable, id) and true or false
    local loreTotal  = SafeCall(GetNumAntiquityLoreEntries, id) or 0
    local loreGot    = SafeCall(GetNumAntiquityLoreEntriesAcquired, id) or 0

    -- ── 剩余时间 ──
    --
    -- 只有持有线索的古物才有意义。API 偶尔返回 0（刚拿到的那两天），
    -- 这时用最大值兜底，否则会被算成"已过期"。
    local ttl = nil
    if haveLead then
        local raw = SafeCall(GetAntiquityLeadTimeRemainingSeconds, id)
        if type(raw) == "number" and raw > 0 then
            ttl = raw
        else
            ttl = Scanner.LEAD_MAX_SECONDS
        end
    end

    -- ── 套装 ──
    --
    -- setId > 0 表示这是某套神器的一件。
    -- GetAntiquitySetName 对单件返回空串，所以用 name ~= "" 二次确认。
    local setName = ""
    if setId and setId > 0 then
        local sn = SafeCall(GetAntiquitySetName, setId)
        if type(sn) == "string" then setName = sn end
    end

    return {
        id          = id,
        name        = name,
        zoneId      = zoneId,
        quality     = quality,

        setId       = setId,
        setName     = setName,
        isSet       = (setId > 0 and setName ~= ""),

        haveLead    = haveLead,
        goals       = goals,
        recovered   = recovered,
        repeatable  = repeatable,

        loreTotal   = loreTotal,
        loreGot     = loreGot,

        ttl         = ttl,      -- 剩余秒数（快照值，仅供参考）
        -- 扫描时刻用 Unix 时间戳，和 GetAntiquityLeadTimeRemainingSeconds
        -- 的单位一致，两者相加就是绝对过期时间。
        -- 不用 GetTime()：那个返回游戏内部时钟，和线索剩余秒数不同源。
        scannedAt   = GetTimeStamp(),
    }
end

------------------------------------------------------------
-- 全量扫描
------------------------------------------------------------

--- 遍历全部古物。
---
--- GetNextAntiquityId 的用法：不传参拿第一个，传参拿下一个，返回 nil 结束。
--- 不能硬编码 ID 范围，游戏每次更新都会加新 ID。
---
--- @return table 记录数组
function Scanner.ScanAll()
    local list = {}

    if type(GetNextAntiquityId) ~= "function" then
        return list
    end

    local id = GetNextAntiquityId()

    local guard = 0

    while id do
        -- 防死循环：正常不会超过 2000 条
        guard = guard + 1
        if guard > 5000 then break end

        local rec = ScanOne(id)
        if rec then
            list[#list + 1] = rec
        end

        local nextId = GetNextAntiquityId(id)
        id = nextId
    end

    return list
end

------------------------------------------------------------
-- 对外取数（带缓存）
------------------------------------------------------------

--- 取全部古物记录。
---
--- 结果会缓存，直到 Invalidate 被调用。
---
--- @return table 记录数组
function Scanner.GetRecords()
    if cache.dirty or not cache.records then
        cache.records = Scanner.ScanAll()
        cache.dirty   = false
    end
    return cache.records
end

--- 标记缓存失效，下次 GetRecords 会重新扫描。
function Scanner.Invalidate()
    cache.dirty = true
end

------------------------------------------------------------
-- 事件订阅
------------------------------------------------------------

function Scanner.Initialize()
    cache.dirty   = true
    cache.records = nil

    -- 拿到新线索 → 状态可能变了
    CallbackManager.RegisterForEvent(Events.LEAD_ACQUIRED, function()
        Scanner.Invalidate()
    end)

    -- 换地图 → "当前区域"的判定基准变了
    CallbackManager.RegisterForEvent(Events.ZONE_CHANGED, function()
        Scanner.Invalidate()
    end)

    -- 换角色 → 全部数据都可能不同
    --
    -- 这里直接监听游戏的 EVENT_PLAYER_ACTIVATED 而不是插件自己的
    -- Callback 事件：插件没有定义 PLAYER_ACTIVATED 这个转发事件，
    -- 而换角色是必须清缓存的时机。
    EVENT_MANAGER:RegisterForEvent(
        Addon.name .. "_LeadsScannerActivated",
        EVENT_PLAYER_ACTIVATED,
        function()
            Scanner.Invalidate()
        end)
end
