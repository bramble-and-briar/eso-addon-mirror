-- Fury's Quality of Life - today's Undaunted pledges (2026.12.08.15)
-- The game tells addons nothing about today's pledges until one is in your quest journal, so
-- this keeps the calendar itself. Each Pledge Master hands out their own dungeons in a fixed
-- order, one a day, the same for every player. The order comes from UESP's page
-- "Online:Undaunted Pledges" (https://en.uesp.net/wiki/Online:Undaunted_Pledges, CC BY-SA 2.5).
-- Idea for the "(daily)" tag from Bandits User Interface by secretrob and Hoft (credited).
--
-- WHEN A NEW DUNGEON COMES OUT: add it at its place in Urgarlag's list (as UESP shows it), then
-- set ANCHOR to a day you know and the three pledges of that day. Check: /qol pledges.

local QOL = FurysQualityOfLife

-- 2026.12.22.02: the dungeons by zone id, not by English name, so the daily marks work in every
-- game language (the name is the game's own, for the zone id). Ids from LibZone's zone list.
local MAJ = {
    936, 380, 934, 144,   -- Spindleclutch II, Banished Cells I, Fungal Grotto II, Spindleclutch I
    930, 126, 933, 283,   -- Darkshade Caverns II, Elden Hollow I, Wayrest Sewers II, Fungal Grotto I
    935, 63, 931, 146,   -- Banished Cells II, Darkshade Caverns I, Elden Hollow II, Wayrest Sewers I
}
local GLIRION = {
    449, 11, 932, 176,   -- Direfrost Keep, Vaults of Madness, Crypt of Hearts II, City of Ash I
    131, 38, 148, 31,   -- Tempest Island, Blackheart Haven, Arx Corinium, Selene's Web
    681, 130, 22, 64,   -- City of Ash II, Crypt of Hearts I, Volenfell, Blessed Crucible
}
local URGARLAG = {
    678, 688, 848, 843,   -- Imperial City Prison, White-Gold Tower, Cradle of Shadows, Ruins of Mazzatun
    973, 974, 1009, 1010,   -- Bloodroot Forge, Falkreath Hold, Fang Lair, Scalecaller Peak
    1055, 1052, 1081, 1080,   -- March of Sacrifices, Moon Hunter Keep, Depths of Malatar, Frostvault
    1123, 1122, 1152, 1153,   -- Lair of Maarselok, Moongrave Fane, Icereach, Unhallowed Grave
    1201, 1197, 1228, 1229,   -- Castle Thorn, Stone Garden, Black Drake Villa, The Cauldron
    1267, 1268, 1301, 1302,   -- Red Petal Bastion, The Dread Cellar, Coral Aerie, Shipwright's Regret
    1360, 1361, 1389, 1390,   -- Earthen Root Enclave, Graven Deep, Bal Sunnar, Scrivener's Hall
    1471, 1470, 1496, 1497,   -- Bedlam Veil, Oathsworn Pit, Exiled Redoubt, Lep Seclusa
    1552, 1551,   -- Black Gem Foundry, Naj-Caldeesh
}

-- The same dungeon under a second zone id
local ALSO = { [1592] = 1055, [1593] = 1052 }

-- A known pledge day: 2026-12-08 (day 20795 since 1970-01-01) gave Fungal Grotto II,
-- Crypt of Hearts II and The Dread Cellar (Albert's Dungeon Finder, matched by esotips).
local ANCHOR = { day = 20795, maj = 3, glirion = 3, urgarlag = 22 }

-- Pledges change at the daily reset: 10:00 UTC on the NA server, 03:00 UTC on EU.
local function ResetHour()
    if string.find(GetWorldName(), "EU", 1, true) then return 3 end
    return 10
end

local function PledgeDay()
    return math.floor((GetTimeStamp() - ResetHour() * 3600) / 86400)
end

local function Pick(list, anchorIndex, day)
    return list[(anchorIndex - 1 + day - ANCHOR.day) % #list + 1]
end

-- "The Banished Cells I" and "Banished Cells I" are the same dungeon.
function QOL.PledgeKey(text)
    local key = zo_strlower(zo_strformat("<<1>>", text or ""))
    return (string.gsub(key, "^the ", ""))
end

-- Today's three pledge dungeons by zone id, in order Maj, Glirion, Urgarlag.
-- dayOffset: 0 today, 1 tomorrow.
function QOL.TodaysPledgeZones(dayOffset)
    local day = PledgeDay() + (dayOffset or 0)
    return { Pick(MAJ, ANCHOR.maj, day), Pick(GLIRION, ANCHOR.glirion, day), Pick(URGARLAG, ANCHOR.urgarlag, day) }
end

-- The same by name, in the game's language.
function QOL.TodaysPledges(dayOffset)
    local names = {}
    for i, zoneId in ipairs(QOL.TodaysPledgeZones(dayOffset)) do
        names[i] = zo_strformat("<<1>>", GetZoneNameById(zoneId))
    end
    return names
end

-- Is this Dungeon Finder entry one of today's pledges?
function QOL.IsTodaysPledge(location)
    local zoneId = location:GetZoneId()
    zoneId = ALSO[zoneId] or zoneId
    for _, id in ipairs(QOL.TodaysPledgeZones()) do
        if id == zoneId then return true end
    end
    return false
end

-- /qol pledges: today's and tomorrow's pledges in chat.
function QOL.PledgesChat()
    local today, tomorrow = QOL.TodaysPledges(0), QOL.TodaysPledges(1)
    QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_TODAY_S_PLEDGES_MAJ_GLIRION_URGARLAG), today[1], today[2], today[3]))
    QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_TOMORROW_MAJ_GLIRION_URGARLAG), tomorrow[1], tomorrow[2], tomorrow[3]))
end
