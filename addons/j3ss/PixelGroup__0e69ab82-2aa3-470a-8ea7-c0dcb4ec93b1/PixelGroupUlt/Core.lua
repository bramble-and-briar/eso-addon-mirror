PixelGroupUlt = {
    name = "PixelGroupUlt",
    version = "1.14.0",
    MAX = 12,
}
local PGU = PixelGroupUlt

-- Colours are { r, g, b, a } from 0 to 1.
PGU.themes = {
    { name = "Arcane Purple", border = { .56, .22, .78, 1 }, accent = { 1, .55, .26, 1 }, bg = { .05, .02, .10, .88 } },
    { name = "Frost",         border = { .25, .62, .95, 1 }, accent = { .85, .97, 1, 1 }, bg = { .02, .06, .12, .88 } },
    { name = "Ember",         border = { .90, .32, .12, 1 }, accent = { 1, .82, .25, 1 }, bg = { .11, .03, .02, .88 } },
    { name = "Emerald",       border = { .16, .68, .36, 1 }, accent = { .85, 1, .45, 1 }, bg = { .02, .08, .05, .88 } },
    { name = "Royal Gold",    border = { .86, .64, .16, 1 }, accent = { 1, .96, .70, 1 }, bg = { .08, .06, .02, .88 } },
    { name = "Bubblegum",     border = { 1, .42, .74, 1 },   accent = { .55, .95, 1, 1 }, bg = { .11, .03, .09, .88 } },
    { name = "Midnight",      border = { .40, .42, .52, 1 }, accent = { .82, .84, .92, 1 }, bg = { .03, .03, .05, .92 } },
}

PGU.defaults = {
    enabled = true,
    where = "always",        -- always, pvp, pve
    showSelf = true,
    soloCard = true,
    crownFirst = true,
    order = "dth",           -- group, or role letters: d = damage, t = tank, h = healer
    hideGameFrames = true,

    x = 40, y = 220,
    px = 2,                  -- before 1.13: size of one art pixel. Only read once, to fill in "scale".
    scale = 0,               -- overall size in percent, 100 = 2 UI units for one art pixel. 0 = not set yet
    nameSize = 100,          -- text sizes in percent of the overall size
    hpTextSize = 100,
    ultTextSize = 100,
    resTextSize = 100,
    counterSize = 100,
    crownSize = 100,         -- the crown on the leader's card
    width = 170,             -- card width in art pixels
    barHeight = 13,
    columns = 2,
    fill = "down",           -- down, across
    cardStyle = "full",      -- full, slim (name inside the health bar)
    fitScreen = true,        -- shrink when 12 players would not fit on the screen
    ultIcon = 18,
    resBar = 9,              -- one resource bar, outline included
    resNumbers = true,
    gapX = 4, gapY = 3,
    opacity = 100,
    rangeFade = 45,
    bgOpacity = 88,          -- card background
    barBgOpacity = 100,      -- empty part of the health and resource bars

    nameStyle = "account",   -- account, plain, character
    hpText = "percent",      -- percent, both, value, none
    shield = true,
    shieldPlace = "lost",    -- lost (over the missing health), left (from the left edge)
    shieldHeight = 4,        -- thickness of the strip that lies over health, in art pixels
    shieldOpacity = 90,
    shieldNumber = false,
    showCrown = true,
    showDistance = true,
    showUlted = true,
    ultedSeconds = 3,
    showIcons = true,
    ultPercent = "icon",     -- icon, beside, none
    points = "top",          -- top, row, none
    showResources = true,
    stripes = true,
    readyTintsHealth = true,

    showStack = true,
    showReady = true,

    crownRange = 12,         -- metres
    -- Crown over the leader's head. Sizes and heights are in centimetres.
    headCrown = true,
    headSelf = false,
    headSize = 90,
    headHeight = 260,
    headOpacity = 90,
    headGrowth = 30,         -- percent: 0 keeps one size, 100 looks equally big at any distance

    -- Arrow at my feet
    arrow = true,
    arrowStyle = 1,
    arrowSize = 100,
    arrowAway = 90,
    arrowHeight = 30,
    arrowOpacity = 80,
    arrowHide = 4,           -- metres
    arrowMetres = true,
    arrowTextSize = 100,
    arrowRange = true,

    warn = true,
    warnText = "GET TO CROWN",
    warnCombat = false,      -- only while I am in combat
    warnMax = 150,           -- no warning beyond this, e.g. after a respawn
    warnSound = true,
    warnFlash = true,
    warnPx = 4,              -- before 1.13, like px
    warnScale = 0,
    warnX = 0, warnY = -230, -- from the middle of the screen

    c = {
        border = { .56, .22, .78, 1 },
        accent = { 1, .55, .26, 1 },
        bg     = { .05, .02, .10, .88 },
        barBg  = { .02, .01, .04, 1 },
        name   = { 1, 1, 1, 1 },
        leader = { 1, .85, .30, 1 },
        hp     = { .93, .16, .26, 1 },
        hpReady = { .22, .80, .16, 1 },
        shield = { .45, .90, 1, 1 },
        hpText = { 1, 1, 1, 1 },
        charging = { .82, .78, .92, 1 },
        ready  = { .55, 1, .22, 1 },
        ulted  = { 1, .55, .12, 1 },
        points = { 1, .84, .32, 1 },
        stam   = { .45, .90, .16, 1 },
        mag    = { .16, .50, 1, 1 },
        near   = { .55, 1, .22, 1 },
        far    = { 1, .30, .30, 1 },
        arrow  = { 1, .84, .32, 1 },
        counter = { 1, 1, 1, 1 },
        warn   = { 1, .25, .25, 1 },
    },
}

-- Kept outside the looks, so switching look never changes these.
PGU.lookDefaults = {
    look = 1,
    loginMessage = true,
    looks = {},
    autoLook = false,
    pvpLook = 1,
    pveLook = 2,
}
