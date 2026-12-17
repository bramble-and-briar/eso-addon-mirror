---@meta ChatLogPreserverTypes
-- ChatLogPreserverTypes.lua: Centralized type definitions

---@alias object ZO_Object
---@class ZO_ColorDef

---@class ChatLogPreserver
---@field name string
---@field version string
---@field savedVarsName string
---@field savedVarsVersion number
---@field state ChatLogPreserverStateData|nil
---@field State? ChatLogPreserverState
---@field Actions? ChatLogPreserverActions
---@field Utils? ChatLogPreserverUtils
---@field Settings? ChatLogPreserverSettings
---@field LogDialog? ChatLogPreserverLogDialog

---@class ChatLogPreserverSavedMessage
---@field message string|nil the chat line, when it is short enough to save as one string
---@field parts string[]|nil the chat line in pieces, when it is not (ChatLogPreserverUtils.MessageOf joins them)
---@field category number
---@field raw boolean|nil whether the game gave the line raw text; nil on a line saved by 0.0.4 or earlier
---@field from string|nil the sender's account name
---@field to number|nil the channel of an incoming whisper
---@field color string|nil the line's own colour, as ZO_ColorDef:ToARGBHex gives it

---@class ChatLogPreserverSettingsData
---@field enabled boolean
---@field maxEntries number

---@class ChatLogPreserverSavedVars
---@field settings ChatLogPreserverSettingsData
---@field history ChatLogPreserverSavedMessage[]

---@class ChatLogPreserverStateData
---@field savedVars ChatLogPreserverSavedVars
---@field settingsDefaults ChatLogPreserverSettingsData
---@field didRestore boolean printing the saved lines again has begun in this UI load
---@field restoreLines ChatLogPreserverSavedMessage[]|nil the lines still being printed again, oldest first
---@field restoreNext number the place in restoreLines of the next line to print
---@field printingAgainFrame number|nil the frame time in which a saved line is being printed again
---@field isChatCallbackRegistered boolean

---@class ChatLogPreserverState
---@field Create fun(): ChatLogPreserverStateData

---@class ChatLogPreserverUtils
---@field BuildHistoryText fun(history: ChatLogPreserverSavedMessage[]|nil, maxLines: number|nil, newestFirst: boolean|nil): string
---@field TrimHistory fun(history: ChatLogPreserverSavedMessage[]|nil, maxEntries: number)
---@field MAX_SAVED_STRING_BYTES number
---@field Pieces fun(text: string, maxBytes: number): string[]
---@field SavedEntry fun(message: string, category: number, targetChannel: number|nil, fromDisplayName: string|nil, hasRaw: boolean, colorHex: string|nil): ChatLogPreserverSavedMessage
---@field ReplayValues fun(entry: ChatLogPreserverSavedMessage): string, number, number|nil, string|nil, string|nil, string|nil
---@field MessageOf fun(entry: ChatLogPreserverSavedMessage): string
---@field GAME_CHAT_LINES number
---@field Newest fun(history: ChatLogPreserverSavedMessage[]|nil, count: number): ChatLogPreserverSavedMessage[]

---@class ChatLogPreserverActions
---@field OnAddonLoaded fun()
---@field OnPlayerActivated fun(initial: boolean)
---@field ClearHistory fun()
---@field EnforceMaxEntries fun()
---@field RegisterChatCallback fun()
---@field RestoreHistory fun()

---@class ChatLogPreserverSettings
---@field Initialize fun()
---@field ResetToDefaults fun()

---@class ChatLogPreserverLogDialog
---@field Show fun(self: ChatLogPreserverLogDialog)
---@field Hide fun(self: ChatLogPreserverLogDialog)
---@field RefreshIfVisible fun(self: ChatLogPreserverLogDialog, history: ChatLogPreserverSavedMessage[]|nil)
