local A = AddOnAddOff
local D = {}
A.Diagnostics = D
function D.Notify(message)
    if CHAT_ROUTER then CHAT_ROUTER:AddSystemMessage(message) elseif d then d(message) end
end
