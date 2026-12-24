--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/UI/Options.lua -- 古物线索设置面板

    ══════════════════════════════════════════════════════════════
    菜单结构
    ══════════════════════════════════════════════════════════════

        [重置本模块设置]                  ← 顶部，独立于子菜单

        ▸ 古物信息
              ☑ 显示古物 ID
              ☑ 显示区域 ID
              ☑ 显示挖掘次数

        ▸ 古物线索过期提示
              ☑ 启用过期提示
              提示范围：当前地图 / 全部地图
              提示期限：六个档位

        ▸ 按键绑定
              当前绑定显示
              [打开按键设置]
              [打开线索界面]              ← 点击直接开窗
              [打开线索界面]（绑定项）

        ▸ 命令
              /aaa lead

    ══════════════════════════════════════════════════════════════
    重置按钮
    ══════════════════════════════════════════════════════════════

    只重置本模块的键（遍历 M.defaultSettings），
    不会影响鉴宝者之眼、古物地图标点、通用设置。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Options = {}
M.RegisterModule("options", Options)

local Utils = Addon.Core.utils

------------------------------------------------------------
-- 注册设置面板
------------------------------------------------------------

function Options.Initialize()
    -- 延迟注册，保证排在 AntiquitiesMap 之后
    zo_callLater(function()
        Options.BuildPanel()
    end, 450)
end

function Options.BuildPanel()
    local LAM = LibAddonMenu2

    local function S(tag) return Utils.GetString(tag) end

    local options = {}

    ------------------------------------------------------------
    -- 重置本模块设置
    --
    -- 用 M.defaultSettings 而不是 Addon.defaultSettings：
    -- 后者是所有模块合并后的表，会把别的模块也重置掉。
    ------------------------------------------------------------
    table.insert(options, {
        type    = "button",
        name    = S("LEADS_OPT_RESET"),
        warning = S("LEADS_OPT_RESET_WARNING"),
        func    = function()
            Utils.ResetToDefaults(M.defaultSettings, M.settings)

            -- 提示器按新设置重新初始化
            if M.notifier and M.notifier.Initialize then
                M.notifier.Initialize(M.notifier)
            end

            -- 窗口刷新
            if M.window and M.window.OnSettingChanged then
                M.window.OnSettingChanged(M.window)
            end

            local lam = LibAddonMenu2
            if lam and lam.RefreshPanel and Addon.Core.options.PANEL_ID then
lam:RefreshPanel(Addon.Core.options.PANEL_ID)
            end

            Utils.Print(Utils.GetString("MSG_RESET_DONE"))
        end,
        width   = "full",
    })

    table.insert(options, { type = "divider" })

    ------------------------------------------------------------
    -- 子菜单一：过期提示
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type    = "checkbox",
            name    = S("LEADS_OPT_EXPIRY_ENABLED"),
            tooltip = S("LEADS_OPT_EXPIRY_ENABLED_TOOLTIP"),
            getFunc = function() return M.settings.leadsExpiryEnabled ~= false end,
            setFunc = function(value)
                M.settings.leadsExpiryEnabled = value
                if M.notifier and M.notifier.OnSettingChanged then
                    M.notifier.OnSettingChanged(M.notifier,
                        "leadsExpiryEnabled", value)
                end
            end,
            default = true,
        })

        table.insert(sub, {
            type    = "dropdown",
            name    = S("LEADS_OPT_EXPIRY_SCOPE"),
            tooltip = S("LEADS_OPT_EXPIRY_SCOPE_TOOLTIP"),
            choices = { S("LEADS_SCOPE_CURRENT"), S("LEADS_SCOPE_ALL") },
            choicesValues = { "current", "all" },
            getFunc = function()
                return M.settings.leadsExpiryScope or "all"
            end,
            setFunc = function(value)
                M.settings.leadsExpiryScope = value
                if M.notifier and M.notifier.OnSettingChanged then
                    M.notifier.OnSettingChanged(M.notifier,
                        "leadsExpiryScope", value)
                end
            end,
            default = "current",
        })

        -- 提示期限：五个档位
        --
        -- 只列 MENU_TIERS（1小时/1天/3天/7天/30天）。
        -- 90 天内、90 天以上这两档不在菜单里出现 ——
        -- 作为「过期提示」的阈值跨度太长，没有实际意义。
        -- 但列表的剩余时间列、筛选下拉仍然用完整 TIERS，
        -- 那两档的颜色和判定照常生效。
        local tierChoices, tierValues = {}, {}
        for _, tier in ipairs(M.expiry.MENU_TIERS) do
            tierChoices[#tierChoices + 1] = string.format("|c%s%s|r",
                tier.color, S(tier.locKey))
            tierValues[#tierValues + 1] = tier.id
        end

        table.insert(sub, {
            type    = "dropdown",
            name    = S("LEADS_OPT_EXPIRY_TIER"),
            tooltip = S("LEADS_OPT_EXPIRY_TIER_TOOLTIP"),
            choices = tierChoices,
            choicesValues = tierValues,
            getFunc = function()
                -- 默认 3 = 3 天内
                return M.settings.leadsExpiryTier or 3
            end,
            setFunc = function(value)
                M.settings.leadsExpiryTier = value
                if M.notifier and M.notifier.OnSettingChanged then
                    M.notifier.OnSettingChanged(M.notifier,
                        "leadsExpiryTier", value)
                end
            end,
            default = 3,
        })

        table.insert(options, {
            type      = "submenu",
            name      = S("LEADS_SEC_EXPIRY"),
            controls  = sub,
            reference = "AAA_Sub_LeadsExpiry",
        })
    end

    ------------------------------------------------------------
    -- 子菜单二：按键绑定
    ------------------------------------------------------------
    do
        local sub = {}

        -- 当前绑定显示
        table.insert(sub, {
            type = "description",
            text = function()
                return S("LEADS_KEYBIND_CURRENT_DESC") ..
                    Addon.Core.keybindText.GetOrUnbound("AAA_OPEN_LEADS")
            end,
        })

        -- 跳转到游戏的按键绑定界面
        --
        -- 走 Core/KeybindOpen.lua 的共享实现：打开游戏菜单的「控制」页，
        -- 并选中 libAddonKeybinds 的「Addon Keybinds」条目。
        --
        -- 注意：SCENE_MANAGER 里没有 "keybindings" 这个场景，
        -- 之前直接 Show("keybindings") 点了没反应。
        table.insert(sub, {
            type  = "button",
            name  = S("LEADS_KEYBIND_OPEN_SETTINGS"),
            func  = function()
                Addon.Core.keybindOpen.Open()
            end,
            width = "full",
        })

        -- 直接打开窗口（等同于按快捷键）
        table.insert(sub, {
            type  = "button",
            name  = S("LEADS_BTN_OPEN_WINDOW"),
            func  = function()
                M.OpenWindow()
            end,
            width = "full",
        })

        table.insert(options, {
            type      = "submenu",
            name      = S("LEADS_SEC_KEYBIND"),
            controls  = sub,
            reference = "AAA_Sub_LeadsKeybind",
        })
    end

    ------------------------------------------------------------
    -- 子菜单三：命令
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type = "description",
            text = S("LEADS_COMMANDS_TEXT"),
        })

        table.insert(options, {
            type      = "submenu",
            name      = S("LEADS_SEC_COMMANDS"),
            controls  = sub,
            reference = "AAA_Sub_LeadsCommands",
        })
    end

    ------------------------------------------------------------
    -- 古物信息（排在过期提示前面）
    ------------------------------------------------------------
    do
        local sub = {}

        table.insert(sub, {
            type    = "checkbox",
            name    = S("LEADS_OPT_SHOW_ID"),
            tooltip = S("LEADS_OPT_SHOW_ID_TOOLTIP"),
            getFunc = function()
                return M.settings.leadsShowId == true
            end,
            setFunc = function(value)
                M.settings.leadsShowId = value
                if M.window and M.window.RefreshList then
                    M.window.RefreshList()
                end
            end,
            default = false,
        })

        table.insert(sub, {
            type    = "checkbox",
            name    = S("LEADS_OPT_SHOW_ZONE_ID"),
            tooltip = S("LEADS_OPT_SHOW_ZONE_ID_TOOLTIP"),
            getFunc = function()
                return M.settings.leadsShowZoneId == true
            end,
            setFunc = function(value)
                M.settings.leadsShowZoneId = value
                if M.window and M.window.RefreshList then
                    M.window.RefreshList()
                end
            end,
            default = false,
        })

        table.insert(sub, {
            type    = "checkbox",
            name    = S("LEADS_OPT_SHOW_EXCAVATION_COUNT"),
            tooltip = S("LEADS_OPT_SHOW_EXCAVATION_COUNT_TOOLTIP"),
            getFunc = function()
                return M.settings.leadsShowExcavationCount == true
            end,
            setFunc = function(value)
                M.settings.leadsShowExcavationCount = value
                if M.window and M.window.RefreshList then
                    M.window.RefreshList()
                end
            end,
            default = false,
        })

        -- 插到过期提示前面：古物信息优先显示
        table.insert(options, 3, {
            type      = "submenu",
            name      = S("LEADS_SEC_INFO"),
            controls  = sub,
            reference = "AAA_Sub_LeadsInfo",
        })
    end

    Addon.Core.options.AddSection(
        "AntiquitiesLeads", S("LEADS_PANEL_NAME"), options, 25)

end
