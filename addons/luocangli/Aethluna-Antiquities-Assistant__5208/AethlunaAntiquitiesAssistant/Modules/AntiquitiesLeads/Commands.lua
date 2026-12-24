--[[
    Aethluna Antiquities Assistant
    Modules/AntiquitiesLeads/Commands.lua -- 斜杠命令

    ══════════════════════════════════════════════════════════════
    命令
    ══════════════════════════════════════════════════════════════

        /aaa lead              打开古物线索窗口
        /aaa leadstate <名称>  查某个古物的状态判定详情

    ══════════════════════════════════════════════════════════════
    leadstate 的用途
    ══════════════════════════════════════════════════════════════

    游戏里古物数量很多，全列出来没法看。
    所以这个命令要求手动指定古物名，只输出那一条的判定依据。

    输出内容：
        · 各项 API 原始值（线索、进度、已挖次数、可重复、传说进度）
        · 当前判定出的状态
        · 状态优先级

    这个命令只用于排查判定问题，不在设置面板的命令列表里显示。
--]]

local Addon = AethlunaAA
local M     = Addon.Modules.AntiquitiesLeads

local Commands = {}
M.RegisterModule("commands", Commands)

local Utils = Addon.Core.utils

------------------------------------------------------------
-- 初始化
------------------------------------------------------------

function Commands.Initialize()
    local Cmd = Addon.Core.commandManager
    if not Cmd then return end    -- 命令系统未加载时跳过

    local mod = "AntiquitiesLeads"

    Cmd.Register("lead", function()
        M.OpenWindow()
    end, Utils.GetString("LEADS_CMD_HELP"), mod, 60)

    Cmd.Register("leadstate", function(rest)
        Commands.ShowState(rest)
    end, Utils.GetString("LEADS_CMD_STATE_HELP"), mod, 61)

end

------------------------------------------------------------
-- 查单个古物的状态
------------------------------------------------------------

--- 按名称查古物状态，输出判定依据。
---
--- @param rest string|nil 古物名称（模糊匹配）
function Commands.ShowState(rest)
    local scanner = M.scanner
    if not scanner then return end

    local keyword = (rest or ""):match("^%s*(.-)%s*$")
    if keyword == "" then
        Utils.Print(Utils.GetString("LEADS_ST_USAGE1"))
        Utils.Print(Utils.GetString("LEADS_ST_USAGE2"))
        return
    end

    local records = scanner.GetRecords and scanner.GetRecords() or {}
    if #records == 0 then
        Utils.Print(Utils.GetString("LEADS_ST_NO_DATA"))
        return
    end

    -- 模糊匹配（不区分大小写）
    local lowerKeyword = keyword:lower()
    local matched = {}

    for _, rec in ipairs(records) do
        local name = (rec.name or ""):lower()
        if name:find(lowerKeyword, 1, true) then
            matched[#matched + 1] = rec
        end
    end

    if #matched == 0 then
        Utils.Print(string.format(Utils.GetString("LEADS_ST_NOT_FOUND"), keyword))
        return
    end

    -- 匹配太多时提示收窄
    if #matched > 10 then
        Utils.Print(string.format(
            Utils.GetString("LEADS_ST_TOO_MANY"), #matched))
        for i = 1, math.min(10, #matched) do
            Utils.Print("  |c888888· " .. (matched[i].name or "?") .. "|r")
        end
        return
    end

    -- 输出每条匹配的详情
    local setMinRecovered = M.state.BuildSetMinRecovered(records)
    local basicIds = M.state.BuildBasicIds(records)
    for _, rec in ipairs(matched) do
        Commands.PrintRecordDetail(rec, setMinRecovered, basicIds)
    end
end

--- 输出一条古物的完整判定详情。
---
--- @param rec table Scanner 产出的记录
--- @param setMinRecovered table|nil 套装最低挖掘次数表
--- @param basicIds table|nil 最终基础古物 ID 表
function Commands.PrintRecordDetail(rec, setMinRecovered, basicIds)
    local state = M.state.Get(rec, setMinRecovered, basicIds)
    local info  = M.state.GetDisplay(state)
    local rank  = M.state.PRIORITY[state] or 99

    Utils.Print("|c66ccff================================|r")
    Utils.Print(string.format("|cFFFFFF[%d] %s|r", rec.id, rec.name or "?"))

    -- 原始 API 值
    Utils.Print(string.format(Utils.GetString("LEADS_ST_LEAD"),
        rec.haveLead and Utils.GetString("LEADS_ST_YES") or Utils.GetString("LEADS_ST_NO")))
    Utils.Print(string.format(Utils.GetString("LEADS_ST_PROGRESS"),
        rec.goals or 0))
        Utils.Print(string.format(Utils.GetString("LEADS_ST_EXCAVATED"),
        rec.recovered or 0))
    Utils.Print(string.format(Utils.GetString("LEADS_ST_REPEAT"),
        rec.repeatable and Utils.GetString("LEADS_ST_REP_YES") or Utils.GetString("LEADS_ST_REP_NO")))
    Utils.Print(string.format(Utils.GetString("LEADS_ST_LORE"),
        rec.loreGot or 0, rec.loreTotal or 0))
    Utils.Print(string.format(Utils.GetString("LEADS_ST_ZONE"),
        tostring(rec.zoneName or "?")))
    -- 名称行由表头 [id] name 提供，这里不再重复
    Utils.Print(string.format(Utils.GetString("LEADS_ST_SET"),
        rec.isSet and (rec.setName or "?") or Utils.GetString("LEADS_ST_NOT_SET")))

    -- 判定结果
    Utils.Print(string.format(Utils.GetString("LEADS_ST_STATE"),
        info.color, Utils.GetString(info.nameKey), rank))
end
