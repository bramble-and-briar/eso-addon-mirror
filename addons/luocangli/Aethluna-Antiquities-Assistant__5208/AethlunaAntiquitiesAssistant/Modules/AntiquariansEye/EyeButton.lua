--[[
    Aethluna Antiquities Assistant
    Modules/AntiquariansEye/EyeButton.lua -- 鉴宝者之眼快捷按钮

    屏幕上一个可拖动的圆形按钮：
      · 左键点击 -> 使用鉴宝者之眼
      · 右键拖动 -> 移动位置（设置里可关闭）
      · 显示冷却倒计时，冷却中图标变暗
      · 只在古物区域内显示
]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquariansEye
local Utils = Addon.Core.utils

local EyeButton = {}
M.RegisterModule("eyeButton", EyeButton)

local CONTROL_NAME = "AAE_EyeButton"

------------------------------------------------------------
-- 初始化
------------------------------------------------------------
function EyeButton.Initialize()
    EyeButton.state = {
        isUIBlocked    = false,
        isUpdateActive = false,
        isInZone       = nil,
        isLastInZone   = nil,
        isCooldownEnded = false,
    }

    -- 轮询默认关闭。
    -- 只有 UpdatePollingState() 判定三个条件全部满足后才会启动定时器。
    EyeButton.conditionsOk = false

    EyeButton.eyeID = nil
    EyeButton.ResolveEyeID()

    EyeButton.button = _G[CONTROL_NAME]
    if not EyeButton.button then
        -- XML 里已定义 AAE_EyeButton，取不到说明 XML 没加载
        return
    end

    EyeButton.icon  = EyeButton.button:GetNamedChild("Icon")
    EyeButton.timer = EyeButton.button:GetNamedChild("Timer")

    EyeButton.SetupIcon()
    EyeButton.ApplyDragState()
    EyeButton.RegisterHandlers()

    -- 延迟恢复位置：等 UI 完全加载
    zo_callLater(function()
        EyeButton.RestorePosition()
    end, 100)

    -- 场景切换时隐藏/显示
    EyeButton.RegisterSceneHooks()

    -- 玩家激活后重新判定轮询条件。
    --
    -- 不注销该事件：
    -- 每次切换角色/重登都会重新触发，需要重新 ApplyUIState 并重启轮询，
    -- 注销掉的话重新登录后按钮就再也不会出现了。
    EVENT_MANAGER:RegisterForEvent(
        Addon.name .. "_EyeActivated",
        EVENT_PLAYER_ACTIVATED,
        function()
            EyeButton.OnPlayerActivated()

            -- 延迟判定：事件触发时技能/地图数据可能还没就绪
            zo_callLater(function()
                EyeButton.UpdatePollingState()
            end, 500)
        end
    )

    -- 切换地图（含进出地牢 / 进出 AVA）后重新判定。
    --
    -- ESO 的玩家激活之后通常还会触发一次 ZONE_CHANGED，
    -- UpdatePollingState 是幂等的，重复调用没有副作用。
    EVENT_MANAGER:RegisterForEvent(
        Addon.name .. "_EyeZoneChanged",
        EVENT_ZONE_CHANGED,
        function()
            zo_callLater(function()
                EyeButton.UpdatePollingState()
            end, 500)
        end
    )

    EyeButton.RegisterSlashCommands()
end

--- 取鉴宝者之眼收藏品 ID。
---
--- 这个 ID 只在游戏 UI 完全就绪后才拿得到，
--- 而插件的 Initialize 可能比它更早。所以：
---   · 初始化时试一次
---   · 之后每次用到时若仍为 nil，再试一次
--- 这样不会因为加载顺序错过就不再有救了。
--- @return number|nil
function EyeButton.GetEyeID()
    if EyeButton.eyeID then return EyeButton.eyeID end

    if type(GetAntiquityScryingToolCollectibleId) == "function" then
        local id = GetAntiquityScryingToolCollectibleId()
        if id and id ~= 0 then
            EyeButton.eyeID = id
            return id
        end
    end

    return nil
end

--- 兼容旧调用名
function EyeButton.ResolveEyeID()
    return EyeButton.GetEyeID()
end

function EyeButton.SetupIcon()
    if not EyeButton.icon then return end

    -- 优先用游戏里鉴宝者之眼自带的图标，取不到就用备用
    local texture = nil
    local manager = ANTIQUITY_MANAGER
    if manager then
local data = manager:GetScryingToolCollectibleData()
        if data and data.GetIcon then
            texture = data:GetIcon()
        end
    end

    if texture then
        EyeButton.icon:SetTexture(texture)
    else
        EyeButton.icon:SetTexture("esoui/art/icons/collectible/memento_scryable.dds")
    end
end

------------------------------------------------------------
-- 状态判断
------------------------------------------------------------
--- 是否在古物区域内
function EyeButton.IsInAntiquityMode()
    local eyeID = EyeButton.GetEyeID()
    if not eyeID then return false end
    if type(IsCollectibleBlocked) ~= "function" then return false end

    local blocked = IsCollectibleBlocked(eyeID)
    return not blocked
end

------------------------------------------------------------
-- 位置
------------------------------------------------------------
function EyeButton.SavePosition()
    if not EyeButton.button then return end

    local _, point, _, relativePoint, offsetX, offsetY = EyeButton.button:GetAnchor()
    local s = M.settings
    s.eyeButtonPoint    = point or "CENTER"
    s.eyeButtonRelPoint = relativePoint or "CENTER"
    s.eyeButtonOffsetX  = offsetX or 0
    s.eyeButtonOffsetY  = offsetY or 0
end

function EyeButton.RestorePosition()
    if not EyeButton.button then return end
    local s = M.settings

    EyeButton.button:ClearAnchors()
    EyeButton.button:SetAnchor(
        _G[s.eyeButtonPoint] or CENTER,
        GuiRoot,
        _G[s.eyeButtonRelPoint] or CENTER,
        s.eyeButtonOffsetX or 0,
        s.eyeButtonOffsetY or 0
    )
end

function EyeButton.ResetPosition()
    if not EyeButton.button then return end
    EyeButton.button:ClearAnchors()
    EyeButton.button:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    EyeButton.SavePosition()
end

------------------------------------------------------------
-- 拖动
------------------------------------------------------------
function EyeButton.ApplyDragState()
    if not EyeButton.button then return end

    -- movable 恒为 false：
    -- 一旦设为 true，ESO 会接管左键拖动，左键就没法只做"使用"了。
    -- 拖动权限在右键按下时才临时打开（见 RegisterHandlers）。
    EyeButton.button:SetMovable(false)

    if not M.settings.eyeDragEnabled then
        EyeButton.button:StopMovingOrResizing()
    end
end

------------------------------------------------------------
-- 鼠标交互
--
--   左键点击 -> 使用鉴宝者之眼
--   右键按住 -> 拖动按钮（设置里可关闭）
--
-- 为什么拖动要在右键按下时临时 SetMovable(true)：
--   XML 里 movable 必须是 false，否则 ESO 会自动接管【左键拖动】，
--   左键就没法只做"使用"了。
--   所以拖动改成：右键按下 -> 临时允许移动并 StartMoving；
--   松手(OnMoveStop) -> 保存位置并恢复 movable=false。
------------------------------------------------------------
function EyeButton.RegisterHandlers()
    if not EyeButton.button then return end

    EyeButton.button:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            -- 左键：只使用，绝不拖动
            EyeButton.HandleUseEye()

        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            -- 右键：允许拖动
            if M.settings.eyeDragEnabled then
                EyeButton.button:SetMovable(true)
                EyeButton.button:StartMoving()
            else
                EyeButton.button:SetMovable(false)
                EyeButton.button:StopMovingOrResizing()
            end
        end
    end)

    EyeButton.button:SetHandler("OnMoveStop", function()
        EyeButton.SavePosition()
        -- 拖动结束，收回可移动权限，避免左键误拖
        EyeButton.button:SetMovable(false)
    end)

    -- 兜底：右键松开时也收回权限。
    -- 有些情况下（没实际移动就松手）OnMoveStop 不会触发，
    -- 不收回的话 movable 会一直停在 true，左键就又能拖了。
    EyeButton.button:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            EyeButton.button:SetMovable(false)
        end
    end)
end

------------------------------------------------------------
-- 使用鉴宝者之眼
--
-- 逐层做 nil 保护后再调用 UseCollectible。
------------------------------------------------------------
function EyeButton.HandleUseEye()

    local eyeID = EyeButton.GetEyeID()
    if not eyeID then return end
    if EyeButton.state.isUIBlocked then return end
    if not EyeButton.IsInAntiquityMode() then return end

    UseCollectible(eyeID)
end

-- 对外别名：模块入口和按键绑定都用 UseEye 这个名字
EyeButton.UseEye = EyeButton.HandleUseEye

------------------------------------------------------------
-- 场景钩子
------------------------------------------------------------
function EyeButton.RegisterSceneHooks()
    -- 进入这些场景时隐藏按钮，退出后按当前状态恢复。
    local function SetBlocked(state)
        EyeButton.state.isUIBlocked = state

        if state then
            EyeButton.button:SetHidden(true)
        else
            EyeButton.ApplyUIState()
        end
    end

    -- 注意：hud / hudui 是游戏的 ZO_Scene 对象，
    -- RegisterCallback 是它的方法，必须用冒号调用。
    local hud = SCENE_MANAGER:GetScene("hud")
    if hud then
        hud:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_SHOWING then
                SetBlocked(false)
            elseif newState == SCENE_HIDDEN then
                SetBlocked(true)
            end
        end)
    end

    local hudui = SCENE_MANAGER:GetScene("hudui")
    if hudui then
        hudui:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_SHOWING then
                SetBlocked(false)
            elseif newState == SCENE_HIDDEN then
                SetBlocked(true)
            end
        end)
    end
end

------------------------------------------------------------
-- 显示控制
------------------------------------------------------------
function EyeButton.ShouldShow()
    -- 原生模式下插件按钮永远不显示
    if M.settings.eyeUseNative then return false end
    return (not EyeButton.state.isUIBlocked) and EyeButton.IsInAntiquityMode()
end

function EyeButton.ApplyUIState()
    if not EyeButton.button then return end
    EyeButton.button:SetHidden(not EyeButton.ShouldShow())
end

------------------------------------------------------------
-- 更新循环
------------------------------------------------------------
function EyeButton.StartUpdate()
    if EyeButton.state.isUpdateActive then return end
    EyeButton.state.isUpdateActive = true

    local interval = tonumber(M.settings.eyeUpdateInterval) or 100
    interval = math.max(50, math.min(1000, interval))

    EVENT_MANAGER:RegisterForUpdate(
        Addon.name .. "_EyeButtonUpdate",
        interval,
        function()
            EyeButton.Update()
        end
    )
end

function EyeButton.StopUpdate()
    if not EyeButton.state.isUpdateActive then return end
    EyeButton.state.isUpdateActive = false
    EVENT_MANAGER:UnregisterForUpdate(Addon.name .. "_EyeButtonUpdate")
end

function EyeButton.OnPlayerActivated()
    -- 玩家上线/切换区域后：
    -- 先刷新 UI 状态和区域判定。
    EyeButton.ApplyUIState()

    EyeButton.state.isInZone     = EyeButton.IsInAntiquityMode()
    EyeButton.state.isLastInZone = EyeButton.state.isInZone

    -- 注意：定时器的启停不在这里做，
    -- 统一交给 UpdatePollingState()（由登录 / 切换地图事件驱动）。
    -- 事件处理里会延迟 500ms 再调用，确保数据就绪。
end
-- 轮询条件
--
-- 与地图标点模块完全相同的三个条件（不再额外要求"有未发掘线索"：
-- 那个接口在本客户端取不到可靠结果，只会导致 Eye 永远不更新）：
--   1. 考古技能已学
--   2. 位于户外大世界
--   3. 不在 PvP 区域
------------------------------------------------------------
function EyeButton.ShouldPoll()
    local det = Addon.Modules.AntiquitiesMap
        and Addon.Modules.AntiquitiesMap.excavationDetection

    if not det then return false end

    if not det.IsAntiquitySkillUnlocked() then return false end
    if not det.IsInOutdoorWorld()         then return false end
    if det.IsInPvP()                      then return false end

    return true
end

------------------------------------------------------------
-- 更新轮询状态（对外入口）
--
-- 由玩家登录 / 切换地图事件调用，设置项切换时也会调用。
--
-- 分两条分支：
--   eyeUseNative = true   使用游戏原生鉴宝者之眼
--                           → 不屏蔽原生提示、不显示插件按钮、不轮询
--   eyeUseNative = false  插件接管（默认）
--                           → 三个条件都满足才启动轮询
------------------------------------------------------------
function EyeButton.UpdatePollingState()
    ------------------------------------------------------------
    -- 分支 A：交还给游戏原生功能
    ------------------------------------------------------------
    if M.settings.eyeUseNative then
        EyeButton.conditionsOk = false

        -- 停掉定时器：不监听任何东西
        EyeButton.StopUpdate()

        -- 隐藏插件按钮
        if EyeButton.button then EyeButton.button:SetHidden(true) end

        -- 撤掉对原生提示的屏蔽
        local prompt = M.nativePrompt
        if prompt and prompt.Restore then
            if prompt.Restore then prompt.Restore(prompt) end
        end

        return false
    end

    ------------------------------------------------------------
    -- 分支 B：插件接管（默认行为）
    ------------------------------------------------------------
    -- 重新应用对原生提示的屏蔽（从 A 切回来时需要）
    local prompt = M.nativePrompt
    if prompt and prompt.Apply then
        if prompt.Apply then prompt.Apply(prompt) end
    end

    local result = EyeButton.ShouldPoll()
    local allowed = result == true

    EyeButton.conditionsOk = allowed

    if allowed then
        EyeButton.StartUpdate()
    else
        EyeButton.StopUpdate()

        -- 隐藏按钮：条件不满足时不该显示一个点了没用的图标
        if EyeButton.button then EyeButton.button:SetHidden(true) end
    end

    return allowed
end

function EyeButton.Update()
    -- 定时器回调：只在条件满足时执行实际逻辑。
    --
    -- 条件判定已移到 UpdatePollingState()，
    -- 这里只在定时器已经运行时执行实际逻辑，
    -- 不再每帧检查条件（省掉重复的 API 调用）。
    if not EyeButton.conditionsOk then return end
    if EyeButton.state.isUIBlocked then return end

    EyeButton.state.isInZone = EyeButton.IsInAntiquityMode()

    if EyeButton.state.isInZone ~= EyeButton.state.isLastInZone then
        if M.settings.eyeZoneMsgEnabled then
            -- 进入 / 离开发掘区域的主提示
            local msg = Utils.GetString(
                EyeButton.state.isInZone and "EYE_ENTER_ZONE" or "EYE_EXIT_ZONE")

            -- 地图标记被关掉时补一句后缀：
            -- 玩家看到"进入发掘区域"却看不到标记，会以为插件坏了，
            -- 这里直接告诉他原因是地图标记关着。
            --
            -- 判定的是【当前角色 + 总开关】（AntiquitiesMap:ShouldRender），
            -- 而不是只看总开关：按角色关掉时同样看不到标记。
            local map = Addon.Modules and Addon.Modules.AntiquitiesMap
            if map and map.ShouldRender and not map.ShouldRender() then
                msg = msg .. " " .. Utils.GetString("EYE_ZONE_MAP_OFF")
            end

            -- 进入发掘区域时，如果鉴宝者之眼没绑快捷键，
            -- 补一句提醒。只在进入时提示，离开时不提示。
            if EyeButton.state.isInZone then
                local keybindText = Addon.Core and Addon.Core.keybindText
                if keybindText and keybindText.Get
                   and keybindText.Get("AAA_USE_EYE") == nil then
                    msg = msg .. " " .. Utils.GetString("EYE_ZONE_KEYBIND_UNBOUND")
                end
            end

            Utils.Print(msg)
        end
        EyeButton.state.isLastInZone = EyeButton.state.isInZone
    end

    EyeButton.ApplyUIState()

    if EyeButton.state.isInZone then
        EyeButton.UpdateCooldown()
    end

    EyeButton.CheckCooldownEnded()
end
function EyeButton.UpdateCooldown()
    if not EyeButton.timer or not EyeButton.icon then return end

    local eyeID = EyeButton.GetEyeID()
    if not eyeID then return end

    local remaining, duration = GetCollectibleCooldownAndDuration(eyeID)

    if not remaining or not duration or remaining <= 0 then
        EyeButton.timer:SetText("")
        EyeButton.icon:SetColor(1, 1, 1, 1)
        return
    end

    EyeButton.timer:SetText(string.format("%.1f", remaining / 1000))

    -- 进度 0 → 1，图标由暗变亮
    local p = 1 - remaining / duration
    p = math.max(0, math.min(1, p))
    local shade = 0.3 + p * 0.7

    EyeButton.icon:SetColor(shade, shade, shade, 1)
end

function EyeButton.CheckCooldownEnded()
    local eyeID = EyeButton.GetEyeID()
    if not eyeID then return end

    local remaining = GetCollectibleCooldownAndDuration(eyeID)

    if remaining and remaining <= 0 then
        if EyeButton.state.isLastInZone and not EyeButton.state.isCooldownEnded then
            EyeButton.state.isCooldownEnded = true
            if M.settings.eyeCDMsgEnabled then
                Utils.Print(Utils.GetString("EYE_READY"))
            end
        end
    else
        EyeButton.state.isCooldownEnded = false
    end
end

------------------------------------------------------------
-- 斜杠命令
------------------------------------------------------------
function EyeButton.RegisterSlashCommands()
    local Cmd = Addon.Core.commandManager
    if not Cmd then return end    -- 命令系统未加载时跳过

    local mod = "AntiquariansEye"

    -- 统一挂在 /aaa 下：/aaa reseteye
    Cmd.Register("reseteye", function()
        EyeButton.ResetPosition()
        Utils.Print(Utils.GetString("EYE_BUTTON_RESET"))
    end, Utils.GetString("EYE_CMD_RESET_HELP"), mod)

    -- 用可用性：/aaa eye
    Cmd.Register("eye", function()
        EyeButton.HandleUseEye()
    end, Utils.GetString("EYE_CMD_USE_HELP"), mod)

    -- 诊断按键链路：/aaa eyeinfo
    Cmd.Register("eyeinfo", function()
        M.PrintDiagnostics()
    end, Utils.GetString("EYE_CMD_INFO_HELP"), mod)
end
