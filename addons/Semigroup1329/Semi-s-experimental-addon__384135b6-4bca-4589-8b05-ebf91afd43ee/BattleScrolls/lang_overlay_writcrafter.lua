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
-- The manifest lists the add-on as an optional dependency, so when it is
-- installed it has loaded and initialised before this file runs.

---@class LangOverlayWritCrafter
---@field hirelingMailSubjects table<string, boolean>|nil
---@field langStationNames (fun(): table<string, integer>)|nil
---@field initializeReticleChanges fun()|nil
---@field writNames table<string|integer, string>|nil
---@field writCompleteStrings (fun(): table<string, string>)|nil
---@field InitializeQuestHandling fun()|nil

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
-- for the word every writ title has, and one word per craft.
local names = BattleScrolls.langOverlayWritNames
if names and writCrafter.writNames then
    for key, text in pairs(names) do
        writCrafter.writNames[key] = text
    end
end

-- writCompleteStrings() is called where the deliver word is needed, so a
-- replacement reaches those places (and the reticle wrapper made below). The
-- dialogue handler keeps the table it got at start-up in a local, out of reach:
-- InitializeQuestHandling() fetches it again. Its other steps repeat harmlessly
-- (an event registration that is refused as a duplicate, and wrappers around
-- AcceptOfferedQuest and two announcement handlers that pass through twice).
local strings = BattleScrolls.langOverlayWritStrings
local nativeCompleteStrings = writCrafter.writCompleteStrings
if strings and next(strings) and nativeCompleteStrings then
    local translated = nativeCompleteStrings()
    for key, text in pairs(strings) do
        translated[key] = text
    end
    writCrafter.writCompleteStrings = function() return translated end
    if writCrafter.InitializeQuestHandling then
        writCrafter.InitializeQuestHandling()
    end
end

-- initializeReticleChanges() reads the station names once and keeps them in the
-- wrapper it puts around the reticle's SetText, out of reach. A second run with
-- the translated names adds a wrapper that knows them; the first one then
-- matches nothing and passes the text through.
local nativeStationNames = writCrafter.langStationNames
if nativeStationNames and writCrafter.initializeReticleChanges then
    local stations = {}
    for english, craftingType in pairs(nativeStationNames()) do
        local translated = texts[english]
        if translated then
            stations[translated] = craftingType
        end
    end
    if next(stations) then
        writCrafter.langStationNames = function() return stations end
        writCrafter.initializeReticleChanges()
        writCrafter.langStationNames = nativeStationNames
    end
end
