-- ZenModeChatLineActions.lua: Chat lines on an empty screen.
--
-- Faded, the game's chat is gone with the rest of the UI. With Show chat lines on, a window of this add-on's own,
-- told not to take the root control's alpha, lies over the place of the game's chat lines and draws each new
-- message as the game does: the same text, colour, font and size, and nothing else (no box, no entry field, no
-- icon). A message is drawn when the game would put it on the HUD chat (ChatChannelActions.Takes).
--
-- The window holds only what arrived while the UI was hidden and is emptied when the UI comes back, where the
-- game's chat has every line. The engine's own way of hiding stops all drawing, so there is no window then.

local ZenModeChatLineActions = {}

local Utils = ZenMode.ChatUtils
local Channels = ZenMode.ChatChannelActions

-- Asked about by name at load: a console keeps some functions from add-ons, and touching one raises.
local LINE_FUNCTIONS = { "GetChatCategoryColor", "GetGamepadChatFontSize" }

local WINDOW_NAME = ZenMode.name .. "ChatLines"
-- The window is as tall as the game's chat lines, about a dozen lines of the smallest text: lines older than this
-- are let go.
local MAX_LINES = 30

-- Created at the first showing. Userdata: nil is the only thing they are compared with.
local window = nil
local buffer = nil

---Leave the chat lines alone for the rest of the session, and say so on screen.
---@param why string
local function Fail(why)
    local live = ZenMode.state.chat
    live.failed = true
    live.shown = false
    if window ~= nil then
        window:SetHidden(true)
    end
    ZenMode.Alert("no chat lines until the UI reloads. " .. why)
end

---@param container table The game's chat container
local function CreateWindow(container)
    window = WINDOW_MANAGER:CreateTopLevelWindow(WINDOW_NAME)
    window:SetHidden(true)
    window:SetInheritAlpha(false)
    -- Over the game's own lines, wherever the chat stands on this screen.
    local lines = container.windowContainer
    window:SetAnchor(TOPLEFT, lines, TOPLEFT, 0, 0)
    window:SetAnchor(BOTTOMRIGHT, lines, BOTTOMRIGHT, 0, 0)

    -- As the game's own buffer is set up (gamepadchatsystem.xml:3-6, CONSOLE_SETTINGS in gamepadchatsystem.lua).
    buffer = WINDOW_MANAGER:CreateControl(WINDOW_NAME .. "Buffer", window, CT_TEXTBUFFER)
    buffer:SetAnchorFill(window)
    buffer:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    buffer:SetLinesInheritAlpha(true)
    buffer:SetLinkEnabled(true)
    buffer:SetMaxHistoryLines(MAX_LINES)
end

---@return boolean shown false while the game has not loaded its chat yet, at the first arrival in the world
local function ShowWindow()
    local container = GAMEPAD_CHAT_SYSTEM.primaryContainer
    if not container then
        return false
    end
    if window == nil then
        CreateWindow(container)
    end
    -- Each time, so a change of the game's text size or of this add-on's rows holds from the next hiding on.
    local staySeconds, fadeSeconds = Utils.LineFade(ZenMode.state.savedVars)
    buffer:SetFont(container:GetChatFontFormatString(GAMEPAD_CHAT_SYSTEM:GetFontSizeFromSetting()))
    buffer:SetLineFade(staySeconds, fadeSeconds)
    window:SetHidden(false)
    ZenMode.state.chat.lines = 0
    return true
end

local function HideWindow()
    window:SetHidden(true)
    buffer:Clear()
    ZenMode.Log(string.format("chat lines: %d drawn while the UI was hidden", ZenMode.state.chat.lines))
end

---@param faded boolean
local function Follow(faded)
    local state = ZenMode.state
    local live = state.chat
    local shows = Utils.ShowsLines(faded, state.savedVars, GAMEPAD_CHAT_SYSTEM:IsHUDEnabled())
    if shows == live.shown then
        return
    end
    if shows then
        live.shown = ShowWindow()
    else
        HideWindow()
        live.shown = false
    end
end

---Show the chat lines while this add-on has the UI faded, and hide and empty them otherwise. Called every tick
---and after every change; it never throws.
---@param faded boolean This add-on has the UI hidden, by the fade
function ZenModeChatLineActions.Follow(faded)
    local live = ZenMode.state.chat
    if not live.available or live.failed then
        return
    end
    local ok, err = pcall(Follow, faded)
    if not ok then
        pcall(Fail, "Error: " .. string.sub(tostring(err), 1, 300))
    end
end

---@param message string
---@param category integer|nil The game gives none for a message it has no channel for, and puts it on no tab
---@param overrideColorDef table|nil
local function AddLine(message, category, overrideColorDef)
    if category == nil or not Channels.Takes(category) then
        return
    end
    -- SharedChatContainer:AddEventMessageToWindow, sharedchatsystem.lua:918.
    local r, g, b
    if overrideColorDef then
        r, g, b = overrideColorDef:UnpackRGB()
    else
        r, g, b = GetChatCategoryColor(category)
    end
    buffer:AddMessage(message, r, g, b, category)
    local live = ZenMode.state.chat
    live.lines = live.lines + 1
end

---Every chat message, formatted, as the game's own chat gets it (ZO_ChatRouter:FormatAndAddChatMessage,
---chathandlers.lua:416). A throw here would end the game's own delivery of the message, so nothing leaves.
local function OnFormattedChatMessage(message, category, _targetChannel, _fromDisplayName, _rawMessageText, _narrationMessage, overrideColorDef)
    if not ZenMode.state.chat.shown then
        return
    end
    local ok, err = pcall(AddLine, message, category, overrideColorDef)
    if not ok then
        pcall(Fail, "Error: " .. string.sub(tostring(err), 1, 300))
    end
end

---@return string|nil missing In words what this client lacks for it; nil where all is there
local function Missing()
    if not Channels.IsAvailable() then
        return "the chat's channels are not there to read"
    end
    for index = 1, #LINE_FUNCTIONS do
        local name = LINE_FUNCTIONS[index]
        if IsPrivateFunction(name) or IsProtectedFunction(name) then
            return name .. " is closed to add-ons"
        end
    end
    local chat = GAMEPAD_CHAT_SYSTEM
    if type(chat.IsHUDEnabled) ~= "function" or type(chat.GetFontSizeFromSetting) ~= "function" then
        return "the game's GAMEPAD_CHAT_SYSTEM is not as this add-on knows it"
    end
    local router = rawget(_G, "CHAT_ROUTER")
    if type(router) ~= "table" or type(router.RegisterCallback) ~= "function" then
        return "the game has no CHAT_ROUTER"
    end
    return nil
end

function ZenModeChatLineActions.Initialize()
    local missing = Missing()
    if missing then
        ZenMode.Log("chat lines left alone: " .. missing)
        return
    end
    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnFormattedChatMessage)
    ZenMode.state.chat.available = true
end

ZenMode.ChatLineActions = ZenModeChatLineActions
