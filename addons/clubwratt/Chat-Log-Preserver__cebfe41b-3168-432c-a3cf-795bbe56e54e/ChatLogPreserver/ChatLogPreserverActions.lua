-- ChatLogPreserverActions.lua: Imperative actions

local ChatLogPreserverActions = {}

local MAX_RESTORE_ATTEMPTS = 10
local RESTORE_RETRY_DELAY_MS = 200

local function GetState()
    return ChatLogPreserver.state
end

local function GetSavedVars()
    local state = GetState()
    if not state then
        return nil
    end
    return state.savedVars
end

local function GetSettings()
    local savedVars = GetSavedVars()
    if not savedVars then
        return nil
    end
    return savedVars.settings
end

local function NotifyLogDialog(history)
    local logDialog = ChatLogPreserver.LogDialog
    if logDialog and logDialog.RefreshIfVisible then
        logDialog:RefreshIfVisible(history)
    end
end

local function ShouldCapture()
    local state = GetState()
    local settings = GetSettings()
    if not state or not settings then
        return false
    end
    if state.isRestoring then
        return false
    end
    return settings.enabled == true
end

-- A line saved in pieces is rare and worth knowing of: it goes to LibConsoleLogger's buffer (never chat)
-- when that library is installed, which is the author's own debugging set-up.
local function NoteLongLine(message, pieces)
    local library = rawget(_G, "LibConsoleLogger")
    if not library or not library.For then
        return
    end
    library:For(ChatLogPreserver.name):Buffer(ChatLogPreserver.Utils.LongLineNote(message, pieces))
end

local function AppendHistory(message, category)
    local savedVars = GetSavedVars()
    local settings = GetSettings()
    if not savedVars or not settings then
        return
    end

    if not savedVars.history then
        savedVars.history = {}
    end

    local entry = ChatLogPreserver.Utils.SavedEntry(message, category)
    savedVars.history[#savedVars.history + 1] = entry

    ChatLogPreserver.Utils.TrimHistory(savedVars.history, settings.maxEntries or 0)
    NotifyLogDialog(savedVars.history)
    -- Last, so the history is whole whatever the library does with the note.
    if entry.parts then
        NoteLongLine(message, #entry.parts)
    end
end

local function OnFormattedChatMessage(message, category)
    -- Both are saved: the game sends text and a numbered category, and anything else stays out.
    if type(message) ~= "string" or type(category) ~= "number" then
        return
    end
    if not ShouldCapture() then
        return
    end
    AppendHistory(message, category)
end

local function ReprintFormattedMessage(message, category)
    if not message or not category then
        return
    end
    if CHAT_ROUTER and CHAT_ROUTER.FireCallbacks then
        CHAT_ROUTER:FireCallbacks("FormattedChatMessage", message, category, nil, nil, nil, nil, nil)
        return
    end

    local chatSystem = ZO_GetChatSystem()
    if chatSystem and chatSystem.OnFormattedChatMessage then
        chatSystem:OnFormattedChatMessage(message, category, nil, nil, nil, nil, nil)
    end
end

local function RestoreHistoryInternal(attempt)
    local state = GetState()
    local savedVars = GetSavedVars()
    local settings = GetSettings()
    if not state or not savedVars or not settings then
        return
    end
    if not settings.enabled then
        return
    end
    if state.didRestore then
        return
    end

    local history = savedVars.history
    if not history or #history == 0 then
        state.didRestore = true
        return
    end

    local chatSystem = ZO_GetChatSystem()
    if not chatSystem or not chatSystem.loaded then
        if attempt < MAX_RESTORE_ATTEMPTS then
            zo_callLater(function()
                RestoreHistoryInternal(attempt + 1)
            end, RESTORE_RETRY_DELAY_MS)
        end
        return
    end

    state.isRestoring = true
    for i = 1, #history do
        local entry = history[i]
        ReprintFormattedMessage(ChatLogPreserver.Utils.MessageOf(entry), entry.category)
    end
    state.isRestoring = false
    state.didRestore = true
end

function ChatLogPreserverActions.RegisterChatCallback()
    local state = GetState()
    if not state or state.isChatCallbackRegistered then
        return
    end
    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnFormattedChatMessage)
    state.isChatCallbackRegistered = true
end

function ChatLogPreserverActions.RestoreHistory()
    RestoreHistoryInternal(1)
end

function ChatLogPreserverActions.EnforceMaxEntries()
    local savedVars = GetSavedVars()
    local settings = GetSettings()
    if not savedVars or not settings then
        return
    end
    ChatLogPreserver.Utils.TrimHistory(savedVars.history, settings.maxEntries or 0)
    NotifyLogDialog(savedVars.history)
end

function ChatLogPreserverActions.ClearHistory()
    local savedVars = GetSavedVars()
    if not savedVars then
        return
    end
    savedVars.history = {}
    NotifyLogDialog(savedVars.history)
end

function ChatLogPreserverActions.OnAddonLoaded()
    ChatLogPreserverActions.RegisterChatCallback()
end

---@param _initial boolean
function ChatLogPreserverActions.OnPlayerActivated(_initial)
    ChatLogPreserverActions.RestoreHistory()
end

ChatLogPreserver.Actions = ChatLogPreserverActions
