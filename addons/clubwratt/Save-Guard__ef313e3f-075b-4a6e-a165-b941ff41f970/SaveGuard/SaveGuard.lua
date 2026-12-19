-- Save Guard: the game's two save-overwrite prompts are answered "No" by Save Guard itself, before they are drawn.
--
-- The prompts are the game's dialogs ESO_Dialogs.CORRUPT_SAVE and ESO_Dialogs.ALLOW_OVERWRITE
-- (common/zo_saveloaddialog/zo_saveloaddialog.lua), both shown by the game's one handler of EVENT_SLD_SAVE_LOAD_ERROR.
-- "Yes" wipes every add-on's saved data; "No" keeps it, and nothing more is saved until the game is closed.
--
-- The answer: Save Guard hears EVENT_SLD_SAVE_LOAD_ERROR too. Handlers run in the order they were registered, so the
-- game's, registered as its own files load, has shown the prompt by then; Save Guard calls the game's own No callback
-- (kept as this file runs) and releases the prompt as a button press does (ZO_Dialogs_ReleaseDialog, released from a
-- button), all in that one dispatch, so no frame draws it. Should the prompt not be up yet, the same is done at the
-- next frame. Where the prompt does not show at all (no profile, no scene), it is left as the game leaves it.
--
-- The backstop: each definition's two buttons are both the game's No (its label; a callback that runs the game's own
-- No callback, then tells the player), so a prompt shown by any other path still cannot be answered "Yes". One
-- sentence is added under the game's text saying so. A definition not shaped as expected is left as it is, the other
-- prompt is guarded all the same, and the load line says why; such a prompt is not answered for the player either, and
-- the banner says to press No.
--
-- Telling the player: once answered, saving is off until the game is closed, so nothing written now outlives the
-- session, a log included. So the word is on the screen: a small panel at the top right of every screen (no scene
-- hides it), "SAVING IS DISABLED", why and when, that closing the game fully turns saving back on, and that the data was
-- kept. It stays until the game closes (a UI reload clears it). A chat line goes with it.
--
-- Nothing is hooked, nothing runs each frame, nothing is saved or logged; the way back to the game's own prompt is to
-- disable the add-on.

local NAME = "SaveGuard"
---The prompts guarded, each by its dialog name, the string id of the game's text and the game's error type's name.
local PROMPTS = {
    { dialog = "CORRUPT_SAVE", text = "SI_CORRUPT_SAVE", error = "SLD_ERROR_FILE_CORRUPT" },
    { dialog = "ALLOW_OVERWRITE", text = "SI_ALLOW_OVERWRITE", error = "SLD_ERROR_ALLOW_OVERWRITE" },
}
local SENTENCE = "Save Guard has taken \"Yes\" off, since \"Yes\" wipes all add-on saved data for good; no backup is restored. \"No\" keeps it, and nothing more is saved until you close the game fully, not just log out, and start it again."
local BUTTON_KEYS = { text = true, callback = true }
local TITLE = "SAVING IS DISABLED"
---Why the game stopped saving, by prompt, as the panel words it.
local REASON = {
    CORRUPT_SAVE = "corrupt save data",
    ALLOW_OVERWRITE = "other save data on this device",
}
local CLOSE = "Close the game fully to turn saving back on. Your saved data was kept: Save Guard answered \"No\"."
local UNGUARDED_TITLE = "SAVE GUARD: PRESS \"NO\""
local UNGUARDED = "The game asks to overwrite your saved data and Save Guard could not answer it. Press \"No\" (Circle / B): \"Yes\" wipes all add-on saved data. Then close the game fully."
local PANEL_WIDTH, PANEL_PAD = 560, 16

---One line in the chat, where the game's chat is up; never an error.
local function Chat(text)
    if type(CHAT_ROUTER) == "table" and type(CHAT_ROUTER.AddSystemMessage) == "function" then
        pcall(CHAT_ROUTER.AddSystemMessage, CHAT_ROUTER, "[Save Guard] " .. text)
    end
end

local panel             -- { window, title, body } once made
local caught = 0        -- prompts answered this session

---The panel: a dark red box with a gold edge at the top right of the screen, over every scene, made at its first use.
local function Panel()
    if panel then
        return panel
    end
    local inner = PANEL_WIDTH - 2 * PANEL_PAD
    local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Banner")
    window:SetMouseEnabled(false)
    window:SetDrawLayer(DL_OVERLAY)
    window:SetDrawTier(DT_HIGH)
    window:SetDimensions(PANEL_WIDTH, 10)
    window:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -40, 90)
    local title = WINDOW_MANAGER:CreateControl(NAME .. "BannerTitle", window, CT_LABEL)
    title:SetFont("ZoFontGamepadBold27")
    title:SetColor(1, 0.85, 0.2, 1)
    title:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    title:SetWidth(inner)
    title:SetAnchor(TOPLEFT, window, TOPLEFT, PANEL_PAD, 12)
    local body = WINDOW_MANAGER:CreateControl(NAME .. "BannerBody", window, CT_LABEL)
    body:SetFont("ZoFontGamepad22")
    body:SetColor(1, 1, 1, 1)
    body:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    body:SetWidth(inner)
    body:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 6)
    local back = WINDOW_MANAGER:CreateControl(NAME .. "BannerBack", window, CT_BACKDROP)
    back:SetCenterColor(0.45, 0, 0, 0.9)
    back:SetEdgeColor(1, 0.85, 0.2, 1)
    back:SetEdgeTexture("", 8, 1, 2)
    back:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    back:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, PANEL_PAD, 14)
    back:SetDrawLevel(0)
    title:SetDrawLevel(1)
    body:SetDrawLevel(1)
    window:SetHidden(true)
    panel = { window = window, title = title, body = body }
    return panel
end

---Puts up the panel with these words, until the game closes.
local function Show(titleText, bodyText)
    local made = Panel()
    made.title:SetText(titleText)
    made.body:SetText(bodyText)
    made.window:SetHidden(false)
    PlaySound(SOUNDS.GENERAL_ALERT_ERROR)
end

---The time of day as the game words it, or nothing.
local function Now()
    local ok, text = pcall(GetTimeString)
    return ok and type(text) == "string" and text ~= "" and (" at " .. text) or ""
end

---The panel's first sentence: that saving is disabled, why, and when.
local function Words(dialog, when)
    return "Saving is disabled because of " .. (REASON[dialog] or REASON.CORRUPT_SAVE) .. when .. "."
end

---A guarded prompt was answered No, by Save Guard itself or by one of its buttons.
local function Caught(dialog)
    caught = caught + 1
    local when = Now()
    local times = caught > 1 and (" (" .. caught .. " times this game)") or ""
    Show(TITLE, Words(dialog, when) .. " " .. CLOSE)
    Chat("saving is disabled because of " .. (REASON[dialog] or REASON.CORRUPT_SAVE) .. when .. times .. "; Save Guard answered No. Close the game fully to turn saving back on.")
end

---The game showed a prompt Save Guard could not guard: the panel at once, saying to press No.
local function Unguarded(dialog)
    Show(UNGUARDED_TITLE, UNGUARDED)
    Chat("the game's save prompt is up and Save Guard could not answer it: press No.")
end

---A guarded button: the game's own No, then the word to the player. The word cannot stop the answer: it runs after it,
---and an error in it is swallowed.
local function Answer(dialog, no)
    return function(...)
        no(...)
        pcall(Caught, dialog)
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
    return { info = info, no = buttons[2], text = sentence .. "\n\n" .. SENTENCE, dialog = prompt.dialog }
end

---Writes the plan: both buttons become the game's No, each telling the player once it has answered; the text gains the
---sentence. Plain tables only, so it cannot raise.
local function Apply(plan)
    local no = plan.no.callback
    plan.info.buttons[1] = { text = plan.no.text, callback = Answer(plan.dialog, no) }
    plan.info.buttons[2] = { text = plan.no.text, callback = Answer(plan.dialog, no) }
    plan.info.mainText.text = plan.text
end

---Guards one prompt: whether it is guarded now, why not where it is not, and the game's own No callback.
---@param prompt table one of PROMPTS
---@return boolean guarded
---@return string words why, where it is not guarded
---@return function|nil no
local function Guard(prompt)
    local ok, plan, reason = pcall(Plan, rawget(_G, "ESO_Dialogs"), prompt)
    if not ok then
        return false, prompt.dialog .. " not guarded: an error, the game's prompt is left as it is: " .. tostring(plan)
    elseif not plan then
        return false, prompt.dialog .. " not guarded: " .. reason .. "; the game's prompt is left as it is"
    end
    local no = plan.no.callback
    local applied, err = pcall(Apply, plan)
    if not applied then
        return false, prompt.dialog .. " not guarded: an error while writing: " .. tostring(err)
    end
    return true, prompt.dialog .. " guarded: answered No as it shows; its buttons are No and No, both the game's own No", no
end

local guarded = {}      -- by dialog name: the game's own No callback, where the prompt is guarded
local dialogByError = {}  -- the game's error type -> the prompt's dialog name
local answered = {}     -- by dialog name: the game's No has been called for the prompt's latest showing
do
    for _, prompt in ipairs(PROMPTS) do
        local ok, _, no = Guard(prompt)
        guarded[prompt.dialog] = ok and no or nil
        local errorType = rawget(_G, prompt.error)
        if type(errorType) == "number" then
            dialogByError[errorType] = prompt.dialog
        end
    end
end

---Answers a guarded prompt that is up: the game's own No, then released as a button press releases it.
---@return boolean answered
local function AnswerShown(dialog)
    if not ZO_Dialogs_IsShowing(dialog) then
        return false
    end
    if not answered[dialog] then
        answered[dialog] = true
        guarded[dialog]()
        pcall(Caught, dialog)
    end
    ZO_Dialogs_ReleaseDialog(dialog, true)
    return true
end

-- Heard after the game's own handler: a guarded prompt is answered No and closed before it is drawn; one Save Guard
-- could not guard is left up, and the panel says to press No.
local function OnSaveLoadError(_, errorType)
    local dialog = dialogByError[errorType]
    if not dialog then
        return
    end
    if not guarded[dialog] then
        pcall(Unguarded, dialog)
        return
    end
    answered[dialog] = false
    local ok, closed = pcall(AnswerShown, dialog)
    if not (ok and closed) then
        zo_callLater(function()
            pcall(AnswerShown, dialog)
        end, 0)
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SLD_SAVE_LOAD_ERROR, OnSaveLoadError)
