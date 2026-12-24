--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/AntiquitiesLeads.lua -- 古物线索模块入口

    ══════════════════════════════════════════════════════════════
    功能
    ══════════════════════════════════════════════════════════════

    1. 古物线索列表窗口
       · 五个筛选项：区域 / 品质 / 类型 / 状态 / 到期时间
       · 五列显示：古物名 / 状态 / 套装或类型 / 区域 / 剩余时间
       · 五种排序 + 反向

    2. 线索过期提示
       · 切换地图时在聊天框提示即将过期的线索
       · 提示范围：当前地图 / 全部地图
       · 提示期限：六个档位（1 小时 ~ 90 天以上）

    3. 发送线索到聊天栏
       · 右键列表中的任一条线索，可选择只发送古物名称，或同时发送古物名称和线索来源
       · 线索来源里的重点内容会转成中文「」 / 英文双引号
       · 关闭线索窗口时，右键菜单会同步关闭

    ══════════════════════════════════════════════════════════════
    子组件
    ══════════════════════════════════════════════════════════════

        scanner   全量扫描 + 缓存
        state     六态判定
        type      类型反推
        expiry    到期时间分档
        zones     可考古区域清单
        sources   线索来源硬编码表（按古物 ID）
        notifier  切图过期提示
        options   设置面板
        window    主窗口

    ══════════════════════════════════════════════════════════════
    设置项
    ══════════════════════════════════════════════════════════════

        leadsExpiryEnabled   启用过期提示
        leadsExpiryScope     提示范围："current" / "all"
        leadsExpiryTier      提示期限档位：1-7（菜单只列 1-5）
        leadsWindowPoint     窗口锚点
        leadsWindowRelPoint  窗口相对锚点
        leadsWindowOffsetX   窗口 X 偏移
        leadsWindowOffsetY   窗口 Y 偏移
--]]

local Addon = AethlunaAA
local M = {}
M.__name = "AntiquitiesLeads"
M.components = {}

Addon.Modules.AntiquitiesLeads = M

------------------------------------------------------------
-- 默认设置
------------------------------------------------------------

M.defaultSettings = {
    -- 过期提示总开关
    leadsExpiryEnabled = true,

    -- 提示范围
    --   "current"  只提示当前区域的
    --   "all"      提示全部区域的
    leadsExpiryScope = "all",

    -- 提示期限档位（对应 Expiry.TIERS 的 id）
    --   1 = 1 小时内
    --   2 = 1 天内
    --   3 = 3 天内   ← 默认
    --   4 = 7 天内
    --   5 = 30 天内
    --   6 = 90 天内（菜单里不显示）
    --   7 = 90 天以上（菜单里不显示）
    leadsExpiryTier = 3,

    -- 窗口位置与大小（拖动/缩放后自动保存）
    leadsWindowLeft      = nil,     -- nil 表示用默认居中
    leadsWindowTop       = nil,
    leadsWindowWidth     = 1100,
    leadsWindowHeight    = 720,

    -- ── 筛选与排序的记忆 ──
    --
    -- 存的是「与默认值不同的部分」，不是完整快照。
    -- 这样默认值改了以后，玩家没动过的维度会自动跟着变。
    --
    -- 结构见 UI/Window.lua 的 SaveFilterState / RestoreFilterState。
    leadsFilterState = nil,         -- 筛选状态（nil = 全用默认）
    leadsSortKey     = nil,         -- 排序键（nil = 默认 stateRank）
    leadsSortOrder   = nil,         -- 排序方向（nil = 默认升序）

    -- 古物信息显示选项
    leadsShowId      = false,   -- 在古物名称前显示 (ID)
    leadsShowZoneId  = false,   -- 在区域名称前显示 (区域 ID)
    leadsShowExcavationCount = false,  -- 在状态后面显示 (挖掘次数)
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
-- 初始化
------------------------------------------------------------

function M.Initialize()
    -- 子组件已由 Addon.InitializeModules 按注册顺序初始化。
    -- 但组件在 Initialize 期间可能需要读 M.settings，
    -- 这里提供兜底，避免时序问题。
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

--- 打开古物线索窗口。
---
--- 快捷键、斜杠命令、设置面板按钮的统一入口。
function M.OpenWindow()
    if M.window and M.window.Show then
        M.window.Show()
    end
end

--- 关闭古物线索窗口。
function M.CloseWindow()
    if M.window and M.window.Hide then
        M.window.Hide()
    end
end

--- 切换窗口显示状态。
function M.ToggleWindow()
    if M.window and M.window.Toggle then
        M.window.Toggle()
    end
end

--- 窗口当前是否打开。
function M.IsWindowOpen()
    if M.window and M.window.IsShown then
        return M.window.IsShown()
    end
    return false
end
