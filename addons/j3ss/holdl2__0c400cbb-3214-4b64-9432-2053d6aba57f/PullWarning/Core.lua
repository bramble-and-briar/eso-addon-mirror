-- Pull Warning: shared table, saved settings and defaults.
-- Console rule: saved numbers must be whole, so sizes are saved as percentages.
PullWarning = { name = "PullWarning" }
local PW = PullWarning

-- Things you can move on screen, in panel order.
PW.ELEMENTS = {
    { key = "warning",  name = "Pull warning",          x = 0,    y = -180, sample = "HOLD BLOCK",     sub = "Rush Of Agony Incoming", color = "roa" },
    { key = "blocking", name = "Blocking indicator",    x = 0,    y = 120,  sample = "BLOCKING", color = "blocking" },
    { key = "cc",       name = "Crowd control on you",  x = 0,    y = -60,  sample = "STUNNED 1.8", color = "stun" },
    { key = "immune",   name = "CC immunity timer",     x = 0,    y = 180,  sample = "CC IMMUNE 6.2", color = "immune" },
    { key = "potion",   name = "Immovable timer",       x = 0,    y = 240,  sample = "IMMOVABLE 9.4", color = "potion" },
    { key = "notice",   name = "Notices",               x = 0,    y = -280, sample = "NEGATE - MOVE!", color = "notice" },
    { key = "ready",    name = "Your set cooldowns",    x = 420,  y = 120,  sample = "RUSH OF AGONY READY", color = "ready" },
    { key = "hots",     name = "Heal over time count",  x = -420, y = 120,  sample = "HoTs 5", color = "hots" },
}

-- Colours are saved as whole numbers from 0 to 255.
PW.COLORS = {
    { key = "roa",      name = "Rush Of Agony",        255, 51, 38 },
    { key = "dc",       name = "Dark Convergence",     204, 90, 255 },
    { key = "charm",    name = "Charm",                255, 105, 180 },
    { key = "leap",     name = "Leap",                 255, 140, 40 },
    { key = "possible", name = "Possible Rush (BLOCK?)", 255, 217, 51 },
    { key = "holding",  name = "When already blocking", 77, 255, 102 },
    { key = "sub",      name = "Small text under warnings", 255, 255, 255 },
    { key = "blocking", name = "Blocking indicator",   102, 204, 255 },
    { key = "stun",     name = "Stuns and other CC",   255, 115, 51 },
    { key = "root",     name = "Roots",                120, 220, 90 },
    { key = "snare",    name = "Snares",               110, 170, 255 },
    { key = "immune",   name = "CC immunity",          102, 255, 128 },
    { key = "potion",   name = "Immovable timer",      255, 200, 80 },
    { key = "notice",   name = "Notices",              128, 179, 255 },
    { key = "ready",    name = "Your set cooldowns",   102, 255, 128 },
    { key = "hots",     name = "Heal over time count", 128, 255, 128 },
}

-- Skills the crowd control tracker can leave out. Matched by name too, so other ranks count.
PW.MUTES = {
    { key = "fossilize", name = "Fossilize / Petrify", ids = { 32685, 29037, 32678 } },
    { key = "streak",    name = "Streak",              ids = { 23236, 28482 } },
    { key = "rune",      name = "Rune Cage / Rune Prison", ids = { 24578, 24371, 24574 } },
    { key = "terror",    name = "Terror / Mass Hysteria",  ids = { 25352, 37470, 37475 } },
    { key = "javelin",   name = "Javelins",            ids = { 26158, 26800, 26804 } },
    { key = "swing",     name = "Dizzying Swing / Uppercut", ids = { 38814, 28279, 38807 } },
    { key = "charge",    name = "Shield Charge line",  ids = { 28719, 38405, 38401 } },
    { key = "toppling",  name = "Toppling Charge",     ids = { 15540 } },
    { key = "bash",      name = "Power Bash line",     ids = { 28365, 38455, 38452 } },
    { key = "arctic",    name = "Arctic Blast",        ids = { 86156, 90834 } },
    { key = "talons",    name = "Dark Talons",         ids = { 20245 } },
    { key = "reach",     name = "Destructive Touch line", ids = { 29073, 38944, 38978 } },
    { key = "dawn",      name = "Dawnbreaker",         ids = { 35713, 40158 } },
    { key = "volcanic",  name = "Volcanic Rune",       ids = { 40470 } },
}

PW.DEFAULTS = {
    sound = true, group = true, gap = true, gapGroup = true, gapRange = 6, pvpOnly = true, wide = false, instantDC = true, leap = true,
    charm = true, marker = true, markerStrength = 60,
    control = { stun = true, fear = true, charm = true, silence = true, stagger = true, root = true, snare = false },
    aoeMode = "off", aoeRed = true, aoeSeconds = 2, aoeSaved = { color = "", brightness = "", custom = "" },
    mute = {}, hidden = {}, color = {},
    negate = true, vigor = false, mount = true, log = false,
    show = { warning = true, blocking = true, cc = true, immune = true, potion = true, notice = true, ready = true, hots = false },
    pos = {}, size = {}, extra = {}, extraGap = {}, ignore = {}, history = {},
}
for _, e in ipairs(PW.ELEMENTS) do
    PW.DEFAULTS.pos[e.key] = { x = e.x, y = e.y }
    PW.DEFAULTS.size[e.key] = 100
end
for _, c in ipairs(PW.COLORS) do PW.DEFAULTS.color[c.key] = { c[1], c[2], c[3] } end
for _, m in ipairs(PW.MUTES) do PW.DEFAULTS.mute[m.key] = false end

function PW.Color(key)
    local c = PW.sv.color[key]
    return c[1] / 255, c[2] / 255, c[3] / 255
end

function PW.Print(text) CHAT_ROUTER:AddSystemMessage("|cFF6644[Pull Warning]|r " .. text) end
function PW.Clean(name) return name and zo_strlower(zo_strformat("<<1>>", name)) or "" end
function PW.InPvP() return IsPlayerInAvAWorld() or IsActiveWorldBattleground() end

EVENT_MANAGER:RegisterForEvent(PW.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= PW.name then return end
    EVENT_MANAGER:UnregisterForEvent(PW.name, EVENT_ADD_ON_LOADED)
    PW.sv = ZO_SavedVars:NewAccountWide("PullWarningSV", 2, nil, PW.DEFAULTS)
    PW.InitDisplay()
    PW.InitMarker()
    PW.InitRainbow()
    PW.InitDetection()
    PW.InitPanel()
    PW.InitSettings()
end)
