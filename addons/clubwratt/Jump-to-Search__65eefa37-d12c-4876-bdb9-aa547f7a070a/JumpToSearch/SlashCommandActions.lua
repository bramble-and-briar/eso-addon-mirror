local Log = JumpToSearch.LogUtils

local SlashCommandActions = {}

local USAGE = "/jts on|off | keyboard on|off"

---@param value boolean
---@return string
local function OnOff(value)
    return value and "on" or "off"
end

---@param args string Raw command arguments
function SlashCommandActions.HandleCommand(args)
    local command, remaining = JumpToSearch.SlashCommandUtils.ParseCommand(args)
    local state = JumpToSearch.state
    if not state then
        Log.Log("not initialized yet")
        return
    end
    local sv = state.savedVars

    if command == "on" then
        sv.enabled = true
        Log.Log("D-pad Right jump enabled")
    elseif command == "off" then
        sv.enabled = false
        Log.Log("D-pad Right jump disabled")
    elseif command == "keyboard" then
        if remaining == "on" or remaining == "off" then
            sv.openKeyboard = (remaining == "on")
        else
            sv.openKeyboard = not sv.openKeyboard
        end
        Log.Log("open keyboard on jump: %s", OnOff(sv.openKeyboard))
    elseif command == "" then
        Log.Log(USAGE)
    else
        Log.Log("unknown command '%s'. %s", command, USAGE)
    end
end

JumpToSearch.SlashCommandActions = SlashCommandActions
