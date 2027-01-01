local lib = LibTimsUtilities

local function IsText(value)
    return type(value) == "string" and value ~= "" or type(value) == "number"
end

-- Registers a confirmation window with the game. The addon opens it with the game's own
-- ZO_Dialogs_ShowDialog(name, data) or ZO_Dialogs_ShowPlatformDialog(name, data).
-- Every text is a string or one of the game's string IDs.
--   title        the title
--   text         the text, or a function(data) that returns it when the window opens
--   confirmText  the name of the button that does it
--   onConfirm    function(data) for that button
--   declineText  optional: the name of the other button, "Cancel" without it
--   onDecline    optional: function(data) for the other button. It doesn't run when the window closes in another way.
function lib.RegisterConfirmation(name, options)
    assert(type(name) == "string" and name ~= "", "A confirmation window requires a name")
    assert(type(options) == "table", "A confirmation window requires options")
    local text, onConfirm, onDecline = options.text, options.onConfirm, options.onDecline
    assert(IsText(options.title), "A confirmation window requires a title")
    assert(IsText(text) or type(text) == "function", "A confirmation window requires a text")
    assert(IsText(options.confirmText), "A confirmation window requires a name for its button")
    assert(type(onConfirm) == "function", "A confirmation window requires an action")
    assert(options.declineText == nil or IsText(options.declineText), "The decline button's name must be a text or nil")
    assert(onDecline == nil or type(onDecline) == "function", "The decline action must be a function or nil")

    ZO_Dialogs_RegisterCustomDialog(name, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = options.title },
        mainText = { text = type(text) == "function" and function(dialog) return text(dialog.data) end or text },
        buttons = {
            { text = options.confirmText, callback = function(dialog) onConfirm(dialog.data) end },
            {
                text = options.declineText or SI_DIALOG_CANCEL,
                callback = onDecline and function(dialog) onDecline(dialog.data) end,
            },
        },
    })
end
