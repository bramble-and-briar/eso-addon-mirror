--[[
    RuESO - additional features for the official Russian localization of ESO.

    Root namespace. This file is loaded first, before all modules and data, so
    it also stores the original (unhooked) API functions: modules override some
    global functions, while the database dump and compatibility code need the
    original values.
]]

RuESO = RuESO or {}
local RuESO = RuESO

RuESO.name = "RuESO"
RuESO.version = "50.1"
RuESO.author = "TERAB1T"
RuESO.website = "https://rueso.ru/rueso"

-- Names database format version. Bump it when the RuESO.sv.Data structure or
-- the dump algorithm changes; a mismatch requires rebuilding the database.
RuESO.DB_SCHEMA = 2

-- Name display modes.
RuESO.MODE = {
    RU = "ru",      -- Russian only
    RUEN = "ruen",  -- Russian (English)
    ENRU = "enru",  -- English (Russian)
    EN = "en",      -- English only
}

-- Languages available for switching with the flags.
RuESO.LANGUAGES = { "en", "ru", "de", "fr", "es" }

-- Original game API functions captured before hooks are installed.
-- Use them wherever the raw, unmodified value is required.
RuESO.Raw = {
    GetPOIInfo = GetPOIInfo,
    GetMapName = GetMapName,
    GetMapInfoByIndex = GetMapInfoByIndex,
    GetFastTravelNodeInfo = GetFastTravelNodeInfo,
    GetKeepName = GetKeepName,
    GetAbilityName = GetAbilityName,
}

-- Static data from data/*.lua (filled in by core/Static.lua).
RuESO.Static = {}

---------------------------------------------------------------------------
-- Chat
---------------------------------------------------------------------------

-- Chat message for the player.
function RuESO.Print(message, ...)
    d("|c3a92ff[RuESO]|r " .. string.format(message, ...))
end

---------------------------------------------------------------------------
-- Client language
---------------------------------------------------------------------------

function RuESO.IsRussianClient()
    return GetCVar("language.2") == "ru"
end

-- Switches the client language (triggers a UI reload).
-- Returns false if the client already uses this language, or false and true
-- if the client rejected the change (console: the value stays the same and
-- the UI is not reloaded).
function RuESO.SetClientLanguage(lang)
    if GetCVar("language.2") == lang then
        return false
    end
    SetCVar("language.2", lang)
    if IsConsoleUI() and GetCVar("language.2") ~= lang then
        return false, true
    end
    return true
end
