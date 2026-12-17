-- Save Guard: the game's two save-overwrite prompts can no longer be answered "Yes".
--
-- The prompts are the game's dialogs ESO_Dialogs.CORRUPT_SAVE and ESO_Dialogs.ALLOW_OVERWRITE
-- (common/zo_saveloaddialog/zo_saveloaddialog.lua), both shown by the game's one handler of EVENT_SLD_SAVE_LOAD_ERROR.
-- In each, button 1 is Yes and takes the primary button (Cross), button 2 is No and takes the negative one (Circle), by
-- their places (libraries/zo_dialog/gamepad/zo_genericdialog_gamepad.lua, DialogKeybindStripDescriptor:SetKeybind). As
-- this file runs, button 1 of each definition becomes a copy of its button 2: the game's own label and the game's own
-- callback, so either button answers No by the game's own call. One sentence, the same for both, is added under the
-- game's text. The game reads the definition at every showing (ZO_Dialogs_ShowDialog), so every showing is guarded.
-- A definition not shaped as expected is left as it is, the other prompt is guarded all the same, and the load line says
-- why.
--
-- /saveguard shows a look-alike of the corrupt-save prompt whose buttons only log. Nothing is hooked, nothing runs each
-- frame, nothing is saved; the way back to "Yes" is to disable the add-on.

local NAME = "SaveGuard"
local DIALOG_NAME = "CORRUPT_SAVE"
local TEST_DIALOG_NAME = "SAVE_GUARD_TEST"
---The prompts guarded, each by its dialog name and the string id of the game's text.
local PROMPTS = {
    { dialog = "CORRUPT_SAVE", text = "SI_CORRUPT_SAVE" },
    { dialog = "ALLOW_OVERWRITE", text = "SI_ALLOW_OVERWRITE" },
}
local SENTENCE = "Save Guard has taken \"Yes\" off, since \"Yes\" wipes all add-on saved data for good; no backup is restored. \"No\" keeps it, and nothing more is saved until you close the game fully, not just log out, and start it again."
local TEST_LINE = "TEST from /saveguard: a look-alike whose buttons answer nothing to the game. Reload the UI (/reloadui) when done."
local BUTTON_KEYS = { text = true, callback = true }

---One line in LibConsoleLogger's buffer, where it is installed; never chat, never an error.
---@param text string
local function Log(text)
    local lib = rawget(_G, "LibConsoleLogger")
    if type(lib) == "table" and type(lib.For) == "function" then
        local ok, scoped = pcall(lib.For, lib, NAME)
        if ok and type(scoped) == "table" then
            pcall(scoped.Buffer, scoped, text)
        end
    end
end

---Whether a button is the game's plain one: this label, a callback, and nothing else (no keybind of its own).
local function IsPlainButton(button, label)
    if type(button) ~= "table" or getmetatable(button) ~= nil or button.text ~= label or type(button.callback) ~= "function" then
        return false
    end
    for key in pairs(button) do
        if not BUTTON_KEYS[key] then
            return false
        end
    end
    return true
end

---What the guard writes into the game's definition of one prompt, or nil and why it is left alone.
---@param dialogs table|nil ESO_Dialogs
---@param prompt table one of PROMPTS
---@return table|nil plan { info, no, text }
---@return string|nil reason
local function Plan(dialogs, prompt)
    local textId = rawget(_G, prompt.text)
    if type(textId) ~= "number" or type(SI_DIALOG_YES) ~= "number" or type(SI_DIALOG_NO) ~= "number" then
        return nil, "the game's string ids " .. prompt.text .. ", SI_DIALOG_YES, SI_DIALOG_NO are not all there"
    end
    local info = type(dialogs) == "table" and dialogs[prompt.dialog]
    if type(info) ~= "table" or getmetatable(info) ~= nil then
        return nil, "the game has no plain definition of it"
    end
    if info.mustChoose ~= true then
        return nil, "its mustChoose is not true"
    end
    local mainText, buttons = info.mainText, info.buttons
    if type(mainText) ~= "table" or getmetatable(mainText) ~= nil or mainText.text ~= textId then
        return nil, "its text is not " .. prompt.text
    end
    if type(buttons) ~= "table" or getmetatable(buttons) ~= nil then
        return nil, "it has no plain buttons table"
    end
    local count = 0
    for _ in pairs(buttons) do
        count = count + 1
    end
    if count ~= 2 then
        return nil, "it has " .. count .. " buttons, not 2"
    end
    if not IsPlainButton(buttons[1], SI_DIALOG_YES) then
        return nil, "its button 1 is not the game's plain Yes"
    end
    if not IsPlainButton(buttons[2], SI_DIALOG_NO) then
        return nil, "its button 2 is not the game's plain No"
    end
    local sentence = GetString(textId)
    if type(sentence) ~= "string" or sentence == "" then
        return nil, "the game's sentence " .. prompt.text .. " is empty"
    end
    return { info = info, no = buttons[2], text = sentence .. "\n\n" .. SENTENCE }
end

---Writes the plan: button 1 becomes the game's No, the text gains the sentence. Plain tables only, so it cannot raise.
local function Apply(plan)
    plan.info.buttons[1] = { text = plan.no.text, callback = plan.no.callback }
    plan.info.mainText.text = plan.text
end

---Guards one prompt: whether it is guarded now, and the words for the load line.
---@param prompt table one of PROMPTS
---@return boolean guarded
---@return string status
local function Guard(prompt)
    local ok, plan, reason = pcall(Plan, rawget(_G, "ESO_Dialogs"), prompt)
    if not ok then
        return false, prompt.dialog .. " not guarded: an error, the game's prompt is left as it is: " .. tostring(plan)
    elseif not plan then
        return false, prompt.dialog .. " not guarded: " .. reason .. "; the game's prompt is left as it is"
    end
    local applied, err = pcall(Apply, plan)
    if not applied then
        return false, prompt.dialog .. " not guarded: an error while writing: " .. tostring(err)
    end
    return true, prompt.dialog .. " guarded: its buttons are No (primary) and No (negative), both the game's own No"
end

local guarded = {}      -- by dialog name
local status            -- the load line: "guarded: ..." when every prompt is, "not guarded: ..." otherwise
do
    local all, parts = true, {}
    for _, prompt in ipairs(PROMPTS) do
        local ok, words = Guard(prompt)
        guarded[prompt.dialog] = ok
        all = all and ok
        parts[#parts + 1] = words
    end
    status = (all and "guarded: " or "not guarded: ") .. table.concat(parts, "; ")
end

-- The log line waits for this add-on's load event: LibConsoleLogger takes lines from its own load event on.
local function OnAddOnLoaded(_, name)
    if name == NAME then
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
        Log(status)
    end
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

---The text of a label or string id as the game shows it.
local function Shown(text)
    if type(text) == "number" then
        text = GetString(text)
    end
    return type(text) == "string" and text or "?"
end

---The look-alike: the real prompt's title, text and button labels as they stand now, under a first line saying it is a
---test. Its callbacks are this file's own and only log, so it cannot answer the game.
local function ShowTest()
    local info = ESO_Dialogs[DIALOG_NAME]
    local realButtons = type(info) == "table" and type(info.buttons) == "table" and info.buttons or {}
    local lines = { TEST_LINE }
    if not guarded[DIALOG_NAME] then
        lines[#lines + 1] = "Save Guard is off: " .. status
    end
    lines[#lines + 1] = Shown(type(info) == "table" and type(info.mainText) == "table" and info.mainText.text)
    local buttons = {}
    for index = 1, 2 do
        local label = Shown(type(realButtons[index]) == "table" and realButtons[index].text)
        buttons[index] = {
            text = label,
            callback = function()
                Log("test: button " .. index .. " (" .. label .. ") pressed; it answered nothing to the game")
            end,
        }
    end
    ZO_Dialogs_RegisterCustomDialog(TEST_DIALOG_NAME, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = SI_SAVE_ERROR_TITLE },
        mainText = { text = table.concat(lines, "\n\n") },
        mustChoose = true,
        buttons = buttons,
    })
    ZO_Dialogs_ShowPlatformDialog(TEST_DIALOG_NAME)
    if ZO_Dialogs_IsShowing(TEST_DIALOG_NAME) then
        Log("test: the look-alike is up, buttons " .. buttons[1].text .. " and " .. buttons[2].text)
    else
        Log("test: the look-alike could not show (another prompt is up, or no screen is showing)")
    end
end
SLASH_COMMANDS["/saveguard"] = ShowTest
