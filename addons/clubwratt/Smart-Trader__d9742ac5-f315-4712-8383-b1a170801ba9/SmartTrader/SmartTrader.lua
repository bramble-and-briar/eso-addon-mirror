-- SmartTrader.lua: Root namespace
-- Type definitions are centralized in SmartTraderTypes.lua
SmartTrader = {
    name = "SmartTrader",
    version = "2.2.1",
    ---@type SmartTraderState
    state = nil
}

---A line in the player's chat: the answer to a /st command.
---@param line string
function SmartTrader.Chat(line)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(line)
    end
end
