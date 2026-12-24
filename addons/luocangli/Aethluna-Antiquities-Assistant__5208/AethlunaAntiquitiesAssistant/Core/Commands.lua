--[[
    Aethluna Antiquities Assistant
    Core/Commands.lua -- 统一斜杠命令分发

    ══════════════════════════════════════════════════════════════
    为什么需要它
    ══════════════════════════════════════════════════════════════

    插件有多个功能模块，如果每个模块都自己注册斜杠命令，
    用户就要记一堆命令。

    这里把所有子命令收拢到一个 /aaa 下，各模块只需注册子命令：

        CommandManager.Register("reseteye", handler, "重置鉴宝者之眼按钮位置")
        CommandManager.Register("mark",   handler, "手动记录点位")

    用户统一用：
        /aaa reseteye
        /aaa mark

    ══════════════════════════════════════════════════════════════
    命令查找
    ══════════════════════════════════════════════════════════════

    精确匹配优先，其次前缀匹配（用于允许缩写的场景）。
    找不到时打印帮助。
--]]

local Addon = AethlunaAA
local Utils = Addon.Core.utils

local CommandManager = {}
Addon.Core.commandManager = CommandManager

-- 子命令表：name -> { handler = fn, help = "说明", module = "模块名" }
CommandManager.commands = {}

-- 帮助分组的顺序（按模块名）
CommandManager.helpOrder = {}

------------------------------------------------------------
-- 注册
------------------------------------------------------------
--- 注册一个子命令。
--- @param name string      子命令名（不含斜杠）
--- @param handler function  处理函数，签名 handler(rest)
--- @param help string|nil   帮助说明
--- @param moduleName string|nil  归属模块（用于帮助分组）
--- @param order number|nil  组内排序权重，小的在前（默认按名称字母序）
function CommandManager.Register(name, handler, help, moduleName, order)
    assert(type(name) == "string" and name ~= "", "command name required")
    assert(type(handler) == "function", "command handler required")

    name = string.lower(name)

    -- 重复注册时直接覆盖，避免初始化被调用两次时帮助里出现重复项
    CommandManager.commands[name] = {
        handler = handler,
        help    = help,
        module  = moduleName or "other",
        order   = order,
    }

    -- 记录模块顺序，帮助里按注册顺序分组
    if moduleName and not CommandManager.helpOrder[moduleName] then
        table.insert(CommandManager.helpOrder, moduleName)
    end
end

-- 允许 (name, handler, help) 这种省略模块的写法
function CommandManager.RegisterMany(list, moduleName)
    for _, entry in ipairs(list) do
        CommandManager.Register(entry[1], entry[2], entry[3], moduleName)
    end
end

------------------------------------------------------------
-- 分发
------------------------------------------------------------
--- 执行一条命令文本（不含前导斜杠）。
function CommandManager.Dispatch(msg)
    msg = string.lower(msg or "")
    local command, rest = string.match(msg, "^(%S*)%s*(.*)$")
    command = command or ""

    if command == "" then
        CommandManager.PrintHelp()
        return
    end

    local entry = CommandManager.commands[command]
    if not entry then
        -- 前缀匹配：允许 /aaa sn 匹配 sniff。
        -- 先解析出唯一命令，再和完整命令走同一个 pcall 出口。
        local matches = {}
        for name in pairs(CommandManager.commands) do
            if name:sub(1, #command) == command then
                table.insert(matches, name)
            end
        end

        if #matches == 1 then
            command = matches[1]
            entry = CommandManager.commands[command]
        elseif #matches > 1 then
            table.sort(matches)
            Utils.Print(Utils.GetString("CMD_AMBIGUOUS"),
                command, table.concat(matches, ", "))
            return
        else
            Utils.Print(Utils.GetString("CMD_UNKNOWN"), command)
            CommandManager.PrintHelp()
            return
        end
    end

    local ok, err = pcall(entry.handler, rest)
    if not ok then
        Utils.PrintError("command '/aaa " .. command .. "' failed: " .. tostring(err))
    end
end

------------------------------------------------------------
-- 帮助
------------------------------------------------------------
function CommandManager.PrintHelp()
    Utils.Print(Utils.GetString("CMD_HELP"))

    -- help 自己永远排在最前面
    Utils.Print("  |cffff00/aaa %-10s|r %s",
        "help", Utils.GetString("CMD_HELP_OPTIONS"))

    -- 用集合去重模块名，避免重复注册导致分组重复出现
    local seen = {}
    local order = {}
    for _, moduleName in ipairs(CommandManager.helpOrder) do
        if not seen[moduleName] then
            seen[moduleName] = true
            table.insert(order, moduleName)
        end
    end

    for _, moduleName in ipairs(order) do
        local lines = {}
        for name, entry in pairs(CommandManager.commands) do
            -- help 已在顶部单独打印，这里跳过
            if entry.module == moduleName and entry.help and name ~= "help" then
                table.insert(lines, { name = name, help = entry.help, order = entry.order })
            end
        end

        -- 有 order 的按 order 排，没有的排在后面并按字母序
        table.sort(lines, function(a, b)
            local ao = a.order or math.huge
            local bo = b.order or math.huge
            if ao ~= bo then return ao < bo end
            return a.name < b.name
        end)

        if #lines > 0 then
            Utils.Print("|c8080ff[%s]|r", moduleName)
            for _, item in ipairs(lines) do
                Utils.Print("  |cffff00/aaa %-10s|r %s", item.name, item.help)
            end
        end
    end
end

------------------------------------------------------------
-- 全局挂载
------------------------------------------------------------
function CommandManager.Initialize()
    local handler = function(msg)
        CommandManager.Dispatch(msg)
    end

    -- 所有模块的斜杠命令统一走这里
    SLASH_COMMANDS["/aaa"]         = handler
    SLASH_COMMANDS["/antiquities"] = handler
end

-- 纳入全局初始化队列。
-- 必须早于各模块，因为模块初始化时会往里注册子命令。
table.insert(Addon.modules, CommandManager)
CommandManager.__name = "commandManager"
