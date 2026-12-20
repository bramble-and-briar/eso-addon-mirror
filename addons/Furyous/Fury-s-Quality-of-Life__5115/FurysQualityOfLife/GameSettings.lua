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
    { "en", GetString(FURYSQUALITYOFLIFE_ENGLISH) }, { "de", GetString(FURYSQUALITYOFLIFE_GERMAN) }, { "fr", GetString(FURYSQUALITYOFLIFE_FRENCH) }, { "es", GetString(FURYSQUALITYOFLIFE_SPANISH) },
    { "ru", GetString(FURYSQUALITYOFLIFE_RUSSIAN) }, { "jp", GetString(FURYSQUALITYOFLIFE_JAPANESE) }, { "zh", GetString(FURYSQUALITYOFLIFE_CHINESE_SIMPLIFIED) },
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
        GetString(FURYSQUALITYOFLIFE_SWITCH_THE_GAME_TO) .. name .. GetString(FURYSQUALITYOFLIFE_THE_UI_RELOADS_RIGHT_AWAY_SPOKEN) ..
        GetString(FURYSQUALITYOFLIFE_ADDONS_THAT_ONLY_KNOW_ENGLISH_MAY),
        GetString(FURYSQUALITYOFLIFE_RELOAD_UI), function()
            SetCVar("Language.2", code)
            ReloadUI("ingame")
        end)
end

-- The settings page section (called from Settings.lua).
function QOL.GameSettingsOptions(options)
    local codes, names = {}, {}
    for i, language in ipairs(LANGUAGES) do codes[i], names[i] = language[1], language[2] end
    local list = {
        { type = "header", name = GetString(FURYSQUALITYOFLIFE_HIDDEN_GAME_SETTINGS) },
        { type = "description",
          text = GetString(FURYSQUALITYOFLIFE_GAME_SETTINGS_THE_MENUS_DON_T) ..
                 GetString(FURYSQUALITYOFLIFE_AND_THEY_STAY_AS_YOU_SET) ..
                 GetString(FURYSQUALITYOFLIFE_THE_BACKGROUND_FRAME_RATE_LIMIT_AND) },
        { type = "slider", name = GetString(FURYSQUALITYOFLIFE_FRAME_RATE_LIMIT),
          tooltip = GetString(FURYSQUALITYOFLIFE_THE_MOST_FRAMES_PER_SECOND_THE) ..
                    GetString(FURYSQUALITYOFLIFE_TAKES_FULL_EFFECT_AFTER_YOU_LOG),
          min = 30, max = 240, step = 5,
          getFunc = QOL.GetFrameLimit,
          setFunc = QOL.SetFrameLimit },
        { type = "checkbox", name = GetString(FURYSQUALITYOFLIFE_SKIP_THE_LOGOS_AT_START_UP),
          tooltip = GetString(FURYSQUALITYOFLIFE_SKIPS_THE_COMPANY_LOGOS_AND_INTRO),
          getFunc = function() return Bool("SkipPregameVideos") end,
          setFunc = function(value) SetBool("SkipPregameVideos", value) end },
        { type = "checkbox", name = GetString(FURYSQUALITYOFLIFE_DETAIL_TEXTURE_MAPS),
          tooltip = GetString(FURYSQUALITYOFLIFE_THE_FINE_SURFACE_DETAIL_ON_CLOSE),
          getFunc = function() return Bool("DETAIL_MAPS") end,
          setFunc = function(value) SetBool("DETAIL_MAPS", value) end },
        { type = "dropdown", name = GetString(FURYSQUALITYOFLIFE_GAME_LANGUAGE),
          tooltip = GetString(FURYSQUALITYOFLIFE_THE_LANGUAGE_OF_THE_GAME_S),
          choices = names, choicesValues = codes,
          getFunc = function() return GetCVar("Language.2") end,
          setFunc = SetLanguage },
    }
    for _, option in ipairs(list) do options[#options + 1] = option end
end
