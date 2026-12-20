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

local MAJ = {
    "Spindleclutch II", "Banished Cells I", "Fungal Grotto II", "Spindleclutch I",
    "Darkshade Caverns II", "Elden Hollow I", "Wayrest Sewers II", "Fungal Grotto I",
    "Banished Cells II", "Darkshade Caverns I", "Elden Hollow II", "Wayrest Sewers I",
}
local GLIRION = {
    "Direfrost Keep", "Vaults of Madness", "Crypt of Hearts II", "City of Ash I",
    "Tempest Island", "Blackheart Haven", "Arx Corinium", "Selene's Web",
    "City of Ash II", "Crypt of Hearts I", "Volenfell", "Blessed Crucible",
}
local URGARLAG = {
    "Imperial City Prison", "White-Gold Tower", "Cradle of Shadows", "Ruins of Mazzatun",
    "Bloodroot Forge", "Falkreath Hold", "Fang Lair", "Scalecaller Peak",
    "March of Sacrifices", "Moon Hunter Keep", "Depths of Malatar", "Frostvault",
    "Lair of Maarselok", "Moongrave Fane", "Icereach", "Unhallowed Grave",
    "Castle Thorn", "Stone Garden", "Black Drake Villa", "The Cauldron",
    "Red Petal Bastion", "The Dread Cellar", "Coral Aerie", "Shipwright's Regret",
    "Earthen Root Enclave", "Graven Deep", "Bal Sunnar", "Scrivener's Hall",
    "Bedlam Veil", "Oathsworn Pit", "Exiled Redoubt", "Lep Seclusa",
    "Black Gem Foundry", "Naj-Caldeesh",
}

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

-- Today's three pledge dungeons by name (English), in order Maj, Glirion, Urgarlag.
-- dayOffset: 0 today, 1 tomorrow.
function QOL.TodaysPledges(dayOffset)
    local day = PledgeDay() + (dayOffset or 0)
    return { Pick(MAJ, ANCHOR.maj, day), Pick(GLIRION, ANCHOR.glirion, day), Pick(URGARLAG, ANCHOR.urgarlag, day) }
end

-- Is this Dungeon Finder entry one of today's pledges?
function QOL.IsTodaysPledge(location)
    local zoneKey = QOL.PledgeKey(GetZoneNameById(location:GetZoneId()))
    local rawKey = QOL.PledgeKey(location:GetRawName())
    for _, name in ipairs(QOL.TodaysPledges()) do
        local key = QOL.PledgeKey(name)
        if key == zoneKey or key == rawKey then return true end
    end
    return false
end

-- /qol pledges: today's and tomorrow's pledges in chat.
function QOL.PledgesChat()
    local today, tomorrow = QOL.TodaysPledges(0), QOL.TodaysPledges(1)
    QOL.Msg(GetString(FURYSQUALITYOFLIFE_TODAY_S_PLEDGES_MAJ) .. today[1] .. GetString(FURYSQUALITYOFLIFE_GLIRION) .. today[2] .. GetString(FURYSQUALITYOFLIFE_URGARLAG) .. today[3] .. ".")
    QOL.Msg(GetString(FURYSQUALITYOFLIFE_TOMORROW_MAJ) .. tomorrow[1] .. GetString(FURYSQUALITYOFLIFE_GLIRION) .. tomorrow[2] .. GetString(FURYSQUALITYOFLIFE_URGARLAG) .. tomorrow[3] .. ".")
end
