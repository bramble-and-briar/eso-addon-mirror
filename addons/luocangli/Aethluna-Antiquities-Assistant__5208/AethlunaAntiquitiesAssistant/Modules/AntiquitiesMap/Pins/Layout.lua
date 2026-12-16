--[[
    Aethluna Antiquities Assistant
    Pins/Layout.lua -- pin 布局（贴图/颜色/大小）与地图模式判定
--]]

local Addon = AethlunaAA
local M   = Addon.Modules.AntiquitiesMap

local Layout = {}
M.RegisterModule("layout", Layout)

------------------------------------------------------------
-- 图标
------------------------------------------------------------
Layout.ICON_DIR = "AethlunaAntiquitiesAssistant/Textures/"

--- 可选图标：key = 存档里 pinIcon 的取值
--- 只保留 key 和 file：设置面板用 iconpicker，只读 texture，不需要名字。
Layout.ICONS = {
    { key = "shovel",    file = "icon_shovel.dds" },
    { key = "magnifier", file = "icon_magnifier.dds" },
    { key = "pickaxe",   file = "icon_pickaxe.dds" },
    { key = "brush",     file = "icon_brush.dds" },
}

Layout.DEFAULT_TEXTURE  = Layout.ICON_DIR .. "icon_shovel.dds"
Layout.FALLBACK_TEXTURE = "esoui/art/icons/poi/poi_crafting_complete.dds"

--- pinIcon key -> 贴图路径
function Layout.GetTextureForIcon(key)
    for _, entry in ipairs(Layout.ICONS) do
        if entry.key == key then
            return Layout.ICON_DIR .. entry.file
        end
    end
    return Layout.DEFAULT_TEXTURE
end

--- 图标列表（供图标选择器使用）
--- @return table { { key, texture }, ... }
function Layout.GetIconList()
    local list = {}
    for _, entry in ipairs(Layout.ICONS) do
        table.insert(list, {
            key     = entry.key,
            texture = Layout.ICON_DIR .. entry.file,
        })
    end
    return list
end

------------------------------------------------------------
-- 颜色
------------------------------------------------------------
function Layout.GetColor()
    local settings = M.settings
    local color = settings and settings.pinColor
    if type(color) == "table" then
        return color.r or 1, color.g or 1, color.b or 1, color.a or 1
    end
    return 1, 1, 1, 1
end

--- 罗盘 pin 的颜色。
---
--- 跟随模式（compassFollowPinColor ~= false）用 3D 标记的颜色；
--- 否则用独立的 compassColor。
---
--- 兜底：独立色缺失时退回 3D 标记色，保证永远有可用颜色。
function Layout.GetCompassColor()
    local settings = M.settings or {}

    if settings.compassFollowPinColor ~= false then
        return Layout.GetColor()
    end

    local c = settings.compassColor
    if type(c) == "table" then
        return c.r or 1, c.g or 1, c.b or 1, c.a or 1
    end

    return Layout.GetColor()
end

------------------------------------------------------------
-- 布局表（供 PinController 使用）
------------------------------------------------------------
function Layout.GetPinLayout()
    local settings = M.settings
    local texture

    -- 优先用 pinIcon 推导；若用户手动填了非内置贴图，则尊重 pinTexture
    if settings and settings.pinIcon then
        texture = Layout.GetTextureForIcon(settings.pinIcon)
    end
    if not texture then
        texture = (settings and settings.pinTexture) or Layout.DEFAULT_TEXTURE
    end

    return {
        texture = texture,
        size    = (settings and settings.pinSize) or 64,
        level   = 55,
        tint    = { Layout.GetColor() },
    }
end

------------------------------------------------------------
-- 罗盘基础尺寸
------------------------------------------------------------

--- 罗盘 pin 的基础尺寸（未开启近大远小时的固定值）。
---
--- 跟随模式（compassFollowPinSize ~= false）用 pinSize，
--- 否则用独立的 compassPinSize。
---
--- 兜底：独立尺寸缺失或非法时退回 pinSize，
--- 避免玩家改过存档后罗盘变 0 像素看不见。
function Layout.GetCompassBaseSize()
    local settings = M.settings or {}
    local pinSize = settings.pinSize or 64

    if settings.compassFollowPinSize ~= false then
        return pinSize
    end

    local own = settings.compassPinSize
    if type(own) == "number" and own > 0 then
        return own
    end
    return pinSize
end

--- 罗盘 pin 在给定距离下的显示尺寸。
---
--- 近大远小（compassScaleEnabled）关闭时，直接返回基础尺寸。
--- 开启时按距离线性插值：
---   dist = 0            → compassScaleMax
---   dist ≥ compassRange → compassScaleMin
---
--- @param dist number 与玩家的地面距离（米）
--- @return number size 像素尺寸
function Layout.GetCompassPinSize(dist)
    local settings = M.settings or {}
    local base = Layout.GetCompassBaseSize()

    if not settings.compassScaleEnabled then
        return base
    end

    local range = settings.compassRange or 256
    local minS  = settings.compassScaleMin or 32
    local maxS  = settings.compassScaleMax or 128

    -- 配置异常时退回固定尺寸，避免算出负数或 NaN
    if type(range) ~= "number" or range <= 0 then return base end
    if type(dist) ~= "number" or dist ~= dist then return base end

    -- 夹到 [0, 1]：1 = 最近，0 = 最远
    local t = 1 - (dist / range)
    if t < 0 then t = 0 elseif t > 1 then t = 1 end

    return minS + (maxS - minS) * t
end

------------------------------------------------------------
-- 地图模式判定
------------------------------------------------------------
local MODE_NONE    = "none"
local MODE_WORLDMAP = "worldmap"

Layout.MODE_NONE     = MODE_NONE
Layout.MODE_WORLDMAP = MODE_WORLDMAP

--- 当前是否显示世界地图。
--- 插件只在地图上画 pin，小地图相关逻辑已全部取消。
function Layout.GetMapMode()
    if ZO_WorldMap_IsWorldMapShowing and ZO_WorldMap_IsWorldMapShowing() then
        return MODE_WORLDMAP
    end
    return MODE_NONE
end