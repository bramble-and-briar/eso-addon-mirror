--[[
    Aethluna Antiquities Assistant
    Modules/AntiquariansEye/AntiquariansEye.lua -- 鉴宝者之眼助手模块入口

    ══════════════════════════════════════════════════════════════
    本模块包含两个功能
    ══════════════════════════════════════════════════════════════

    1. 鉴宝者之眼快捷按钮
       · 屏幕中央显示一个可拖动的按钮，点击即使用"鉴宝者之眼"
       · 显示冷却倒计时，冷却结束时聊天提示

    2. 屏蔽原生古物提示
       · 关掉 ESO 自带的"使用鉴宝者之眼"交互提示
       · 不关闭古物系统本身，也不影响手动使用

    ══════════════════════════════════════════════════════════════
    子组件
    ══════════════════════════════════════════════════════════════

        eyeButton     快捷按钮（图标 / 冷却 / 拖动）
        nativePrompt  屏蔽原生提示
        options       设置面板

    ══════════════════════════════════════════════════════════════
    设置项
    ══════════════════════════════════════════════════════════════

        eyeUpdateInterval   按钮刷新间隔（毫秒）
        eyeDragEnabled      允许拖动按钮
        eyeZoneMsgEnabled   进出古物区域时聊天提示
        eyeCDMsgEnabled     鉴宝者之眼就绪时聊天提示
--]]

local Addon = AethlunaAA
local M = {}
M.__name = "AntiquariansEye"
M.components = {}

Addon.Modules.AntiquariansEye = M

------------------------------------------------------------
-- 默认设置
------------------------------------------------------------
M.defaultSettings = {
    eyeUpdateInterval   = 100,
    eyeDragEnabled      = true,
    eyeZoneMsgEnabled   = true,
    eyeCDMsgEnabled     = true,
    eyeButtonPoint      = "CENTER",
    eyeButtonRelPoint   = "CENTER",
    eyeButtonOffsetX    = 0,
    eyeButtonOffsetY    = 0,

    -- 使用原生鉴宝者之眼工具。
    --
    -- 关闭（默认）：插件接管
    --   · 屏蔽游戏原生的"使用鉴宝者之眼"提示
    --   · 显示插件自己的鉴宝者之眼按钮
    --   · 轮询冷却与区域状态
    --
    -- 开启：完全交还给游戏
    --   · 不屏蔽原生提示
    --   · 不显示插件按钮
    --   · 不轮询（定时器根本不启动）
    eyeUseNative = false,
}

------------------------------------------------------------
-- 组件注册
------------------------------------------------------------
function M.RegisterModule(name, tbl)
    assert(type(name) == "string", "component name must be a string")
    assert(type(tbl) == "table", "component '" .. tostring(name) .. "' is not a table")

    M[name] = tbl
    tbl.__name = name
    tbl.__owner = M
    table.insert(M.components, tbl)
    table.insert(Addon.modules, tbl)

    return tbl
end

M.RegisterForEvent = M.RegisterModule

------------------------------------------------------------
-- 近期初始化
------------------------------------------------------------
function M.Initialize()
    -- 子组件已由 Addon:InitializeModules 按注册顺序初始化。
    -- 但组件在 Initialize 期间需要读 M.settings，
    -- 而 Settings 框架的初始化可能尚未灌入值，
    -- 这里提供一个始终可用的兜底表。
    if not M.settings then
        M.settings = Addon.Core.settings.GetTable() or {}
        for k, v in pairs(M.defaultSettings) do
            if M.settings[k] == nil then
                M.settings[k] = v
            end
        end
    end
end

------------------------------------------------------------
-- 对外 API
------------------------------------------------------------

--- 当前是否在古物区域
function M.IsInAntiquityArea()
    if M.eyeButton then
        return M.eyeButton.IsInAntiquityMode()
    end
    return false
end

--- 使用鉴宝者之眼。
---
--- 按键绑定和斜杠命令的统一入口。
--- 不直接暴露内部组件 eyeButton，是为了让对外 API 保持稳定，
--- 内部结构以后再调整也不影响调用方。
function M.UseEye()
    if not M.eyeButton then return end
    return M.eyeButton.HandleUseEye()
end

------------------------------------------------------------
-- 按键绑定入口
--
-- Bindings.xml 实际调用的是 Core/Init.lua 里的
-- AethlunaAntiquitiesAssistant_UseEye，它再转到这里。
-- 这个方法保留下来，方便斜杠命令和其他模块调用。
------------------------------------------------------------
function M.KeybindUseEye()
    M.UseEye()
end

------------------------------------------------------------
-- 诊断：输出按键链路各环节状态
------------------------------------------------------------
function M.PrintDiagnostics()
    local U = Addon.Core.utils
    local function S(key) return U.GetString(key) end

    U.Print("|c66ccff" .. S("DBG_EYE_HEADER") .. "|r")

    local btn = M.eyeButton
    U.Print(S("DBG_EYE_COMPONENT"), btn and S("DBG_READY") or S("DBG_NOT_CREATED"))

    if btn then
        U.Print(S("DBG_EYE_COLLECTIBLE"), tostring(btn.GetEyeID()) or "nil")
        U.Print("isUIBlocked: %s", tostring(btn.state and btn.state.isUIBlocked))
        U.Print(S("DBG_IN_ANTIQUITY"), tostring(btn.IsInAntiquityMode()))
        U.Print(S("DBG_DRAG_ENABLED"), tostring(M.settings.eyeDragEnabled))
    end

    U.Print(S("DBG_SCRYING_API"),
        type(GetAntiquityScryingToolCollectibleId) == "function" and S("DBG_EXISTS") or S("DBG_MISSING"))
    U.Print(S("DBG_BLOCKED_API"),
        type(IsCollectibleBlocked) == "function" and S("DBG_EXISTS") or S("DBG_MISSING"))
    U.Print(S("DBG_USE_API"),
        type(UseCollectible) == "function" and S("DBG_EXISTS") or S("DBG_MISSING"))
    U.Print(S("DBG_GLOBAL_BIND"),
        type(AethlunaAntiquitiesAssistant_UseEye) == "function" and S("DBG_EXISTS") or S("DBG_ABSENT"))

    U.Print(S("DBG_LAST_ERROR"),
        tostring(M.lastUseEyeError or M.lastKeybindError or S("DBG_NONE")))
end
