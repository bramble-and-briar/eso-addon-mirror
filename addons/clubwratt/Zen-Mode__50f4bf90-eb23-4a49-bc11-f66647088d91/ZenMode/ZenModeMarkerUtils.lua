-- ZenModeMarkerUtils.lua: Pure rules for the quest markers that float in the world while the UI is hidden.
--
-- The engine floats a marker over the target of every quest pin the game adds: one set per accepted quest, of
-- the pin types of its tracking level (ingame/map/cmaphandlers.lua:195-206): ASSISTED for the quest being
-- followed, TRACKED for the quest tracked while it is not the one assisted, plain QUEST for every other accepted
-- quest. What a pin type's marker looks like is what SetFloatingMarkerInfo set for that pin type; the game sets
-- them all at every EVENT_PLAYER_ACTIVATED (ingame/floatingmarkers/floatingmarkers.lua:1-43). GAME below is that
-- list, call for call, and the test holds it to the game's file. A marker's second texture is the one at doors
-- and passages that lead to the target; a quest giver's has none ("", the game's own way to say so).
--
-- So a kind of marker is switched off by giving its pin types empty textures, and back on by giving them the
-- game's again. All of them also go through one alpha (SetFloatingMarkerGlobalAlpha), which the game sets with
-- the HUD (ingame/scenes/hudscene.lua:34) and this add-on leaves to it.

local ZenModeMarkerUtils = {}

local ART = "EsoUI/Art/FloatingMarkers/"

-- The size the game gives every marker (floatingmarkers.lua:2-40).
ZenModeMarkerUtils.SIZE = 32

-- Whose marker it is: the quest followed, another accepted quest, or a quest on offer. A row of the settings
-- page per role.
local ROLE_SETTING = {
    active = "showActiveQuestMarkers",
    other = "showOtherQuestMarkers",
    giver = "showQuestGiverMarkers",
}
-- What sort of quest: a row of the settings page for each sort the pin types tell apart, the plain one aside.
local QUEST_SETTING = {
    repeatable = "showRepeatableQuestMarkers",
    zoneStory = "showZoneStoryMarkers",
}
local DOOR_SETTING = "showDoorMarkers"

---The settings that decide the markers while the UI is hidden.
ZenModeMarkerUtils.SETTINGS = {
    ROLE_SETTING.active, ROLE_SETTING.other, ROLE_SETTING.giver,
    QUEST_SETTING.repeatable, QUEST_SETTING.zoneStory, DOOR_SETTING,
}

---@param pinType integer
---@param role string
---@param quest string
---@param primary string
---@param secondary string
---@param pulses boolean|nil
---@return ZenModeMarker
local function Marker(pinType, role, quest, primary, secondary, pulses)
    return { pinType = pinType, role = role, quest = quest, primary = primary, secondary = secondary, pulses = pulses }
end

---@type ZenModeMarker[] The game's markers, as floatingmarkers.lua sets them, line for line.
ZenModeMarkerUtils.GAME = {
    -- :2-10, the quest followed
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_CONDITION, "active", "plain", ART .. "quest_icon_assisted.dds", ART .. "quest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_OPTIONAL_CONDITION, "active", "plain", ART .. "quest_icon_assisted.dds", ART .. "quest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_ENDING, "active", "plain", ART .. "quest_icon_assisted.dds", ART .. "quest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_CONDITION, "active", "repeatable", ART .. "repeatableQuest_icon_assisted.dds", ART .. "repeatableQuest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_OPTIONAL_CONDITION, "active", "repeatable", ART .. "repeatableQuest_icon_assisted.dds", ART .. "repeatableQuest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_ENDING, "active", "repeatable", ART .. "repeatableQuest_icon_assisted.dds", ART .. "repeatableQuest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_CONDITION, "active", "zoneStory", ART .. "zoneStoryQuest_icon_assisted.dds", ART .. "zoneStoryQuest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_OPTIONAL_CONDITION, "active", "zoneStory", ART .. "zoneStoryQuest_icon_assisted.dds", ART .. "zoneStoryQuest_icon_door_assisted.dds"),
    Marker(MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_ENDING, "active", "zoneStory", ART .. "zoneStoryQuest_icon_assisted.dds", ART .. "zoneStoryQuest_icon_door_assisted.dds"),
    -- :12-20, the quest tracked while it is not the one assisted, as when a zone story has the assist
    -- (zonestories_manager.lua:58-75); the tracker tracks one quest (questtracker.lua:288)
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_CONDITION, "active", "plain", ART .. "quest_icon.dds", ART .. "quest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_OPTIONAL_CONDITION, "active", "plain", ART .. "quest_icon.dds", ART .. "quest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_ENDING, "active", "plain", ART .. "quest_icon.dds", ART .. "quest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_CONDITION, "active", "repeatable", ART .. "repeatableQuest_icon.dds", ART .. "repeatableQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_OPTIONAL_CONDITION, "active", "repeatable", ART .. "repeatableQuest_icon.dds", ART .. "repeatableQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_ENDING, "active", "repeatable", ART .. "repeatableQuest_icon.dds", ART .. "repeatableQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_CONDITION, "active", "zoneStory", ART .. "zoneStoryQuest_icon.dds", ART .. "zoneStoryQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_OPTIONAL_CONDITION, "active", "zoneStory", ART .. "zoneStoryQuest_icon.dds", ART .. "zoneStoryQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_ENDING, "active", "zoneStory", ART .. "zoneStoryQuest_icon.dds", ART .. "zoneStoryQuest_icon_door.dds"),
    -- :22-30, every other accepted quest
    Marker(MAP_PIN_TYPE_QUEST_CONDITION, "other", "plain", ART .. "quest_icon.dds", ART .. "quest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_OPTIONAL_CONDITION, "other", "plain", ART .. "quest_icon.dds", ART .. "quest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_ENDING, "other", "plain", ART .. "quest_icon.dds", ART .. "quest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_REPEATABLE_CONDITION, "other", "repeatable", ART .. "repeatableQuest_icon.dds", ART .. "repeatableQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_REPEATABLE_OPTIONAL_CONDITION, "other", "repeatable", ART .. "repeatableQuest_icon.dds", ART .. "repeatableQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_REPEATABLE_ENDING, "other", "repeatable", ART .. "repeatableQuest_icon.dds", ART .. "repeatableQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_ZONE_STORY_CONDITION, "other", "zoneStory", ART .. "zoneStoryQuest_icon.dds", ART .. "zoneStoryQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_ZONE_STORY_OPTIONAL_CONDITION, "other", "zoneStory", ART .. "zoneStoryQuest_icon.dds", ART .. "zoneStoryQuest_icon_door.dds"),
    Marker(MAP_PIN_TYPE_QUEST_ZONE_STORY_ENDING, "other", "zoneStory", ART .. "zoneStoryQuest_icon.dds", ART .. "zoneStoryQuest_icon_door.dds"),
    -- :32, the next quest of the zone story followed. Its call names PULSES five lines before the local of that
    -- name (:37), so the game passes nil there: it does not pulse.
    Marker(MAP_PIN_TYPE_TRACKED_QUEST_OFFER_ZONE_STORY, "giver", "zoneStory", ART .. "zoneStoryQuest_available_icon.dds", ART .. "zoneStoryQuest_available_icon_door.dds", nil),
    -- :38-40, quest givers
    Marker(MAP_PIN_TYPE_QUEST_OFFER, "giver", "plain", ART .. "quest_available_icon.dds", "", true),
    Marker(MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE, "giver", "repeatable", ART .. "repeatableQuest_available_icon.dds", "", true),
    Marker(MAP_PIN_TYPE_QUEST_OFFER_ZONE_STORY, "giver", "zoneStory", ART .. "zoneStoryQuest_available_icon.dds", "", true),
    -- The game's :34-35 (the Timely Escape NPC, a Dark Brotherhood target) are no quest's: left as they are.
}

---The textures a marker has while the UI is hidden: the game's, less what the settings page switches off. A
---marker shows when the row of its role and the row of its sort of quest are both on; its door marker, when
---the row for doors is on as well.
---@param marker ZenModeMarker
---@param settings ZenModeSavedVars
---@return string primary
---@return string secondary
function ZenModeMarkerUtils.WhileHidden(marker, settings)
    local questSetting = QUEST_SETTING[marker.quest]
    local shown = settings[ROLE_SETTING[marker.role]] and (questSetting == nil or settings[questSetting])
    if not shown then
        return "", ""
    end
    return marker.primary, settings[DOOR_SETTING] and marker.secondary or ""
end

ZenMode.MarkerUtils = ZenModeMarkerUtils
