--[[
    Aethluna Antiquities Assistant
    Modules/AntiquariansEye/Options.lua -- 鉴宝者之眼设置组

    统一面板里的一个分组。

    ══════════════════════════════════════════════════════════════
    关于"屏蔽原生提示"
    ══════════════════════════════════════════════════════════════

    这一项不再作为设置暴露给玩家——它固定开启。
    插件存在的意义就是替代并屏蔽原生提示，留着开关只会让人
    不小心关掉后以为插件坏了。相关逻辑见 NativePrompt.lua。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquariansEye
local Utils = Addon.Core.utils

local Options = {}
M.RegisterModule("options", Options)

-- 按键绑定字符串统一由 Core/Bindings.lua 注册。
-- 那文件紧跟 Locales 加载，早于这里，能保证游戏解析
-- UI/Bindings.xml 时字符串已经存在。

------------------------------------------------------------
-- 初始化
------------------------------------------------------------
function Options.Initialize()

    zo_callLater(function()
        Options.RegisterSection()
    end, 150)
end

------------------------------------------------------------
-- 按键绑定：读取当前键位 / 跳转到原生设置页
------------------------------------------------------------

--- 把 keycode + 修饰键转成可读文本（如 "Ctrl + E"）。
local function FormatKeybind(keycode, m1, m2, m3, m4)
    if not keycode or keycode == 0 then return "" end

    local parts = {}

    -- ── 修饰键 ──
    --
    -- 不能用数字猜（m1=1 是 Ctrl 还是 Shift 取决客户端）。
    -- 官方提供了匹配函数，直接问它"这个键位含不含 Ctrl/Shift/Alt"。
    local function HasMod(which)
        if type(ZO_Keybindings_DoesKeyMatchAnyModifiers) ~= "function" then
            return false
        end
        local ok, v = pcall(ZO_Keybindings_DoesKeyMatchAnyModifiers,
            which, m1, m2, m3, m4)
        return ok and v == true
    end

    if HasMod(KEY_CTRL)  then parts[#parts + 1] = "Ctrl"  end
    if HasMod(KEY_SHIFT) then parts[#parts + 1] = "Shift" end
    if HasMod(KEY_ALT)   then parts[#parts + 1] = "Alt"   end

    -- ── 主键名 ──
    --
    -- GetKeyName 返回的是 SI_ 常量 id，要用 GetString 转成文本。
    local name
    if type(GetKeyName) == "function" then
        local ok, keyNameId = pcall(GetKeyName, keycode)
        if ok and keyNameId ~= nil then
            if type(GetString) == "function" then
                local ok2, s = pcall(GetString, keyNameId)
                if ok2 and type(s) == "string" and s ~= "" then
                    name = s
                end
            end
            -- GetKeyName 有时直接返回字符串
            if not name and type(keyNameId) == "string" and keyNameId ~= "" then
                name = keyNameId
            end
        end
    end

    parts[#parts + 1] = name or ("Key" .. tostring(keycode))

    -- ── 拼接 ──
    --
    -- 用白色高亮整段按键名，连接符用暗灰色区分。
    --
    -- 主键本身可能就是加号（"小键盘 +"），所以不能只靠加号形状
    -- 区分，而是靠颜色：按键统一亮白，中间的分隔符暗下来。
    local KEY_COLOR   = "|c66ccff"    -- 按键：青色
    local SEP_COLOR   = "|cffffff"    -- 连接符：白色

    if #parts == 1 then
        return KEY_COLOR .. parts[1] .. "|r"
    end

    local out = {}
    for i, part in ipairs(parts) do
        if i > 1 then
            out[#out + 1] = SEP_COLOR .. " + " .. "|r"
        end
        out[#out + 1] = KEY_COLOR .. part .. "|r"
    end

    return table.concat(out)
end

--- 读取本插件"使用鉴宝者之眼"当前绑定的按键文本。
--- 未绑定时返回 nil。
function Options.GetEyeKeybindText()
    if type(GetActionIndicesFromName) ~= "function" then return nil end
    if type(GetActionBindingInfo) ~= "function" then return nil end

    -- 返回 3 个值：layerIndex, categoryIndex, actionIndex
    local r = { pcall(GetActionIndicesFromName, "AAA_USE_EYE") }
    if not r[1] then return nil end

    local layerIndex, categoryIndex, actionIndex = r[2], r[3], r[4]
    if not layerIndex or not categoryIndex or not actionIndex then
        return nil
    end

    -- 一个动作可以有多个键位，取第一个非空的
    for keyIndex = 1, 4 do
        local ok2, keycode, m1, m2, m3, m4 =
            pcall(GetActionBindingInfo, layerIndex, categoryIndex, actionIndex, keyIndex)

        if ok2 and keycode and keycode ~= 0 then
            local text = FormatKeybind(keycode, m1, m2, m3, m4)
            if text ~= "" then return text end
        end
    end

    return nil
end

--- 打开游戏的「控制 → 按键绑定」页，并滚动到本插件分类。
---
--- 做法：
---   先打开游戏菜单的 InGame 场景，再选中"控制"节点，
---   然后在按键列表里滚动到自己的分类。
function Options.OpenKeybindSettings()
    -- 统一走 Core/KeybindOpen.lua（三个模块共用同一份实现）
    Addon.Core.keybindOpen.Open()
end

------------------------------------------------------------
-- 注册到统一面板
------------------------------------------------------------
function Options.RegisterSection()
    local function S(tag) return Utils.GetString(tag) end
    local btn = M.eyeButton

    local items = {}

    ------------------------------------------------------------
    -- 重置（只重置鉴宝者之眼自己的设置）
    --
    -- 置顶：玩家找重置按钮时通常先看顶部。
    -- 遍历 M.defaultSettings 而不是 Addon.defaultSettings：
    -- 后者是所有模块合并后的表，会把地图的设置也一起重置。
    ------------------------------------------------------------
    table.insert(items, {
        type    = "button",
        name    = S("EYE_OPT_RESET_ALL"),
        warning = S("EYE_OPT_RESET_ALL_WARNING"),
        func    = function()
            -- 统一走 Utils:ResetToDefaults：
            -- 遍历 M.defaultSettings（只含 Eye 自己的键），
            -- 以后新增设置项不用改这里。
            Utils.ResetToDefaults(M.defaultSettings)

            -- 有些设置改动后需要主动应用
            if btn then
                if btn.ApplyDragState then pcall(btn.ApplyDragState, btn) end
                if btn.ResetPosition then pcall(btn.ResetPosition, btn) end
                if btn.UpdatePollingState then pcall(btn.UpdatePollingState, btn) end
            end

            local LAM = LibAddonMenu2
            local coreOptions = Addon.Core and Addon.Core.options
            if LAM and LAM.RefreshPanel and coreOptions and coreOptions.PANEL_ID then
                pcall(function()
                    LAM:RefreshPanel(coreOptions.PANEL_ID)
                end)
            end

            Utils.Print(Utils.GetString("MSG_RESET_DONE"))
        end,
        width   = "full",
    })

    table.insert(items, { type = "divider" })

    ------------------------------------------------------------
    -- 功能设置
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type    = "checkbox",
            name    = S("EYE_OPT_USE_NATIVE"),
            tooltip = S("EYE_OPT_USE_NATIVE_TOOLTIP"),
            getFunc = function() return M.settings.eyeUseNative == true end,
            setFunc = function(value)
                M.settings.eyeUseNative = value
                -- 交给统一的轮询状态更新函数处理启停
                if btn and btn.UpdatePollingState then
                    pcall(btn.UpdatePollingState, btn)
                end
            end,
            default = false,
        })

        table.insert(sub, {
            type    = "slider",
            name    = S("EYE_OPT_UPDATE_INTERVAL"),
            tooltip = S("EYE_OPT_UPDATE_INTERVAL_TOOLTIP"),
            min     = 50,
            max     = 1000,
            step    = 10,
            getFunc = function() return M.settings.eyeUpdateInterval end,
            setFunc = function(value)
                M.settings.eyeUpdateInterval = value
                if btn and btn.state.isUpdateActive then
                    btn.StopUpdate()
                    btn.StartUpdate()
                end
            end,
            default = 100,
        })

        table.insert(sub, {
            type    = "checkbox",
            name    = S("EYE_OPT_DRAG"),
            tooltip = S("EYE_OPT_DRAG_TOOLTIP"),
            getFunc = function() return M.settings.eyeDragEnabled end,
            setFunc = function(value)
                M.settings.eyeDragEnabled = value
                if btn then btn.ApplyDragState() end
            end,
            default = true,
        })

        table.insert(sub, {
            type    = "checkbox",
            name    = S("EYE_OPT_ZONE_MSG"),
            getFunc = function() return M.settings.eyeZoneMsgEnabled end,
            setFunc = function(value) M.settings.eyeZoneMsgEnabled = value end,
            default = true,
        })

        table.insert(sub, {
            type    = "checkbox",
            name    = S("EYE_OPT_CD_MSG"),
            getFunc = function() return M.settings.eyeCDMsgEnabled end,
            setFunc = function(value) M.settings.eyeCDMsgEnabled = value end,
            default = true,
        })

        table.insert(items, {
            type     = "submenu",
            name     = S("EYE_SEC_SETTINGS"),
            controls = sub,
            reference = "AAA_Sub_EyeSettings",
        })
    end

    ------------------------------------------------------------
    -- 按钮位置
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type  = "button",
            name  = S("EYE_OPT_RESET_POS"),
            func  = function()
                if btn then btn.ResetPosition() end
                Utils.Print(S("EYE_BUTTON_RESET"))
            end,
            width = "full",
        })

        table.insert(sub, {
            type = "description",
            text = S("EYE_POSITION_HINT"),
        })

        table.insert(items, {
            type     = "submenu",
            name     = S("EYE_SEC_POSITION"),
            controls = sub,
            reference = "AAA_Sub_EyePosition",
        })
    end

    ------------------------------------------------------------
    -- 按键绑定
    --
    -- 显示当前绑定的键，并提供跳转到原生按键绑定页的按钮。
    -- 不在这里直接改键位：ESO 的按键捕获需要专用控件，
    -- 而且在设置面板里抢焦点容易和游戏输入冲突。
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type = "description",
            text = function()
                local ok, key = pcall(Options.GetEyeKeybindText)

                -- 两种状态共用同一句式："使用鉴宝者之眼：<按键>"
                -- 未绑定时把"<按键>"换成灰色"未绑定"。
                if ok and key then
                    return Utils.GetString("EYE_KEYBIND_CURRENT", key)
                end

                return Utils.GetString("EYE_KEYBIND_CURRENT", S("EYE_KEYBIND_UNBOUND"))
            end,
        })

        table.insert(sub, {
            type  = "button",
            name  = S("EYE_KEYBIND_OPEN"),
            func  = function()
                Options.OpenKeybindSettings()
            end,
            width = "full",
        })

        table.insert(items, {
            type     = "submenu",
            name     = S("EYE_SEC_KEYBIND"),
            controls = sub,
            reference = "AAA_Sub_EyeKeybind",
        })
    end

    ------------------------------------------------------------
    -- 命令列表（方便玩家查看）
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type = "description",
            text = S("EYE_COMMANDS_TEXT"),
        })

        table.insert(items, {
            type     = "submenu",
            name     = S("EYE_SEC_COMMANDS"),
            controls = sub,
            reference = "AAA_Sub_EyeCommands",
        })
    end

    Addon.Core.options.AddSection(
        "AntiquariansEye", S("EYE_PANEL_NAME"), items, 20)
end
