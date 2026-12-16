--[[
    Aethluna Antiquities Assistant
    Core/Settings.lua -- 设置框架

    ══════════════════════════════════════════════════════════════
    职责
    ══════════════════════════════════════════════════════════════

    只负责"设置存在哪里、怎么读怎么补默认值"，
    不关心具体有哪些设置项。

    设置项由各模块通过 Addon.RegisterModule(name, tbl, parent, defaults)
    贡献到 Addon.defaultSettings，最终统一落到 AAA_SavedVars.settings。

    ══════════════════════════════════════════════════════════════
    存储结构
    ══════════════════════════════════════════════════════════════

        AAA_SavedVars = {
            version  = 1,
            settings = { ... 所有模块的设置平铺 ... },
            accounts = { ... 各账号各自的点位数据 ... },
        }

    设置之所以平铺而不是按模块嵌套，是为了让键名
    （pinSize、compassRange…）保持简短直观。
--]]

local Addon = AethlunaAA
local Utils = Addon.Core.utils

local Settings = {}
Settings.values = {}
Addon.Core.settings = Settings

-- 纳入全局初始化队列（Core 组件先于模块初始化）
table.insert(Addon.modules, Settings)
Settings.__name = "settings"

function Settings.Initialize()
    AAA_SavedVars = AAA_SavedVars or {}

    local sv = AAA_SavedVars
    sv.version  = sv.version  or Addon.DATA_VERSION
    sv.settings = sv.settings or {}

    -- 收集各模块贡献的默认值
    for _, module in pairs(Addon.Modules) do
        if type(module) == "table" and type(module.defaultSettings) == "table" then
            for k, v in pairs(module.defaultSettings) do
                if Addon.defaultSettings[k] == nil then
                    Addon.defaultSettings[k] = v
                end
            end
        end
    end

    -- 补齐缺失的默认值
    for key, default in pairs(Addon.defaultSettings) do
        if sv.settings[key] == nil then
            if type(default) == "table" then
                sv.settings[key] = Utils.DeepCopy(default)
            else
                sv.settings[key] = default
            end
        end
    end

    Settings.values = sv.settings

    -- 把设置表分发给各模块，模块内组件可直接读 M.settings
    for _, module in pairs(Addon.Modules) do
        if type(module) == "table" and type(module.defaultSettings) == "table" then
            module.settings = sv.settings
        end
    end
end

--- 读一个设置值
function Settings.Get(key, default)
    local v = Settings.values[key]
    if v == nil then return default end
    return v
end

--- 写一个设置值
function Settings.Set(key, value)
    Settings.values[key] = value
    Addon.Core.callbackManager.FireCallbacks(
        Addon.Core.events.SETTING_CHANGED, key, value)
end

--- 取整个设置表（供模块直接读写）
function Settings.GetTable()
    return Settings.values
end