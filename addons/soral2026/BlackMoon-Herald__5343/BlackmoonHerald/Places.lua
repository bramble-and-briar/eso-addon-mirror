-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Everything worth finding, on the big map, the minimap and the compass: undiscovered places,
-- crafting sets and mundus stones, wells and shrines, docks, spots for achievements, trophies,
-- fishing and quests for skill points, skyshards and lorebooks. The spots are in PlacesData.lua,
-- SkillQuests.lua and Lorebooks.lua; those of the skyshards come from the game.
local HUD = BlackmoonHerald
local NAME = "BlackmoonHeraldPlaces"
local POI, SERVICE, MEDIA = "/esoui/art/icons/poi/poi_%s.dds", "/esoui/art/icons/servicemappins/servicepin_%s.dds", "BlackmoonHerald/media/pl_%s.dds"

-- show: "both" maps, "big" map only, or "off". theirs: the marks of the addon Destinations for
-- the same thing; while they are on, ours stay away.
local KINDS = {
    { "undiscovered", theirs = "DEST_PinSet_Unknown", name = "Undiscovered places", about = "Every place of a zone you have not been to yet, with a symbol for its kind." },
    { "wells", 20, theirs = "DEST_PinSet_Ayleid", icon = MEDIA:format("well"), name = "Ayleid wells", about = "Drink from one for more health for a while." },
    { "dwemer", 23, theirs = "DEST_PinSet_Dwemer", icon = MEDIA:format("cog"), name = "Dwemer ruins", about = "Old ruins of the Dwemer, the vanished dwarves." },
    { "deadlands", 25, theirs = "DEST_PinSet_Deadlands", icon = MEDIA:format("gate"), name = "Deadlands entrances", about = "Ways into the Deadlands." },
    { "druids", 26, theirs = "DEST_PinSet_HighIsle", icon = MEDIA:format("leaf"), name = "Druidic shrines", about = "Shrines of the druids on the islands of High Isle." },
    { "bites", 21, theirs = "DEST_PinSet_WWVamp", icon = MEDIA:format("fang"), name = "Werewolves and vampires", about = "Where the creatures appear whose bite turns you into one of them." },
    { "altars", 22, theirs = "DEST_PinSet_Vampire_Alter", icon = MEDIA:format("altar"), name = "Vampire altars", about = "Where a player who is a vampire can bite you." },
    { "wolves", 24, theirs = "DEST_PinSet_Werewolf_Shrine", icon = MEDIA:format("paw"), name = "Werewolf shrines", about = "Where a player who is a werewolf can bite you." },
    { "travel", travel = { { "DEST_Qol_Dock", SERVICE:format("dock") }, { "DEST_Qol_Stable", SERVICE:format("stable") }, { "DEST_Qol_Portal", SERVICE:format("fargraveportal") } },
        name = "Boats and portals", about = "Boats of High Isle and where they go, portals, and the Bitterblade Stables." },
    { "shards", theirs = function() return SkyShards and SkyShards.PINS_UNKNOWN end, icon = "/esoui/art/mappins/skyshard_seen.dds", name = "Skyshards", about = "Those you still miss, with the game's hint. A small crystal on an entrance: it is inside." },
    { "books", theirs = function() return LoreBooks_Internal and LoreBooks_Internal.PINS_UNKNOWN end, icon = MEDIA:format("book"), name = "Mages Guild lorebooks", about = "Where the books lie that you have not read yet. Most have several spots: one is enough." },
    { "skills", icon = MEDIA:format("star"), name = "Skill point quests", about = "Where quests start that give a skill point, who gives them and what comes first." },
    { "maiq", 1, deed = 872, theirs = "DEST_PinSet_Maiq", name = "M'aiq the Liar", about = "Spots where M'aiq can stand. Talk to him in every zone for I Like M'aiq." },
    { "poor", 2, deed = 871, theirs = "DEST_PinSet_Other", name = "Good and bad deeds", about = "Lightbringer, Give to the Poor and Crime Pays: give to beggars, or take from merchants." },
    { "peace", 3, deed = 716, theirs = "DEST_PinSet_Peacemaker", name = "Peacemaker", about = "Help the allies in Grahtwood get along." },
    { "jumps", 7, 12, deed = 406, theirs = { [7] = "DEST_PinSet_Nosediver", [12] = "DEST_PinSet_Wrothgar_Jumper" }, name = "Nose Diver and Cliff Jumper", about = "Where to jump off, in Stormhaven and in Wrothgar." },
    { "earthly", 8, deed = 1121, theirs = "DEST_PinSet_Earthly_Possessions", name = "Earthly Possessions", about = "The hidden stash in Belkarth, in Craglorn." },
    { "drinks", 9, deed = 704, theirs = "DEST_PinSet_This_Ones_On_Me", name = "This One's on Me", about = "Inns where you can buy the Undaunted a drink, one in each zone." },
    { "brawl", 10, deed = 1247, theirs = "DEST_PinSet_Last_Brawl", name = "One Last Brawl", about = "Give an old Orc warrior a glorious death, in Wrothgar." },
    { "patron", 11, deed = 1316, theirs = "DEST_PinSet_Patron", name = "Orsinium Patron", about = "Where to donate to the city of Orsinium, in Wrothgar." },
    { "relics", 14, deed = 1250, theirs = "DEST_PinSet_Wrothgar_Relic_Hunter", name = "Wrothgar Relic Hunter", about = "The 16 relics for the museum in Orsinium." },
    { "breaking", 15, deed = 1349, theirs = "DEST_PinSet_Breaking_Entering", name = "Breaking and Entering", about = "The seven locked places to enter in Abah's Landing, in Hew's Bane." },
    { "cutpurse", 16, deed = 1383, theirs = "DEST_PinSet_Cutpurse_Above", name = "A Cutpurse Above", about = "The treasures to steal for the Thieves Den, in every alliance and Hew's Bane." },
    { "trophies", 30, first = "big", theirs = "DEST_Pin_Collectibles", name = "Trophies of monsters", about = "Where the monsters live that carry the trophies you still miss." },
    { "fishing", 40, 41, 42, 43, first = "off", theirs = "DEST_Pin_Fishing", name = "Fishing spots", about = "With the right bait and the rare fish you still miss. That is a lot of marks." },
}
local BY_KEY, BY_TYPE = {}, {}
for _, kind in ipairs(KINDS) do
    kind.key = kind[1]
    BY_KEY[kind.key] = kind
    for i = 2, #kind do BY_TYPE[kind[i]] = kind end
end
HUD.PLACE_KINDS = KINDS

function HUD.PlaceShown(key) return HUD.sv.places[key] or BY_KEY[key].first or "both" end
function HUD.PlaceFirst(key) return BY_KEY[key].first or "both" end

-- These three count per zone: zone id -> criterion.
local function Numbered(list)
    local zones = {}
    for i, zone in ipairs(list) do zones[zone] = i end
    return zones
end
local MAIQ = Numbered({ 537, 381, 383, 108, 58, 382, 281, 41, 57, 117, 101, 103, 535, 3, 19, 20, 104, 92, 347 })
local DEEDS = Numbered({ 381, 383, 108, 58, 382, 41, 57, 117, 101, 103, 3, 19, 20, 104, 92 })
local DRINKS = Numbered({ 3, 41, 381, 19, 57, 383, 20, 117, 108, 104, 101, 58, 92, 103, 382, 347 })
local PER_ZONE = { [1] = { MAIQ, 872 }, [2] = { DEEDS, 873, 871, 869 }, [9] = { DRINKS, 704 } }

local WATER = {
    [40] = { "1", "Foul water", "Crawlers or fish roe", "centipede", "fish_roe", { 0.62, 0.78, 0.42 } },
    [41] = { "2", "River", "Insect parts or shad", "torchbug", "shad", { 0.55, 0.78, 1 } },
    [42] = { "3", "Ocean", "Worms or chub", "worms", "fish_tail", { 0.40, 0.88, 0.85 } },
    [43] = { "4", "Lake", "Guts or minnow", "guts", "river_betty", { 0.80, 0.80, 1 } },
}
local FISH_ICON = "/esoui/art/treeicons/achievements_indexicon_fishing_down.dds"

-- The kinds of undiscovered places: picture and what it is.
local function Set(text)
    local set = {}
    for number, file in text:gmatch("(%d+)=(%S+)") do set[tonumber(number)] = file end
    return set
end
local POI_ICON = Set("1=areaofinterest 2=ayleidruin 3=battlefield 4=camp 5=cave 6=cemetery 7=city 8=crafting 9=crypt 10=daedricruin 11=delve 12=dock 13=dungeon 14=dwemerruin 15=estate 16=farm 17=gate 18=groupboss 19=groupdelve 20=groupinstance 21=grove 22=keep 23=lighthouse 24=mine 25=mundus 26=portal 27=raiddungeon 28=ruin 29=sewer 30=solotrial 31=tower 32=town 33=wayshrine 35=ic_planararmorscraps 36=ic_tinyclaw 37=ic_monstrousteeth 38=ic_boneshard 39=ic_marklegion 40=ic_darkether 41=darkbrotherhood 50=u26_dwemergear 51=u26_nord_boat 54=mushromtower 55=group_portal 56=endlessdungeon")
local POI_FULL = Set("42=group_lighthouse_complete 43=group_estate_complete 44=group_ruin_complete 45=group_cave_complete 46=group_cemetery_complete 47=group_keep_complete 48=group_areaofinterest_complete 49=group_house_unowned")
local POI_NAME = { [8] = "Crafting station", [11] = "Delve", [13] = "Public dungeon", [17] = "Gate", [18] = "World boss", [19] = "Group delve", [20] = "Group dungeon",
    [25] = "Mundus stone", [26] = "Dolmen", [27] = "Trial", [30] = "Solo trial", [33] = "Wayshrine", [34] = "Guild traders", [35] = "Vault", [36] = "Vault", [37] = "Vault",
    [38] = "Vault", [39] = "Vault", [40] = "Vault", [41] = "Dark Brotherhood", [49] = "House", [55] = "Group event", [56] = "Endless Archive" }
local IMPERIAL_CITY, IC_NAME = 584, { [3] = "World boss", [29] = "Wayshrine" }

local function PlaceIcon(kind, icon)
    if kind == 34 then return SERVICE:format("guildkiosk") end
    if POI_FULL[kind] then return POI:format(POI_FULL[kind]) end
    if POI_ICON[kind] then return POI:format(POI_ICON[kind] .. "_incomplete") end
    return icon and icon ~= "" and icon or POI:format("areaofinterest_incomplete")
end

-- Reading the packed spots of the open map ---------------------------------------------------
local spotsFor, spots
local function Spots()
    local file = GetMapTileTexture():match("([^/]+)%.dds$")
    local key = file and HUD.MapKey(file) or ""
    local id = key .. " " .. GetCurrentMapId()
    if spotsFor == id then return spots end
    spotsFor, spots = id, {}
    for head, points in (HUD.PLACES.maps[key] or ""):gmatch("([^:;]+):(%d+)") do
        local kind, deed, code = head:match("^(%d+),(%d+),(%w*)$")
        kind, deed = tonumber(kind), tonumber(deed)
        for x, y in points:gmatch("(%d%d%d%d)(%d%d%d%d)") do
            spots[#spots + 1] = { type = kind, kind = BY_TYPE[kind], deed = deed > 0 and deed or nil, code = code ~= "" and code or nil, x = tonumber(x) / 10000, y = tonumber(y) / 10000 }
        end
    end
    for _, t in ipairs(HUD.PLACES.travel[GetCurrentMapId()] or {}) do
        spots[#spots + 1] = { kind = BY_KEY.travel, travel = BY_KEY.travel.travel[t[3]], name = t[4], x = t[1], y = t[2] }
    end
    return spots
end

local poiZone, poiInfo = nil, {}
local function PoiInfo(zone)
    if poiZone ~= zone then
        poiZone, poiInfo = zone, {}
        for index, kind, extra in (HUD.PLACES.pois[zone] or ""):gmatch("(%d+):(%d+):?(%d*)") do
            poiInfo[tonumber(index)] = { tonumber(kind), tonumber(extra) }
        end
    end
    return poiInfo
end

-- What is done, and what the note says -------------------------------------------------------
local cache = {} -- achievement -> its lines, thrown away before every new look
local function Lines(deed)
    if not cache[deed] then
        local list = { complete = true }
        for i = 1, GetAchievementNumCriteria(deed) do
            local text, have, need = GetAchievementCriterion(deed, i)
            list[i] = { zo_strformat("<<C:1>>", text or ""), (need or 0) > 0 and have >= need }
            list.complete = list.complete and list[i][2]
        end
        if #list == 0 then list.complete = false end
        cache[deed] = list
    end
    return cache[deed]
end

-- Fills in spot.done and spot.lines = { { text, done or nil } }.
local function Judge(spot, zone)
    spot.done, spot.lines = false, {}
    local lines, kind = spot.lines, spot.type
    local perZone = PER_ZONE[kind]
    if perZone then
        local number, done = perZone[1][zone], true
        for i = 2, #perZone do
            local line = number and Lines(perZone[i])[number]
            lines[#lines + 1] = { deed = perZone[i], done = line and line[2] }
            done = done and line and line[2]
        end
        spot.done = done or false
    elseif kind == 14 or kind == 15 or kind == 16 then
        local line = Lines(spot.deed)[tonumber(spot.code)]
        lines[1] = { deed = spot.deed }
        if line then
            lines[2] = { text = line[1], done = line[2] }
            spot.done = line[2]
        end
    elseif kind == 30 then
        local all, done = Lines(spot.deed), true
        lines[1] = { deed = spot.deed }
        for letter in spot.code:gmatch("%w") do
            local number = tonumber(letter) or letter:byte() - 55 -- A is 10
            local line = all[number]
            if line then
                lines[#lines + 1] = { text = string.format("%s: %s", HUD.PLACES.trophies[spot.deed][number], line[1]), done = line[2] }
                done = done and line[2]
            end
        end
        spot.done = done
    elseif WATER[kind] then
        local water, all, done, found = WATER[kind], Lines(spot.deed), true, false
        local waters = HUD.PLACES.fish[spot.deed] or ""
        lines[1] = { deed = spot.deed }
        for i = 1, #waters do
            if waters:sub(i, i) == water[1] and all[i] then
                lines[#lines + 1] = { text = all[i][1], done = all[i][2] }
                done, found = done and all[i][2], true
            end
        end
        spot.done = done and found
        spot.idle = not found -- no rare fish of this achievement lives here
    elseif spot.kind.deed then
        lines[1] = { deed = spot.deed }
        spot.done = Lines(spot.deed).complete
    end
end

-- How many of the two right baits are in the bag, and of simple bait.
local function Bait(water)
    local special, simple = 0, 0
    for i = 1, GetNumFishingLures() do
        local _, icon, stack = GetFishingLureInfo(i)
        icon = icon or ""
        if icon:find(water[4], 1, true) or icon:find(water[5], 1, true) and not (water[5] == "fish_tail" and HUD.PlainBait(i)) then special = special + stack
        elseif icon:find("fish_tail", 1, true) and HUD.PlainBait(i) then simple = simple + stack end
    end
    return special, simple
end
function HUD.PlainBait(i) return (GetFishingLureInfo(i) or ""):lower():find("simple", 1, true) ~= nil end

local function Allowed(kind, spot)
    local show = HUD.PlaceShown(kind.key)
    if show == "off" then return end
    local theirs = spot and spot.travel and spot.travel[1] or kind.theirs
    if type(theirs) == "table" then theirs = theirs[spot.type] end
    if type(theirs) == "function" then theirs = theirs() end
    if theirs and _G[theirs] and LibMapPins:IsEnabled(theirs) then return end
    return show
end

-- Quests that give a skill point (SkillQuests.lua). The wiki lacks some numbers: those are found
-- by the exact name in the game's own list. The tutorial and the main quest exist in several versions.
local skillReady
local HARBOR = { daggerfall = ALLIANCE_DAGGERFALL_COVENANT, glenumbra = ALLIANCE_DAGGERFALL_COVENANT, the_daggerfall_harborage = ALLIANCE_DAGGERFALL_COVENANT,
    davonswatch = ALLIANCE_EBONHEART_PACT, stonefalls = ALLIANCE_EBONHEART_PACT, the_ebonheart_harborage = ALLIANCE_EBONHEART_PACT,
    vulkhelguard = ALLIANCE_ALDMERI_DOMINION, auridon = ALLIANCE_ALDMERI_DOMINION, the_aldmiri_harborage_map = ALLIANCE_ALDMERI_DOMINION }
local function SkillQuests()
    local quests = HUD.SKILL_QUESTS or {}
    if skillReady then return quests end
    skillReady = true
    local wanted = {}
    local function Want(quest, all)
        quest.ids = quest.id > 0 and { quest.id } or {}
        local known = quest.id > 0 and zo_strformat("<<1>>", GetQuestName(quest.id) or "") == quest.name
        if all or not known then
            wanted[quest.name] = wanted[quest.name] or {}
            table.insert(wanted[quest.name], quest)
        end
    end
    quests.byName = {}
    for _, quest in ipairs(quests) do
        quests.byName[quest.name] = quest
        Want(quest, quest.kind == "main")
        for _, step in ipairs(quest.steps or {}) do Want(step) end
    end
    for id = 1, 9000 do
        local name = GetQuestName(id)
        local list = name and name ~= "" and wanted[zo_strformat("<<1>>", name)]
        for _, quest in ipairs(list or {}) do
            if not quest.found then quest.ids, quest.found = {}, true end
            table.insert(quest.ids, id)
        end
    end
    return quests
end

local function Any(quest, check)
    for _, id in ipairs(quest.ids) do if check(id) then return true end end
    return false
end

-- Where a player goes for it now: its own start, or the first open step of its story.
local function SkillSpots(quest, done)
    if quest.spots then return quest.spots end
    if done or not quest.steps then return end
    local from
    for _, step in ipairs(quest.steps) do
        if Any(step, HasCompletedQuest) then break end
        if Any(step, HasQuest) then return end
        from = step
    end
    if from then return from.spots, from end
end

local function OnTheWay(quest) return quest.before and HasCompletedQuest(quest.before) end

-- One mark can stand for several quests of the same giver.
local function AddSkillMarks(key, zone, zoneIndex, show, marks)
    local quests, at = SkillQuests(), {}
    local function Mark(x, y, entry)
        local spot = string.format("%.2f %.2f", x, y)
        local mark = at[spot]
        if not mark then
            mark = { kind = BY_KEY.skills, x = x, y = y, big = show == "big", done = true, skill = {} }
            at[spot] = mark
            marks[#marks + 1] = mark
        end
        for _, other in ipairs(mark.skill) do if other.quest == entry.quest then return end end
        mark.done = mark.done and entry.done
        mark.skill[#mark.skill + 1] = entry
    end
    for _, quest in ipairs(quests) do
        local done = Any(quest, HasCompletedQuest)
        local first = quest.kind == "main" and quest.after and quests.byName[quest.after]
        local waiting = first and not Any(first, HasCompletedQuest)
        if not waiting and (HUD.sv.placesDone or not done) and not Any(quest, HasQuest) then
            local spots, step = SkillSpots(quest, done)
            for _, spot in ipairs(spots or {}) do
                if spot[1] == key and (quest.kind ~= "main" or HARBOR[key] == GetUnitAlliance("player")) then
                    Mark(spot[2], spot[3], { quest = quest, step = step, done = done, near = spot[4] })
                end
            end
        end
    end
    for poi, name in pairs(zoneIndex and HUD.SKILL_DUNGEONS and HUD.SKILL_DUNGEONS[zone] or {}) do
        local quest = quests.byName[name]
        local done = quest and Any(quest, HasCompletedQuest)
        if quest and (HUD.sv.placesDone or not done) and not Any(quest, HasQuest) then
            local x, y = GetPOIMapInfo(zoneIndex, poi)
            -- Beside the symbol of the dungeon, not on top of it.
            if x and x > 0 and x < 1 and y > 0 and y < 1 then
                Mark(zo_min(x + 0.012, 0.995), zo_max(y - 0.012, 0.005), { quest = quest, done = done, inside = zo_strformat("<<C:1>>", GetPOIInfo(zoneIndex, poi) or "") })
            end
        end
    end
    local function Depth(quest)
        local depth = 0
        while quest and depth < 20 do quest, depth = quests.byName[quest.after or ""], depth + 1 end
        return depth
    end
    for _, mark in pairs(at) do table.sort(mark.skill, function(a, b) return Depth(a.quest) < Depth(b.quest) end) end
end

-- For the progress window: got, all, the open ones, and the main quest. Some zones are one story.
local TOGETHER = { [1161] = 1160, [1208] = 1207, [1413] = 1414, [1282] = 1286, [1283] = 1286, [1027] = 1011, [181] = 584, [643] = 584 }
function HUD.CountSkillQuests(zone, main)
    local got, all, open = 0, 0, {}
    zone = TOGETHER[zone] or zone
    for _, quest in ipairs(SkillQuests()) do
        local here = quest.kind ~= "main" and quest.zone > 0 and (TOGETHER[quest.zone] or quest.zone) == zone
        if main and quest.kind == "main" or not main and here then
            all = all + 1
            if Any(quest, HasCompletedQuest) then got = got + 1 else open[#open + 1] = quest end
        end
    end
    return got, all, open
end
function HUD.SkillQuestStarted(quest) return Any(quest, HasQuest) end
function HUD.SkillQuestAfter(quest) return quest.after and not OnTheWay(quest) and quest.after or nil end

-- Skyshards. The game knows where they are, and already draws those you came close to: these
-- go to our compass only. Those you have are the game's own marks too.
local function OnMap(x, y) return x and y and x > 0 and x < 1 and y > 0 and y < 1 end

-- Where a skyshard is on the open map. When the game says that it is not on this map, its place
-- in the world is asked for, as long as that is in the zone of the map.
local function ShardAt(id, zone)
    local x, y, here = GetNormalizedPositionForSkyshardId(id)
    if here and OnMap(x, y) then return x, y, true end
    local where, wx, wy, wz = GetWorldPositionForSkyshardId(id)
    if where ~= zone or not wx or wx == 0 and wz == 0 then return end
    x, y = GetNormalizedWorldPosition(where, wx, wy, wz)
    if OnMap(x, y) then return x, y end
end

-- The game does not always answer at once, so a map with skyshards without a place gets a few more looks.
local LookAgain -- defined below
local looks = {}

-- Skyshards inside delves and public dungeons: the number of the place that holds one. The game
-- names one skyshard for a place; another one in it is found by the name of the zone it is in.
local insideOf, insideNamed, insideFor = {}, {}, nil
local function Holder(id, zoneIndex)
    if insideFor ~= zoneIndex or not next(insideOf) then
        insideFor, insideOf, insideNamed = zoneIndex, {}, {}
        for i = 1, GetNumPOIs(zoneIndex) do
            local shard, name = GetPOISkyshardId(zoneIndex, i), zo_strformat("<<C:1>>", GetPOIInfo(zoneIndex, i) or "")
            if shard and shard ~= 0 then insideOf[shard] = i end
            if name ~= "" then insideNamed[name] = i end
        end
    end
    if insideOf[id] then return insideOf[id] end
    local where = GetWorldPositionForSkyshardId(id)
    return where and where ~= 0 and where ~= GetZoneId(zoneIndex) and insideNamed[zo_strformat("<<C:1>>", GetZoneNameById(where) or "")] or nil
end

local function Entrance(id, zoneIndex)
    local poi = zoneIndex and Holder(id, zoneIndex)
    if not poi then return end
    local x, y = GetPOIMapInfo(zoneIndex, poi)
    if OnMap(x, y) then return x, y, zo_strformat("<<C:1>>", GetPOIInfo(zoneIndex, poi) or "") end
end

-- Goes through the skyshards of every zone and tells which would have no mark on the zone's map.
function HUD.CheckShards()
    local zones, all, outside, inside, apart, lost, counted = 0, 0, 0, 0, 0, 0, {}
    local notes = {}
    for index = 1, GetNumZones() do
        local zone = GetZoneId(index)
        local number = GetNumSkyshardsInZone(zone) or 0
        if number > 0 then zones = zones + 1 end
        for i = 1, number do
            local id = GetZoneSkyshardId(zone, i)
            if not counted[id] then
                counted[id] = true
                all = all + 1
                local where = GetWorldPositionForSkyshardId(id)
                if where == zone then
                    outside = outside + 1
                elseif Holder(id, index) then
                    inside = inside + 1
                else
                    local other = where and where ~= 0 and GetZoneNameById(where) or ""
                    if other ~= "" then apart = apart + 1 else lost = lost + 1 end
                    notes[#notes + 1] = string.format("%d %s: %d in %d %s, %s", zone, zo_strformat("<<C:1>>", GetZoneNameById(zone)), id, where or 0, zo_strformat("<<C:1>>", other), zo_strformat("<<1>>", GetSkyshardHint(id)))
                end
            end
        end
    end
    insideFor = nil
    HUD.sv.shardCheck = { sum = string.format("%d in %d zones: %d outside, %d inside, %d apart, %d lost", all, zones, outside, inside, apart, lost), notes = notes }
    HUD.Print(string.format("Blackmoon Herald: %d skyshards in %d zones. %d outside, %d on the entrance of a delve or dungeon.", all, zones, outside, inside))
    if #notes == 0 then return HUD.Print("Blackmoon Herald: every skyshard has a mark on the map of its zone.") end
    HUD.Print(string.format("Blackmoon Herald: %d have no mark on the map of their zone. They are noted for the next /reloadui.", #notes))
end

local function AddShards(zone, show, marks, zoneIndex)
    local story = ZO_ExplorationUtils_GetZoneStoryZoneIdForCurrentMap and ZO_ExplorationUtils_GetZoneStoryZoneIdForCurrentMap() or zone
    local all = GetNumSkyshardsInZone(story) or 0
    if all == 0 then story, all = zone, GetNumSkyshardsInZone(zone) or 0 end
    local got, seen, placed, doors = 0, 0, 0, 0
    for i = 1, all do
        local id = GetZoneSkyshardId(story, i)
        local status = GetSkyshardDiscoveryStatus(id)
        if status == SKYSHARD_DISCOVERY_STATUS_ACQUIRED then
            got = got + 1
        else
            local x, y, here = ShardAt(id, zone)
            local inside
            if not x then x, y, inside = Entrance(id, zoneIndex) end
            if status == SKYSHARD_DISCOVERY_STATUS_DISCOVERED then seen = seen + 1 end
            if x then
                placed = placed + 1
                if inside then doors = doors + 1 end
                marks[#marks + 1] = { kind = BY_KEY.shards, shard = id, x = x, y = y, inside = inside, big = show == "big", drawn = here and status == SKYSHARD_DISCOVERY_STATUS_DISCOVERED and ZO_WorldMap_IsPinGroupShown(MAP_FILTER_OBJECTIVES) }
            end
        end
    end
    if got + placed < all then LookAgain() end
    -- For a bug report: what the game answered for the last maps looked at.
    HUD.sv.shardLook = HUD.sv.shardLook or {}
    HUD.sv.shardLook[GetCurrentMapId()] = string.format("zone %d, story %d: %d in all, %d collected, %d seen, %d with a place, %d of them inside something", zone, story, all, got, seen, placed, doors)
end

-- Books of the Mages Guild (Lorebooks.lua). The number of a book is checked by its title.
local bookAt
local function BookSpots(key)
    return (HUD.LOREBOOKS.maps[key] or "") .. "\n" .. (HUD.LOREBOOKS.ids[GetCurrentMapId()] or "")
end

local function BookIndices(id)
    local title = HUD.LOREBOOKS.titles[id]
    local a, b, c = GetLoreBookIndicesFromBookId(id)
    if a and c and (GetLoreBookInfo(a, b, c) == title or GetCVar("language.2") ~= "en") then return a, b, c end
    if not bookAt then
        bookAt = {}
        for category = 1, GetNumLoreCategories() do
            local _, collections = GetLoreCategoryInfo(category)
            for collection = 1, collections do
                local _, _, _, total = GetLoreCollectionInfo(category, collection)
                for book = 1, total do
                    local name = GetLoreBookInfo(category, collection, book)
                    if name and not bookAt[name] then bookAt[name] = { category, collection, book } end
                end
            end
        end
    end
    local at = bookAt[title]
    if at then return at[1], at[2], at[3] end
end

local function AddBooks(key, show, marks)
    local known = {}
    local function Add(x, y, id, place)
        if known[id] == nil then
            local a, b, c = BookIndices(id)
            local title, _, read = nil, nil, true
            if a then title, _, read = GetLoreBookInfo(a, b, c) end
            known[id] = { read, title, a and GetLoreCollectionInfo(a, b) }
        end
        local book = known[id]
        if book[2] and (not book[1] or HUD.sv.placesDone) then
            marks[#marks + 1] = { kind = BY_KEY.books, book = id, x = x, y = y, big = show == "big", done = book[1], name = book[2], shelf = book[3], place = place }
        end
    end
    for x, y, id, place in BookSpots(key):gmatch("(%d%d%d%d)(%d%d%d%d)(%d+) ([^\n]*)") do
        Add(tonumber(x) / 10000, tonumber(y) / 10000, tonumber(id), place)
    end
    for id, at in pairs(HUD.sv.booksSeen and HUD.sv.booksSeen[key] or {}) do Add(at[1], at[2], id, "You found it here") end
end

-- A book read at a place the list does not have is noted, for your other characters.
local function BookLearned(_, category, collection, book)
    local title, _, _, id = GetLoreBookInfo(category, collection, book)
    if not id or HUD.LOREBOOKS.titles[id] ~= title or SCENE_MANAGER:IsShowing("worldMap") then return end
    local file = GetMapTileTexture():match("([^/]+)%.dds$")
    local x, y = GetMapPlayerPosition("player")
    if not file or x <= 0 or x >= 1 or y <= 0 or y >= 1 then return end
    local key = HUD.MapKey(file)
    for px, py, number in BookSpots(key):gmatch("(%d%d%d%d)(%d%d%d%d)(%d+) ") do
        if tonumber(number) == id and zo_abs(px / 10000 - x) < 0.02 and zo_abs(py / 10000 - y) < 0.02 then return end
    end
    HUD.sv.booksSeen = HUD.sv.booksSeen or {}
    HUD.sv.booksSeen[key] = HUD.sv.booksSeen[key] or {}
    HUD.sv.booksSeen[key][id] = { x, y }
end

-- For the minimap: what lights up when it is close.
function HUD.IsFind(kind, pin)
    if not (HUD.placePins and HUD.placePins[kind]) then return false end
    local _, spot = pin:GetPinTypeAndTag()
    return type(spot) == "table" and not spot.done and (spot.shard or spot.book) ~= nil
end

-- Everything to draw on the open map.
local list, details, stale = {}, {}, true
local listFor
local function Collect()
    local map = GetCurrentMapId()
    if listFor == map and not stale then return end
    listFor, stale = map, false
    list, details = {}, {}
    if not HUD.sv.placesOn or GetMapType() >= MAPTYPE_WORLD then return end
    ZO_ClearTable(cache)
    local zoneIndex = GetCurrentMapZoneIndex()
    local zone = zoneIndex and GetZoneId(zoneIndex) or 0
    for _, spot in ipairs(Spots()) do
        local show = Allowed(spot.kind, spot)
        if show then
            Judge(spot, zone)
            if not spot.idle and (HUD.sv.placesDone or not spot.done) then
                spot.big = show == "big"
                list[#list + 1] = spot
            end
        end
    end
    local file = GetMapTileTexture():match("([^/]+)%.dds$")
    local key = file and HUD.MapKey(file) or ""
    local shards, books = Allowed(BY_KEY.shards), HUD.LOREBOOKS and Allowed(BY_KEY.books)
    if shards then AddShards(zone, shards, list, zoneIndex) end
    if books then AddBooks(key, books, list) end
    local skills = HUD.SKILL_QUESTS and Allowed(BY_KEY.skills)
    if skills then AddSkillMarks(key, zone, zoneIndex, skills, list) end
    local show = Allowed(BY_KEY.undiscovered)
    local extras = HUD.sv.placesInfo and not (_G.DEST_PinSet_FakeKnown and LibMapPins:IsEnabled("DEST_PinSet_FakeKnown") and Destinations and Destinations.SV and Destinations.SV.settings and Destinations.SV.settings.ImproveCrafting)
    if not zoneIndex or not (show or extras) then return end
    local info = PoiInfo(zone)
    for i = 1, GetNumPOIs(zoneIndex) do
        local x, y, _, icon, _, locked, discovered, nearby = GetPOIMapInfo(zoneIndex, i)
        if x and x > 0 and x < 1 and y > 0 and y < 1 then
            local kind, extra = 0, nil
            if info[i] then kind, extra = info[i][1], info[i][2] end
            if discovered or nearby then
                if extras and extra then details[#details + 1] = { poi = kind, extra = extra, x = x, y = y, big = true } end
            elseif show then
                local name = zo_strformat("<<C:1>>", GetPOIInfo(zoneIndex, i) or "")
                list[#list + 1] = { kind = BY_KEY.undiscovered, poi = kind, extra = extra, x = x, y = y, big = show == "big", name = name, locked = locked,
                    what = zone == IMPERIAL_CITY and IC_NAME[kind] or POI_NAME[kind] or "Place", icon = PlaceIcon(kind, icon) }
            end
        end
    end
end

-- The marks --------------------------------------------------------------------------------
local PLACE, SPOT, DEED, DETAIL, SHARD, BADGE = NAME .. "Place", NAME .. "Spot", NAME .. "Deed", NAME .. "Detail", NAME .. "Shard", NAME .. "Badge"
local PINS = { PLACE, SPOT, DEED, DETAIL, SHARD, BADGE }
local COMPASS = NAME .. "Compass"

local function PinOf(spot)
    if spot.shard then return spot.inside and BADGE or SHARD end
    if spot.poi then return PLACE end
    if spot.book then return DEED end -- the smaller size: there are many
    return (spot.deed or spot.kind.deed) and spot.type ~= 26 and DEED or SPOT
end

local function Icon(spot)
    if spot.icon then return spot.icon end
    if spot.travel or spot.kind and spot.kind.icon then return spot.travel and spot.travel[2] or spot.kind.icon end
    if WATER[spot.type] then return FISH_ICON end
    if spot.poi then return PlaceIcon(spot.poi) end
    local deed = spot.type == 2 and spot.kind.deed or spot.type == 16 and spot.kind.deed or spot.deed
    spot.icon = select(4, GetAchievementInfo(deed))
    return spot.icon
end

local GOLD, WHITE, QUIET, DONE = { 0.85, 0.66, 0.35 }, { 1, 1, 1 }, { 0.72, 0.70, 0.64 }, { 0.45, 0.78, 0.45 }
local function Say(text, c, long)
    if text and text ~= "" then InformationTooltip:AddLine(text, long and "ZoFontGame" or "", c[1], c[2], c[3], TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true) end
end

local function SayExtra(kind, extra)
    if kind == 25 then
        local about = GetAbilityDescription(extra)
        Say(zo_strformat("<<C:1>>", GetAbilityName(extra)), WHITE)
        Say(about, QUIET, true)
    elseif kind == 8 then
        local set = HUD.PLACES.sets[extra]
        if not set then return end
        local link = ("|H1:item:%d:370:50:0:0:0:0:0:0:0:0:0:0:0:0:1:0:0:0:10000:0|h|h"):format(set[1])
        local has, name, bonuses = GetItemLinkSetInfo(link, false)
        if not has then return end
        Say(zo_strformat("<<C:1>>", name), WHITE)
        Say(string.format("%d researched traits needed", set[2]), GOLD)
        for i = 1, bonuses do
            local _, text = GetItemLinkSetBonusInfo(link, false, i)
            Say(text, QUIET, true)
        end
    end
end

local function TellSkill(spot)
    Say(#spot.skill == 1 and "Quest for a skill point" or string.format("%d quests for a skill point", #spot.skill), GOLD)
    for _, entry in ipairs(spot.skill) do
        local quest, step = entry.quest, entry.step
        Say(entry.done and quest.name .. " (done)" or quest.name, entry.done and DONE or WHITE)
        if not entry.done then
            if step then
                Say(string.format(step == quest.steps[#quest.steps] and "Its story starts here with: %s" or "Its story goes on here with: %s", step.name), QUIET, true)
                if step.giver ~= "" then Say("Given by " .. step.giver, QUIET, true) end
            else
                if entry.inside then Say("Starts inside " .. entry.inside, QUIET, true) end
                if quest.giver ~= "" then Say("Given by " .. quest.giver, QUIET, true) end
                local after = HUD.SkillQuestAfter(quest)
                if after then Say("Comes after: " .. after, QUIET, true) end
                if entry.near then Say("Somewhere around here", QUIET, true) end
            end
        end
    end
end

local function Tell(pin)
    if IsInGamepadPreferredMode() then return end
    local _, spot = pin:GetPinTypeAndTag()
    if spot.skill then return TellSkill(spot) end
    if spot.shard then
        Say("Skyshard", GOLD)
        if spot.inside then Say("Inside " .. spot.inside, WHITE) end
        return Say(zo_strformat("<<1>>", GetSkyshardHint(spot.shard)), WHITE, true)
    elseif spot.book then
        Say(zo_strformat("<<1>>", spot.name), spot.done and DONE or WHITE)
        Say(spot.done and "You have read it" or spot.shelf and "Lorebook: " .. zo_strformat("<<1>>", spot.shelf) or "Lorebook", GOLD)
        return Say(spot.place, QUIET, true)
    end
    if not spot.kind then return SayExtra(spot.poi, spot.extra) end
    if spot.poi then
        Say(spot.name ~= "" and spot.name or spot.what, WHITE)
        Say(spot.what .. ", not discovered yet", GOLD)
        if spot.locked then Say("In a part of the game you do not have.", QUIET) end
        return SayExtra(spot.poi, spot.extra)
    end
    local water = WATER[spot.type]
    if not spot.lines or #spot.lines == 0 or spot.type == 26 then
        Say(spot.name or spot.kind.name, WHITE)
        if not spot.name then Say(spot.kind.about, QUIET, true) end
    end
    if water then Say(water[2], GOLD) end
    for _, line in ipairs(spot.lines or {}) do
        if spot.type == 26 then break end
        local text, about = line.text, nil
        if line.deed then
            local name, description = GetAchievementInfo(line.deed)
            text = zo_strformat("<<C:1>>", name)
            about = not water and spot.type ~= 30 and description or nil
        end
        local colour = line.done and DONE or WHITE
        Say(line.done and text .. " (done)" or text, line.deed and not line.done and GOLD or colour)
        if not line.done then Say(about, QUIET, true) end
    end
    if spot.done and #spot.lines == 1 and not spot.lines[1].done then Say("Done", DONE) end
    if water then
        local right, simple = Bait(water)
        Say(string.format("%s: %d in your bag%s", water[3], right, simple > 0 and string.format(", and %d simple bait", simple) or ""), QUIET)
    end
end

local tints
local function Tint(pin)
    local _, spot = pin:GetPinTypeAndTag()
    if not tints then
        tints = { done = ZO_ColorDef:New(0.42, 0.42, 0.42, 0.9), clear = ZO_ColorDef:New(1, 1, 1, 0), plain = ZO_ColorDef:New(1, 1, 1, 1), locked = ZO_ColorDef:New(0.6, 0.45, 0.45, 1) }
        for kind, water in pairs(WATER) do tints[kind] = ZO_ColorDef:New(water[6][1], water[6][2], water[6][3], 1) end
    end
    if not spot.kind then return tints.clear end
    return spot.done and tints.done or spot.locked and tints.locked or tints[spot.type] or tints.plain
end

local queued
local function Refresh()
    queued, stale = false, true
    for _, pin in ipairs(PINS) do LibMapPins:RefreshPins(pin) end
    if COMPASS_PINS then COMPASS_PINS:RefreshPins(COMPASS) end
end

-- Many things can change at once: one new look for all of them.
local function Later()
    if queued then return end
    queued = true
    zo_callLater(function() HUD.Guarded("placeError", nil, Refresh)() end, 1000)
end

function LookAgain()
    local map = GetCurrentMapId()
    looks[map] = (looks[map] or 0) + 1
    if looks[map] <= 3 then Later() end
end

-- For the minimap: a skyshard inside a place keeps its size, so that it stays on the corner of the entrance.
function HUD.IsInside(pin)
    local _, spot = pin:GetPinTypeAndTag()
    return type(spot) == "table" and spot.inside ~= nil
end

-- For the minimap: marks that belong on the big map only.
function HUD.OnlyOnBigMap(kind, pin)
    if not (HUD.placePins and HUD.placePins[kind]) then return false end
    local _, spot = pin:GetPinTypeAndTag()
    return type(spot) == "table" and spot.big
end

function HUD.InitPlaces()
    local LMP = LibMapPins
    if not LMP or HUD.placePins or not HUD.PLACES then return end
    HUD.sv.placeError, HUD.sv.shardLook = nil, nil
    HUD.placePins = {}
    local tooltip = { tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION, creator = HUD.Guarded("placeError", nil, Tell) }
    local function Add(name, level, size)
        LMP:AddPinType(name, HUD.Guarded("placeError", nil, function()
            Collect()
            if name == DETAIL then
                for _, spot in ipairs(details) do LMP:CreatePin(name, spot, spot.x, spot.y) end
                return
            end
            for _, spot in ipairs(list) do
                if PinOf(spot) == name and not spot.drawn then LMP:CreatePin(name, spot, spot.x, spot.y) end
            end
        end), nil, { level = level, size = size, tint = Tint, texture = function(pin)
            local _, spot = pin:GetPinTypeAndTag()
            return name == BADGE and MEDIA:format("shard") or Icon(spot)
        end }, tooltip)
        HUD.placePins[_G[name]] = true
    end
    Add(DETAIL, 20, 34)
    Add(DEED, 36, 26)
    Add(SPOT, 38, 34)
    Add(PLACE, 40, 40)
    Add(SHARD, 60, 30) -- above the others: they hid some
    -- One inside a delve or public dungeon: a small crystal on the corner of the entrance's mark. It
    -- is as large as that mark and at the same spot, so the two stay together at every zoom.
    Add(BADGE, 61, 40)
    -- The compass shows what is close and not done.
    if COMPASS_PINS then
        COMPASS_PINS:AddCustomPin(COMPASS, HUD.Guarded("placeError", nil, function(pins)
            if not HUD.sv.placesCompass then return end
            Collect()
            for _, spot in ipairs(list) do
                if not spot.done and not spot.big then pins:CreatePin(COMPASS, spot, spot.x, spot.y) end
            end
        end), { maxDistance = 0.04, texture = FISH_ICON, additionalLayout = {
            update = function(pin)
                local spot = pin.pinTag
                if pin.heraldPlace == spot then return end
                pin.heraldPlace = spot
                local picture, water = pin:GetNamedChild("Background"), WATER[spot.type]
                picture:SetTexture(Icon(spot))
                if water then picture:SetColor(water[6][1], water[6][2], water[6][3], 1) else picture:SetColor(1, 1, 1, 1) end
            end,
            reset = function(pin)
                if not pin.heraldPlace then return end
                pin.heraldPlace = nil
                pin:GetNamedChild("Background"):SetColor(1, 1, 1, 1)
            end } })
        COMPASS_PINS:RefreshPins(COMPASS)
    end
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function() stale = true end)
    for _, event in ipairs({ EVENT_POI_UPDATED, EVENT_ACHIEVEMENT_UPDATED, EVENT_ACHIEVEMENT_AWARDED, EVENT_QUEST_ADDED, EVENT_QUEST_COMPLETE, EVENT_QUEST_REMOVED, EVENT_SKYSHARDS_UPDATED, EVENT_LORE_BOOK_LEARNED }) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, Later)
    end
    if HUD.LOREBOOKS then EVENT_MANAGER:RegisterForEvent(NAME .. "Book", EVENT_LORE_BOOK_LEARNED, HUD.Guarded("placeError", nil, BookLearned)) end
end

function HUD.OnPlacesCommand(key)
    HUD.sv[key] = not HUD.sv[key]
    if HUD.placePins then Refresh() end
end

function HUD.SetPlace(key, show)
    HUD.sv.places[key] = show
    if HUD.placePins then Refresh() end
end
