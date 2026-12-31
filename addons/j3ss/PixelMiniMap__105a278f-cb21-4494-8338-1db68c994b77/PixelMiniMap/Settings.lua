-- Pixel Mini Map : every option lives in the game's own Settings > Add-Ons list
local PMM = PixelMiniMap
local S = {}
PMM.Settings = S

local floor = math.floor
local MODES = { "OFF", "UNFOUND", "ALL" }
local function toggle(label, key, help) return { t = "toggle", label = label, key = key, help = help } end
local function range(label, key, lo, hi, step, unit, help) return { t = "range", label = label, key = key, lo = lo, hi = hi, step = step, unit = unit or "", help = help } end
local function pick(label, key, list, help) return { t = "pick", label = label, key = key, list = list, help = help } end
local function colour(label, key, help) return { t = "color", label = label, key = key, help = help or "" } end
local function action(label, button, fn, help) return { t = "action", label = label, button = button, fn = fn, help = help } end
local function pos(label, what, axis, help) return { t = "pos", label = label, what = what, axis = axis, lo = 0, hi = 100, step = 0.5, unit = "%", help = help } end
local function names(list) local o = {} for i, v in ipairs(list) do o[i] = v[1] end return o end

local PAGES = {
    { "LOOK", {
        { t = "index", label = "Quick look", key = "quick", list = names(PMM.QUICK), set = PMM.ApplyQuick, help = "Ready made starting points. Your colours stay as they are." },
        { t = "index", label = "Colour theme", key = "theme", list = names(PMM.THEMES), set = PMM.ApplyTheme, help = "Changes the box and font colours in one go. Fine tune them on the colours page." },
        pick("Shape", "shape", { "SQUARE", "ROUND", "WIDE", "TALL" }, "The shape of the map."),
        range("Map size", "size", 180, 400, 5, "", "Small even steps."),
        range("Space around", "pad", 0, 24, 1, "", "The gap between map and border. Square, wide and tall maps."),
        range("Box solidness", "bgAlpha", 0, 100, 5, "%", "The dark box behind everything. 0 removes it."),
        { t = "index", label = "Map style", key = "mapStyle", list = names(PMM.MAPSTYLES), help = "Recolours the map picture. My tint uses the map tint colour." },
        range("Map brightness", "mapBright", 40, 160, 5, "%", "Makes the map picture lighter or darker."),
        range("Map solidness", "mapAlpha", 0, 100, 5, "%", "Turn down to see the game through the map."),
        pick("Font edge", "font", { "OUTLINE", "SHADOW", "PLAIN" }, "What sits behind the letters. Its colour is on the colours page."),
    } },
    { "BORDER", {
        pick("Border style", "style", { "PIXEL", "DOUBLE", "THIN", "DASHED", "GLOW", "SOFT", "NONE" }, "Soft has no line, the box fades out. None removes the border."),
        range("Thickness", "border", 1, 5, 1, "", "How thick the line is."),
        range("Border solidness", "borderAlpha", 0, 100, 5, "%", "Makes the line see-through."),
        toggle("Black edge", "outline", "The dark line around pixel and double borders."),
        pick("Corners", "cornerStyle", { "PIXEL", "LONG", "DOTS", "NONE" }, "The corner pieces. Not on round maps."),
        pick("Border effect", "borderFx", { "NONE", "PULSE", "RAINBOW" }, "A gentle beat or slowly changing colours."),
        range("Soft edge size", "soft", 8, 60, 2, "", "How far the soft and glow styles spread."),
        range("Map edge fade", "edgeFade", 0, 50, 5, "%", "The map picture melts away at its edges. 0 keeps them sharp."),
        toggle("Lines by the words", "lines", "The thin lines under the title and over the bottom line."),
        range("Fade time", "fadeIn", 0, 4, 0.25, "S", "How slowly the map fades in and out. 0 is instant."),
        range("When standing still", "stillAlpha", 0, 100, 5, "%", "Lower this and the map fades away while you stand, then back as you move."),
        range("Still for", "stillWait", 1, 20, 1, "S", "How long you stand before it fades."),
        range("In combat", "combatAlpha", 0, 100, 5, "%", "How solid the map is while you fight."),
    } },
    { "TITLE", {
        toggle("Title", "title", "The name on the map."),
        pick("Title says", "titleMode", { "PLACE", "ZONE", "MY WORDS" }, "The spot you are in, the whole zone, or your own words."),
        { t = "edit", label = "My words", key = "titleText", help = "Used when the title says my words. Up to 24 letters." },
        pick("Title place", "titlePos", { "ABOVE", "INSIDE", "BELOW" }, "Where the title sits."),
        pick("Title side", "titleAlign", { "LEFT", "CENTRE", "RIGHT" }, "Which side the title leans to."),
        range("Title size", "titlePx", 1.5, 3, 0.1, "", "Just the title."),
        pick("Title effect", "titleFx", { "NONE", "RAINBOW", "WAVE", "SHINE", "PULSE" }, "Moving letters."),
        pick("Title trim", "titleDecor", { "NONE", "- X -", "* X *", "[ X ]", "< X >", "= X =" }, "Little marks either side."),
        toggle("Bottom line", "footer", "The line under the map."),
        range("Bottom text size", "footPx", 1.5, 3, 0.1, "", "Just the bottom line."),
    } },
    { "MAP", {
        toggle("Show mini map", "enabled", "Also works with /pixelmap toggle."),
        toggle("Turn with camera", "rotate", "On: Ahead is always up. Off: North is always up."),
        toggle("Keep the map sharp", "sharp", "Stops the map zooming in so far that the picture turns blurry."),
        range("Zoom on foot", "zoom", 60, 1200, 20, "M", "How many metres fit across the map. Lower is closer."),
        range("Zoom on mount", "zoomMount", 60, 1200, 20, "M", "Zooms out by itself while you ride."),
        range("Zoom in Cyrodiil", "zoomWar", 200, 3000, 50, "m", "Wider, so you can see the keeps around you."),
        toggle("Smooth zoom", "zoomSmooth", "Glides between zooms instead of jumping."),
        range("Arrow size", "arrowSize", 70, 150, 5, "%", "Your own arrow."),
        toggle("Hide in combat", "hideCombat", "The map comes back when the fight ends."),
    } },
    { "SHOW", {
        toggle("Nearby notifications", "nearby", "Off hides every pop up blurb. Also /pixelmap alerts."),
        toggle("Location name", "title", "The name of the place on the map box."),
        toggle("All map icons", "icons", "Off hides every icon on the map at once. Your arrow and the N stay."),
        toggle("Coordinates", "coords", "The numbers on the bottom line."),
        toggle("Skyshard count", "countShards", "The skyshard icon and numbers on the bottom line."),
        toggle("Places count", "countPlaces", "The marker icon and numbers on the bottom line."),
        toggle("Clock", "clock", "Real time on the bottom line."),
        toggle("North marker", "north", "The little N on the edge."),
        toggle("View cone", "cone", "Shows where the camera is looking."),
        pick("Skyshards", "shards", MODES, "Off hides them. Unfound shows only what you still need."),
        pick("Lorebooks", "books", MODES, "Needs the free LoreBooks add-on for book locations."),
        pick("Wayshrines", "shrines", MODES, "Coloured: Still to find. Grey: Found."),
        pick("Delves + dungeons", "dungeons", MODES, "Coloured: Still to find. Grey: Found."),
        pick("World bosses", "bosses", MODES, "Coloured: Still to find. Grey: Found."),
        pick("World events", "events", MODES, "Dolmens and the like."),
        pick("Other places", "places", MODES, "Towns, mundus stones, crafting sites and sights."),
        toggle("Shops + services", "shops", "Banks, merchants, stables and so on."),
        toggle("Tracked quest", "quest", "Where your tracked quest points."),
        toggle("Group members", "group", "The leader gets a crown."),
        toggle("Waypoint + rally", "waypoint", "Markers you set on the big map."),
        toggle("Keeps, resources + towns", "keeps", "Keeps, outposts and resources in alliance colours."),
        toggle("Show when a keep is flagged", "flagged", "A burst beats behind any keep, outpost, resource or town that is under attack."),
        toggle("Hammer (Volendrung)", "hammer", "In the colour of the alliance holding it, whenever the game shows it on the map."),
        toggle("Point to a far away hammer", "hammerEdge", "On: the hammer waits on the edge of the map to show its direction. Off: it only shows when it is in range."),
        toggle("Forward camps", "camps", "Your tent icon, in the colour of the alliance that placed it."),
        toggle("Forward camp range", "campRange", "The exact range ESO gives for each camp. Brighter while you stand inside it."),
        toggle("Fights", "fights", "Crossed swords where players are dying. Two swords for two alliances, three when all three are there."),
        pick("Fight swords", "fightArt", { "ESO", "PIXEL" }, "ESO: the same swords as the big map. Pixel: drawn to match this map, each sword in its alliance colour."),
        range("Fight sword size", "fightSize", 70, 180, 5, "%", "Bigger fights always show bigger swords."),
        range("Cyrodiil icon size", "keepSize", 70, 160, 5, "%", "Keeps, outposts, resources, towns, camps and the hammer."),
        toggle("Stick to the edge", "edge", "Quest, group and waypoints wait on the edge when far away."),
        range("Icon size", "pinSize", 70, 150, 5, "%", "All icons on the map."),
        toggle("Use game icons", "gameIcons", "Swaps the pixel icons for the normal ESO ones, in Cyrodiil too. Places you have not found keep a pixel icon, because the game has no picture for them yet."),
    } },
    { "NEARBY", {
        toggle("Notifications", "nearby", "Pops up when something you have not found is close. Off hides them all."),
        toggle("Found! Message", "nFound", "The short cheer when you reach it."),
        toggle("Skyshards", "nShards", "Tell me about skyshards."),
        toggle("Lorebooks", "nBooks", "Needs the free LoreBooks add-on for book locations."),
        toggle("Places", "nPlaces", "Tell me about undiscovered places."),
        toggle("Wayshrines", "nShrines", "Tell me about wayshrines."),
        toggle("Delves + dungeons", "nDungeons", "Tell me about delves and dungeons."),
        toggle("World bosses", "nBosses", "Tell me about world bosses."),
        toggle("World events", "nEvents", "Tell me about dolmens and the like."),
        range("How close", "nRange", 30, 400, 10, "M", "How near it must be before the box pops up."),
        range("Stays for", "nTime", 3, 30, 1, "S", "How long the box stays on screen."),
        toggle("Stay while near", "nStay", "Keeps the box up until you find it or walk away."),
        range("Repeat after", "nRepeat", 1, 60, 1, " MIN", "How soon the same thing may pop up again."),
        toggle("Blurb", "nHint", "The short hint under the name."),
        toggle("Arrow", "nArrow", "Points the way from where you are looking."),
        pick("Box border", "nStyle", { "SAME", "PIXEL", "DOUBLE", "THIN", "DASHED", "GLOW", "SOFT", "NONE" }, "Same follows the map's border style."),
        range("Box solidness", "nBgAlpha", 0, 100, 5, "%", "Turn down for a see-through box."),
        pick("Title words", "nWords", { "NEARBY", "SPOTTED!", "FIND THE", "NAME ONLY" }, "How the top line is worded."),
        pick("Title colour", "nTitleColor", { "BY TYPE", "MY COLOUR" }, "By type matches the icon. My colour uses nearby title on the colours page."),
        pick("Title effect", "nTitleFx", { "NONE", "RAINBOW", "WAVE", "SHINE", "PULSE" }, "Moving letters."),
        toggle("Closeness bar", "nBar", "Fills up as you get nearer."),
        toggle("Pulse on map", "nPulse", "The icon beats on the map while the box is up."),
        toggle("Sound", "nSound", "A small chime when the box opens."),
        toggle("Show in combat", "nCombat", "Off keeps fights clear."),
        pick("Movement", "nAnim", { "SLIDE", "FADE", "BOUNCE", "NONE" }, "How the box arrives."),
        range("Box text size", "nPx", 1.5, 3, 0.1, "", "Words and icon in the box."),
        range("Box width", "nWidth", 260, 520, 10, "", "Wider boxes fit longer hints."),
    } },
    { "COLOURS", {
        colour("Title font", "title"), colour("Count font", "text"), colour("Coords + clock font", "coords"), colour("Font edge", "edge", "The outline or shadow behind every letter."),
        colour("Border", "border"), colour("Corners + north", "corner"), colour("Lines by the words", "line"), colour("Box", "bg"),
        colour("Map tint", "mapTint", "Used when map style is set to my tint."), colour("My arrow", "arrow"), colour("View cone", "cone"),
        colour("Nearby title font", "nTitle", "Used when the nearby title colour is set to my colour."), colour("Nearby name font", "nName"), colour("Nearby blurb font", "blurbText"), colour("Nearby distance font", "nDist"),
        colour("Nearby border", "blurb"), colour("Nearby box", "blurbBg"), colour("Closeness bar", "bar"),
        colour("Skyshards", "shard"), colour("Lorebooks", "book"), colour("Wayshrines", "shrine"), colour("Delves + dungeons", "dungeon"),
        colour("World bosses", "boss"), colour("World events", "event"), colour("Other places", "place"), colour("Already found", "found"),
        colour("Flagged burst", "flagged"), colour("Quest", "quest"), colour("Group", "group"), colour("Group leader", "leader"), colour("Waypoint", "waypoint"),
    } },
    { "PLACE + SAVE", {
        pos("Map: left to right", "map", 1, "0 is the left side of the screen, 100 is the right."),
        pos("Map: top to bottom", "map", 2, "0 is the top of the screen, 100 is the bottom."),
        pos("Nearby box: left to right", "box", 1, "0 is the left side of the screen, 100 is the right."),
        pos("Nearby box: top to bottom", "box", 2, "0 is the top of the screen, 100 is the bottom."),
        toggle("Show the map while I change settings", "peek", "The map appears for a few seconds beside this list so you can see each change."),
        { t = "index", label = "Save slot", key = "slot", list = { "LOOK 1", "LOOK 2", "LOOK 3" }, help = "Pick a slot, then save or load it." },
        action("Save this look", "Save", function() PMM.SaveLook() return "Saved in look " .. PMM.sv.slot .. "." end, "Keeps every colour and setting, but not where things sit."),
        action("Load this look", "Load", function() return PMM.LoadLook() and "Look " .. PMM.sv.slot .. " is back." or "Nothing is saved in look " .. PMM.sv.slot .. " yet." end, "Brings back what you saved in this slot."),
    } },
}
S.PAGES = PAGES

---------------------------------------------------------------- where things sit, as 0 to 100
function S.GetPos(row)
    local gw, gh = GuiRoot:GetDimensions()
    local at, room
    if row.what == "map" then
        at = row.axis == 1 and PMM.sv.x or PMM.sv.y
        room = row.axis == 1 and gw - PMM.Map.totalW or gh - PMM.Map.totalH
    else
        local x, y, w, h = PMM.Nearby.Home()
        at = row.axis == 1 and x or y
        room = row.axis == 1 and gw - w or gh - h
    end
    return zo_clamp(floor(at / math.max(1, room) * 200 + 0.5) / 2, 0, 100)
end
function S.SetPos(row, v)
    local gw, gh = GuiRoot:GetDimensions()
    if row.what == "map" then
        if row.axis == 1 then PMM.sv.x = (gw - PMM.Map.totalW) * v / 100 else PMM.sv.y = (gh - PMM.Map.totalH) * v / 100 end
    else
        local x, y, w, h = PMM.Nearby.Home()
        PMM.sv.nx, PMM.sv.ny = x, y
        if row.axis == 1 then PMM.sv.nx = (gw - w) * v / 100 else PMM.sv.ny = (gh - h) * v / 100 end
    end
end

---------------------------------------------------------------- applying changes
-- Many changes at once (a slider being held, a reset) become a single redraw.
local waiting, peekKind
local function Apply()
    waiting = false
    local ok, err = pcall(function()
        PMM.Fire("layout")
        PMM.Fire("data")
        if PMM.sv.peek then PMM.Map.Peek(peekKind) end
    end)
    if not ok then d("Pixel Mini Map: " .. tostring(err)) end
end
function S.Changed(kind)
    peekKind = kind
    if waiting then return end
    waiting = true
    zo_callLater(Apply, 60)
end

---------------------------------------------------------------- hand the options to the settings list
local function Nice(s)
    if s == "ESO" then return s end
    s = zo_strlower(s)
    return (s:gsub("^%l", string.upper))
end

local function Convert(lib, row, page)
    local kind = (page == "NEARBY" or row.what == "box" or (row.t == "color" and S.NEARKEY[row.key])) and "box" or row.what == "map" and "place" or "map"
    local def = PMM.defaults[row.key or ""]
    local o = { label = row.label, tooltip = row.help ~= "" and row.help or nil }
    local function changed() S.Changed(kind) end
    if row.t == "toggle" then
        o.type, o.default = lib.ST_CHECKBOX, def
        o.getFunction = function() return PMM.sv[row.key] end
        o.setFunction = function(v) PMM.sv[row.key] = v changed() end
    elseif row.t == "range" or row.t == "pos" then
        o.type, o.min, o.max, o.step, o.unit = lib.ST_SLIDER, row.lo, row.hi, row.step, row.unit
        o.format = row.step >= 1 and "%.0f" or row.step == 0.25 and "%.2f" or "%.1f"
        if row.t == "pos" then
            local gw, gh = GuiRoot:GetDimensions()
            local x, y, w, h = PMM.defaults.x, PMM.defaults.y, PMM.Map.totalW, PMM.Map.totalH
            if row.what == "box" then
                x, y = PMM.Nearby.Default()
                w, h = select(3, PMM.Nearby.Home())
            end
            local v = row.axis == 1 and x / (gw - w) or y / (gh - h)
            o.default = zo_clamp(floor(v * 200 + 0.5) / 2, 0, 100)
            o.getFunction = function() return S.GetPos(row) end
            o.setFunction = function(v) S.SetPos(row, v) changed() end
        else
            o.default = def
            o.getFunction = function() return PMM.sv[row.key] end
            o.setFunction = function(v) PMM.sv[row.key] = v changed() end
        end
    elseif row.t == "pick" or row.t == "index" then
        local items, label = {}, {}
        for i, v in ipairs(row.list) do
            local data = row.t == "index" and i or v
            items[i] = { name = Nice(v), data = data }
            label[data] = items[i].name
        end
        o.type, o.items, o.default = lib.ST_DROPDOWN, items, label[def]
        o.getFunction = function() return label[PMM.sv[row.key]] or items[1].name end
        o.setFunction = function(_, name, item)
            local data = type(item) == "table" and item.data or item
            if label[data] == nil then
                for _, it in ipairs(items) do if it.name == name then data = it.data end end
            end
            if data == nil or data == PMM.sv[row.key] then return end
            if row.set then row.set(data) else PMM.sv[row.key] = data end
            changed()
        end
    elseif row.t == "color" then
        o.type, o.default = lib.ST_COLOR, { unpack(PMM.defaults.colors[row.key]) }
        o.getFunction = function() return PMM.Color(row.key) end
        o.setFunction = function(r, g, b, a) PMM.sv.colors[row.key] = { r, g, b, a or 1 } changed() end
    elseif row.t == "edit" then
        o.type, o.default, o.maxChars = lib.ST_EDIT, def, 24
        o.getFunction = function() return PMM.sv[row.key] end
        o.setFunction = function(v) PMM.sv[row.key] = v ~= "" and v or " " changed() end
    elseif row.t == "action" then
        o.type, o.buttonText = lib.ST_BUTTON, row.button
        o.clickHandler = function() d("Pixel Mini Map: " .. row.fn()) changed() end
    end
    return o
end

S.NEARKEY = { nTitle = true, nName = true, blurbText = true, nDist = true, blurb = true, blurbBg = true, bar = true }

-- three short lists instead of one very long one
local GROUPS = {
    { "Pixel Mini Map", { "SHOW", "MAP", "PLACE + SAVE", "LOOK", "BORDER", "TITLE" } },
    { "Pixel Mini Map: Nearby box", { "NEARBY" } },
    { "Pixel Mini Map: Colours", { "COLOURS" } },
}
local HEAD = { SHOW = "Show and hide", MAP = "Map", ["PLACE + SAVE"] = "Place on screen and saved looks", LOOK = "Look", BORDER = "Border and fades", TITLE = "Title and bottom line",
    NEARBY = "Nearby box", COLOURS = "Colours" }

function S.Init()
    local lib = LibHarvensAddonSettings
    S.ready = type(lib) == "table" and lib.AddAddon ~= nil
    if not S.ready then return end
    local byName = {}
    for _, p in ipairs(PAGES) do byName[p[1]] = p[2] end
    for _, g in ipairs(GROUPS) do
        local panel = lib:AddAddon(g[1], { allowDefaults = true, allowRefresh = true })
        if panel then
            for _, page in ipairs(g[2]) do
                panel:AddSetting({ type = lib.ST_SECTION, label = HEAD[page] })
                for _, row in ipairs(byName[page]) do panel:AddSetting(Convert(lib, row, page)) end
            end
        end
    end
end

function PMM.Help()
    if S.ready then d("Pixel Mini Map: open Settings, then Add-Ons, then Pixel Mini Map.")
    else d("Pixel Mini Map: to change settings, install the free add-on LibVotans (on PC: LibHarvensAddonSettings).") end
    d("Chat shortcuts: /pixelmap toggle, alerts, rotate, in, out, reset, title Your Words")
end
