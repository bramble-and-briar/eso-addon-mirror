-- ChatLogPreserverActions.lua: Imperative actions

local ChatLogPreserverActions = {}

-- The saved lines are printed again a share of a frame at a time. The game stops every add-on for the rest
-- of a frame once add-ons have run for 1,000 ms in it, and its gamepad chat menu lays out its whole list for
-- each line it is given (ZO_ChatMenu_Gamepad:AddMessage), so a long history printed in the frame of arrival
-- ran past that on every UI load. The share is the few milliseconds a frame that staged work takes on a
-- console; a line is never cut, so a frame takes this and the one line that crosses it.
local RESTORE_STEP_MS = 4
local RESTORE_UPDATE_NAME = ChatLogPreserver.name .. "Restore"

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

-- Whether the line now passing through the chat is a saved one being printed again. The mark is the frame it
-- was made in, so that one left behind by a line the game cut short ends with that frame.
local function IsPrintingAgain(state)
    return state.printingAgainFrame == GetFrameTimeMilliseconds()
end

local function ShouldCapture()
    local state = GetState()
    local settings = GetSettings()
    if not state or not settings then
        return false
    end
    if IsPrintingAgain(state) then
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

local function PrintAgain(entry)
    local message = ChatLogPreserver.Utils.MessageOf(entry)
    if not message or not entry.category then
        return
    end
    local state = GetState()
    state.printingAgainFrame = GetFrameTimeMilliseconds()
    CHAT_ROUTER:FireCallbacks("FormattedChatMessage", message, entry.category)
    state.printingAgainFrame = nil
end

-- One frame's share of the lines to print again; the update handler until the last is printed.
local function RestoreStep()
    local chatSystem = ZO_GetChatSystem()
    if not chatSystem or not chatSystem.loaded then
        return
    end

    local state = GetState()
    local lines = state.restoreLines
    local stopAt = GetGameTimeMilliseconds() + RESTORE_STEP_MS
    repeat
        local index = state.restoreNext
        if index > #lines then
            EVENT_MANAGER:UnregisterForUpdate(RESTORE_UPDATE_NAME)
            state.restoreLines = nil
            return
        end
        -- Counted before it is printed: a line the game cuts short is passed over, never printed twice.
        state.restoreNext = index + 1
        PrintAgain(lines[index])
    until GetGameTimeMilliseconds() >= stopAt
end

function ChatLogPreserverActions.RegisterChatCallback()
    local state = GetState()
    if not state or state.isChatCallbackRegistered then
        return
    end
    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", OnFormattedChatMessage)
    state.isChatCallbackRegistered = true
end

---Starts printing the saved lines again, once in a UI load: as many of the newest as the game's chat holds,
---oldest first. The lines are taken now, so what is said or trimmed while they come back changes nothing.
function ChatLogPreserverActions.RestoreHistory()
    local state = GetState()
    local savedVars = GetSavedVars()
    local settings = GetSettings()
    if not state or not savedVars or not settings then
        return
    end
    if not settings.enabled or state.didRestore then
        return
    end
    state.didRestore = true

    local Utils = ChatLogPreserver.Utils
    state.restoreLines = Utils.Newest(savedVars.history, Utils.GAME_CHAT_LINES)
    state.restoreNext = 1
    EVENT_MANAGER:RegisterForUpdate(RESTORE_UPDATE_NAME, 0, RestoreStep)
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
