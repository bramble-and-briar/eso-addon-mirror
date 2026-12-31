-- Pixel Mini Map : settings, shared helpers, start-up
PixelMiniMap = { name = "PixelMiniMap", version = "2.4.0" }
local PMM = PixelMiniMap

-- Colours are { r, g, b, a } in 0..1
local function hex(h, a)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a or 1 }
end
PMM.Hex = hex

PMM.THEMES = {
    { "CYRO",     { border = "7E6BB0", corner = "FFC861", bg = "20232D", title = "FFD257", text = "F4EEDC", blurb = "7E6BB0" } },
    { "GOLD",     { border = "C79A3A", corner = "FFF0B8", bg = "221C14", title = "FFD257", text = "FFF3D6", blurb = "C79A3A", bar = "E0B04A" } },
    { "MINT",     { border = "4FA88A", corner = "C8FFE0", bg = "16241F", title = "8CF5C6", text = "E9FFF5", blurb = "4FA88A", bar = "5CCBA3" } },
    { "BUBBLEGUM",{ border = "D977B4", corner = "FFE08A", bg = "2A1B2A", title = "FF9BD5", text = "FFF0FA", blurb = "D977B4", bar = "FF8AC8" } },
    { "ICE",      { border = "5B93D6", corner = "D6F1FF", bg = "162030", title = "8FD0FF", text = "EEF8FF", blurb = "5B93D6", bar = "6FAEF2" } },
    { "EMBER",    { border = "C4503C", corner = "FFB84D", bg = "261614", title = "FF9A5C", text = "FFEFE6", blurb = "C4503C", bar = "E8644A" } },
    { "MONO",     { border = "8A8F9C", corner = "FFFFFF", bg = "181A20", title = "FFFFFF", text = "D9DCE4", blurb = "8A8F9C", bar = "B4B9C6" } },
    { "LAVENDER", { border = "A98BE0", corner = "F3E6FF", bg = "241D33", title = "D9BFFF", text = "F6F0FF", blurb = "A98BE0", bar = "C9A2FF" } },
    { "ROSE", { border = "D98295", corner = "FFE3E0", bg = "2B1A21", title = "FFB3C1", text = "FFF1F2", blurb = "D98295", bar = "FF8FA8" } },
    { "PEACH", { border = "F0A07A", corner = "FFF0D6", bg = "2C1F1C", title = "FFC9A3", text = "FFF5EC", blurb = "F0A07A", bar = "FFA97D" } },
    { "CANDY", { border = "6FD3E8", corner = "FFB3E6", bg = "241C33", title = "FFA3DC", text = "F3FBFF", blurb = "6FD3E8", bar = "FF8AD4" } },
    { "OCEAN", { border = "2F9FB3", corner = "A8F5EE", bg = "0F2230", title = "62DDE8", text = "E3FAFF", blurb = "2F9FB3", bar = "37C3D6" } },
    { "FOREST", { border = "6E9B4E", corner = "E5D38A", bg = "182018", title = "BFE07A", text = "F2F6E2", blurb = "6E9B4E", bar = "8CC25A" } },
    { "AUTUMN", { border = "B8692E", corner = "F5C45E", bg = "261A14", title = "F2A541", text = "FBEBD3", blurb = "B8692E", bar = "DB7F35" } },
    { "SUNSET", { border = "E0607E", corner = "FFC46B", bg = "2A1830", title = "FF9F6B", text = "FFEFE3", blurb = "E0607E", bar = "FF6F91" } },
    { "GALAXY", { border = "5D5FD6", corner = "F29BFF", bg = "12122B", title = "A9A6FF", text = "ECEBFF", blurb = "5D5FD6", bar = "8A6BFF" } },
    { "AURORA", { border = "3FBF9A", corner = "B69CFF", bg = "131D30", title = "7DF0C0", text = "E8FFF6", blurb = "3FBF9A", bar = "9C8BFF" } },
    { "NEON", { border = "FF3FA4", corner = "3FF5E8", bg = "14101F", title = "3FF5E8", text = "FFFFFF", blurb = "FF3FA4", bar = "FF3FA4" } },
    { "TOXIC", { border = "8FD12E", corner = "F2FF7A", bg = "171C12", title = "C6FF4A", text = "F4FFE0", blurb = "8FD12E", bar = "A4E83A" } },
    { "BLOOD", { border = "9E1F2F", corner = "E8A0A0", bg = "1C0F12", title = "FF5B6A", text = "FBE6E6", blurb = "9E1F2F", bar = "D42B41" } },
    { "SHADOW", { border = "4A4460", corner = "9A8FC0", bg = "121118", title = "B7AEDB", text = "DAD6E8", blurb = "4A4460", bar = "6F64A0" } },
    { "ROYAL", { border = "3F62C9", corner = "FFD257", bg = "161B33", title = "FFD257", text = "F0F3FF", blurb = "3F62C9", bar = "5C82F0" } },
    { "COFFEE", { border = "8E6B4C", corner = "E9CFA6", bg = "221A15", title = "E3BC8A", text = "F7EBDD", blurb = "8E6B4C", bar = "B98A5E" } },
    { "PARCHMENT", { border = "8A6A3C", corner = "5B3F1E", bg = "E6D3A6", title = "6B3A1A", text = "4A3320", blurb = "8A6A3C", bar = "A9702F", edge = "E6D3A6" } },
    { "SNOW", { border = "9DB2CC", corner = "5E7FB0", bg = "EEF3F9", title = "2F5C96", text = "2B3A50", blurb = "9DB2CC", bar = "6D9BD8", edge = "EEF3F9" } },
    { "HANDHELD", { border = "5E7A2A", corner = "2E4417", bg = "B5C46A", title = "2E4417", text = "2B3B16", blurb = "5E7A2A", bar = "5E7A2A", edge = "B5C46A" } },
}

-- Desaturation, tint: how the game's own map picture is recoloured
PMM.MAPSTYLES = {
    { "RETRO",      0.35, "F2E2C4" },
    { "FULL COLOUR",0.00, "FFFFFF" },
    { "NIGHT",      0.60, "8FA6E8" },
    { "PARCHMENT",  1.00, "F5D9A0" },
    { "HANDHELD",   1.00, "A9D65A" },
    { "PURPLE",     0.90, "C3A3F5" },
    { "GREY",       1.00, "E0E0E0" },
    { "MY TINT",    1.00, nil },            -- uses the MAP TINT colour
}

-- One press looks. Each only changes the shape of things, never your colours.
PMM.QUICK = {
    { "CLASSIC",         { shape = "SQUARE", style = "PIXEL", border = 2, borderAlpha = 100, outline = true, cornerStyle = "PIXEL", borderFx = "NONE", lines = true, edgeFade = 0, bgAlpha = 90, pad = 8, titlePos = "ABOVE", footer = true } },
    { "BORDERLESS FADE", { shape = "SQUARE", style = "NONE", cornerStyle = "NONE", borderFx = "NONE", lines = false, edgeFade = 40, bgAlpha = 0, pad = 0, titlePos = "ABOVE", footer = true } },
    { "SOFT CLOUD",      { shape = "SQUARE", style = "SOFT", soft = 40, cornerStyle = "NONE", borderFx = "NONE", lines = false, edgeFade = 25, bgAlpha = 70, pad = 4, titlePos = "ABOVE", footer = true } },
    { "THIN AND CLEAN",  { shape = "SQUARE", style = "THIN", border = 1, borderAlpha = 100, cornerStyle = "NONE", borderFx = "NONE", lines = false, edgeFade = 0, bgAlpha = 0, pad = 0, titlePos = "INSIDE", footer = false } },
    { "NEON",            { shape = "SQUARE", style = "GLOW", border = 2, soft = 30, borderAlpha = 100, cornerStyle = "NONE", borderFx = "PULSE", lines = true, edgeFade = 0, bgAlpha = 95, pad = 8, titlePos = "ABOVE", footer = true } },
    { "ROUND",           { shape = "ROUND", style = "PIXEL", border = 2, borderAlpha = 100, borderFx = "NONE", edgeFade = 0, bgAlpha = 90, titlePos = "ABOVE", footer = true } },
    { "ROUND FADE",      { shape = "ROUND", style = "SOFT", soft = 30, borderFx = "NONE", edgeFade = 35, bgAlpha = 80, titlePos = "BELOW", footer = true } },
    { "ARCADE",          { shape = "WIDE", style = "DOUBLE", border = 2, borderAlpha = 100, outline = true, cornerStyle = "LONG", borderFx = "RAINBOW", lines = true, edgeFade = 0, bgAlpha = 100, pad = 10, titlePos = "ABOVE", footer = true } },
}

PMM.defaults = {
    enabled = true,
    -- look
    quick = 1, theme = 1, shape = "SQUARE", size = 260, pad = 8, bgAlpha = 90,
    mapStyle = 2, mapBright = 100, mapAlpha = 100, font = "OUTLINE",
    -- border and fades
    style = "PIXEL", border = 2, borderAlpha = 100, outline = true, cornerStyle = "PIXEL", borderFx = "NONE", lines = true,
    edgeFade = 0, soft = 24, fadeIn = 1, stillAlpha = 100, stillWait = 3, combatAlpha = 100,
    -- words
    titleText = "MY MAP", titlePos = "ABOVE", titleAlign = "CENTRE", titlePx = 2, titleFx = "NONE", titleDecor = "NONE", footPx = 2,
    slot = 1, looks = {}, peek = true, made = 2,
    -- map
    rotate = false, zoom = 400, zoomMount = 600, zoomWar = 1200, sharp = true, zoomSmooth = true, cone = false, north = true, arrowSize = 100,
    title = true, titleMode = "PLACE", footer = true, coords = true, countShards = true, countPlaces = true, clock = false, hideCombat = false,
    -- pins: OFF / UNFOUND / ALL
    icons = true, pinSize = 100, keepSize = 100, flagged = true, hammer = true, hammerEdge = false, camps = true, campRange = true, fights = true, fightArt = "ESO", fightSize = 100, gameIcons = false,
    shards = "UNFOUND", books = "UNFOUND", shrines = "ALL", dungeons = "ALL", bosses = "ALL", events = "ALL", places = "ALL",
    shops = true, quest = true, group = true, waypoint = true, keeps = true, edge = true,
    -- nearby alerts
    nearby = true, nFound = true, nEvents = true, nPlaces = true, nShrines = true, nDungeons = true, nBosses = true, nShards = true, nBooks = true,
    nRange = 120, nTime = 8, nStay = false, nHint = true, nArrow = true, nBar = true, nSound = true, nPulse = true,
    nCombat = false, nPx = 2, nWidth = 360, nAnim = "SLIDE", nRepeat = 5,
    nStyle = "SAME", nBgAlpha = 90, nTitleColor = "BY TYPE", nTitleFx = "NONE", nWords = "NEARBY",
    -- place on screen (top left corner, nil = default)
    x = 40, y = 60, nx = false, ny = false,
    colors = {
        border = hex("7E6BB0"), corner = hex("FFC861"), bg = hex("20232D"), title = hex("FFD257"), text = hex("F4EEDC"),
        arrow = hex("FFFFFF"), cone = hex("FFE9A8", 0.6),
        flagged = hex("FFFFFF"), shard = hex("7FD8FF"), book = hex("FFB347"), shrine = hex("8CF5C6"), dungeon = hex("C79BFF"), boss = hex("FF6B8E"),
        event = hex("FF8A5C"), place = hex("FFE27A"), found = hex("A9ADBA"), quest = hex("FFFFFF"),
        group = hex("6FE38A"), leader = hex("FFD257"), waypoint = hex("FF7BD0"), shop = hex("E4D3A8"),
        coords = hex("FFD257"), line = hex("7E6BB0"), edge = hex("000000"), mapTint = hex("FFB8E0"),
        blurbBg = hex("20232D"), nTitle = hex("FFD257"), nName = hex("F4EEDC"), nDist = hex("FFD257"),
        blurb = hex("7E6BB0"), blurbText = hex("C9C6D8"), bar = hex("B784FF"),
    },
}

-- Alliance colours are fixed so they always read as the right side.
PMM.ALLIANCE = {}

---------------------------------------------------------------- helpers
function PMM.Color(key)
    local c = PMM.sv.colors[key]
    return c[1], c[2], c[3], c[4] or 1
end

function PMM.Clean(s)
    if not s or s == "" then return "" end
    return zo_strformat("<<C:1>>", s)
end

function PMM.CopyTable(t)
    local o = {}
    for k, v in pairs(t) do o[k] = type(v) == "table" and PMM.CopyTable(v) or v end
    return o
end

local listeners = {}
function PMM.On(what, fn)
    listeners[what] = listeners[what] or {}
    table.insert(listeners[what], fn)
end
function PMM.Fire(what, ...)
    for _, fn in ipairs(listeners[what] or {}) do fn(...) end
end

function PMM.ApplyTheme(i)
    local t = PMM.THEMES[i]
    if not t then return end
    PMM.sv.theme = i
    local c = PMM.sv.colors
    c.bar, c.edge = hex("B784FF"), hex("000000")            -- themes may bring their own
    c.blurbText = hex(t[2].text)
    for k, h in pairs(t[2]) do c[k] = hex(h) end
    -- the smaller parts follow the theme until you change them one by one
    c.line, c.coords, c.nName, c.nDist, c.nTitle, c.blurbBg = hex(t[2].border), hex(t[2].title), hex(t[2].text), hex(t[2].title), hex(t[2].title), hex(t[2].bg)
end

function PMM.ApplyQuick(i)
    if not PMM.QUICK[i] then return end
    PMM.sv.quick = i
    for k, v in pairs(PMM.QUICK[i][2]) do PMM.sv[k] = v end
end

-- Three saved looks. Everything is kept except where things sit on screen.
local NOT_SAVED = { x = true, y = true, nx = true, ny = true, looks = true, slot = true, enabled = true, peek = true, made = true }
function PMM.SaveLook()
    local o = {}
    for k in pairs(PMM.defaults) do
        local v = PMM.sv[k]
        if not NOT_SAVED[k] then o[k] = type(v) == "table" and PMM.CopyTable(v) or v end
    end
    PMM.sv.looks[PMM.sv.slot] = o
end
function PMM.LoadLook()
    local o = PMM.sv.looks[PMM.sv.slot]
    if not o then return false end
    for k, v in pairs(PMM.CopyTable(o)) do PMM.sv[k] = v end
    PMM.Fire("layout")
    PMM.Fire("data")
    return true
end

function PMM.Hue(h)
    local function f(n)
        local k = (n + h * 6) % 6
        return 1 - 0.55 * math.max(0, math.min(k, 4 - k, 1))
    end
    return f(5), f(3), f(1)
end

function PMM.Reset()
    local d = PMM.CopyTable(PMM.defaults)
    d.looks = PMM.sv.looks                       -- saved looks survive a reset
    for k, v in pairs(d) do PMM.sv[k] = v end
    PMM.Fire("layout")
    PMM.Fire("data")
end

---------------------------------------------------------------- quick actions
function PMM.ToggleMap()
    PMM.sv.enabled = not PMM.sv.enabled
    PMM.Fire("layout")
end
function PMM.ToggleRotate()
    PMM.sv.rotate = not PMM.sv.rotate
    PMM.Fire("layout")
end
function PMM.Zoom(dir)
    local key = PMM.Data.war and "zoomWar" or IsMounted() and "zoomMount" or "zoom"
    PMM.sv[key] = zo_clamp(PMM.sv[key] + dir * (PMM.Data.war and 100 or 40), 60, PMM.Data.war and 3000 or 1200)
    PMM.Fire("hot")
end
function PMM.ToggleNearby()
    PMM.sv.nearby = not PMM.sv.nearby
    PMM.Fire("layout")
    d("Pixel Mini Map: nearby notifications " .. (PMM.sv.nearby and "on" or "off"))
end

---------------------------------------------------------------- start-up
local function Slash(arg)
    local words = (arg or ""):match("^[Tt][Ii][Tt][Ll][Ee]%s+(.+)$")
    if words then
        PMM.sv.titleText, PMM.sv.titleMode, PMM.sv.title = words, "MY WORDS", true
        PMM.Fire("layout")
        return
    end
    arg = zo_strlower(arg or "")
    if arg == "toggle" then PMM.ToggleMap()
    elseif arg == "alerts" then PMM.ToggleNearby()
    elseif arg == "rotate" then PMM.ToggleRotate()
    elseif arg == "in" then PMM.Zoom(-1)
    elseif arg == "out" then PMM.Zoom(1)
    elseif arg == "reset" then PMM.Reset()
    else PMM.Help() end
end

local function OnLoaded(_, addon)
    if addon ~= PMM.name then return end
    EVENT_MANAGER:UnregisterForEvent(PMM.name, EVENT_ADD_ON_LOADED)

    PMM.sv = ZO_SavedVars:NewAccountWide("PixelMiniMapSV", 1, nil, PMM.defaults)
    if PMM.sv.made ~= 3 then            -- first start of version 2: a clear map
        PMM.sv.made = 3
        if PMM.sv.mapStyle == 1 then PMM.sv.mapStyle = 2 end
        PMM.sv.cone, PMM.sv.grid, PMM.sv.gridSize = false, nil, nil
        PMM.sv.zoom, PMM.sv.zoomMount = math.max(PMM.sv.zoom, 400), math.max(PMM.sv.zoomMount, 600)
    end
    if PMM.sv.counts == false then                         -- one switch before 1.2, two now
        PMM.sv.countShards, PMM.sv.countPlaces, PMM.sv.counts = false, false, nil
    end
    for k, v in pairs(PMM.defaults.colors) do              -- colours added in newer versions
        if not PMM.sv.colors[k] then PMM.sv.colors[k] = PMM.CopyTable(v) end
    end
    PMM.ALLIANCE = {
        [ALLIANCE_ALDMERI_DOMINION] = hex("FFD257"),
        [ALLIANCE_EBONHEART_PACT] = hex("FF5B4A"),
        [ALLIANCE_DAGGERFALL_COVENANT] = hex("5BA8FF"),
    }

    ZO_CreateStringId("SI_PIXELMINIMAP_CATEGORY", "Pixel Mini Map")
    ZO_CreateStringId("SI_BINDING_NAME_PIXELMINIMAP_TOGGLE", "Show or hide map")
    ZO_CreateStringId("SI_BINDING_NAME_PIXELMINIMAP_ZOOM_IN", "Zoom in")
    ZO_CreateStringId("SI_BINDING_NAME_PIXELMINIMAP_ZOOM_OUT", "Zoom out")
    ZO_CreateStringId("SI_BINDING_NAME_PIXELMINIMAP_ALERTS", "Nearby notifications on or off")
    ZO_CreateStringId("SI_BINDING_NAME_PIXELMINIMAP_ROTATE", "Turn map with camera on or off")

    PMM.Map.Init()
    PMM.Nearby.Init()
    PMM.Data.Init()
    PMM.Map.Layout()
    PMM.Settings.Init()

    SLASH_COMMANDS["/pixelmap"] = Slash
    SLASH_COMMANDS["/pmap"] = Slash
end
EVENT_MANAGER:RegisterForEvent(PMM.name, EVENT_ADD_ON_LOADED, OnLoaded)
