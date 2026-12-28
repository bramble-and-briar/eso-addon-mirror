local AFC = AriesFurnitureCatalog
local Data = AFC.Data
local Chat = {}
AFC.GUI.Chat = Chat

local function DoStartChatInput(output)
    output = output or ""
    if output == "" then
        return
    end

    local editControl = CHAT_SYSTEM.textEntry.editControl
    output = editControl:GetText() .. output

    if IsProtectedFunction("StartChatInput") then
        CallSecureProtected("StartChatInput", output)
    else
        StartChatInput(output)
    end
end

function Chat.PostSource(itemId)
    local src = Data.GenStringifiedItemSrcInfo(itemId, 2, true, "chat")
    local text = GetString(SI_NAME__AFC__CHAT_SOURCE) .. Data.GetItemLink(itemId, true) .. " — " .. src
    DoStartChatInput(text)
end

function Chat.PostLink(itemId)
    DoStartChatInput(Data.GetItemLink(itemId, true))
end
