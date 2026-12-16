-- ZenModeChatUtils.lua: Pure rules for the chat on the HUD: what it takes, and its lines while the UI is hidden.

local ZenModeChatUtils = {}

-- How long a line takes to fade once its time is up: the game's own figure for a line of the HUD chat
-- (FADE_DURATION, ingame/chatsystem/gamepad/gamepadchatsystem.lua:55).
ZenModeChatUtils.FADE_SECONDS = 2

-- The chat on the HUD never takes what creatures say, whatever a tab's ticks are
-- (FILTERED_OUT_CATEGORIES, gamepadchatsystem.lua:386-392).
local NEVER_ON_HUD_CHAT = {
    [CHAT_CATEGORY_MONSTER_SAY] = true,
    [CHAT_CATEGORY_MONSTER_YELL] = true,
    [CHAT_CATEGORY_MONSTER_EMOTE] = true,
    [CHAT_CATEGORY_MONSTER_WHISPER] = true,
}

---@param category integer A chat category
---@return boolean
function ZenModeChatUtils.IsOnHudChat(category)
    return NEVER_ON_HUD_CHAT[category] == nil
end

---The lines show where the UI is faded and the HUD has a chat at all: a player who switched the game's chat on
---the HUD off sees no chat with the UI hidden either.
---@param faded boolean This add-on has the UI hidden, by the fade
---@param settings ZenModeSavedVars
---@param hudChatOn boolean The game's own setting for chat on the HUD
---@return boolean
function ZenModeChatUtils.ShowsLines(faded, settings, hudChatOn)
    return faded and settings.showChat == true and hudChatOn == true
end

---What the lines' text buffer is told (TextBufferControl:SetLineFade). 0, 0 is the game's own "never"
---(NEVER_FADE, gamepadchatsystem.lua:322).
---@param settings ZenModeSavedVars
---@return number staySeconds How long a line stays before it starts to fade
---@return number fadeSeconds How long the fading takes
function ZenModeChatUtils.LineFade(settings)
    if settings.chatFade then
        return settings.chatLineSeconds, ZenModeChatUtils.FADE_SECONDS
    end
    return 0, 0
end

ZenMode.ChatUtils = ZenModeChatUtils
