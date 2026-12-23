-- shared
-- Where the skill points still to earn are: skyshards (three make a point), public dungeons
-- (each one's group event gives a point) and Alliance War rank (a point per rank).
--   c.shards, c.shardsTotal          skyshards collected, and how many exist
--   c.shardsMissing                  "Glenumbra 13/16;Stormhaven 15/16": zones with some left
--   c.pubDungeons, c.pubDungeonsTotal, c.pubDungeonsMissing ("Group event;Group event")
--   c.avaRank                        Alliance War rank, 0 to 50
-- A public dungeon counts once its group event achievement is earned: that achievement is what
-- gives the skill point. The zone guide is no use here, it goes by the dungeon's quests.
local CT = FurysCharacterTracker
local U = CT.Util

local NOT_READ = GetString(SI_FURYSCHARACTERTRACKER_NOT_READ_YET_LOG_IN_ON_3)
local LIST_MAX = 24   -- zones named in one hover text

-- The group event achievement of every public dungeon, in the order the zones came out.
local GROUP_EVENTS = { 468, 470, 445, 460, 469, 380, 714, 713, 707, 708, 379, 388, 372, 381, 371, 874,
                       1855, 1846, 1238, 1235, 2096, 2095, 2444, 2445, 2714, 2715, 2994, 2995, 3281, 3283,
                       3658, 3657, 4000, 4002, 4264, 4471 }

local function ZoneList(text, title)
    local zones = U.Split(text or "", ";")
    if #zones == 0 or zones[1] == "" then return nil end
    local lines = { title }
    for index, zone in ipairs(zones) do
        if index > LIST_MAX then
            lines[#lines + 1] = string.format(GetString(SI_FURYSCHARACTERTRACKER_AND_MORE_2), #zones - LIST_MAX)
            break
        end
        lines[#lines + 1] = "  " .. zone
    end
    return table.concat(lines, "\n")
end

CT.Track({
    id = "skillPoints",
    read = function(c)
        -- Every skyshard in the game, then zone by zone for the list of where the missing ones are.
        local total, have = GetNumSkyshards(), 0
        if total > 0 then
            for index = 1, total do
                if GetSkyshardDiscoveryStatus(GetSkyshardId(index)) == SKYSHARD_DISCOVERY_STATUS_ACQUIRED then have = have + 1 end
            end
            local missing = {}
            local zoneId = GetNextZoneStoryZoneId()
            while zoneId do
                local zoneName = U.Clean(U.Plain(GetZoneNameById(zoneId)))
                local inZone, got = GetNumSkyshardsInZone(zoneId), 0
                for index = 1, inZone do
                    if GetSkyshardDiscoveryStatus(GetZoneSkyshardId(zoneId, index)) == SKYSHARD_DISCOVERY_STATUS_ACQUIRED then got = got + 1 end
                end
                if got < inZone then missing[#missing + 1] = string.format("%s %d/%d", zoneName, got, inZone) end
                zoneId = GetNextZoneStoryZoneId(zoneId)
            end
            table.sort(missing)
            c.shards, c.shardsTotal, c.shardsMissing = have, total, table.concat(missing, ";")
        end
        local done, left = 0, {}
        for _, achievementId in ipairs(GROUP_EVENTS) do
            if IsAchievementComplete(achievementId) then
                done = done + 1
            else
                left[#left + 1] = U.Clean(U.Plain((GetAchievementInfo(achievementId))))
            end
        end
        c.pubDungeons, c.pubDungeonsTotal, c.pubDungeonsMissing = done, #GROUP_EVENTS, table.concat(left, ";")
        c.avaRank = GetUnitAvARank("player")
    end,
    events = { EVENT_SKYSHARDS_UPDATED, EVENT_ACHIEVEMENT_AWARDED },
    start = function(queue)
        EVENT_MANAGER:RegisterForEvent(CT.name .. "AvaRank", EVENT_RANK_POINT_UPDATE, queue)
        EVENT_MANAGER:AddFilterForEvent(CT.name .. "AvaRank", EVENT_RANK_POINT_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    end,
    columns = {
        { key = "shards", title = GetString(SI_FURYSCHARACTERTRACKER_SKYSHARDS), width = 100, max = function(e) return e.c.shardsTotal end,
          head = GetString(SI_FURYSCHARACTERTRACKER_SKYSHARDS_COLLECTED_OUT_OF_EVERY_SKYSHARD),
          value = function(e) return e.c.shards or 0 end,
          display = function(v, e) return e.c.shardsTotal and U.Of(v, e.c.shardsTotal) or "-" end,
          dim = function(_, e) return not e.c.shardsTotal end,
          tip = function(e)
              local c = e.c
              if not c.shardsTotal then return NOT_READ end
              local left = c.shardsTotal - c.shards
              if left <= 0 then return GetString(SI_FURYSCHARACTERTRACKER_EVERY_SKYSHARD_COLLECTED) end
              local worth = math.floor((c.shards % 3 + left) / 3)
              local text = worth == 1 and string.format(GetString(SI_FURYSCHARACTERTRACKER_SKYSHARDS_OF_LEFT_WORTH_1_SKILL_POINT), c.shards, c.shardsTotal, left)
                  or string.format(GetString(SI_FURYSCHARACTERTRACKER_SKYSHARDS_OF_LEFT_WORTH_N_SKILL_POINTS), c.shards, c.shardsTotal, left, worth)
              local zones = ZoneList(c.shardsMissing, GetString(SI_FURYSCHARACTERTRACKER_ZONES_WITH_SKYSHARDS_LEFT))
              return zones and (text .. "\n" .. zones) or text
          end },
        { key = "shardPoints", title = GetString(SI_FURYSCHARACTERTRACKER_SHARD_PTS_LEFT), width = 108,
          head = GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_THIS_CHARACTER_CAN_STILL),
          value = function(e)
              local c = e.c
              if not c.shardsTotal then return -1 end
              return math.floor((c.shards % 3 + (c.shardsTotal - c.shards)) / 3)
          end,
          display = function(v) return v < 0 and "-" or (v == 0 and (GetString(SI_FURYSCHARACTERTRACKER_DONE)) or U.Whole(v)) end,
          dim = function(v) return v < 0 end, gold = function(v) return v == 0 end,
          tip = function(e)
              if not e.c.shardsTotal then return NOT_READ end
              return GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_STILL_TO_EARN_FROM) end },
        { key = "pubDungeons", title = GetString(SI_FURYSCHARACTERTRACKER_PUBLIC_DUNGEONS), width = 124, max = function(e) return e.c.pubDungeonsTotal end,
          head = GetString(SI_FURYSCHARACTERTRACKER_PUBLIC_DUNGEONS_WHERE_THIS_CHARACTER_HAS),
          value = function(e) return e.c.pubDungeons or 0 end,
          display = function(v, e) return e.c.pubDungeonsTotal and U.Of(v, e.c.pubDungeonsTotal) or "-" end,
          dim = function(_, e) return not e.c.pubDungeonsTotal end,
          tip = function(e)
              local c = e.c
              if not c.pubDungeonsTotal then return NOT_READ end
              if c.pubDungeons >= c.pubDungeonsTotal then return GetString(SI_FURYSCHARACTERTRACKER_EVERY_PUBLIC_DUNGEON_GROUP_EVENT_DONE) end
              local still = c.pubDungeonsTotal - c.pubDungeons
              local text = still == 1 and string.format(GetString(SI_FURYSCHARACTERTRACKER_PUBLIC_DUNGEON_GROUP_EVENTS_DONE_1_SKILL_POINT), c.pubDungeons, c.pubDungeonsTotal)
                  or string.format(GetString(SI_FURYSCHARACTERTRACKER_PUBLIC_DUNGEON_GROUP_EVENTS_DONE_N_SKILL_POINTS), c.pubDungeons, c.pubDungeonsTotal, still)
              local zones = ZoneList(c.pubDungeonsMissing, GetString(SI_FURYSCHARACTERTRACKER_STILL_TO_DO))
              return zones and (text .. "\n" .. zones) or text
          end },
        { key = "avaRank", title = GetString(SI_FURYSCHARACTERTRACKER_AVA_RANK), width = 88, max = CT.AVA_RANK_MAX,
          head = string.format(GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_WAR_RANK_OUT_OF_N), CT.AVA_RANK_MAX),
          value = function(e) return e.c.avaRank or 0 end,
          dim = function(_, e) return not e.c.avaRank end,
          tip = function(e)
              if not e.c.avaRank then return NOT_READ end
              local still = CT.AVA_RANK_MAX - e.c.avaRank
              if still == 1 then return string.format(GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_WAR_RANK_OF_1_SKILL_POINT_TO_EARN), e.c.avaRank, CT.AVA_RANK_MAX) end
              return string.format(GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_WAR_RANK_OF_N_SKILL_POINTS_TO_EARN), e.c.avaRank, CT.AVA_RANK_MAX, still)
          end },
    },
    sections = function(e)
        local c = e.c
        if not c.shardsTotal then return nil end
        local P = CT.Trackers.Progress
        local section = { title = GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_STILL_TO_EARN), items = {
            P(GetString(SI_FURYSCHARACTERTRACKER_SKYSHARDS), c.shards, c.shardsTotal), P(GetString(SI_FURYSCHARACTERTRACKER_PUBLIC_DUNGEONS), c.pubDungeons or 0, c.pubDungeonsTotal or #GROUP_EVENTS),
            P(GetString(SI_FURYSCHARACTERTRACKER_ALLIANCE_WAR_RANK), c.avaRank, CT.AVA_RANK_MAX) }, lines = {} }
        if c.shardsMissing and c.shardsMissing ~= "" then
            section.lines[#section.lines + 1] = string.format(GetString(SI_FURYSCHARACTERTRACKER_SKYSHARDS_LEFT_IN_ZONES), (c.shardsMissing:gsub(";", ", ")))
        end
        if c.pubDungeonsMissing and c.pubDungeonsMissing ~= "" then
            section.lines[#section.lines + 1] = string.format(GetString(SI_FURYSCHARACTERTRACKER_GROUP_EVENTS_LEFT_LIST), (c.pubDungeonsMissing:gsub(";", ", ")))
        end
        return { section }
    end,
    export = {
        { "Skyshards", function(e) return e.c.shards end }, { "Skyshards total", function(e) return e.c.shardsTotal end },
        { "Public dungeons", function(e) return e.c.pubDungeons end }, { "Alliance War rank", function(e) return e.c.avaRank end },
    },
})
