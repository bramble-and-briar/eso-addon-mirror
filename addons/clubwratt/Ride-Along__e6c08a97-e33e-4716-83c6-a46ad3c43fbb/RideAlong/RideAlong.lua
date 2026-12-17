-- RideAlong.lua: Root namespace
RideAlong = {
    name = "RideAlong",
    version = "0.1.1",
    savedVarsName = "RideAlongSavedVars",
    savedVarsVersion = 1,
    ---@type RideAlongState
    state = nil,
}

---Tell the player something in chat (command replies and setup errors).
---@param message string
function RideAlong.Chat(message)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage(string.format("[%s] %s", RideAlong.name, message))
    end
end
