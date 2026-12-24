--[[
    Aethluna Antiquities Assistant
    Core/Settings.lua -- 设置框架

    ══════════════════════════════════════════════════════════════
    职责
    ══════════════════════════════════════════════════════════════

    只负责"设置存在哪里、怎么读怎么补默认值"，
    不关心具体有哪些设置项。

    设置项由各模块通过 Addon.RegisterModule(name, tbl, parent, defaults)
    贡献到 Addon.defaultSettings，最终落到当前账号+服务器的 settings。

    ══════════════════════════════════════════════════════════════
    存储结构
    ══════════════════════════════════════════════════════════════

        AAA_SavedVars = {
            version  = 1,
            accounts = {
                ["@账号名"] = {
                    ["NA Megaserver"] = {
                        settings = { ... 所有模块的设置平铺 ... },
                        mapData  = { ... 点位数据 ... },
                    },
                },
            },
        }

    设置之所以平铺而不是按模块嵌套，是为了让键名
    （pinSize、compassRange…）保持简短直观。

    设置按账号+服务器隔离，与 mapData 同级。旧版本的顶层 settings
    会在初始化时迁移到当前及已有的账号/服务器桶。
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
    sv.accounts = sv.accounts or {}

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

    -- 把当前账号+服务器对应的 settings 绑定到 Settings.values 和各模块。
    -- 如果登录阶段还拿不到账号/服务器，则暂时沿用顶层 settings，
    -- 等在 PLAYER_ACTIVATED 时再迁移。
    local account = Utils.GetAccountName()
    local server  = Utils.GetServerName()

    if account ~= "unknown" and server ~= "unknown" then
        Settings.RefreshScope()
    else
        sv.settings = sv.settings or {}
        Settings.FillDefaults(sv.settings)
        Settings.BindModules(sv.settings)
    end

    -- 账号/服务器切换后重新绑定设置
    if not Settings.scopeEventRegistered
       and type(EVENT_MANAGER) == "table"
       and type(EVENT_MANAGER.RegisterForEvent) == "function"
       and EVENT_PLAYER_ACTIVATED then
        Settings.scopeEventRegistered = true
        EVENT_MANAGER:RegisterForEvent(
            Addon.name .. "_SettingsScope",
            EVENT_PLAYER_ACTIVATED,
            function()
                Settings.RefreshScope()
            end)
    end
end

--- 补齐设置表里缺失的默认值。
function Settings.FillDefaults(settingsTable)
    if type(settingsTable) ~= "table" then return end
    for key, default in pairs(Addon.defaultSettings) do
        if settingsTable[key] == nil then
            if type(default) == "table" then
                settingsTable[key] = Utils.DeepCopy(default)
            else
                settingsTable[key] = default
            end
        end
    end
end

--- 把设置表分发给各模块，模块内组件可直接读 M.settings。
function Settings.BindModules(settingsTable)
    Settings.values = settingsTable
    for _, module in pairs(Addon.Modules) do
        if type(module) == "table" and type(module.defaultSettings) == "table" then
            module.settings = settingsTable
        end
    end
end

--- 把旧版顶层 settings 迁移到已有账号/服务器桶。
--- @return table|nil legacySettings 迁移前的顶层表；没有则为 nil
local function MigrateLegacySettings(sv)
    local legacy = sv.settings
    if type(legacy) ~= "table" then
        sv.settings = nil
        return nil
    end

    for _, byServer in pairs(sv.accounts or {}) do
        if type(byServer) == "table" then
            for _, bucket in pairs(byServer) do
                if type(bucket) == "table"
                   and (type(bucket.mapData) == "table" or type(bucket.settings) == "table")
                   and type(bucket.settings) ~= "table" then
                    bucket.settings = Utils.DeepCopy(legacy)
                end
            end
        end
    end

    sv.settings = nil
    return legacy
end

--- 取当前账号+服务器的数据桶；不存在则创建。
local function GetCurrentBucket(sv)
    local account = Utils.GetAccountName()
    local server  = Utils.GetServerName()

    sv.accounts = sv.accounts or {}

    local byServer = sv.accounts[account]
    if type(byServer) ~= "table" then
        byServer = {}
        sv.accounts[account] = byServer
    end

    local bucket = byServer[server]
    if type(bucket) ~= "table" then
        bucket = {}
        byServer[server] = bucket
    end

    return bucket
end

--- 重新绑定当前账号+服务器的设置。
--- 账号/服务器变化（PLAYER_ACTIVATED）时也会调用。
function Settings.RefreshScope()
    AAA_SavedVars = AAA_SavedVars or {}
    local sv = AAA_SavedVars
    sv.accounts = sv.accounts or {}

    local account = Utils.GetAccountName()
    local server  = Utils.GetServerName()
    if account == "unknown" or server == "unknown" then
        return
    end

    local legacy = MigrateLegacySettings(sv)
    local bucket = GetCurrentBucket(sv)

    if type(bucket.settings) ~= "table" then
        if type(legacy) == "table" then
            bucket.settings = Utils.DeepCopy(legacy)
        else
            bucket.settings = {}
        end
    end

    Settings.FillDefaults(bucket.settings)
    Settings.BindModules(bucket.settings)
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
