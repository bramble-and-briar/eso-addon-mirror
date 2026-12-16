--[[
    Aethluna Antiquities Assistant
    Modules/AntiquariansEye/NativePrompt.lua -- 屏蔽原生鉴宝者之眼提示

    ══════════════════════════════════════════════════════════════
    作用
    ══════════════════════════════════════════════════════════════

    ESO 在玩家进入古物区域时，会在屏幕下方弹出一个"使用鉴宝者之眼"的
    交互提示。本组件把它关掉。

    开关由鉴宝者之眼的「使用原生鉴宝者之眼」设置控制：
      · 关闭（默认）→ 本组件生效，屏蔽原生提示
      · 开启        → 本组件完全跳过，玩家看到原生行为

    ⚠ 只关提示，不关系统：
      · 古物系统本身完全不受影响
      · 玩家仍然可以手动使用鉴宝者之眼
      · 本插件的快捷按钮照常工作

    ══════════════════════════════════════════════════════════════
    实现
    ══════════════════════════════════════════════════════════════

    原生提示由 PLAYER_TO_PLAYER 这个全局对象驱动，需要三步：
      1. 取消它对 EVENT_PLAYER_IN_PIN_AREA_CHANGED 的监听，
         否则游戏会不断把提示状态重新设回来
      2. 把 digSiteEyeDeclined 置为 true，表示玩家拒绝该提示
      3. 从交互队列里移除已经排队的提示

    第 1 步和第 3 步都用 pcall 保护——不同游戏版本里这些 API
    可能不存在或签名不同，失败时只记录，不抛错。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquariansEye
local Utils = Addon.Core.utils

local NativePrompt = {}
M.RegisterModule("nativePrompt", NativePrompt)

------------------------------------------------------------
-- 初始化
------------------------------------------------------------
function NativePrompt.Initialize()
    NativePrompt.applied = false
    NativePrompt.suppressed = false

    -- 玩家选择"使用原生鉴宝者之眼"时不屏蔽任何东西
    if M.settings.eyeUseNative then
        return
    end

    -- ESO 的 ADD_ON_LOADED 早于 UI 初始化完成，
    -- PLAYER_TO_PLAYER 往往还不存在，所以要等玩家激活。
    EVENT_MANAGER:RegisterForEvent(
        Addon.name .. "_NativePrompt",
        EVENT_PLAYER_ACTIVATED,
        function()
            NativePrompt.Apply()
        end
    )
end

------------------------------------------------------------
-- 应用
------------------------------------------------------------
--- 尝试屏蔽原生提示。
--- @return boolean 是否成功
function NativePrompt.Apply()
    if NativePrompt.applied then return true end
    if M.settings.eyeUseNative then return false end

    -- PLAYER_TO_PLAYER 可能还没初始化，交给下一次激活重试
    local ptp = _G["PLAYER_TO_PLAYER"]
    if not ptp then
        return false
    end

    local control = ptp.control
    if not control then
        return false
    end

    ------------------------------------------------------------
    -- 压制提示
    --
    -- ⚠ 这里【不注销】游戏自己的 EVENT_PLAYER_IN_PIN_AREA_CHANGED，
    --   因为注销后无法重建 —— 无法得知游戏原本挂的是什么回调，
    --   一旦注销，切回原生模式时原生提示就再也不出现了。
    --
    --   改为：挂自己的监听，在游戏处理完之后再压制一次。
    --   游戏每次进出标记区域都会把 digSiteEyeDeclined 重置，
    --   所以必须在每次事件后重新设置。
    ------------------------------------------------------------
    NativePrompt.suppressed = true

    EVENT_MANAGER:RegisterForEvent(
        Addon.name .. "_NativePromptSuppress",
        EVENT_PLAYER_IN_PIN_AREA_CHANGED,
        function() NativePrompt.SuppressNow() end
    )

    -- 立即压制一次（可能已经在区域内了）
    NativePrompt.SuppressNow()

    NativePrompt.applied = true

    EVENT_MANAGER:UnregisterForEvent(
        Addon.name .. "_NativePrompt", EVENT_PLAYER_ACTIVATED)

        Utils.Debug(Utils.GetString("DBG_NATIVE_HIDDEN"))
    return true
end

--- 压制一次提示。事件触发时调用。
function NativePrompt.SuppressNow()
    if not NativePrompt.suppressed then return end

    local ptp = _G["PLAYER_TO_PLAYER"]
    if not ptp then return end

    pcall(function()
        ptp.digSiteEyeDeclined = true
    end)

    pcall(function()
        if ZO_INTERACT_TYPE and ZO_INTERACT_TYPE.DIG_SITE_EYE then
            ptp:RemoveFromIncomingQueue(ZO_INTERACT_TYPE.DIG_SITE_EYE)
        end
    end)
end

------------------------------------------------------------
-- 恢复原生提示
--
-- 因为 Apply 没有注销游戏事件，这里只需要：
    --   · 注销本插件注册的压制监听
--   · 把 digSiteEyeDeclined 置回 false
-- 游戏的原始监听一直都在，提示会正常出现。
------------------------------------------------------------
--- @return boolean 是否执行了恢复
function NativePrompt.Restore()
    if not NativePrompt.applied then return false end

    NativePrompt.suppressed = false

    EVENT_MANAGER:UnregisterForEvent(
        Addon.name .. "_NativePromptSuppress", EVENT_PLAYER_IN_PIN_AREA_CHANGED)

    local ptp = _G["PLAYER_TO_PLAYER"]
    if ptp then
        pcall(function()
            ptp.digSiteEyeDeclined = false
        end)
    end

    NativePrompt.applied = false

        Utils.Debug(Utils.GetString("DBG_NATIVE_RESTORED"))
    return true
end
