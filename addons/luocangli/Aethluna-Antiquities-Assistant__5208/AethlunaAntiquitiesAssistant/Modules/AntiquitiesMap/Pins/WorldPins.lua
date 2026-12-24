--[[
    Aethluna Antiquities Assistant
    Pins/WorldPins.lua -- 3D 世界光柱

    靠近已知点位时，在世界坐标处绘制一根竖直光柱 + 顶部图标。
    使用 3D 渲染空间，随相机朝向旋转。

    控件池用法要点：
      AcquireObject() 返回 (control, key)，ReleaseObject 接收 key。
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap

local WorldPins = {}
M.RegisterModule("worldPins", WorldPins)

local CallbackManager = Addon.Core.callbackManager
local Events          = Addon.Core.events

-- 光柱尺寸（3D 世界单位，1 单位 ≈ 1 米）
local BEAM_HEIGHT = 8.0    -- 光柱高度，远处也能看见
local BEAM_WIDTH  = 2.2    -- 光柱粗细
local ICON_LIFT   = 0.6    -- 图标抬离光柱顶端的距离

--- 把设置里的 pinSize 换算成 3D 世界单位。
--- 把设置里的 pinSize 换算成 3D 世界单位。
---
--- pinSize 滑块范围 16..256，默认 64。
---
--- 直接用 0.05 的比例：64 * 0.05 = 3.2 米。
--- 之前为了"保持原观感"压到 1.6 米，结果默认值调大了视觉却没变，
--- 所以现在按 pinSize 的真实数值走，默认就是明显更大的图标。
---
--- 换算后的世界尺寸范围：16 → 0.8 米，256 → 12.8 米。
local function IconWorldSize(pinSize)
    local n = tonumber(pinSize) or 64
    return n * 0.05
end

function WorldPins.Initialize()
    WorldPins.pool       = nil
    WorldPins.activePins = {}   -- [record] = { control, key }

    local parent = _G["AAA_WorldPins"]
    if not parent then
        WorldPins.disabled = true
        WorldPins.disabledReason = "AAA_WorldPins control missing"
        return
    end

    -- 3D 渲染空间 + 原点校准
    --
    -- ESO 的 3D 坐标是相对"容器渲染空间原点"的。
    -- 必须把容器原点设成世界坐标 (0,0,0) 在 GUI 渲染空间中的对应位置，
    -- 否则子控件的 Set3DRenderSpaceOrigin(worldX, worldZ, worldY)
    -- 会被整体偏移到屏幕外，表现为"什么都没有"。
    local ok = pcall(function()
        if not parent:Has3DRenderSpace() then
            parent:Create3DRenderSpace()
        end
        WorldPins.AlignRenderSpaceOrigin()
    end)
    if not ok then
        WorldPins.disabled = true
        WorldPins.disabledReason = "cannot create 3D render space"
        return
    end

    WorldPins.pool = ZO_ControlPool:New("AAA_WorldPin", parent, "AAAWorldPin")

    -- 把 3D 标记容器挂到 HUD 场景片段里：
    -- 占卜/挖掘等全屏小游戏接管界面时会隐藏 HUD 场景，
    -- 场景片段跟着隐藏，3D 图标就不会再穿透显示在小游戏前面。
    -- 平时 HUD 场景常驻显示，标记照常穿透地形/墙体。
    if ZO_SimpleSceneFragment and type(ZO_SimpleSceneFragment.New) == "function" then
        local fragment = ZO_SimpleSceneFragment:New(parent)
        if HUD_UI_SCENE and type(HUD_UI_SCENE.AddFragment) == "function" then
            HUD_UI_SCENE:AddFragment(fragment)
        end
        if HUD_SCENE and type(HUD_SCENE.AddFragment) == "function" then
            HUD_SCENE:AddFragment(fragment)
        end
        if LOOT_SCENE and type(LOOT_SCENE.AddFragment) == "function" then
            LOOT_SCENE:AddFragment(fragment)
        end
    end

    -- 切换角色/区域后世界原点会变，需要重新校准
    EVENT_MANAGER:RegisterForEvent(Addon.name .. "_WorldPinsZone", EVENT_PLAYER_ACTIVATED, function()
        if WorldPins.disabled then return end
        pcall(WorldPins.AlignRenderSpaceOrigin)
    end)

    -- 不再自己注册计时器：由 Core/PinsDriver.lua 统一驱动，
    -- 保证罗盘与 3D 标记在同一帧内同步更新。
    CallbackManager.RegisterForEvent(Events.SETTING_CHANGED, function(_, setting)
        if setting == "pinSize" then
            -- 尺寸可以直接就地更新，不必销毁重建，
            -- 这样拖动滑块时 3D 图标是平滑变化的。
            WorldPins.ApplySize()
        elseif setting == "worldRange" or setting == "pinColor" or setting == "pinTexture" then
            WorldPins.ReleaseAll()
        end
    end)
end

--- 把容器 3D 原点对齐到世界坐标 (0,0,0)
function WorldPins.AlignRenderSpaceOrigin()
    local parent = _G["AAA_WorldPins"]
    if not parent then return false end

    local ok, renderX, renderZ, renderY = pcall(function()
        return WorldPositionToGuiRender3DPosition(0, 0, 0)
    end)
    if not ok or not renderX then return false end

    parent:Set3DRenderSpaceOrigin(renderX, renderZ, renderY)
    WorldPins.originAligned = true
    return true
end

function WorldPins.ReleaseAll()
    if not WorldPins.pool then return end
    for record, entry in pairs(WorldPins.activePins) do
        if entry.key then
            WorldPins.pool:ReleaseObject(entry.key)
        end
    end
    WorldPins.activePins = {}
end

--- 就地把已有 3D 图标的尺寸更新为新设置。
---
--- 用于"标记大小"滑块实时联动：销毁重建会有明显闪烁，
--- 直接改尺寸则平滑得多。
function WorldPins.ApplySize()
    if WorldPins.disabled or not WorldPins.activePins then return end

    local layout = M.layout.GetPinLayout()
    local size   = IconWorldSize(layout.size)

    for _, entry in pairs(WorldPins.activePins) do
        local control = entry.control
        if control then
            local icon = control:GetNamedChild("Icon")
            if icon then
icon:Set3DLocalDimensions(size, size)
            end
        end
    end
end

function WorldPins.Update()
    if WorldPins.disabled then return end

    local mapName = Addon.Core.utils.GetCurrentMapName()
    if not mapName then return end

    local px, py = Addon.Core.utils.GetPlayerWorldPosition()
    if not px then return end

    -- 范围：UI 上限制在 64~1024，但存档可能被手动改坏，
    -- 这里兜底钳一次，避免后面 dist / range 除零。
    local range   = M.settings.worldRange or 256
    if type(range) ~= "number" or range < 1 then range = 256 end
    local r, g, b, a = M.layout.GetColor()
    local layout  = M.layout.GetPinLayout()
    local texture = layout.texture
    local useDepth = false   -- 固定不启用深度测试：光柱始终穿墙可见

    -- 相机朝向：光柱和图标都靠它来"正面朝向相机"
    local cameraHeading = GetPlayerCameraHeading()

    local seen = {}

    -- 图标世界尺寸只跟 pinSize 有关，整帧不变，提到循环外算一次。
    -- （原来是每帧 × 每个 pin 调用一次 IconWorldSize）
    local iconSize = IconWorldSize(layout.size)

    M.index.ForRecordsInRange(mapName, px, py, range, function(record)
        local entry = WorldPins.activePins[record]
        local control, beam, icon

        if entry and entry.control and entry.control.beam then
            control = entry.control
            beam    = control.beam
            icon    = control.icon
        else
            local newControl, newKey = WorldPins.pool:AcquireObject()
            if not newControl then return end
            control = newControl

            beam = control:GetNamedChild("Beam")
            icon = control:GetNamedChild("Icon")

            local ok3d = pcall(function()
                if not control:Has3DRenderSpace() then control:Create3DRenderSpace() end
                if beam and not beam:Has3DRenderSpace() then beam:Create3DRenderSpace() end
                if icon and not icon:Has3DRenderSpace() then icon:Create3DRenderSpace() end
            end)
            if not ok3d then
                WorldPins.pool:ReleaseObject(newKey)
                return
            end

            control.beam = beam
            control.icon = icon
            control.__texture = nil
            entry = { control = control, key = newKey }
            WorldPins.activePins[record] = entry
        end

        -- ── 只在值变化时才调用 Set* ──
        -- 这些 Setter 内部会触发 UI 重算，每帧无脑调用是卡顿的主因之一。
        if beam then
            if control.__beamTex ~= "beam" then
                beam:SetTexture("AethlunaAntiquitiesAssistant/Textures/beam.dds")
                control.__beamTex = "beam"
            end
            beam:SetColor(r, g, b, a * 0.85)
            beam:Set3DLocalDimensions(BEAM_WIDTH, BEAM_HEIGHT)
            beam:Set3DRenderSpaceOrigin(0, BEAM_HEIGHT * 0.5, 0)
            if control.__depthBeam ~= useDepth then
                beam:Set3DRenderSpaceUsesDepthBuffer(useDepth)
                control.__depthBeam = useDepth
            end
        end

        if icon then
            if control.__iconTex ~= texture then
                icon:SetTexture(texture)
                control.__iconTex = texture
            end
            icon:SetColor(r, g, b, a)
            -- 尺寸跟随"标记大小"设置，不再是固定值
            local size = iconSize
            icon:Set3DLocalDimensions(size, size)
            icon:Set3DRenderSpaceOrigin(0, BEAM_HEIGHT + ICON_LIFT, 0)
            if control.__depthIcon ~= useDepth then
                icon:Set3DRenderSpaceUsesDepthBuffer(useDepth)
                control.__depthIcon = useDepth
            end
        end

        -- ── 位置与朝向 ──
        --
        -- 光柱和图标都是 3D 空间里的"扁平四边形"（billboard）：
        -- 正对相机时最宽，侧对时被压成一条线甚至完全消失。
        --
        -- 两者都必须始终正对相机。特别注意图标：
        -- 如果让它"面向玩家"，站在图标正下方时，
        -- 图标正面朝向脚底、侧对相机，就会退化成一条线。
        -- 朝相机才是唯一在各种站位下都完整可见的做法。
        control:Set3DRenderSpaceOrigin(record.x, record.z or 0, record.y)

        -- 父级（光柱）跟随相机
        control:Set3DRenderSpaceOrientation(0, cameraHeading, 0)

        -- 图标在父级坐标系里不需要额外旋转：
        -- 父级已经正对相机，子级保持 0 即为正对相机。
        if icon then
            icon:Set3DRenderSpaceOrientation(0, 0, 0)
        end

        if control.__depth ~= useDepth then
            control:Set3DRenderSpaceUsesDepthBuffer(useDepth)
            control.__depth = useDepth
        end

        -- 距离淡出
        -- 内联 Distance2D：避免每帧每 pin 一次跨模块调用
        local ddx, ddy = record.x - px, record.y - py
        local dist = math.sqrt(ddx * ddx + ddy * ddy)
        local fade = 1.0 - (dist / range) * 0.55
        control:SetAlpha(math.max(0.45, fade))

        seen[record] = true
    end)

    for record, entry in pairs(WorldPins.activePins) do
        if not seen[record] then
            if entry.control then
                entry.control:SetAlpha(0)
            end
            if entry.key then
                WorldPins.pool:ReleaseObject(entry.key)
            end
            WorldPins.activePins[record] = nil
        end
    end
end

--- 渲染状态摘要（供 /aaa render 诊断）
function WorldPins.GetStatusText()
    local parent = _G["AAA_WorldPins"]
    local count = 0
    for _ in pairs(WorldPins.activePins) do count = count + 1 end

    return string.format(
        "disabled=%s pool=%s parent=%s origin=%s pins=%d range=%s",
        tostring(WorldPins.disabled),
        tostring(WorldPins.pool ~= nil),
        tostring(parent ~= nil),
        tostring(WorldPins.originAligned),
        count,
        tostring(M.settings.worldRange))
end
