-- Chat messages levels, saved once per PC in LibFury_Saved.chat:
--   all = "all" | "imp" | "none" (nil = "all"), pop = true | nil,
--   addon[chatName] = level (nil = same as all), feature[chatName][id] = level (nil = same as addon).

local L = LibFury

local function ChatSaved()
    if not L.sv then return nil end
    L.sv.chat = L.sv.chat or {}
    return L.sv.chat
end

-- What the player picked at one level, nil for "Same as". No addon name = all addons ("all" if unset).
function L:GetChatLevel(chatName, feature)
    local c = L.sv and L.sv.chat
    if not chatName then return (c and c.all) or "all" end
    if not c then return nil end
    if feature then return c.feature and c.feature[chatName] and c.feature[chatName][feature] end
    return c.addon and c.addon[chatName]
end

function L:SetChatLevel(chatName, feature, level)
    local c = ChatSaved()
    if not c then return end
    if level == "same" then level = nil end
    if not chatName then
        if level == "all" then level = nil end
        c.all = level
    elseif feature then
        c.feature = c.feature or {}
        c.feature[chatName] = c.feature[chatName] or {}
        c.feature[chatName][feature] = level
    else
        c.addon = c.addon or {}
        c.addon[chatName] = level
    end
end

-- The level that counts for a line: the feature's, else the addon's, else all addons'.
function L:ChatLevel(chatName, feature)
    return (feature and L:GetChatLevel(chatName, feature)) or L:GetChatLevel(chatName) or L:GetChatLevel()
end

function L:ChatPopups()
    return (L.sv and L.sv.chat and L.sv.chat.pop) == true
end

function L:SetChatPopups(on)
    local c = ChatSaved()
    if not c then return end
    if on then c.pop = true else c.pop = nil end
end
