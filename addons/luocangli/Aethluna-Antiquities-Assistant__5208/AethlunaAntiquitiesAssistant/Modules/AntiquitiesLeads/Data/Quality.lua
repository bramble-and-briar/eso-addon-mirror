--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Data/Quality.lua -- 品质颜色与名称

    ══════════════════════════════════════════════════════════════
    两种取色方式
    ══════════════════════════════════════════════════════════════

    GetAntiquityQualityColor(quality)
        返回 ZO_ColorDef 对象，可直接 :Colorize(text)

    GetInterfaceColor(INTERFACE_COLOR_TYPE_ANTIQUITY_QUALITY_COLORS, quality)
        返回 r, g, b，适合需要单独设置颜色的场合

    这里统一用前者拿 hex 字符串，供界面拼 |cRRGGBB 用。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Quality = {}
M.RegisterModule("quality", Quality)

------------------------------------------------------------
-- 颜色缓存
------------------------------------------------------------

local hexCache = {}

--- 取品质对应的 hex 颜色字符串（6 位，不带 |c）。
---
--- @param quality number 0-5
--- @return string|nil
function Quality.GetHex(quality)
    if type(quality) ~= "number" then return nil end
    if hexCache[quality] then return hexCache[quality] end

    -- 方式一：GetAntiquityQualityColor 返回 ZO_ColorDef
    if type(GetAntiquityQualityColor) == "function" then
        local color = GetAntiquityQualityColor(quality)
        if color then
            -- ZO_ColorDef 有 r/g/b 字段
            local r = color.r or color[1]
            local g = color.g or color[2]
            local b = color.b or color[3]
            if type(r) == "number" and type(g) == "number" and type(b) == "number" then
                local hex = string.format("%02X%02X%02X",
                    math.floor(r * 255 + 0.5),
                    math.floor(g * 255 + 0.5),
                    math.floor(b * 255 + 0.5))
                hexCache[quality] = hex
                return hex
            end
        end
    end

    -- 方式二：GetInterfaceColor
    if type(GetInterfaceColor) == "function"
       and type(INTERFACE_COLOR_TYPE_ANTIQUITY_QUALITY_COLORS) == "number" then
        local r, g, b = GetInterfaceColor(
            INTERFACE_COLOR_TYPE_ANTIQUITY_QUALITY_COLORS, quality)
        if type(r) == "number" then
            local hex = string.format("%02X%02X%02X",
                math.floor(r * 255 + 0.5),
                math.floor(g * 255 + 0.5),
                math.floor(b * 255 + 0.5))
            hexCache[quality] = hex
            return hex
        end
    end

    return nil
end

--- 用品质色着色文本。
---
--- @param quality number
--- @param text string
--- @return string
function Quality.Colorize(quality, text)
    local hex = Quality.GetHex(quality)
    if not hex then return tostring(text or "") end
    return string.format("|c%s%s|r", hex, tostring(text or ""))
end

------------------------------------------------------------
-- 品质名称
--
-- 游戏有 SI_ITEMQUALITY 之类的本地化键，但古物用的是自己的一套。
-- 这里用插件自己的本地化键，保证中英都能显示。
------------------------------------------------------------

--- 取品质本地化名称。
function Quality.GetName(quality)
    if type(quality) ~= "number" then return "?" end
    return Addon.Core.utils.GetString("LEADS_QUALITY_" .. tostring(quality))
end
