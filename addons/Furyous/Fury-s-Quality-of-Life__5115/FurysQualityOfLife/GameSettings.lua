-- Fury's Quality of Life - hidden game settings
-- Idea from Advanced Game Settings by @code65536 (credited in the settings, README and ESOUI
-- page). Our own code.
--
-- A few of the game's own settings that its menus don't show on PC: the frame rate limit,
-- skipping the logos at start-up, detail texture maps and the game language. They live in the
-- game's UserSettings.txt, so they are the same for every character and stay set even if this
-- addon is turned off. Nothing here changes until you change it: the settings page shows what
-- the game has now.
-- (The background frame rate limit and the energy-saving screen dim used to be hidden too; the
-- game now has them under Settings > Video > Display.)

local QOL = FurysQualityOfLife

local FRAME_CVAR = "MinFrameTime.2"   -- seconds per frame: 1 / the limit
local LANGUAGES = {
    { "en", "English" }, { "de", "German" }, { "fr", "French" }, { "es", "Spanish" },
    { "ru", "Russian" }, { "jp", "Japanese" }, { "zh", "Chinese (Simplified)" },
}

local function Bool(cvar)
    return GetCVar(cvar) == "1"
end

local function SetBool(cvar, value)
    SetCVar(cvar, value and "1" or "0")
end

function QOL.GetFrameLimit()
    local seconds = tonumber(GetCVar(FRAME_CVAR))
    if not seconds or seconds <= 0 then return 100 end
    return zo_round(1 / seconds)
end

function QOL.SetFrameLimit(fps)
    SetCVar(FRAME_CVAR, string.format("%.8f", 1 / fps))
end

local function SetLanguage(code)
    if code == GetCVar("Language.2") then return end
    local name = code
    for _, language in ipairs(LANGUAGES) do
        if language[1] == code then name = language[2] end
    end
    QOL.Theme.Confirm(QOL.title,
        "Switch the game to " .. name .. "?\n\nThe UI reloads right away. Spoken lines stay in the language you installed; " ..
        "addons that only know English may show some text oddly.",
        "Reload UI", function()
            SetCVar("Language.2", code)
            ReloadUI("ingame")
        end)
end

-- The settings page section (called from Settings.lua).
function QOL.GameSettingsOptions(options)
    local codes, names = {}, {}
    for i, language in ipairs(LANGUAGES) do codes[i], names[i] = language[1], language[2] end
    local list = {
        { type = "header", name = "Hidden game settings" },
        { type = "description",
          text = "Game settings the menus don't show. They are the game's own, saved in its UserSettings.txt for every character, " ..
                 "and they stay as you set them even if you turn this addon off. What you see here is what the game has now; nothing changes until you change it. " ..
                 "The background frame rate limit and the screen dim are in the game's own menu now: Settings > Video > Display." },
        { type = "slider", name = "Frame rate limit",
          tooltip = "The most frames per second the game draws. The game's own limit is 100. A higher limit needs a monitor that shows more than 100 Hz to make a difference. " ..
                    "Takes full effect after you log out to the character select screen.",
          min = 30, max = 240, step = 5,
          getFunc = QOL.GetFrameLimit,
          setFunc = QOL.SetFrameLimit },
        { type = "checkbox", name = "Skip the logos at start-up",
          tooltip = "Skips the company logos and intro videos when the game starts.",
          getFunc = function() return Bool("SkipPregameVideos") end,
          setFunc = function(value) SetBool("SkipPregameVideos", value) end },
        { type = "checkbox", name = "Detail texture maps",
          tooltip = "The fine surface detail on close-up textures. Off can help on slow computers. May only take effect after the game restarts.",
          getFunc = function() return Bool("DETAIL_MAPS") end,
          setFunc = function(value) SetBool("DETAIL_MAPS", value) end },
        { type = "dropdown", name = "Game language",
          tooltip = "The language of the game's text. Asks first, then reloads the UI. Spoken lines stay in the language you installed.",
          choices = names, choicesValues = codes,
          getFunc = function() return GetCVar("Language.2") end,
          setFunc = SetLanguage },
    }
    for _, option in ipairs(list) do options[#options + 1] = option end
end
