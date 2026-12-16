--[[
    Aethluna Antiquities Assistant
    Pins/PinsDriver.lua -- 统一渲染驱动

    ── 为什么需要它 ──
    罗盘和 3D 光柱原本各自注册 RegisterForUpdate，
    两个定时器独立触发、不在同一帧，表现就是"各走各的"，
    转身时两者的跟随会有可见的时间差。

    现在由一个驱动统一按固定间隔调用两者，
    保证同一帧内一起更新，视觉上完全同步。

    ── 频率 ──
    30ms ≈ 33fps。再快对肉眼没有提升，但会明显增加 UI 开销。

    ── 性能门控 ──
    定时器不是一直干活。默认【关闭】，只有满足下面三个条件才启动：

      1. 当前角色已学考古技能（探知 155 / 挖取 157 等级 > 0）
      2. 位于户外大世界（非地牢 / 非战场 / 非 AVA）
      3. 不在 PvP 区域

    条件判定入口是 UpdatePollingState()，由两个时机触发：
      · 玩家登录 / 切换角色  （EVENT_PLAYER_ACTIVATED）
      · 切换地图            （EVENT_ZONE_CHANGED）

    不满足条件时停止定时器（UnregisterForUpdate），完全不产生开销，
    而不是"每 30ms 醒一次然后立刻 return"。
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap
local U     = Addon.Core.utils

local PinsDriver = {}
M.RegisterModule("pinsDriver", PinsDriver)

local UPDATE_INTERVAL_MS = 30

-- 定时器注册名
local TIMER_NAME = Addon.name .. "_PinsDriver"

function PinsDriver.Initialize()
    PinsDriver.frame        = 0
    PinsDriver.polling      = false      -- 定时器是否正在运行（默认关闭）
    PinsDriver.conditionsOk = false      -- 三个条件是否满足

    PinsDriver.RegisterEvents()
end

------------------------------------------------------------
-- 事件注册
--
-- 只在两个时机重新判定条件：
--   玩家激活（登录 / 切换角色）
--   切换地图（含进出地牢、进出 AVA）
--
-- 注意：ESO 的 EVENT_PLAYER_ACTIVATED 之后通常还会触发
-- EVENT_ZONE_CHANGED，所以这里两者都注册，UpdatePollingState
-- 自身是幂等的，重复调用没有副作用。
------------------------------------------------------------
function PinsDriver.RegisterEvents()
    local function OnPlayerOrZoneChanged()
        -- 稍等一下再判定：这两个事件触发时，
        -- 地图信息和技能数据可能还没完全就绪。
        zo_callLater(function()
            local ok, err = pcall(PinsDriver.UpdatePollingState)
            if not ok then
                d("|cff5555AAA pins driver update error: " .. tostring(err) .. "|r")
            end
        end, 500)
    end

    EVENT_MANAGER:RegisterForEvent(
        TIMER_NAME .. "_PlayerActivated",
        EVENT_PLAYER_ACTIVATED,
        OnPlayerOrZoneChanged)

    EVENT_MANAGER:RegisterForEvent(
        TIMER_NAME .. "_ZoneChanged",
        EVENT_ZONE_CHANGED,
        OnPlayerOrZoneChanged)

    -- 设置变化时立刻重判：
    -- 关掉总开关 / 关掉本角色时当场停定时器并清标记，
    -- 不用等下次换地图或重登才生效。
    local cm = Addon.Core and Addon.Core.callbackManager
    local ev = Addon.Core and Addon.Core.events
    if cm and ev and ev.SETTING_CHANGED then
        cm:RegisterForEvent(ev.SETTING_CHANGED, function(_, setting)
            if setting == "mapEnabled"
                or setting == "characterEnabled"
                or setting == "compassEnabled"
                or setting == "worldEnabled" then
                zo_callLater(function()
                    pcall(PinsDriver.UpdatePollingState)
                end, 20)
            end
        end)
    end
end

------------------------------------------------------------
-- 条件判定 + 启停
------------------------------------------------------------

--- 判断三个条件是否全部满足。
--- @return boolean ok, string reason  不满足时给出原因（便于调试）
function PinsDriver.CheckConditions()
    local det = M.digDetection

    if not det then
        return false, U.GetString("MAP_WHY_NO_MODULE")
    end

    -- 0. 总开关 + 本角色开关
    --
    -- 放在最前面：玩家主动关掉时不希望有任何后台开销，
    -- 也不希望再走后面那些 API 调用。
    if not M.ShouldRender() then
        local s = M.settings
        if s and s.mapEnabled == false then
            return false, U.GetString("MAP_WHY_DISABLED")
        end
        return false, U.GetString("MAP_WHY_CHAR_OFF")
    end

    -- 1. 考古技能
    if not det.IsAntiquitySkillUnlocked() then
        return false, U.GetString("MAP_WHY_NO_SKILL")
    end

    -- 2. 户外大世界
    if not det.IsInOutdoorWorld() then
        return false, U.GetString("MAP_WHY_INDOOR")
    end

    -- 3. 非 PvP
    if det.IsInPvP() then
        return false, U.GetString("MAP_WHY_PVP")
    end

    return true, U.GetString("MAP_WHY_OK")
end

--- 更新轮询状态：条件满足则启动定时器，否则停止。
---
--- 这是对外的唯一入口，由登录和切换地图事件调用。
--- 幂等：重复调用不会重复注册定时器。
function PinsDriver.UpdatePollingState()
    local ok, reason = PinsDriver.CheckConditions()

    PinsDriver.conditionsOk = ok
    PinsDriver.lastReason   = reason

    if ok then
        PinsDriver.StartPolling()
    else
        PinsDriver.StopPolling()
    end

    return ok, reason
end

--- 启动定时器（已启动则什么都不做）。
function PinsDriver.StartPolling()
    if PinsDriver.polling then return end

    PinsDriver.polling = true
    PinsDriver.frame   = 0
    PinsDriver.lastReason = U.GetString("MAP_WHY_POLLING")

    EVENT_MANAGER:RegisterForUpdate(TIMER_NAME, UPDATE_INTERVAL_MS, function()
        PinsDriver.Tick()
    end)

    -- 立刻画一帧，不等 30ms 后的第一次定时器。
    --
    -- 否则刚开启、或刚换到满足条件的地图时，
    -- 标记会先出现在上一轮的旧锚点上，30ms 后才跳到正确位置，
    -- 视觉上就是"闪一下"。
    pcall(PinsDriver.Tick)
end

--- 停止定时器，并释放已创建的标记。
function PinsDriver.StopPolling()
    if PinsDriver.polling then
        PinsDriver.polling = false
        EVENT_MANAGER:UnregisterForUpdate(TIMER_NAME)
    end

    -- 清掉残留标记，避免停止后还挂在罗盘/世界上
    if M.compassPins and M.compassPins.activePins
        and next(M.compassPins.activePins) then
        pcall(M.compassPins.ReleaseAll, M.compassPins)
    end

    if M.worldPins and M.worldPins.activePins
        and next(M.worldPins.activePins) then
        pcall(M.worldPins.ReleaseAll, M.worldPins)
    end
end

------------------------------------------------------------
-- 每帧更新
------------------------------------------------------------
function PinsDriver.Tick()
    if not PinsDriver.polling then return end
    if not PinsDriver.conditionsOk then return end

    PinsDriver.frame = PinsDriver.frame + 1

    local s = M.settings

    -- 分项开关：关掉的那一边不刷新，同时释放已有标记，
    -- 否则切开关后旧标记会一直挂在界面上。
    local showCompass = (not s or s.compassEnabled ~= false)
    local showWorld   = (not s or s.worldEnabled   ~= false)

    if M.compassPins then
        if showCompass and not M.compassPins.disabled then
            local ok, err = pcall(M.compassPins.Refresh, M.compassPins)
            if not ok then
                d("|cff5555AAA compass error: " .. tostring(err) .. "|r")
            end
        elseif M.compassPins.activePins and next(M.compassPins.activePins) then
            pcall(M.compassPins.ReleaseAll, M.compassPins)
        end
    end

    if M.worldPins then
        if showWorld and not M.worldPins.disabled then
            local ok, err = pcall(M.worldPins.Update, M.worldPins)
            if not ok then
                d("|cff5555AAA world pin error: " .. tostring(err) .. "|r")
            end
        elseif M.worldPins.activePins and next(M.worldPins.activePins) then
            pcall(M.worldPins.ReleaseAll, M.worldPins)
        end
    end
end
