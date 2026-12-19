--[[
    Aethluna Antiquities Assistant
    Pins/CompassPins.lua -- 罗盘 pin

    ══════════════════════════════════════════════════════════════
    方位计算
    ══════════════════════════════════════════════════════════════

        angle      = atan2(dx, dy) - heading + π
        normalized = -2 * angle / FOV

    · atan2(dx, dy) 给出目标相对正北的方位角
    · +π 的来历：ESO 的 GetPlayerCameraHeading() 的 0 点不指向正北，
      补半圈才能对上 atan2 的基准。这一项负责"前后"判定，
      不能动 —— 曾经去掉它，结果正前方的目标全部消失。
    · 末尾的负号负责"左右"：屏幕坐标里 normalized 为正表示偏右，
      而这个公式算出的正值对应偏左，所以要取反。
      取反不影响前后（0 仍是 0，π 仍超出视野）。

    也就是说：
      前后由 angle 决定（+π 那一项）
      左右由末尾负号决定
    两者独立，改任何一个都不会影响另一个。

    ══════════════════════════════════════════════════════════════
    性能：增量复用，不做全量重建
    ══════════════════════════════════════════════════════════════

    早期版本每帧 ReleaseAll + 重新 AcquireObject + 重设全部属性，
    控件池的反复创建/销毁是罗盘卡顿的主因。

    现在的做法：
      · 已存在的 pin 只更新锚点（最轻量的操作）
      · 纹理/尺寸/颜色只在创建时设置一次
      · 只有真正离开视野的 pin 才回收
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap

local CompassPins = {}
M.RegisterModule("compassPins", CompassPins)

local CallbackManager = Addon.Core.callbackManager
local Events          = Addon.Core.events

local pi  = math.pi
local FOV = pi * 0.6      -- 罗盘视野

-- 位置平滑系数：每帧把显示位置向目标位置靠拢的比例。
--
-- 0.35 太黏（明显滞后于视角转动）。0.7 下 2 帧就追到 91%，
-- 既吃掉量化抖动、又不拖沓。
local PIN_SMOOTH = 0.7

function CompassPins.Initialize()
    CompassPins.pool       = nil
    CompassPins.activePins = {}   -- [record] = { control, key }
    CompassPins.cache      = {}   -- 记录对象 -> 缓存的状态

    if not COMPASS or not COMPASS.container then
        CompassPins.disabled = true
        return
    end

    CompassPins.pool = ZO_ControlPool:New("AAA_CompassPin", COMPASS.container, "AAACompass")

    CallbackManager.RegisterForEvent(Events.SETTING_CHANGED, function(_, setting)
        if setting == "pinSize"
            or setting == "compassFollowPinSize"
            or setting == "compassPinSize" then
            -- 基础尺寸变了：就地更新，不必销毁重建，滑块拖动时更平滑
            CompassPins.ApplySize()
        elseif setting == "compassScaleEnabled"
            or setting == "compassScaleMin"
            or setting == "compassScaleMax" then
            -- 近大远小相关：重置缓存尺寸，让下一帧重新算
            CompassPins.InvalidateSizes()
        elseif setting == "compassRange"
            or setting == "pinTexture"
            or setting == "pinColor"
            or setting == "compassFollowPinColor"
            or setting == "compassColor" then
            -- 这些只影响"创建时设置的静态属性"，必须销毁重建才生效
            CompassPins.ReleaseAll()
        end
    end)
end

--- 清掉缓存的尺寸，让下一帧按最新设置重算。
function CompassPins.InvalidateSizes()
    if CompassPins.disabled or not CompassPins.activePins then return end
    for _, entry in pairs(CompassPins.activePins) do
        entry.size = nil
    end
end

--- 就地把已有罗盘 pin 的尺寸更新为新设置。
---
--- 用于"标记大小"滑块实时联动：销毁重建会闪烁，直接改尺寸更平滑。
function CompassPins.ApplySize()
    if CompassPins.disabled or not CompassPins.activePins then return end

    local size = M.layout.GetCompassBaseSize()

    for _, entry in pairs(CompassPins.activePins) do
        if entry.control then
            entry.size = size
entry.control:SetDimensions(size, size)
        end
    end
end

function CompassPins.ReleaseAll()
    if not CompassPins.pool then
        CompassPins.activePins = {}
        return
    end
    for record, entry in pairs(CompassPins.activePins) do
        if entry.control then
            entry.control:SetHidden(true)
        end
        if entry.key then
            CompassPins.pool:ReleaseObject(entry.key)
        end
    end
    CompassPins.activePins = {}
end

--- 每帧更新。返回 false 表示本轮跳过（无需重绘）
function CompassPins.Refresh()
    if CompassPins.disabled then return false end

    local mapName = Addon.Core.utils.GetCurrentMapName()
    local px, py = Addon.Core.utils.GetPlayerWorldPosition()
    if not mapName or not px then
        if next(CompassPins.activePins) then CompassPins.ReleaseAll() end
        return false
    end

    local container = COMPASS.container
    local containerWidth = container:GetWidth()
    if type(containerWidth) ~= "number" or containerWidth <= 0 then
        return false
    end

    local heading = GetPlayerCameraHeading() or 0
    if heading > pi then heading = heading - 2 * pi end

    -- 范围：UI 上限制在 64~1024，但存档可能被手动改坏，
    -- 这里兜底钳一次，避免后面 distSq / (range * range) 除零。
    local range  = M.settings.compassRange or 256
    if type(range) ~= "number" or range < 1 then range = 256 end
    local layout = M.layout.GetPinLayout()
    local halfW  = 0.5 * containerWidth

    -- 罗盘的基础尺寸：跟随 pinSize 或用独立的 compassPinSize
    local baseSize = M.layout.GetCompassBaseSize()

    local seen = {}
    local testMode = M.settings.compassMode

    M.index.ForRecordsInRange(mapName, px, py, range, function(record)
        local dx = record.x - px
        local dy = record.y - py

        local normalized
        if testMode == "0" then
            normalized = 0
        else
            local bearing = math.atan2(dx, dy)
            local angle = bearing - heading + pi
            if angle > pi then angle = angle - 2 * pi
            elseif angle < -pi then angle = angle + 2 * pi end
            -- 取负号把左右方向摆正：角度 0 仍居中、π 仍在背后，
            -- 只有左右互换，不改变"前方可见/后方不可见"的判定。
            normalized = -2 * angle / FOV
        end

        if M.settings.compassMirror then normalized = -normalized end
        if math.abs(normalized) > 1 then return end

        local entry = CompassPins.activePins[record]
        local control

        if entry and entry.control then
            control = entry.control
        else
            local newControl, newKey = CompassPins.pool:AcquireObject()
            if not newControl then return end
            control = newControl
            entry = { control = control, key = newKey, size = baseSize, smooth = normalized }
            CompassPins.activePins[record] = entry

            -- 只在创建时设置一次静态属性
            local cr, cg, cb, ca = M.layout.GetCompassColor()
            control:SetTexture(layout.texture)
            control:SetColor(cr, cg, cb, ca)
            control:SetDimensions(baseSize, baseSize)
            control:SetDrawLevel(2)
            control:SetHidden(false)
        end
        -- 每帧只更新锚点与透明度，这是最轻的路径
        control:ClearAnchors()
        -- 平滑追赶：显示位置按比例逼近目标位置，消除瞬移感
        local sm = entry.smooth or normalized
        if math.abs(normalized - sm) > 0.35 then
            sm = normalized
        else
            sm = sm + (normalized - sm) * PIN_SMOOTH
        end
        entry.smooth = sm
        control:SetAnchor(CENTER, container, CENTER, halfW * sm, 0)

        local distSq = dx * dx + dy * dy
        local dist   = math.sqrt(distSq)

        local nd = distSq / (range * range)
        control:SetAlpha(math.max(0.35, 1 - nd))

        -- 近大远小：开启时每帧按距离改尺寸，关闭时保持 pinSize。
        --
        -- 只在尺寸真的变了才调用 SetDimensions：
        -- 这是每帧 × 每个 pin 的调用，多余一次就是白开销。
        if M.settings.compassScaleEnabled then
            local newSize = M.layout.GetCompassPinSize(dist)
            if entry.size ~= newSize then
                entry.size = newSize
                control:SetDimensions(newSize, newSize)
            end
        elseif entry.size ~= baseSize then
            entry.size = baseSize
            control:SetDimensions(baseSize, baseSize)
        end

        seen[record] = true
    end)

    -- 回收本帧没出现的
    for record, entry in pairs(CompassPins.activePins) do
        if not seen[record] then
            if entry.control then
                entry.control:SetHidden(true)
            end
            if entry.key then
                CompassPins.pool:ReleaseObject(entry.key)
            end
            CompassPins.activePins[record] = nil
        end
    end

    return true
end

-- 兼容旧调用名
CompassPins.Update = CompassPins.Refresh
