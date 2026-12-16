--[[
    Aethluna Antiquities Assistant
    Core/Init.lua -- 命名空间、模块注册、加载入口

    ══════════════════════════════════════════════════════════════
    命名空间结构
    ══════════════════════════════════════════════════════════════

        AAA                         全局根（唯一全局变量）
        ├── Core                    通用能力
        │   ├── utils               本地化 / 日志 / 地图名 / 坐标
        │   ├── callbackManager     事件总线
        │   └── settings            设置读写
        └── Modules                 功能模块
            └── AntiquitiesMap      古物标点（当前唯一模块）

    未来新增功能时，在 Modules/ 下放一个新目录，用一个
    "<Name>.lua" 作为入口注册到 Addon.Modules 即可，互不干扰。

    ══════════════════════════════════════════════════════════════
    模块注册机制
    ══════════════════════════════════════════════════════════════

    每个模块由两部分组成：
      · 若干内部文件，注册为模块的子组件（不暴露到 AAA 顶层）
      · 一个入口文件，注册为 Addon.Modules.<Name>，负责初始化顺序

    初始化顺序：
      Core 组件 → 各模块入口 → 各模块内部组件
--]]

local ADDON_NAME = "AethlunaAntiquitiesAssistant"

------------------------------------------------------------
-- 命名空间
------------------------------------------------------------
-- 全局命名空间
--
-- 只用全名，不提供 AAA 之类的短别名——
-- 短名很容易和其他插件撞车（比如各种 "AAA"、"AA"、"AMA"）。
------------------------------------------------------------
-- 全局命名空间
--
-- ══════════════════════════════════════════════════════════════
-- 为什么叫 AethlunaAA 而不是插件全名
-- ══════════════════════════════════════════════════════════════
--
-- 实测发现：名字与插件名完全相同时，ESO 的全局环境里
-- "AethlunaAntiquitiesAssistant" 会是一个 userdata 而不是 table。
-- 它是引擎/UI 系统为这个插件创建的同名对象。
--
-- 后果：
--   X = X or {}          -- userdata 是真值，这行不会生效
--   X.name = ...         -- 往 userdata 写字段直接抛错
--   → 整个 Init.lua 中断，命名空间永远是 nil
--
-- 所以命名空间必须与插件名错开。
-- 插件标识（ADDON_NAME）仍然是全名，只是 Lua 里的表叫 AethlunaAA。
------------------------------------------------------------
if type(AethlunaAA) ~= "table" then
    AethlunaAA = {}
end
local Addon = AethlunaAA
Addon.name        = ADDON_NAME

-- 构建期配置（见 Core/Config.lua，已挂在 AethlunaAA.Config）
Addon.Config      = Addon.Config or {}

Addon.version     = Addon.Config.version or "?"
Addon.author      = "Aethluna"
Addon.displayName = "Aethluna Antiquities Assistant"

Addon.Core    = Addon.Core    or {}
Addon.Modules = Addon.Modules or {}

------------------------------------------------------------
-- 存档参数
--
-- 这里的 "AAA_SavedVars" 是刻意保留的：
-- 它是 SavedVariables 的全局变量名，改了会导致玩家现有数据全部丢失。
-- SavedVariables 名只在插件内部使用，不会和其他插件冲突
-- （每个插件的 SavedVariables 是独立命名空间）。
------------------------------------------------------------
Addon.savedVarsName    = "AAA_SavedVars"
Addon.savedVarsVersion = 1

------------------------------------------------------------
-- 数据格式版本
--
-- 存档结构变化时递增，用于将来可能的迁移判断。
------------------------------------------------------------
Addon.DATA_VERSION = 1

------------------------------------------------------------
-- 坐标来源
------------------------------------------------------------
Addon.SOURCE = {
    DIGSITE = 1,
    PLAYER  = 2,
    CAMERA  = 3,
    MERGED  = 4,
}

------------------------------------------------------------
-- 默认设置
--
-- 顶层只放"跨模块"的设置。
-- 各模块自己的设置放在模块内的 defaults 里，由模块注册时合并进来。
--
-- ⚠ CORE_SETTING_KEYS 必须与下面的表保持同步。
--   它用来让"重置通用设置"只动核心字段，
--   而不会波及各模块（Addon.defaultSettings 是合并后的总表）。
--   新增核心设置时，这里和下面的表都要加。
--
-- 注：language 已移除 —— 本地化改为 manifest 的 $(language) 动态加载，
--     语言完全跟随客户端，不再存进存档。
------------------------------------------------------------
Addon.CORE_SETTING_KEYS = { "debugMode" }

Addon.defaultSettings = {
    debugMode = false,   -- 设为 true 时在聊天框输出调试信息
}

------------------------------------------------------------
-- 模块系统
------------------------------------------------------------
Addon.modules = {}          -- 平铺的初始化队列（保持顺序）
Addon.failedModules = {}

--- 注册一个组件。
--- @param name string       注册名
--- @param tbl table         组件表，需实现 :Initialize()，可选 :Finalize()
--- @param parent table|nil  挂载到哪个命名空间（默认 AAA 顶层）
--- @param defaults table|nil 该组件贡献的默认设置（会合并进 Addon.defaultSettings）
function Addon.RegisterModule(name, tbl, parent, defaults)
    if type(name) ~= "string" then
        d("|cff5555AAA: RegisterModule called with bad name: " .. tostring(name) .. "|r")
        return
    end
    if type(tbl) ~= "table" then
        d("|cff5555AAA: RegisterModule('" .. name .. "') called with nil/invalid table|r")
        return
    end

    parent = parent or Addon
    parent[name] = tbl
    tbl.__name = name
    tbl.__parent = parent

    -- 合并该组件的默认设置
    if type(defaults) == "table" then
        for k, v in pairs(defaults) do
            if Addon.defaultSettings[k] == nil then
                Addon.defaultSettings[k] = v
            end
        end
    end

    table.insert(Addon.modules, tbl)
    return tbl
end

--- 按顺序初始化全部组件。
--- 每个组件单独 pcall，某个出错时只跳过它，不影响其他组件。
function Addon.InitializeModules()
    local failed = {}

    local function RunPhase(methodName)
        for _, tbl in ipairs(Addon.modules) do
            if type(tbl[methodName]) == "function" then
                local ok, err = pcall(tbl[methodName], tbl)
                if not ok then
                    table.insert(failed, tbl.__name or "?")
                    d(string.format("|cff5555AAA: %s.%s failed: %s|r",
                        tostring(tbl.__name), methodName, tostring(err)))
                end
            end
        end
    end

    RunPhase("Initialize")
    RunPhase("Finalize")

    Addon.failedModules = failed
    return failed
end

------------------------------------------------------------
-- 黑名单
--
-- 名单里的账户直接跳过整个插件：不初始化模块、不注册面板、
-- 不打聊天消息。名单在 Core/Config.lua 的 blacklist 里。
--
-- GetDisplayName() 返回的就是 "@账号名" 格式，和名单里的写法一致。
------------------------------------------------------------

--- 当前账户是否在配置的黑名单里。
--- @return boolean blocked
function Addon.IsAccountBlacklisted()
    local cfg = Addon.Config
    if not cfg or type(cfg.blacklist) ~= "table" then return false end

    local account
    if type(GetDisplayName) == "function" then
        local ok, v = pcall(GetDisplayName)
        if ok and type(v) == "string" and v ~= "" then
            account = v
        end
    end

    if not account then return false end

    -- 不区分大小写，避免改成 @TestName / @testname 绕过
    local want = string.lower(account)
    for _, name in ipairs(cfg.blacklist) do
        if type(name) == "string" and string.lower(name) == want then
            return true
        end
    end

    return false
end

------------------------------------------------------------
-- 加载入口
------------------------------------------------------------
local function OnAddOnLoaded(eventCode, addOnName)
    if addOnName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- 黑名单里直接退出，什么都不做
    if Addon.IsAccountBlacklisted() then return end

    local ok, err = pcall(function()
        Addon.InitializeModules()
        Addon.Core.utils.Print(string.format(
            Addon.Core.utils.GetString("MSG_LOADED"), Addon.version))
    end)

    if not ok then
        d("|cff5555AAA failed to load: " .. tostring(err) .. "|r")
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
------------------------------------------------------------
-- 按键绑定入口
--
-- Bindings.xml 的 <Down> 调用的就是这个函数。
-- 函数体在按键按下时才执行，那时所有 Lua 文件都已加载，
-- 但组件仍可能未初始化成功，所以逐层做 nil 检查。
------------------------------------------------------------
function AethlunaAntiquitiesAssistant_UseEye()
    if type(AethlunaAA) ~= "table" then return end
    if AethlunaAA.IsAccountBlacklisted and AethlunaAA.IsAccountBlacklisted() then return end

    local module = AethlunaAA.Modules and AethlunaAA.Modules.AntiquariansEye
    if not module or not module.UseEye then return end

    module.UseEye()
end

------------------------------------------------------------
-- 地图显示开关（快捷键入口）
--
-- 切的是 AntiquitiesMap 的总开关 mapEnabled。
-- 切换后必须让 PinsDriver 重新判定条件：
-- 关掉时要停定时器并释放标记，开回来要能立刻恢复。
------------------------------------------------------------
function AethlunaAntiquitiesAssistant_ToggleMap()
    if type(AethlunaAA) ~= "table" then return end
    if AethlunaAA.IsAccountBlacklisted and AethlunaAA.IsAccountBlacklisted() then return end

    local Map = AethlunaAA.Modules and AethlunaAA.Modules.AntiquitiesMap
    if not Map or type(Map.settings) ~= "table" then return end

    -- 当前角色没启用该模块 → 快捷键不生效
    --
    -- 之前只判断了总开关 mapEnabled，没判断角色。
    -- 结果是被禁用的角色按快捷键照样能切换开关，
    -- 和「这个角色不显示标记」的设定矛盾。
    --
    -- IsCurrentCharacterEnabled 取不到角色 ID 时返回 true
    -- （宁可多显示，也不误伤），所以这里只拦明确禁用的。
    if type(Map.IsCurrentCharacterEnabled) == "function"
       and not Map.IsCurrentCharacterEnabled() then
        return
    end

    Map.settings.mapEnabled = not Map.settings.mapEnabled

    -- 同步驱动状态（停/启定时器 + 清标记）
    local driver = Map.pinsDriver
    if driver and driver.UpdatePollingState then
        pcall(driver.UpdatePollingState, driver)
    end

    -- ── 开启时立刻强制刷新一次 ──
    --
    -- 不这么做的话，重新开启的那一帧用的是上一轮遗留的锚点：
    -- 罗盘标记和 3D 光柱会先出现在旧位置，等 30ms 后的定时器
    -- 跑到才跳回正确位置，视觉上就是"闪一下"。
    --
    -- 这里同步补一次渲染，把第一帧就画到正确位置。
    if Map.settings.mapEnabled and driver and driver.polling then
        pcall(driver.Tick, driver)
    end

    -- 提示玩家当前状态
    local utils = AethlunaAA.Core and AethlunaAA.Core.utils
    if utils and utils.Print and utils.GetString then
        local key = Map.settings.mapEnabled and "MSG_MAP_TOGGLE_ON" or "MSG_MAP_TOGGLE_OFF"
        utils.Print(utils.GetString(key))
    end

    -- 让设置面板里的勾选框立刻反映新状态
    --
    -- 优先精确刷新那一个控件（最轻量，不会重排版面）；
    -- 拿不到控件时退回面板级刷新。
    local refreshed = false
    local cbRef = "AAA_Opt_MapEnabled"
    local okRef, ctrl = pcall(function() return _G[cbRef] end)
    if okRef and type(ctrl) == "table" and ctrl.UpdateValue then
        pcall(ctrl.UpdateValue, ctrl, false)
        refreshed = true
    end

    if not refreshed then
        local coreOptions = AethlunaAA.Core and AethlunaAA.Core.options
        if coreOptions and LibAddonMenu2 and LibAddonMenu2.RefreshPanel
            and coreOptions.PANEL_ID then
            pcall(LibAddonMenu2.RefreshPanel, LibAddonMenu2, coreOptions.PANEL_ID)
        end
    end
end

------------------------------------------------------------
-- 打开 / 关闭古物线索窗口（快捷键入口）
--
-- Bindings.xml 的 <Down> 调用这个全局函数，它再转到模块。
-- 和上面两个入口一样，逐层做 nil 检查：
-- 按键按下时模块可能还没初始化完。
--
-- 快捷键是开关行为：
--   窗口没开 → 打开
--   窗口已开 → 关闭
-- 走 ToggleWindow，不直接调 OpenWindow。
------------------------------------------------------------
function AethlunaAntiquitiesAssistant_OpenLeads()
    if type(AethlunaAA) ~= "table" then return end
    if AethlunaAA.IsAccountBlacklisted and AethlunaAA.IsAccountBlacklisted() then return end

    local Leads = AethlunaAA.Modules and AethlunaAA.Modules.AntiquitiesLeads
    if not Leads then return end

    -- 优先用 ToggleWindow（开关）；老版本没有时退回 OpenWindow
    if Leads.ToggleWindow then
        Leads.ToggleWindow()
    elseif Leads.OpenWindow then
        Leads.OpenWindow()
    end
end