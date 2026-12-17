local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit

--------------------------------------------------
-- Copies
--------------------------------------------------
function L.CopyValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = v end
    return copy
end

function L.DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = L.DeepCopy(v) end
    return copy
end

local CopyValue = L.CopyValue
local DeepCopy = L.DeepCopy

--------------------------------------------------
-- Text
--------------------------------------------------
function L.RainbowText(text)
    text = tostring(text or "")
    local out = {}
    local idx = 1
    for ch in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
        if ch == " " then
            out[#out + 1] = ch
        else
            out[#out + 1] = "|c" .. L.RAINBOW_COLORS[((idx - 1) % #L.RAINBOW_COLORS) + 1] .. ch .. "|r"
            idx = idx + 1
        end
    end
    return table.concat(out)
end

function L.Colored(hex, text)
    return "|c" .. tostring(hex) .. tostring(text or "") .. "|r"
end

function L.Warning(text)
    return L.Colored(L.WARNING_COLOR, text)
end

local textCaches = {}
local TEXT_CACHE_MAX = 1000

function L.CachedText(format, value)
    local cache = textCaches[format]
    if not cache then
        cache = { count = 0, texts = {} }
        textCaches[format] = cache
    end
    local text = cache.texts[value]
    if text then return text end
    if cache.count >= TEXT_CACHE_MAX then
        cache.texts = {}
        cache.count = 0
    end
    text = string.format(format, value)
    cache.texts[value] = text
    cache.count = cache.count + 1
    return text
end

function L:Icon(texture)
    if type(texture) ~= "string" or texture == "" then return "" end
    return zo_iconFormat(texture, "100%", "100%") .. " "
end

--------------------------------------------------
-- Chat
--------------------------------------------------
local function ShowOnScreenChat(text)
    local chat = GAMEPAD_CHAT_SYSTEM
    local container = chat and chat.primaryContainer
    if not (container and container.currentBuffer and container.AddMessageToWindow) then return end
    local window = container.currentBuffer:GetParent()
    if not window then return end
    local category = CHAT_CATEGORY_SYSTEM or 0
    if IsChatContainerTabCategoryEnabled and window.tab and window.tab.index
        and IsChatContainerTabCategoryEnabled(container.id, window.tab.index, category) then
        return
    end
    container:AddMessageToWindow(window, text, 1, 1, 1, category)
    if container.windowContainer and container.windowContainer.SetHidden then
        container.windowContainer:SetHidden(false)
    end
    if chat.StartVisibilityTimer then chat:StartVisibilityTimer() end
end

local function LatestChatEntry()
    local entries = CHAT_MENU_GAMEPAD and CHAT_MENU_GAMEPAD.messageEntries
    if type(entries) ~= "table" then return nil end
    return entries[#entries]
end

local function AddChatLinks(entry, text)
    if not entry or type(entry.data) ~= "table" or entry.data.links then return end
    if type(ZO_ExtractLinksFromText) ~= "function" or type(ZO_VALID_LINK_TYPES_CHAT) ~= "table" then return end
    local links = {}
    ZO_ExtractLinksFromText(text, ZO_VALID_LINK_TYPES_CHAT, links)
    if #links == 0 then return end
    entry.data.links = links
end

function L:Chat(text)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        local before = LatestChatEntry()
        CHAT_ROUTER:AddSystemMessage(text)
        local after = LatestChatEntry()
        if after and after ~= before then pcall(AddChatLinks, after, text) end
    elseif CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(text)
    else
        d(text)
        return
    end
    pcall(ShowOnScreenChat, text)
end

--------------------------------------------------
-- Game Calls
--------------------------------------------------
function L:CallGame(name, ...)
    if IsPrivateFunction and IsPrivateFunction(name) then return false end
    if IsProtectedFunction and IsProtectedFunction(name) then
        if type(CallSecureProtected) ~= "function" then return false end
        local ok, done = pcall(CallSecureProtected, name, ...)
        return ok and done ~= false
    end
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return false end
    return (pcall(fn, ...))
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.CopyValue = CopyValue
P.DeepCopy = DeepCopy
