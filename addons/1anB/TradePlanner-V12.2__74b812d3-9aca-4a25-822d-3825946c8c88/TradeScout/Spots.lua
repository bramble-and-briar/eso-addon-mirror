-- Where the guild traders stand, read from the game's own maps, and which guild holds one: noted when the player
-- opens it, and when the player only looks at it, from the line the game writes under its name.
-- Places are parts of 10,000 of the map they are on, so they line up with the map the player knows.
TradeScout = TradeScout or {}
local TS = TradeScout
local Spots = {}
TS.Spots = Spots

local WALK = "TradeScoutMaps"
local LAST_MAP, A_TICK, SETTLE = 4000, 1, 1500
local LOOK, LOOK_TICK, LOOK_FOR = "TradeScoutLook", 250, 6000
local AGAIN = 60000
local READ_AS = 2 -- goes up when more is read off a map, so each one is read once more
-- the name is read four times at most for each look: reading it may make the game ask its server, and nothing says whether it does
local READS = { 0, 1000, 3000, LOOK_FOR }
local walk = nil
local look = nil
local done = {} -- trader -> when its guild was last read
local told = {} -- trader -> when the screen last said something about it
Spots.noted, Spots.blank, Spots.last = 0, 0, nil

local function Name(s) return (string.gsub(TS.Clean(zo_strformat("<<1>>", s)), ":", " ")) end
local function Part(v) return math.floor(v * 10000 + 0.5) end
local function Inside(x, y) return x and y and x > 0 and x <= 1 and y > 0 and y <= 1 end
local function MapOpen() return ZO_WorldMap_IsWorldMapShowing and ZO_WorldMap_IsWorldMapShowing() end
local function Has(icon, word) return string.find(string.lower(icon or ""), word, 1, true) ~= nil end

---Queue every trader on the map now set. Returns how many it holds.
function Spots.ReadMap()
    local kiosks, marks, places = {}, {}, {}
    for i = 1, GetNumMapLocations() do
        local icon, x, y = GetMapLocationIcon(i)
        if Inside(x, y) and IsMapLocationVisible(i) then
            local trader = false
            for line = 1, GetNumMapLocationTooltipLines(i) do
                local lineIcon, who = GetMapLocationTooltipLineInfo(i, line)
                if Has(lineIcon, "guildkiosk") and IsMapLocationTooltipLineVisible(i, line) then
                    trader = true
                    kiosks[#kiosks + 1] = string.format("%s:%d:%d", Name(who), Part(x), Part(y))
                end
            end
            local title = Name(GetMapLocationTooltipHeader(i))
            if Has(icon, "_bank") then
                marks[#marks + 1] = string.format("bank:%s:%d:%d", title, Part(x), Part(y))
            elseif not trader and string.find(title, "%S") then
                -- inns, stables, guild halls, crafting: what the icon's file is called says which
                local kind = string.match(string.lower(tostring(icon)), "([%w_]+)%.dds$") or "place"
                kind = string.sub(string.gsub(kind, "^servicepin_", ""), 1, 24)
                if kind == "way" or kind == "" then kind = "place" end
                places[#places + 1] = string.format("%s:%s:%d:%d", kind, title, Part(x), Part(y))
            end
        end
    end
    if #kiosks == 0 then return 0 end
    for i = 1, GetNumFastTravelNodes() do
        local _, name, x, y, _, _, kind, shown = GetFastTravelNodeInfo(i)
        if shown and kind == POI_TYPE_WAYSHRINE and Inside(x, y) then marks[#marks + 1] = string.format("way:%s:%d:%d", Name(name), Part(x), Part(y)) end
    end
    for i = 1, #places do marks[#marks + 1] = places[i] end
    local id = GetCurrentMapId()
    local name, kind, content, zoneIndex = GetMapInfoById(id)
    local zone = zoneIndex and GetZoneNameById(GetZoneId(zoneIndex)) or ""
    local ox, oy, w, h = GetUniversallyNormalizedMapInfo(id)
    local function Far(v) return math.floor((v or 0) * 10000000 + 0.5) end
    local letter = content == MAP_CONTENT_DUNGEON and "D" or kind == MAPTYPE_ZONE and "Z" or "S"
    local line = table.concat({ "K", GetTimeStamp(), Name(zone), id, Name(name), letter,
        string.format("%d:%d:%d:%d", Far(ox), Far(oy), Far(w), Far(h)), table.concat(kiosks, ";") }, "|") .. "|"
    -- landmarks only help to find the way, so they give way when the line is full
    local room = TS.MAX_LINE - #line
    for i = 1, #marks do
        if room < #marks[i] + 1 then break end
        room = room - #marks[i] - 1
        line = line .. (i > 1 and ";" or "") .. marks[i]
    end
    TS.Queue(line)
    TS.sv.maps[tostring(id)] = READ_AS
    return #kiosks
end

local function ToPlayer()
    if MapOpen() then return DoesCurrentMapMatchMapForPlayerLocation() end
    return DoesCurrentMapMatchMapForPlayerLocation() or SetMapToPlayerLocation() ~= SET_MAP_RESULT_FAILED
end

---The end of the week's hire, or 0 when the game does not say.
function Spots.HireEnds(now)
    local ends = 0
    for _, t in ipairs({ GetGuildKioskCycleTimes() }) do
        if t > now and (ends == 0 or t < ends) then ends = t end
    end
    return ends
end

---Note who holds a trader: once a day for each trader and guild. Returns true when it was new.
---afar: only looked at, so the player's own place says nothing about the trader's. Opening it later that day still adds the place.
local function Note(npc, guild, afar)
    if npc == "" or guild == "" then return end
    local now = GetTimeStamp()
    local today, key = math.floor(now / 86400), npc .. "/" .. guild
    if TS.sv.spots[key] == today then return end
    if afar then
        key = "~" .. key
        if TS.sv.spots[key] == today then return end
    end
    local id, map, x, y = 0, "", 0, 0
    if ToPlayer() then
        id, map = GetCurrentMapId(), Name(GetMapName())
        local px, py, _, _, symbolic = GetMapPlayerPosition("player")
        if not afar and Inside(px, py) and not symbolic then x, y = Part(px), Part(py) end
        if TS.sv.maps[tostring(id)] ~= READ_AS then Spots.ReadMap() end
    end
    TS.Queue(table.concat({ "P", now, guild, Name(GetUnitZone("player")), npc, id, map, x, y, Spots.HireEnds(now) }, "|"))
    for old, day in pairs(TS.sv.spots) do
        if day ~= today then TS.sv.spots[old] = nil end
    end
    TS.sv.spots[key] = today
    Spots.noted = Spots.noted + 1
    return true
end

---One short line about a trader, not again for a minute.
local function Tell(npc, text, seconds)
    local now = GetGameTimeMilliseconds()
    if walk or TS.Scan.Running() or told[npc .. text] and now - told[npc .. text] < AGAIN then return end
    told[npc .. text] = now
    TS.Show(text, seconds)
end

---The guild in the line under a trader's name, "Guild Trader (Name)", or nil while the game has not filled it in.
function Spots.Holder(caption)
    caption = TS.Clean(caption)
    local guild = string.match(caption, "%((.+)%)%s*$") or string.match(caption, "<(.+)>%s*$") or string.match(caption, "%[(.+)%]%s*$")
        or string.match(caption, "^%s*[Gg]uild [Tt]rader[%s:,%-]+(.-)%s*$")
    guild = guild and TS.Clean(guild) or ""
    if string.find(guild, "%S") then return guild end
end

local function EndLook()
    EVENT_MANAGER:UnregisterForUpdate(LOOK)
    look = nil
end

---The game asks its server for the name the first time a trader is looked at, so it can come a moment late.
local function LookOn()
    if not IsUnitGuildKiosk("reticleover") or Name(GetUnitName("reticleover")) ~= look.npc then return EndLook() end
    if GetGameTimeMilliseconds() - look.at < READS[look.reads + 1] then return end
    look.reads = look.reads + 1
    local caption = GetUnitCaption("reticleover")
    local guild = Spots.Holder(caption)
    Spots.last = look.npc .. " / " .. TS.Clean(caption) .. " / " .. tostring(GetUnitGuildKioskOwner("reticleover"))
    if guild then
        local npc = look.npc
        done[npc] = GetGameTimeMilliseconds()
        EndLook()
        Spots.blank = 0
        Tell(npc, (Note(npc, guild, true) and "Noted: " or "Already noted today: ") .. npc .. " is held by " .. guild .. "\n" .. TS.Scan.LastText(guild), 5)
    elseif look.reads >= #READS then
        local npc = look.npc
        done[npc] = GetGameTimeMilliseconds()
        EndLook()
        -- a trader nobody hired has no name either, so this is not always a fault
        Spots.blank = Spots.blank + 1
        Tell(npc, "No guild name read for " .. npc .. ". If the game shows one, a photo of this helps: " .. Spots.last, 10)
    end
end

local function LookAt()
    if look then EndLook() end
    if walk or TS.Hushed() or GetInteractionType() ~= INTERACTION_NONE or not IsUnitGuildKiosk("reticleover") then return end
    -- sweeping over a row of traders again and again reads each one once a minute
    local now, npc = GetGameTimeMilliseconds(), Name(GetUnitName("reticleover"))
    if done[npc] and now - done[npc] < AGAIN then return end
    look = { npc = npc, at = now, reads = 0 }
    EVENT_MANAGER:RegisterForUpdate(LOOK, LOOK_TICK, TS.Guard(function()
        local ok, err = pcall(LookOn)
        if not ok then
            EndLook()
            error(err, 0)
        end
    end))
end

---For when looking seems to do nothing: shows what the game gives for whatever is aimed at.
function Spots.Raw()
    local left = 7
    EVENT_MANAGER:RegisterForUpdate("TradeScoutRaw", 3000, TS.Guard(function()
        left = left - 1
        if left <= 0 then
            EVENT_MANAGER:UnregisterForUpdate("TradeScoutRaw")
            return TS.Show("")
        end
        local tag = "reticleover"
        TS.Show(string.format("Trade Scout %s. Aim at a guild trader and take a photo of this.\nName: %s\nGuild trader: %s\nLine under the name: %s\nOwner: %s\nRead as: %s", TS.version,
            Name(GetUnitName(tag)), tostring(IsUnitGuildKiosk(tag)), TS.Clean(GetUnitCaption(tag)), tostring(GetUnitGuildKioskOwner(tag)), Spots.Holder(GetUnitCaption(tag)) or "nothing"))
    end))
end

local function EndWalk(text)
    EVENT_MANAGER:UnregisterForUpdate(WALK)
    walk = nil
    if not MapOpen() then SetMapToPlayerLocation() end
    TS.Show(text, 12)
    TS.Say(text)
end

local function Step()
    if MapOpen() or GetInteractionType() ~= INTERACTION_NONE then
        return EndWalk("Stopped reading maps. Type /scout maps again when you are standing still.")
    end
    local done = 0
    while done < A_TICK do
        walk.at = walk.at + 1
        if walk.at > LAST_MAP then
            return EndWalk(string.format("Found %d traders on %d maps. They go to the app with the next send, or now with /scout send.", walk.traders, walk.maps))
        end
        local name, kind = GetMapInfoById(walk.at)
        if name and name ~= "" and (kind == MAPTYPE_SUBZONE or kind == MAPTYPE_ZONE) then
            done = done + 1
            if SetMapToMapId(walk.at) ~= SET_MAP_RESULT_FAILED then
                local n = Spots.ReadMap()
                if n > 0 then walk.maps, walk.traders = walk.maps + 1, walk.traders + n end
            end
        end
    end
    if walk.at - walk.told >= 200 then
        walk.told = walk.at
        TS.Show(string.format("Reading the game's maps, %d%%. Stand still for a moment.", math.floor(walk.at / LAST_MAP * 100)))
    end
end

---Go through every city and zone map once, a few at a time.
function Spots.All()
    if walk then return end
    if TS.Hushed() then return TS.Say("Trade Scout is quiet for now.") end
    if MapOpen() or GetInteractionType() ~= INTERACTION_NONE then return TS.Say("Close the map and leave the trader first.") end
    walk = { at = 0, told = 0, maps = 0, traders = 0 }
    TS.Show("Reading the game's maps. Stand still for a moment.")
    EVENT_MANAGER:RegisterForUpdate(WALK, 100, TS.Guard(function()
        local ok, err = pcall(Step)
        if not ok then
            EVENT_MANAGER:UnregisterForUpdate(WALK)
            walk = nil
            error(err, 0)
        end
    end))
end

function Spots.Register()
    EVENT_MANAGER:RegisterForEvent(TS.name .. "Spot", EVENT_OPEN_TRADING_HOUSE, TS.Guard(function()
        -- a guild's own store at a bank is no trader
        if not IsUnitGuildKiosk("interact") then return end
        local npc = Name(GetUnitName("interact"))
        zo_callLater(TS.Guard(function()
            if GetInteractionType() ~= INTERACTION_TRADINGHOUSE then return end
            local guild = TS.Scan.Trader()
            if Note(npc, guild) then Tell(npc, "Noted: " .. npc .. " is held by " .. guild, 4) end
        end), SETTLE)
    end))
    EVENT_MANAGER:RegisterForEvent(TS.name .. "Look", EVENT_RETICLE_TARGET_CHANGED, TS.Guard(LookAt))
end
