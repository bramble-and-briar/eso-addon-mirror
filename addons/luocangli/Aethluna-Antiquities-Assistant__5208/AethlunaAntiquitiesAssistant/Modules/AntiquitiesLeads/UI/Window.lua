--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/UI/Window.lua -- 古物线索主窗口

    ══════════════════════════════════════════════════════════════
    架构说明
    ══════════════════════════════════════════════════════════════

    用游戏自带的组合控件，不自己从零搭：

        ZO_SortFilterList   封装了排序 / 筛选 / 滚动 / 控件复用
        ZO_ScrollList       滚动列表本体
        ZO_SortHeader       可点击排序的表头
        ZO_ScrollableComboBox  筛选下拉

    ══════════════════════════════════════════════════════════════
    筛选下拉的多选
    ══════════════════════════════════════════════════════════════

    游戏自带的 ComboBox 是单选。这里的做法是：

        下拉里每一项代表一个"筛选动作"，不是"筛选值"。
        点「全部区域」 → 清空其他，只看全部
        点「当前区域」 → 切换当前区域开关
        点具体区域   → 切换该区域的勾选状态

    勾选状态用 ASCII 字符表示（* 表示已选中），
    因为 ESO 字体不支持 ☑ / ☐ 这类 Unicode 符号。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Window = {}
M.RegisterModule("window", Window)

local Utils = Addon.Core.utils
local WM    = WINDOW_MANAGER

------------------------------------------------------------
-- 布局常量
------------------------------------------------------------

local ROW_HEIGHT = 28
local FILTER_ORDER = { "zone", "quality", "type", "state", "expiry" }

------------------------------------------------------------
-- 状态
------------------------------------------------------------

local S = {
    filters    = nil,
    allRecords = nil,
    list       = nil,
    combos     = {},
    win        = nil,
    statsLabel = nil,
    warnLabel     = nil,    -- 底部右侧技能警告
    topLevelRegistered = false,  -- 是否已注册到 SCENE_MANAGER

    -- 搜索
    searchPending = false,  -- 合并连续输入用

    -- 列宽缓存（供 SetupRow 用，避免每行重算）
    colWidths = nil,

    -- 行悬浮提示临时限制最大宽度前，InformationTooltip 原来的 maxX
    tooltipMaxX = nil,
}

local function L(tag) return Utils.GetString(tag) end

------------------------------------------------------------
-- 行悬浮提示：线索来源 + 背景高亮
------------------------------------------------------------

local ROW_HOVER_COLOR = { 0.25, 0.45, 0.75, 0.35 }
local SOURCE_HIGHLIGHT_COLOR = "3A92FF"

local function GetAntiquityInfoById(id)
    if type(id) ~= "number" then return nil end

    local name, quality
    if type(GetAntiquityName) == "function" then
        name = GetAntiquityName(id)
    end
    if type(GetAntiquityQuality) == "function" then
        quality = GetAntiquityQuality(id)
    end

    if S.allRecords and ((type(name) ~= "string" or name == "") or quality == nil) then
        for _, rec in ipairs(S.allRecords) do
            if rec.id == id then
                if type(name) ~= "string" or name == "" then
                    name = rec.name
                end
                if quality == nil then
                    quality = rec.quality
                end
                break
            end
        end
    end

    if type(name) ~= "string" or name == "" then
        return nil
    end
    return name, quality
end

--- 用指定颜色代码给线索来源文本染色。
local function ColorSourceText(text, colorHex)
    if type(text) ~= "string" or text == "" then
        return ""
    end
    if type(colorHex) ~= "string" or colorHex == "" then
        return text
    end
    return string.format("|c%s%s|r", colorHex, text)
end

--- 线索来源重点染色（区域、Boss 等统一使用区域蓝色）。
local function ColorSourceHighlight(text)
    return ColorSourceText(text, SOURCE_HIGHLIGHT_COLOR)
end

--- 解析线索来源里的区域占位符：
---   {z}      当前古物所在的挖掘区域
---   {z1578}  指定 zoneId 的区域
local function ResolveSourceZoneTokens(text, currentZone)
    if type(text) ~= "string" then return text end

    return (text:gsub("{z(%d*)}", function(idText)
        local zoneName
        if idText == "" then
            zoneName = currentZone
        else
            local zoneId = tonumber(idText)
            if zoneId and type(GetZoneNameById) == "function" then
                zoneName = GetZoneNameById(zoneId)
            end
        end
        if type(zoneName) ~= "string" or zoneName == "" then
            zoneName = L("LEADS_ZONE_UNKNOWN")
        end
        return ColorSourceHighlight(zoneName)
    end))
end

--- 解析线索来源里的重点染色标记：
---   {h}需要染色的文字{/h}
local function ResolveSourceHighlightTokens(text)
    if type(text) ~= "string" then return text end
    return (text:gsub("{h}(.-){/h}", function(inner)
        return ColorSourceHighlight(inner)
    end))
end

local function GetResolvedSourceText(data)
    local id = data.id
    local zone = data.zoneName
    if type(zone) ~= "string" or zone == "" then
        zone = L("LEADS_ZONE_UNKNOWN")
    end
    local coloredZone = ColorSourceHighlight(zone)

    -- 基础古物：区域基础古物
    -- 基础古物 ID+1 / ID+2：区域挖掘 (ID-1 的古物名) 古物奖励
    if type(id) == "number" and M.state and M.state.IsBasic then
        if M.state.IsBasic(id) then
            return ResolveSourceHighlightTokens(
                string.format(L("LEADS_SOURCE_BASIC"), coloredZone))
        end

        if M.state.IsBasic(id - 1) or M.state.IsBasic(id - 2) then
            local prevName, prevQuality = GetAntiquityInfoById(id - 1)
            prevName = prevName or tostring(id - 1)
            if prevQuality ~= nil and M.quality and type(M.quality.GetHex) == "function" then
                local hex = M.quality.GetHex(prevQuality)
                if type(hex) == "string" and hex ~= "" then
                    prevName = ColorSourceText(prevName, hex)
                end
            end
            return ResolveSourceHighlightTokens(
                string.format(L("LEADS_SOURCE_BASIC_REWARD"), coloredZone, prevName))
        end
    end

    local source = M.sources and M.sources.Get and M.sources.Get(id)
    if not source then
        return L("LEADS_SOURCE_UNKNOWN")
    end
    source = ResolveSourceZoneTokens(source, zone)
    return ResolveSourceHighlightTokens(source)
end

function Window.GetSourceTooltipText(data)
    return string.format(L("LEADS_TOOLTIP_SOURCE"), GetResolvedSourceText(data))
end

--- 去掉聊天输入不支持的染色标记。
local function StripChatMarkup(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("|c%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    return text
end

--- 把来源里的染色片段转换为聊天可读的强调符号。
--- 中文用「」，英文用双引号；同时去掉来源中旧式引号，避免双重包裹。
local function ResolveChatSource(data)
    local text = GetResolvedSourceText(data)
    if type(text) ~= "string" then return "" end

    text = text:gsub("“(|c%x%x%x%x%x%x[^|]-|r)”", "%1")
    text = text:gsub("‘(|c%x%x%x%x%x%x[^|]-|r)’", "%1")
    text = text:gsub("'(|c%x%x%x%x%x%x[^|]-|r)'", "%1")
    text = text:gsub('"(|c%x%x%x%x%x%x[^|]-|r)"', "%1")

    local open = L("LEADS_CHAT_HIGHLIGHT_OPEN")
    local close = L("LEADS_CHAT_HIGHLIGHT_CLOSE")
    -- 英文所有格：把 's 纳入引号内，避免出现 "High King"'s 这种写法。
    text = text:gsub("|c%x%x%x%x%x%x([^|]-)|r('s)", function(inner, suffix)
        return open .. inner .. suffix .. close
    end)
    text = text:gsub("|c%x%x%x%x%x%x([^|]-)|r", function(inner)
        return open .. inner .. close
    end)
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return text
end

--- 取出古物名称；聊天发送时名称不加标签。
function Window.GetChatName(data)
    if type(data) ~= "table" then return nil end

    local name = data.name
    if type(name) ~= "string" or name == "" then
        name = GetAntiquityInfoById(data.id)
    end
    name = StripChatMarkup(name or "")
    if name == "" then return nil end
    return name
end

--- 生成第二个选项的完整聊天文本：
--- 古物名称：<名称>，线索来源：<来源>。
function Window.GetChatText(data)
    local name = Window.GetChatName(data)
    if not name then return nil end

    local source = ResolveChatSource(data)
    if source == "" then
        source = StripChatMarkup(L("LEADS_SOURCE_UNKNOWN"))
    end
    return string.format(L("LEADS_CHAT_FORMAT"), name, source)
end

local function SendChatText(text)
    if type(text) ~= "string" or text == "" then return end
    if type(StartChatInput) ~= "function" then return end

    local editControl = CHAT_SYSTEM
        and CHAT_SYSTEM.textEntry
        and CHAT_SYSTEM.textEntry.editControl
    if editControl and editControl:HasFocus() then
        editControl:Clear()
    end

    if type(IsProtectedFunction) == "function"
        and IsProtectedFunction("StartChatInput") then
        if type(CallSecureProtected) == "function" then
            CallSecureProtected("StartChatInput", text)
        else
            StartChatInput(text)
        end
    else
        StartChatInput(text)
    end
end

--- 关闭右键菜单（如果当前有打开）。
local function CloseChatMenu()
    if type(ClearMenu) == "function" then
        ClearMenu()
    end
    if ZO_Menu and type(ZO_Menu.SetHidden) == "function" then
        ZO_Menu:SetHidden(true)
    end
end

--- 选项一：只把古物名称放入聊天输入框。
function Window.SendNameToChat(data)
    SendChatText(Window.GetChatName(data))
end

--- 选项二：把古物名称和线索来源一起放入聊天输入框。
function Window.SendNameAndSourceToChat(data)
    SendChatText(Window.GetChatText(data))
end

local function OnRowMouseEnter(control)
    local bg = control:GetNamedChild("BG")
    if bg then bg:SetColor(unpack(ROW_HOVER_COLOR)) end

    local data = control.leadData
    if not data then return end

    InitializeTooltip(InformationTooltip, control, BOTTOMLEFT, 0, -2, TOPLEFT)
    local minX, minY, maxX, maxY = InformationTooltip:GetDimensionConstraints()
    if S.tooltipMaxX == nil then S.tooltipMaxX = maxX end
    InformationTooltip:SetDimensionConstraints(minX, minY, 520, maxY)
    SetTooltipText(InformationTooltip, Window.GetSourceTooltipText(data))
end

local function OnRowMouseExit(control)
    local bg = control:GetNamedChild("BG")
    if bg then bg:SetColor(0, 0, 0, 0) end

    if S.tooltipMaxX ~= nil then
        local minX, minY, maxX, maxY = InformationTooltip:GetDimensionConstraints()
        InformationTooltip:SetDimensionConstraints(minX, minY, S.tooltipMaxX, maxY)
        S.tooltipMaxX = nil
    end
    ClearTooltip(InformationTooltip)
end

--- 右键线索行：弹出“发送到聊天栏”菜单。
local function OnRowMouseUp(control, button, upInside)
    if button ~= MOUSE_BUTTON_INDEX_RIGHT then return end
    if upInside == false then return end

    local data = control.leadData
    if not data then return end

    -- 延迟弹出，避免同一次右键抬起立即关闭菜单。
    zo_callLater(function()
        -- 延迟期间窗口可能已经关闭，此时不再弹出菜单。
        if not Window.IsShown() then return end

        if type(ClearMenu) ~= "function"
            or type(AddMenuItem) ~= "function"
            or type(ShowMenu) ~= "function" then
            return
        end

        ClearMenu()
        AddMenuItem(L("LEADS_CHAT_MENU_SEND_NAME"), function()
            Window.SendNameToChat(data)
        end)
        AddMenuItem(L("LEADS_CHAT_MENU_SEND_FULL"), function()
            Window.SendNameAndSourceToChat(data)
        end)
        -- 第二个参数 1：左键点击菜单外部一次就关闭。
        -- 原生 ShowMenu 默认值为 2，需要点击外部两次才会关闭。
        ShowMenu(control, 1)
    end, 50)
end

------------------------------------------------------------
-- 品质档位
------------------------------------------------------------

--- 取当前数据里实际存在的品质档位，降序排列（高→低）。
---
--- 古物品质来自 GetAntiquityQuality。游戏里有 6 档（0-5）：
---     0 白 / 1 绿 / 2 蓝 / 3 紫 / 4 金 / 5 橙
--- 但古物实际只用到 0-4，第 5 档（橙）没有任何古物。
--- 硬编码 0-5 会多出一个永远筛不到东西的选项，玩家点了会以为是 bug。
---
--- 所以从扫描结果里收集，有哪几档就列哪几档。
---
--- @return table 品质值数组，降序
local function GetAvailableQualities()
    local seen = {}
    local list = {}

    for _, rec in ipairs(S.allRecords or {}) do
        local q = rec.quality
        if type(q) == "number" and not seen[q] then
            seen[q] = true
            list[#list + 1] = q
        end
    end

    -- 保底：数据还没扫出来时，至少给出已知的五档
    -- （白绿蓝紫金，不含橙）
    if #list == 0 then
        for q = 4, 0, -1 do list[#list + 1] = q end
        return list
    end

    table.sort(list, function(a, b) return a > b end)
    return list
end

------------------------------------------------------------
-- 筛选摘要文字
------------------------------------------------------------

local function QualityName(q) return L("LEADS_QUALITY_" .. tostring(q)) end

local function TypeName(key)
    if key == M.type.KEY_SET then return L("LEADS_TYPE_SET") end
    for _, t in ipairs(M.type.SINGLE_TYPES) do
        if t.key == key then return L(t.locKey) end
    end
    return "?"
end

local function StateName(st) return L(M.state.GetDisplay(st).nameKey) end
local function ExpiryName(tierId) return M.expiry.GetTierName(tierId) end

local function GetSummary(dim)
    local f = S.filters

    -- 统一原则：摘要里显示的名字，必须在【下拉列表里位置最靠上】的那一项。
    --
    -- 所以这里不能直接 pairs(集合) 遍历（顺序不确定），
    -- 而要按 BuildOptionData 生成选项时的同一顺序去挑。

    if dim == "zone" then
        if f.zoneAll then return L("LEADS_FILTER_ALL_ZONES") end

        local names = {}
        -- 「当前区域」在列表里排第 2，仅次「全部区域」
        if f.zoneCurrent then names[#names + 1] = L("LEADS_FILTER_CURRENT_ZONE") end

        -- 其余按区域列表顺序（该列表已按名称排序）
        for _, z in ipairs(M.zones.GetList(S.allRecords)) do
            if f.zones[z.zoneId] then
                names[#names + 1] = z.name
            end
        end

        if #names == 0 then return L("LEADS_FILTER_ALL_ZONES") end
        if #names == 1 then return names[1] end
        return string.format("%s +%d", names[1], #names - 1)

    elseif dim == "quality" then
        if f.qualityAll then return L("LEADS_FILTER_ALL_QUALITY") end

        -- 品质下拉的顺序由 GetAvailableQualities() 决定，按它遍历
        local names = {}
        for _, q in ipairs(GetAvailableQualities()) do
            if f.qualities[q] then names[#names + 1] = QualityName(q) end
        end

        if #names == 0 then return L("LEADS_FILTER_ALL_QUALITY") end
        if #names == 1 then return names[1] end
        return string.format("%s +%d", names[1], #names - 1)

    elseif dim == "type" then
        if f.typeAll then return L("LEADS_FILTER_ALL_TYPE") end

        -- 类型下拉顺序：SINGLE_TYPES 依次，最后是「套装」
        local names = {}
        for _, t in ipairs(M.type.SINGLE_TYPES) do
            if f.types[t.key] then names[#names + 1] = L(t.locKey) end
        end
        if f.types[M.type.KEY_SET] then
            names[#names + 1] = L("LEADS_TYPE_SET")
        end

        if #names == 0 then return L("LEADS_FILTER_ALL_TYPE") end
        if #names == 1 then return names[1] end
        return string.format("%s +%d", names[1], #names - 1)

    elseif dim == "state" then
        if f.stateAll then return L("LEADS_FILTER_ALL_STATE") end

        -- 状态下拉顺序：待挖掘 → 待占卜 → 基础古物 → 已挖·套装未齐 → 已挖过 → 未挖过
        local order = {
            M.state.PENDING_EXCAVATION,
            M.state.PENDING_SCRY,
            M.state.BASIC,
            M.state.EXCAVATED_SET_PENDING,
            M.state.EXCAVATED,
            M.state.NEVER_EXCAVATED,
        }

        local names = {}
        for _, st in ipairs(order) do
            if f.states[st] then names[#names + 1] = StateName(st) end
        end

        if #names == 0 then return L("LEADS_FILTER_ALL_STATE") end
        if #names == 1 then return names[1] end
        return string.format("%s +%d", names[1], #names - 1)

    elseif dim == "expiry" then
        if f.expiryAll then return L("LEADS_FILTER_ALL_EXPIRY") end

        -- 到期下拉的顺序由 Expiry.TIERS 声明顺序决定，按它遍历
        local names = {}
        for _, tier in ipairs(M.expiry.TIERS or {}) do
            if f.expiries[tier.id] then
                names[#names + 1] = ExpiryName(tier.id)
            end
        end

        if #names == 0 then return L("LEADS_FILTER_ALL_EXPIRY") end
        if #names == 1 then return names[1] end
        return string.format("%s +%d", names[1], #names - 1)
    end

    return "?"
end

------------------------------------------------------------
-- 筛选选项数据
------------------------------------------------------------

local function BuildOptionData(dim)
    local f = S.filters
    local opts = {}

    if dim == "zone" then
        opts[#opts + 1] = {
            text = L("LEADS_FILTER_ALL_ZONES"), checked = f.zoneAll,
            onClick = function() M.filter.ToggleAll(f, "zone", true) end,
        }
        opts[#opts + 1] = {
            text = L("LEADS_FILTER_CURRENT_ZONE"), checked = f.zoneCurrent,
            onClick = function() M.filter.ToggleCurrentZone(f, not f.zoneCurrent) end,
        }
        for _, z in ipairs(M.zones.GetList(S.allRecords)) do
            local zid = z.zoneId
            opts[#opts + 1] = {
                text = z.name, checked = f.zones[zid] == true,
                onClick = function()
                    M.filter.ToggleZone(f, zid, not f.zones[zid])
                end,
            }
        end

    elseif dim == "quality" then
        opts[#opts + 1] = {
            text = L("LEADS_FILTER_ALL_QUALITY"), checked = f.qualityAll,
            onClick = function() M.filter.ToggleAll(f, "quality", true) end,
        }

        -- 只列出【实际存在】的品质档位
        --
        -- 古物品质来自 GetAntiquityQuality，实际只用到 1-4 档，
        -- 硬编码 5..0 会多出一个永远为空的「传说（橙）」。
        -- 这里从当前数据里收集，有什么显示什么。
        for _, q in ipairs(GetAvailableQualities()) do
            opts[#opts + 1] = {
                text = QualityName(q), checked = f.qualities[q] == true,
                color = M.quality.GetHex(q),
                onClick = function()
                    M.filter.ToggleQuality(f, q, not f.qualities[q])
                end,
            }
        end

    elseif dim == "type" then
        opts[#opts + 1] = {
            text = L("LEADS_FILTER_ALL_TYPE"), checked = f.typeAll,
            onClick = function() M.filter.ToggleAll(f, "type", true) end,
        }
        for _, t in ipairs(M.type.SINGLE_TYPES) do
            opts[#opts + 1] = {
                text = L(t.locKey), checked = f.types[t.key] == true,
                onClick = function()
                    M.filter.ToggleType(f, t.key, not f.types[t.key])
                end,
            }
        end
        -- 套装项：不加颜色
        --
        -- 列表里的套装名用金色 ◆ 前缀（那是内容标识），
        -- 但筛选下拉里只是选项文字，和其他类型项保持一致就好。
        opts[#opts + 1] = {
            text = L("LEADS_TYPE_SET"), checked = f.types[M.type.KEY_SET] == true,
            onClick = function()
                M.filter.ToggleType(f, M.type.KEY_SET, not f.types[M.type.KEY_SET])
            end,
        }

    elseif dim == "state" then
        opts[#opts + 1] = {
            text = L("LEADS_FILTER_ALL_STATE"), checked = f.stateAll,
            onClick = function() M.filter.ToggleAll(f, "state", true) end,
        }

        -- 筛选下拉里列出的状态
        for _, st in ipairs({
            M.state.PENDING_EXCAVATION,
            M.state.PENDING_SCRY,
            M.state.BASIC,
            M.state.EXCAVATED_SET_PENDING,
            M.state.EXCAVATED,
            M.state.NEVER_EXCAVATED,
        }) do
            local info = M.state.GetDisplay(st)
            opts[#opts + 1] = {
                -- 只显示状态名，不带图标字符
                text = StateName(st),
                checked = f.states[st] == true, color = info.color,
                onClick = function()
                    M.filter.ToggleState(f, st, not f.states[st])
                end,
            }
        end

    elseif dim == "expiry" then
        opts[#opts + 1] = {
            text = L("LEADS_FILTER_ALL_EXPIRY"), checked = f.expiryAll,
            onClick = function() M.filter.ToggleAll(f, "expiry", true) end,
        }
        for _, tier in ipairs(M.expiry.TIERS) do
            local tid = tier.id
            opts[#opts + 1] = {
                text = L(tier.locKey), checked = f.expiries[tid] == true,
                color = tier.color,
                onClick = function()
                    M.filter.ToggleExpiry(f, tid, not f.expiries[tid])
                end,
            }
        end
    end

    return opts
end

------------------------------------------------------------
-- 下拉重建
------------------------------------------------------------

--- 重建某个 ComboBox 的条目。
---
--- 勾选用 ASCII 的 * 表示（ESO 字体不支持 ☑ / ☐）。
local function RebuildCombo(dim)
    local combo = S.combos[dim]
    if not combo then return end

    combo:ClearItems()

    local opts = BuildOptionData(dim)

    for _, opt in ipairs(opts) do
        -- 拼装顺序很关键：
        --   1. 勾选标记（绿色 * / 三个空格占位）
        --   2. 选项文字（如果该项有品质色，只给文字着色，不覆盖勾选标记）
        --
        -- 之前是先拼文字再整体套色，导致：
        --   · 选中的品质文字被染成绿色（勾选标记的颜色）
        --   · 或者勾选标记被染成品质色
        local marker = ""
        if opt.checked ~= nil then
            if opt.checked then
                marker = "|c2DC50E*|r "
            else
                marker = "   "
            end
        end

        local label = opt.text
        if opt.color then
            -- 只给选项文字着色，保留它自己的品质色
            label = string.format("|c%s%s|r", opt.color, label)
        end

        local text = marker .. label

        local fn = opt.onClick
        local entry = combo:CreateItemEntry(text, function()
            if fn then fn() end
            RebuildCombo(dim)
            Window.RefreshList()
            -- 筛选条件变了，记忆下来
            Window.SaveFilterState()
        end)
        combo:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
    end

    combo:SetSelectedItem(string.format("%s: %s",
        L("LEADS_DIM_" .. string.upper(dim)), GetSummary(dim)))
end

------------------------------------------------------------
-- ZO_SortFilterList 子类
------------------------------------------------------------

local LeadsList = ZO_SortFilterList:Subclass()

LeadsList.SORT_KEYS = {
    name      = {},
    quality   = { tiebreaker = "name" },
    stateRank = {},
    settype   = { tiebreaker = "name" },
    zone      = { tiebreaker = "name" },
    time      = { tiebreaker = "name" },
}

--- 状态排序的数值优先级。
---
--- ZO_TableOrderingFunction 直接比较这个字段，
--- 所以把状态映射成数字存到记录里（见 Index.lua 的 stateRank），
--- 不用自己写比较函数 —— 那样反向排序容易出错。
local STATE_RANK = nil

function LeadsList:New(control)
    -- ZO_SortFilterList 会到传入控件下找名为 List / Headers 的直接子控件。
    --
    -- 这两个控件现在都在 Body 容器里（不是 Content 直接子级），
    -- 所以必须把 Body 传进去。传 Content 会导致找不到 List，
    -- 报 ScrollTemplates.lua:792 attempt to index a nil value。
    local content = control and control.GetNamedChild and control:GetNamedChild("Content")
    local body    = content and content:GetNamedChild("Body")
    local target  = body or content or control

    local obj = ZO_SortFilterList.New(self, target)
    obj.frame = control          -- 保留窗口引用，供几何保存用
    obj:Setup()
    return obj
end

function LeadsList:Setup()
    ZO_ScrollList_AddDataType(self.list, 1, "AAA_LeadsRow", ROW_HEIGHT,
        function(rowControl, data)
            self:SetupRow(rowControl, data)
        end)
    ZO_ScrollList_EnableHighlight(self.list, "ZO_ThinListHighlight")

    self.masterList = {}

    -- 默认按状态排序；有记忆时用记忆的键和方向
    if self.sortHeaderGroup then
        local key = "stateRank"
        if M.settings and type(M.settings.leadsSortKey) == "string" then
            key = M.settings.leadsSortKey
        end

        -- 按记忆的方向恢复：先设 currentSortOrder，再让表头组重置
        --
        -- ZO_SortHeaderGroup 没有 SetSortOrder 方法（那个调用会抛
        -- "function expected instead of nil"）。正确做法是照 LibSets /
        -- CopyHandler 的方式：先写 self.currentSortOrder，再调
        -- SelectAndResetSortForKey —— 它会读取 currentSortOrder 并
        -- 在内部触发一次 SortScrollList。
        if M.settings and M.settings.leadsSortOrder ~= nil then
            self.currentSortOrder = M.settings.leadsSortOrder
        end

        self.sortHeaderGroup:SelectAndResetSortForKey(key)
    end

    -- 排序函数
    --
    -- 完全交给 ZO_TableOrderingFunction，不写自定义比较分支。
    --
    -- 为什么：ZO_SortFilterList 点表头时会更新 self.currentSortKey
    -- 和 self.currentSortOrder（UP/DOWN 来回切），
    -- ZO_TableOrderingFunction 自己处理方向。
    -- 如果自己写 if key == "xxx" 分支，很容易漏掉 order 参数，
    -- 导致「再点一次不反向」。
    --
    -- 状态的优先级顺序通过记录里的 stateRank 数字字段实现
    -- （见 Data/Index.lua），这样状态列也能走同一条路径。
    self.sortFunction = function(entry1, entry2)
        local a, b = entry1.data, entry2.data

        -- 剩余时间排序：「无到期」永远排最后，不管正序还是反序
        --
        -- 为什么单独处理：
        --   之前用 time = remaining or 999999999 把无到期推到末尾，
        --   但反序时 999999999 变成最大值，反而排到最前面。
        --   这里先判断有无到期，再决定怎么比。
        if self.currentSortKey == "time" then
            local ra, rb = a.remaining, b.remaining
            local hasA, hasB = ra ~= nil, rb ~= nil

            if hasA ~= hasB then
                -- 有到期的优先（不管方向）
                return hasA
            end
            if not hasA then
                -- 都没到期，按名字排，避免顺序不稳定
                return (a.name or "") < (b.name or "")
            end

            -- 都有到期，比数值
            if ra ~= rb then
                if self.currentSortOrder == ZO_SORT_ORDER_DOWN then
                    return ra > rb
                end
                return ra < rb
            end
            return (a.name or "") < (b.name or "")
        end

        -- 显示古物 ID 时，名称列实际显示的是 "(ID) 名称"，
        -- 按名称排序也改成按 ID 的数字大小排，避免 10、101、11 这种字符串顺序。
        if self.currentSortKey == "name" and M.settings and M.settings.leadsShowId then
            local idA = tonumber(a.id) or 0
            local idB = tonumber(b.id) or 0
            if idA ~= idB then
                if self.currentSortOrder == ZO_SORT_ORDER_DOWN then
                    return idA > idB
                end
                return idA < idB
            end
            return (a.name or "") < (b.name or "")
        end

        -- 显示区域 ID 时，区域列实际显示的是 "(区域ID) 区域名"，
        -- 按区域排序也改成按区域 ID 的数字大小排。
        if self.currentSortKey == "zone" and M.settings and M.settings.leadsShowZoneId then
            local zoneIdA = tonumber(a.zoneId) or 0
            local zoneIdB = tonumber(b.zoneId) or 0
            if zoneIdA ~= zoneIdB then
                if self.currentSortOrder == ZO_SORT_ORDER_DOWN then
                    return zoneIdA > zoneIdB
                end
                return zoneIdA < zoneIdB
            end
            return (a.zoneName or "") < (b.zoneName or "")
        end

        return ZO_TableOrderingFunction(
            a, b,
            self.currentSortKey,
            LeadsList.SORT_KEYS,
            self.currentSortOrder)
    end

    self:RefreshData()
end

function LeadsList:BuildMasterList()
    self.masterList = S.allRecords or {}
end

function LeadsList:FilterScrollList()
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    ZO_ClearNumericallyIndexedTable(scrollData)

    local filtered = M.filter.Apply(self.masterList, S.filters)
    for _, rec in ipairs(filtered) do
        table.insert(scrollData, ZO_ScrollList_CreateDataEntry(1, rec))
    end

    -- 底部统计：总数 / 显示数
    if S.statsLabel then
        S.statsLabel:SetText(string.format(L("LEADS_STATS"),
            #self.masterList, #filtered))
    end

    -- 底部右侧警告：当前角色没学占卜时提示状态不可靠
    --
    -- 只学了挖取、没学占卜的角色，GetNumGoalsAchievedForAntiquity
    -- 拿不到有效值，「待挖掘」判不出来，列表里会显示成「未挖过」。
    if S.warnLabel then
        local full = true
        local det = Addon.Modules.AntiquitiesMap and Addon.Modules.AntiquitiesMap.excavationDetection

        if det and det.IsAntiquitySkillUnlocked then
            local v = det.IsAntiquitySkillUnlocked()
            full = v
        end

        if full then
            S.warnLabel:SetHidden(true)
        else
            S.warnLabel:SetText(L("LEADS_WARN_NO_SCRYING"))
            S.warnLabel:SetHidden(false)
        end
    end

    -- 空结果提示
    Window.UpdateEmptyHint(#filtered)
end

function LeadsList:SortScrollList()
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    table.sort(scrollData, self.sortFunction)

    -- 点表头会走到这里，把排序键和方向记忆下来
    Window.SaveFilterState()
end

--- 行控件内容填充。
function LeadsList:SetupRow(control, data)
    control.leadData = data
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter", OnRowMouseEnter)
    control:SetHandler("OnMouseExit", OnRowMouseExit)
    control:SetHandler("OnMouseUp", OnRowMouseUp)

    local nameLbl  = control:GetNamedChild("Name")
    local stateLbl = control:GetNamedChild("State")
    local setLbl   = control:GetNamedChild("SetType")
    local zoneLbl  = control:GetNamedChild("Zone")
    local timeLbl  = control:GetNamedChild("Time")

    -- 按当前可用宽度设置这一行的列宽
    --
    -- 每行渲染时都设一次，这样窗口缩放后新建的行也是对的宽度，
    -- 不需要额外遍历已有行。
    if S.colWidths then
        local function W(ctrl, key)
            if ctrl and S.colWidths[key] then
                ctrl:SetWidth(S.colWidths[key])
            end
        end
        W(nameLbl,  "Name")
        W(stateLbl, "State")
        W(setLbl,   "SetType")
        W(zoneLbl,  "Zone")
        W(timeLbl,  "Time")
    end

    -- 名称：用品质色着色（保留品质信息在视觉上的表达）
    local qhex = M.quality.GetHex(data.quality) or "FFFFFF"
    local displayName = data.name
    if M.settings and M.settings.leadsShowId and data.id ~= nil then
        displayName = string.format("(%s) %s", tostring(data.id), data.name)
    end
    if nameLbl then nameLbl:SetText(string.format("|c%s%s|r", qhex, displayName)) end

    if stateLbl then
        -- 状态：只显示文字 + 颜色，不带图标字符
        local info = data.stateInfo
        local stateText = L(info.nameKey)
        if M.settings and M.settings.leadsShowExcavationCount then
            stateText = string.format(L("LEADS_STATE_EXCAVATION_COUNT"),
                stateText, tonumber(data.recovered) or 0)
        end
        stateLbl:SetText(string.format("|c%s%s|r",
            info.color, stateText))
    end

    if setLbl then
        if data.isSet then
            -- 套装：只显示金色文字，不带 ◆ 前缀
            setLbl:SetText(string.format("|cCCAA1A%s|r", data.setName))
        else
            setLbl:SetText(data.typeName or "?")
        end
    end

    if zoneLbl then
        local zoneText = data.zoneName or "?"
        if M.settings and M.settings.leadsShowZoneId and data.zoneId ~= nil then
            zoneText = string.format("(%s) %s", tostring(data.zoneId), zoneText)
        end
        zoneLbl:SetText(zoneText)
    end

    if timeLbl then
        if data.remaining then
            local tier = M.expiry.GetTier(data.remaining)
            local color = tier and tier.color or "FFFFFF"
            timeLbl:SetText(string.format("|c%s%s|r", color,
                M.expiry.Format(data.remaining)))
        else
            timeLbl:SetText("—")
        end
    end
end

------------------------------------------------------------
-- 排序表头文字
------------------------------------------------------------

--- 各列表头对应的本地化键。
local HEADER_KEYS = {
    Name    = "LEADS_COL_NAME",
    Quality = "LEADS_COL_QUALITY",
    State   = "LEADS_COL_STATE",
    SetType = "LEADS_COL_SETTYPE",
    Zone    = "LEADS_COL_ZONE",
    Time    = "LEADS_COL_TIME",
}

--- 取某个表头的本地化文字。
---
--- 供 XML 的 OnInitialized 调用：
---     ZO_SortHeader_Initialize(self, AAA_LeadsUI.HeaderText("Name"), ...)
---
--- 这样表头文字能跟随语言切换（XML 里写死中文的话切英文不会变）。
function Window.GetHeaderText(ctrlName)
    local key = HEADER_KEYS[ctrlName]
    if not key then return " " end
    return Utils.GetString(key)
end

------------------------------------------------------------
-- 列宽自适应
------------------------------------------------------------

--- 五列的宽度比例（合计 100%）
---
--- 顺序必须与 Controls.xml 里的表头 / 行模板一致：
---   名称 → 套装/类型 → 区域 → 状态 → 时间
local COLUMN_RATIOS = {
    { key = "Name",    ratio = 0.25 },
    { key = "SetType", ratio = 0.25 },
    { key = "Zone",    ratio = 0.20 },
    { key = "State",   ratio = 0.15 },
    { key = "Time",    ratio = 0.15 },
}

--- Name 列内部：名称与品质按钮的宽度分配
---
--- 两个按钮共享整列宽度（不额外占列）：名称 50% / 品质 50%
local QUALITY_SPLIT_NAME = 0.50

--- 按可用宽度重新分配五列的宽度。
---
--- 表头和行模板共用同一组宽度（缓存在 S.colWidths），保证永远对齐。
--- 行宽在 SetupRow 里应用，表头在这里直接设置。
---
--- 可用宽度 = 列表宽度 - 滚动条宽度
---   ZO_ScrollList 的滚动条画在列表右侧，会盖住最右边的内容，
---   所以要主动扣掉，否则最后一列的文字会被滚动条压住。
---
--- @param win userdata 窗口控件
function Window.ResizeColumns(win)
    if not win then return end

    local listCtrl = Window.GetContentChild(win, "List")
    if not listCtrl then return end

    local totalW = listCtrl:GetWidth()
    if not totalW or totalW <= 0 then return end

    -- 扣掉滚动条占用的宽度
    local scrollW = 0
    if type(ZO_SCROLL_BAR_WIDTH) == "number" then
        scrollW = ZO_SCROLL_BAR_WIDTH
    else
        scrollW = 16    -- 兜底值
    end

    local availW = totalW - scrollW
    if availW <= 0 then return end

    -- 算出各列宽度并缓存（供 SetupRow 使用）
    S.colWidths = {}
    for _, col in ipairs(COLUMN_RATIOS) do
        S.colWidths[col.key] = math.floor(availW * col.ratio)
    end

    -- 表头：所有 ZO_SortHeader 都是 Headers 的直接子控件
    --
    -- Name 与 Quality 共享第一列的宽度（不额外占列）：
    --   名称 70% / 品质 30%，Quality 紧跟 Name 右侧。
    --   后续列从 Quality 右边接着排，宽度用各自的 COLUMN_RATIOS。
    local headers = Window.GetContentChild(win, "Headers")
    if headers then
        -- 表头总宽 = 列表可用宽（已扣滚动条），保证列与数据行严格对齐
        headers:SetWidth(availW)
    end
    if headers and S.colWidths.Name then
        local nameW    = math.floor(S.colWidths.Name * QUALITY_SPLIT_NAME)
        local qualityW = S.colWidths.Name - nameW

        local nameBtn = headers:GetNamedChild("Name")
        local qualBtn = headers:GetNamedChild("Quality")
        if nameBtn then nameBtn:SetWidth(nameW) end
        if qualBtn then qualBtn:SetWidth(qualityW) end

        -- 其余列按 COLUMN_RATIOS 设置宽度（锚点已在 XML 里串好）
        for _, col in ipairs(COLUMN_RATIOS) do
            if col.key ~= "Name" then
                local ctrl = headers:GetNamedChild(col.key)
                if ctrl and S.colWidths[col.key] then
                    ctrl:SetWidth(S.colWidths[col.key])
                end
            end
        end
    end

    -- 已渲染的行也更新一遍
    if S.list and S.list.list then
        local scrollData = ZO_ScrollList_GetDataList(S.list.list)
        for _, entry in ipairs(scrollData) do
            local row = entry.control
            if row then
                for _, col in ipairs(COLUMN_RATIOS) do
                    local ctrl = row:GetNamedChild(col.key)
                    if ctrl and S.colWidths[col.key] then
                        ctrl:SetWidth(S.colWidths[col.key])
                    end
                end
            end
        end
    end
end

------------------------------------------------------------
-- 筛选下拉宽度自适应
------------------------------------------------------------

--- 按窗口宽度把五个下拉缩成等宽。
---
--- 为什么要手动算：
---   ESO 一个控件最多两个横向锚点，五个下拉没法靠锚点自动平分
---   （需要两两反向约束，但那样会引用后面还没定义的控件，
---    XML 按顺序创建，锚点会失效）。
---
---   所以只给左边锚，宽度在这里统一算。
---
--- 调用时机：
---   · Create 后延迟一帧（等容器有尺寸）
---   · OnResizeStop（拖完松手）
---   · Show 时
function Window.ResizeFilterCombos(win)
    local body = Window.GetContentChild(win, "Body")
    local filters = Window.GetContentChild(win, "Filters")
    if not filters then return end

    -- 宽度基准优先用 Body（Filters 自己的宽度可能没被锚点撑开）
    local totalW = (body and body:GetWidth()) or filters:GetWidth()
    if not totalW or totalW <= 0 then return end

    -- 显式设置 Filters 宽度，保证它铺满 Body
    --
    -- XML 里 Filters 只有 TOPLEFT + TOPRIGHT 两个锚点，
    -- 显式设置 Filters 宽度，保证它铺满 Body。
    filters:SetWidth(totalW)

    local count = #FILTER_ORDER
    local gap   = 8
    -- 用 round 而不是 floor，避免累积误差；余量补给最后一列
    local comboW = math.floor((totalW - gap * (count - 1)) / count + 0.5)
    if comboW < 60 then comboW = 60 end

    -- 重建锚点链：第一个贴 Filters，其余贴前一个右侧
    local prev = filters

    for i, dim in ipairs(FILTER_ORDER) do
        local containerName = dim:sub(1,1):upper() .. dim:sub(2)
        local ctrl = filters:GetNamedChild(containerName)
        if ctrl then
ctrl:ClearAnchors()
                ctrl:ClearAnchors()
                if i == 1 then
                    ctrl:SetAnchor(TOPLEFT, filters, TOPLEFT, 0, 0)
                    ctrl:SetAnchor(BOTTOMLEFT, filters, BOTTOMLEFT, 0, 0)
                else
                    ctrl:SetAnchor(TOPLEFT, prev, TOPRIGHT, gap, 0)
                    ctrl:SetAnchor(BOTTOMLEFT, prev, BOTTOMRIGHT, gap, 0)
                end
                -- 最后一列吃掉全部剩余宽度，保证右边缘严丝合缝
                if i == count then
                    ctrl:SetWidth(totalW - (comboW + gap) * (count - 1))
                else
                    ctrl:SetWidth(comboW)
                end
            prev = ctrl
        end
    end

    -- 搜索框右边缘对齐 Body 右边缘（不用 Filters，避免受其宽度影响）
    local search = Window.GetContentChild(win, "Search")
    if search and body then
        search:ClearAnchors()
        search:SetAnchor(TOPRIGHT, filters, BOTTOMRIGHT, 0, 6)
    end
end

------------------------------------------------------------
-- 控件查找
------------------------------------------------------------

--- 取 Content 容器下的子控件。
---
--- 所有内容都放在 Content 里（它锚定到内层 InnerBG），
--- 所以查找路径是：win → Content → 实际控件。
---
--- @param win userdata 顶层窗口
--- @param name string 子控件名
--- @return userdata|nil
function Window.GetContentChild(win, name)
    if not win then return nil end

    local content = win:GetNamedChild("Content")
    if not content then return nil end

    -- Content 的直接子控件（Title 在这里）
    local direct = content:GetNamedChild(name)
    if direct then return direct end

    -- 主体容器内的控件（Filters / Search / Headers / List / Footer / EmptyHint）
    --
    -- 这些控件被统一放在 Body 里，方便一处控制左右边距，
    -- 所以查找时要在 Body 下面再找一层。
    local body = content:GetNamedChild("Body")
    if body then return body:GetNamedChild(name) end

    return nil
end

------------------------------------------------------------
-- 空结果提示
------------------------------------------------------------

--- 根据筛选结果数量显示/隐藏提示。
---
--- @param count number 筛选后的条数
function Window.UpdateEmptyHint(count)
    local win = S.win
    if not win then return end

    local hint = Window.GetContentChild(win, "EmptyHint")
    if not hint then return end

    if count and count > 0 then
        hint:SetHidden(true)
    else
        hint:SetText(L("LEADS_EMPTY"))
        hint:SetHidden(false)
    end
end

------------------------------------------------------------
-- 对外刷新
------------------------------------------------------------

function Window.RefreshList()
    if not S.list then return end

    S.allRecords = M.index.GetAll()

    -- 数据变了，区域列表要重新收集
    --
    -- 不加这句的话：第一次展开区域下拉时 S.allRecords 可能还是空，
    -- 区域列表被缓存成空表，之后即使数据加载好了也不会更新，
    -- 表现为「只有全部区域/当前区域，其他地图不显示」，
    -- 必须手动点一次「全部区域」才刷新出来。
    M.zones.Invalidate()

    S.list:RefreshData()
end

------------------------------------------------------------
-- 筛选与排序的记忆
------------------------------------------------------------

--- 把当前筛选与排序状态写进设置。
---
--- 集合字段（zones/qualities/...）存成数组，
--- 因为 SavedVariables 不能可靠保存带任意键的稀疏表。
function Window.SaveFilterState()
    if not M.settings or not S.filters then return end

    local saved = {}
    local f = S.filters

    saved.zoneAll     = f.zoneAll
    saved.zoneCurrent = f.zoneCurrent
    saved.zones       = {}
    for zid in pairs(f.zones) do saved.zones[#saved.zones + 1] = zid end

    saved.qualityAll = f.qualityAll
    saved.qualities  = {}
    for q in pairs(f.qualities) do saved.qualities[#saved.qualities + 1] = q end

    saved.typeAll = f.typeAll
    saved.types   = {}
    for k in pairs(f.types) do saved.types[#saved.types + 1] = k end

    saved.stateAll = f.stateAll
    saved.states   = {}
    for st in pairs(f.states) do saved.states[#saved.states + 1] = st end

    saved.expiryAll = f.expiryAll
    saved.expiries  = {}
    for tid in pairs(f.expiries) do saved.expiries[#saved.expiries + 1] = tid end

    M.settings.leadsFilterState = saved

    -- 排序
    if S.list then
        M.settings.leadsSortKey   = S.list.currentSortKey
        M.settings.leadsSortOrder = S.list.currentSortOrder
    end
end

--- 从设置恢复筛选状态。
---
--- 在 Window.Initialize 里调用（创建窗口之前），
--- 这样第一次 RefreshData 就是恢复后的状态。
function Window.RestoreFilterState()
    if not M.settings or not S.filters then return end

    local saved = M.settings.leadsFilterState
    if type(saved) ~= "table" then return end

    local f = S.filters

    if type(saved.zoneAll) == "boolean"     then f.zoneAll     = saved.zoneAll end
    if type(saved.zoneCurrent) == "boolean" then f.zoneCurrent = saved.zoneCurrent end
    if type(saved.zones) == "table" then
        f.zones = {}
        for _, zid in ipairs(saved.zones) do f.zones[zid] = true end
    end

    -- 兼容旧版本保存下来的非法状态：既不是全部、也不是当前、
    -- 又没有具体区域选择时，回退到全部区域。
    if not f.zoneAll and not f.zoneCurrent and next(f.zones) == nil then
        f.zoneAll = true
    end

    if type(saved.qualityAll) == "boolean" then f.qualityAll = saved.qualityAll end
    if type(saved.qualities) == "table" then
        f.qualities = {}
        for _, q in ipairs(saved.qualities) do f.qualities[q] = true end
    end

    if type(saved.typeAll) == "boolean" then f.typeAll = saved.typeAll end
    if type(saved.types) == "table" then
        f.types = {}
        for _, k in ipairs(saved.types) do f.types[k] = true end
    end

    if type(saved.stateAll) == "boolean" then f.stateAll = saved.stateAll end
    if type(saved.states) == "table" then
        f.states = {}
        for _, st in ipairs(saved.states) do f.states[st] = true end
    end

    if type(saved.expiryAll) == "boolean" then f.expiryAll = saved.expiryAll end
    if type(saved.expiries) == "table" then
        f.expiries = {}
        for _, tid in ipairs(saved.expiries) do f.expiries[tid] = true end
    end
end

------------------------------------------------------------
-- 创建
------------------------------------------------------------

function Window.Initialize()
    S.filters    = M.filter.NewState()
    S.allRecords = nil

    -- 恢复上次的筛选状态（必须在 Create 之前，首次刷新就用恢复后的条件）
    Window.RestoreFilterState()

    zo_callLater(function()
        Window.Create()
    end, 500)
end

------------------------------------------------------------
-- ESC 关闭 / Scene 集成
--
-- 用 SCENE_MANAGER 的 TopLevel 机制（ESO 为独立窗口提供的标准做法）：
--   RegisterTopLevel 注册一次，之后由场景系统接管 ESC。
------------------------------------------------------------

--- 窗口是否已注册到场景管理器。
local function RegisterTopLevelOnce()
    if S.topLevelRegistered then return end
    if not S.win then return end
    -- SCENE_MANAGER:RegisterTopLevel 是 ESO 内置方法

    -- 第二个参数 false = 不锁定 UI 模式（不隐藏其他 UI 元素）
    SCENE_MANAGER:RegisterTopLevel(S.win, false)
    S.topLevelRegistered = true
end

--- 通过场景管理器显示窗口（ESC 可关闭）。
local function ShowViaScene()
    if not S.win then return end
    RegisterTopLevelOnce()

    SCENE_MANAGER:ShowTopLevel(S.win)
end

--- 通过场景管理器隐藏窗口。
local function HideViaScene()
    if not S.win then return end

    SCENE_MANAGER:HideTopLevel(S.win)
end

function Window.Create()
    if S.win then return end

    local win = _G["AAA_LeadsWindow"]
    if not win then return end

    S.win = win
    Window.control = win

    -- 窗口被 ESC / 命令 / 场景管理器隐藏时，一并关闭右键菜单。
    win:SetHandler("OnHide", function()
        CloseChatMenu()
    end)

    -- 窗口行为
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)

win:SetResizeHandleSize(8)
win:SetDimensionConstraints(760, 420, 1600, 1100)

    -- 恢复位置和大小
    Window.RestoreGeometry(win)

    win:SetHandler("OnMoveStop", function()
        Window.SaveGeometry(win)
    end)

    win:SetHandler("OnResizeStop", function()
        Window.SaveGeometry(win)
        -- 窗口尺寸变了，五个筛选下拉要重新平分宽度
        Window.ResizeFilterCombos(win)
        Window.ResizeColumns(win)
        if S.list then
            S.list:RefreshData()
        end
    end)

    -- 标题
    local titleBar = Window.GetContentChild(win, "Title")
    if titleBar then
        local titleLbl = titleBar:GetNamedChild("Label")
        if titleLbl then titleLbl:SetText(L("LEADS_WINDOW_TITLE")) end

        -- 刷新按钮：图标 + tooltip + 悬停反馈
        --
        -- 关闭按钮用的是 decline_*.dds（按钮专用贴图，自带悬停高亮），
        -- 刷新按钮用的是 help_tabicon（纯图标，没有悬停效果），
        -- 所以这里手动加：悬停时图标换成 _over 版本。
        local refreshBtn = titleBar:GetNamedChild("Refresh")
        if refreshBtn then
            local icon = refreshBtn:GetNamedChild("Icon")

            refreshBtn:SetHandler("OnMouseEnter", function(control)
                -- 图标换成悬停版
                if icon then
                    icon:SetTexture("/esoui/art/help/help_tabicon_feedback_over.dds")
                end
                -- tooltip 显示在按钮上方
                --
                -- InitializeTooltip(tooltip, owner, point, offsetX, offsetY, relativePoint)
                --   point = BOTTOM        提示框的底部
                --   relativePoint = TOP   对齐到按钮顶部
                --   这样提示框整个落在按钮上方，不会被标题栏挡住
                InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -8, TOP)
                SetTooltipText(InformationTooltip, L("LEADS_REFRESH"))
            end)

            refreshBtn:SetHandler("OnMouseExit", function()
                if icon then
                    icon:SetTexture("/esoui/art/help/help_tabicon_feedback_up.dds")
                end
                ClearTooltip(InformationTooltip)
            end)
        end

        -- 设置按钮：点击后关闭线索窗口，打开本插件的 LAM 设置面板
        local settingsBtn = titleBar:GetNamedChild("Settings")
        if settingsBtn then
            settingsBtn:SetHandler("OnMouseEnter", function(control)
                InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -8, TOP)
                SetTooltipText(InformationTooltip, L("LEADS_SETTINGS_TOOLTIP"))
            end)

            settingsBtn:SetHandler("OnMouseExit", function()
                ClearTooltip(InformationTooltip)
            end)
        end
    end

    -- 底部行：只留统计文字
    local footer = Window.GetContentChild(win, "Footer")
    if footer then
        S.statsLabel = footer:GetNamedChild("Stats")
        S.warnLabel  = footer:GetNamedChild("Warn")
    end

    -- 搜索框
    --
    -- 控件路径是 Content/Search/Box：
    --   Search 是容器（带纯色背景），Box 才是 EditBox。
    -- GetContentChild 只往下找一层，所以要先拿 Search 再取 Box。
    --
    -- 占位提示由 ZO_EditDefaultText 内置机制处理（见 XML 的 OnInitialized），
    -- 聚焦时自动隐藏，不需要自己维护 Label。
    local searchRoot = Window.GetContentChild(win, "Search")
    local searchBox  = searchRoot and searchRoot:GetNamedChild("Box")
    if searchBox then
        -- 恢复上次的关键词（重开窗口时保留）
        local kw = S.filters and S.filters.keyword or ""
        if kw ~= "" then
            searchBox:SetText(kw)
        end
    end

    -- 列表（必须传整个窗口）
    S.list = LeadsList:New(win)

    -- 五个筛选下拉（原生 ComboBox）
    local filters = Window.GetContentChild(win, "Filters")
    if filters then
        for _, dim in ipairs(FILTER_ORDER) do
            local containerName = dim:sub(1,1):upper() .. dim:sub(2)
            local container = filters:GetNamedChild(containerName)
            if container then
                local combo = ZO_ComboBox_ObjectFromContainer(container)
                if combo then
                    combo:SetSortsItems(false)
                    combo:SetHeight(400)
                    S.combos[dim] = combo

                    -- 数据就绪才渲染
                    -- 否则会渲染出只有「全部 / 当前区域」的空列表，
                    -- 并且被 ComboBox 记住，后续即使数据好了也不刷新。
                    if S.allRecords and #S.allRecords > 0 then
                        RebuildCombo(dim)
                    end
                end
            end
        end


    end

    -- 五个筛选下拉宽度平分（等容器有尺寸后再算）
    zo_callLater(function()
        if S.win then
            Window.ResizeFilterCombos(S.win)
            Window.ResizeColumns(S.win)
        end
    end, 50)

    win:SetHidden(true)
end

------------------------------------------------------------
-- 几何保存 / 恢复
------------------------------------------------------------

function Window.SaveGeometry(win)
    if not win or not M.settings then return end

local left, top = win:GetLeft(), win:GetTop()
    if left and top then
        M.settings.leadsWindowLeft = left
        M.settings.leadsWindowTop  = top
    end

local w, h = win:GetWidth(), win:GetHeight()
    if w and h then
        M.settings.leadsWindowWidth  = w
        M.settings.leadsWindowHeight = h
    end
end

function Window.RestoreGeometry(win)
    if not win or not M.settings then return end

    local w = tonumber(M.settings.leadsWindowWidth)  or 1100
    local h = tonumber(M.settings.leadsWindowHeight) or 720

    win:ClearAnchors()

    local left = tonumber(M.settings.leadsWindowLeft)
    local top  = tonumber(M.settings.leadsWindowTop)

    if left and top then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end

    win:SetDimensions(w, h)
end

------------------------------------------------------------
-- 显隐
------------------------------------------------------------

function Window.GetControl()
    return S.win
end

function Window.Show()
    Window.Create()
    if not S.win then return end

    -- 关掉设置面板（避免两个窗口叠在一起）
    Window.CloseSettingsPanel()

    -- ⚠ 先把数据准备好，再显示窗口
    --
    -- 之前是「先 SetHidden(false) 再 RefreshList()」，
    -- 结果窗口一显示，ComboBox 的 OnShow 立刻触发，
    -- 那时 S.allRecords 还是 nil，
    -- BuildOptionData 里的 M.zones.GetList(nil) 拿不到区域，
    -- 下拉里只有「全部区域 / 当前区域」。
    --
    -- 现在顺序改成：扫描 → 增强 → 缓存区域 → 再显示。
    S.allRecords = nil
    M.scanner.Invalidate()
    M.zones.Invalidate()

    -- 这一步会把 scanner 数据读出来、算出派生字段，
    -- 同时让区域列表重新收集（RefreshList 内部会 Invalidate zones）
    Window.RefreshList()

    -- 预热区域列表缓存
    --
    -- 提前把区域名全部查好放进缓存，
    -- 这样第一次展开下拉时不用现场计算，
    -- 也不会因为时序问题拿到空列表。
    if S.allRecords and #S.allRecords > 0 then
        M.zones.GetList(S.allRecords)
    end

    -- 数据就绪后再显示（走场景管理器，ESC 才能关闭）
    ShowViaScene()

    -- 重建全部下拉（之前 OnShow 触发时可能因数据未就绪被跳过）
    Addon.LeadsUI.RebuildAllCombos()

    -- 显示后算一次下拉宽度（窗口尺寸可能被拖动改过）
    Window.ResizeFilterCombos(S.win)
    Window.ResizeColumns(S.win)

end

--- 关掉游戏的设置界面（如果开着）。
---
--- 为什么不是只 Hide("settings")：
---   LAM 的设置面板挂在 gameMenuInGame 场景里，
---   只隐藏 "settings" 场景关不掉插件设置页，
---   结果就是线索窗口和设置面板叠在一起。
---
--- 所以要依次尝试两个场景名，哪个开着就关哪个。
function Window.CloseSettingsPanel()
    if not SCENE_MANAGER or type(SCENE_MANAGER.GetScene) ~= "function" then
        return
    end

    -- gameMenuInGame 是 LAM 插件设置所在的场景，优先关它
    for _, sceneName in ipairs({ "gameMenuInGame", "settings" }) do
        local scene = SCENE_MANAGER:GetScene(sceneName)

        if scene and type(scene.IsShowing) == "function" then
            local showing = scene.IsShowing(scene)
            if showing then
                SCENE_MANAGER:Hide(sceneName)
            end
        end
    end
end

function Window.Hide()
    CloseChatMenu()
    if S.win then
        -- 走场景管理器，才能和 Scene 的显示状态保持一致
        HideViaScene()
    end
end

function Window.Toggle()
    if Window.IsShown() then
        Window.Hide()
    else
        Window.Show()
    end
end

function Window.IsShown()
    return S.win ~= nil and not S.win:IsHidden()
end

function Window.OnSettingChanged()
    -- 设置被重置后，运行时的筛选状态和排序也要跟着回到默认
    --
    -- 重置按钮把 M.settings 里的记忆项清成了 nil，
    -- 但 S.filters 和表头选中项还是旧值，不重建的话界面不会变。
    if S.filters then
        S.filters = M.filter.NewState()
        Window.RestoreFilterState()
    end

    if S.list and S.list.sortHeaderGroup then
        local key = "stateRank"
        if M.settings and type(M.settings.leadsSortKey) == "string" then
            key = M.settings.leadsSortKey
        end
        if M.settings and M.settings.leadsSortOrder ~= nil then
            S.list.currentSortOrder = M.settings.leadsSortOrder
        end
        S.list.sortHeaderGroup:SelectAndResetSortForKey(key)
    end

    if Window.IsShown() then
        if S.combos then
            for _, dim in ipairs(FILTER_ORDER) do
                if S.combos[dim] then RebuildCombo(dim) end
            end
        end
        Window.RefreshList()
    end
end

------------------------------------------------------------
-- XML 回调入口
--
-- 为什么必须有一个全局表：
--   ESO 的 XML 回调（OnClicked / OnShow / OnInitialized / OnTextChanged）
--   只能调用全局函数，不能访问 local，也不能写带点的表方法以外的形式。
--   所以把全部回调收进这一个全局表，而不是散落成多个全局函数。
--
-- 用法（XML 里）：
--   AAA_LeadsUI.SetupFilter(self, "zone")
--   AAA_LeadsUI.Refresh()
------------------------------------------------------------

-- 挂到插件的唯一全局表下：AethlunaAA.LeadsUI
-- XML 回调通过 AethlunaAA.LeadsUI.xxx 访问
local AAA_LeadsUI = {}
Addon.LeadsUI = AAA_LeadsUI

--- 下拉框展开时重建条目。
function AAA_LeadsUI.SetupFilter(control, dim)
    local combo = ZO_ComboBox_ObjectFromContainer(control)
    if not combo then return end

    S.combos[dim] = combo
    combo:SetSortsItems(false)

    -- 数据还没就绪时不要渲染
    --
    -- OnShow 可能在 Window.Show() 准备好数据之前就触发
    -- （窗口创建、场景切换等时机会提前触发）。
    -- 那时 BuildOptionData 拿不到区域列表，渲染出来只有
    -- 「全部区域 / 当前区域」，而且会被 ComboBox 记住。
    --
    -- 所以这里先跳过，等 Show 里数据就绪后统一重建一次。
    if not S.allRecords or #S.allRecords == 0 then
        return
    end

    RebuildCombo(dim)
end

--- 重建全部五个下拉（数据就绪后调用）。
function AAA_LeadsUI.RebuildAllCombos()
    for _, dim in ipairs(FILTER_ORDER) do
        if S.combos[dim] then
            RebuildCombo(dim)
        end
    end
end

--- 搜索框的占位提示文字。
---
--- 供 XML 的 OnInitialized 调用：
---   ZO_EditDefaultText_Initialize(self, AAA_LeadsUI.SearchHintText())
---
--- 走函数而不是写死字符串，这样切换语言后重开窗口能拿到新文案。
function AAA_LeadsUI.SearchHintText()
    return L("LEADS_SEARCH_HINT")
end

--- 搜索框内容变化。
---
--- 实时过滤：每次输入都更新 S.filters.keyword 并刷新列表。
--- 输入很快时用 zo_callLater 合并多次刷新，避免每敲一个字都重建列表。
function AAA_LeadsUI.OnSearchChanged(editBox)
    if not editBox or not S.filters then return end

    local text = editBox:GetText() or ""
    S.filters.keyword = text

    -- 合并连续输入：120ms 内的多次变化只刷新一次
    if S.searchPending then return end
    S.searchPending = true

    zo_callLater(function()
        S.searchPending = false
        Window.RefreshList()
    end, 120)
end

--- 底部刷新按钮。
function AAA_LeadsUI.Refresh()
    S.allRecords = nil
    M.scanner.Invalidate()
    M.zones.Invalidate()
    Window.RefreshList()
end

--- 标题栏关闭按钮。
function AAA_LeadsUI.Close()
    Window.Hide()
end

--- 标题栏设置按钮：关闭线索窗口并打开本插件的 LAM 设置面板。
function AAA_LeadsUI.OpenSettings()
    Window.Hide()

    if Addon.Core.options and Addon.Core.options.Open then
        Addon.Core.options.Open()
    elseif LibAddonMenu2 and LibAddonMenu2.OpenToPanel
       and Addon.Core.options and Addon.Core.options.panel then
        LibAddonMenu2:OpenToPanel(Addon.Core.options.panel)
    else
        SCENE_MANAGER:Show("settings")
    end
end

--- 取排序表头的本地化文字。
---
--- 供 XML 的 OnInitialized 调用：
---     ZO_SortHeader_Initialize(self, AAA_LeadsUI.HeaderText("Name"), ...)
---
--- 为什么不在 XML 里写死中文：
------------------------------------------------------------
-- 表头装饰
--
-- 只保留【左描边】：
--   相邻表头如果各自画左右两条线，交界处会叠成 2px，粗细不一。
--   统一成「每列只画左边一条」，交界处永远 1px，
--   最后一列由 HeaderRightBorder 单独补右边一条收口。
--
-- 上下不画线：靠留白分隔就够了，加线会显得挤。
------------------------------------------------------------

--- 给某个表头补背景与左侧描边，并把文字右移与数据行对齐。
---
--- @param header userdata ZO_SortHeader 控件
function AAA_LeadsUI.HeaderFrame(header)
    if not header then return end

    local wm = WM
    if not wm then return end

    local function NewTex(suffix, color)
        local tex = wm:CreateControl(header:GetName() .. suffix, header, CT_TEXTURE)
        if tex then tex:SetColor(unpack(color)) end
        return tex
    end


    -- 左侧描边（1px）
    local left = NewTex("BorderLeft", { 1, 1, 1, 0.22 })
    if left then
        left:SetAnchor(TOPLEFT, header, TOPLEFT, 0, 0)
        left:SetAnchor(BOTTOMLEFT, header, BOTTOMLEFT, 0, 0)
        left:SetWidth(1)
    end

    -- 文字左内缩 6px，与数据行的 offsetX=6 对齐
    --
    -- ZO_SortHeader 内部文本控件名是 "Name"（不是 "Label"）。
    local label = header:GetNamedChild("Name")
    if label then
label:ClearAnchors()
label:SetAnchor(LEFT, header, LEFT, 6, 0)
    end
end

--- 给最后一列表头补右侧描边（各列只画左线，最右侧需要收口）。
--- @param header userdata
function AAA_LeadsUI.HeaderRightBorder(header)
    if not header then return end

    local wm = WM
    if not wm then return end

    local tex = wm:CreateControl(header:GetName() .. "BorderRight", header, CT_TEXTURE)
    if not tex then return end

    tex:SetColor(1, 1, 1, 0.22)
    tex:SetAnchor(TOPRIGHT, header, TOPRIGHT, 0, 0)
    tex:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, 0, 0)
    tex:SetWidth(1)
end

---   那样子切换英文不会变。ZO_SortHeader_Initialize 的 text 参数
---   只接受字符串，所以包一层函数在运行时取本地化值。
function AAA_LeadsUI.HeaderText(ctrlName)
    return Window.GetHeaderText(ctrlName)
end
