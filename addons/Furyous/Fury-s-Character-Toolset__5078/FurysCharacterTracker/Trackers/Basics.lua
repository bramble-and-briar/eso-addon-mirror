-- shared
-- Who the character is: name, class, race, alliance, level, time played, achievement points.
local CT = FurysCharacterTracker
local U = CT.Util

-- The game's alliance badges (EsoUI/Common/Globals/AllianceToIcon.lua), by alliance ID.
local ALLIANCE_ICONS = {
    [1] = "EsoUI/Art/CharacterWindow/allianceBadge_aldmeri.dds",
    [2] = "EsoUI/Art/CharacterWindow/allianceBadge_ebonheart.dds",
    [3] = "EsoUI/Art/CharacterWindow/allianceBadge_daggerfall.dds",
}

-- Game only: the class's own icon.
local classIcons = {}
local function ClassIcon(e)
    local classId = e.c.classId
    if not classId or not CT.live then return nil end
    if classIcons[classId] == nil then
        local index = GetClassIndexById(classId)
        classIcons[classId] = index and select(7, GetClassInfo(index)) or false
    end
    return classIcons[classId] or nil
end

CT.Track({
    id = "basics",
    read = function(c)
        local gender = GetUnitGender("player")
        c.id = GetCurrentCharacterId()
        c.name = U.Plain(GetUnitName("player"))
        c.classId, c.class = GetUnitClassId("player"), U.Plain(GetUnitClass("player"))
        c.raceId, c.race = GetUnitRaceId("player"), U.Plain(GetUnitRace("player"))
        c.allianceId = GetUnitAlliance("player")
        c.alliance = U.Plain(GetAllianceName(c.allianceId))
        c.level = GetUnitLevel("player")
        c.gender = gender
        c.playedHours = zo_round(GetSecondsPlayed() / 3600)
        c.achievementPoints = GetEarnedAchievementPoints()
    end,
    events = { EVENT_ACHIEVEMENT_AWARDED },
    start = function(queue)
        EVENT_MANAGER:RegisterForEvent(CT.name .. "Level", EVENT_LEVEL_UPDATE, queue)
        EVENT_MANAGER:AddFilterForEvent(CT.name .. "Level", EVENT_LEVEL_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    end,
    columns = {
        { key = "name", title = GetString(SI_FURYSCHARACTERTRACKER_CHARACTER_2), width = 184, align = "left",
            value = function(e) return e.name end,
          head = GetString(SI_FURYSCHARACTERTRACKER_YOUR_CHARACTERS_CLICK_ONE_FOR_EVERYTHING),
          tip = function(e)
              local c = e.c
              local text = string.format(GetString(SI_FURYSCHARACTERTRACKER_LEVEL_READ_FROM_THE_GAME_2), e.name, c.level or "?", c.race
                  or "", c.class or "",
                                         U.Ago(c.lastScan), U.FormatDate(c.lastScan))
              if e.m.note then
                  text = text .. "\n\n" .. string.format(GetString(SI_FURYSCHARACTERTRACKER_NOTE_TEXT), e.m.note)
              end
              return text .. GetString(SI_FURYSCHARACTERTRACKER_CLICK_FOR_DETAILS_RIGHT_CLICK_FOR)
          end },
        { key = "class", title = GetString(SI_LIBFURY_W_CLASS), width = 120, align = "left", fit = true,
            value = function(e) return e.c.class or "" end,
            icon = ClassIcon,
          head = GetString(SI_FURYSCHARACTERTRACKER_THE_CHARACTER_S_CLASS) },
        { key = "race", title = GetString(SI_FURYSCHARACTERTRACKER_RACE), width = 96, align = "left",
            value = function(e) return e.c.race or "" end, head = GetString(SI_FURYSCHARACTERTRACKER_THE_CHARACTER_S_RACE) },
        { key = "alliance", title = GetString(SI_LIBFURY_W_ALLIANCE), width = 120, align = "left",
            value = function(e) return e.c.alliance or "" end,
          -- The badge says the rest: "Daggerfall Covenant" is shown as "Daggerfall".
          display = function(v) return (v:gsub(" Covenant$", ""):gsub(" Pact$", ""):gsub(" Dominion$", "")) end,
          icon = function(e) return ALLIANCE_ICONS[e.c.allianceId] end, head = GetString(SI_FURYSCHARACTERTRACKER_THE_CHARACTER_S_ALLIANCE),
          tip = function(e) return e.c.alliance or "" end },
        { key = "level", title = GetString(SI_FURYSCHARACTERTRACKER_LEVEL_3), width = 60, max = 50,
            value = function(e) return e.c.level or 0 end,
          head = GetString(SI_FURYSCHARACTERTRACKER_CHARACTER_LEVEL_50_IS_THE_TOP) },
        { key = "achievements", title = GetString(SI_FURYSCHARACTERTRACKER_ACH_POINTS), width = 84,
            value = function(e) return e.c.achievementPoints or 0 end,
          head = GetString(SI_FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS_EARNED_ON_THIS_CHARACTER),
          display = function(v) return U.Comma(v) end,
          tip = function(e) return string.format(GetString(SI_FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS_N),
              U.Comma(e.c.achievementPoints)) end },
        { key = "hours", title = GetString(SI_FURYSCHARACTERTRACKER_HOURS_2), width = 76, sum = true,
            value = function(e) return e.c.playedHours or 0 end,
          display = function(v) return U.Comma(v) end, tip = GetString(SI_FURYSCHARACTERTRACKER_HOURS_PLAYED_PLAYED),
              head = GetString(SI_FURYSCHARACTERTRACKER_HOURS_PLAYED_ON_THIS_CHARACTER) },
        { key = "updated", title = GetString(SI_FURYSCHARACTERTRACKER_UPDATED_2), width = 96,
            value = function(e) return U.FormatDate(e.c.lastScan) end,
          head = GetString(SI_FURYSCHARACTERTRACKER_UPDATED_THE_LAST_DAY_THIS_CHARACTER),
          tip = function(e) return string.format(GetString(SI_FURYSCHARACTERTRACKER_READ_FROM_THE_GAME_AGO), U.Ago(e.c.lastScan)) end },
    },
    summary = function(e)
        return { { GetString(SI_FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS_3), U.Comma(e.c.achievementPoints) },
            { GetString(SI_FURYSCHARACTERTRACKER_HOURS_PLAYED), U.Comma(e.c.playedHours) } }
    end,
    export = {
        { "Character", function(e) return e.name end }, { "Class", function(e) return e.c.class end },
        { "Race", function(e) return e.c.race end }, { "Alliance", function(e) return e.c.alliance end },
        { "Level", function(e) return e.c.level end },
        { "Achievement points", function(e) return e.c.achievementPoints end }, { "Hours played", function(e) return e.c.playedHours end },
        { "Updated", function(e) return U.FormatDate(e.c.lastScan) end },
    },
})
