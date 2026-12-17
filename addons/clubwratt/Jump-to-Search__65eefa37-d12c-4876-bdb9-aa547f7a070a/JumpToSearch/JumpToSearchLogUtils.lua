-- JumpToSearchLogUtils.lua: replies to the player's slash commands, in chat
local LogUtils = {}

---@param fmt string
---@param ... any
---@return string
local function Format(fmt, ...)
    if select("#", ...) > 0 then
        return string.format(fmt, ...)
    end
    return fmt
end

---A line in the player's chat.
---@param fmt string
---@param ... any
function LogUtils.Log(fmt, ...)
    local msg = Format(fmt, ...)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(string.format("[%s] %s", JumpToSearch.name, msg))
    end
end

JumpToSearch.LogUtils = LogUtils
