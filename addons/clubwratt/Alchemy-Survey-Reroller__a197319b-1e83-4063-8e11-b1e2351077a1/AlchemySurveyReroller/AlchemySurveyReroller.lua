-- AlchemySurveyReroller.lua: namespace
AlchemySurveyReroller = {
    name = "AlchemySurveyReroller",
    displayName = "Alchemy Survey Reroller",
    version = "0.9.0",
    savedVarsName = "AlchemySurveyRerollerSavedVars",
    ---@type AlchemySurveyRerollerState
    state = nil,
}

---A line in the chat: the answer to a command or to a button of the settings.
---@param fmt string
function AlchemySurveyReroller.Chat(fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    CHAT_ROUTER:AddSystemMessage(string.format("[%s] %s", AlchemySurveyReroller.displayName, text))
end
