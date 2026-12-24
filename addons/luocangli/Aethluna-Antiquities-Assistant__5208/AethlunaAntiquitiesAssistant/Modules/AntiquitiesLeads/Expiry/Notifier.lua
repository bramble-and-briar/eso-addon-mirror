--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Expiry/Notifier.lua -- 切图过期提示

    ══════════════════════════════════════════════════════════════
    触发时机
    ══════════════════════════════════════════════════════════════

    EVENT_ZONE_CHANGED 之后延迟 1 秒。
    延迟是为了等游戏的区域数据就绪，否则拿到的还是旧地图。

    ══════════════════════════════════════════════════════════════
    提示内容
    ══════════════════════════════════════════════════════════════

        本区域有 2 条线索即将过期。
        最短：圣灵的祝福（格拉特森林），还剩 5 天 12 小时。

    只报"最短的那一条"，不是全列出来。
    玩家真正关心的是"最急的是哪个"，列表在窗口里看。

    ══════════════════════════════════════════════════════════════
    防刷屏
    ══════════════════════════════════════════════════════════════

    1) 没有即将过期的线索时完全不提示
    2) 同一次登录里，同一个区域只提示一次
       （玩家反复进出同一张图不会重复刷屏）
    3) 设置里关掉开关后，连事件监听都不注册
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Notifier = {}
M.RegisterModule("notifier", Notifier)

local Utils = Addon.Core.utils

------------------------------------------------------------
-- 状态
------------------------------------------------------------

--- 已经提示过的区域（本次登录内有效）
local notifiedZones = {}

--- 延迟句柄，避免连续切图时堆积
local pendingHandle = nil

--- 事件是否已经注册，避免重复注册
local eventsRegistered = false

local EVENT_NAME_ZONE   = Addon.name .. "_LeadsZoneChanged"
local EVENT_NAME_PLAYER = Addon.name .. "_LeadsPlayerActivated"

------------------------------------------------------------
-- 收集即将过期的线索
------------------------------------------------------------

--- 取满足条件的线索。
---
--- @param scope string "current" 或 "all"
--- @param tierId number 档位 id（1-7，菜单只列 1-5）
--- @return table 数组，每项 { rec = ..., remaining = ... }
function Notifier.CollectExpiring(scope, tierId)
    local list = {}

    if not M.scanner or not M.expiry then return list end

    local records = M.scanner.GetRecords()
    if type(records) ~= "table" then return list end

    local tier = M.expiry.GetTierById(tierId)
    if not tier then return list end

    -- 当前区域（只在 scope == "current" 时算）
    local currentZoneId = nil
    if scope == "current" and M.zones then
        currentZoneId = M.zones.GetCurrentRootZoneId()
    end

    for _, rec in ipairs(records) do
        -- 只关心持有线索的
        if rec.haveLead then
            local remaining = M.expiry.GetRemaining(rec)

            if type(remaining) == "number" and remaining > 0 then
                -- 档位判定：小于上界才算命中
                local hit = false
                if tier.upper == nil then
                    hit = true                       -- 最后一档：无上限
                else
                    hit = remaining < tier.upper
                end

                -- 范围判定
                if hit and currentZoneId then
                    local recRoot = M.zones.ToRoot(rec.zoneId)
                    hit = (recRoot == currentZoneId)
                end

                if hit then
                    list[#list + 1] = { rec = rec, remaining = remaining }
                end
            end
        end
    end

    -- 按剩余时间升序，最短的在最前
    table.sort(list, function(a, b)
        return a.remaining < b.remaining
    end)

    return list
end

------------------------------------------------------------
-- 提示
------------------------------------------------------------

--- 执行一次提示检查。
function Notifier.Check()
    if not M.settings or M.settings.leadsExpiryEnabled == false then return end

    local scope  = M.settings.leadsExpiryScope or "all"
    local tierId = M.settings.leadsExpiryTier or 3

    local list = Notifier.CollectExpiring(scope, tierId)
    if #list == 0 then return end

    -- 防刷屏：同一区域只提示一次
    local zoneKey = "all"
    if scope == "current" then
        local zid = M.zones and M.zones.GetCurrentRootZoneId()
        zoneKey = zid and tostring(zid) or "current"
    end

    if notifiedZones[zoneKey] then return end
    notifiedZones[zoneKey] = true

    -- 最短的一条
    local first = list[1]
    -- Zones 模块的函数名是 GetName（不是 GetZoneName）
    local zoneName = M.zones and M.zones.GetName(first.rec.zoneId, first.rec.id) or "?"
    local timeText = M.expiry.FormatColored(first.remaining)

    local msg
    if scope == "current" then
        msg = string.format(
            Utils.GetString("LEADS_NOTIFY_CURRENT"),
            #list, first.rec.name, zoneName, timeText)
    else
        msg = string.format(
            Utils.GetString("LEADS_NOTIFY_ALL"),
            #list, first.rec.name, zoneName, timeText)
    end

    Utils.Print(msg)
end

--- 安排一次延迟检查。
---
--- 连续切图时取消上一次，只保留最后一次。
local function ScheduleCheck()
    if pendingHandle then
        zo_removeCallLater(pendingHandle)
        pendingHandle = nil
    end

    pendingHandle = zo_callLater(function()
        pendingHandle = nil
        Notifier.Check()
    end, 1000)
end

local function RegisterEvents()
    if eventsRegistered then return end

    eventsRegistered = true
    EVENT_MANAGER:RegisterForEvent(
        EVENT_NAME_ZONE,
        EVENT_ZONE_CHANGED,
        function()
            ScheduleCheck()
        end)
    EVENT_MANAGER:RegisterForEvent(
        EVENT_NAME_PLAYER,
        EVENT_PLAYER_ACTIVATED,
        function()
            notifiedZones = {}
        end)
end

local function UnregisterEvents()
    if not eventsRegistered then return end

    eventsRegistered = false
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME_ZONE, EVENT_ZONE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME_PLAYER, EVENT_PLAYER_ACTIVATED)
end

------------------------------------------------------------
-- 初始化
------------------------------------------------------------

function Notifier.Initialize()
    notifiedZones = {}

    if not M.settings then return end
    if M.settings.leadsExpiryEnabled == false then
        UnregisterEvents()
        return
    end

    -- 换地图时检查；用 EVENT_ZONE_CHANGED 而不是插件转发的 Callback 事件。
    -- RegisterEvents 内部保证只注册一次。
    RegisterEvents()
end

--- 设置变更后调用：开关打开时补注册，关闭时清空状态。
function Notifier.OnSettingChanged(self, setting, value)
    if setting == "leadsExpiryEnabled" then
        if value then
            Notifier.Initialize()
        else
            if pendingHandle then
                zo_removeCallLater(pendingHandle)
                pendingHandle = nil
            end
            notifiedZones = {}
            UnregisterEvents()
        end
    elseif setting == "leadsExpiryScope" or setting == "leadsExpiryTier" then
        -- 条件变了，允许重新提示
        notifiedZones = {}
    end
end

--- 重置"已提示"状态（手动刷新用）。
function Notifier.ResetNotified()
    notifiedZones = {}
end
