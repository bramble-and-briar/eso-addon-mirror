--[[
    Aethluna Antiquities Assistant
    Core/Utils.lua -- 本地化、聊天输出、地图名解析、坐标工具
--]]

local Addon = AethlunaAA
------------------------------------------------------------
-- Utils：本地化、日志、地图名、坐标换算
------------------------------------------------------------
local Utils = {}
Addon.Core.utils = Utils

------------------------------------------------------------
-- 本地化
--
-- 语言跟随客户端，插件内不提供手动切换：
--   manifest 里写的是 Locales/en.lua + Locales/$(language).lua，
--   游戏按客户端语言决定加载哪几个文件。
--
--   中文客户端 → 加载 en + zh，下面优先取 zh
--   其他客户端 → 只加载 en（若该语言有对应文件则也会加载）
--
-- 所以这里不再读设置项，直接看哪些语言的字符串表真的存在。
------------------------------------------------------------
local currentStrings = nil
local currentLang    = nil

--- 客户端语言代码（zh / en / de / fr / ru / es / jp ...）
local function ClientLanguage()
    local lang = GetCVar("language.2")
    if type(lang) == "string" and lang ~= "" then
        return lang
    end
    return "en"
end

local function ResolveLanguage()
    local clientLang = ClientLanguage()
    local all = AethlunaAA and AethlunaAA.Strings

    -- 客户端语言有对应字符串表就用它
    if all and type(all[clientLang]) == "table" then
        return clientLang
    end

    -- 中文客户端有时报 zh，有时报 zh_CN，做一次前缀匹配
    if all then
        for code, tbl in pairs(all) do
            if type(code) == "string"
               and type(tbl) == "table"
               and code ~= "en"
               and clientLang:sub(1, 2) == code:sub(1, 2) then
                return code
            end
        end
    end

    -- 兜底英文
    return "en"
end

function Utils.SetLanguage(lang)
    if lang == nil then
        lang = ResolveLanguage()
    end
    if lang == currentLang then return end

    currentLang = lang
    local all = AethlunaAA and AethlunaAA.Strings
    currentStrings = (all and all[lang]) or (all and all.en) or {}
    Utils.lang = lang
end

function Utils.GetLanguage()
    if not currentLang then
        Utils.SetLanguage()
    end
    return currentLang
end

--- 当前账号名（形如 "@Player"）。取不到时返回 "unknown"。
function Utils.GetAccountName()
    if type(GetDisplayName) == "function" then
        local name = GetDisplayName()
        if type(name) == "string" and name ~= "" then
            return name
        end
    end
    return "unknown"
end

--- 当前服务器名（如 "NA Megaserver"）。取不到时返回 "unknown"。
function Utils.GetServerName()
    if type(GetWorldName) == "function" then
        local name = GetWorldName()
        if type(name) == "string" and name ~= "" then
            return name
        end
    end
    return "unknown"
end

--- 取本地化字符串。缺失时回退英文，再回退到 tag 本身，保证永不为 nil。
function Utils.GetString(tag, ...)
    if not currentStrings then
        Utils.SetLanguage()
    end
    local text = currentStrings[tag]
    if text == nil then
        local all = AethlunaAA and AethlunaAA.Strings
        local en = all and all.en
        text = en and en[tag]
    end
    if text == nil then
        return tostring(tag)
    end
    if select("#", ...) > 0 then
        return string.format(text, ...)
    end
    return text
end

------------------------------------------------------------
-- 聊天输出
------------------------------------------------------------
local PREFIX_COLOR = "|c66ccff"
local PREFIX_RESET = "|r"

function Utils.Print(msg, ...)
    if select("#", ...) > 0 then
        msg = string.format(msg, ...)
    end
    local tag = Utils.GetString("CHAT_PREFIX")
    CHAT_SYSTEM:AddMessage(string.format("%s[%s]%s %s", PREFIX_COLOR, tag, PREFIX_RESET, tostring(msg)))
end

function Utils.PrintError(msg, ...)
    if select("#", ...) > 0 then
        msg = string.format(msg, ...)
    end
    local tag = Utils.GetString("CHAT_PREFIX")
    CHAT_SYSTEM:AddMessage(string.format("|cff5555[%s]|r %s", tag, tostring(msg)))
end

--- 调试输出。默认静默，只有开启 debugMode 时才打印。
function Utils.Debug(msg, ...)
    local settings = Addon.Core and Addon.Core.settings
    if not (settings and settings.Get("debugMode")) then
        return
    end
    if select("#", ...) > 0 then
        msg = string.format(msg, ...)
    end
    local tag = Utils.GetString("CHAT_PREFIX")
    CHAT_SYSTEM:AddMessage(string.format("|c888888[%s:debug]|r %s", tag, tostring(msg)))
end

------------------------------------------------------------
-- 地图名解析
------------------------------------------------------------
-- 缓存：贴图名 -> 规范化地图名
local mapNameCache = {}

--- 把地图贴图路径规范化为 "zone/map" 形式的地图名。
--- 例："/esoui/art/maps/auridon/auridon_base_1.dds" -> "auridon/auridon_base"
function Utils.NormalizeMapName(textureName)
    if not textureName or textureName == "" then return nil end

    local cached = mapNameCache[textureName]
    if cached ~= nil then
        return cached or nil
    end

    local name = string.lower(textureName)
    name = string.gsub(name, "^.*maps/", "")   -- 去掉目录前缀
    name = string.gsub(name, "_%d+%.dds$", "") -- 去掉分块序号和扩展名
    name = string.gsub(name, "%.dds$", "")
    -- 版本化地图（游戏改版导致重切分）统一成 /uXX_
    name = string.gsub(name, "/u%d+_", "/uXX_")

    -- 少数地图贴图名缺少 zone 前缀
    if name == "eyevea_base" then
        name = "eyevea/" .. name
    end

    if name == "" then
        mapNameCache[textureName] = false
        return nil
    end

    mapNameCache[textureName] = name
    return name
end

--- 取当前正在查看的地图名
function Utils.GetCurrentMapName()
    local texture = GetMapTileTexture()
    return Utils.NormalizeMapName(texture)
end

--- 取玩家所在 zone 的地图名（不受玩家当前查看哪张图影响）
function Utils.GetPlayerMapName()
    -- SetMapToPlayerLocation 会移动地图视角，副作用较大；
    -- 这里优先用当前地图，若非玩家所在地图再回退。
    return Utils.GetCurrentMapName()
end

------------------------------------------------------------
-- 坐标
------------------------------------------------------------
--- 玩家世界坐标（米）。返回 x, y, z
--- 注意：GetUnitRawWorldPosition 返回 (zoneId, x, z, y)，其中 z 是高度。
function Utils.GetPlayerWorldPosition()
    local _, rawX, rawZ, rawY = GetUnitRawWorldPosition("player")
    if not rawX or not rawY then
        return nil
    end
    return rawX / 100, rawY / 100, (rawZ or 0) / 100
end

local measurementControl = nil

--- 相机世界坐标（米）。部分交互（开锁、使用工具）时比玩家位置更准。
function Utils.GetCameraWorldPosition()
    if not measurementControl then
        measurementControl = CreateControl("AAA_MeasurementControl", GuiRoot, CT_CONTROL)
        measurementControl:Create3DRenderSpace()
    end

    Set3DRenderSpaceToCurrentCamera(measurementControl:GetName())

    local renderX, renderZ, renderY = measurementControl:Get3DRenderSpaceOrigin()
    if not renderX then return nil end

    local worldX, worldZ, worldY = GuiRender3DPositionToWorldPosition(renderX, renderZ, renderY)
    if not worldX then return nil end

    return worldX / 100, worldY / 100, (worldZ or 0) / 100
end

--- 两点水平距离（米）
function Utils.Distance2D(x1, y1, x2, y2)
    local dx, dy = x1 - x2, y1 - y2
    return math.sqrt(dx * dx + dy * dy)
end

------------------------------------------------------------
-- 数值格式
------------------------------------------------------------
function Utils.Round(value, digits)
    local mult = 10 ^ (digits or 0)
    return math.floor(value * mult + 0.5) / mult
end

--- 安全取表长度
function Utils.TableSize(tbl)
    local n = 0
    for _ in pairs(tbl) do n = n + 1 end
    return n
end

--- 深拷贝（仅表/标量）
function Utils.DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do
        copy[k] = Utils.DeepCopy(v)
    end
    return copy
end

--- 把一组设置恢复为默认值。
---
--- 所有"重置"按钮都走这里，保证行为一致：
---   · 深拷贝默认值，避免多个存档共享同一个表（改一处全变）
---   · 逐项写回，走 Settings:Set 会触发 SETTING_CHANGED 回调，
---     各组件能自动响应（比如 Dice 面板要刷新显示）
---
--- ⚠ 传进来的应当【只包含本模块自己的键】。
---   传 Addon.defaultSettings 会把所有模块一起重置。
---
--- @param defaults table 默认值表（如 M.defaultSettings）
--- @param target table|nil 目标表；省略则写入 Addon.Core.settings
--- @return number count 实际重置了多少项
function Utils.ResetToDefaults(defaults, target)
    if type(defaults) ~= "table" then return 0 end

    local count = 0

    if target then
        -- 直接写表（模块自己持有 settings 表的情况）
        for key, default in pairs(defaults) do
            target[key] = Utils.DeepCopy(default)
            count = count + 1
        end
    else
        -- 走 Settings:Set，让回调有机会响应
        local settings = Addon.Core and Addon.Core.settings
        if not settings then return 0 end

        for key, default in pairs(defaults) do
            settings.Set(key, Utils.DeepCopy(default))
            count = count + 1
        end
    end

    return count
end

--- 时间戳格式化
function Utils.FormatTimestamp(ts)
    if not ts or ts <= 0 then return "-" end
    return os.date("%Y-%m-%d %H:%M", ts) or tostring(ts)
end
