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

-- What only a console can show is logged by the add-on's own lines: what a replay handed back and what it
-- cost, what the game's history made of it, and whether an action on a replayed row ran. They go to
-- LibConsoleLogger's buffer (never chat), and only with the add-on's "Log to Console Logger" setting on.
local function DebugLogger()
    local settings = GetSettings()
    if not settings or settings.logging ~= true then
        return nil
    end
    local library = rawget(_G, "LibConsoleLogger")
    if not library or not library.For then
        return nil
    end
    return library:For(ChatLogPreserver.name)
end

-- How many of a UI load's first lines are described as they are saved: enough to see each kind once.
local CAPTURES_LOGGED = 5

-- The links the game's history will read from a line's raw text, counted the game's way.
local function CountLinks(rawMessageText)
    if type(rawMessageText) ~= "string" then
        return 0
    end
    local links = {}
    ZO_ExtractLinksFromText(rawMessageText, ZO_VALID_LINK_TYPES_CHAT, links)
    return #links
end

local function NoteCapture(entry, message, rawMessageText)
    local state = GetState()
    if state.capturesLogged >= CAPTURES_LOGGED then
        return
    end
    local logger = DebugLogger()
    if not logger then
        return
    end
    state.capturesLogged = state.capturesLogged + 1
    logger:Buffer(string.format("capture: cat=%d from=%s to=%s raw=%s links=%d color=%s bytes=%d pieces=%d",
        entry.category, entry.from and "yes" or "no", tostring(entry.to or "-"), entry.raw and "yes" or "no",
        CountLinks(rawMessageText), entry.color or "no", #message, entry.parts and #entry.parts or 1))
end

local function AppendHistory(entry, message, rawMessageText)
    local savedVars = GetSavedVars()
    local settings = GetSettings()
    if not savedVars or not settings then
        return
    end

    if not savedVars.history then
        savedVars.history = {}
    end

    savedVars.history[#savedVars.history + 1] = entry

    ChatLogPreserver.Utils.TrimHistory(savedVars.history, settings.maxEntries or 0)
    NotifyLogDialog(savedVars.history)
    -- Last, so the history is whole whatever the library does with the notes.
    if entry.parts then
        NoteLongLine(message, #entry.parts)
    end
    NoteCapture(entry, message, rawMessageText)
end

-- A replay's own figures: one table a UI load, a few numbers counted per line.
local function NewReplay(logging)
    local replay = {
        startedAt = GetGameTimeMilliseconds(),
        frames = 0,
        spentMs = 0,
        longestMs = 0,
        lines = 0,
        withFields = 0,
        before = 0,
        withSender = 0,
    }
    if logging then
        -- The add-on pool and the Lua heap before, and the senders, so that a whisper begun later can be told
        -- to be one to a replayed row's sender.
        local pool = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
        replay.poolBefore = pool and pool() or -1
        replay.heapBefore = collectgarbage("count")
        replay.senders = {}
    end
    return replay
end

local function CountPrinted(replay, entry, fromDisplayName)
    replay.lines = replay.lines + 1
    if ChatLogPreserver.Utils.IsSavedBefore(entry) then
        replay.before = replay.before + 1
    else
        replay.withFields = replay.withFields + 1
    end
    if fromDisplayName then
        replay.withSender = replay.withSender + 1
        if replay.senders then
            replay.senders[fromDisplayName] = true
        end
    end
end

-- The game's gamepad chat history, read and left alone: its rows, those with a sender (which have the
-- options button, chatmenu_gamepad.lua:128-139) and those with links (the tooltip, :476-490).
local function DescribeHistoryRows()
    local menu = rawget(_G, "CHAT_MENU_GAMEPAD")
    local entries = menu and menu.messageEntries
    if type(entries) ~= "table" then
        return "history rows: no gamepad chat history"
    end
    local withSender, withLinks = 0, 0
    for _, row in ipairs(entries) do
        local data = row.data
        if data and data.fromDisplayName and data.fromDisplayName ~= "" then
            withSender = withSender + 1
        end
        if data and data.links then
            withLinks = withLinks + 1
        end
    end
    return string.format("history rows: %d, %d with a sender (options button), %d with links (tooltip)",
        #entries, withSender, withLinks)
end

local function NoteReplay(replay)
    local logger = DebugLogger()
    if not logger or not replay.senders then
        return
    end
    local pool = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
    logger:Buffer(string.format("replay: %d lines in %d frames over %.0f ms, %.0f ms of add-on time, longest step %.0f ms;"
        .. " %d with all seven values (saved from 0.0.5), %d as before (saved by 0.0.4 or earlier), %d with a sender;"
        .. " pool %.1f -> %.1f MB, heap %.0f -> %.0f KB",
        replay.lines, replay.frames, GetGameTimeMilliseconds() - replay.startedAt, replay.spentMs, replay.longestMs,
        replay.withFields, replay.before, replay.withSender,
        replay.poolBefore, pool and pool() or -1, replay.heapBefore, collectgarbage("count")))
    logger:Buffer(DescribeHistoryRows())
end

-- Whether the gamepad history's options button reads trusted to the engine: the button the game builds at
-- the screen's first showing (AddSocialOptionsKeybind, zo_socialoptionsdialog_gamepad.lua:133-147).
local function OptionsButtonTrust()
    local menu = rawget(_G, "CHAT_MENU_GAMEPAD")
    local isTrusted = rawget(_G, "IsTrustedFunction")
    local descriptor = menu and menu.chatEntryListKeybindDescriptor
    if type(descriptor) ~= "table" or not isTrusted then
        return "unknown (not built yet)"
    end
    for _, button in ipairs(descriptor) do
        if button.keybind == "UI_SHORTCUT_PRIMARY" and type(button.callback) == "function" then
            return tostring(isTrusted(button.callback))
        end
    end
    return "unknown (no options button)"
end

-- Heard when the chat's channel changes (ZO_ChatRouter:SetCurrentChannelData, chathandlers.lua:453-457): the
-- Whisper option of a row ends there (StartChatInput, zo_socialoptionsdialog_gamepad.lua:211-215), so a
-- whisper to a replayed row's sender says that option ran. It reads, writes nothing of the game's and
-- assumes nothing of the order of the listeners.
local function OnChatChannelUpdated()
    local logger = DebugLogger()
    if not logger then
        return
    end
    local channelData, target = CHAT_ROUTER:GetCurrentChannelData()
    if type(channelData) ~= "table" or channelData.id ~= CHAT_CHANNEL_WHISPER or type(target) ~= "string" then
        return
    end
    local state = GetState()
    if state.lastWhisperTarget == target then
        return
    end
    state.lastWhisperTarget = target
    local senders = state.replay and state.replay.senders
    logger:Buffer(string.format("whisper: the text box is addressed to %s, %s; history options button trusted=%s",
        target, (senders and senders[target]) and "the sender of a replayed row" or "no sender of a replayed row",
        OptionsButtonTrust()))
end

-- A line's own colour, as hex: the game gives one only to the kill feed (ZO_WHITE, chathandlers.lua:295).
local function ColorHexOf(overrideColorDef)
    if type(overrideColorDef) == "table" and type(overrideColorDef.ToARGBHex) == "function" then
        return overrideColorDef:ToARGBHex()
    end
    return nil
end

-- The router's seven values (chathandlers.lua:416). The narration is not saved: a replay reads nothing aloud.
local function OnFormattedChatMessage(message, category, targetChannel, fromDisplayName, rawMessageText, _narration,
                                      overrideColorDef)
    -- The game sends text and a numbered category, and anything else stays out.
    if type(message) ~= "string" or type(category) ~= "number" then
        return
    end
    if not ShouldCapture() then
        return
    end
    local entry = ChatLogPreserver.Utils.SavedEntry(message, category, targetChannel, fromDisplayName,
        type(rawMessageText) == "string", ColorHexOf(overrideColorDef))
    AppendHistory(entry, message, rawMessageText)
end

-- What a replay hands the chat as the narration: the chat window reads a line aloud through
-- SCREEN_NARRATION_MANAGER:NarrateChatMessage, which reads nothing for an empty text
-- (gamepadchatsystem.lua:111-112, screennarrationmanager.lua:1523-1529). The history's rows keep it unread.
local NO_NARRATION = ""

local function PrintAgain(entry, replay)
    local message, category, targetChannel, fromDisplayName, rawText, colorHex = ChatLogPreserver.Utils.ReplayValues(entry)
    if not message or not category then
        return
    end
    local color = colorHex and ZO_ColorDef:New(colorHex) or nil
    local state = GetState()
    state.printingAgainFrame = GetFrameTimeMilliseconds()
    -- The router's "FormattedChatMessage" alone: its "TargetAddedToChannel", which makes a whisper's sender the
    -- reply target, is left out (chathandlers.lua:411-414).
    CHAT_ROUTER:FireCallbacks("FormattedChatMessage", message, category, targetChannel, fromDisplayName, rawText,
        NO_NARRATION, color)
    state.printingAgainFrame = nil
    CountPrinted(replay, entry, fromDisplayName)
end

local function FinishRestore(state)
    EVENT_MANAGER:UnregisterForUpdate(RESTORE_UPDATE_NAME)
    state.restoreLines = nil
    NoteReplay(state.replay)
end

-- One frame's share of the lines to print again; the update handler until the last is printed.
local function RestoreStep()
    local chatSystem = ZO_GetChatSystem()
    if not chatSystem or not chatSystem.loaded then
        return
    end

    local state = GetState()
    local lines = state.restoreLines
    local replay = state.replay
    local stepStart = GetGameTimeMilliseconds()
    local stopAt = stepStart + RESTORE_STEP_MS
    local done = false
    replay.frames = replay.frames + 1
    repeat
        local index = state.restoreNext
        if index > #lines then
            done = true
            break
        end
        -- Counted before it is printed: a line the game cuts short is passed over, never printed twice.
        state.restoreNext = index + 1
        PrintAgain(lines[index], replay)
    until GetGameTimeMilliseconds() >= stopAt
    local took = GetGameTimeMilliseconds() - stepStart
    replay.spentMs = replay.spentMs + took
    if took > replay.longestMs then
        replay.longestMs = took
    end
    if done then
        FinishRestore(state)
    end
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
    state.replay = NewReplay(DebugLogger() ~= nil)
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

---Listens for the chat's channel changing, for the "whisper:" debug line; once, and only with logging on, so
---a player who never logs adds nothing to the game's list of listeners.
function ChatLogPreserverActions.ListenForWhisper()
    local state = GetState()
    if not state or state.isChannelCallbackRegistered or not DebugLogger() then
        return
    end
    CALLBACK_MANAGER:RegisterCallback("OnChatChannelUpdated", OnChatChannelUpdated)
    state.isChannelCallbackRegistered = true
end

---@param enabled boolean
function ChatLogPreserverActions.SetLogging(enabled)
    local settings = GetSettings()
    if not settings then
        return
    end
    settings.logging = enabled
    ChatLogPreserverActions.ListenForWhisper()
end

function ChatLogPreserverActions.OnAddonLoaded()
    ChatLogPreserverActions.RegisterChatCallback()
    ChatLogPreserverActions.ListenForWhisper()
end

---@param _initial boolean
function ChatLogPreserverActions.OnPlayerActivated(_initial)
    ChatLogPreserverActions.RestoreHistory()
end

ChatLogPreserver.Actions = ChatLogPreserverActions
