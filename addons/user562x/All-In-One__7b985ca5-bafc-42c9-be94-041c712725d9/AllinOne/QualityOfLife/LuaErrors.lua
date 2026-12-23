local ME = AllinOne
local QoL = ME.QualityOfLife
local Shared = QoL.share

--------------------------------------------------
-- Config
--------------------------------------------------
QoL.errorChoices = {
    { name = "Show",         value = "show" },
    { name = "Hide",         value = "hide" },
    { name = "List in Chat", value = "chat" },
}

--------------------------------------------------
-- Lua Errors
--------------------------------------------------
local function ErrorTitle(errorCode)
    local code = tonumber(errorCode) and string.format("%X", tonumber(errorCode)) or ""
    if code == "" then return "Unknown error." end
    if ZO_SELECTED_TEXT then code = ZO_SELECTED_TEXT:Colorize(code) end
    return code
end

local function SelectedError()
    local list = CHAT_MENU_GAMEPAD and CHAT_MENU_GAMEPAD.list
    if not (list and list.GetTargetData) then return nil end
    local target = list:GetTargetData()
    local id = target and type(target.data) == "table" and target.data.allInOneErrorId
    return id and Shared.errorList[id] or nil
end

local function ShowError(entry)
    local frame = ZO_ERROR_FRAME
    if not frame then return end
    local suppressed = frame.suppressErrorDialog
    frame.suppressErrorDialog = false
    Shared.showing = true
    pcall(frame.OnUIError, frame, entry.text, entry.code)
    Shared.showing = false
    frame.suppressErrorDialog = suppressed
end

local function LatestChatEntry()
    local entries = CHAT_MENU_GAMEPAD and CHAT_MENU_GAMEPAD.messageEntries
    if type(entries) ~= "table" then return nil end
    return entries[#entries]
end

local function KeepError(errorString, errorCode)
    Shared.nextError = Shared.nextError + 1
    Shared.errorList[Shared.nextError] = { text = errorString, code = errorCode }
    Shared.errorOrder[#Shared.errorOrder + 1] = Shared.nextError
    if #Shared.errorOrder > Shared.ERROR_KEEP then
        Shared.errorList[table.remove(Shared.errorOrder, 1)] = nil
    end
    return Shared.nextError
end

local function ListError(errorString, errorCode)
    local id = KeepError(errorString, errorCode)
    local before = LatestChatEntry()
    Shared.printing = true
    pcall(ME.Chat, ME, ME:ChatPrefix(Shared.ERROR_FEATURE) .. ErrorTitle(errorCode))
    Shared.printing = false
    local entry = LatestChatEntry()
    if entry and entry ~= before and type(entry.data) == "table" then
        entry.data.allInOneErrorId = id
    end
end

local function HookErrorKeybind()
    if Shared.hooked.errorKeybind then return end
    local descriptor = CHAT_MENU_GAMEPAD and CHAT_MENU_GAMEPAD.chatEntryListKeybindDescriptor
    if type(descriptor) ~= "table" then return end
    for i = 1, #descriptor do
        local button = descriptor[i]
        if button.keybind == "UI_SHORTCUT_PRIMARY" then
            local name, enabled, visible, callback = button.name, button.enabled, button.visible, button.callback
            button.name = function(...)
                if SelectedError() then return Shared.ERROR_KEYBIND end
                if type(name) == "function" then return name(...) end
                return name
            end
            button.enabled = function(...)
                if SelectedError() then return true end
                if type(enabled) == "function" then return enabled(...) end
                return enabled == nil or enabled == true
            end
            button.visible = function(...)
                if SelectedError() then return true end
                if type(visible) == "function" then return visible(...) end
                return visible == nil or visible == true
            end
            button.callback = function(...)
                local entry = SelectedError()
                if entry then
                    ShowError(entry)
                    return
                end
                if callback then return callback(...) end
            end
            Shared.hooked.errorKeybind = true
            return
        end
    end
end

function Shared.HookErrors()
    if Shared.hooked.errors or not (ZO_ERROR_FRAME and type(ZO_ERROR_FRAME.OnUIError) == "function") then return end
    ZO_PreHook(ZO_ERROR_FRAME, "OnUIError", function(self, errorString, errorCode)
        if Shared.showing then return false end
        local mode = Shared.SV().qolLuaErrors
        if mode ~= "hide" and mode ~= "chat" then return false end
        if mode == "chat" and not Shared.printing and errorString then
            local suppressed = errorCode ~= nil and type(self.suppressedErrors) == "table" and self.suppressedErrors[errorCode]
            local key = tostring(errorCode or errorString)
            if not suppressed and not Shared.seenErrors[key] then
                Shared.seenErrors[key] = true
                HookErrorKeybind()
                ListError(errorString, errorCode)
            end
        end
        return true
    end)
    if CHAT_MENU_GAMEPAD and type(CHAT_MENU_GAMEPAD.OnShow) == "function" then
        ZO_PreHook(CHAT_MENU_GAMEPAD, "OnShow", function() HookErrorKeybind() end)
    end
    Shared.hooked.errors = true
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function QoL:ErrorOptions()
    local defaults = self.defaults

    return {
        {
            type    = "dropdown",
            name    = "Errors",
            choices = self.errorChoices,
            default = defaults.qolLuaErrors,
            tooltip = "What happens when an add-on has a Lua error, the pop-up with a code you sometimes see:\n" .. ME:Bullets({
                        "Show: the error window pops up like normal",
                        "Hide: error windows never show",
                        "List in Chat: no window, each error is listed in chat once",
                    }) .. "\n\nWith List in Chat, highlight an error in text chat and press " .. ME:ActionButton("UI_SHORTCUT_PRIMARY", "A") .. " " .. Shared.ERROR_KEYBIND .. " to read it.\n\n"
                    .. ME:DefaultTip("Show"),
            getFunc = function() return Shared.SV().qolLuaErrors end,
            setFunc = function(val)
                Shared.SV().qolLuaErrors = val
                QoL:Refresh()
            end,
        },
    }
end

ME:RegisterFeature(QoL)
