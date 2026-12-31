-- Pixel Cyro Log: zone chat callouts.
-- Reads zone chat in Cyrodiil and turns lines like "3 ep fd glade" into one log line.
-- Only a line that names a place AND says who or what is there counts, the rest is ignored.
-- Nothing is ever written to chat, and with the switch off chat is not looked at.
local P = PixelCyroLog
local ID = P.name .. "Callouts"
local AD, EP, DC = ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT

local CHANNELS = {}
for _, channel in ipairs({
    CHAT_CHANNEL_ZONE, CHAT_CHANNEL_ZONE_LANGUAGE_1, CHAT_CHANNEL_ZONE_LANGUAGE_2, CHAT_CHANNEL_ZONE_LANGUAGE_3,
    CHAT_CHANNEL_ZONE_LANGUAGE_4, CHAT_CHANNEL_ZONE_LANGUAGE_5, CHAT_CHANNEL_ZONE_LANGUAGE_6, CHAT_CHANNEL_ZONE_LANGUAGE_7,
}) do CHANNELS[channel] = true end

local SIDES = {
    AD = AD, ADS = AD, YELLOW = AD, YELLOWS = AD, DOMINION = AD,
    EP = EP, EPS = EP, RED = EP, REDS = EP, PACT = EP,
    DC = DC, DCS = DC, BLUE = DC, BLUES = DC, COVENANT = DC,
}
-- Where at the keep
local SPOTS = {
    FD = "FD", ["FRONT DOOR"] = "FD", BD = "BD", ["BACK DOOR"] = "BD", INNER = "INNER", OUTER = "OUTER", POSTERN = "POSTERN",
    TOWER = "TOWER", FARM = "FARM", MINE = "MINE", MILL = "MILL", LUMBER = "MILL", LUMBERMILL = "MILL", BRIDGE = "BRIDGE",
    MILEGATE = "MILEGATE", GATE = "GATE", FLAG = "FLAGS", FLAGS = "FLAGS", ROOF = "ROOF", WALL = "WALL", BREEZEWAY = "BREEZEWAY",
}
local BEHIND = { FARM = true, MINE = true, MILL = true }
-- What is there
local THINGS = {
    ZERG = "ZERG", INC = "INC", INCOMING = "INC", SIEGE = "SIEGE", SIEGING = "SIEGE", RAM = "RAM", RAID = "RAID",
    BOMBER = "BOMBER", BOMBERS = "BOMBERS", 
    ["BALL GROUP"] = "BALLGROUP", BALLGROUP = "BALLGROUP", ["BALL GRP"] = "BALLGROUP", BALLGRP = "BALLGROUP", BG = "BALLGROUP",
    ["BALL GROUPS"] = "BALLGROUPS", BALLGROUPS = "BALLGROUPS", ["BALL GRPS"] = "BALLGROUPS", BALLGRPS = "BALLGROUPS", BGS = "BALLGROUPS",
    BALLERS = "BALLGROUP",
    GANKER = "GANKER", GANKERS = "GANKERS", SCROLL = "SCROLL", HAMMER = "HAMMER", CAMP = "CAMP", CAMPS = "CAMP",
}
local HELP = { HELP = true, DEF = true, DEFEND = true, DEFENSE = true, DEFENCE = true }
-- Talk about a place instead of a callout
local TALK = {}
for word in ("NO NOT NONE CLEAR LF LFG LFM WTS WTB WHY WHO WHERE WHEN WHAT IF ANY ANYONE WAS WERE TOOK LOST LOL GG WIPED DEAD DIED GONE KILLED"):gmatch("%S+") do TALK[word] = true end

-- "burnt their camp at ash": a camp somebody already destroyed
local BURNT = { BURNT = true, BURNED = true, DESTROYED = true, KILLED = true, TORCHED = true }
local STILL_BURNT = { WAS = true, GONE = true, GG = true, LOL = true }        -- normal in such a line
local MYSELF = { I = true, WE = true, IVE = true, WEVE = true, JUST = true, ALREADY = true, AND = true, HAVE = true, GOT = true }
local NOT_ME = { OUR = true, OURS = true, MY = true, THEY = true, THEYVE = true, SOMEONE = true, SOMEBODY = true, WAS = true, GOT = true }

-- What players call the keeps. Full names and clear beginnings ("GLADE", "FARE") need no entry.
local NICK = {
    ALE = "ALESWELL", ALES = "ALESWELL", ALESS = "ALESSIA", ARR = "ARRIUS", BB = "BLACK BOOT", BLACKBOOT = "BLACK BOOT", BLEAKS = "BLEAKER",
    BM = "BLOODMAYNE", BR = "BLUE ROAD", BRK = "BLUE ROAD", BLUEROAD = "BLUE ROAD", CROPS = "CROPSFORD", DRAGON = "DRAGONCLAW",
    CLAW = "DRAGONCLAW", DRAKE = "DRAKELOWE", KC = "KINGSCREST", KINGS = "KINGSCREST", NIK = "NIKEL", RAY = "RAYLES", ROE = "ROEBECK",
    SEJ = "SEJANUS", VLAS = "VLASTARUS", WP = "WINTERS PEAK", WINTERS = "WINTERS PEAK",
}
-- Beginnings that are also normal words
local PLAIN = { BLUE = true, BLACK = true, KING = true, WINTER = true, WARD = true, BLOOD = true, DRAG = true, ROAD = true }

local places            -- full name -> true, list of names
local function FindNames()
    places = { list = {} }
    for i = 1, GetNumKeeps() do
        local keepId = GetKeepKeysByIndex(i)
        local kind = GetKeepType(keepId)
        if kind ~= KEEPTYPE_RESOURCE and kind ~= KEEPTYPE_IMPERIAL_CITY_DISTRICT then
            local name = P.KeepName(keepId):gsub("'", "")
            if name ~= "?" and not places[name] then
                places[name] = true
                -- "CHAL" is the keep and not its milegate, so those only count by their whole name
                if kind ~= KEEPTYPE_BRIDGE and kind ~= KEEPTYPE_MILEGATE then places.list[#places.list + 1] = name end
            end
        end
    end
end

local function StartsWith(name, text) return name:sub(1, #text) == text end

-- The name to show, or nil
local function Place(words)
    if places[words] then return words end
    local nick = NICK[words]
    if nick then
        for _, name in ipairs(places.list) do
            if StartsWith(name, nick) then return #words >= 4 and words or name end
        end
        return
    end
    if #words < 4 or PLAIN[words] then return end
    local found
    for _, name in ipairs(places.list) do
        if StartsWith(name, words) then
            if found then return end        -- could be two keeps
            found = words
        end
    end
    return found
end

local function Words(text)
    text = text:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t.-|t", " "):gsub("%^", " ")
    text = P.Pixel(text):gsub("'", ""):gsub("[^A-Z0-9]", " ")
    local words = {}
    for word in text:gmatch("%S+") do
        local number, rest = word:match("^(%d+)(%u+)$")
        if not number then number = word:match("^X(%d+)$") end
        if number then
            words[#words + 1] = number
            if rest and rest ~= "X" and rest ~= "ISH" then words[#words + 1] = rest end
        else
            words[#words + 1] = word
        end
    end
    return words
end

-- Returns nil when the line is not a callout
function P.ReadCallout(text)
    if #text > 100 or text:find("?", 1, true) then return end
    if not places or #places.list == 0 then FindNames() end
    local words = Words(text)
    if #words < 2 or #words > 14 then return end
    local call, spots, things = { sides = {} }, {}, {}
    local burnt, camp, notMe
    for i, word in ipairs(words) do
        if BURNT[word] then burnt = burnt or i end
        if word == "CAMP" or word == "CAMPS" then camp = true end
    end
    if not camp then burnt = nil end
    for i, word in ipairs(words) do
        -- "got" only means me in front: "got burnt" is somebody else
        if burnt and NOT_ME[word] and not (word == "GOT" and words[i + 1] ~= words[burnt]) then notMe = true end
    end
    local count, loose, waiting
    local i = 1
    while i <= #words do
        local used = 1
        local word, two = words[i], words[i + 1] and words[i] .. " " .. words[i + 1]
        if TALK[word] and not (burnt and (STILL_BURNT[word] or BURNT[word])) then return end
        local place = not call.place and (two and Place(two) or nil)
        if place then
            call.place, used = place, 2
        elseif two and (SPOTS[two] or THINGS[two]) then
            local list = SPOTS[two] and spots or things
            list[#list + 1], used = SPOTS[two] or THINGS[two], 2
        elseif tonumber(word) then
            count = tonumber(word)
            if count < 1 or count > 300 then count = nil end
            -- "ep 3 glade": the number behind belongs to the side before it
            if count and waiting and not waiting.count then waiting.count, count = count, nil end
            loose = loose or count
        elseif SIDES[word] then
            waiting = { alliance = SIDES[word], count = count, at = i }
            if #call.sides < 3 then call.sides[#call.sides + 1] = waiting end
            if count then loose, waiting = nil, nil end
            count = nil
        elseif SPOTS[word] then
            spots[#spots + 1] = SPOTS[word]
        elseif THINGS[word] then
            things[#things + 1] = THINGS[word]
        elseif HELP[word] then
            call.help = true
        elseif not call.place then
            call.place = Place(word)
        end
        if used == 2 or not (tonumber(word) or SIDES[word]) then waiting = nil end
        i = i + used
    end
    if not call.place then return end
    call.spot, call.thing = spots[1], things[1]
    for _, thing in ipairs(things) do
        if thing:find("^BALLGROUP") then call.thing, call.ball = thing, true end      -- the most important word
    end
    if burnt then
        call.burnt = true
        for _, side in ipairs(call.sides) do
            local after = words[side.at + 1]
            local owns = after == "CAMP" or after == "CAMPS"        -- "dc camp was burnt"
            if side.at < burnt and not owns then call.by = call.by or side.alliance else call.camp = call.camp or side.alliance end
        end
        local before = words[burnt - 1]
        call.me = not call.by and not notMe and (not before or MYSELF[before] or false)
        return call
    end
    if #call.sides == 0 then call.count = loose end
    local counted = call.count ~= nil
    for _, side in ipairs(call.sides) do counted = counted or side.count ~= nil end
    if call.thing or call.help then return call end
    if #call.sides > 0 and (counted or call.spot or #words <= 4) then return call end
    if call.count and call.spot then return call end
end

-- "LINA SAW AD BALLGROUP AT GLADE", or "LINA DETECTED BALLGROUP AT GLADE" without an alliance
local function BallgroupParts(who, call)
    local sv, room = P.sv, P.LogRoom()
    who = who:gsub("^@", "")
    local middle, key = {}, "BALL"
    local function Add(text, color)
        middle[#middle + 1] = { " " .. text, color }
        key = key .. " " .. text
    end
    if call.count then Add(tostring(call.count), sv.colValue) end
    for _, side in ipairs(call.sides) do
        local a = P.Alliance(side.alliance)
        Add((side.count and side.count .. " " or "") .. a.tag, a.color)
    end
    Add(call.thing, sv.colAttack)
    local where = " " .. call.place .. (call.spot and " " .. call.spot or "")
    key = key .. where
    -- words that do not fit are left out, the place always stays
    local verb = #call.sides > 0 and " SAW" or " DETECTED"
    local length, at = #who + #key - 4, " AT"
    if length + #verb + #at > room then at = "" end
    if length + #verb + #at > room then verb = ":" end
    if length + #verb + #at > room and call.spot then
        length, where = length - #call.spot - 1, " " .. call.place
    end
    if length + #verb + #at > room then
        middle[#middle][1] = middle[#middle][1]:gsub("GROUP", "GRP")
    end
    local parts = { { who, sv.colValue, shrink = true }, { verb, sv.colAge } }
    for _, part in ipairs(middle) do parts[#parts + 1] = part end
    parts[#parts + 1] = { at .. where, sv.colText }
    return parts, key
end

-- "LINA BURNT DC CAMP AT GLADE", "LINA: EP BURNT CAMP AT GLADE" or "LINA: CAMP BURNT AT GLADE".
-- "who" is the one who burnt it when "call.me" is set, otherwise the one who says so.
function P.BurntParts(who, call)
    local sv = P.sv
    who = who:gsub("^@", "")
    local parts = { { who, sv.colValue, shrink = true } }
    local function Add(text, color) parts[#parts + 1] = { " " .. text, color } end
    if not call.me then parts[2] = { ":", sv.colAge } end
    if call.by then Add(P.Alliance(call.by).tag, P.Alliance(call.by).color) end
    if call.me or call.by then Add("BURNT", sv.colAttack) end
    if call.camp then Add(P.Alliance(call.camp).tag, P.Alliance(call.camp).color) elseif call.me then Add("A", sv.colText) end
    Add("CAMP", sv.colText)
    if not call.me and not call.by then Add("BURNT", sv.colAttack) end
    if call.place then
        local length = #call.place + 4
        for _, part in ipairs(parts) do length = length + #part[1] end
        Add((length <= P.LogRoom() and "AT " or "") .. call.place, sv.colText)
    end
    return parts, "BURNT " .. (call.place or "")
end

function P.CalloutParts(who, call)
    if call.burnt then return P.BurntParts(who, call) end
    if call.ball then return BallgroupParts(who, call) end
    local sv, tail = P.sv, {}
    local function Add(text, color) tail[#tail + 1] = { " " .. text, color } end
    if call.count then Add(tostring(call.count), sv.colValue) end
    for _, side in ipairs(call.sides) do
        local a = P.Alliance(side.alliance)
        Add((side.count and side.count .. " " or "") .. a.tag, a.color)
    end
    if call.thing then Add(call.thing, sv.colAttack) end
    local behind = BEHIND[call.spot]        -- "WARDEN MINE", but "FD GLADE"
    if call.spot and not behind then Add(call.spot, sv.colFlag) end
    local spotted = #tail > 0
    Add(call.place .. (behind and " " .. call.spot or "") .. "!", sv.colText)
    local length, key = #who, ""
    for _, part in ipairs(tail) do length, key = length + #part[1], key .. part[1] end
    local room = P.LogRoom()
    local verb = not spotted and " NEEDS HELP AT" or length + 12 <= room and " HAS SPOTTED" or length + 8 <= room and " SPOTTED" or ":"      -- the place must fit
    local parts = { { who, sv.colValue, shrink = true }, { verb, sv.colAge } }
    for _, part in ipairs(tail) do parts[#parts + 1] = part end
    return parts, key
end

local REPEAT = 30       -- seconds before the same callout is news again, whoever says it
local said = {}

-- The same news twice, from chat or from the fight itself
local function IsNew(key)
    local now = GetFrameTimeSeconds()
    for old, time in pairs(said) do
        if now - time > REPEAT then said[old] = nil end
    end
    if said[key] then return false end
    said[key] = now
    return true
end

local function LogBurnt(kind, parts, call)
    local alliance = call.camp or call.by
    P.Add(kind, "camp", alliance and P.Alliance(alliance).color or P.sv.colText, parts)
end

-- The fight itself. The game only shares this for you and sometimes for your group, never for
-- everyone, and it asks for deaths only, so a busy fight costs nothing.
local RESULTS = { ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP, ACTION_RESULT_KILLING_BLOW }
local OWNERS = {
    { "ALDMERI", AD }, { "DOMINION", AD }, { "EBONHEART", EP }, { "PACT", EP }, { "DAGGERFALL", DC }, { "COVENANT", DC },
}
local function OnDeath(_, _, isError, _, _, _, source, sourceType, target)
    if isError or not target or target == "" then return end
    target = P.Pixel(target)
    if not target:find("CAMP") then return end
    local who
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then
        who = P.PlayerName(GetUnitDisplayName("player"), GetUnitName("player"))
    elseif source and source ~= "" then
        who = P.PlayerName(nil, source)
    end
    if not who then return end
    local call = { me = true, camp = P.LookedAtCamp() }
    for _, owner in ipairs(OWNERS) do
        if target:find(owner[1]) then call.camp = owner[2] end
    end
    call.place = P.NearestPlace()
    local parts, key = P.BurntParts(who, call)
    if IsNew(key) then LogBurnt("logCamps", parts, call) end
end

local function OnChat(_, channel, character, text, isSupport, display)
    if not CHANNELS[channel] or isSupport or not text then return end
    local call = P.ReadCallout(text)
    if not call then return end
    local name = display and display ~= "" and display or character
    if name and name ~= "" and IsIgnored(name) then return end
    local parts, key = P.CalloutParts(P.PlayerName(display, character), call)
    if not IsNew(key) then return end
    if call.burnt then return LogBurnt("logCallouts", parts, call) end      -- camps never give a warning
    local first = call.sides[1]
    P.Add("logCallouts", "callout", first and P.Alliance(first.alliance).color or P.sv.colText, parts)
    if P.sv.alertCallouts then
        local warning = { { "", first and P.Alliance(first.alliance).color or P.sv.colText, icon = "callout" } }
        for _, part in ipairs(parts) do warning[#warning + 1] = part end
        P.Alert("alertCallouts", warning)
    end
end

-- Only listens in Cyrodiil and only while the switch is on
function P.WatchChat()
    local camps = P.active and P.sv.logCamps or false
    if camps ~= (P.watchingCamps or false) then
        P.watchingCamps = camps
        for i, result in ipairs(RESULTS) do
            local id = ID .. "Death" .. i
            if camps then
                EVENT_MANAGER:RegisterForEvent(id, EVENT_COMBAT_EVENT, OnDeath)
                EVENT_MANAGER:AddFilterForEvent(id, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
            else
                EVENT_MANAGER:UnregisterForEvent(id, EVENT_COMBAT_EVENT)
            end
        end
    end
    local on = P.active and (P.sv.logCallouts or P.sv.alertCallouts) or false
    if on == (P.watching or false) then return end
    P.watching = on
    if on then
        places = nil
        EVENT_MANAGER:RegisterForEvent(ID, EVENT_CHAT_MESSAGE_CHANNEL, OnChat)
    else
        EVENT_MANAGER:UnregisterForEvent(ID, EVENT_CHAT_MESSAGE_CHANNEL)
    end
end
