-- Settings > Addons > Souls Dialog. Needs LibAddonMenu; without it the defaults are used.

local SD = SoulsDialog

local function Option(kind, key, name, tooltip, disabled)
    return { type = kind, name = name, tooltip = tooltip, default = SD.DEFAULTS[key], disabled = disabled,
        getFunc = function() return SD.settings[key] end,
        setFunc = function(value)
            SD.settings[key] = value
            SD.ApplySettings()
        end }
end

local function Checkbox(key, name, tooltip, disabled)
    return Option("checkbox", key, name, tooltip, disabled)
end

local function Slider(key, name, tooltip, min, max, disabled)
    local option = Option("slider", key, name, tooltip, disabled)
    option.min, option.max, option.step = min, max, 1
    return option
end

local function Header(name)
    return { type = "header", name = name }
end

local function HasNoPrompt() return not SD.settings.prompt end
local function HasNoVoice() return not SD.settings.followVoice end

function SD.CreateSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local panel = LAM:RegisterAddonPanel("SoulsDialogOptions", {
        type = "panel", name = "Souls Dialog", author = "Souls Dialog", version = "1.6.1", registerForDefaults = true, registerForRefresh = true })
    local function Refresh() CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function() SD.Look.MovePrompt() end)

    local font = Option("dropdown", "font", "Font", "Garamond is close to the one in Dark Souls 3. It is used in English, German, French and Spanish.")
    font.choices, font.choicesValues = { "Garamond", "The game's own" }, { "garamond", "game" }

    LAM:RegisterOptionControls("SoulsDialogOptions", {
        { type = "description", text = "Changes show the next time you talk to someone." },
        Slider("scale", "Size of everything", "In percent.", 50, 130),
        Slider("fade", "Black fade", "The screen darkens toward the bottom while you talk, as in Dark Souls 3. With the subtitles hidden while choosing, it also leaves once a merchant has finished talking. 0 turns it off.", 0, 100),
        font,
        Header("Camera"),
        Checkbox("freeCamera", "Look around and walk while talking", "The mouse turns the camera and you can walk. Your cursor key (. by default) brings the cursor back when you need it. Turn this off for the normal cursor."),
        Checkbox("keepCamera", "No zoom on the NPC", "The camera stays behind you."),
        Checkbox("hideGlow", "No glow on the NPC", "Hides the outline around your target while you talk. Your glow settings come back afterwards."),
        Header("Subtitles"),
        Checkbox("followVoice", "Follow the voice", "Lines go on by themselves, in step with the voice. The key skips ahead. Turned off, every line waits for the key."),
        Slider("readingSpeed", "Reading speed", "For texts without a voice, in letters per second. Higher is faster.", 6, 40, HasNoVoice),
        Checkbox("hideSubtitles", "Hide the subtitles while choosing", "The last line goes away when the choices come up. A merchant's greeting stays until it has been said."),
        Checkbox("band", "Dark strip behind the text", "Keeps the text readable on snow and in daylight."),
        Slider("subtitleSize", "Text size", nil, 20, 60),
        Slider("height", "Height on the screen", "Space below the subtitles and the choices, in percent of the screen.", 3, 30),
        Header("Choices"),
        Slider("choiceSize", "Text size", nil, 18, 44),
        Checkbox("autoClose", "Close when only a goodbye is left", "The talk ends by itself after the last line if there is nothing else to say. If lines wait for the key, the key ends it."),
        Checkbox("walkKeys", "Select with the forward and back keys", "While the choices are up, your forward and back keys move the selection, like the mouse wheel, instead of walking."),
        Checkbox("instantShops", "Merchants show their menu at once", "Also bankers, stablemasters and assistants. Turned off, they finish their greeting first."),
        Checkbox("greetOnce", "Merchants greet you only once", "The game plays the greeting again when a store or bank opens. The dialogue volume is off until that is over, then back at your own setting."),
        Header("Interact prompt"),
        Checkbox("prompt", "Dark Souls prompt", "The strip with the key when you look at someone or something you can use. Turned off, the game's own text next to the crosshair comes back."),
        Checkbox("promptName", "Show the name above it", "Whom you are looking at, or where a door leads.", HasNoPrompt),
        { type = "button", name = "Move it", tooltip = "Shows the strip so you can drag it with the mouse. Click again, or leave this page, when you are done.", disabled = HasNoPrompt,
            func = function() SD.Look.MovePrompt(Refresh) end },
        Slider("promptX", "Left or right", "In percent of the screen. 0 is the middle.", -50, 50, HasNoPrompt),
        Slider("promptHeight", "Height on the screen", "Space below the prompt, in percent of the screen.", 0, 95, HasNoPrompt),
    })
    SLASH_COMMANDS["/soulsdialog"] = function() LAM:OpenToPanel(panel) end
end
