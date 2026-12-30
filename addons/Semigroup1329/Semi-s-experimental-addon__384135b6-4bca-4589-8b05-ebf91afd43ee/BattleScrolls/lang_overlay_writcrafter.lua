if not BattleScrollsEnvironment.enabled then return end

-- Dolgubon's Lazy Writ Crafter recognises hireling mail by its subject, a
-- crafting station by the name under the reticle, a writ by words in its name
-- and in the writ board's options, the hand-in by the words of its option and
-- the deliver step by a word of its condition, comparing all of them with text
-- it carries for the official languages. Under an unofficial language it loads
-- its English file ($(officialLanguage)), so in the overlay language its mail
-- looting, reticle colouring, automatic accepting and handing in find nothing.
-- This file gives it the overlay's wording of the same texts.
--
-- The manifest lists the add-on as an optional dependency, so its files have
-- run when this file runs. Its start-up has not: the client delivers every
-- add-on's EVENT_ADD_ON_LOADED after the files of all add-ons have run
-- (docs/addon-memory-research.md, the fresh-load sequence). Until then the
-- add-on has no saved settings, and calling one of its start-up steps from here
-- fails: InitializeQuestHandling() writes to them. So this file calls nothing.
-- It changes what the start-up will read: the subject table, and the functions
-- the start-up takes its texts from.

---@class LangOverlayWritCrafter
---@field hirelingMailSubjects table<string, boolean>|nil
---@field writNames table<string|integer, string>|nil
---@field InitializeQuestHandling fun(...: any)|nil
---@field writCompleteStrings (fun(): table<string, string>)|nil
---@field langStationNames (fun(): table<string, integer>)|nil

-- Set by lang_overlay_<language>.lua, which exists for the overlay language only.
local texts = BattleScrolls.langOverlayTexts
local writCrafter = rawget(_G, 'WritCreater') ---@type LangOverlayWritCrafter|nil
if not texts or not writCrafter then return end

-- Its mail handler keeps a reference to this table, so new keys reach it.
local subjects = writCrafter.hirelingMailSubjects
if subjects then
    local translated = {}
    for english in pairs(subjects) do
        translated[#translated + 1] = texts[english]
    end
    for _, subject in ipairs(translated) do
        subjects[subject] = true
    end
end

-- writNames is the table its quest search and its dialogue handler read: "G"
-- for the word every writ title has, and one word per craft. The start-up makes
-- it from langWritNames(), whose words also label the add-on's settings, so the
-- translated words go into the table only. The first moment it exists is the
-- start-up's own call of InitializeQuestHandling().
local names = BattleScrolls.langOverlayWritNames
local nativeQuestHandling = writCrafter.InitializeQuestHandling
if names and next(names) and nativeQuestHandling then
    writCrafter.InitializeQuestHandling = function(...)
        local writNames = writCrafter.writNames
        if writNames then
            for key, text in pairs(names) do
                writNames[key] = text
            end
        end
        return nativeQuestHandling(...)
    end
end

-- writCompleteStrings() is called wherever a hand-in or deliver wording is
-- needed; the dialogue handler keeps the table it gets at start-up.
local strings = BattleScrolls.langOverlayWritStrings
local nativeCompleteStrings = writCrafter.writCompleteStrings
if strings and next(strings) and nativeCompleteStrings then
    writCrafter.writCompleteStrings = function()
        local translated = nativeCompleteStrings()
        for key, text in pairs(strings) do
            translated[key] = text
        end
        return translated
    end
end

-- initializeReticleChanges() reads the station names once, at start-up, and
-- keeps them in the wrapper it puts around the reticle's SetText. The English
-- names stay beside the translated ones: they match nothing in this language.
local nativeStationNames = writCrafter.langStationNames
if nativeStationNames then
    writCrafter.langStationNames = function()
        local stations = nativeStationNames()
        local translated = {} ---@type table<string, integer>
        for english, craftingType in pairs(stations) do
            local name = texts[english]
            if name then
                translated[name] = craftingType
            end
        end
        for name, craftingType in pairs(translated) do
            stations[name] = craftingType
        end
        return stations
    end
end
